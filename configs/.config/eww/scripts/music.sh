#!/bin/bash
DEFAULT_ART="$HOME/pix/assets/icons/heart-solid.svg"
TMP_ART="/tmp/ncmpcpp_cover-$USER.jpg"
NO_ART=false
ART_DIR="${XDG_RUNTIME_DIR:-/tmp}/eww-art"
COVER=""
BACK=""

get_status() {
	# Check if "playing" string exists in mpc status
	status=$(mpc status)
	if echo "$status" | grep -q "\[playing\]"; then
		echo "playing"
	elif echo "$status" | grep -q "\[paused\]"; then
		echo "paused"
	else
		echo "stopped"
	fi
}

# The blur behind the player. Its brightness is always squeezed into the range around
# the other cards (#1c1c1c), so any cover gives a hue and never a black or bright box.
make_back() { # image out
	[ -s "$2" ] || magick "$1" -resize 100x100^ -gravity center -extent 100x32 \
		-blur 0x7 -resize 400% -modulate 100,170 -auto-level +level 8.5%,16% "$2"
}

# Nothing playing, or a song without art: the current wallpaper stands in
wall_art() {
	wall="$(pgrep -a swaybg | sed -n 's/.* -i \(.*\) -m .*/\1/p' | tail -n1)"
	[ -f "$wall" ] || { echo '{"cover":"","back":""}'; return; }
	mkdir -p "$ART_DIR"
	id="wall-$(printf '%s' "$wall" | cksum | cut -d' ' -f1)"
	[ -s "$ART_DIR/$id-136.jpg" ] || magick -define jpeg:size=800x800 "$wall" -filter Lanczos -resize 136x136^ -gravity center -extent 136x136 -unsharp 0x0.6+0.4 -quality 96 "$ART_DIR/$id-136.jpg"
	make_back "$ART_DIR/$id-136.jpg" "$ART_DIR/$id-bg6.jpg"
	echo "{\"cover\":\"$ART_DIR/$id-136.jpg\",\"back\":\"$ART_DIR/$id-bg6.jpg\"}"
}

# JSON: {"cover": path, "back": path}
get_art() {
	if [ $NO_ART = true ] || [ "$(get_status)" = "stopped" ] || [ ! -s "$COVER" ]; then
		wall_art
	else
		echo "{\"cover\":\"$COVER\",\"back\":\"$BACK\"}"
	fi
}

get_artist() {
	if [ "$(mpc current)" = "" ]; then
		echo "Not Playing"
	else
		artist="$(mpc -f "%artist%" current)" # | cut -d'/' -f1)"
		printf "%s\n" "${artist}"
	fi
}

get_title() {
	if [ "$(mpc current)" = "" ]; then
		echo "Music"
	else
		title="$(mpc -f "%title%" current)" # | cut -d'(' -f1)"
		title="$(printf '%s\n' "$title" | sed 's/[[:space:]]*$//')"
		if [ "$title" = "" ]; then
			title="$(mpc --format %file% current)"
		fi
		printf "%s\n" "${title}"
	fi
}

extract_art() {
	NO_ART=false
	MUSIC_DIR="${HOME}/mus"
	TMP_SONG="/tmp/current-song"
	TMP_COVER_PATH="/tmp/ncmpcpp_cover-${USER}.jpg"
	CURRENT_FILE="$MUSIC_DIR/$(mpc --format %file% current)"
	
	check_mpc_data() {
		if [ -z "$current_title" ]; then
			file_name="$(mpc -f %file% current | tr -d '"')"
			file_name="${file_name%.*}" # <--- Safer: removes everything after the last dot
			current_title="${file_name}"
			current_artist='unknown artist'
		fi
	}
	check_mpc_data
	
	if [ ! -f "$CURRENT_FILE" ]; then
		NO_ART=true
		return
	fi
	
	if ffprobe -v error -select_streams v:0 -show_entries stream=codec_type -of default=noprint_wrappers=1 -i "$CURRENT_FILE" > /dev/null 2>&1; then
		ffmpeg \
			-hide_banner \
			-loglevel 0 \
			-y \
			-i "$CURRENT_FILE" \
			-vf "scale=300:-1" \
			"$TMP_COVER_PATH" > /dev/null 2>&1
		# eww only redraws when the path changes, so name the files per song
		mkdir -p "$ART_DIR"
		id="$(printf '%s' "$CURRENT_FILE" | cksum | cut -d' ' -f1)"
		COVER="$ART_DIR/$id-136.jpg"
		BACK="$ART_DIR/$id-bg6.jpg"
		[ -s "$COVER" ] || magick "$TMP_COVER_PATH" -filter Lanczos -resize 136x136^ -gravity center -extent 136x136 -unsharp 0x0.6+0.4 -quality 96 "$COVER"
		make_back "$COVER" "$BACK"
	else
		NO_ART=true
	fi
}

if [ "$1" = "status" ]; then
	get_status
	mpc idleloop player | while read -r _; do
		get_status;
	done
elif [ "$1" = "art" ]; then
	if [ $(get_status) != "stopped" ]; then
		extract_art
	fi
	get_art
	mpc idleloop player | while read -r _; do
		extract_art;
		get_art;
	done
elif [ "$1" = "wall" ]; then
	wall_art
elif [ "$1" = "artist" ]; then
	get_artist
	mpc idleloop player | while read -r _; do
		get_artist;
	done
elif [ "$1" = "title" ]; then
	get_title
	mpc idleloop player | while read -r _; do
		get_title;
	done
fi
