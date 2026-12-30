{
  lib,
  pkgs,
  hostProfile,
  ...
}:

let
  domain = "${hostProfile.name}-grafana.dory-pentatonic.ts.net";
  socket = "/run/tailscaled-grafana/tailscaled.sock";
  dashboard = builtins.fromJSON (builtins.readFile ./dashboard.json);
  # Panels 2-5 (battery, battery health, charge cycles, On AC) only make sense on laptops.
  batteryPanelIds = [ 2 3 4 5 ];
  dashboardJson = builtins.toJSON (
    dashboard
    // {
      uid = "${hostProfile.name}-health";
      title = "${hostProfile.name} health";
      panels = builtins.filter (
        p: hostProfile.isLaptop || !(builtins.elem p.id batteryPanelIds)
      ) dashboard.panels;
    }
  );
  dashboards = pkgs.runCommand "grafana-dashboards" { } ''
    mkdir $out
    cp ${pkgs.writeText "dashboard.json" dashboardJson} $out/dashboard.json
  '';
  tailscale = "${pkgs.tailscale}/bin/tailscale";
  # `tailscale serve` rejects 127.0.0.2, so the serve config goes through the local API.
  login = pkgs.writeShellScriptBin "health-dashboard-login" ''
    set -euo pipefail
    sudo ${tailscale} --socket=${socket} up --hostname=${hostProfile.name}-grafana
    sudo ${pkgs.curl}/bin/curl --fail --silent --show-error --unix-socket ${socket} \
      http://local-tailscaled.sock/localapi/v0/serve-config \
      --data '{"TCP":{"443":{"HTTPS":true}},"Web":{"${domain}:443":{"Handlers":{"/":{"Proxy":"http://127.0.0.2:3030"}}}}}'
    echo
    echo "Dashboard: https://${domain}/"
  '';
in
{
  environment.systemPackages = [ login ];

  # Only the node exporter is scraped. An NVIDIA exporter would poll the dGPU
  # and keep it out of runtime suspend.
  services.prometheus = {
    enable = true;
    listenAddress = "127.0.0.1";
    port = 9090;
    retentionTime = "30d";
    globalConfig.scrape_interval = "15s";
    exporters.node = {
      enable = true;
      listenAddress = "127.0.0.1";
      port = 9100;
      enabledCollectors = [ "systemd" ];
    };
    scrapeConfigs = [
      {
        job_name = "node";
        static_configs = [ { targets = [ "127.0.0.1:9100" ]; } ];
      }
    ];
  };

  services.grafana = {
    enable = true;
    settings = {
      server = {
        # Its own loopback address, so tailscaled-grafana can be denied 127.0.0.1.
        http_addr = "127.0.0.2";
        http_port = 3030;
        inherit domain;
        root_url = "https://${domain}/";
      };
      # Generated at first start so no secret lands in the repo or the nix store.
      security.secret_key = "$__file{/var/lib/grafana/secret_key}";
      "auth.anonymous" = {
        enabled = true;
        org_role = "Viewer";
      };
      auth.disable_login_form = true;
      # The default admin/admin account would otherwise work against the API.
      "auth.basic".enabled = false;
      analytics = {
        reporting_enabled = false;
        check_for_updates = false;
        check_for_plugin_updates = false;
      };
      dashboards.default_home_dashboard_path = "${dashboards}/dashboard.json";
    };
    provision = {
      enable = true;
      datasources.settings.datasources = [
        {
          name = "Prometheus";
          uid = "prometheus";
          type = "prometheus";
          url = "http://127.0.0.1:9090";
          isDefault = true;
        }
      ];
      dashboards.settings.providers = [
        {
          name = "health";
          options.path = dashboards;
        }
      ];
    };
  };

  systemd.services.grafana.preStart = ''
    if [ ! -s /var/lib/grafana/secret_key ]; then
      (umask 077; ${pkgs.openssl}/bin/openssl rand -hex 32 > /var/lib/grafana/secret_key)
    fi
  '';

  # A second node so the main tailscaled, its state and its socket stay untouched.
  systemd.services.tailscaled-grafana = {
    wantedBy = [ "multi-user.target" ];
    after = [ "network-online.target" ];
    wants = [ "network-online.target" ];
    serviceConfig = {
      ExecStart = "${pkgs.tailscale}/bin/tailscaled --tun=userspace-networking --port=0 --socket=${socket} --statedir=/var/lib/tailscaled-grafana";
      StateDirectory = "tailscaled-grafana";
      RuntimeDirectory = "tailscaled-grafana";
      Restart = "on-failure";
      # Userspace mode forwards every tailnet port to 127.0.0.1, which would
      # publish Chromium DevTools and other local services.
      IPAddressDeny = [
        "127.0.0.1/32"
        "::1/128"
      ];
    };
  };
}
