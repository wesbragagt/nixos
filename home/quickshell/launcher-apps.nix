{ pkgs }:
pkgs.writeShellScriptBin "launcher-apps" ''
  exec ${pkgs.python3}/bin/python3 ${./launcher-apps.py} "$@"
''
