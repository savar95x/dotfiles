#!/bin/sh
# drawer.sh NAME: toggle a drawer. If the other one is open it folds away first.
now="$(eww get drawer)"
[ "$now" = "$1" ] && exec eww update drawer=none
if [ "$now" != none ]; then
	eww update drawer=none
	sleep 0.13 # the revealers take 240ms, but by now they have all but closed
fi
eww update drawer="$1"
