#!/bin/bash
# Clipboard history, a list in the calendar panel.
# clips.sh list | head | pick <id> | hide <id> | clear | undo | expire | arrived
# "head" is what its header in the panel says
#
# mango's autostart.sh runs "wl-paste --watch clips.sh arrived", so "arrived" runs on every copy.
# The last 500 are kept on disk, each in a file of its own: up to 20 MB each, and 1 GB together.
# A removed one is only marked, so Undo can bring it back: for five minutes, because it can be a
# password, or for a day after "Clear all". What a password manager marks as secret is never kept.
# Every removal is written to the file "log", without what it was, to tell what emptied the list.
STORE="${XDG_STATE_HOME:-$HOME/.local/state}/eww-clips"
HISTORY="$STORE/history.json"
KEEP=500
ROOM=1000000000
umask 077
mkdir -p "$STORE"

# change FILTER [jq options]: rewrite the history, one at a time, and never leave half a file.
# Then delete the files that nothing in it uses any more
change() {
	filter="$1"
	shift
	(
		flock 9
		if ! jq -e 'type == "array"' "$HISTORY" > /dev/null 2>&1; then
			[ -s "$HISTORY" ] && mv "$HISTORY" "$HISTORY.broken"
			echo '[]' > "$HISTORY"
		fi
		[ "$new" ] && mv "$new" "$STORE/$file" && [ -f "$new.png" ] && mv "$new.png" "$STORE/$file.png"
		jq -c "$@" "$filter | map(select(.removed == null or .until > now))" "$HISTORY" > "$HISTORY.new" \
			&& sync "$HISTORY.new" && mv "$HISTORY.new" "$HISTORY" || exit
		used="$(jq -r --arg s "$STORE" '.[].file | "\($s)/\(.)", "\($s)/\(.).png"' "$HISTORY")" || exit
		find "$STORE" -name 'clip-*' | grep -vxFf <(echo "$used") | xargs -r -d '\n' rm -f
	) 9> "$STORE/lock"
}

# note WHAT: a line in the log, with how many there were and what asked for it
note() {
	echo "$(date '+%F %T') $1, of $(jq 'map(select(.removed == null)) | length' "$HISTORY" 2> /dev/null), by $(ps -o args= -p $PPID | cut -c1-80)" >> "$STORE/log"
	[ "$(wc -l < "$STORE/log")" -gt 300 ] && tail -n 200 "$STORE/log" > "$STORE/log.new" && mv "$STORE/log.new" "$STORE/log"
}

arrived() {
	cat > /dev/null # wl-paste sends the contents too, but doesn't say what they are
	[ "$CLIPBOARD_STATE" = data ] || [ -z "$CLIPBOARD_STATE" ] || exit # empty, or a secret
	types="$(wl-paste --list-types 2> /dev/null)" || exit
	grep -q 'passwordManagerHint' <<< "$types" && exit
	# Copying a picture in a browser also offers its address as html; copying text never offers a picture
	if type="$(grep -m1 -x 'image/png' <<< "$types" || grep -m1 '^image/' <<< "$types")" && ! grep -q '^text/plain' <<< "$types"; then
		kind=picture
	elif type="$(grep -m1 '^text/plain' <<< "$types" || grep -m1 -xE 'UTF8_STRING|STRING|TEXT' <<< "$types")"; then
		kind=text
	else
		exit
	fi

	new="$(mktemp "$STORE/new.XXXXXX")"
	trap 'rm -f "$new" "$new.png"' EXIT
	timeout 10 wl-paste -n -t "$type" 2> /dev/null | head -c 20000001 > "$new"
	size="$(stat -c %s "$new")"
	[ "$size" -gt 0 ] && [ "$size" -le 20000000 ] || exit
	file="clip-$(sha256sum < "$new" | cut -c1-32)"

	if [ $kind = picture ]; then
		text="$(magick identify -format '%w × %h' "$new[0]" 2> /dev/null)"
		gdk-pixbuf-thumbnailer -s 128 "$new" "$new.png" 2> /dev/null
		lines=0
	else
		type=text/plain
		grep -q '[^[:space:]]' "$new" || exit
		text="$(head -c 4000 "$new" | iconv -c -f utf-8 -t utf-8 | tr -d '\000')"
		lines="$(grep -c '' "$new")"
		if [[ "$text" =~ ^[[:space:]]*#([0-9a-fA-F]{3}|[0-9a-fA-F]{6})[[:space:]]*$ ]]; then kind=color
		elif [[ "$text" =~ ^[[:space:]]*(https?|ftp)://[^[:space:]]+[[:space:]]*$ ]]; then kind=link
		fi
	fi
	# the same thing again only moves to the top
	change '([(now * 1000 | floor), (map(.id) | max // 0) + 1] | max) as $id
		| map(select(.file != $file))
		| . + [{id: $id, at: now, file: $file, type: $type, kind: $kind, lines: $lines,
		        text: ($text | gsub("\\s+"; " ") | gsub("^ | $"; "") | .[:200]), size: $size}]
		| map(select(.removed)) as $removed
		| [foreach (map(select(.removed == null)) | reverse | .[:$keep][]) as $c (0; . + ($c.size // 0); select(. <= $room) | $c)]
		| . + $removed | sort_by(.id)' --argjson size "$size" --argjson room "$ROOM" --arg file "$file" --arg type "$type" --arg kind "$kind" --arg text "$text" \
		--argjson lines "$lines" --argjson keep "$KEEP"
}

# What eww is given has to stay under 128 KB, the most that fits in one argument. So a row gets no more
# text than it shows, and if it is still too much, the oldest are left out here
list() {
	[ -s "$HISTORY" ] || echo '[]' > "$HISTORY"
	jq -e 'any(.removed != null and .until <= now)' "$HISTORY" > /dev/null 2>&1 && change .
	jq -c '
		def escape: gsub("\\\\"; "\\\\"); # eww reads a backslash as the start of a code
		def today: strflocaltime("%F") == (now | strflocaltime("%F"));
		def when: (now - .) as $ago
			| if $ago < 60 then "now"
			  elif $ago < 3600 then "\($ago / 60 | floor) min"
			  elif today then strflocaltime("%-I:%M %p")
			  elif $ago < 6 * 86400 then strflocaltime("%a")
			  else strflocaltime("%-d %b") end;
		map(select(.removed == null)) | reverse | map({id, kind,
			text: (if .kind == "picture" then "Picture" else (.text | .[:36] | escape) end),
			about: (if .kind == "picture" then .text elif .kind == "link" then "Link" elif .kind == "color" then "Colour"
				elif .lines > 1 then "\(.lines) lines" else "Text" end),
			when: (.at | when),
			look: (if .kind == "picture" then .file elif .kind == "color" then .text else "" end)})
		| until(tojson | utf8bytelength < 125000; .[:-10])' "$HISTORY"
}

head_row() {
	[ -s "$HISTORY" ] || echo '[]' > "$HISTORY"
	jq -c --arg s "$STORE" '{count: (map(select(.removed == null)) | length), undo: any(.removed != null and .until > now), store: $s}' "$HISTORY"
}

case "$1" in
	head) head_row; exit ;;
	arrived) arrived; exit ;;
	pick)
		IFS=$'\t' read -r file type < <(jq -r --argjson id "$2" '.[] | select(.id == $id) | [.file, .type] | @tsv' "$HISTORY")
		[ -f "$STORE/$file" ] && wl-copy -t "$type" < "$STORE/$file"
		exit ;;
	hide)
		note "removed one"
		change 'map(if .id == $id and .removed == null then .removed = now | .until = now + 300 else . end)' --argjson id "$2"
		setsid -f sh -c 'sleep 301; exec "$1" expire' - "$(realpath "$0")" > /dev/null 2>&1 ;;
	clear)
		note "cleared all"
		change 'now as $now | map(if .removed == null then .removed = $now | .until = $now + 86400 else . end)' ;;
	undo)
		note "undo"
		change '(map(.removed // 0) | max) as $last | map(if .removed == $last then del(.removed, .until) else . end)' ;;
	expire)
		change .
		eww --no-daemonize update "clip=$(head_row)" 2> /dev/null
		exit ;;
	*) list; exit ;;
esac
EWW=eww
. "$(dirname "$0")/eww.sh"
ask update "clips=$(list)" "clip=$(head_row)"
