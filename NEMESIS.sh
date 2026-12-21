#!/system/bin/sh
# HMG Logger USB stick.
#
# Starts when NEMESIS runs this script from the stick. Captures all logcat buffers and the
# kernel log continuously, and writes them ONLY to this stick. Nothing is installed and
# nothing is written to internal storage. Runs until the stick is unplugged.
#
# Everything is inside one { ... } group so mksh reads the whole script before it starts
# writing: on unplug the file being executed is gone, so late lines must not be read then.

{
    export PATH=/sbin:/vendor/bin:/system/sbin:/system/bin:/system/xbin:$PATH

    OUT=$PWD
    case "$OUT" in
        */) OUT=${OUT%/} ;;
    esac
    if [ ! -f "$OUT/NEMESIS.data" ] || [ ! -f "$OUT/NEMESIS.sh" ]; then
        echo "logger: not running from a NEMESIS stick root ($OUT)" >&2
        exit 1
    fi

    # Find the block device backing this mount once. When the stick is pulled, that
    # device node disappears even if cached FAT dentries still answer for a moment.
    # /proc/mounts also has FUSE/tmpfs entries under /storage/usbN and /mnt/runtime/*/usbN;
    # only /dev/block/* is the real vold block device.
    MOUNTS=${HMG_MOUNTS:-/proc/mounts}
    USB_BLOCK=""
    if [ -r "$MOUNTS" ]; then
        while read dev mnt rest; do
            case "$dev" in
                /dev/block/*) ;;
                *) continue ;;
            esac
            case "$mnt" in
                "$OUT"|"$OUT/"|*/usb[0-9]*|*/media_rw/usb*)
                    USB_BLOCK=$dev
                    ;;
            esac
        done < "$MOUNTS"
    fi

    stick_present() {
        [ -f "$OUT/NEMESIS.data" ] || return 1
        if [ -n "$USB_BLOCK" ]; then
            [ -b "$USB_BLOCK" ] || return 1
        fi
        return 0
    }

    # A stamp safe for FAT, with fallbacks for a unit with no RTC.
    STAMP=$(date +%Y%m%d-%H%M%S 2>/dev/null)
    case "$STAMP" in
        ""|*[!0-9-]*) STAMP=$(date +%s 2>/dev/null) ;;
    esac
    case "$STAMP" in
        ""|*[!0-9-]*) STAMP=00000000-000000 ;;
    esac

    D="$OUT/NEMESIS-logs-$STAMP"
    n=1
    until mkdir "$D" 2>/dev/null; do
        D="$OUT/NEMESIS-logs-$STAMP-$n"
        n=$((n + 1))
        if [ "$n" -gt 500 ]; then
            echo "logger: cannot create a directory under $OUT" >&2
            exit 1
        fi
    done

    exec 2>>"$D/09-errors.log"

    echo "logger started $(date)" > "$D/00-started.txt"
    echo "run as: $(id)" >> "$D/00-started.txt"
    {
        echo "HMG Logger capture"
        echo "=================="
        echo "started: $(date)"
        echo "files:"
        echo "  main.log    full main logcat buffer"
        echo "  system.log  full system logcat buffer"
        echo "  radio.log   full radio logcat buffer"
        echo "  events.log  full Android event buffer"
        echo "  crash.log   full crash logcat buffer"
        echo "  kernel.log  boot dmesg snapshot, then continuous /dev/kmsg stream"
        echo
        echo "The stick is flushed every 2 seconds. There is no safe eject on this head unit:"
        echo "unplugging can lose the last couple of seconds and the newest file tail."
        echo "Nothing was installed and nothing was written to internal storage."
    } > "$D/00-README.txt"
    echo "writing to: $D"

    main_pid=""
    system_pid=""
    radio_pid=""
    events_pid=""
    crash_pid=""
    kmsg_pid=""

    stop_children() {
        [ -n "$main_pid" ] && kill "$main_pid" 2>/dev/null
        [ -n "$system_pid" ] && kill "$system_pid" 2>/dev/null
        [ -n "$radio_pid" ] && kill "$radio_pid" 2>/dev/null
        [ -n "$events_pid" ] && kill "$events_pid" 2>/dev/null
        [ -n "$crash_pid" ] && kill "$crash_pid" 2>/dev/null
        [ -n "$kmsg_pid" ] && kill "$kmsg_pid" 2>/dev/null
        main_pid=""
        system_pid=""
        radio_pid=""
        events_pid=""
        crash_pid=""
        kmsg_pid=""
    }

    trap 'stop_children; exit 0' TERM INT

    logcat -b main -v threadtime >> "$D/main.log" 2>>"$D/09-errors.log" &
    main_pid=$!
    logcat -b system -v threadtime >> "$D/system.log" 2>>"$D/09-errors.log" &
    system_pid=$!
    logcat -b radio -v threadtime >> "$D/radio.log" 2>>"$D/09-errors.log" &
    radio_pid=$!
    logcat -b events -v time >> "$D/events.log" 2>>"$D/09-errors.log" &
    events_pid=$!
    logcat -b crash -v threadtime >> "$D/crash.log" 2>>"$D/09-errors.log" &
    crash_pid=$!

    KMSG_DEV=${HMG_KMSG:-/dev/kmsg}
    echo "=== kernel $(date) ===" >> "$D/kernel.log"
    dmesg >> "$D/kernel.log" 2>>"$D/09-errors.log"
    if [ -r "$KMSG_DEV" ]; then
        echo "=== kernel stream $(date) ===" >> "$D/kernel.log"
        cat "$KMSG_DEV" >> "$D/kernel.log" 2>>"$D/09-errors.log" &
        kmsg_pid=$!
    else
        echo "logger: $KMSG_DEV not readable; kernel dmesg every 30 seconds" >> "$D/09-errors.log"
    fi

    sync
    kernel_ticks=15
    while stick_present; do
        sync
        if [ -n "$kmsg_pid" ] && ! kill -0 "$kmsg_pid" 2>/dev/null; then
            echo "logger: kernel stream exited $(date)" >> "$D/09-errors.log"
            kmsg_pid=""
            kernel_ticks=0
        fi
        if [ -z "$kmsg_pid" ]; then
            if [ "$kernel_ticks" -eq 0 ]; then
                echo "=== kernel $(date) ===" >> "$D/kernel.log"
                dmesg >> "$D/kernel.log" 2>>"$D/09-errors.log"
                kernel_ticks=15
            fi
            kernel_ticks=$((kernel_ticks - 1))
        fi
        if [ -n "$main_pid" ] && ! kill -0 "$main_pid" 2>/dev/null; then
            echo "logger: main logcat exited $(date)" >> "$D/09-errors.log"
            main_pid=""
        fi
        if [ -n "$system_pid" ] && ! kill -0 "$system_pid" 2>/dev/null; then
            echo "logger: system logcat exited $(date)" >> "$D/09-errors.log"
            system_pid=""
        fi
        if [ -n "$radio_pid" ] && ! kill -0 "$radio_pid" 2>/dev/null; then
            echo "logger: radio logcat exited $(date)" >> "$D/09-errors.log"
            radio_pid=""
        fi
        if [ -n "$events_pid" ] && ! kill -0 "$events_pid" 2>/dev/null; then
            echo "logger: events logcat exited $(date)" >> "$D/09-errors.log"
            events_pid=""
        fi
        if [ -n "$crash_pid" ] && ! kill -0 "$crash_pid" 2>/dev/null; then
            echo "logger: crash logcat exited $(date)" >> "$D/09-errors.log"
            crash_pid=""
        fi
        sleep 2
    done

    stop_children
    exit 0
}
