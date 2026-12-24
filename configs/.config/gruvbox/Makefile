# make install: the gruvbox of design.md for GTK, Qt and KDE apps
#
# GTK 3        adw-gtk3 with colors.css, gtk3.css and small corners, as the theme "Gruvbox-Hard". It is a theme
#              and not ~/.config/gtk-3.0/gtk.css, because that would also win over eww's own style.
# GTK 4        ~/.config/gtk-4.0/gtk.css. libadwaita apps read nothing else.
# Icons        "Papirus-Gruvbox": Papirus-Dark with cream folders, and files in our hues.
# Qt           Drawn by Kvantum: ~/.config/Kvantum/Gruvbox-Hard, whose drawing kvantum.py makes. Colours,
#              font and icons are in ~/.config/qt5ct and qt6ct. Needs the packages kvantum, qt5ct and
#              qt6ct, and QT_QPA_PLATFORMTHEME=qt5ct (in mango/env.conf), which both answer to.
# places       kvantum-places: Kvantum, with small fixes for Dolphin (see places.cpp). Found through
#              QT_PLUGIN_PATH and QT_STYLE_OVERRIDE (in mango/env.conf). Without it apps use plain Kvantum.
#              Needs qt6-base-devel. Run make places again if a Qt update stops it from loading.
# files        The same for Thunar and PCManFM: dimmer sizes and dates, more room (see files.c). Needs gtk+3-devel.
# KDE apps     Gruvbox.colors, copied into kdeglobals. Kdenlive remembers its own choice, so it is set too.
#              Dolphin gets small icons in its sidebar and no text in its toolbar.
# dolphin      How Dolphin behaves: sizes of folders, previews, no question before the trash. dolphin.py makes its sidebar and
#              the detailed view, if there are none yet.
# Heroic       heroic/gruvbox-hard.css. In its settings, custom themes path: ~/.config/gruvbox/heroic
VERSION = 6.5
SHA256 = a81780fadfc432be0fc3d89c4ebb41aa28e4f032d42c36f9789c57dd10cfa41c
URL = https://github.com/lassekongo83/adw-gtk3/releases/download/v$(VERSION)/adw-gtk3v$(VERSION).tar.xz
CACHE = $(or $(XDG_CACHE_HOME),$(HOME)/.cache)/adw-gtk3-$(VERSION).tar.xz
DATA = $(HOME)/.local/share
THEME = $(DATA)/themes/Gruvbox-Hard
KDE = $(HOME)/.config/kdeglobals
PREVIEWS = cursorthumbnail,audiothumbnail,windowsexethumbnail,djvuthumbnail,kraorathumbnail,mltpreview,svgthumbnail,opendocumentthumbnail,ebookthumbnail,exrthumbnail,imagethumbnail,windowsimagethumbnail,comicbookthumbnail,directorythumbnail,jpegthumbnail,librsvg,glycin-jxl,avif,glycin-image-rs,glycin-svg,ffmpegthumbnailer,gsf-office,gdk-pixbuf-thumbnailer,glycin-heif,com.github.xournalpp.xournalpp
LIBFM = $(HOME)/.config/libfm/libfm.conf

FILES = $(HOME)/.local/lib/gtk-3.0/gruvbox-files.so
PLACES = $(HOME)/.local/lib/qt6/plugins/styles/libkvantum-places.so
MOC = $(or $(XDG_CACHE_HOME),$(HOME)/.cache)/kvantum-places

install: gtk icons qt kde settings places files dolphin

$(CACHE):
	curl -fsSL -o $@.part $(URL)
	echo "$(SHA256)  $@.part" | sha256sum -c --quiet
	mv $@.part $@

gtk: $(CACHE)
	rm -rf $(THEME)
	mkdir -p $(THEME)
	tar xf $(CACHE) -C $(THEME) --strip-components=1 adw-gtk3-dark
	# corners: 5px for windows, 4px inside. Switches and sliders (14px, 10px) stay round
	find $(THEME) -name '*.css' -exec sed -i -E '/radius/{s/\b1[2568]px/5px/g;s/\b([6-9]|4\.5)px/4px/g}' {} +
	# dark text on the cream button, where it says white
	sed -i '/^button.suggested-action/,/}/s/color: white/color: @accent_fg_color/' $(THEME)/gtk-3.0/gtk.css
	cat colors.css gtk3.css >> $(THEME)/gtk-3.0/gtk.css
	cp $(THEME)/gtk-3.0/gtk.css $(THEME)/gtk-3.0/gtk-dark.css
	sed -i 's/adw-gtk3-dark/Gruvbox-Hard/' $(THEME)/index.theme

icons:
	./icons.sh

# Qt 5 wants the full path of qt.qss, so it is written here for whoever runs this. For Qt 6, kvantum-places reads it
qt:
	./kvantum.py
	sed -i 's|^stylesheets=.*|stylesheets=$(HOME)/.config/gruvbox/qt.qss|' $(HOME)/.config/qt5ct/qt5ct.conf
	sed -i 's|^stylesheets=.*|stylesheets=|' $(HOME)/.config/qt6ct/qt6ct.conf

places:
	mkdir -p $(dir $(PLACES)) $(MOC)
	$$(pkg-config --variable=libexecdir Qt6Core)/moc $$(pkg-config --cflags-only-I Qt6Widgets) kvantum-places/places.cpp -o $(MOC)/places.moc
	$(CXX) -O2 -fPIC -shared -I$(MOC) kvantum-places/places.cpp -o $(PLACES).new $$(pkg-config --cflags --libs Qt6Widgets)
	mv $(PLACES).new $(PLACES)

files:
	mkdir -p $(dir $(FILES))
	$(CC) -O2 -fPIC -shared gtk3-files/files.c -o $(FILES).new $$(pkg-config --cflags --libs gtk+-3.0)
	mv $(FILES).new $(FILES)
	mkdir -p $(DATA)/applications
	for app in thunar pcmanfm; do [ ! -e /usr/share/applications/$$app.desktop ] || \
		sed "s|^Exec=$$app|Exec=env GTK_MODULES=$(FILES) $$app|" /usr/share/applications/$$app.desktop > $(DATA)/applications/$$app.desktop; done

kde:
	install -Dm644 Gruvbox.colors $(DATA)/color-schemes/Gruvbox.colors
	touch $(KDE)
	grep -q '^\[Colors:Window\]' $(KDE) || { echo; cat Gruvbox.colors; } >> $(KDE)
	# the text of what is selected stays dark in a window that is not in front
	kwriteconfig6 --file kdeglobals --group ColorEffects:Inactive --key ChangeSelectionColor --type bool false
	kwriteconfig6 --file kdeglobals --group ColorEffects:Inactive --key Enable --type bool false
	# a file dropped on a folder of the same drive is moved without a menu. Ctrl copies it and Shift
	# shows the menu, if held before the drag starts: wlroots ignores the keyboard during one
	kwriteconfig6 --file kdeglobals --group KDE --key DndBehavior MoveIfSameDevice
	kwriteconfig6 --file kdenliverc --group UiSettings --key ColorScheme Gruvbox
	kwriteconfig6 --file kdenliverc --group UiSettings --key ColorSchemePath Gruvbox.colors
	kwriteconfig6 --file dolphinrc --group DetailsMode --key PreviewSize 22
	kwriteconfig6 --file dolphinrc --group DetailsMode --key LeftPadding 12
	kwriteconfig6 --file dolphinrc --group DetailsMode --key RightPadding 12
	kwriteconfig6 --file dolphinrc --group PlacesPanel --key IconSize 26
	kwriteconfig6 --file dolphinrc --group MainWindow --group 'Toolbar mainToolBar' --key ToolButtonStyle IconOnly

# single keys, since Dolphin keeps the size of its window and the like in the same files
dolphin:
	kwriteconfig6 --file dolphinrc --group ContentDisplay --key DirectorySizeMode ContentSize
	kwriteconfig6 --file dolphinrc --group ContentDisplay --key RecursiveDirectorySizeLimit 20
	kwriteconfig6 --file dolphinrc --group General --key DoubleClickViewAction none
	kwriteconfig6 --file dolphinrc --group PreviewSettings --key Plugins $(PREVIEWS)
	kwriteconfig6 --file kiorc --group Confirmations --key ConfirmTrash --type bool false
	kwriteconfig6 --file kdeglobals --group 'KFileDialog Settings' --key 'View Style' DetailTree
	./dolphin.py

# On Wayland GTK takes these from here and not from settings.ini
settings:
	gsettings set org.gnome.desktop.interface gtk-theme Gruvbox-Hard
	gsettings set org.gnome.desktop.interface color-scheme prefer-dark
	gsettings set org.gnome.desktop.interface icon-theme Papirus-Gruvbox
	gsettings set org.gnome.desktop.interface font-name 'Geist 10.5'
	xfconf-query -c thunar -np /shortcuts-icon-size -t string -s THUNAR_ICON_SIZE_16
	xfconf-query -c thunar -np /misc-symbolic-icons-in-sidepane -t bool -s true
	mkdir -p $(HOME)/.config/libfm
	grep -qs '^pane_icon_size=' $(LIBFM) || printf '\n[ui]\npane_icon_size=26\n' >> $(LIBFM)
	sed -i 's/^pane_icon_size=.*/pane_icon_size=26/' $(LIBFM)

.PHONY: install gtk icons qt kde settings places files dolphin
