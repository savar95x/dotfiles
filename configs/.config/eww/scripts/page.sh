#!/bin/sh
# page.sh open wifi|bluetooth: grow a card into its page.  page.sh close: fold it back.
# The old content fades first (60ms in eww.scss), and only then does anything move.
if [ "$1" = open ]; then
	eww update "$2=$("scripts/$2-page.py" list)" drawer=none subject="$2" page=leaving
	sleep 0.07
	eww update page=open
else
	eww update page=returning
	sleep 0.07
	eww update page=home
fi
