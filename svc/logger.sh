#!/system/bin/sh
# HMG Logger: capture all readable logcat buffers and kernel messages continuously.
# Runs as the NEMESIS service hmg.logger/logger (uid=root, mode=restart).

export PATH=/data/nemesis/bin:/sbin:/vendor/bin:/system/sbin:/system/bin:/system/xbin

LOG_ROOT=/data/nemesis/logs/hmg.logger
SEGMENT_SECONDS=600
KEEP_SEGMENTS=48
DAEMON_ERR="$LOG_ROOT/daemon.err"

main_pid=""
system_pid=""
radio_pid=""
events_pid=""

rotate_cleanup() {
    name=$1
    set -- "$LOG_ROOT/$name"-*.log
    [ -f "$1" ] || return 0
    count=$#
    while [ "$count" -gt "$KEEP_SEGMENTS" ]; do
        rm -f "$1"
        shift
        count=$((count - 1))
    done
    return 0
}

stop_children() {
    [ -n "$main_pid" ] && kill "$main_pid" 2>/dev/null
    [ -n "$system_pid" ] && kill "$system_pid" 2>/dev/null
    [ -n "$radio_pid" ] && kill "$radio_pid" 2>/dev/null
    [ -n "$events_pid" ] && kill "$events_pid" 2>/dev/null
    [ -n "$main_pid" ] && wait "$main_pid" 2>/dev/null
    [ -n "$system_pid" ] && wait "$system_pid" 2>/dev/null
    [ -n "$radio_pid" ] && wait "$radio_pid" 2>/dev/null
    [ -n "$events_pid" ] && wait "$events_pid" 2>/dev/null
    main_pid=""
    system_pid=""
    radio_pid=""
    events_pid=""
}

trap 'stop_children; exit 0' TERM INT
mkdir -p "$LOG_ROOT"

echo "hmg.logger start $(date)"
while true; do
    STAMP=$(date +%Y%m%d-%H%M%S 2>/dev/null)
    case "$STAMP" in
        ""|*[!0-9-]*) STAMP=$(date +%s 2>/dev/null) ;;
    esac
    case "$STAMP" in
        ""|*[!0-9-]*) STAMP=00000000-000000 ;;
    esac
    echo "hmg.logger segment $STAMP $(date)"

    logcat -b main -v threadtime > "$LOG_ROOT/main-$STAMP.log" 2>>"$DAEMON_ERR" &
    main_pid=$!
    logcat -b system -v threadtime > "$LOG_ROOT/system-$STAMP.log" 2>>"$DAEMON_ERR" &
    system_pid=$!
    logcat -b radio -v threadtime > "$LOG_ROOT/radio-$STAMP.log" 2>>"$DAEMON_ERR" &
    radio_pid=$!
    logcat -b events -v time > "$LOG_ROOT/events-$STAMP.log" 2>>"$DAEMON_ERR" &
    events_pid=$!

    if dmesg -c > "$LOG_ROOT/kernel-$STAMP.log" 2>>"$DAEMON_ERR"; then
        :
    else
        dmesg > "$LOG_ROOT/kernel-$STAMP.log" 2>>"$DAEMON_ERR"
    fi

    sleep "$SEGMENT_SECONDS"
    stop_children

    rotate_cleanup main
    rotate_cleanup system
    rotate_cleanup radio
    rotate_cleanup events
    rotate_cleanup kernel
done
