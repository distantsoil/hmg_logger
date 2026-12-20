#!/system/bin/sh
# HMG Logger: capture all readable logcat buffers and kernel messages continuously.
# Runs as the NEMESIS service hmg.logger/logger (uid=root, mode=restart).

export PATH=/data/nemesis/bin:/sbin:/vendor/bin:/system/sbin:/system/bin:/system/xbin
umask 077

LOG_ROOT=/data/nemesis/logs/hmg.logger
SEQ_FILE="$LOG_ROOT/.seq"
SEGMENT_SECONDS=300
KEEP_SEGMENTS=72

main_pid=""
system_pid=""
radio_pid=""
events_pid=""
sleep_pid=""
CURRENT_SEQ=""
CURRENT_STAMP=""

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

next_seq() {
    seq=0
    [ -f "$SEQ_FILE" ] && seq=$(cat "$SEQ_FILE" 2>/dev/null)
    case "$seq" in
        ""|*[!0-9]*) seq=0 ;;
    esac
    seq=$((seq + 1))
    echo "$seq" > "$SEQ_FILE" 2>/dev/null
    CURRENT_SEQ=$seq
    while [ ${#CURRENT_SEQ} -lt 6 ]; do
        CURRENT_SEQ="0$CURRENT_SEQ"
    done
}

save_kernel() {
    [ -n "$CURRENT_SEQ" ] || return 0
    dmesg > "$LOG_ROOT/kernel-$CURRENT_SEQ-$CURRENT_STAMP.log" 2>>"$LOG_ROOT/errors-$CURRENT_SEQ-$CURRENT_STAMP.log"
}

stop_children() {
    [ -n "$sleep_pid" ] && kill "$sleep_pid" 2>/dev/null
    [ -n "$main_pid" ] && kill "$main_pid" 2>/dev/null
    [ -n "$system_pid" ] && kill "$system_pid" 2>/dev/null
    [ -n "$radio_pid" ] && kill "$radio_pid" 2>/dev/null
    [ -n "$events_pid" ] && kill "$events_pid" 2>/dev/null
    [ -n "$sleep_pid" ] && wait "$sleep_pid" 2>/dev/null
    [ -n "$main_pid" ] && wait "$main_pid" 2>/dev/null
    [ -n "$system_pid" ] && wait "$system_pid" 2>/dev/null
    [ -n "$radio_pid" ] && wait "$radio_pid" 2>/dev/null
    [ -n "$events_pid" ] && wait "$events_pid" 2>/dev/null
    sleep_pid=""
    main_pid=""
    system_pid=""
    radio_pid=""
    events_pid=""
}

trap 'save_kernel; stop_children; sync; exit 0' TERM INT
mkdir -p "$LOG_ROOT"

echo "hmg.logger start $(date)"
while true; do
    rotate_cleanup main
    rotate_cleanup system
    rotate_cleanup radio
    rotate_cleanup events
    rotate_cleanup kernel
    rotate_cleanup errors

    next_seq
    STAMP=$(date +%Y%m%d-%H%M%S 2>/dev/null)
    case "$STAMP" in
        ""|*[!0-9-]*) STAMP=$(date +%s 2>/dev/null) ;;
    esac
    case "$STAMP" in
        ""|*[!0-9-]*) STAMP=00000000-000000 ;;
    esac
    CURRENT_STAMP=$STAMP
    ERR_FILE="$LOG_ROOT/errors-$CURRENT_SEQ-$CURRENT_STAMP.log"
    echo "hmg.logger segment $CURRENT_SEQ $STAMP $(date)"

    save_kernel
    logcat -b main -v threadtime > "$LOG_ROOT/main-$CURRENT_SEQ-$STAMP.log" 2>>"$ERR_FILE" &
    main_pid=$!
    logcat -b system -v threadtime > "$LOG_ROOT/system-$CURRENT_SEQ-$STAMP.log" 2>>"$ERR_FILE" &
    system_pid=$!
    logcat -b radio -v threadtime > "$LOG_ROOT/radio-$CURRENT_SEQ-$STAMP.log" 2>>"$ERR_FILE" &
    radio_pid=$!
    logcat -b events -v time > "$LOG_ROOT/events-$CURRENT_SEQ-$STAMP.log" 2>>"$ERR_FILE" &
    events_pid=$!

    sleep "$SEGMENT_SECONDS" &
    sleep_pid=$!
    wait "$sleep_pid" 2>/dev/null
    sleep_pid=""
    stop_children
    save_kernel
    sync
done
