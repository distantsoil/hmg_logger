# hmg_logger

[![Support me on Ko-fi](https://ko-fi.com/img/githubbutton_sm.svg)](https://ko-fi.com/distantsoil)

HMG_Logger is made for the [NEMESIS](https://github.com/xwtk/hmg_nemesis/) project and is a
continuous data recorder for Hyundai/Kia Gen5W head units. Install it once, drive normally, and it
keeps recording while the car is running.

> [!IMPORTANT]
> **IF YOU ARE LOOKING FOR A LOG TOOL, GO TO [HMG_DIAG](https://github.com/distantsoil/hmg_diag). IF YOU ARE LOOKING FOR A DATA RECORDER, THIS IS THE PLACE.**

> [!CAUTION]
> This is offered without warranty. The NEMESIS project is not part of HMG or officially endorsed.
> Use at your own risk.

## What it is for

HMG_Logger records the head unit's logs continuously while you drive, so an intermittent fault can
be examined after the fact instead of being lost when the car goes quiet.

It captures every readable logcat buffer on the unit plus kernel messages:

- Main log (everything: EPP, iAP2, CarPlay, projection, navigation, vehicle data, etc.)
- System log
- Radio log
- Event log (activity/window/CarPlay lifecycle)
- Kernel `dmesg`

It writes to the head unit's internal `oem_data` storage, so it does **not** occupy the USB port while
driving. Wired CarPlay and wireless CarPlay adapters stay connected.

Use [HMG_Diag](https://github.com/distantsoil/hmg_diag) when you want a one-time diagnostic snapshot
folder. Use HMG_Logger when you want a recording that is already running before the problem happens.

## Before you start

You need:

- A Hyundai/Kia Gen5W head unit with [NEMESIS](https://github.com/xwtk/hmg_nemesis/) already
  installed.
- A USB 2.0 stick for the one-time install. Some of these head units are fussy with USB 3.0 sticks;
  an older stick is a safe choice.

After installation, no USB stick is needed while driving.

## Make the install stick

Download `hmg.logger.zip` and `NEMESIS.data` from the latest release:

<https://github.com/distantsoil/hmg_logger/releases/latest>

Copy **both** files to the main folder of the USB stick - the first thing you see when you open the
stick. Not inside another folder.

```
NEMESIS.data
hmg.logger.zip
```

`NEMESIS.data` is the small install descriptor. It contains:

```ini
[nemesis]
version=1.0
type=install
path=hmg.logger.zip
```

Do not replace it with the `NEMESIS.data` inside the zip; that one is the package's own metadata.
When both files are on the stick, NEMESIS knows to install `hmg.logger.zip`.

## Install it

1. Start the car.
2. Plug the stick in.
3. The car asks whether to install it. Say yes - **you have one minute**. Take longer and it gives
   up and nothing happens; unplug the stick and try again.
4. Wait for the install to finish and the result prompt to appear. **Do not remove the stick while
   it is installing.** The head unit has no safe eject; wait for completion before pulling it.
5. Remove the stick.

The `hmg.logger/logger` service starts automatically after installation and runs every time the car
starts. There is no app to open and nothing to configure.

## Use it

Drive normally. The recorder starts with the head unit, writes 5-minute segments to internal
storage, and prunes old segments automatically. It stays out of the way of CarPlay, navigation,
audio and phone calls.

To stop, start or remove the service through NEMESIS:

```sh
nemesis service stop hmg.logger/logger
nemesis service start hmg.logger/logger
nemesis uninstall hmg.logger
```

Uninstalling removes the package and its logs. Export them first if you want to keep the recording.

## What it records

Everything lands in `/data/nemesis/logs/hmg.logger/` (which points to the internal `oem_data`
partition under `/data/nemesis/storage/logs/hmg.logger/`):

- `main-<seq>-YYYYmmdd-HHMMSS.log` - full main logcat buffer
- `system-<seq>-YYYYmmdd-HHMMSS.log` - full system logcat buffer
- `radio-<seq>-YYYYmmdd-HHMMSS.log` - full radio logcat buffer
- `events-<seq>-YYYYmmdd-HHMMSS.log` - full Android event buffer
- `kernel-<seq>-YYYYmmdd-HHMMSS.log` - full kernel `dmesg` read at the start and end of the
  segment (the kernel ring is never cleared)
- `errors-<seq>-YYYYmmdd-HHMMSS.log` - errors from the logging commands themselves
- NEMESIS's own service log for the logger is `logger.log` in the same folder

Files are created root-only (`umask 077`) because they contain raw identifiers.

### Rotation and space

- Each segment covers 5 minutes.
- The newest **72 segments per buffer** are kept (about 6 hours).
- Older segments are deleted automatically at the start of every segment so the recorder does not
  fill the unit's storage.
- The exact space used depends on how busy the car is. A normal drive is well under a gigabyte;
  check free space with `df /data/nemesis/storage` if you plan to leave it running for days without
  exporting.

### USB sticks, power loss and removing the stick

There is **no safe eject** on this head unit.

- HMG_Logger does not write to USB while it is recording. All capture is on internal `oem_data`
  (ext4), so unplugging a USB stick during normal driving cannot corrupt or interrupt the recording.
- The only USB stick writes are the one-time install and the HMG_Diag export. Do not remove the
  stick while NEMESIS is installing or while HMG_Diag is copying; wait for the completion/result
  prompt.
- Segments are synced at each rotation and the logger flushes at stop, so at most the current
  segment's last few seconds are at risk if the car loses power. Already-written segments remain on
  internal storage. The final line of the newest segment may be incomplete; earlier segments are
  unaffected.

## Retrieve the logs

Run the [HMG_Diag](https://github.com/distantsoil/hmg_diag) stick when you want to export a copy. It
copies every `*.log` under `/data/nemesis/logs/<package>/` into its `24-nemesis-logs/` folder, so the
recording appears under `24-nemesis-logs/hmg.logger/`.

Wait for HMG_Diag to say it is done and show its result prompt before removing the stick - there is
no safe eject. HMG_Diag runs as root, so it can read the root-only log files; adb pull works too if
your adb shell has root access.

## What to send

Send the `hmg.logger` folder from the export (or the `hmg.logger` folder pulled with adb). Include the
whole set of segments around the time of the problem; the main, events and system logs together
usually show what happened.

## Please read this part

The recorder captures a lot, and it captures it raw. That is on purpose - raw information is what
solves problems.

The folder contains things that identify the car and you:

- serial numbers and build identity
- Wi-Fi and Bluetooth addresses and paired phone names
- nearby Wi-Fi networks and network credentials the car has saved
- locations, routes and trip history
- every app and service message the head unit produces

That is fine to send privately to the team. It is **not** fine to post publicly. Take a look before
sharing it anywhere public.

## Does it damage anything?

No. It installs one NEMESIS package, records logs to internal storage, and removes old segments on a
fixed schedule. It does not touch `/system`, does not use the USB port while recording, and does not
change CarPlay, navigation or vehicle settings.

## Development

- `svc/logger.sh` is the service script. It is plain `/system/bin/sh` and uses only tools present on
  the head unit (`logcat`, `dmesg`, `date`, `mkdir`, `rm`, `kill`, `sleep`, `cat`).
- Segment names start with a monotonic sequence number (`main-000001-...log`) so cleanup keeps the
  newest files even if the head unit clock is wrong.
- The script runs four logcat streams (main, system, radio, events), reads kernel `dmesg` without
  clearing it, rotates every 5 minutes, keeps 72 segments per buffer, and flushes with `sync`.
- `social-preview.png` is generated by `python3 tools/make_social_preview.py`.
- `NEMESIS.data` declares package `id=hmg.logger`, `type=service`, and service
  `hmg.logger/logger` (`uid=root`, `mode=restart`).
- `install/NEMESIS.data` is the release's USB install descriptor, attached beside
  `hmg.logger.zip` so the release has exactly the two files needed for the install stick.
- Tests: `sh -n svc/logger.sh && python3 tests/test_logger.py`
- Package build: `zip` output is `hmg.logger.zip` with `NEMESIS.data`, `svc/logger.sh` and
  `README.md`; CI runs the tests and publishes both release assets on a `v*` tag.
