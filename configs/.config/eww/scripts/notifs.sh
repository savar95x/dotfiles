#!/bin/bash
# Notification history for the calendar panel.
# notifs.sh list | hide <id> | drop <id> <id of its group> | clear | undo | show | arrived <mako's id>
#
# One app is one group. In a browser or a chat app, each chat is a group of its own: there the title
# is the name of the person or the group. A browser doesn't say which site a message is from.
# A group goes by the id of its oldest message, and "hide" removes the whole group, "drop" one message.
#
# mako forgets its history when it stops, so this keeps its own, on disk: the last 500. mako runs
# "arrived" for each message (on-notify in its config). A removed one is only marked, so Undo can
# bring it back for five minutes; after that the next change deletes it for good.
STORE="${XDG_STATE_HOME:-$HOME/.local/state}/eww-notifs"
HISTORY="$STORE/history.json"
GROUP='def group: if .app | test("^$|^notify-send$|firefox|librewolf|zen|chrom|brave|vivaldi|edge|zapzap|whatsapp|telegram|discord|vesktop|signal|element|slack"; "i")
	then [.app, .summary] else [.app] end;'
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
	change "$GROUP"' (now * 1000 | floor) as $ms
		| map(select(.key != $key and (.removed == null or .removed > $ms - 300000)))
		| ([$ms, (map(.id) | max // 0) + 1] | max) as $id
		| . + [{id: $id, key: $key, at: now, app: ($item.app_name // ""), summary: ($item.summary // ""),
		        body: (($item.body // "") | gsub("<[^>]*>"; "") | .[:600]),
		        urgent: ($item.urgency == "critical"), icon: $icon, kind: $kind, removed: null}]
		| .[-500:]' --argjson item "$item" --arg key "$mako $1" --arg icon "$small" --arg kind "$kind"
	# pictures that no message uses any more
	find "$STORE" -name '*.png' -mmin +10 | grep -vxFf <(jq -r '.[].icon | select(. != "")' "$HISTORY") | xargs -r -d '\n' rm -f
}

# What eww is given has to stay under 128 KB, the most that fits in one argument. If the messages are
# too long for that together, each is cut shorter, and if they are still too much, the oldest are left out
list() {
	[ -s "$HISTORY" ] || echo '[]' > "$HISTORY"
	jq -c "$GROUP"'
		def escape: gsub("\\\\"; "\\\\"); # eww reads a backslash as the start of a code
		def today: strflocaltime("%F") == (now | strflocaltime("%F"));
		def exactly: strflocaltime(if today then "Today, %-I:%M %p" else "%a %-d %b, %-I:%M %p" end);
		def when: (now - .) as $ago
			| if $ago < 60 then "now"
			  elif $ago < 3600 then "\($ago / 60 | floor) min"
			  elif today then strflocaltime("%-I:%M %p")
			  elif $ago < 6 * 86400 then strflocaltime("%a")
			  else strflocaltime("%-d %b") end;
		def view($most):
		{undo: ((map(.removed // 0) | max // 0) > (now - 300) * 1000),
		 # newest first. One that was just removed still counts, so that its group stays where it is
		 items: (map(select((.removed // infinite) > (now - 300) * 1000)) | group_by(group) | sort_by(-(map(.id) | max))
			| map(map(select(.removed == null)) | sort_by(-.id) | select(length > 0))
			| map(. as $all | (map(.summary) | unique | length == 1) as $same | .[0] | (.body | (if $most < 220 and length > $most then .[:$most - 1] + "…" else . end) | escape) as $body
			| {id, urgent, icon, kind, summary: (.summary | gsub("\\s+"; " ") | escape),
			   body: ($body | gsub("\\s+"; " ")),
			   when: (.at | when),
			   about: ([.app | select(. != "" and . != "notify-send") | escape] + [.at | exactly] | join("  ·  ")),
			   count: 1, bits: [{id, title: (if .summary | length > 26 then .summary | escape else "" end),
			      text: ($body | gsub("\\s*\n\\s*"; "\n") | gsub("^\\s+|\\s+$"; "")), when: ""}]}
			| if ($all | length) == 1 then . else . + {
			   id: $all[-1].id, count: ($all | length), urgent: ($all | any(.urgent)),
			   summary: (if $same then .summary else ($all[0].app | escape) end),
			   body: (if $same then .body else .summary end),
			   about: "\($all | length) \(if $same then "messages" else "notifications" end)",
			   bits: ($all | map({id, title: (if $same then "" else .summary | gsub("\\s+"; " ") | escape end),
			      text: (.body | gsub("\\s+"; " ") | if length > $most then .[:$most - 1] + "…" else . end | escape), when: (.at | when)}))}
			  end
			# px of each message, and of all that is under the row, roughly
			| .bits |= map(.size = (.text | split("\n") | map(length / 34 | ceil) | add // 0) * 17 + (if .title == "" then 14 else 31 end))
			| .size = (.bits | map(.size) | add) + 10
			| .tall = (.size > 226) | .size = ([.size, 234] | min)
			| .chat = $same))};
		def fits: tojson | utf8bytelength < 125000;
		. as $all | first((220, 120, 60, 30 | . as $most | $all | view($most) | select(fits)),
			($all | until(view(30) | fits; .[20:]) | view(30)))' "$HISTORY"
}

# open_group ID ITEMS: the id, height and "tall" of the group that message ID is in, if any of it is left
open_group() {
	jq -r "$GROUP"' (map(select(.id == $id))[0] // empty | group) as $g
		| (map(select(.removed == null and group == $g).id) | min) as $oldest
		| $items.items[] | select(.id == $oldest) | "\(.id) \(.size) \(.tall)"' --argjson id "$1" --argjson items "$2" "$HISTORY"
}

# Send the list to the panel. An open group stays open, though its id changes with its oldest message
show() {
	items="$(list)"
	note="$(eww --no-daemonize get note 2> /dev/null)"
	[ "${note:--1}" != -1 ] && read -r note size _ < <(open_group "$note" "$items")
	eww --no-daemonize update note="${note:--1}" note_size="${size:-0}" gone=, gone_count=0 "notifs=$items" 2> /dev/null
}

case "$1" in
	arrived)
		arrived "$2"
		# Show it if the panel is open, but not while a message is open: that would scroll it away from
		# what is being read. unfold.sh catches up
		[ "$(eww --no-daemonize get panel 2> /dev/null)" = clock ] && [ "$(eww --no-daemonize get note 2> /dev/null)" = -1 ] || exit ;;
	hide) change "$GROUP"' (now * 1000 | floor) as $ms | (map(select(.id == $id))[0] | group) as $g
		| map(if group == $g then .removed //= $ms else . end)' --argjson id "$2" ;;
	drop)
		change '(now * 1000 | floor) as $ms | map(if .id == $id then .removed //= $ms else . end)' --argjson id "$2"
		sleep 0.25 # it slides away (panels.yuck)
		# Another one was removed since, which does the rest, or the group was closed, and unfold.sh does
		[[ "$(eww get gone)" = *",$2," && "$(eww get note)" = "$3" ]] || exit
		# While the group still scrolls, leave it alone: a new list would start at its top again
		[[ "$(open_group "$2" "$(list)")" = *true ]] && exit ;;
	clear) change '(now * 1000 | floor) as $ms | map(.removed //= $ms)' ;;
	undo)
		last="$(jq -r '(map(.removed // 0) | max) as $last | if $last == 0 then empty else map(select(.removed == $last).id) | join(",") end' "$HISTORY")"
		change '(map(.removed // 0) | max) as $last | map(if .removed == $last then .removed = null else . end)'
		# one that only slid away slides back
		gone="$(eww get gone)"
		[[ "$last" && "$gone" = *",$last," ]] && exec eww update "gone=${gone%"$last,"}" gone_count=$(($(eww get gone_count) - 1)) ;;
	show) ;;
	*) list; exit ;;
esac
show
