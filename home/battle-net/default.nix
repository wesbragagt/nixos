{ pkgs, ... }:
let
  launcher = pkgs.writeShellApplication {
    name = "battle-net";
    runtimeInputs = [ pkgs.curl pkgs.umu-launcher ];
    text = ''
      export WINEPREFIX="$HOME/Games/battlenet"
      export GAMEID=umu-battlenet
      export PROTONPATH="${pkgs.proton-ge-bin.steamcompattool}"

      executable="$WINEPREFIX/drive_c/Program Files (x86)/Battle.net/Battle.net Launcher.exe"
      if [[ ! -f "$executable" ]]; then
        cache_dir="''${XDG_CACHE_HOME:-$HOME/.cache}/battle-net"
        mkdir -p "$cache_dir"
        executable="$cache_dir/Battle.net-Setup.exe"
        curl --fail --location --output "$executable" \
          'https://www.battle.net/download/getInstallerForGame?os=win&version=LIVE&gameProgram=BATTLENET_APP'
        exec umu-run "$executable"
      fi

      if (($#)); then
        executable="$WINEPREFIX/drive_c/Program Files (x86)/Battle.net/Battle.net.exe"
        exec umu-run "$executable" "$@"
      fi

      exec umu-run "$executable"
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
    exec = ''${launcher}/bin/battle-net "--exec=launch WoWF"'';
    icon = "applications-games";
    categories = [ "Game" ];
  };
}
