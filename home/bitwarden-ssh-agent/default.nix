{
  config,
  lib,
  pkgs,
  ...
}:

let
  agent = pkgs.callPackage ./package.nix { };
  bw = pkgs.bitwarden-cli;
  socketName = ".bitwarden-ssh-agent.sock";
  socketPath = "${config.home.homeDirectory}/${socketName}";
  shellExport = ''export SSH_AUTH_SOCK="${socketPath}"'';
  socketIsFree = pkgs.writeShellScript "bitwarden-agent-socket-is-free" ''
    listeners=$(${lib.getExe' pkgs.iproute2 "ss"} -H -xl src "unix:$1") || exit 1
    test -z "$listeners"
  '';
in
{
  home.file = {
    ".local/bin/bitwarden-ssh-agent".source = "${agent}/bin/bitwarden-ssh-agent";
    ".local/bin/bw".source = "${bw}/bin/bw";
  };

  home.sessionPath = [ "$HOME/.local/bin" ];
  home.sessionVariables.SSH_AUTH_SOCK = socketPath;
  programs.bash.bashrcExtra = lib.mkAfter shellExport;
  programs.zsh = {
    envExtra = lib.mkAfter shellExport;
    initContent = lib.mkAfter shellExport;
  };

  xdg.configFile = {
    "environment.d/60-bitwarden-ssh-agent.conf".text = "SSH_AUTH_SOCK=${socketPath}\n";
    "systemd/user/bitwarden-desktop.service.d/headless-agent.conf".text = ''
      [Unit]
      ConditionPathExists=!%h/.config/systemd/user/bitwarden-ssh-agent.service
    '';
    "autostart/bitwarden.desktop".text = ''
      [Desktop Entry]
      Type=Application
      Name=Bitwarden
      Hidden=true
    '';
  };

  systemd.user.services.bitwarden-ssh-agent = {
    Unit.Description = "Bitwarden headless SSH agent";
    Service = {
      # The daemon unlinks existing sockets, including a running Desktop agent's.
      ExecCondition = "${socketIsFree} %h/${socketName}";
      ExecStart = "${lib.getExe agent} serve --socket %h/${socketName}";
      Environment = "BW_CLI_PATH=${lib.getExe bw}";
      Restart = "on-failure";
      RestartSec = 2;
      NoNewPrivileges = true;
      # The daemon includes Bitwarden CLI error output in its logs.
      StandardOutput = "null";
      StandardError = "null";
    };
    Install.WantedBy = [ "default.target" ];
  };
}
