#!/bin/sh
# Open one of the small panels under the bar: panel.sh wifi|bluetooth|battery|clock|clipboard
# "clipboard" is the clock's panel with that list open
# The same one again closes it. Whatever else is open closes first.
cd "$HOME/.config/eww" || exit
EWW=eww
. scripts/eww.sh
section=none
[ "$1" = clipboard ] && section=clips && set -- clock

open="$(open_windows)"
[ "$open" ] && hide
case "$open" in *"$1_panel"*) exit ;; esac

"$HOME/.config/waybar/scripts/active.sh" "$1" # keep its icon in the bar lit

# Fill it before it shows, so it never opens with old or empty contents
case "$1" in
	wifi | bluetooth) ask update panel="$1" "$1=$("scripts/$1-page.py" list)" ;;
	battery) ask update panel=battery "battery=$(scripts/battery.py now)" ;;
	clock)
		[ $section = none ] && [ -e "${XDG_STATE_HOME:-$HOME/.local/state}/eww-notifs/open" ] && section=notifs # as it was left
		ask update panel=clock section=$section filled=none note=-1 was=-1 gone=, gone_count=0 "clips=$(scripts/clips.sh list)" "clip=$(scripts/clips.sh head)" \
			"cal=$(scripts/month.py)" "notifs=$(scripts/notifs.sh list)" ;;
	*) exit 1 ;;
esac
show closer "$1_panel" || "$HOME/.config/waybar/scripts/active.sh" none
