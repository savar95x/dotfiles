#!/bin/sh
# Run once: sudo ./setup-system.sh
# The settings outside your home. Closing the lid then locks, mutes the speakers and sleeps, once.
# It only adds the three files below. To undo it, delete them.
set -e
[ "$(id -u)" = 0 ] || { echo "run this with sudo" >&2; exit 1; }
cd "$(dirname "$(readlink -f "$0")")/etc/.config/etc"

install -vDm755 zzz.d/suspend/10-lock /etc/zzz.d/suspend/10-lock
install -vDm755 zzz.d/resume/10-sound /etc/zzz.d/resume/10-sound
install -vDm644 elogind/10-lid.conf /etc/elogind/logind.conf.d/10-lid.conf
loginctl reload || echo "elogind reads this at the next boot"
