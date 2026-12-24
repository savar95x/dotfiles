#!/bin/sh
# What is left to do after a click in the lists under the calendar. The click itself is one "eww update"
# in panels.yuck, so that it moves at once: whatever closes keeps its rows until it has closed.
# unfold.sh clips|notifs|none    this list is open now; the notifications are remembered (panel.sh)
# unfold.sh message              a message was opened or closed
OPEN="${XDG_STATE_HOME:-$HOME/.local/state}/eww-notifs/open"
case "$1" in
	notifs) : > "$OPEN" ;;
	none) [ "$(eww get filled)" = notifs ] && rm -f "$OPEN" ;;
esac

sleep 0.4 # the revealers take up to 240ms
if [ "$1" = message ]; then
	eww update was=-1
	# show what arrived or was removed while it was open
	if [ "$(eww get note)" = -1 ] || [ "$(eww get gone)" != , ]; then scripts/notifs.sh show; fi
else
	eww update filled=none
fi
