---
title: Add another machine to this NixOS config
date: 2026-05-06
status: active
tags:
  - type/how-to
  - nix
  - nixos
  - multi-host
  - sops
---

# Add another machine to this NixOS config

This repo is already structured for multiple hosts. The main things to do are:

1. create a new `hosts/<hostname>/` entry
2. add the host to `flake.nix`
3. add the new machine's SSH host key as a SOPS recipient if it should decrypt shared secrets
4. build and switch that host
5. store the Bitwarden master password on it once, so its SSH agent unlocks at boot

This guide assumes:
- the new machine will run NixOS
- you want it managed by this flake
- it should be able to decrypt `secrets/secrets.yaml`

## 1. Pick the new hostname

Example in this guide:

```bash
newhost="nixos-desktop"
```

Use your real hostname instead.

## 2. Create the host directory

From the repo root:

```bash
mkdir -p hosts/$newhost
```

## 3. Generate or copy the hardware config from the new machine

Do this on the new machine.

If the machine already has a generated hardware config, copy:

```bash
/etc/nixos/hardware-configuration.nix
```

into:

```bash
hosts/$newhost/hardware-configuration.nix
```

A convenient way from the repo root on the new machine is:

```bash
sudo nixos-generate-config --show-hardware-config > hosts/$newhost/hardware-configuration.nix
```

Do not hand-edit hardware detection details unless you know exactly why.

## 4. Create `hosts/$newhost/default.nix`

Copy the existing host as a starting point:

```bash
cp hosts/nixos-hp/default.nix hosts/$newhost/default.nix
```

Then edit:

```bash
nvim hosts/$newhost/default.nix
```

At minimum, change:

```nix
networking.hostName = "nixos-desktop";
```

For a desktop/non-laptop host, also remove laptop-only settings from the copied file, especially:

```nix
services.logind.settings.Login = {
  HandleLidSwitch = "suspend";
  HandleLidSwitchExternalPower = "suspend";
  HandleLidSwitchDocked = "ignore";
};
```

Adjust any host-specific boot, kernel, suspend, or hardware choices as needed.

## 5. Add the host to `flake.nix`

Add a sibling entry under `nixosConfigurations` using the shared `mkHost` helper.

For a desktop with no Wi-Fi UI and no battery/backlight/lid handling:

```nix
nixosConfigurations = {
  nixos-hp = mkHost { ... };

  nixos-desktop = mkHost {
    name = "nixos-desktop";
    hostProfile = {
      isLaptop = false;
      hasWireless = false;
      graphics = "generic"; # use "intel" only for Intel VA-API/iHD hosts
      sopsHostKeyPath = null; # bootstrap mode; enable after adding host recipient
    };
  };
};
```

The profile controls shared laptop/desktop behavior:

- `isLaptop = true` enables brightness keys and laptop monitor settings. The internal `eDP-1` panel uses its preferred resolution and scale from `home/hyprland/monitors.conf`; desktop monitors retain scale `1`. Quickshell detects the battery automatically.
- `hasWireless = true` installs Wi-Fi tray/UI helpers and adds `nm-applet` autostart to the generated Hyprland config.
- `graphics = "intel"` enables Intel VA-API packages and `LIBVA_DRIVER_NAME=iHD`; leave desktops as `"generic"` unless you know they need Intel-specific acceleration.
- `sopsHostKeyPath = null` disables system secret declarations for bootstrap installs. Set it to `"/etc/ssh/ssh_host_ed25519_key"` after the host recipient has been added and secrets have been re-wrapped.
- `hypridle.lockTimeout`, `hypridle.dpmsTimeout`, and `hypridle.suspendTimeout` tune per-host idle behavior. The default lock timeout is one hour. Use `suspendTimeout = null` for desktops that should not auto-suspend. Set `hypridle.suspendRequiresNoSsh = true` to skip idle suspend while a remote SSH session is active.

## 6. Add this machine as a SOPS recipient

Every recipient in the shared file rule can decrypt every entry, including
the Bitwarden API key. Enroll a host only if it is trusted
with all shared secrets. For password-protected recovery without a YubiKey,
see [the secrets guide](../secrets/README.md#recover-access-to-the-shared-file).

For a brand-new machine, you can bootstrap without SOPS by leaving the host profile's `sopsHostKeyPath = null`. This avoids the chicken-and-egg problem where the first switch needs `/etc/ssh/ssh_host_ed25519_key` before the host key exists or before it has been added to `.sops.yaml`.

After the first successful switch, add the host SSH recipient and enable unattended system secrets by setting:

```nix
sopsHostKeyPath = "/etc/ssh/ssh_host_ed25519_key";
```

The host recipient lets future `rebuild` activations decrypt secrets without a YubiKey. An enrolled YubiKey or recovery identity can edit and re-wrap the file.

## 7. Get the new machine's host recipient

On an already-running NixOS machine, run:

```bash
ssh-to-age < /etc/ssh/ssh_host_ed25519_key.pub
```

During a fresh ISO install, pre-generate the target host key before `nixos-install` so the recipient is known before the first activation tries to decrypt secrets:

```bash
sudo install -d -m 0755 /mnt/etc/ssh
sudo ssh-keygen -t ed25519 -N "" -f /mnt/etc/ssh/ssh_host_ed25519_key
nix-shell -p ssh-to-age --run 'ssh-to-age < /mnt/etc/ssh/ssh_host_ed25519_key.pub'
```

Copy the resulting `age1...` recipient.

This recipient is for the machine itself, so `sops-nix` can decrypt secrets automatically during activation/runtime.

## 8. Add the new host recipient to `.sops.yaml`

Edit:

```bash
nvim .sops.yaml
```

Add a new key anchor for the host, then include it in the shared secrets rule.

Example:

```yaml
keys:
  - &nixos_hp age1...
  - &nixos_desktop age1...
  - &wes_yk1 age1yubikey1...

creation_rules:
  - path_regex: ^secrets/secrets\.yaml$
    age:
      - *nixos_hp
      - *nixos_desktop
      - *wes_yk1
```

If you have more YubiKeys or backup keys, keep them in the same rule.

## 9. Re-wrap existing secrets

Do this on a machine that can already decrypt the file. With an enrolled
YubiKey plugged in, any checkout works, including the new machine. Load the
YubiKey identity first if `~/.config/sops/age/keys.txt` does not have it:

```bash
age-plugin-yubikey --identity >> ~/.config/sops/age/keys.txt
```

After changing recipients, re-wrap the encrypted files:

```bash
sops-updatekeys-all
```

That updates `secrets/secrets.yaml` so the new host can decrypt it.

## 10. Validate and switch the new machine

On the new machine, stage the files needed by the flake and run:

```bash
rebuild build
rebuild
```

The command detects the current host. If it fails, inspect the last
`error:` line.

## 11. Set up the Bitwarden agent

Linux Home Manager installs the headless agent. It holds the SSH keys used for
Git signing and GitHub, so commits and pushes fail until it is unlocked.

For a host that is not a SOPS recipient, sign in and unlock by hand after each
boot. See [the Bitwarden guide](../README.md#headless-bitwarden-ssh-agent).

For an enrolled host, unlock at boot instead:

1. Copy `inherit (config.sops) secrets;`, `sops.secrets.bw_api_key.owner`, and the
   `bitwarden-ssh-agent` service block from `hosts/iceflake/default.nix` into
   `hosts/$newhost/default.nix`. The module arguments must include `config` and `lib`.
2. Stage the change and run `rebuild`.
3. Store the master password. The script prompts for it, encrypts it for this
   host and user, and checks that the agent unlocks:

   ```bash
   ./scripts/store-bitwarden-password.sh
   ```

4. Check GitHub access, then reboot and run `ssh-add -l` again:

   ```bash
   ssh-add -l
   ssh -T git@github.com
   ```

Root on the host can recover the master password. See the
[secrets guide](../secrets/README.md#bitwarden-credentials) before using this on
a machine you do not fully trust.

## 12. Verify host-side secret decryption

To test that the machine can decrypt with its host key:

```bash
sudo env SOPS_AGE_KEY_CMD='ssh-to-age -private-key -i /etc/ssh/ssh_host_ed25519_key' sops -d secrets/secrets.yaml >/dev/null
```

That checks the host recipient path directly.

## 13. Record the host addition

Review and stage the host files and any recipient changes before committing.
Keep unrelated changes out of that commit.

## Files you will usually touch

- `hosts/$newhost/hardware-configuration.nix`
- `hosts/$newhost/default.nix`
- `flake.nix`
- `.sops.yaml` if the machine should decrypt secrets
- `secrets/secrets.yaml` after `sops-updatekeys-all`

## Common pitfalls

### The host builds, but secrets do not decrypt

Usually one of these:
- the new host recipient was not added to `.sops.yaml`
- `sops-updatekeys-all` was not run after editing recipients
- you copied the wrong host public key
- the machine is not using `/etc/ssh/ssh_host_ed25519_key`

Check the configured identity path in `modules/sops.nix`:

```nix
sops.age.sshKeyPaths = [ "/etc/ssh/ssh_host_ed25519_key" ];
```

### `git commit` or `git push` hangs or fails

The agent is locked or not running. `No private key found for public key` and
`Permission denied (publickey)` both mean this. Check it:

```bash
systemctl --user status bitwarden-ssh-agent
ssh-add -l
```

If the service failed, the stored password is probably wrong. Run
`./scripts/store-bitwarden-password.sh` again.

### I only want Home Manager on a non-NixOS machine

This repo also exposes:

```bash
nix run home-manager/master -- switch --flake .#wesbragagt
```

That is for standalone Home Manager and is separate from adding a new NixOS host.

### I need another YubiKey too

See:
- `docs/sops-yubikey.md`
- `secrets/README.md`

Those cover YubiKey enrollment, recipient updates, and re-wrapping secrets.
