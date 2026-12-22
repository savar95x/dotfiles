#!/bin/bash
# Notification history for the calendar panel.
# notifs.sh list | hide <id> | clear | undo | arrived <mako's id>
#
# mako forgets its history when it stops, so this keeps its own: the last 50, on disk. mako runs
# "arrived" for each message (on-notify in its config). A removed one is only marked, so Undo can
# bring it back for five minutes; after that the next change deletes it for good.
STORE="${XDG_STATE_HOME:-$HOME/.local/state}/eww-notifs"
HISTORY="$STORE/history.json"
umask 077 # messages can be private
mkdir -p "$STORE"

# Apps send a path or only a name. The file for a name, in the icon themes used here
icon_path() {
	for f in {"$HOME/.local",/usr}/share/icons/{Papirus-Dark,Papirus}/48x48/{apps,status,devices,actions}/"$1".svg \
		{"$HOME/.local",/usr}/share/icons/hicolor/{48x48,64x64,128x128,256x256,scalable}/apps/"$1".{png,svg} \
		/usr/share/pixmaps/"$1".{png,svg}; do
		[ -f "$f" ] && echo "$f" && return
	done
}

tone() { # tone FILE DARK,LIGHT: its greys become shades between the two, transparent stays so
	magick "$1" \( +clone -alpha extract \) \( -clone 0 -alpha off -colorspace gray -auto-level -gamma 1.25 \
		-colorspace sRGB +level-colors "$2" \) -delete 0 +swap -alpha off -compose CopyOpacity -composite "PNG32:$1"
}

# A small copy of the picture $1, in $small, and what it is in $kind. The original can be a whole
# photo, which eww would read at full size every time the panel opens, or be deleted by its app.
# App icons are toned to the cream of the panels, or red if $2 (urgent); photos keep their colours.
picture() {
	small='' kind=none
	file="${1#file://}"
	[[ -z "$file" || "$file" = /* ]] || file="$(icon_path "$file")"
	[ -f "$file" ] || return
	case "$file" in
		*/icons/* | */pixmaps/* | *.svg) kind=icon tone=cream; [ "$2" = true ] && tone=red ;;
		*) kind=photo tone=photo ;;
	esac
	small="$STORE/$(md5sum < "$file" | cut -c1-32).$tone.png"
	[ -s "$small" ] && touch "$small" && return
	if gdk-pixbuf-thumbnailer -s 128 "$file" "$small.$$" 2> /dev/null; then
		case "$tone" in
			cream) tone "$small.$$" '#5a5247,#ebdbb2' ;;
			red) tone "$small.$$" '#6e3f3c,#e08b85' ;;
		esac 2> /dev/null
		mv "$small.$$" "$small"
	else
		rm -f "$small.$$"
		small='' kind=none
	fi
}

# change FILTER [jq options]: rewrite the history, one at a time, and never leave half a file
change() {
	filter="$1"
	shift
	(
		flock 9
		if ! jq -e 'type == "array"' "$HISTORY" > /dev/null 2>&1; then
			[ -s "$HISTORY" ] && mv "$HISTORY" "$HISTORY.broken"
			echo '[]' > "$HISTORY"
		fi
		jq -c "$@" "$filter" "$HISTORY" > "$HISTORY.new" && sync "$HISTORY.new" && mv "$HISTORY.new" "$HISTORY"
	) 9> "$STORE/lock"
}

arrived() {
	item="$({ makoctl list -j; makoctl history -j; } | jq -sc --argjson id "$1" \
		'add | map(select(.id == $id and .app_name != "osd" and .app_name != "scripts"))[0] // empty')"
	[ "$item" ] || return
	picture "$(jq -r '.app_icon // ""' <<< "$item")" "$(jq '.urgency == "critical"' <<< "$item")"
	# mako counts from 1 again when it restarts, so its id only means something together with this
	mako="$(cat /proc/sys/kernel/random/boot_id) $(gdbus call --session -d org.freedesktop.DBus -o /org/freedesktop/DBus \
		-m org.freedesktop.DBus.GetConnectionUnixProcessID org.freedesktop.Notifications 2> /dev/null)"
	change '(now * 1000 | floor) as $ms
		| map(select(.key != $key and (.removed == null or .removed > $ms - 300000)))
		| ([$ms, (map(.id) | max // 0) + 1] | max) as $id
		| . + [{id: $id, key: $key, at: now, app: ($item.app_name // ""), summary: ($item.summary // ""),
		        body: (($item.body // "") | gsub("<[^>]*>"; "") | .[:600]),
		        urgent: ($item.urgency == "critical"), icon: $icon, kind: $kind, removed: null}]
		| .[-50:]' --argjson item "$item" --arg key "$mako $1" --arg icon "$small" --arg kind "$kind"
	# pictures that no message uses any more
	find "$STORE" -name '*.png' -mmin +10 | grep -vxFf <(jq -r '.[].icon | select(. != "")' "$HISTORY") | xargs -r -d '\n' rm -f
}

list() {
	[ -s "$HISTORY" ] || echo '[]' > "$HISTORY"
	jq -c '
		def escape: gsub("\\\\"; "\\\\"); # eww reads a backslash as the start of a code
		def today: strflocaltime("%F") == (now | strflocaltime("%F"));
		def exactly: strflocaltime(if today then "Today, %-I:%M %p" else "%a %-d %b, %-I:%M %p" end);
		def when: (now - .) as $ago
			| if $ago < 60 then "now"
			  elif $ago < 3600 then "\($ago / 60 | floor) min"
			  elif today then strflocaltime("%-I:%M %p")
			  elif $ago < 6 * 86400 then strflocaltime("%a")
			  else strflocaltime("%-d %b") end;
		{undo: ((map(.removed // 0) | max // 0) > (now - 300) * 1000),
		 items: (map(select(.removed == null)) | reverse | map((.body | escape) as $body
			| {id, urgent, icon, kind, summary: (.summary | gsub("\\s+"; " ") | escape),
			   body: ($body | gsub("\\s+"; " ")),
			   full: ($body | gsub("\\s*\n\\s*"; "\n") | gsub("^\\s+|\\s+$"; "")),
			   lines: ($body | split("\n") | map(length / 42 | ceil) | add // 0),
			   when: (.at | when),
			   about: ([.app | select(. != "" and . != "notify-send") | escape] + [.at | exactly] | join("  ·  "))}))}' "$HISTORY"
}

case "$1" in
	arrived) arrived "$2"; exit ;;
	hide) change 'map(if .id == $id then .removed = (now * 1000 | floor) else . end)' --argjson id "$2" ;;
	clear) change '(now * 1000 | floor) as $ms | map(.removed //= $ms)' ;;
	undo) change '(map(.removed // 0) | max) as $last | map(if .removed == $last then .removed = null else . end)' ;;
	*) list; exit ;;
esac
eww update notifs="$(list)"
