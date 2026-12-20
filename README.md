# hmg_logger

![HMG Logger social preview](social-preview.png)

[![Support me on Ko-fi](https://ko-fi.com/img/githubbutton_sm.svg)](https://ko-fi.com/distantsoil)

HMG_Logger is made for the [NEMESIS](https://github.com/xwtk/hmg_nemesis/) project and is a
continuous USB-stick data recorder for Hyundai/Kia Gen5W head units. Plug the stick in, say yes,
drive, and unplug it when you are done.

> [!IMPORTANT]
> **IF YOU ARE LOOKING FOR A LOG TOOL, GO TO [HMG_DIAG](https://github.com/distantsoil/hmg_diag). IF YOU ARE LOOKING FOR A DATA RECORDER, THIS IS THE PLACE.**

> [!CAUTION]
> This is offered without warranty. The NEMESIS project is not part of HMG or officially endorsed.
> Use at your own risk.

## What it is for

HMG_Logger records the head unit's logs continuously while you drive, straight onto the USB stick.
Nothing is installed and nothing is written to the head unit's internal storage. Plug the stick in,
confirm the NEMESIS prompt, and it keeps recording until you unplug it.

Use [HMG_Diag](https://github.com/distantsoil/hmg_diag) when you want a one-time diagnostic snapshot
folder. Use HMG_Logger when you want a recording that keeps capturing everything while the problem
happens.

## Before you start

You need:

- A Hyundai/Kia Gen5W head unit with [NEMESIS](https://github.com/xwtk/hmg_nemesis/) already
  installed.
- A USB 2.0 stick. Some head units are fussy with USB 3.0 sticks; an older stick is a safe choice.
- Enough free space on the stick. Full logs are not rotated or deleted by this tool: expect
  hundreds of megabytes per hour when the car is busy. Use the largest stick you have.

No laptop, cable or Wi-Fi connection is needed while driving.

## Make the stick

Download `NEMESIS.sh`, `NEMESIS.data` and `NEMESIS.emergency` from the latest release:

<https://github.com/distantsoil/hmg_logger/releases/latest>

Copy these three files onto the stick. Put them in the main folder - the first thing you see when
you open the stick. Not inside another folder.

```
NEMESIS.data
NEMESIS.sh
NEMESIS.emergency
```

**Check you can see NEMESIS.emergency.** It is an empty file, and some ways of copying lose it. If
it isn't there, make one:

- **Windows** - open Notepad and type nothing. Choose File, then Save as. In the file name box type
  `"NEMESIS.emergency"` with the quotes, and save it onto the stick.
- **Mac** - open Terminal. Type `cd /Volumes/` and press Tab until the stick's name appears, then
  press Enter. Now type `touch NEMESIS.emergency` and press Enter.

## Use it

1. Start the car.
2. Plug the stick in.
3. The car asks whether to run it. Say yes - **you have one minute**. Take longer and it gives up
   and nothing happens; unplug the stick and try again.
   (If the car's screen is dead it won't ask. It just runs.)
4. Leave the stick plugged in and drive. A new folder named `NEMESIS-logs-...` is written on the
   stick and keeps growing while the car is running.
5. When you are done, unplug the stick.

There is no OK prompt before unplugging: the logger runs continuously until the stick goes away.
After unplugging, the head unit may show its normal script-completion notice; it can be dismissed
or ignored.

## Removing the stick and data loss

> [!WARNING]
> There is no safe eject on this head unit. Unplugging the stick while it is being written can lose
> the last couple of seconds and can leave the newest file tail incomplete. FAT sticks may ask a
> computer to repair the filesystem after a hard removal.

HMG_Logger reduces the risk:

- It writes only to the stick, never to internal storage.
- It keeps one append-only file per log buffer and never deletes or overwrites an earlier file.
- It calls `sync` every 2 seconds while recording, so most captured data is already flushed.
- It watches the mount/block device as well as the stick marker, so a pulled stick stops the
  capture instead of leaving a stuck process behind.
- Each plug-in gets its own `NEMESIS-logs-YYYYmmdd-HHMMSS/` folder.

If you can, stop the car first and then remove the stick. Otherwise unplug it when you are finished
and copy the folder on a computer straight away. Do not leave the stick in another car or format it
before copying the logs.

## What it records

Everything lands in `NEMESIS-logs-YYYYmmdd-HHMMSS/` on the stick:

- `main.log` - full main logcat buffer (all apps and services: EPP, iAP2, CarPlay, projection,
  navigation, vehicle data, etc.)
- `system.log` - full system logcat buffer
- `radio.log` - full radio logcat buffer
- `events.log` - full Android event buffer (activity/window/CarPlay lifecycle)
- `crash.log` - full crash logcat buffer (native and Java crashes)
- `kernel.log` - kernel boot `dmesg` snapshot at start, then a continuous `/dev/kmsg` stream. If
  `/dev/kmsg` is not readable, it falls back to `dmesg` every 30 seconds.
- `00-started.txt` - when the capture started
- `00-README.txt` - a short copy of what is on the stick
- `09-errors.log` - errors from `logcat`/`dmesg`/kernel capture themselves

The logger starts all five logcat streams and the kernel stream immediately and keeps them running
for the whole session. Android's `default` and `all` logcat buffers are combinations of these five,
so every logd buffer is captured. Nothing is rotated, compressed or deleted, so nothing is missed
because of a retention limit.

### Append-only by design

HMG_Logger does **not** rotate, truncate, compress or delete logs during a session. Each file is
opened once and appended to for the whole plug-in, so it can grow to multiple gigabytes. That is
intentional: nothing is lost to a retention policy or a size cap.

The only limits are the stick's free space and **FAT32's 4 GiB per-file cap**. On a long session a
stream that reaches 4 GiB will exit; the script records that in `09-errors.log` while the other
streams continue. For long trips use a large stick and exFAT if your unit supports it, or plan to
unplug and copy the logs before a single file reaches 4 GiB.

Keep an eye on stick capacity. A full stick stops the newer writes, and the logger records any
logcat that exits in `09-errors.log`.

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

No. It installs no package and runs no NEMESIS CLI commands. The script only starts `logcat`,
`dmesg` and a read-only `cat /dev/kmsg`, and writes their output to the stick. It does not touch
`/system`, does not change CarPlay or vehicle settings, and does not write the captured logs to
internal storage.

NEMESIS's own USB handler keeps its normal tiny session log on the head unit whenever it runs a
script from a stick; that is NEMESIS behavior, not the logger writing logs internally.

## Development

- `NEMESIS.sh` is the stick script. It is plain `/system/bin/sh` and uses only tools present on the
  head unit (`logcat`, `dmesg`, `cat`, `date`, `mkdir`, `sync`, `sleep`, `kill`).
- `NEMESIS.data` declares `type=execute` and `path=NEMESIS.sh`, so copying the release files to a
  stick is all that is needed.
- `tests/test_logger.py` checks the script syntax, manifest, and a stub run that verifies all five
  logcat buffers plus the continuous kernel stream are launched, files are created on the stick,
  and the script exits when the stick marker disappears.
- The whole script runs inside one `{ ... }` group so mksh reads it fully before the stick can be
  removed; unplug detection checks both the marker file and the backing block device.
- `social-preview.png` is generated by `python3 tools/make_social_preview.py`.
- Releases are cut from `v*` tags and carry exactly `NEMESIS.sh`, `NEMESIS.data` and
  `NEMESIS.emergency`.
