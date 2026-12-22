#!/bin/bash
# Notification history for the control center, read from mako.
# notifs.sh list | hide <id> | clear
# mako can't delete history entries, so hidden ids are remembered here.
HIDDEN="${XDG_RUNTIME_DIR:-/tmp}/eww-notifs-hidden"
touch "$HIDDEN"

list() {
	makoctl history -j | jq -c --rawfile h "$HIDDEN" '
		($h | split("\n") | map(select(. != "") | tonumber)) as $hidden
		| map(select(.app_name != "osd" and .app_name != "scripts"))
		| map(select(.id as $i | $hidden | index($i) | not))
		| map({id, app: (.app_name // ""), summary: (.summary // ""),
		       body: ((.body // "") | gsub("<[^>]*>"; "") | gsub("\\s+"; " ")),
		       icon: ((.app_icon // "") | if startswith("/") then . else "" end),
		       urgent: (.urgency == "critical")})'
}

case "$1" in
	hide) echo "$2" >> "$HIDDEN" ;;
	clear) list | jq '.[].id' >> "$HIDDEN" ;;
	*) list; exit ;;
esac
eww update notifs="$(list)"
