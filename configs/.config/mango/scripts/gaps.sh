#!/bin/sh
# gaps.sh - switch the gap size between presets (dwm's togglepresetgaps).
#
# The 0 <-> gaps toggle is mango's own `togglegaps` (SUPER+CTRL+g). This
# script changes the size that toggle brings back (SUPER+CTRL+SHIFT+g).
# Like dwm, switching the preset while gaps are toggled off keeps them off;
# the new size shows up when they are toggled back on.
#
# Usage:
#   gaps.sh next     cycle to the next preset on the focused monitor
#   gaps.sh reset    forget the remembered presets (run by `exec=` on every
#                    config reload, because a reload puts the gaps back to
#                    the values in gaps.conf)
#
# How: mango has no dispatch that sets gaps to an absolute value, and it
# does not report the current gaps over IPC. But `incgaps` clamps every gap
# at 0, so a large negative step followed by `incgaps,N` sets all four gaps
# to exactly N, whatever they were before (also after ALT+SHIFT+x/z).

# Gap presets (inner = outer). The first one must match gaps.conf: it is
# what mango starts with and what a config reload goes back to.
PRESETS="3 12"

STATE_DIR="${XDG_STATE_HOME:-$HOME/.local/state}/mango"

case "${1:-}" in
reset)
	rm -f "$STATE_DIR"/gaps.*
	exit 0
	;;
next) ;;
*)
	printf 'usage: %s next|reset\n' "$0" >&2
	exit 1
	;;
esac

# gaps are per monitor in mango, so remember the preset per monitor
mon=$(mmsg get all-monitors | jq -r '.monitors[] | select(.active) | .name')
[ -n "$mon" ] || exit 1
mkdir -p "$STATE_DIR"
state="$STATE_DIR/gaps.$mon"

set -- $PRESETS
cur=$(cat "$state" 2>/dev/null)
[ -n "$cur" ] || cur=$1

# the preset after the current one, wrapping around
next=$1
found=
for p in $PRESETS; do
	if [ -n "$found" ]; then
		next=$p
		break
	fi
	[ "$p" = "$cur" ] && found=1
done

mmsg dispatch incgaps,-10000 >/dev/null &&
	mmsg dispatch "incgaps,$next" >/dev/null &&
	printf '%s\n' "$next" >"$state"
