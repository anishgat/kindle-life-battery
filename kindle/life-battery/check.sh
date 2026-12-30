#!/bin/sh
# Legacy-shell inspection v3: read system state; never invoke a clock setter.
INHERITED_TZ=${TZ-unset}
. "$(dirname "$0")/common.sh"
mkdir -p "$STATE" || exit 1
[ ! -f "$STATE/preflight.log" ] || cp "$STATE/preflight.log" "$STATE/preflight.previous.log"
exec > "$STATE/preflight.log" 2>&1
rm -f "$STATE/preflight.ok"
failures=0
fail() { failures=$((failures+1)); printf 'FAIL: %s\n' "$*"; }

# Search executable files directly; this legacy shell lacks the lookup builtin.
find_tool() {
    saved_ifs=$IFS
    IFS=:
    for tool_dir in $PATH; do
        IFS=$saved_ifs
        [ -n "$tool_dir" ] || tool_dir=.
        if [ -f "$tool_dir/$1" ] && [ -x "$tool_dir/$1" ]; then
            printf '%s\n' "$tool_dir/$1"
            return 0
        fi
        IFS=:
    done
    IFS=$saved_ifs
    return 1
}

printf 'Life Battery inspection v3. No clock, UI, power or network settings changed.\n'
printf 'Inherited TZ: %s\n' "$INHERITED_TZ"
printf 'Native local (without process TZ): '; (unset TZ; date '+%Y-%m-%d %H:%M:%S %Z %z')
printf 'UTC: '; date -u '+%Y-%m-%d %H:%M:%S %Z %z'
printf 'App Singapore view: '; date '+%Y-%m-%d %H:%M:%S %Z %z'
printf 'Epoch: '; epoch
printf 'UID: '; id -u
printf '\nShell path metadata:\n'
ls -l /bin/sh /bin/busybox 2>/dev/null
cat /etc/prettyversion.txt 2>/dev/null

# Gather these before readiness gates so a wrong date cannot hide the evidence.
printf '\nNative clock-helper sources (read only; never executed):\n'
for helper in /usr/sbin/setdate /usr/sbin/settz /usr/sbin/updatetime /usr/bin/dateTime.sh; do
    printf '\nNative helper source: %s\n' "$helper"
    if [ -f "$helper" ]; then
        ls -l "$helper"
        # This installed BusyBox explicitly supports -n, but not byte counts.
        if signature=$(head -n 1 "$helper"); then
            case "$signature" in
                '#!'*) cat "$helper" || fail "Could not read helper: $helper";;
                *) fail "Not a shell script; contents not printed: $helper";;
            esac
        else
            fail "Could not inspect helper: $helper"
        fi
    else
        fail "Missing helper: $helper"
    fi
done
printf '\nTimezone path metadata (no binary files printed):\n'
ls -ld /etc/localtime /etc/timezone /etc/TZ /var/local/system/tz 2>/dev/null

printf '\nRequired executable paths:\n'
for tool in awk date id cat cp head ls wc tr grep mkdir rm mv sleep lipc-get-prop lipc-set-prop lipc-wait-event start stop status; do
    if resolved=$(find_tool "$tool"); then printf '%s: %s\n' "$tool" "$resolved"; else fail "Missing executable: $tool"; fi
done
[ "$(id -u)" = 0 ] || fail 'Not running as root'
printf '\nGUI job: '
gui_status=$(status lab126_gui 2>&1)
printf '%s\n' "$gui_status"
case "$gui_status" in *start/running*) ;; *) fail 'GUI job not running';; esac
printf '\nPower state: '; lipc-get-prop com.lab126.powerd state
printf '\nCharging: '
charging=$(lipc-get-prop com.lab126.powerd isCharging 2>&1)
printf '%s\n' "$charging"
[ "$charging" = 0 ] || fail 'Unplug before display/sleep tests'
printf '\nEvent listener help:\n'
lipc-wait-event -h 2>&1
printf '\nFBInk screen info:\n'
if info=$("$FBINK" -e); then
    printf '%s\n' "$info"
    case "$info" in *"screenWidth=758;screenHeight=1024;"*) ;; *) fail 'Unexpected screen';; esac
else
    fail 'FBInk info failed'
fi

printf '\nAwk binary-byte check:\n'
byte_values=$(awk 'BEGIN {printf "%c%c%c",1,17,255}'; printf x)
expected_bytes=$(printf '\001\021\377x')
if [ "$byte_values" = "$expected_bytes" ]; then
    printf 'Awk bytes: PASS\n'
else
    fail 'Awk byte output differs from 1 17 255'
fi
printf '\nFixed-date calculation check:\n'
calculation=$(printf 'BEGIN {days=ordinal(2026,12,13)-ordinal(2005,9,21); printf "%.0f %.2f%%\n",days,100*days/(81.8*365.2425)}\n' | awk -f "$APP/math.awk" -f /dev/stdin)
printf '%s\n' "$calculation"
[ "$calculation" = '7753 25.95%' ] || fail 'Date/rounding check failed'
printf '\nRenderer check (count bytes only; no image drawn):\n'
render_bytes=$(awk -v ymd=2026-12-13 -f "$APP/math.awk" -f "$APP/render.awk" "$APP/assets.dat" | wc -c | tr -d ' \n')
printf 'Renderer bytes: %s\n' "$render_bytes"
[ "$render_bytes" = 776208 ] || fail 'Renderer output length differs from 776208'

printf '\nClock readiness:\n'
year=$(date +%Y)
case "$year" in
    202[6-9]|203[0-7]) printf 'Year within supported range: %s\n' "$year";;
    *) fail "Clock year outside supported range: $year";;
esac
native_offset=$(unset TZ; date +%z)
printf 'Native offset: %s\n' "$native_offset"
[ "$native_offset" = +0800 ] || fail 'Native timezone is not Singapore +0800'
printf '\nInspection complete. Failures: %s\n' "$failures"
if [ "$failures" -ne 0 ]; then
    printf 'NOT READY: review this log before any preview or wake trial.\n'
    exit 1
fi
printf 'Basic checks passed. Compare UTC/native/App clocks with a trusted current clock.\n'
printf 'Marker confirms basic checks only, not current-date accuracy or persistence.\n'
touch "$STATE/preflight.ok"
