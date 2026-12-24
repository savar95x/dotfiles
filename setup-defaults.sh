#!/bin/sh
# Run once, after linkdots.sh or stow.sh. The rest of the file manager defaults are plain files here;
# these few settings live in files that the apps rewrite themselves, so they can't be links.
set -e
CONF=${XDG_CONFIG_HOME:-$HOME/.config}
DATA=${XDG_DATA_HOME:-$HOME/.local/share}

# Dolphin and other KDE apps
kwriteconfig6 --file kdeglobals --group General --key TerminalApplication term

# PCManFM. It rewrites this file when it closes, so close it first
if pgrep -x pcmanfm > /dev/null; then
	echo "PCManFM is open: close it and run this again" >&2
	exit 1
fi
FM=$CONF/libfm/libfm.conf
mkdir -p "$CONF/libfm"
grep -qs '^\[config\]' "$FM" || printf '[config]\n' >> "$FM"
sed -i '/^terminal=/d; /^\[config\]/a terminal=term' "$FM"

# The cursor of GTK apps on Wayland. 24 is the smallest size Simp1e has
gsettings set org.gnome.desktop.interface cursor-theme Simp1e
gsettings set org.gnome.desktop.interface cursor-size 24

# btop rewrites its file too
if [ -f "$CONF/btop/btop.conf" ]; then
	sed -i 's/^color_theme = .*/color_theme = "gruvbox-design"/' "$CONF/btop/btop.conf"
fi

# Firefox's menus (gruvbox/firefox). They change when it starts the next time
PROFILE=$(sed -n '/^\[Install/,/^$/s/^Default=//p' ~/.mozilla/firefox/profiles.ini 2> /dev/null | head -n 1)
if [ "$PROFILE" ]; then
	PROFILE=$HOME/.mozilla/firefox/$PROFILE
	mkdir -p "$PROFILE/chrome"
	[ -e "$PROFILE/chrome/userChrome.css" ] || [ -L "$PROFILE/chrome/userChrome.css" ] || ln -s "$CONF/gruvbox/firefox/userChrome.css" "$PROFILE/chrome/"
	PREF='user_pref("toolkit.legacyUserProfileCustomizations.stylesheets", true);'
	grep -qsF "$PREF" "$PROFILE/user.js" || echo "$PREF" >> "$PROFILE/user.js"
else
	echo "Firefox: start it once, then run this again for its menus" >&2
fi

update-desktop-database "$DATA/applications"
command -v kbuildsycoca6 > /dev/null && kbuildsycoca6 > /dev/null 2>&1
echo "done"
