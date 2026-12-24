#!/bin/sh
# Papirus-Gruvbox: links to the cream folders that Papirus already has, and its small one-colour icons in our
# cream, for sidebars, and its file icons in our hues (filetypes.py). The rest is Papirus-Dark.
icons=~/.local/share/icons
new=$icons/Papirus-Gruvbox
rm -rf "$new"
mkdir -p "$new"

dirs=
for size in 22x22 24x24 32x32 48x48 64x64; do
	from=$icons/Papirus/$size/places
	mkdir -p "$new/$size/places"
	for file in "$from"/*.svg; do
		[ -L "$file" ] || continue
		to=$(basename "$(readlink -f "$file")")
		case $to in folder-blue* | user-blue*) ;; *) continue ;; esac
		cream=$(echo "$to" | sed 's/-blue/-palebrown/')
		[ -e "$from/$cream" ] && ln -s "$from/$cream" "$new/$size/places/${file##*/}"
	done
	dirs="$dirs$size/places,"
done

# sidebars. 26px is for Dolphin and PCManFM: the same icon with space around it, which they have no setting for
for size in 16 26; do
	for kind in places devices; do
		mkdir -p "$new/${size}x$size"
		cp -rL "$icons/Papirus-Dark/16x16/$kind" "$new/${size}x$size/$kind"
		dirs="$dirs${size}x$size/$kind,"
	done
done
for icon in actions/go-home actions/document-open-recent; do install -Dm644 "$icons/Papirus-Dark/16x16/$icon.svg" -t "$new/16x16/actions"; done
for size in 16 26; do install -Dm644 "$icons/Papirus-Dark/16x16/actions/view-grid.svg" "$new/${size}x$size/categories/system-software-install.svg"; done
dirs="${dirs}16x16/actions,16x16/categories,26x26/categories,"
find "$new/16x16" "$new/26x26" -name '*.svg' -exec sed -i 's/#dfdfdf/#ebdbb2/g' {} +
find "$new/26x26" -name '*.svg' -exec sed -i -E '/<svg /{s/ viewBox="[^"]*"//;s/ (width|height)="16"/ \1="26"/g;s/<svg /<svg viewBox="-4 -5 26 26" /}' {} +

# sidebars and toolbars again: Google's Material Symbols (icons/, Apache licence), rounded and medium, as in Waybar.
draw() { # ICON SIZE COLOUR SPACE FILE: SPACE is what stays empty around it, in parts of 960. Less than 0 takes off some of their own
	mkdir -p "$(dirname "$5")"
	rm -f "$5"
	sed "s|<svg[^>]*>|<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"$2\" height=\"$2\" fill=\"$3\" viewBox=\"$((-$4)) $((-960 - $4)) $((960 + 2 * $4)) $((960 + 2 * $4))\">|" "icons/$1.svg" > "$5"
}
# 20px is for Dolphin (in the accent, like on a Mac, and thinner to go with its text), 26px for PCManFM (with space around it), symbolic for Thunar, Nautilus and GTK's file dialogs
place() { # ICON KIND NAME...
	icon=$1 kind=$2
	shift 2
	for name; do
		draw 400/$icon 20 '#7daea3' 0 "$new/20x20/$kind/$name.svg"
		draw $icon 26 '#ebdbb2' 180 "$new/26x26/$kind/$name.svg"
		draw $icon 16 '#bebebe' $((-70)) "$new/symbolic/$kind/$name-symbolic.svg"
	done
}
place home places user-home
place desktop_windows places user-desktop
place folder places folder inode-directory folder-open
place description places folder-documents
place download places folder-download folder-downloads
place music_note places folder-music
place image places folder-pictures
place movie places folder-videos
place delete places user-trash user-trash-full
place lan places folder-network network-workgroup folder-remote network-server network-computer
place schedule places folder-recent
place star places folder-favorites user-bookmarks
place calendar_today actions go-jump-today
place event actions view-calendar-day
place history actions document-open-recent
place star actions non-starred
place starfill actions starred
place hard_drive devices drive-harddisk drive-harddisk-system
place usb devices drive-removable-media drive-removable-media-usb
place album devices media-optical drive-optical
place computer devices computer video-display
place smartphone devices phone smartphone multimedia-player

# your own, for places you add to Dolphin's sidebar: icons/mine/games.svg becomes my-games. For a new one, download the svg
# of an icon from fonts.google.com/icons to there (any size and colour, weight 400 matches) and run
# make -C ~/.config/gruvbox icons. Then right-click the place, Edit..., click its icon, search for my-
for file in icons/mine/*.svg; do
	[ -e "$file" ] || continue
	name=$(basename "$file" .svg)
	grep -q 'viewBox="0 -960 960 960"' "$file" || { echo "icons/mine/$name.svg is not from Google's Material Symbols, left out" >&2; continue; }
	draw mine/$name 20 '#7daea3' 0 "$new/20x20/places/my-$name.svg"
done

action() { # ICON NAME...
	icon=$1
	shift
	for name; do
		draw $icon 16 '#ebdbb2' $((-70)) "$new/16x16/actions/$name.svg"
		draw 400/$icon 18 '#ebdbb2' $((-48)) "$new/18x18/actions/$name.svg" # Qt's menus: as big and as thin as in Dolphin's sidebar
		ln -sf $name.svg "$new/18x18/actions/$name-symbolic.svg"
		draw 400/$icon 22 '#ebdbb2' 40 "$new/22x22/actions/$name.svg" # the toolbar of Dolphin, thinner too
		draw $icon 24 '#ebdbb2' 40 "$new/24x24/actions/$name.svg"
		draw $icon 24 '#bebebe' 130 "$new/24x24/actions/$name-symbolic.svg" # the toolbar of Thunar
		draw $icon 16 '#bebebe' $((-70)) "$new/symbolic/actions/$name-symbolic.svg"
	done
}
action home go-home
action arrow_back go-previous
action arrow_forward go-next
action arrow_upward go-up
action grid_view view-list-icons view-grid
action view_column view-list-details
action format_list_bulleted view-list-tree view-list
action view_column_2 view-split-left-right view-dual # not the ones that are half filled: they look bold beside the rest
action search search edit-find system-search
action menu application-menu open-menu
action more_vert view-more
action refresh view-refresh
action tab tab-new
action add list-add document-new
action remove list-remove
action apps system-run document-open
action folder_open document-open-folder
action file_copy edit-duplicate
action bookmark_add bookmark-new
action label tag
action terminal utilities-terminal dialog-scripts
action select_all edit-select-all
action more_horiz activities
action share document-share
action close window-close tab-close dialog-close dialog-cancel process-stop document-close edit-clear edit-clear-locationbar-ltr edit-clear-locationbar-rtl
action open_in_new window-new
action create_new_folder folder-new folder-add
action edit document-edit edit-rename edit-entry
action content_copy edit-copy
action link edit-copy-path edit-link insert-link link
action content_cut edit-cut
action content_paste edit-paste
action undo edit-undo
action redo edit-redo
action delete edit-delete trash-empty
action info documentinfo document-properties help-about dialog-information
action settings configure settings-configure
action visibility view-visible view-reveal
action visibility_off view-hidden hint view-conceal
action sort view-sort
action filter_alt view-filter
action eject media-eject
# from here on cut out of the font with icons/cut.py
action drive_file_move edit-move
action check dialog-ok dialog-ok-apply
action warning dialog-warning
action save document-save
action save_as document-save-as
action print document-print
action deselect edit-select-none
action flip_to_back edit-select-invert
action check_box quickwizard view-choose
action help help-contents help-contextual
action keyboard configure-shortcuts
action build configure-toolbars
action lock object-locked
action lock_open object-unlocked
action dock_to_right view-sidetree
action left_panel_close view-left-close
action right_panel_close view-right-close
action preview view-preview document-preview document-print-preview
action zoom_in zoom-in
action zoom_out zoom-out
action fit_screen zoom-original zoom-fit-page
action category view-group
action new_label tag-new
action swap_horiz swap-panels
action fullscreen view-fullscreen
action fullscreen_exit view-restore
action keep window-pin
action send mail-send document-send
action bookmarks bookmarks-organize
action bug_report tools-report-bug
action favorite help-donate
action logout application-exit
action arrow_downward go-down
action play_arrow media-playback-start
action pause media-playback-pause
action tab_close tab-close-other
action calendar_month view-calendar
action notifications preferences-desktop-notification
action folder_zip archive-insert archive-extract
action find_replace edit-find-replace
action spellcheck tools-check-spelling
action upload document-export
action download document-import
draw home 16 '#ebdbb2' $((-70)) "$new/16x16/places/user-home.svg"
dirs="${dirs}20x20/places,20x20/devices,20x20/actions,18x18/actions,22x22/actions,24x24/actions,26x26/actions,symbolic/places,symbolic/devices,symbolic/actions,"

# files. A few are links to icons of apps: those become copies, so that they get our hues too
for size in 16x16 22x22 24x24 32x32 48x48 64x64; do
	from=$icons/Papirus/$size/mimetypes
	mkdir -p "$new/$size"
	cp -r "$from" "$new/$size/"
	find "$from" -type l -lname '*/*' -exec cp -L --remove-destination -t "$new/$size/mimetypes" {} +
	dirs="$dirs$size/mimetypes,"
done
./filetypes.py "$new"/*/mimetypes

{
	printf '[Icon Theme]\nName=Papirus-Gruvbox\nComment=Papirus-Dark with cream folders\nInherits=Papirus-Dark,breeze-dark,hicolor\nExample=folder\nFollowsColorScheme=true\nDirectories=%s\n' "${dirs%,}"
	for size in 16 22 24 26 32 48; do printf '\n[%sx%s/places]\nContext=Places\nSize=%s\nType=Fixed\n' $size $size $size; done
	for size in 16 26; do printf '\n[%sx%s/devices]\nContext=Devices\nSize=%s\nType=Fixed\n' $size $size $size; done
	printf '\n[16x16/actions]\nContext=Actions\nSize=16\nType=Fixed\n\n[16x16/categories]\nContext=Categories\nSize=16\nType=Fixed\n\n[26x26/categories]\nContext=Categories\nSize=26\nType=Fixed\n'
	for size in 16 22 24 32 48; do printf '\n[%sx%s/mimetypes]\nContext=MimeTypes\nSize=%s\nType=Fixed\n' $size $size $size; done
	for kind in Places Devices Actions; do
		dir=$(echo $kind | tr PDA pda)
		printf '\n[20x20/%s]\nContext=%s\nSize=20\nType=Fixed\n' $dir $kind
		printf '\n[symbolic/%s]\nContext=%s\nSize=16\nMinSize=8\nMaxSize=128\nType=Scalable\n' $dir $kind
	done
	for size in 18 22 24; do printf '\n[%sx%s/actions]\nContext=Actions\nSize=%s\nType=Fixed\n' $size $size $size; done
	printf '\n[26x26/actions]\nContext=Actions\nSize=26\nType=Fixed\n'
	printf '\n[64x64/mimetypes]\nContext=MimeTypes\nSize=64\nMinSize=64\nMaxSize=256\nType=Scalable\n'
	printf '\n[64x64/places]\nContext=Places\nSize=64\nMinSize=64\nMaxSize=256\nType=Scalable\n'
} > "$new/index.theme"
