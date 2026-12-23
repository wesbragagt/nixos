{ ... }:

{
  boot.supportedFilesystems = [ "nfs" ];
  services.rpcbind.enable = true;

  fileSystems."/mnt/walle-media" = {
    device = "192.168.68.70:/volume1/Media";
    fsType = "nfs";
    options = [
      "nfsvers=3"
      "x-systemd.automount"
      "noauto"
      "x-systemd.idle-timeout=600"
      "noatime"
      "nofail"
    ];
  };
}
