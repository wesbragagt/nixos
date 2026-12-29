{ config, inputs, lib, pkgs, hostProfile ? { }, ... }:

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
      icebox is missing hosts/icebox/hardware-configuration.nix.
      Generate it on icebox with:
        sudo nixos-generate-config --show-hardware-config > hosts/icebox/hardware-configuration.nix
    '';
  };

  # Boot
  boot.loader.systemd-boot.enable = true;
  boot.loader.efi.canTouchEfiVariables = true;
  boot.kernelPackages = pkgs.linuxPackages_latest;
  # Run aarch64 builds (e.g. arm64 container images) under QEMU.
  boot.binfmt.emulatedSystems = [ "aarch64-linux" ];
  # Static QEMU with the fix-binary flag lets Docker run arm64 containers.
  boot.binfmt.preferStaticEmulators = true;

  # Identity
  networking.hostName = "icebox";

  sops.secrets.bw_api_key.owner = "wesbragagt";

  home-manager.users.wesbragagt =
    { config, ... }:
    {
      systemd.user.services.bitwarden-ssh-agent.Service = {
        LoadCredential = "bw_api_key:${secrets.bw_api_key.path}";
        # Loaded from ~/.config/credstore.encrypted, kept out of SOPS so the vault
        # password never enters git. A missing file is skipped, which leaves manual
        # unlock working. An empty password would make the agent exit.
        ImportCredential = "bw_master_password";
        # The empty default lets the agent start if the API key is missing.
        SetCredential = "bw_api_key:";
        ExecStart = lib.mkForce "${
          config.home.file.".local/bin/bitwarden-ssh-agent".source
        } serve --socket %h/.bitwarden-ssh-agent.sock --config %d/bw_api_key";
      };
    };

  services.displayManager.autoLogin = {
    enable = true;
    user = "wesbragagt";
  };

  # Wake-on-LAN for the wired NIC. BIOS enables platform support, but Linux
  # still needs to allow the PCI device as a wake source and arm magic-packet
  # wake after each boot.
  environment.systemPackages = with pkgs; [ ethtool ];
  systemd.services.wake-on-lan = {
    description = "Enable Wake-on-LAN for enp9s0";
    wantedBy = [ "multi-user.target" ];
    after = [ "network.target" ];
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
    };
    script = ''
      iface=enp9s0
      if [ -e "/sys/class/net/$iface/device/power/wakeup" ]; then
        echo enabled > "/sys/class/net/$iface/device/power/wakeup"
      fi
      ${pkgs.ethtool}/bin/ethtool -s "$iface" wol g
    '';
  };

  # Game streaming host for Moonlight clients over Tailscale.
  services.sunshine = {
    enable = true;
    package = inputs.nixpkgs-unstable.legacyPackages.${pkgs.stdenv.hostPlatform.system}.sunshine;
    autoStart = true;
    openFirewall = false;
    # The integrated GPU lacks AV1 encoding. Use the RX 9060 XT.
    settings.adapter_name = "/dev/dri/by-path/pci-0000:03:00.0-render";
    settings.capture = "wlr";
    settings.origin_web_ui_allowed = "pc";
    settings.csrf_allowed_origins = "https://icebox:47990";
    applications.apps = [
      {
        name = "Desktop";
        image-path = "desktop.png";
      }
      {
        name = "Steam Big Picture";
        detached = [ "setsid steam steam://open/bigpicture" ];
        prep-cmd = [ { undo = "setsid steam steam://close/bigpicture"; } ];
        image-path = "steam.png";
      }
    ];
  };

  hardware.bluetooth = {
    enable = true;
    powerOnBoot = true;
  };

  system.stateVersion = "25.11";
}
