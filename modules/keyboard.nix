{ config, lib, ... }:
let
  main = {
    capslock = "overload(control, esc)";
    esc = "esc";
  };
  swapKeyboards = config.wes.host.swapAltSuperKeyboards;
in
{
  # keyd's virtual keyboard must be paired with the internal touchpad by libinput.
  environment.etc."libinput/local-overrides.quirks".text = ''
    [keyd virtual keyboard]
    MatchUdevType=keyboard
    MatchName=keyd*keyboard
    AttrKeyboardIntegration=internal
  '';

  services.keyd = {
    enable = true;
    keyboards.default = {
      ids = [ "*" ];
      settings.main = main;
    };
    # keyd prefers explicit IDs over "*", so only these keyboards get the swap.
    keyboards.swapAltSuper = lib.mkIf (swapKeyboards != [ ]) {
      ids = swapKeyboards;
      settings.main = main // {
        leftalt = "leftmeta";
        leftmeta = "leftalt";
      };
    };
  };
}
