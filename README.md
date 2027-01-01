# nixos-config

NixOS + home-manager flake. Per-host system configs under `hosts/`, shared base in `common.nix`, user/dotfiles in `home/`.

## Quick start: new NixOS system

From the live ISO, after disks are partitioned, formatted, and mounted at `/mnt`:

```bash
# 1. Network
sudo systemctl start NetworkManager   # or `wpa_supplicant` / `iwctl` for wifi

# 2. Generate hardware config for THIS machine
sudo nixos-generate-config --root /mnt

# 3. Pull this repo
nix-shell -p git --run 'git clone https://github.com/wesbragagt/nixos /mnt/etc/nixos'

# 4. Carve out a host directory and move the generated hardware file in
HOST=<newhost>
sudo mkdir -p /mnt/etc/nixos/hosts/$HOST
sudo mv /mnt/etc/nixos/hardware-configuration.nix /mnt/etc/nixos/hosts/$HOST/

# 5. Create the host's default.nix (copy nixos-hp's, change hostName)
sudo cp /mnt/etc/nixos/hosts/nixos-hp/default.nix /mnt/etc/nixos/hosts/$HOST/default.nix
sudo sed -i "s/nixos-hp/$HOST/" /mnt/etc/nixos/hosts/$HOST/default.nix

# 6. Register the host in flake.nix (add a sibling with mkHost)
#    For a non-laptop desktop without Wi-Fi UI:
#    nixosConfigurations.$HOST = mkHost {
#      name = "$HOST";
#      hostProfile = { isLaptop = false; hasWireless = false; graphics = "generic"; };
#    };

# 7. Skip this step unless the host should have every shared secret,
#    including the Bitwarden API key. For a trusted host, add the
#    printed recipient to .sops.yaml and run sops-updatekeys-all on an
#    enrolled machine. Copy both updated files into the install checkout.
#    Set sopsHostKeyPath = "/etc/ssh/ssh_host_ed25519_key" in its profile.
sudo install -d -m 0755 /mnt/etc/ssh
sudo ssh-keygen -t ed25519 -N "" -f /mnt/etc/ssh/ssh_host_ed25519_key
nix-shell -p ssh-to-age --run 'ssh-to-age < /mnt/etc/ssh/ssh_host_ed25519_key.pub'

# 8. Stage flake-visible changes, then install
git -C /mnt/etc/nixos add -A
sudo nixos-install --flake /mnt/etc/nixos#$HOST --root /mnt

# 9. Reboot, log in, then on the running system:
git clone https://github.com/wesbragagt/nixos ~/nixos-config
cd ~/nixos-config
rebuild
```

After the first switch, `home-manager` activates automatically (it's wired in as a NixOS module). Clone this repo to `~/nixos-config` before first graphical use; Quickshell and Neovim use out-of-store links into that working tree for live iteration. Add your SSH public key to `users.users.<you>.openssh.authorizedKeys.keys` in `common.nix` (or per-host) before the next push so passwordless SSH from your other machines works.

## Layout

```
flake.nix                  # nixosConfigurations + homeConfigurations
common.nix                 # shared NixOS base (user, locale, packages, services)
modules/                   # NixOS system modules (graphics, audio, hyprland, ...)
home/                      # home-manager (wesbragagt.nix entry, programs, hyprland, quickshell)
  npm/                     # npm global prefix/session wiring for ~/.npm-global
hosts/
  nixos-hp/
    default.nix            # host-specific (hostname, boot, hardware import)
    hardware-configuration.nix
scripts/                   # desktop and repository helper commands
```

## Apply on an existing NixOS box

```bash
cd ~/nixos-config
git add -A   # flake reads from the git tree; untracked files are invisible
rebuild
```

Search for `Emoji Picker` in the application launcher, then select an emoji to copy it to the clipboard.

Search for `ColorPicker` in the application launcher, then use the magnifying lens to click a pixel on any page or program. The panel shows its hex, RGB, and HSL values. Press Escape to cancel. Use `Pick screen color` to select another pixel.

### Custom launcher apps

Create a file such as `~/.local/share/applications/my-notes.desktop` with your app's name, icon, and command.

```ini
[Desktop Entry]
Type=Application
Name=My Notes
Icon=accessories-text-editor
Exec=foot -e nvim
```

`Icon` accepts an icon theme name or an absolute path to a PNG or SVG file. `Exec` accepts an executable and its arguments. Press Super+Space to find the new entry. Changes appear the next time you open the app launcher. Keep the filename stable to retain its launch count.

To manage the same entry with Home Manager, set `xdg.dataFile."applications/my-notes.desktop".text` in `home/apps/default.nix` to the desktop entry above, then stage the change and run `rebuild`.

### Battle.net and World of Warcraft

`home/battle-net/` installs the `battle-net` command and two launcher entries on hosts with the `gaming` feature.

- `Battle.net` runs `battle-net` and opens the client. The first run downloads the installer.
- `World of Warcraft: Forever` runs `battle-net wow` and opens the game without a Play click. Battle.net ignores a launch command sent before sign-in finishes, so `launch-wow.bat` starts the client, watches its log for the sign-in line, then sends the command. It gives up after about 2 minutes. Click Play if sign-in took longer.

Both entries share one session, held by a lock on `$XDG_RUNTIME_DIR/battle-net.lock`. Opening either entry again focuses the running window. If only Battle.net is open, the WoW entry focuses it and does not start the game.

Everything runs inside gamescope. The rules for its window class in `home/hyprland/default.nix` put it on workspace 9 in fullscreen. In testing, `grim` captured only the wallpaper there. Use `gamescopectl screenshot` instead.

### System generation retention

`common.nix` keeps at most 7 NixOS system generations after each weekly
`nix-gc.service` run. It deletes the oldest non-current generations first,
including newer generations when needed after a rollback. The current generation
is always preserved. The systemd-boot menu also shows at most 7 generations.

Garbage collection then removes unreferenced store paths. User and Home Manager
profile generations are not pruned. More than 7 system generations can accumulate
between weekly runs. Apply the policy with `rebuild`; `rebuild build` only builds
it and does not delete existing generations.

### Chromium profiles

`chromium-profile <profile>` reads `~/.config/chromium-profiles/config.yaml`
at launch. It uses a separate data directory for each profile and applies
defaults before Chromium starts. Edit the file to add profiles without rebuilding:
The file is local to the user and is not managed by Nix or stored in this repo.

```yaml
defaults:
  vertical_tabs: true
profiles:
  personal:
    name: Personal
    color: "#ff0000"
apps:
  linear:
    name: Linear
    url: https://linear.app
    profile: personal
    icon: https://linear.app/static/favicon.svg
```

The default data directory is `~/.config/chromium-profiles/<profile>` and the
default profile directory is `Default`. Quote colors as `#RRGGBB`. Changes
apply when the data directory is not already open in Chromium. Chromium's
internal profile preferences can change between versions.
Profile launches suppress Chromium's default-browser prompt.
The app launcher lists each configured profile as `Chromium - <name>` and reads
the profile configuration each time it opens.

Web apps use the same local configuration. Each `apps` entry references a key
under `profiles`; apps sharing a profile share cookies and sign-in state.
Run `rebuild` to regenerate launcher entries during Home Manager activation,
or `chromium-webapps sync` to apply app edits without rebuilding. Removing an
app removes its generated launcher, not its browser data. A missing config
creates no apps. Icons may be theme names, absolute paths, or public image URLs.
Downloaded icons are cached locally; the first sync needs network access.
Profile `data_dir` selects an existing browser data directory; `user-data-dir`
is also accepted for existing configurations. Neither local app definitions
nor downloaded icons enter the Nix store.

## Tmux scrolling

`home/tmux/tmux.conf` routes the mouse wheel to full-screen and mouse-aware apps.
Over shell output, wheel-up enters tmux copy mode. Subsequent wheel events move
two lines at a time. Scrolling back to the bottom exits wheel-entered copy mode
unless a selection or another copy-mode command has disabled automatic exit.

Press `Ctrl-Space`, then `[` to inspect tmux history explicitly, including while
an app owns the wheel. Press `q` to leave copy mode; `Escape` only clears the
selection. Apply with `git add -A && rebuild`, then press `Ctrl-Space`, then `r`
to reload an existing tmux server.

Press `Ctrl-Space`, then uppercase `A` to close all other windows in the current
session. The current window stays open; programs in the other windows terminate.

Kitty is installed alongside Foot and uses Maple Mono NL NF at size 14, a
Tokyo Night palette, 90% background opacity, 8-point padding, and a bar cursor.
Kitty closes without confirmation, including when child processes are running.
Home Manager generates `~/.config/kitty/kitty.conf` from `home/apps/kitty.conf`.
Edit that file and run `rebuild`; Home Manager sends Kitty `SIGUSR1` when the
generated config changes, reloading supported settings in running windows.
Launch `kitty`, select Kitty in the app launcher, or press `Super+T`.
Click the Quickshell bar icon to open Foot.
`common.nix` installs `kitty.terminfo` system-wide so login shells can resolve
`TERM=xterm-kitty` before Home Manager session initialization. Apply with
`rebuild`, then open a new shell; do not change Kitty's `TERM` to hide lookup errors.
Tmux enables `allow-passthrough` so OMP can send Kitty graphics to the terminal.
After enabling it in an existing server, restart OMP because it caches terminal
capabilities. If detection still fails in Kitty, try
`PI_FORCE_IMAGE_PROTOCOL=kitty omp`; do not force Kitty graphics in Foot.
WezTerm is also installed for comparison. Launch `wezterm start`, then run `omp`
outside tmux first before comparing the same conversation inside tmux.

## Framework 16 battery policy

`hosts/iceflake/default.nix` enables TLP to switch power settings automatically.
On battery, it selects the firmware's `low-power` profile, CPU `balance_power`
preference, and disables CPU boost. On AC, it restores the `balanced` profile,
`balance_performance` preference, and allows boost. TLP also manages device power
saving, including Wi-Fi. Power Profiles Daemon stays disabled to avoid conflicts.

Screen brightness, refresh rate, and suspend behavior remain unchanged. Disabling
boost reduces CPU performance on battery. No battery charge limit is configured.
Check the active policy with `sudo tlp-stat -s -p` and warnings with
`sudo tlp-stat -w`. Apply changes with `git add -A && rebuild`.

## Quickshell bar

Home Manager installs Quickshell and starts `quickshell.service` with the Hyprland session. `~/.config/quickshell` uses `mkOutOfStoreSymlink` to point at `home/quickshell/config` in the working tree. Root `shell.qml` owns one shared State per feature outside `Variants` and creates `layouts/Bar.qml` per physical screen. The layout handles only window geometry, placement, dependency forwarding, and local popup focus; monitor removal/recreation does not reset shared data or duplicate collectors.

The bar includes launcher, workspaces, CPU/memory/disk usage, audio controls, idle control, host-enabled transcription, Wi-Fi settings, Bluetooth status, battery, clock, and session locking. Idle control shares `idle-control` with Super+Shift+I. While any T3 Code thread is running, the `t3-awake` user service (`home/hyprland/t3-awake.py`, enabled with the `t3code` feature) holds a systemd idle inhibitor so hypridle does not lock, blank, or suspend. The bar shows awake and the inhibitor is released when no thread runs. Hover over the battery for approximate time remaining while discharging or time until full while charging. Estimates refresh every 30 seconds and require a nonzero power/current reading. The design does not include media, notification, or system tray widgets.
Idle, audio, and network appear immediately left of the gear. Click idle to toggle between idle timers and keeping the computer awake. Hover over the gear to open the microphone, transcription, dictation, Bluetooth, and Vanta controls.


The clock displays the abbreviated date and 12-hour time, such as `Nov 12 · 11:23am`.

When the bar contents exceed the screen width, scroll over the bar or swipe horizontally to reach the remaining controls. Workspace buttons stay separate from the status controls.

The battery badge sits immediately after disk usage on the left side of the bar.
Click it to open Power and see the charge level, estimated time, and battery watts.
On laptops with firmware power profiles, the panel can select a profile using the
existing passwordless sudo policy. This changes only the firmware profile. TLP
still manages CPU and device settings and can reset the profile when power changes.

With both the laptop panel and the docked LG active, Super+1 through Super+9 and the workspace buttons switch both screens together. Super+Shift+number moves the focused window to that desktop on its current screen and then switches both screens. With the lid closed or the laptop undocked, the numbered shortcuts switch only the active screen and the bar shows native workspaces.

Edit feature presentation and interactions in `features/<feature>/Widget.qml` and data/actions in `State.qml` (network uses `NetworkWidget.qml`, `NetworkState.qml`, and feature-local `NetworkPanel.qml`). Data flows Layout <- Widget <- State <- Process; actions go through State. Network connection/scan data is shared, while popup visibility, selection, password, reveal, and focus are local to each monitor. Credentials use stdin only and clear on send/close/cancel. `shared/Theme.qml` owns colors/fonts; `shared/Badge.qml`, `Label.qml`, and `CommandRunner.qml` supply reusable visuals and independent command runners.

Hover over CPU, memory, or disk badges for details: CPU model/count/usage/load, memory used/available/total, and root filesystem capacity. Each polling State owns its two-second timer and `refresh()`; the shared network scan runs every ten seconds while any popup is open. Both bars highlight the same focused desktop in paired mode. Outside paired mode, bars show all native workspaces and global focus. State survives monitor-widget recreation but a full QML reload reconstructs it.

Run `home/quickshell/config/tests/run` from the repository root for all isolated offscreen behavior checks, or pass `runner`, `helpers`, `core`, `network`, or `layout`. Tests inject fake runners/native workspace/clock sources and set `pollingEnabled: false` before State construction, then call refresh/actions explicitly. The suite also exercises harmless actual processes, QtTest pointer gestures, Theme propagation, and two-widget-set lifetimes; it creates no additional desktop bar and performs no real connectivity/lock/recording actions. `behavior.qml` is the test-only entrypoint.

QML edits hot reload without a rebuild or second `qs` process. Check `journalctl --user -u quickshell.service -b -n 60 --no-pager` for a new `Configuration Loaded` and no QML/import errors; a visible old bar alone is not proof. Restart only a stopped/stuck service or after service-environment changes. Exercise safe desktop interactions and use `hyprctl monitors -j`, `hyprctl layers -j`, and geometry-matched `grim` captures; report unavailable image inspection or physical multi-monitor proof explicitly.

### OMP questions

Press Super+/ to toggle the floating question panel on the focused monitor. Enter asks; Shift+Enter inserts a line. Responses stream as selectable Markdown with HTTP(S) source links. Copy answer copies rendered text. Escape/Close hides without cancelling; Stop cancels the request. New question clears the displayed answer, not saved history.

Follow-up questions reuse the same OMP session and context until you press New question, and the panel shows every question and answer of the conversation. Stop keeps the session. The first question opens a native OMP ACP session pinned to `ccflare/gpt-6-luna` with low thinking effort, regardless of your default model. Normal OMP history stays saved. Tools are limited to web search and HTTP(S) page reads by `features/questions/WebOnly.ts`; this is not an OS sandbox. The service finds `omp` on its PATH; set `QUICKSHELL_OMP` only to override it. Missing executables, protocol errors and deadlines appear in the panel rather than falling back to print mode.

Open History or press Ctrl+H inside the panel to search saved conversations. Search matches question and answer text using all typed words, ignoring case. Use Up/Down and Enter to open a result. Saved answers are read-only and support selection, Copy answer and source links. Return to the current question with Ctrl+H; browsing does not cancel it or replace its answer. History reads the existing JSONL files in `~/.omp/agent/sessions/-/` through a local Bun helper, without a second database. Older panel sessions have no panel marker, so this list also includes other OMP conversations started from your home directory. Repository sessions are not included.

Answers render through `features/questions/Markdown.js`: the vendored `marked` parser produces the HTML subset Qt rich text supports, styled from `shared/Theme.qml` (callout cards for quotes, numbered chips for ordered lists, bordered tables, inline code chips). Source links open in a new Chromium window on the workspace you clicked from. Raw HTML, images and non-HTTP(S) links never reach the view, and the whole answer stays one selectable document. QML's JS engine lacks newer syntax, so `features/questions/vendor/Marked.js` is generated: run `features/questions/vendor/build-marked.sh [version]` to upgrade it (needs network, `npx` and `bun`). Loading it logs about seventeen harmless `usedbeforedeclared` warnings.

Run `home/quickshell/config/tests/run questions questions-errors questions-deadlines questions-transport questions-transport-errors questions-render questions-input questions-markdown questions-history questions-history-ui` for isolated lifecycle, deadlines, process framing, rendering, sanitizing, keyboard, clipboard, history search/loading, native source-link and web-only checks. The complete suite includes these scenarios and a read-only JSONL loader regression check. The screen-lifetime fixture requires Wayland: `QT_QPA_PLATFORM=wayland QUICKSHELL_TEST_SCENARIO=questions-window quickshell --path home/quickshell/config/behavior.qml`.

### Microphone noise suppression

Click the microphone badge beside speaker volume to enable suppression, use raw bypass, choose Light/Balanced/Strong, or restart a failed processor. Select `CleanMicrophone` in the calling app; this feature does not change your system default input. `mic-noise status` reports the processor state. `mic-noise toggle`, `mic-noise preset Balanced`, and `mic-noise restart` provide the same controls from a terminal.

`home/mic-noise/` owns the independent user service and persistent virtual source. FFmpeg processes audio locally with `arnndn`; the three presets blend 50%, 75%, or 100% processed audio. Bypass sends raw microphone audio, not silence or mute. Toggle/preset/source changes restart the FFmpeg stream with a brief interruption while the virtual microphone remains present. Source removal or processor failure produces an error and requires manual restart; there is no automatic retry loop. Do not select a desktop monitor as the physical default source.

On first startup the service downloads the pinned `bd.rnnn` model from [arnndn-models](https://github.com/richardpl/arnndn-models) over HTTPS and verifies SHA-256. It caches the model under `$XDG_CACHE_HOME/mic-noise` and saves settings under `$XDG_STATE_HOME/mic-noise`, defaulting to `~/.cache` and `~/.local/state`. Cached verified weights work offline. The weights are not bundled in the repository or Nix closure. Upstream has no explicit model redistribution license; runtime downloading does not resolve that ambiguity. Audio is streamed only, never saved or uploaded by this feature. Suppression quality and latency depend on the microphone and model; Soundveil-equivalent performance is not claimed.

## Vanta device compliance agent

On x86_64 NixOS, set `vanta: true` under `features:` in
`/etc/nixos/features.yaml` with exactly two spaces of indentation:

```yaml
features:
  vanta: true
```

The flag defaults to false. `modules/vanta.nix` installs the pinned vendor
agent, enables `nix-ld` for its downloaded executables, and starts the root
`vanta.service`. Vanta can update its executables in `/var/vanta`; the pinned
package seeds a fresh installation and replaces them when that package changes.
Systemd tmpfiles creates `/var/vanta` owned by root with mode `0700` before
the service starts.
Vanta officially supports Debian/Ubuntu, not NixOS. Confirm that your
organization accepts the device checks Vanta reports on NixOS.

Create `/etc/vanta.conf` as root with mode `0600`, then edit it with
`sudoedit /etc/vanta.conf`. Use the key, owner email, and region from your
organization's Vanta enrollment instructions:

```json
{
  "AGENT_KEY": "<organization enrollment key>",
  "OWNER_EMAIL": "<work email>",
  "REGION": "<us, eu, or aus>",
  "NEEDS_OWNER": true,
  "ACTIVATION_REQUESTED_NONCE": 1
}
```

Set `ACTIVATION_REQUESTED_NONCE` to the current Unix timestamp in milliseconds
(`date +%s000`). Keep this mutable file outside Git and the Nix store; the agent
stores enrollment state there. Do not use `environment.etc.*.text` for the key.
Run `git add -A && rebuild` after enabling the flag. Without `/etc/vanta.conf`,
systemd skips the service. If you create the file after switching, run
`sudo systemctl start vanta`.

Check `systemctl status vanta`, `sudo vanta-cli status`, and
`sudo vanta-cli check-registration`. Logs are in `journalctl -u vanta`.
Set `vanta: false` and rebuild to stop and remove the service; this keeps
`/etc/vanta.conf` and `/var/vanta` for reenrollment or manual removal.

The Quickshell top bar shows a green shield while `vanta.service` is active and
running, or a yellow shield otherwise. It polls systemd every two seconds without
sudo and hides when the service is not installed. Click the shield to stop or
start the service using the host's passwordless sudo access. Hover for the
service state, action progress, or an action error. Stopping pauses monitoring
but does not disable startup at boot. This indicator does not check enrollment or compliance
results.

## Health dashboard

Set `health-dashboard: true` under `features:` in `/etc/nixos/features.yaml`
to run Grafana and Prometheus for the machine, reachable only on the tailnet.
The flag defaults to false. Follow [docs/health-dashboard.md](docs/health-dashboard.md)
to turn it on and approve its Tailscale node.

## npm global packages

npm global installs are routed into `~/.npm-global` by the dedicated Home Manager
module at `home/npm/default.nix`.

It sets:
- `NPM_GLOBAL=$HOME/.npm-global`
- `NPM_CONFIG_PREFIX=$HOME/.npm-global`
- `PATH+=~/.npm-global/bin`

This keeps ad-hoc npm-installed CLIs in a user-owned prefix instead of mixing them
into the system or relying on distro defaults.

## Use on non-NixOS Linux (home-manager standalone)

CLI/dotfile parts of `home/` work on Ubuntu/Arch/etc. The desktop configuration (Hyprland, Quickshell, Thunar) is managed for NixOS hosts.

```bash
nix run home-manager/master -- switch --flake github:wesbragagt/nixos#wesbragagt
```

## Work Git identity

Repositories under `~/dev/work/` include `~/dev/work/.gitconfig` after the personal
defaults. Create that machine-local file with your work identity and SSH signing
public key path:

```ini
[user]
    name = Your Work Name
    email = you@company.com
    signingKey = ~/.ssh/work_signing_key.pub
```

The matching private key stays in the Bitwarden SSH agent. Other repositories
keep the personal identity and signing key. After applying the Home Manager
configuration, check inside a work repository with
`git config --show-origin --get-regexp '^user\.'`.

## Per-host SSH

The mac uses `~/.ssh/config`:
```
Host nixos-hp
  HostName <ip>
  User wesbragagt
  IdentityFile ~/.ssh/nixos-hp.key
```
Private key lives in the Bitwarden SSH agent; the matching public key is pinned declaratively in `common.nix` via `users.users.wesbragagt.openssh.authorizedKeys.keys`.

Passwordless sudo for `wheel` is set in `common.nix`.

## Headless Bitwarden SSH agent

Linux Home Manager installs the headless agent from
[the pinned fork](https://github.com/wesbragagt/bitwarden-ssh-agent) and the
official `bw` CLI. The service starts with the user session and listens on
`~/.bitwarden-ssh-agent.sock`. Shells, SSH, and Git signing use that socket.

On a host moving from Bitwarden Desktop, close Desktop before starting the
service. The service skips startup while another agent listens on its socket.
On a new Linux host using manual unlock, run these commands in a fresh shell.
Skip the login if the CLI is already signed in.

```bash
bw login --apikey
systemctl --user start bitwarden-ssh-agent
bitwarden-ssh-agent unlock
```

The CLI prompts for the personal API key. Keep plaintext credentials out
of shell history and Git. Import SSH keys to the vault with
`bitwarden-ssh-agent import` if needed. Check the agent and a public key:

```bash
systemctl --user status bitwarden-ssh-agent
ssh-add -l
ssh-add -T ~/.ssh/github_sign_key.pub
```

To check Git SSH signing using the configured key, run:

```bash
git_test_dir=$(mktemp -d)
git init -q "$git_test_dir"
git -C "$git_test_dir" commit --allow-empty -S -m "Verify SSH signing"
awk '{print "test@example.invalid", $1, $2}' ~/.ssh/github_sign_key.pub > "$git_test_dir/allowed_signers"
git -C "$git_test_dir" -c gpg.ssh.allowedSignersFile="$git_test_dir/allowed_signers" verify-commit HEAD
```

Remove the test directory after checking it.

Icebox, iceflake, and macpro each unlock with a systemd credential encrypted for
their user and host. Icebox and iceflake read the API key from SOPS. See
[secrets/README.md](secrets/README.md#bitwarden-credentials) for credential
setup and rotation. Other Linux hosts use manual unlock after the
service starts.

Macpro uses its separate `~/.dotfiles/nixos` configuration. To check automatic
unlock after boot, run `ssh-add -l`. If the agent is locked, manually unlock
through SSH. Its SSH session may lack `XDG_RUNTIME_DIR`, so use:

```bash
ssh -t macpro-nixos 'bitwarden-ssh-agent unlock --control-socket "/run/user/$(id -u)/bitwarden-ssh-agent.ctl"'
```

## Secrets

[Edit or recover the shared SOPS file](secrets/README.md#recover-access-to-the-shared-file)
with an enrolled YubiKey or the encrypted age recovery key and its passphrase.

Icebox and iceflake each require `secrets/secrets.yaml`, their enrolled SSH host key,
and a local master password credential for automatic unlock. Every recipient can decrypt every entry. New hosts can
leave `sopsHostKeyPath = null` and unlock Bitwarden manually.
See [host enrollment](docs/add-another-machine.md#6-add-this-machine-as-a-sops-recipient).
