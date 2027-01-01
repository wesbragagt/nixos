{ pkgs, ... }:
let
  launchWow = pkgs.writeText "launch-wow.bat" (
    builtins.replaceStrings [ "\n" ] [ "\r\n" ] (builtins.readFile ./launch-wow.bat)
  );
  launchWowWin = "Z:" + builtins.replaceStrings [ "/" ] [ "\\" ] (toString launchWow);
  launcher = pkgs.writeShellApplication {
    name = "battle-net";
    runtimeInputs = [ pkgs.curl pkgs.gamescope pkgs.jq pkgs.umu-launcher pkgs.util-linux ];
    text = ''
      # Battle.net and WoW share one wineserver per prefix, so only one session may run.
      # The lock fd stays open through exec gamescope, so the lock lasts for the session.
      exec 9>"$XDG_RUNTIME_DIR/battle-net.lock"
      if ! flock -n 9; then
        hyprctl dispatch focuswindow "class:^(gamescope)$"
        exit 0
      fi

      export WINEPREFIX="$HOME/Games/battlenet"
      export GAMEID=umu-battlenet
      export PROTONPATH="${pkgs.proton-ge-bin.steamcompattool}"
      # Battle.net's embedded Chromium flickers white under Hyprland's XWayland; gamescope's own XWayland renders it cleanly.
      read -r width height < <(hyprctl monitors -j | jq -r '.[] | select(.focused) | "\(.width) \(.height)"')
      run() { exec gamescope -W "$width" -H "$height" -- umu-run "$@"; }

      executable="$WINEPREFIX/drive_c/Program Files (x86)/Battle.net/Battle.net Launcher.exe"
      if [[ ! -f "$executable" ]]; then
        cache_dir="''${XDG_CACHE_HOME:-$HOME/.cache}/battle-net"
        mkdir -p "$cache_dir"
        executable="$cache_dir/Battle.net-Setup.exe"
        curl --fail --location --output "$executable" \
          'https://www.battle.net/download/getInstallerForGame?os=win&version=LIVE&gameProgram=BATTLENET_APP'
        run "$executable"
      fi

      if [[ "''${1:-}" == wow ]]; then
        run "$WINEPREFIX/drive_c/windows/system32/cmd.exe" /c '${launchWowWin}'
      fi

      run "$executable"
    '';
  };
in
{
  home.packages = [ launcher ];
  xdg.desktopEntries.battle-net = {
    name = "Battle.net";
    exec = "${launcher}/bin/battle-net";
    icon = "applications-games";
    categories = [ "Game" ];
  };
  xdg.desktopEntries.wow-forever = {
    name = "World of Warcraft: Forever";
    exec = "${launcher}/bin/battle-net wow";
    icon = "applications-games";
    categories = [ "Game" ];
  };
}
