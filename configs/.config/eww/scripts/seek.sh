#!/bin/sh
# eww may also call this when the bar moves by itself, so ignore tiny changes
now=$(mpc status '%percenttime%' | tr -dc 0-9)
to=${1%.*}
d=$((to - ${now:-0}))
[ "${d#-}" -gt 1 ] && mpc -q seek "$to%"
