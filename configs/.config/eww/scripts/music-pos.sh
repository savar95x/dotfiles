#!/bin/bash
# Song position as JSON: every second, and at once when the song changes, seeks or pauses.
trap exit TERM INT HUP
trap 'kill $pid 2>/dev/null' EXIT

show() {
	read -r now total pct < <(mpc status '%currenttime% %totaltime% %percenttime%' 2>/dev/null | tr -d '%')
	new="{\"now\":\"${now:-0:00}\",\"total\":\"${total:-0:00}\",\"pct\":${pct:-0}}"
	[ "$new" = "$old" ] || echo "$new"
	old="$new"
}

while :; do
	exec 3< <(exec mpc idleloop player 2>/dev/null)
	pid=$!
	while :; do
		show
		read -r -t 1 -u 3 _
		code=$?
		[ $code -eq 0 ] || [ $code -gt 128 ] || break # not an event or a timeout: mpd is gone
	done
	sleep 1
done
