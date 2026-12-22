# Shared by control_center and panel.sh. Set EWW before sourcing it.
#
# The eww command waits only 0.1s for an answer. When eww is busy for longer, it takes it for dead
# and starts a second one: slow, and the first one's panel stays stuck on the screen.
# --no-daemonize turns that off, so here a late answer just means asking again.

ask() {
	for _ in 1 2 3 4 5; do
		$EWW --no-daemonize "$@" 2>/dev/null && return
		sleep 0.05
	done
	return 1
}

open_windows() { ask active-windows | cut -d: -f1; }

show() { # show WINDOW...
	pgrep -fx "$EWW (daemon|open.*)" >/dev/null || $EWW daemon >/dev/null 2>&1
	for _ in 1 2 3 4 5; do
		$EWW --no-daemonize open-many "$@" >/dev/null 2>&1 && return
		# often it did open and only the answer came late
		[ "$(open_windows)" ] && return
	done
	return 1
}

# Close everything in $open. What the next opening needs is reset here, so opening itself is quick
hide() {
	"$HOME/.config/waybar/scripts/active.sh" none
	ask close $open
	ask update panel=none drawer=none page=home note=-1
}
