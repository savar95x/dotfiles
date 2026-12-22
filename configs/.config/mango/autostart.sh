#!/bin/sh
export TERMINAL=foot
pkill swaybg; setsid -f swaybg -i "$(ls -1 ~/pix/walls/new/* | shuf -n 1)" -m fill &
~/.config/waybar/scripts/active.sh none # in case a panel was open at logout
pkill waybar; setsid -f ~/.local/repos/waybar/Waybar/build/waybar -c ~/.config/waybar/config.jsonc &
pgrep -fx "eww (daemon|open.*)" >/dev/null || setsid -f eww daemon >/dev/null 2>&1 # so the first panel opens right away
exit
