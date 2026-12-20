# HMG Logger

A [NEMESIS](https://github.com/xwtk/hmg_nemesis) service package (`id=hmg.logger`) that continuously
captures every readable head-unit log buffer while you drive. No USB stick is needed while driving,
so wired CarPlay or a wireless CarPlay adapter can stay connected.

## What it captures

The logger runs as the `hmg.logger/logger` service (root, `mode=restart`) and writes time-rotated
segments to `/data/nemesis/logs/hmg.logger/`:

- `main-YYYYmmdd-HHMMSS.log` — full main logcat buffer (all apps and services: EPP, iAP2, CarPlay,
  projection, navigation, vehicle data, etc.)
- `system-YYYYmmdd-HHMMSS.log` — full system logcat buffer
- `radio-YYYYmmdd-HHMMSS.log` — full radio logcat buffer
- `events-YYYYmmdd-HHMMSS.log` — full event buffer (activity/window/CarPlay lifecycle events)
- `kernel-YYYYmmdd-HHMMSS.log` — kernel `dmesg` snapshot taken once per segment
- `daemon.err` — any errors from the logcat/dmesg commands themselves

Each segment is 10 minutes (`SEGMENT_SECONDS=600`) and the newest 48 segments per buffer are kept
(`KEEP_SEGMENTS=48`, about 8 hours). Older segments are deleted automatically so the logger does
not fill `/data/nemesis/storage`.

The logger only uses available log buffers — on this Android 4.4 head unit that is main, system,
radio and events; kernel is captured with `dmesg`. It does not need ADB, Wi-Fi or a USB stick while
driving.

## Install

Install the NEMESIS package zip from a release (`hmg.logger.zip`):

1. Copy `hmg.logger.zip` to the root of a USB stick.
2. Create `NEMESIS.data` in the same folder with:

   ```ini
   [nemesis]
   version=1
   type=install
   path=hmg.logger.zip
   ```

3. Start the car, plug in the stick, and confirm the install prompt.
4. Remove the stick when installation finishes; the logger service starts automatically and runs at
   every boot while the package is installed.

The package has no dependencies and no app UI. It uses the standard NEMESIS service manager, so it
can be stopped/started with `nemesis service stop hmg.logger/logger` or
`nemesis service start hmg.logger/logger` and removed via NEMESIS (`nemesis uninstall hmg.logger`).

## Retrieve the logs

The existing [hmg_diag](https://github.com/distantsoil/hmg_diag) diagnostic stick copies every `*.log`
under `/data/nemesis/logs/<package>/` into its `24-nemesis-logs/` folder. Run the diagnostic stick
when you want to export; it will include `/data/nemesis/logs/hmg.logger/*.log`.

You can also pull the folder directly:

```sh
adb pull /data/nemesis/logs/hmg.logger ./hmg-logger-capture
```

## Storage and rotation

- Segments are written to the `oem_data` partition under `/data/nemesis/storage/logs`, which has
  several GB free on a stock unit.
- Keeping 48 segments per buffer is bounded; the exact size depends on how busy the car is. Check
  `df /data/nemesis/storage` if you plan to drive for many days without exporting.
- Uninstalling the package removes its logs (standard NEMESIS package behavior). Export first if you
  want to keep them.

## Privacy

These are raw system logs. They contain vehicle identifiers, serial numbers, Wi-Fi/Bluetooth
information, locations, route history and phone names. Keep captures private; do not post them in
public issues or chats.

## Development

- `svc/logger.sh` is the service script. It is plain `/system/bin/sh` and uses the tools present on
  the head unit (`logcat`, `dmesg`, `date`, `mkdir`, `rm`, `kill`, `sleep`, `sync`-free ext4 writes).
- `NEMESIS.data` declares `id=hmg.logger`, `type=service` and `[service.0]`.
- Tests: `sh -n svc/logger.sh && python3 tests/test_logger.py`
- Package zip: build with NEMESIS's `make_nemesis_package.py`, or use the release workflow.
