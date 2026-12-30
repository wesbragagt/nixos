# iceflake — Framework 16

AMD desktop graphics with the NVIDIA open kernel driver available for per-app
render offloading. No PRIME bus IDs or global NVIDIA offload variables are set.
The shared graphics module enables both 64-bit and 32-bit graphics support.
The desktop uses this repository's Hyprland configuration.

Idle activity locks the session after five minutes and turns off displays after
five and a half minutes. It does not suspend the laptop. Closing the lid
suspends it on battery only; it stays awake on external power and when docked.

With the LG connected through an AMD display output, it extends the desktop
above the laptop screen while the lid is open. Drag windows between the two
displays. Hyprland assigns a separate workspace to each display.
Closing the lid moves the laptop workspaces to the LG and keeps the active
workspace visible. This does not change suspend wake sources.
If the open-lid dock profile is selected while the lid is closed, it switches
back to the closed-lid profile.

Set the laptop scale in `home/hyprland/monitors.conf`.
Run `hyprctl reload` and `kanshictl switch docked-lg` after editing while docked
with the lid open. Scale edits do not need a rebuild.

Press Super+Space to open the application launcher on the focused display.
The launcher runs in the existing Quickshell service and closes if that
display disconnects.

The shared Hyprland configuration enables touchpad suppression while typing and
keeps tap-to-click available. A libinput quirk pairs keyd's virtual keyboard
with the touchpad. Key repeat starts after 400 ms; this does not fix physical
key chatter.

AMD is loaded in the initrd for early display initialization. A driver-based udev
rule creates `/dev/dri/amd-integrated`, independent of PCI addresses and DRM card
numbering. Hyprland uses only this device through `AQ_DRM_DEVICES`. The SDDM login
screen uses KWin with `KWIN_DRM_DEVICES` set to the same AMD device.
Displays wired directly to the NVIDIA GPU are excluded from these compositors;
use the laptop's internal screen for the initial boot test.

## Bootstrap on the Framework

From the repository root on the installed Framework NixOS system:

```bash
sudo nixos-generate-config --show-hardware-config > hosts/iceflake/hardware-configuration.nix
git add -A
```

Alternatively, copy that machine's existing generated
`/etc/nixos/hardware-configuration.nix` into the same destination. Do not copy
another host's hardware file. The configuration refuses to build without it.

`system.stateVersion` starts at `25.11`; if the Framework's existing installation
uses a different value, preserve that value in `default.nix` before rebuilding.
This host assumes a UEFI installation using systemd-boot.

The documented `rebuild` command selects the current hostname. Ensure the
Framework's hostname is `iceflake` first (if necessary, run
`sudo hostnamectl set-hostname iceflake` on the Framework), then:

```bash
rebuild build
rebuild boot
```

Reboot to test the new generation. Keep the previous working generation available
in the boot menu for recovery. If `rebuild` is unavailable on that installation,
stop and arrange the documented helper before proceeding.

The host key in `/etc/ssh/ssh_host_ed25519_key` is a SOPS recipient. After a
reinstall, restore that key, or set `sopsHostKeyPath = null` in the flake profile
and remove the `bw_api_key` settings from `default.nix` until the new key is
[enrolled](../../docs/add-another-machine.md#6-add-this-machine-as-a-sops-recipient).
Then run `./scripts/store-bitwarden-password.sh` to restore automatic Bitwarden unlock.

## Health dashboard

Enabled with the `health-dashboard` feature flag. Setup and usage:
[docs/health-dashboard.md](../../docs/health-dashboard.md).

## Wake over Wi-Fi

NetworkManager arms the Wi-Fi card to wake the suspended laptop on a magic
packet. Get the card's MAC address on iceflake while it is awake:

```bash
cat /sys/class/net/wlp191s0/address
```

Send the packet from a machine on the same LAN, because Tailscale is down while
the laptop sleeps. Use that LAN's broadcast address:

```bash
wakeonlan -i <broadcast-address> <mac-address>
```

This only works while the sleeping card is still connected to Wi-Fi. If
repeated packets do nothing, open the lid or press a key.

## Automatic disk unlock

The TPM unlocks the encrypted disk during boot; SDDM still requires the login
password. The existing disk passphrase remains available for recovery.

See [the TPM disk unlock guide](../../docs/tpm-disk-unlock.md) for enrollment,
verification, recovery, and the security limits of running without Secure Boot.

## Check graphics after reboot

```bash
lspci -nnk | rg -A3 'VGA|3D|Display'
ls -l /dev/dri/amd-integrated
glxinfo -B
vulkaninfo --summary
nvidia-smi

__NV_PRIME_RENDER_OFFLOAD=1 __VK_LAYER_NV_optimus=NVIDIA_only vulkaninfo --summary
__NV_PRIME_RENDER_OFFLOAD=1 __GLX_VENDOR_LIBRARY_NAME=nvidia glxinfo -B
```

Verify the normal desktop renderer is AMD and the offloaded commands report
NVIDIA. Without NixOS PRIME configuration, GPU selection still needs verification
on the actual hardware, particularly for Wayland applications and external
displays. The GLX check exercises Xwayland in a Wayland session.

The desktop session uses Mesa for EGL so vendor discovery does not open the
NVIDIA GPU during Hyprland startup. For an app that explicitly needs NVIDIA
EGL, launch it with `env -u __EGL_VENDOR_LIBRARY_FILENAMES` and its usual
offload settings. The GLX offload command above does not need this override.

To check battery idle after a fresh login, unplug AC and run this before
`nvidia-smi` or the offload checks, which can wake the GPU:

```bash
cat /sys/bus/pci/devices/0000:c1:00.0/power/runtime_status
```

`suspended` means the NVIDIA GPU has entered runtime suspend. If it stays
`active`, the Mesa setting alone did not resolve the idle drain.
