#!/bin/sh
# Keep an icon lit while its panel is open: active.sh wifi|bluetooth|battery|clock|controlpanel
# Anything else turns it off. Waybar reloads active.css by itself (reload_style_on_change).
# Same colour as the hover in style.css.
case "$1" in
	wifi) id=network ;;
	battery) id="power .module" ;; # icon and percentage, see style.css
	bluetooth | clock) id=$1 ;;
	controlpanel) id=custom-controlpanel ;;
	*) id= ;;
esac

if [ "$id" ]; then
	css="#$id { background-color: #2a2a2a; }"
else
	css="/* Written by scripts/active.sh: the icon whose panel is open */"
fi
echo "$css" > "$HOME/.config/waybar/active.css"
