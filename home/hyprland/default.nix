{
  pkgs,
  lib,
  config,
  repoRoot,
  hostProfile ? { },
  ...
}:
let
  isLaptop = hostProfile.isLaptop or false;
  transcribeEnabled = hostProfile.features.transcribe or false;
  dictateEnabled = hostProfile.features.dictate or false;
  hasWireless = hostProfile.hasWireless or false;
  hypridle = {
    lockTimeout = 3600;
    dpmsTimeout = 330;
    suspendTimeout = null;
    suspendRequiresNoSsh = false;
  }
  // (hostProfile.hypridle or { });
  wirelessAutostartLine = lib.optionalString hasWireless "    exec-once = nm-applet --indicator\n";
  hyprlandConfigText = ''
    exec-once = dbus-update-activation-environment --systemd DISPLAY HYPRLAND_INSTANCE_SIGNATURE WAYLAND_DISPLAY XDG_CURRENT_DESKTOP && systemctl --user stop hyprland-session.target && systemctl --user start hyprland-session.target

    $browser = zen-beta
    $menu = quickshell-launcher
    $mod = SUPER
    $term = kitty

    animations {
      bezier = subtle, 0.16, 1, 0.3, 1
      animation = windows, 1, 5, subtle
      animation = windowsOut, 1, 5, subtle, slide
      animation = border, 1, 6, subtle
      animation = fade, 1, 6, subtle
      animation = workspaces, 1, 5, subtle, fade
      enabled = true
    }

    cursor {
      no_hardware_cursors = true
    }

    decoration {
      active_opacity = 1.0
      inactive_opacity = 1.0

      blur {
        enabled = true
        size = 6
        passes = 3
        ignore_opacity = true
      }

      shadow {
        color = rgba(00000066)
        color_inactive = rgba(00000022)
        enabled = true
        range = 18
        render_power = 3
      }

      rounding = 8
    }

    general {
      border_size = 2
      col.active_border = rgba(cba6f755)
      col.inactive_border = rgba(00000000)
      gaps_in = 5
      gaps_out = 10
      layout = dwindle
    }

    input {
      scroll_factor = 0.6
      emulate_discrete_scroll = 1

      touchpad {
        disable_while_typing = true
        natural_scroll = false
        scroll_factor = 0.7
      }

      # DBeaver/Eclipse SWT dialogs can close when Hyprland moves focus on hover.
      # Keep focus click-driven so modal dialogs do not lose focus just because
      # the pointer crosses back to the parent window.
      follow_mouse = 0
      float_switch_override_focus = 0
      mouse_refocus = 0
      kb_layout = us
      repeat_delay = 400
      repeat_rate = 40
    }

    bind = $mod, T, exec, $term
    bind = $mod, B, exec, $browser
    bind = $mod SHIFT, B, exec, edit-bookmarks
    bind = $mod, E, exec, thunar
    bind = $mod, Q, killactive,
    bind = $mod, M, exec, quickshell-launcher bookmarks
    bind = $mod SHIFT, M, exec, edit-bookmarks
    bind = $mod, Space, exec, $menu
    bind = $mod, slash, exec, quickshell ipc --path "$HOME/.config/quickshell" call questions toggle
    bind = $mod, Escape, exec, loginctl lock-session
    bind = $mod, F, fullscreen,
    bind = $mod, V, exec, quickshell-launcher clipboard
    bind = $mod, N, exec, agent-notify --open-latest
    bind = $mod SHIFT, V, togglefloating,
    bind = $mod, H, movefocus, l
    bind = $mod, L, movefocus, r
    bind = $mod, K, movefocus, u
    bind = $mod, J, movefocus, d
    bindm = $mod, mouse:272, movewindow
    bindm = $mod, mouse:273, resizewindow
    ${lib.concatMapStringsSep "\n" (n:
      let desktop = toString n; in
      if isLaptop then ''
        bind = $mod, ${desktop}, exec, ${pairedWorkspace}/bin/paired-workspace switch ${desktop}
        bind = $mod SHIFT, ${desktop}, exec, ${pairedWorkspace}/bin/paired-workspace move ${desktop}
      '' else ''
        bind = $mod, ${desktop}, workspace, ${desktop}
        bind = $mod SHIFT, ${desktop}, movetoworkspace, ${desktop}
      ''
    ) (lib.range 1 9)}
    bind = $mod SHIFT, BackSpace, exec, waypaper
    bind = $mod SHIFT, P, exec, grim -g "$(slurp -d)" - | swappy -f -
    bind = $mod SHIFT, R, exec, wf-record
    bind = $mod SHIFT, T, exec, wf-record-region
    bind = $mod SHIFT, I, exec, idle-control toggle
    ${lib.optionalString transcribeEnabled "bind = $mod SHIFT, U, exec, transcribe toggle"}
    ${lib.optionalString dictateEnabled "bind = $mod, D, exec, dictate start"}
    ${lib.optionalString dictateEnabled "bindr = $mod, D, exec, dictate stop"}
    ${lib.optionalString isLaptop "bindl = , switch:on:Lid Switch, exec, ${closeDockedLid}"}
    ${lib.optionalString isLaptop "bindl = , switch:off:Lid Switch, exec, ${kanshictl} switch docked-lg"}
    bind = $mod SHIFT, l, exec, kill -35 $(pgrep -fo nwg-dock)

    bindel = , XF86AudioRaiseVolume, exec, wpctl set-volume -l 1.0 @DEFAULT_AUDIO_SINK@ 5%+
    bindel = , XF86AudioLowerVolume, exec, wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-
    bindel = , XF86AudioMute, exec, wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle
    bindel = , F8, exec, wpctl set-volume -l 1.0 @DEFAULT_AUDIO_SINK@ 5%+
    bindel = , F7, exec, wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-
    bindel = , F6, exec, wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle

    env = XCURSOR_THEME,capitaine-cursors
    env = XCURSOR_SIZE,24

    exec-once = [workspace 1 silent] foot
    exec-once = [workspace 2 silent] zen-beta
    exec-once = [workspace 5 silent] bitwarden
    exec-once = [workspace 8 silent] obsidian
    exec-once = wl-paste --watch cliphist store
${wirelessAutostartLine}    exec-once = nwg-dock-hyprland -p bottom -lp end -i 36 -c $menu -r
    exec-once = swaync
    exec-once = blueman-applet
    exec-once = swww-daemon

    ${if isLaptop then "source = ${config.xdg.configHome}/hypr/monitors.conf" else "monitor = ,preferred,auto,1,bitdepth,10"}
    render {
      cm_fs_passthrough = 2
    }

    windowrulev2 = float, class:^(waypaper)$
    windowrulev2 = size 900 600, class:^(waypaper)$
    windowrulev2 = center, class:^(waypaper)$
    windowrulev2 = animation fade, class:^(waypaper)$
    windowrulev2 = opacity 0.7 0.7, class:^(waypaper)$
    windowrulev2 = float, class:^(bookmark-editor)$
    windowrulev2 = center, class:^(bookmark-editor)$
    windowrulev2 = tile, class:^(steam_app_default)$, title:^(Battle[.]net)$
  '';
  reloadHyprland = ''
    (
      XDG_RUNTIME_DIR=''${XDG_RUNTIME_DIR:-/run/user/$(id -u)}
      if [[ -d "/tmp/hypr" || -d "$XDG_RUNTIME_DIR/hypr" ]]; then
        mapfile -t instances < <(${config.wayland.windowManager.hyprland.finalPackage}/bin/hyprctl instances -j | jq ".[].instance" -r)

        for i in "''${instances[@]}"; do
          ${config.wayland.windowManager.hyprland.finalPackage}/bin/hyprctl -i "$i" reload config-only
        done

        if [[ "''${#instances[@]}" -gt 0 ]]; then
          systemctl --user restart quickshell.service || true
        fi
      fi
    )
  '';
  idleControl = pkgs.writeShellScriptBin "idle-control" ''
    set -euo pipefail

    service="hypridle.service"

    is_active() {
      ${pkgs.systemd}/bin/systemctl --user is-active --quiet "$service"
    }

    print_status() {
      if is_active; then
        text="💤 idle"
        class="enabled"
        tooltip=$'Idle enabled\nLock, screen-off, and suspend timers can run.\nClick or press Super+Shift+I to keep awake.'
      else
        text="☕ awake"
        class="inhibited"
        tooltip=$'Idle disabled\nThis computer will stay awake until idle is re-enabled.\nClick or press Super+Shift+I to allow idle again.'
      fi

      ${pkgs.jq}/bin/jq -cn \
        --arg text "$text" \
        --arg class "$class" \
        --arg tooltip "$tooltip" \
        '{ text: $text, class: $class, tooltip: $tooltip }'
    }

    case "''${1:-status}" in
      status)
        print_status
        ;;
      toggle)
        if is_active; then
          ${pkgs.systemd}/bin/systemctl --user stop "$service"
          ${config.wayland.windowManager.hyprland.finalPackage}/bin/hyprctl dispatch dpms on >/dev/null 2>&1 || true
          ${pkgs.libnotify}/bin/notify-send "Idle disabled" "This computer will stay awake." || true
        else
          ${pkgs.systemd}/bin/systemctl --user start "$service"
          ${pkgs.libnotify}/bin/notify-send "Idle enabled" "Lock, screen-off, and suspend timers are active." || true
        fi
        print_status
        ;;
      *)
        echo "Usage: idle-control [status|toggle]" >&2
        exit 2
        ;;
    esac
  '';
  suspendIfNoSsh = pkgs.writeShellScriptBin "suspend-if-no-ssh" ''
    set -euo pipefail

    has_ssh_session=0
    while read -r session_id _; do
      [[ -n "$session_id" ]] || continue
      session_props="$(${pkgs.systemd}/bin/loginctl show-session "$session_id" -p Remote -p Service --no-pager 2>/dev/null || true)"
      if grep -qx 'Remote=yes' <<< "$session_props" || grep -qx 'Service=sshd' <<< "$session_props"; then
        has_ssh_session=1
        break
      fi
    done < <(${pkgs.systemd}/bin/loginctl list-sessions --no-legend 2>/dev/null || true)

    if [[ "$has_ssh_session" -eq 1 ]]; then
      ${pkgs.systemd}/bin/systemd-cat -t hypridle-suspend-if-no-ssh echo "Skipping idle suspend: SSH session active"
      exit 0
    fi

    ${pkgs.systemd}/bin/systemctl suspend
  '';
  suspendCommand =
    if hypridle.suspendRequiresNoSsh then
      "${suspendIfNoSsh}/bin/suspend-if-no-ssh"
    else
      "systemctl suspend";
  restartBar = "${pkgs.systemd}/bin/systemctl --user restart quickshell.service";
  kanshictl = "${config.services.kanshi.package}/bin/kanshictl";
  lgMonitor = "LG Electronics LG ULTRAGEAR 411MXXQ3K634";
  lgMode = "2560x1440@164.96";
  hyprctl = "${config.wayland.windowManager.hyprland.finalPackage}/bin/hyprctl";
  pairedWorkspace = pkgs.writeShellApplication {
    name = "paired-workspace";
    runtimeInputs = [ config.wayland.windowManager.hyprland.finalPackage pkgs.jq pkgs.util-linux ];
    runtimeEnv.PAIRED_WORKSPACE_LG = lgMonitor;
    text = builtins.readFile ./paired-workspace.sh;
  };
  lgUnmirror = ''${hyprctl} keyword monitor "desc:${lgMonitor},${lgMode},0x-1440,1,mirror,none"'';
  closeDockedLid = pkgs.writeShellScript "close-docked-lid" ''
    set -e
    monitors=$(${hyprctl} -j monitors all)
    ${pkgs.jq}/bin/jq -e --arg lg "${lgMonitor}" 'any(.[]; .description == $lg)' <<< "$monitors" >/dev/null || exit 0
    workspace=$(${pkgs.jq}/bin/jq -r '.[] | select(.name == "eDP-1" and (.disabled | not)) | .activeWorkspace | if .id > 0 then .id else "name:" + .name end' <<< "$monitors")

    # Unmirror first so Hyprland has an independent output to move the workspaces to.
    ${lgUnmirror}
    ${kanshictl} switch docked-lg-lid-closed
    if [[ -n "$workspace" ]]; then
      ${hyprctl} dispatch focusworkspaceoncurrentmonitor "$workspace"
    fi
  '';
in
{
  home.packages = with pkgs; [
    hyprlock
    idleControl
  ];
  systemd.user.services.quickshell.Service.Environment = lib.mkIf isLaptop [
    ''"PAIRED_WORKSPACE_LG=${lgMonitor}"''
    "PAIRED_WORKSPACE_BIN=${pairedWorkspace}/bin/paired-workspace"
  ];

  xdg.configFile."hypr/hyprlock.conf" = {
    text = builtins.readFile ./hyprlock.conf;
  };

  xdg.configFile."hypr/monitors.conf" = lib.mkIf isLaptop {
    source = config.lib.file.mkOutOfStoreSymlink "${repoRoot}/home/hyprland/monitors.conf";
  };

  xdg.configFile."hypr/hyprland.conf" = lib.mkForce {
    text = hyprlandConfigText;
    onChange = reloadHyprland;
  };

  services.hyprsunset = {
    enable = true;
    systemdTarget = "hyprland-session.target";
    settings = {
      profile = [
        {
          time = "7:30";
          identity = true;
        }
        {
          time = "19:00";
          temperature = 5000;
        }
        {
          time = "21:00";
          temperature = 3800;
        }
      ];
    };
  };

  # Docked layouts change on hotplug; match the LG by description because dock port names (DP-13) shift.
  # Hyprland leaves layer surfaces at the old monitor position after kanshi moves an output, so the bar restarts.
  services.kanshi = lib.mkIf isLaptop {
    enable = true;
    systemdTarget = "hyprland-session.target";
    settings = [
      {
        profile.name = "laptop";
        profile.outputs = [
          {
            criteria = "eDP-1";
            status = "enable";
            position = "0,0";
          }
        ];
        profile.exec = [ restartBar ];
      }
      {
        profile.name = "docked-lg";
        profile.outputs = [
          {
            criteria = lgMonitor;
            mode = "${lgMode}Hz";
            scale = 1.0;
            position = "0,-1440";
          }
          {
            criteria = "eDP-1";
            status = "enable";
            position = "0,0";
          }
        ];
        profile.exec = [ ''if grep -qs closed /proc/acpi/button/lid/*/state; then ${closeDockedLid}; else ${lgUnmirror} && ${pairedWorkspace}/bin/paired-workspace sync; ${restartBar}; fi'' ];
      }
      {
        # Listed after docked-lg so hotplug picks the open-lid layout; only the lid binds select it.
        profile.name = "docked-lg-lid-closed";
        profile.outputs = [
          {
            criteria = lgMonitor;
            mode = "${lgMode}Hz";
            scale = 1.0;
            position = "0,0";
          }
          {
            criteria = "eDP-1";
            status = "disable";
          }
        ];
        profile.exec = [ restartBar ];
      }
    ];
  };

  systemd.user.services.hyprlock = {
    Unit.Description = "Hyprland screen locker";
    Service = {
      ExecStart = "${pkgs.hyprlock}/bin/hyprlock";
      Slice = "session.slice";
    };
  };

  services.hypridle = {
    enable = true;
    settings = {
      general = {
        lock_cmd = "pidof hyprlock || systemctl --user start hyprlock.service";
        before_sleep_cmd = "loginctl lock-session";
        after_sleep_cmd = "hyprctl dispatch dpms on";
        ignore_dbus_inhibit = false;
      };

      listener = [
        {
          timeout = hypridle.lockTimeout;
          on-timeout = "loginctl lock-session";
        }
        {
          timeout = hypridle.dpmsTimeout;
          on-timeout = "hyprctl dispatch dpms off";
          on-resume = "hyprctl dispatch dpms on";
        }
      ]
      ++ lib.optionals (hypridle.suspendTimeout != null) [
        {
          timeout = hypridle.suspendTimeout;
          on-timeout = suspendCommand;
        }
      ];
    };
  };

  xdg.portal.extraPortals = [ pkgs.xdg-desktop-portal-gtk ];

  wayland.windowManager.hyprland = {
    enable = true;

    # Keep Home Manager's Hyprland session wiring enabled while the actual
    # config file is generated here.
    extraConfig = "# managed via xdg.configFile.\"hypr/hyprland.conf\"";
  };
}
