{
  pkgs,
  lib,
  config,
  repoRoot,
  hostProfile ? { },
  ...
}:
let
  launcher = pkgs.writeShellScriptBin "quickshell-launcher" ''
    exec ${lib.getExe config.programs.quickshell.package} ipc --path ${lib.escapeShellArg "${config.xdg.configHome}/quickshell"} call launcher open "''${1:-apps}"
  '';
  appsHelper = import ./launcher-apps.nix { inherit pkgs; };
  clipboardHelper = pkgs.callPackage ./clipboard-helper.nix { };
  emojiData = import ./emoji-data.nix { inherit pkgs; };
  calculatorHelper = pkgs.writeShellScriptBin "launcher-calculator" ''
    exec ${pkgs.python3}/bin/python3 ${./calculator/calculator.py} "$@"
  '';
in
{
  imports = [ ../mic-noise ];
  programs.quickshell = {
    enable = true;
    systemd = {
      enable = true;
      target = "hyprland-session.target";
    };
  };

  home.packages = with pkgs; [
    networkmanager
    bluez
    wireplumber
    pavucontrol
    hyprpicker
    launcher
  ];

  xdg.configFile."quickshell".source =
    config.lib.file.mkOutOfStoreSymlink "${repoRoot}/home/quickshell/config";

  systemd.user.services.quickshell = {
    Unit.PartOf = [ "hyprland-session.target" ];
    Service = {
      Environment = [
        "COLORPICKER_BIN=${pkgs.hyprpicker}/bin/hyprpicker"
        "QUICKSHELL_APPS_BIN=${appsHelper}/bin/launcher-apps"
        "QUICKSHELL_CLIPBOARD_HELPER=${clipboardHelper}/bin/quickshell-clipboard"
        "QUICKSHELL_EMOJI_DATA=${emojiData}/share/launcher-emoji/all_emojis.txt"
        "LAUNCHER_CALCULATOR_BIN=${calculatorHelper}/bin/launcher-calculator"
        "LAUNCHER_QALC=${pkgs.libqalculate}/bin/qalc"
        "QT_PLUGIN_PATH=${pkgs.qt6.qtimageformats}/${pkgs.qt6.qtbase.qtPluginPrefix}"
        "QUICKSHELL_TRANSCRIBE=${if hostProfile.features.transcribe or false then "1" else "0"}"
        "QUICKSHELL_DICTATE=${if hostProfile.features.dictate or false then "1" else "0"}"
        "LC_ALL=C.UTF-8"
      ];
      RestartSec = 1;
    };
  };
}
