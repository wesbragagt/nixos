{ writeShellApplication, python3, cliphist, wl-clipboard }:

writeShellApplication {
  name = "quickshell-clipboard";
  runtimeInputs = [ cliphist wl-clipboard ];
  text = ''
    exec ${python3}/bin/python3 ${./clipboard-helper.py} "$@"
  '';
}
