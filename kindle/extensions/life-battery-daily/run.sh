#!/bin/sh
BASE=$(CDPATH= cd "$(dirname "$0")" && pwd) || exit 1
APP=/mnt/us/life-battery
FBINK=/mnt/us/libkh/bin/fbink
FRAMEBUFFER=/dev/fb0
STATE="$BASE/state"
LOCK=/tmp/life-battery-daily.lock
SHARED_LOCK=/tmp/life-battery.lock
export LC_ALL=C TZ=SGT-8
trap '' HUP
for other in /tmp/life-battery-gui-wake.lock /tmp/life-battery-gui-sleep.lock /tmp/life-battery-rtc-rearm.lock /tmp/life-battery-overnight.lock; do
    [ ! -d "$other" ] || exit 1
done
mkdir "$LOCK" 2>/dev/null || exit 1
mkdir "$SHARED_LOCK" 2>/dev/null || { rmdir "$LOCK"; exit 1; }
mkdir -p "$STATE" || { rmdir "$SHARED_LOCK" "$LOCK"; exit 1; }
exec > "$STATE/startup.log" 2>&1
request_pid=
request_ok=0
armed=0
completed=0
outcome=incomplete
target=0
log() { printf '%s [LB-DAILY] %s\n' "$(date '+%Y-%m-%d %H:%M:%S %z')" "$*"; }
epoch() { date +%s; }
cleanup() {
    exit_rc=$?
    trap '' TERM INT HUP
    if [ -n "$request_pid" ]; then kill "$request_pid" 2>/dev/null; wait "$request_pid" 2>/dev/null; fi
    log "Exit=$exit_rc outcome=$outcome completed=$completed armed=$armed target=$target; GUI left running"
    printf 'exit=%s outcome=%s completed=%s armed=%s target=%s\n' "$exit_rc" "$outcome" "$completed" "$armed" "$target" > "$STATE/status.txt.part"
    mv "$STATE/status.txt.part" "$STATE/status.txt"
    # Never clear global RTC state. A previously accepted alarm may wake stock once.
    rmdir "$SHARED_LOCK" "$LOCK" 2>/dev/null
    trap - EXIT
    exit "$exit_rc"
}
trap cleanup EXIT
trap 'outcome=interrupted; exit 1' TERM INT
fail() { outcome=$1; exit 1; }
user_exit() { outcome=$1; exit 0; }
snapshot() {
    log "Snapshot: $1"
    for prop in state status isCharging preventScreenSaver battLevel; do
        value=$(lipc-get-prop com.lab126.powerd "$prop" 2>&1); rc=$?
        log "$prop exit=$rc value=$value"
    done
    value=$(status lab126_gui 2>&1); log "GUI exit=$? value=$value"
    [ ! -r /proc/uptime ] || log "uptime=$(cat /proc/uptime)"
}
# Read-only readiness, including no GUI changes or charging/blocking overrides.
power_gate() {
    gate_state=$(lipc-get-prop com.lab126.powerd state) || return 1
    gate_charge=$(lipc-get-prop com.lab126.powerd isCharging) || return 1
    gate_prevent=$(lipc-get-prop com.lab126.powerd preventScreenSaver) || return 1
    gate_battery=$(lipc-get-prop com.lab126.powerd battLevel) || return 1
    gate_gui=$(status lab126_gui) || return 1
    log "Gate state=$gate_state charging=$gate_charge prevent=$gate_prevent battery=$gate_battery GUI=$gate_gui"
    [ "$gate_charge" = 0 ] && [ "$gate_prevent" = 0 ] || return 1
    case "$gate_battery" in ''|*[!0-9]*) return 1;; esac
    [ "$gate_battery" -ge "$2" ] && [ "$gate_battery" -le 100 ] || return 1
    printf '%s\n' "$gate_gui" | grep -q 'start/running' || return 1
    if [ "$1" = active ]; then [ "$gate_state" = active ]; else
        case "$gate_state" in screenSaver|suspended|readyToSuspend) return 0;; *) return 1;; esac
    fi
}
space_gate() {
    free_kb=$(df -k "$STATE" | awk 'END {print $4}')
    case "$free_kb" in ''|*[!0-9]*) return 1;; esac
    [ "$free_kb" -ge 20480 ]
}
schedule() {
    schedule_now=$(epoch)
    schedule_day=$(date '+%Y-%m-%d')
    schedule_value=$(awk -v now="$schedule_now" -v ymd="$schedule_day" -f "$APP/math.awk" -f "$BASE/calendar.awk") || return 1
    set -- $schedule_value
    [ "$#" = 2 ] || return 1
    target=$1; target_day=$2
    delay=$((target-schedule_now))
    # Leave time for native screensaver entry/ready before scheduling the first sleep.
    [ "$delay" -ge 300 ] && [ "$delay" -le 86400 ]
}
rotate_cycle() {
    # Only this new app's two generated cycle caches rotate; old diagnostics untouched.
    rm -rf "$STATE/previous" || return 1
    [ ! -d "$STATE/current" ] || mv "$STATE/current" "$STATE/previous" || return 1
    mkdir "$STATE/current" || return 1
    RUN="$STATE/current"
    exec > "$RUN/result.log" 2>&1
    printf 'pid=%s target=%s target_day=%s completed=%s\n' "$$" "$target" "$target_day" "$completed" > "$STATE/status.txt.part"
    mv "$STATE/status.txt.part" "$STATE/status.txt" || return 1
    phase_start=$(epoch)
    phase_deadline=$((phase_start+300))
    deadline=$((target+180))
    loops=0; idle_waits=0; arm_count=0; armed=0; seen_suspend=0
    last_epoch=$phase_start
    printf 'start=%s target=%s target_day=%s completed=%s\n' "$phase_start" "$target" "$target_day" "$completed" > "$RUN/plan.txt"
    log "Cycle target=$target ($target_day 00:01 SGT) completed=$completed"
}
render() {
    render_day=$(date '+%Y-%m-%d')
    log "Rendering $render_day into $1"
    awk -v ymd="$render_day" -f "$APP/math.awk" -f "$APP/render.awk" "$APP/assets.dat" > "$1.part" || return 1
    [ "$(wc -c < "$1.part" | tr -d ' \n')" = 776208 ] || return 1
    mv "$1.part" "$1"
}
draw() {
    "$FBINK" -c -f -w -g "file=$1"
    draw_rc=$?; log "Draw $2 exit=$draw_rc"
    [ "$draw_rc" = 0 ]
}
capture() {
    [ -r "$FRAMEBUFFER" ] || return 1
    dd if="$FRAMEBUFFER" of="$RUN/fb-$1.bin" bs=768 count=1024 2> "$RUN/fb-$1-read.log"
    capture_rc=$?
    [ "$capture_rc" = 0 ] && [ "$(wc -c < "$RUN/fb-$1.bin" | tr -d ' \n')" = 786432 ]
}
log 'Daily GUI-running display; fixed 00:01 Singapore targets; manual wake exits; no boot hook'
snapshot startup
[ -f "$APP/state/preflight.ok" ] || fail no-preflight
power_gate active 50 || fail startup-gate-refused
space_gate || fail low-storage
schedule || fail invalid-clock-or-start-window
info=$("$FBINK" -e) || fail fbink-info-failed
case "$info" in *'screenWidth=758;screenHeight=1024;'*) ;; *) fail unexpected-screen;; esac
case "$info" in *'BPP=8;lineLength=768;'*) ;; *) fail unexpected-framebuffer;; esac
rotate_cycle || fail state-rotation-failed
printf '%s\n' "$info" > "$RUN/fbink-info.txt"
snapshot initial
render "$RUN/before.pgm" || fail render-failed
printf '%s\n' "$render_day" > "$RUN/before-date.txt"
seen_sleep=0
(
    exec > "$RUN/sleep-request.log" 2>&1
    sleep 2
    power_gate active 50 || { printf '1\n' > "$RUN/request-exit.txt"; exit 1; }
    worker_now=$(epoch)
    [ "$worker_now" -le "$phase_deadline" ] && [ $((target-worker_now)) -ge 300 ] || { printf '1\n' > "$RUN/request-exit.txt"; exit 1; }
    log "Requesting powerButton=1 target=$target"
    lipc-set-prop -i com.lab126.powerd powerButton 1
    request_rc=$?
    printf '%s\n' "$request_rc" > "$RUN/request-exit.txt"
    log "Sleep request exit=$request_rc"
) &
request_pid=$!
while :; do
    loops=$((loops+1))
    [ "$loops" -le 64 ] || fail event-limit
    event=$(lipc-wait-event -s 20 com.lab126.powerd '*' 2>&1); event_rc=$?
    now=$(epoch)
    printf '%s exit=%s event=%s\n' "$now" "$event_rc" "$event" >> "$RUN/events-control.log"
    [ "$now" -ge "$last_epoch" ] || fail clock-moved-backward
    last_epoch=$now
    if [ -n "$request_pid" ] && [ -f "$RUN/request-exit.txt" ]; then
        wait "$request_pid"; request_pid=
        [ "$(cat "$RUN/request-exit.txt")" = 0 ] || fail sleep-request-failed
        request_ok=1
    fi
    if [ "$event_rc" != 0 ] || [ -z "$event" ]; then
        [ "$now" -lt "$deadline" ] || fail missed-target
        [ "$seen_suspend" = 1 ] || [ "$now" -le "$phase_deadline" ] || fail suspend-timeout
        idle_waits=$((idle_waits+1)); [ "$idle_waits" -le 12 ] || fail idle-wait-limit
        check_charge=$(lipc-get-prop com.lab126.powerd isCharging) || fail state-query-failed
        check_state=$(lipc-get-prop com.lab126.powerd state) || fail state-query-failed
        [ "$check_charge" = 0 ] || user_exit charging
        if [ "$seen_sleep" = 1 ] && [ "$check_state" = active ]; then user_exit manual-wake; fi
        sleep 1
        continue
    fi
    case "$event" in
        outOfScreenSaver*|charging*|usbConfigured*) user_exit manual-wake-or-cable;;
        wakeupFromSuspend*)
            printf 'observed=%s target=%s event=%s\n' "$now" "$target" "$event" > "$RUN/resume.txt"
            [ "$armed" = 1 ] && [ "$seen_suspend" = 1 ] || fail wake-without-arm-or-suspend
            [ "$now" -ge $((target-15)) ] && [ "$now" -le $((target+90)) ] || user_exit unscheduled-or-manual-wake
            wake_epoch=$now
            sleep 15
            power_gate sleeping 20 || user_exit wake-gate-refused
            [ "$request_ok" = 1 ] || fail missing-initial-request
            [ "$(epoch)" -ge "$target" ] || fail wake-before-target
            [ "$(date '+%Y-%m-%d')" = "$target_day" ] || fail wrong-wake-date
            space_gate || fail low-storage
            render "$RUN/after.pgm" || fail wake-render-failed
            [ "$render_day" = "$target_day" ] || fail wrong-render-date
            draw "$RUN/after.pgm" daily-refresh || fail wake-draw-failed
            capture after-wake || fail wake-capture-failed
            sleep 3
            capture after-wake-3s || fail wake-capture-failed
            snapshot after-refresh
            completed=$((completed+1))
            printf 'target=%s observed=%s day=%s completed=%s\n' "$target" "$wake_epoch" "$render_day" "$completed" > "$RUN/refresh-ok.txt"
            log "Refresh complete day=$render_day completed=$completed"
            old_target=$target
            schedule || fail invalid-next-clock
            [ "$target" -gt "$old_target" ] && [ "$target" -eq $((old_target+86400)) ] || fail nonconsecutive-target
            power_gate sleeping 20 || user_exit post-refresh-gate-refused
            rotate_cycle || fail state-rotation-failed
            cp "$STATE/previous/after.pgm" "$RUN/before.pgm" || fail cache-copy-failed
            printf '%s\n' "$render_day" > "$RUN/before-date.txt"
            seen_sleep=1
            # Native GUI screensaver state returns to ready/suspend by itself.
            # Never synthesize another powerButton; it might wake instead of sleep.
            log 'Awaiting native ready events for next date; no second power request'
            ;;
        *)
            [ "$now" -lt "$deadline" ] || fail missed-target
            [ "$seen_suspend" = 1 ] || [ "$now" -le "$phase_deadline" ] || fail suspend-timeout
            case "$event" in
                goingToScreenSaver*)
                    if [ "$seen_sleep" = 0 ]; then
                        sleep 3
                        page_state=$(lipc-get-prop com.lab126.powerd state) || fail state-query-failed
                        [ "$page_state" = screenSaver ] || fail not-in-screensaver
                        # Render again if midnight passed during initial entry.
                        if [ "$(date '+%Y-%m-%d')" != "$render_day" ]; then
                            render "$RUN/before.pgm" || fail render-failed
                            printf '%s\n' "$render_day" > "$RUN/before-date.txt"
                        fi
                        draw "$RUN/before.pgm" initial || fail draw-failed
                        capture after-draw || fail capture-failed
                        sleep 3; capture after-draw-3s || fail capture-failed
                        seen_sleep=1
                    fi
                    ;;
                readyToSuspend*)
                    [ "$seen_sleep" = 1 ] || fail ready-without-entry
                    [ "$seen_suspend" = 0 ] || fail ready-after-suspend
                    [ "$arm_count" -lt 12 ] || fail arm-count-limit
                    arm_state=$(lipc-get-prop com.lab126.powerd state) || fail arm-state-query-failed
                    arm_charge=$(lipc-get-prop com.lab126.powerd isCharging) || fail arm-state-query-failed
                    [ "$arm_charge" = 0 ] || user_exit charging
                    [ "$arm_state" = readyToSuspend ] || fail stale-ready-event
                    now=$(epoch)
                    [ "$now" -le "$phase_deadline" ] || fail arm-phase-expired
                    seconds=$((target-now))
                    [ "$seconds" -ge 15 ] && [ "$seconds" -le 86400 ] || fail invalid-arm-window
                    arm_count=$((arm_count+1))
                    lipc-set-prop -i com.lab126.powerd rtcWakeup "$seconds"
                    arm_rc=$?
                    printf 'attempt=%s observed=%s target=%s seconds=%s exit=%s event=%s\n' "$arm_count" "$now" "$target" "$seconds" "$arm_rc" "$event" >> "$RUN/rtc-attempts.txt"
                    [ "$arm_rc" = 0 ] || fail rtc-arm-failed
                    armed=1
                    ;;
                suspending*)
                    [ "$armed" = 1 ] || fail suspend-without-arm
                    seen_suspend=1
                    printf 'observed=%s target=%s\n' "$now" "$target" > "$RUN/suspending.txt"
                    ;;
                *) log "Other event: $event";;
            esac
            ;;
    esac
done
