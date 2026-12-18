# Walking pad

Open the walking pad icon in the Quickshell bar. Turn on the UREVO URTM059 and close its phone app before connecting. The pad accepts one Bluetooth connection at a time.

The popup shows the pad-reported speed and current workout steps, and provides start/resume, pause, speed adjustment, and stop. It sends motor commands only when a button is pressed. Start can resume the pad's stored speed. Stay beside the pad and keep its physical remote available. Bluetooth controls are not an emergency stop.

The protocol is based on measurements documented by [Underfoot](https://github.com/TechHQUSA/underfoot/blob/main/PROTOCOL.md). Closing the popup leaves the connection and belt unchanged. Disconnecting does not stop the belt.

## Workout data

While connected, the app records the pad's workout readings in `${XDG_DATA_HOME:-$HOME/.local/share}/walking-pad/walks.duckdb`. Each row contains a UTC timestamp, workout ID, pad state, elapsed seconds, speed in mph, distance in miles, calories and steps. Values are reported by the pad and may be rounded. Missing periods while disconnected cannot be recovered. A Quickshell restart starts a new workout ID even if the same walk is still running.

Query the data with:

```sh
duckdb "${XDG_DATA_HOME:-$HOME/.local/share}/walking-pad/walks.duckdb" -c 'SELECT walk_id, min(observed_at) AS first_seen, max(observed_at) AS last_seen, max(steps) AS steps, max(distance_miles) AS miles, max(calories_kcal) AS kcal FROM readings GROUP BY walk_id ORDER BY first_seen DESC'
```
