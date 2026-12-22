#!/usr/bin/env bash
# Run a command once per swipe: scroll-once.sh mpc -q next
# One swipe on the touchpad sends many scroll events. Only the first one counts,
# the rest are ignored until scrolling has paused for 0.3s.

LAST="${XDG_RUNTIME_DIR:-/tmp}/waybar-scroll"

exec 9>>"$LAST"
flock 9
now=$(date +%s%3N)
last=$(tail -n 1 "$LAST")
echo "$now" > "$LAST"

(( now - ${last:-0} > 300 )) && exec "$@" 9>&-
exit 0
