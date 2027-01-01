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
  t3codeEnabled = (hostProfile.features or { }).t3code or true;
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
    bind = $mod SHIFT, BackSpace, exec, quickshell ipc --path "$HOME/.config/quickshell" call wallpaper toggle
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
    ${lib.optionalString (hostProfile.features.t3code or true) "exec-once = [workspace 7 silent] t3code-desktop"}
    exec-once = [workspace 8 silent] obsidian
    exec-once = wl-paste --watch cliphist store
${wirelessAutostartLine}    exec-once = nwg-dock-hyprland -p bottom -lp end -i 36 -c $menu -r
    exec-once = blueman-applet
    exec-once = swww-daemon

    ${if isLaptop then "source = ${config.xdg.configHome}/hypr/monitors.conf" else "monitor = ,preferred,auto,1,bitdepth,10"}
    render {
      cm_fs_passthrough = 2
    }

    windowrulev2 = float, class:^(bookmark-editor)$
    windowrulev2 = center, class:^(bookmark-editor)$
    windowrulev2 = tile, class:^(steam_app_default)$, title:^(Battle[.]net)$
    windowrulev2 = nomaxsize, class:^(steam_app_battlenet)$, title:^Battle[.]net( Login)?$
    windowrulev2 = tile, class:^(steam_app_battlenet)$, title:^Battle[.]net( Login)?$
    # The battle-net launcher runs inside gamescope, so its window class is gamescope.
    windowrulev2 = workspace 9, class:^(gamescope)$
    # Gamescope renders at the monitor size; fullscreen keeps it unscaled so clicks land under the cursor.
    windowrulev2 = fullscreen, class:^(gamescope)$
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
    t3_marker="''${XDG_RUNTIME_DIR:-/run/user/$(id -u)}/t3-awake.lock"

    is_active() {
      ${pkgs.systemd}/bin/systemctl --user is-active --quiet "$service"
    }

    # The marker holds the inhibitor pid and can outlive it. /proc/<pid>/exe is also gone for zombies.
    t3_holding() {
      [[ -e "$t3_marker" ]] && [[ -e "/proc/$(<"$t3_marker")/exe" ]] && ${pkgs.systemd}/bin/systemctl --user is-active --quiet t3-awake.service
    }

    print_status() {
      if t3_holding; then
        text="☕ awake"
        class="inhibited"
        tooltip=$'T3 Code threads are running\nIdle is blocked until they finish.'
      elif is_active; then
        text="💤 idle"
        class="enabled"
        tooltip=$'Idle enabled\nConfigured idle timers can run.\nClick or press Super+Shift+I to keep awake.'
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
          if t3_holding; then
            ${pkgs.libnotify}/bin/notify-send "Idle enabled" "Timers resume when T3 Code threads finish." || true
          else
            ${pkgs.libnotify}/bin/notify-send "Idle enabled" "Configured idle timers are active." || true
          fi
        fi
        print_status
        ;;
      *)
        echo "Usage: idle-control [status|toggle]" >&2
        exit 2
        ;;
    esac
  '';
  t3Awake = pkgs.writeShellApplication {
    name = "t3-awake";
    runtimeInputs = [ pkgs.python3 pkgs.systemd pkgs.coreutils config.wayland.windowManager.hyprland.finalPackage ];
    text = ''exec python3 ${./t3-awake.py}'';
  };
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

    ${lib.optionalString ((hostProfile.name or "") == "icebox") ''
      # T3 Code retains completed runs and ready sessions in its database.
      t3_db="''${T3CODE_HOME:-$HOME/.t3}/userdata/statev2.sqlite"
      if ! t3_active=$(${pkgs.sqlite}/bin/sqlite3 -batch -readonly -init /dev/null "$t3_db" <<'SQL'
    WITH live_threads AS (
      SELECT thread_id, active_provider_thread_id, archived_at
      FROM orchestration_v2_projection_threads
      WHERE deleted_at IS NULL
    )
    SELECT EXISTS (
      SELECT 1 FROM orchestration_v2_projection_runs AS run
      JOIN live_threads AS thread USING (thread_id)
      WHERE run.status IN ('preparing', 'starting', 'running', 'waiting')
        OR (run.status = 'queued' AND thread.archived_at IS NULL
            AND json_extract(run.payload_json, '$.queueHeld') IS NOT 1)
      UNION ALL
      SELECT 1 FROM orchestration_v2_projection_provider_threads AS provider
      JOIN live_threads AS thread USING (thread_id)
      WHERE (thread.active_provider_thread_id IS NULL
             OR provider.provider_thread_id = thread.active_provider_thread_id)
        AND json_array_length(provider.payload_json, '$.pendingBackgroundTasks') > 0
      UNION ALL
      SELECT 1 FROM orchestration_v2_projection_turn_items AS item
      JOIN live_threads AS thread USING (thread_id)
      LEFT JOIN orchestration_v2_projection_runs AS run USING (run_id)
      WHERE item.type IN ('command_execution', 'dynamic_tool', 'subagent')
        AND item.status IN ('pending', 'running', 'waiting')
        AND (item.run_id IS NULL OR run.status <> 'rolled_back')
        AND NOT (item.type = 'dynamic_tool'
                 AND json_extract(item.payload_json, '$.input.persistent') IS 1)
    );
    SQL
      ); then
        ${pkgs.systemd}/bin/systemd-cat -t hypridle-suspend-if-no-ssh echo "Skipping idle suspend: could not check T3 Code activity"
        exit 0
      elif [[ "$t3_active" != 0 ]]; then
        ${pkgs.systemd}/bin/systemd-cat -t hypridle-suspend-if-no-ssh echo "Skipping idle suspend: T3 Code work active"
        exit 0
      fi
    ''}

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

  systemd.user.services.t3-awake = lib.mkIf t3codeEnabled {
    Unit = {
      Description = "Hold an idle inhibitor while T3 Code threads run";
      PartOf = [ "hyprland-session.target" ];
      After = [ "hyprland-session.target" ];
    };
    Service = {
      ExecStart = "${t3Awake}/bin/t3-awake";
      Restart = "on-failure";
    };
    Install.WantedBy = [ "hyprland-session.target" ];
  };

  services.hypridle = {
    enable = true;
    settings = {
      general = {
        lock_cmd = "pidof hyprlock || systemctl --user start hyprlock.service";
        after_sleep_cmd = "hyprctl dispatch dpms on";
        ignore_dbus_inhibit = false;
      } // lib.optionalAttrs (hypridle.lockTimeout != null) {
        before_sleep_cmd = "loginctl lock-session";
      };

      listener = lib.optionals (hypridle.lockTimeout != null) [
        {
          timeout = hypridle.lockTimeout;
          on-timeout = "loginctl lock-session";
        }
      ] ++ [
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
