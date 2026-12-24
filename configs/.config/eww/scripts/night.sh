#!/bin/bash
# Night light. The times are in ~/.config/gammastep/config.ini.
# night.sh                    print {"mode":"auto","warmth":78} (for eww)
# night.sh start              as it was left (mango/autostart.sh)
# night.sh mode off|auto|on   auto follows the times, on is warm right away
# night.sh warmth 0-100       how warm it gets, in auto as well
# On Wayland night.py does the work and glides to every change. On X11 gammastep does, which jumps.
[ -n "$WAYLAND_DISPLAY" ] && EWW=eww || EWW=eww-x11
STATE="${XDG_STATE_HOME:-$HOME/.local/state}/night-light"
RUN="${XDG_RUNTIME_DIR:-/tmp}"

# in one step, or a quick second click reads it half written and the warmth is lost
save() { echo "$mode $warmth" > "$STATE.$$" && mv "$STATE.$$" "$STATE"; }
load() { read -r m w 2>/dev/null < "$STATE" && mode=$m warmth=$w; }
show() { echo "{\"mode\":\"$mode\",\"warmth\":$warmth}"; }
mode=auto warmth=83 # 2700K
load

apply() {
	[ -z "$WAYLAND_DISPLAY" ] && { x11; return; }
	if flock -ns "$RUN/night-light.pid" true; then # nobody holds it, so it isn't running
		pkill -x gammastep # only one program can have the screen's colours
		setsid -f "$(dirname "$0")/night.py" >/dev/null 2>&1
	else
		kill -USR1 "$(cat "$RUN/night-light.pid")"
	fi
}

x11() {
	exec 9> "$RUN/night-light.lock"
	flock 9
	load # two quick clicks can get here in the wrong order: what was saved last counts
	pkill -x redshift # dwm starts it, and the two would fight
	pkill -x gammastep
	for _ in {1..50}; do pgrep -x gammastep >/dev/null || break; sleep 0.01; done
	temp=$((6000 - warmth * 40)) # 6000K, hardly anything, to 2000K, candlelight
	case "$mode" in
		auto) setsid -f gammastep -r -t "6500:$temp" >/dev/null 2>&1 9>&- ;;
		on) setsid -f gammastep -r -t "$temp:$temp" >/dev/null 2>&1 9>&- ;;
		*) gammastep -x >/dev/null 2>&1 ;;
	esac
}

case "$1" in
	start) apply ;;
	mode)
		case "$2" in off | auto | on) mode=$2 ;; *) exit 1 ;; esac
		save
		$EWW update night="$(show)" # first, so the click answers at once
		apply
		load
		[ "$mode" = "$2" ] || $EWW update night="$(show)" # another click was quicker
		;;
	warmth)
		warmth=${2%.*}
		save
		if [ -z "$WAYLAND_DISPLAY" ]; then
			# gammastep has to start again for this, so wait until the slider rests
			sleep 0.25
			read -r _ now < "$STATE"
			[ "$now" = "$warmth" ] && [ "$mode" != off ] || exit 0
		fi
		apply
		;;
	*) show ;;
esac
exit 0
