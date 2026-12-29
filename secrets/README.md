# Secrets

This repo uses `sops-nix` with `age` recipients.

## Layout

- `.sops.yaml` lists the recipients and creation rules.
- `secrets/secrets.yaml` contains the encrypted entries. Icebox requires this
  file and its enrolled SSH host key for the first activation.

## Recover access to the shared file

The recovery recipient is already enrolled. The encrypted identity is at
`~/.config/sops/age/recovery.age` on icebox. Back up that file separately
from icebox and keep its passphrase accessible without Bitwarden or a YubiKey.
Do not overwrite the existing file. The file and passphrase are both needed.

Restore the backup to `~/.config/sops/age/recovery.age` on a trusted machine
with `age` and `sops` installed. Set its permissions to `0600`. From the
repository root, verify decryption without displaying secrets:

```bash
SOPS_AGE_KEY_FILE=/dev/null \
  SOPS_AGE_KEY_CMD="age -d $HOME/.config/sops/age/recovery.age" \
  sops decrypt secrets/secrets.yaml >/dev/null
```

Enter the recovery passphrase when prompted. To edit the file, run:

```bash
SOPS_AGE_KEY_FILE=/dev/null \
  SOPS_AGE_KEY_CMD="age -d $HOME/.config/sops/age/recovery.age" \
  sops edit secrets/secrets.yaml
```

To enroll another recovery identity, first confirm an existing recipient can
decrypt the file and back up the current encrypted identity. Choose a unique
passphrase. This command stops if the new destination already exists:

```bash
recovery_new="$HOME/.config/sops/age/recovery-new.age"
test ! -e "$recovery_new" && age-keygen | age -p -o "$recovery_new"
```

Record the public recipient printed by `age-keygen`. Add it under `keys`
and the shared file rule in `.sops.yaml`. Run
`sops updatekeys secrets/secrets.yaml` with an existing identity. Replace
`recovery.age` in the verification command above with `recovery-new.age`
and verify decryption using the new identity before depending on it.

## Bitwarden credentials

Every recipient in the shared file rule can decrypt every entry, including
`bw_api_key`. Add a host only if it is trusted with all shared secrets. The
Bitwarden master password is not in SOPS. Do not add it. The API key is a single TOML string containing
`client_id` and `client_secret`.

Icebox passes the API key from SOPS and the master password from
`~/.config/credstore.encrypted/bw_master_password` to its user service.
`systemd-creds` encrypts the password for the icebox host and user. Root access
to icebox permits recovery of both. Linux hosts without startup credentials use
manual unlock.

To provision or rotate the password on icebox, run this in a terminal and type
the password at the prompt:

```bash
(
  set -eu
  umask 077
  dir="$HOME/.config/credstore.encrypted"
  install -d -m 700 "$dir"
  tmp=$(mktemp "$dir/.bw_master_password.XXXXXXXX")
  systemd-ask-password -n "Bitwarden master password:" |
    systemd-creds encrypt --user --with-key=host --name=bw_master_password - - > "$tmp"
  test -s "$tmp"
  mv "$tmp" "$dir/bw_master_password"
  systemctl --user restart bitwarden-ssh-agent
)
```

Iceflake reads the same two credentials. Run `scripts/store-bitwarden-password.sh`
there once to store the password and check that the agent unlocks.

Macpro uses its separate `~/.dotfiles/nixos` configuration and is not a SOPS
recipient. Its user service reads a master password from
`~/.config/credstore.encrypted/bw_master_password`. `systemd-creds` encrypts
this credential for the macpro host and user. The existing Bitwarden API key
stays in `~/.config/bitwarden-ssh-agent/config.toml` with mode `0600`.

After updating icebox, run this on icebox to provision or rotate macpro's
password. SSH streams the password directly to `systemd-creds`. Only the
encrypted result goes into the temporary file.

```bash
systemd-creds decrypt --user --name=bw_master_password \
  ~/.config/credstore.encrypted/bw_master_password - |
ssh -o StrictHostKeyChecking=yes -o ForwardAgent=no macpro-nixos '
  set -eu
  umask 077
  dir="$HOME/.config/credstore.encrypted"
  install -d -m 700 "$dir"
  tmp=$(mktemp "$dir/.bw_master_password.XXXXXXXX")
  systemd-creds encrypt --user --with-key=host --name=bw_master_password - - > "$tmp"
  test -s "$tmp"
  mv "$tmp" "$dir/bw_master_password"
  systemctl --user restart bitwarden-ssh-agent
'
```

The agent opens its socket after loading the vault. Once it is ready, run
`ssh -o ForwardAgent=no macpro-nixos 'ssh-add -l'` from icebox.
For [manual unlock](../README.md#headless-bitwarden-ssh-agent), use the
explicit control socket if the SSH session lacks `XDG_RUNTIME_DIR`.

Each host's user account and root can recover its password. Reprovision it
after a reinstall or a change to the systemd host secret. User lingering
starts the agent at boot without an interactive login.

After changing the Bitwarden master password, provision it again on each host.
After changing the API key, update the macpro config file. On icebox, edit the
`bw_api_key` SOPS entry and run these commands from the repository root. Restarting the agent clears its old
session and loads the new credentials.

```bash
git add secrets/secrets.yaml
rebuild build && rebuild && systemctl --user restart bitwarden-ssh-agent
systemctl --user is-active bitwarden-ssh-agent
ssh-add -T ~/.ssh/github_sign_key.pub
```

If automatic unlock fails, try `bitwarden-ssh-agent unlock` and check the
[agent setup](../README.md#headless-bitwarden-ssh-agent).

## Installed support

- `modules/sops.nix`
  - enables `services.pcscd`
  - imports host SSH keys as age identities via `sops.age.sshKeyPaths`
  - enables `age-plugin-yubikey` for `sops-nix`
  - exposes `exa_api_key` and `forgejo_token` under `/run/secrets` for enrolled hosts
- `home/sops/default.nix`
  - installs `age`, `ssh-to-age`, `age-plugin-yubikey`, `yubikey-manager`
  - installs `sops` wrapped with the YubiKey age plugin
  - points home-manager `sops` at `~/.config/sops/age/keys.txt`

## Recommended recipients

Because this repo uses a single shared GitOps secrets file, include every recipient that should be able to decrypt it:

- only hosts trusted with every entry, currently `icebox`, `iceflake`, and `nixos-hp`
- one or more YubiKey recipients for admin access
- the password-protected recovery recipient

## Get recipients

### Host recipient

```bash
ssh-to-age < /etc/ssh/ssh_host_ed25519_key.pub
```

### Password-protected recovery recipient

See [Recover access to the shared file](#recover-access-to-the-shared-file)
for the enrolled identity, backup, and recovery commands.

### YubiKey recipient(s)

```bash
age-plugin-yubikey
age-plugin-yubikey --list
```

`age-plugin-yubikey` creates an identity file locally and stores the private key
material on the YubiKey. Append the generated identity file(s) to
`~/.config/sops/age/keys.txt` so local `sops` commands can use them.

## Configure `.sops.yaml`

Add all recipients that should be able to decrypt the shared GitOps file.

```yaml
keys:
  - &nixos_hp age1...
  - &wes_yk1 age1yubikey1...
  - &wes_yk2 age1yubikey1...
  - &backup age1...

creation_rules:
  - path_regex: ^secrets/secrets\.yaml$
    age:
      - *nixos_hp
      - *wes_yk1
      - *wes_yk2
      - *backup
```

## Create the shared secrets file

```bash
mkdir -p secrets
sops secrets/secrets.yaml
```

Example contents:

```yaml
example-token: replace-me
```

For Bitwarden rotation, `bw_api_key` must remain a YAML string containing
TOML fields named `client_id` and `client_secret`. Change those fields
inside the encrypted file without placing their values in commands.

## Consume a secret in NixOS

`modules/sops.nix` and `home/sops/default.nix` both set
`defaultSopsFile` automatically when `secrets/secrets.yaml` exists. Declare
secrets near the consuming service/module, for example:

```nix
{
  sops.secrets.example-token = { };

  systemd.services.example = {
    serviceConfig.EnvironmentFile = config.sops.secrets.example-token.path;
  };
}
```

## Add another YubiKey or age key later

1. Add its public recipient to `.sops.yaml`
2. Re-wrap existing encrypted files:

```bash
sops-updatekeys-all
```

Equivalent one-off command:

```bash
find secrets -type f -name '*.yaml' -exec sops updatekeys -y {} \;
```

Any listed recipient can decrypt after `updatekeys` completes.
