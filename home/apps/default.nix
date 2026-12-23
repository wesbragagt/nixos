{
  pkgs,
  config,
  repoRoot,
  ...
}:
let
  footConfig = "${repoRoot}/home/apps/foot.ini";
  workmuxConfig = "${repoRoot}/home/apps/workmux.yaml";
in
{
  home.packages = [ pkgs.moonlight-qt ];

  programs.foot.enable = true;
  programs.kitty = {
    enable = true;
    extraConfig = builtins.readFile ./kitty.conf;
  };
  programs.wezterm.enable = true;

  programs.obsidian = {
    enable = true;
    vaults."notes-live-sync" = {
      target = "notes-live-sync";
    };
  };

  home.file.".cache/nwg-dock-pinned".text = ''
    foot
    zen-beta
    thunar
  '';

  xdg.mimeApps = {
    enable = true;
    defaultApplications = {
      "text/html" = "chromium-focused.desktop";
      "application/xhtml+xml" = "chromium-focused.desktop";
      "x-scheme-handler/http" = "chromium-focused.desktop";
      "x-scheme-handler/https" = "chromium-focused.desktop";
      "x-scheme-handler/about" = "chromium-focused.desktop";
      "x-scheme-handler/unknown" = "chromium-focused.desktop";
      "image/jpeg" = "imv.desktop";
      "image/png" = "imv.desktop";
      "image/gif" = "imv.desktop";
      "image/webp" = "imv.desktop";
      "image/bmp" = "imv.desktop";
      "image/tiff" = "imv.desktop";
      "image/svg+xml" = "imv.desktop";
      "video/mp4" = "mpv.desktop";
      "video/x-matroska" = "mpv.desktop";
      "video/webm" = "mpv.desktop";
      "video/quicktime" = "mpv.desktop";
      "video/x-msvideo" = "mpv.desktop";
      "video/x-flv" = "mpv.desktop";
    };
  };

  xdg.dataFile."applications/rofi-bookmarks.desktop".text = ''
    [Desktop Entry]
    Type=Application
    Name=Bookmarks
    Comment=Open a bookmark from bookmarks.md in the default browser
    Exec=quickshell-launcher bookmarks
    Icon=bookmarks-organize
    Terminal=false
    Categories=Utility;
  '';

  xdg.dataFile."applications/calculator.desktop".text = ''
    [Desktop Entry]
    Type=Application
    Name=Calculator
    Comment=Evaluate expressions and reuse saved results
    Exec=quickshell-launcher calculator
    Icon=accessories-calculator
    Terminal=false
    Categories=Utility;Calculator;
    Keywords=calc;calculator;math;
  '';

  xdg.dataFile."applications/emoji-picker.desktop".text = ''
    [Desktop Entry]
    Type=Application
    Name=Emoji Picker
    Comment=Search for an emoji and copy it to the clipboard
    Exec=quickshell-launcher emoji
    Icon=face-smile
    Terminal=false
    Categories=Utility;
    Keywords=emoji;emoticon;smiley;
  '';

  xdg.dataFile."applications/colorpicker.desktop".text = ''
    [Desktop Entry]
    Type=Application
    Name=ColorPicker
    Comment=Inspect a color from the screen
    Exec=quickshell ipc --path ${config.xdg.configHome}/quickshell call colorpicker pick
    Icon=applications-graphics
    Terminal=false
    Categories=Utility;Graphics;
    Keywords=color;colour;hex;rgb;hsl;
  '';

  xdg.dataFile."applications/wallpaper-picker.desktop".text = ''
    [Desktop Entry]
    Type=Application
    Name=Wallpaper Picker
    Comment=Choose a desktop wallpaper
    Exec=quickshell ipc --path ${config.xdg.configHome}/quickshell call wallpaper toggle
    Icon=preferences-desktop-wallpaper
    Terminal=false
    Categories=Utility;Graphics;
    Keywords=wallpaper;background;
  '';

  xdg.configFile = {
    "foot/foot.ini".source = config.lib.file.mkOutOfStoreSymlink footConfig;
    "workmux/config.yaml".source = config.lib.file.mkOutOfStoreSymlink workmuxConfig;
    "swappy/config".text = ''
      [Default]
      early_exit=true
      auto_save=true
      save_dir=$HOME/Screenshots
    '';
  };
}
