#!/bin/sh
# Open one of the small panels under the bar: panel.sh wifi|bluetooth|battery|clock
# The same one again closes it. Whatever else is open closes first.
cd "$HOME/.config/eww" || exit
EWW=eww
. scripts/eww.sh

open="$(open_windows)"
[ "$open" ] && hide
case "$open" in *"$1_panel"*) exit ;; esac

"$HOME/.config/waybar/scripts/active.sh" "$1" # keep its icon in the bar lit

# Fill it before it shows, so it never opens with old or empty contents
case "$1" in
	wifi | bluetooth) ask update panel="$1" "$1=$("scripts/$1-page.py" list)" ;;
	battery) ask update panel=battery "battery=$(scripts/battery.py now)" ;;
	clock) ask update panel=clock "cal=$(scripts/month.py)" "notifs=$(scripts/notifs.sh list)" ;;
	*) exit 1 ;;
esac
show closer "$1_panel" || "$HOME/.config/waybar/scripts/active.sh" none
