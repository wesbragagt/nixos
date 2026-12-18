{ pkgs, ... }:
let
  python = pkgs.python3.withPackages (ps: [ ps.bleak ps.duckdb ]);
in
{
  home.packages = [
    (pkgs.writeShellApplication {
      name = "walking-pad-backend";
      runtimeInputs = [ python ];
      text = ''exec python3 ${./walking-pad.py} "$@"'';
    })
  ];
}
