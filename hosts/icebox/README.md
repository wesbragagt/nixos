# icebox

Starter desktop host based on `nixos-hp`, using hostname `icebox`, the same `wesbragagt` user, and shared base config, but without laptop-only/wireless profile features. It lists no `swapAltSuperKeyboards`, so no keyboard swaps Alt/Super. The desktop logs in automatically and does not lock automatically. It turns displays off after 20 minutes and attempts to suspend after 60 minutes.

Idle suspend is skipped while SSH or T3 Code work is active, or if the local T3 Code database cannot be read. A skipped attempt waits for the next idle period.

`idle-control toggle` or Super+Shift+I disables idle timers without unlocking the desktop. The lock screen runs in its own `hyprlock.service`, so stopping `hypridle.service` does not kill it and leave Hyprland locked without a password prompt.

Before installing or building this host, generate the machine-specific hardware config on icebox:

```bash
sudo nixos-generate-config --show-hardware-config > hosts/icebox/hardware-configuration.nix
```

Do not copy `hosts/nixos-hp/hardware-configuration.nix`; it contains HP-specific disk UUIDs and CPU modules.

Icebox is enrolled as a SOPS recipient and uses
`/etc/ssh/ssh_host_ed25519_key` for unattended decryption. Its Bitwarden
agent loads the API key from SOPS and the master password from a systemd
credential stored only on icebox. Provision it again after a reinstall.
See [the secrets guide](../../secrets/README.md#bitwarden-credentials) for
credential rotation and recovery.

If reinstalling icebox, preserve and restore its SSH host private key securely,
or enroll the replacement host recipient and re-wrap the shared secrets
before enabling its SOPS configuration. Any enrolled host can decrypt every
entry in the shared file. Follow
[the machine setup guide](../../docs/add-another-machine.md#6-add-this-machine-as-a-sops-recipient)
for enrollment.
