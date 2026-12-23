{ pkgs }:

pkgs.runCommand "launcher-emoji-data" { } ''
  mkdir -p "$out/share/launcher-emoji"
  cp ${pkgs.rofi-emoji.src}/all_emojis.txt ${pkgs.rofi-emoji.src}/LICENSE "$out/share/launcher-emoji/"
''
