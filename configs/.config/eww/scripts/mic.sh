#!/bin/bash
# mic.sh            print true while the mic is off, and again whenever that changes (for eww)
# mic.sh toggle     turn it off or on
#
# Off is more than muted. A muted mic still looks fine to apps: they record silence, and you
# only notice when you are done talking. So this takes the microphone out of the sound card's
# profile, and apps find none, like on a phone. WirePlumber remembers it after a restart.

sources() { pactl list sources short 2>/dev/null | awk '$2 !~ /\.monitor$/'; }
# something else may have muted it, and then it is just as useless
is_off() {
	if [ -z "$(sources)" ] || [ "$(pactl get-source-mute @DEFAULT_SOURCE@)" = "Mute: yes" ]; then echo true; else echo false; fi
}

# every sound card with its profile: "alsa_card.x output:analog-stereo+input:analog-stereo"
cards() { pactl -f json list cards | jq -r '.[] | select(.name | startswith("alsa_card")) | "\(.name) \(.active_profile)"'; }

# the best profile of card $1 with the same output $2 as now, and a mic
with_mic() {
	pactl -f json list cards | jq -r --arg card "$1" --arg out "$2" '
		[.[] | select(.name == $card) | .profiles | to_entries[]
			| select((.key | startswith($out + "+input:")) or ($out == "off" and (.key | startswith("input:"))))]
		| max_by(.value.priority) | .key // empty'
}

case "$1" in
	toggle)
		off=$(is_off)
		cards | grep -qE '[ +]input:' || off=true
		# otherwise a Bluetooth headset offers its mic all the time
		wpctl settings --save bluetooth.autoswitch-to-headset-profile "$off" >/dev/null
		cards | while read -r card profile; do
			if [ "$off" = true ]; then
				case "$profile" in *input:*) continue ;; esac # there already, only muted
				new=$(with_mic "$card" "$profile")
			else
				case "$profile" in
					*+input:*) new=${profile%%+input:*} ;;
					input:*) new=off ;;
					*) new= ;;
				esac
			fi
			[ "$new" ] && pactl set-card-profile "$card" "$new"
		done
		[ "$off" = true ] || exit 0
		for _ in 1 2 3 4 5 6 7 8 9 10; do # it takes a moment to appear
			[ "$(sources)" ] && break
			sleep 0.05
		done
		pactl set-source-mute @DEFAULT_SOURCE@ 0
		;;
	*)
		last=$(is_off)
		echo "$last"
		pactl subscribe | grep --line-buffered -E "'(new|change|remove)' on source #" | while read -r _; do
			now=$(is_off)
			[ "$now" = "$last" ] || echo "$now"
			last=$now
		done
		;;
esac
