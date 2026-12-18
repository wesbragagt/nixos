---
name: walking-pad
description: Operate, debug, modify, or query the user's UREVO walking pad, Bluetooth controls, Quickshell popup, and DuckDB workout data.
---

# Walking pad

## Device and safety

The device advertises as `URTM059`. Open **WALK** in the Quickshell bar and select Connect. The pad accepts one Bluetooth connection at a time. Close the UREVO phone app if discovery fails.

Bluetooth is not an emergency stop. Keep the physical remote accessible. Start may resume a stored speed. Never start, stop, pause, or change speed as a diagnostic without the user's explicit instruction. Connecting may wake the pad. Closing the popup, disconnecting, reloading, or restarting Quickshell does not stop the belt. A reload disconnects the backend and requires the user to reconnect.

## Code and protocol

- `home/walking-pad/walking-pad.py` owns the BLE connection, motor commands, telemetry parsing, and DuckDB recording.
- `home/walking-pad/default.nix` packages the backend and its Python dependencies. `home/wesbragagt.nix` imports it for desktop hosts.
- `home/quickshell/config/features/walking-pad/State.qml` owns shared backend state. `Widget.qml` owns the bar badge and popup. `shell.qml` and `layouts/Bar.qml` wire them into the desktop. Read `skill://quickshell` before editing the UI.
- `home/walking-pad/README.md` documents operation and queries. Update it when behavior or the database schema changes.
- The measured URTM059 protocol is documented at https://github.com/TechHQUSA/underfoot/blob/main/PROTOCOL.md. FTMS speed uses 0.01 km/h. The 25-byte proprietary status frame contains workout steps, elapsed time, speed, distance, and calories. The backend negotiates an ATT MTU of at least 28 before subscribing. Do not infer unknown fields or units from other models.

## Workout data

The database is `${XDG_DATA_HOME:-$HOME/.local/share}/walking-pad/walks.duckdb`. The `readings` table has `walk_id`, `observed_at`, `status`, `elapsed_seconds`, `speed_mph`, `distance_miles`, `calories_kcal`, and `steps`. These are pad-reported readings, not verified measurements. Workout IDs split on observed reset or idle and after a backend restart. A disconnect can leave gaps; walks performed while not connected are not recorded. Do not claim the database contains every walk or merge IDs without evidence.

Inspect a summary:

```sh
duckdb "${XDG_DATA_HOME:-$HOME/.local/share}/walking-pad/walks.duckdb" -c 'SELECT walk_id, min(observed_at) AS first_seen, max(observed_at) AS last_seen, max(elapsed_seconds) AS seconds, max(steps) AS steps, max(distance_miles) AS miles, max(calories_kcal) AS kcal FROM readings GROUP BY walk_id ORDER BY first_seen DESC'
```

The database contains personal activity data. Query only what the user requests. Avoid deleting, rewriting, or exporting it without permission. If the database is locked, report the error rather than interrupting an active walk to obtain access.

## Checks

Use `bluetoothctl info 54:6C:50:00:C8:C8` for connection status and `journalctl --user -u quickshell.service -b -n 60 --no-pager` for Quickshell errors. A pad connected to another app may stop advertising. Do not connect a second client during an active session.

For changes, exercise packet parsing and recording with isolated temporary data and query the resulting DuckDB file. A synthetic packet test is not proof of live device telemetry. For UI changes, verify the actual popup and Quickshell reload. Report any unverified live data or motor behavior.

For package or Home Manager changes, stage with `git add -A` and use `rebuild` as documented in the repository. A backend package change requires Quickshell to reload or restart before the new backend is used. Warn that this disconnects the pad and does not stop the belt; never interrupt a walk without the user's permission.
