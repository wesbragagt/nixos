{ pkgs, ... }:
let
  launcher = pkgs.writeShellScriptBin "wow-forever" ''
    export WINEPREFIX="$HOME/Games/wow-forever"
    export PROTONPATH=${pkgs.proton-ge-bin.steamcompattool}
    export __NV_PRIME_RENDER_OFFLOAD=1
    export __GLX_VENDOR_LIBRARY_NAME=nvidia
    export __VK_LAYER_NV_optimus=NVIDIA_only
    export DXVK_FILTER_DEVICE_NAME=NVIDIA
    export VKD3D_FILTER_DEVICE_NAME=NVIDIA
    unset __EGL_VENDOR_LIBRARY_FILENAMES

    executable="$WINEPREFIX/drive_c/Program Files (x86)/Battle.net/Battle.net Launcher.exe"
    if [ ! -f "$executable" ]; then
      executable="$HOME/Downloads/Battle.net-Setup.exe"
    fi
    # umu-run inherits fd 9, so the lock lasts until Battle.net exits.
    lock="''${XDG_RUNTIME_DIR:-/tmp}/wow-forever.lock"
    exec 9>"$lock"
    if ! ${pkgs.util-linux}/bin/flock -n 9; then
      echo "WoW Forever: Battle.net is already running" >&2
      ${pkgs.libnotify}/bin/notify-send "WoW Forever" "Battle.net is already running" || true
      exit 1
    fi
    exec ${pkgs.umu-launcher}/bin/umu-run "$executable" "$@"
  '';
in
{
  home.packages = [ launcher ];
  xdg.desktopEntries.wow-forever = {
    name = "WoW Forever - World of Warcraft - Battle.net";
    exec = "${launcher}/bin/wow-forever";
    categories = [ "Game" ];
    terminal = false;
  };
}
