# make install: build slurp-git, the area picker of takess, and put it in ~/.local/bin
#
# It is slurp with fixes that came after 1.5.0 (letting go of Shift drew a selection from the top
# left, a right click did not cancel), and live-boxes.patch: with -l it takes new lists of windows
# while it is open, so windows that open or move meanwhile can be picked too.
# Needs: git, gcc, meson, ninja, wayland-devel, wayland-protocols, cairo-devel, libxkbcommon-devel
COMMIT = a3998d3ec79fbd85b81911f43010466b032ed0d9
BUILD = $(or $(XDG_CACHE_HOME),$(HOME)/.cache)/slurp-git

$(BUILD)/build/slurp: live-boxes.patch Makefile
	rm -rf $(BUILD)
	git clone -q https://github.com/emersion/slurp $(BUILD)
	git -C $(BUILD) checkout -q $(COMMIT)
	git -C $(BUILD) apply $(CURDIR)/live-boxes.patch
	meson setup $(BUILD)/build $(BUILD) --buildtype=release -Dman-pages=disabled
	ninja -C $(BUILD)/build

install: $(BUILD)/build/slurp
	install -Dm755 $(BUILD)/build/slurp $(HOME)/.local/bin/slurp-git

.PHONY: install
