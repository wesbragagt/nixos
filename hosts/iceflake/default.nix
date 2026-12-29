{ config, lib, pkgs, ... }:

let
  hardwareConfig = ./hardware-configuration.nix;
  inherit (config.sops) secrets;
in
{
  imports = (lib.optional (builtins.pathExists hardwareConfig) hardwareConfig) ++ [
    ../../common.nix
  ];

  assertions = lib.optional (!(builtins.pathExists hardwareConfig)) {
    assertion = false;
    message = ''
      iceflake is missing hosts/iceflake/hardware-configuration.nix.
      Generate it on the Framework 16 from the repo root with:
        sudo nixos-generate-config --show-hardware-config > hosts/iceflake/hardware-configuration.nix
      Then stage it with git add -A before running rebuild build.
    '';
  };

  networking.hostName = "iceflake";

  sops.secrets.bw_api_key.owner = "wesbragagt";

  home-manager.users.wesbragagt =
    { config, ... }:
    {
      systemd.user.services.bitwarden-ssh-agent.Service = {
        LoadCredential = "bw_api_key:${secrets.bw_api_key.path}";
        # Loaded from ~/.config/credstore.encrypted, where scripts/store-bitwarden-password.sh
        # puts it. A missing file is skipped, which leaves manual unlock working.
        ImportCredential = "bw_master_password";
        ExecStart = lib.mkForce "${
          config.home.file.".local/bin/bitwarden-ssh-agent".source
        } serve --socket %h/.bitwarden-ssh-agent.sock --config %d/bw_api_key";
      };
    };

  networking.networkmanager.settings.connection."wifi.wake-on-wlan" = 8;

  boot.loader.systemd-boot.enable = true;
  boot.loader.efi.canTouchEfiVariables = true;
  boot.kernelPackages = pkgs.linuxPackages_latest;
  boot.initrd.kernelModules = [ "amdgpu" ];

  boot.initrd.systemd.enable = true;
  boot.initrd.systemd.tpm2.enable = true;
  boot.initrd.luks.devices."luks-4b2d6b8c-2939-4c01-8b5c-7ff4cefcc833".crypttabExtraOpts = [
    "tpm2-device=auto"
  ];

  # Match the driver rather than a PCI address or an unstable card number.
  services.udev.extraRules = ''
    ACTION=="add", SUBSYSTEM=="pci", DRIVERS=="mt7925e", ATTR{power/wakeup}="enabled"
    SUBSYSTEM=="drm", KERNEL=="card[0-9]*", ENV{DEVTYPE}=="drm_minor", DRIVERS=="amdgpu", SYMLINK+="dri/amd-integrated"
  '';

  # Restrict the desktop compositor to AMD; NVIDIA stays available to apps.
  environment.sessionVariables.AQ_DRM_DEVICES = "/dev/dri/amd-integrated";
  # EGL discovery can open NVIDIA even when Hyprland uses the AMD DRM device.
  # Unset this for applications that explicitly need NVIDIA EGL.
  environment.sessionVariables.__EGL_VENDOR_LIBRARY_FILENAMES =
    "/run/opengl-driver/share/glvnd/egl_vendor.d/50_mesa.json";

  # The login screen uses its own compositor, before the user session starts.
  services.displayManager.sddm.wayland.compositor = "kwin";
  systemd.services.display-manager.environment.KWIN_DRM_DEVICES = "/dev/dri/amd-integrated";

  # Keep AMD available for the desktop and select NVIDIA per application.
  # Deliberately leave hardware.nvidia.prime unset: no PCI bus IDs required.
  services.xserver.videoDrivers = [ "amdgpu" "nvidia" ];
  hardware.nvidia = {
    open = true;
    modesetting.enable = true;
    package = config.boot.kernelPackages.nvidiaPackages.stable;
  };
  boot.blacklistedKernelModules = [ "nouveau" ];

  environment.systemPackages = with pkgs; [
    pciutils
    vulkan-tools
    mesa-demos
  ];

  services.power-profiles-daemon.enable = false;
  services.tlp = {
    enable = true;
    settings = {
      CPU_SCALING_GOVERNOR_ON_AC = "powersave";
      CPU_SCALING_GOVERNOR_ON_BAT = "powersave";
      CPU_ENERGY_PERF_POLICY_ON_AC = "balance_performance";
      CPU_ENERGY_PERF_POLICY_ON_BAT = "balance_power";
      CPU_BOOST_ON_AC = 1;
      CPU_BOOST_ON_BAT = 0;
      PLATFORM_PROFILE_ON_AC = "balanced";
      PLATFORM_PROFILE_ON_BAT = "low-power";
    };
  };

  services.logind.settings.Login = {
    HandleLidSwitch = "suspend";
    HandleLidSwitchExternalPower = "suspend";
    HandleLidSwitchDocked = "ignore";
  };

  hardware.bluetooth = {
    enable = true;
    powerOnBoot = true;
  };

  system.stateVersion = "25.11";
}
