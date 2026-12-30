# Health dashboard

Grafana and Prometheus on the host, reachable only on the tailnet at
`https://<hostname>-grafana.dory-pentatonic.ts.net` with anonymous read-only
access. Code: `modules/health-dashboard/`. Laptops (`isLaptop`) also get battery panels.

## Turn on

1. Add `  health-dashboard: true` under `features:` in `/etc/nixos/features.yaml`
   (two-space indent).
2. `git add -A && rebuild`
3. Run `health-dashboard-login` once per machine. Open the printed URL to approve
   the node, then it prints the dashboard address. Rerunning is harmless.

The login survives reboots and expires after 180 days unless key expiry is
disabled for `<hostname>-grafana` in the Tailscale admin console.

The page is unavailable while the host sleeps, and graphs show gaps for those periods.

## Turn off

Remove the line (or set it to `false`) and `rebuild`. Delete the
`<hostname>-grafana` machine in the Tailscale admin console.

Turning it off keeps the old data. To delete it, remove `/var/lib/grafana`,
`/var/lib/prometheus2` and `/var/lib/tailscaled-grafana`.
