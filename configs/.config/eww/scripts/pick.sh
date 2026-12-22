#!/bin/bash
# Colour picker with a memory of the last five.
# pick.sh            click a pixel, copy its hex, remember it
# pick.sh copy HEX   copy a remembered colour
# pick.sh list       JSON for eww: {"last", "light", "slots": [5 x hex or ""]}
STORE="${XDG_STATE_HOME:-$HOME/.local/state}/eww-colours"
touch "$STORE"

list() {
	last="$(head -n1 "$STORE")"
	light=false
	if [ -n "$last" ]; then
		r=$((16#${last:1:2})) g=$((16#${last:3:2})) b=$((16#${last:5:2}))
		[ $(((r * 299 + g * 587 + b * 114) / 1000)) -gt 120 ] && light=true
	fi
	jq -Rnc --arg last "$last" --argjson light "$light" \
		'[inputs | select(. != "")] | {last: $last, light: $light, slots: (. + ["","","","",""])[:5]}' < "$STORE"
}

copy() {
	printf %s "$1" | wl-copy
	notify-send -a scripts "Colour copied" "$1" # "scripts" stays out of the history list
}

case "$1" in
	list) list ;;
	copy) [ -n "$2" ] && copy "$2" ;;
	*)
		at="$(slurp -p)" || exit
		hex="#$(grim -g "$at" -t ppm - | magick - -format '%[hex:p{0,0}]' info:- | cut -c1-6)"
		[[ "$hex" =~ ^#[0-9A-Fa-f]{6}$ ]] || exit 1
		copy "$hex"
		rest="$(grep -vix "$hex" "$STORE" | head -n4)"
		printf '%s\n%s\n' "$hex" "$rest" > "$STORE"
		eww update colours="$(list)"
		;;
esac
