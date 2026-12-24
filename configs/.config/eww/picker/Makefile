# make install: build wcolor and put it in ~/.local/bin
# Needs: gcc, pkg-config, wayland-devel, wayland-protocols
PROTOCOLS = $(shell pkg-config --variable=pkgdatadir wayland-protocols)
XML = wlr-layer-shell-unstable-v1.xml wlr-screencopy-unstable-v1.xml \
	$(PROTOCOLS)/stable/viewporter/viewporter.xml $(PROTOCOLS)/stable/xdg-shell/xdg-shell.xml
BUILD = $(or $(XDG_CACHE_HOME),$(HOME)/.cache)/wcolor

$(BUILD)/wcolor: wcolor.c Makefile
	mkdir -p $(BUILD)
	for xml in $(XML); do \
		name=$$(basename $$xml .xml); \
		wayland-scanner client-header $$xml $(BUILD)/$$name.h && \
		wayland-scanner private-code $$xml $(BUILD)/$$name.c || exit 1; \
	done
	$(CC) -O2 -Wall -Wextra -Wno-unused-parameter -I$(BUILD) -o $@ wcolor.c \
		$(addprefix $(BUILD)/,$(addsuffix .c,$(basename $(notdir $(XML))))) \
		$$(pkg-config --cflags --libs wayland-client)

install: $(BUILD)/wcolor
	install -Dm755 $(BUILD)/wcolor $(HOME)/.local/bin/wcolor

.PHONY: install
