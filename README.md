# Askel

A colorful step counter for Sailfish OS, built for phones with a hardware
pedometer (e.g. the Jolla Phone 2026).

- Activity-ring style goal ring (laps past 100 %), animated counter
- Distance, energy and active-time tiles
- Hour-by-hour chart (touch & drag to inspect)
- Last-7-days rings, streaks, confetti when the goal is reached
- History by week / month / year with goal line, averages, best day
- Daily goal (default 10 000), six color palettes, metric/imperial
- Stride length from height, set manually, or calibrated on a measured walk
  (GPS or a known distance such as a 400 m track lap)
- Background counting can be switched off from the app
- Cover with live ring and refresh action

## How step counting works

Askel is built as two packages from one spec:

- `harbour-askel`: the app. No scripts, nothing outside its own
  directories, Sailjail permission `Location` (only used for stride
  calibration). Passes the Harbour RPM validator.
- `harbour-askel-daemon`: the background service, its systemd unit and the
  sensorfwd config. Not store-compatible (root config, install scripts).

The app works without the daemon and tells the user to install it.


- **`harbour-askel-daemon`** (`daemon/`): a systemd user service started with
  the user session (`post-user-session.target`). It opens a step counter
  session with sensorfwd through `libsensorclient-qt5`
  (`StepCounterSensorChannelInterface`), with standby override so it keeps
  running while the display is off. The phone's sensor hub counts while the
  CPU sleeps and delivers batched events on wake-up; each event's monotonic
  timestamp is used to credit steps to the hour they were taken. It
  reconnects when sensorfwd restarts and retries every 5 minutes if the
  sensor is unavailable. It watches the app's config file: when the user
  switches counting off (`counting/enabled=false`) it releases the sensor
  and idles; switching on starts from a fresh baseline.
- **`harbour-askel`** (`app/`): the Silica app. It never touches the sensor;
  it reads the database and shows the daemon's status.

Both share `common/stepstore.*`: SQLite in WAL mode at
`~/.local/share/fi.askel/askel/steps.sqlite` (`days`, `hours`, and a `meta`
table with the daemon's state, heartbeat and counter baseline). The hardware
counter is cumulative; the daemon stores the last raw value and adds the
delta. Counter resets (reboot) and implausible jumps are handled. The daily
goal lives in the app's `~/.config/fi.askel/askel/askel.conf`, which the
daemon reads when it starts a new day.

The step counter is disabled in sensorfwd's default config
(`stepcountersensor=False`, no `stepcounteradaptor` mapping). The package
installs `/etc/sensorfw/sensord.conf.d/90-askel-stepcounter.conf` to enable it.

Package scripts: on install/upgrade, restart sensorfwd and (re)start the
daemon for the logged-in user (`systemctl-user`); on uninstall, stop the
daemon and restart sensorfwd so the system is back to stock.

Useful commands on the phone:

    systemctl --user status harbour-askel-daemon
    journalctl --user -u harbour-askel-daemon

The app runs in the Sailjail sandbox with no extra permissions; only the
daemon (outside the sandbox, like other system services) talks to sensorfwd.

On the emulator there is no step hardware; use Settings → pull-down →
*Fill history with sample data* to see the UI populated.

## Build

    mkdir ../build-askel && cd ../build-askel
    sfdk -c target=SailfishOS-5.1.0.11-aarch64 build ../harbour-askel

The UI glyphs are drawn by `tools/make_icons.py` (Pillow). The app icon in
`app/icons/` is separate artwork, exported from an SVG.
