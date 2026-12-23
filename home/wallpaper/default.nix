{
  lib,
  pkgs,
  hostProfile ? { },
  ...
}:
let
  colorCycleWallpapers = hostProfile.features.color-cycle-wallpapers or false;
  python = pkgs.python3.withPackages (ps: [
    ps.pygobject3
    ps.pycairo
  ]);
  previewPython = pkgs.python3.withPackages (ps: [ ps.pillow ]);
  wallpaperList = pkgs.writeShellApplication {
    name = "wallpaper-list";
    runtimeInputs = [ (if colorCycleWallpapers then previewPython else pkgs.python3) ];
    text = ''
      exec python3 ${./catalog.py} ${lib.optionalString colorCycleWallpapers "--animated"}
    '';
  };
  wallpaperPreview = pkgs.writeShellApplication {
    name = "wallpaper-preview";
    runtimeInputs = [
      previewPython
      pkgs.nodejs
      pkgs.chromium
    ];
    text = ''
      if [[ $# != 1 ]]; then
        echo 'Usage: wallpaper-preview PATH' >&2
        exit 1
      fi
      exec node ${./preview.mjs} "$1" ${./catalog.py}
    '';
  };
  livingwall = pkgs.stdenvNoCC.mkDerivation {
    name = "livingwall";
    dontUnpack = true;
    nativeBuildInputs = [
      pkgs.gobject-introspection
      pkgs.wrapGAppsHook3
    ];
    buildInputs = [
      pkgs.gtk3
      pkgs.gtk-layer-shell
      pkgs.webkitgtk_4_1
    ];
    installPhase = ''
      mkdir -p "$out/bin"
      makeWrapper ${python}/bin/python3 "$out/bin/livingwall" \
        --add-flags "${./livingwall.py}"
    '';
  };
  wallpaperSet = pkgs.writeShellApplication {
    name = "wallpaper-set";
    runtimeInputs = [
      pkgs.coreutils
      pkgs.swww
      pkgs.util-linux
    ]
    ++ lib.optional colorCycleWallpapers pkgs.systemd;
    text = ''
      if [[ $# != 1 || ! -f "$1" ]]; then
        echo 'Usage: wallpaper-set PATH' >&2
        exit 1
      fi

      wallpaper="$(realpath -- "$1")"
      exec 9>"$XDG_RUNTIME_DIR/wallpaper-set.lock"
      flock 9

      case "''${wallpaper,,}" in
        *.html|*.htm)
          ${
            if colorCycleWallpapers then
              ''
                selection="$XDG_RUNTIME_DIR/livingwall-path"
                printf '%s' "$wallpaper" > "$selection.tmp"
                mv -f -- "$selection.tmp" "$selection"
                systemctl --user restart livingwall.service
              ''
            else
              ''
                echo 'HTML wallpapers require the color-cycle-wallpapers feature' >&2
                exit 1
              ''
          }
          ;;
        *)
          swww img "$wallpaper" \
            --transition-type random \
            --transition-duration 2 \
            --transition-fps 60 \
            --transition-step 90
          ${lib.optionalString colorCycleWallpapers "systemctl --user stop livingwall.service"}
          ;;
      esac
    '';
  };
  wallpaperRandom = pkgs.writeShellApplication {
    name = "wallpaper-random";
    runtimeInputs = [
      pkgs.findutils
      pkgs.swww
      wallpaperSet
    ];
    text = ''
      wallpaper_dir="$HOME/Wallpapers"

      if [[ ! -d "$wallpaper_dir" ]]; then
        exit 0
      fi

      mapfile -d $'\0' wallpapers < <(
        find "$wallpaper_dir" -type f \
          \( \
            -iname '*.avif' -o \
            -iname '*.bmp' -o \
            -iname '*.gif' -o \
            ${lib.optionalString colorCycleWallpapers "-iname '*.htm' -o -iname '*.html' -o"} \
            -iname '*.jpeg' -o \
            -iname '*.jpg' -o \
            -iname '*.png' -o \
            -iname '*.pnm' -o \
            -iname '*.svg' -o \
            -iname '*.tga' -o \
            -iname '*.tiff' -o \
            -iname '*.webp' \
          \) \
          -print0
      )

      if (( ''${#wallpapers[@]} == 0 )); then
        exit 0
      fi

      if ! swww query >/dev/null 2>&1; then
        exit 0
      fi

      wallpaper="''${wallpapers[RANDOM % ''${#wallpapers[@]}]}"

      exec wallpaper-set "$wallpaper"
    '';
  };
in
{
  home.packages = [
    wallpaperRandom
    wallpaperSet
    wallpaperList
  ]
  ++ lib.optional colorCycleWallpapers wallpaperPreview;

  systemd.user.services =
    lib.optionalAttrs colorCycleWallpapers {
      livingwall = {
        Unit = {
          Description = "Render a local HTML wallpaper";
          PartOf = [ "hyprland-session.target" ];
          After = [ "hyprland-session.target" ];
        };

        Service = {
          Type = "notify";
          ExecStart = "${livingwall}/bin/livingwall %t/livingwall-path";
          Environment = "GDK_BACKEND=wayland";
          TimeoutStartSec = 30;
        };
      };
    }
    // {
      wallpaper-random = {
        Unit = {
          Description = "Set a random wallpaper from ~/Wallpapers";
          PartOf = [ "hyprland-session.target" ];
          After = [ "hyprland-session.target" ];
        };

        Service = {
          Type = "oneshot";
          ExecStart = "${wallpaperRandom}/bin/wallpaper-random";
        };
      };
    };

  systemd.user.timers.wallpaper-random = {
    Unit = {
      Description = "Cycle random wallpapers from ~/Wallpapers";
      PartOf = [ "hyprland-session.target" ];
      After = [ "hyprland-session.target" ];
    };

    Timer = {
      OnActiveSec = "30s";
      OnUnitActiveSec = "5min";
      Unit = "wallpaper-random.service";
    };

    Install.WantedBy = [ "hyprland-session.target" ];
  };
}
