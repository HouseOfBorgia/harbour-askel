# Askel

A colorful step counter for Sailfish OS, built for phones with a hardware
pedometer (e.g. the Jolla Phone 2026).

- Activity-ring style goal ring (laps past 100 %), animated counter
- Distance, energy and active-time tiles
- Hour-by-hour chart (touch & drag to inspect)
- Last-7-days rings, streaks, confetti when the goal is reached
- History by week / month / year with goal line, averages, best day
- Daily goal (default 10 000), six color palettes, metric/imperial
- Cover with live ring and refresh action

## How step counting works

`src/stepsensor.cpp` talks to sensorfwd over the system D-Bus, the same way
as the `dbus-send` recipe from the forum:

1. `SensorManager.loadPlugin("stepcountersensor")`
2. `SensorManager.requestSensor("stepcountersensor", pid)` → session id
3. `StepCounterSensor.setStandbyOverride(session, true)` + `start(session)`
4. poll `StepCounterSensor.steps()` (every 3 s when visible, 60 s otherwise)

The hardware counter is cumulative, so `src/steptracker.cpp` stores the last
raw value and adds the delta to the current day and hour (SQLite in
`~/.local/share/fi.askel/askel/`). Resets (reboot) and implausible jumps are
handled. With *Keep counting when closed* (default on) the sensor session is
left running when the app exits; steps taken while closed are credited to the
day/hour when Askel next reads the sensor.

Sailjail needs the `Sensors` permission (set in `harbour-askel.desktop`).
Settings → Step sensor shows the session, raw value and D-Bus reply signature
for debugging on new hardware.

On the emulator there is no step hardware; use Settings → pull-down →
*Fill history with sample data* to see the UI populated.

## Build

    sfdk -c target=SailfishOS-5.1.0.11-aarch64 build

Icons are drawn by `tools/make_icons.py` (Pillow).
