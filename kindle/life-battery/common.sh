#!/bin/sh
APP=$(CDPATH= cd "$(dirname "$0")" && pwd) || exit 1
export LC_ALL=C TZ=SGT-8
FBINK=/mnt/us/libkh/bin/fbink
STATE="$APP/state"
LOCK=/tmp/life-battery.lock
today() { date '+%Y-%m-%d'; }
epoch() { date +%s; }
log() { printf '%s %s\n' "$(date '+%Y-%m-%d %H:%M:%S %z')" "$*"; }
render() {
    awk -v ymd="$1" -f "$APP/math.awk" -f "$APP/render.awk" "$APP/assets.dat" > "$2.part" || return 1
    [ "$(wc -c < "$2.part" | tr -d ' ')" = 776208 ] || return 1
    mv "$2.part" "$2"
}
show_page() {
    render "$(today)" /tmp/life-battery.pgm || return 1
    "$FBINK" -c -f -w -g file=/tmp/life-battery.pgm || return 1
    log "rendered $(today)"
}
next_midnight() {
    # Absolute epoch, next Singapore midnight plus 60s; no date -d or DST needed.
    epoch | awk '{printf "%.0f\n", (int(($1+28800)/86400)+1)*86400-28800+60}'
}
