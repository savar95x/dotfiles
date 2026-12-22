#!/bin/bash
# TEMPORARY, for comparing the two layouts. Swaps between them and remembers the choice.
# To remove: delete this file, ~/.local/state/eww-panel, and everything marked "TEMP switch".
STATE="$HOME/.local/state/eww-panel"
TOGGLE="$HOME/.config/eww/scripts/control_center"
"$TOGGLE" close
[ "$(cat "$STATE" 2>/dev/null)" = tabs ] && echo drawers > "$STATE" || echo tabs > "$STATE"
"$TOGGLE"
