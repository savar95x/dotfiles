#!/bin/sh
export TERMINAL=term
xrdb -load ~/.config/x11/xresources & # colours and cursor of X11 apps, like nsxiv
pkill swaybg; setsid -f swaybg -i "$(ls -1 ~/pix/walls/new/* | shuf -n 1)" -m fill &
~/.config/waybar/scripts/active.sh none # in case a panel was open at logout
pkill waybar; setsid -f ~/.local/repos/waybar/Waybar/build/waybar -c ~/.config/waybar/config.jsonc &
pgrep -fx "eww (daemon|open.*)" >/dev/null || setsid -f eww daemon >/dev/null 2>&1 # so the first panel opens right away
pkill -f "^wl-paste --watch .*clips.sh"; setsid -f wl-paste --watch ~/.config/eww/scripts/clips.sh arrived >/dev/null 2>&1 # clipboard history, under the calendar
pkill -f "scripts/health random"; setsid -f ~/.local/scripts/health random >/dev/null 2>&1 # a reminder every 40 to 90 minutes
~/.config/eww/scripts/night.sh start & # night light, as it was left
exit
