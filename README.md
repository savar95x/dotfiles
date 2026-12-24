<div align=center>
<h1>~/dotfiles</h1>
<img width=98% src=.assets/mango/desktop.png />

<br><br>

&ensp;[<kbd> <br> Gallery <br> </kbd>](#gallery)&ensp;
&ensp;[<kbd> <br> Overview <br> </kbd>](#overview)&ensp;
&ensp;[<kbd> <br> Install <br> </kbd>](#install)&ensp;
&ensp;[<kbd> <br> Keys <br> </kbd>](#keys)&ensp;
&ensp;[<kbd> <br> Older rices <br> </kbd>](README.old.md)&ensp;
<br><br>
</div>

My setup on Void Linux: [mango](https://github.com/mangowm/mango) (Wayland), waybar, eww and rofi, in a dark gruvbox. Every colour, size and space follows [design.md](design.md).

The dwm, openbox, berry and 2bwm rices are in the [old README](README.old.md), with the older screenshots. Their configs are still in this repo.

# Gallery
<div align=center>
<img width=98% src=.assets/mango/panels.png />
<img width=49% src=.assets/mango/rofi.png />
<img width=49% src=.assets/mango/keys.png />
<img width=49% src=.assets/mango/files.png />
<img width=49% src=.assets/mango/zed.png />
</div>

# Overview
| Type | Program | Config |
| --- | --- | --- |
| window manager | [mango](https://github.com/mangowm/mango) with a [small patch](configs/.config/mango/patches/pertag-bar.patch) | [mango](configs/.config/mango) |
| bar | [waybar](https://github.com/Alexays/Waybar) | [waybar](configs/.config/waybar) |
| control center, panels | [eww](https://github.com/elkowar/eww) | [eww](configs/.config/eww) |
| launcher | rofi | [rofi](configs/.config/rofi) |
| notifications | mako | [mako](configs/.config/mako) |
| terminal | foot, and [st](https://github.com/savar95x/st) for small floating ones | [foot](configs/.config/foot) |
| shell | zsh | [zsh](configs/.config/zsh) |
| editor | neovim, zed | [nvim](configs/.config/nvim), [zed](configs/.config/zed) |
| browser | firefox, with its menus restyled | [userChrome.css](configs/.config/gruvbox/firefox/userChrome.css) |
| files | dolphin, thunar, pcmanfm, lf | [lf](configs/.config/lf) |
| theme for GTK, Qt and KDE apps | made here, on top of adw-gtk3, Kvantum and Papirus | [gruvbox](configs/.config/gruvbox) |
| screenshots | [takess](scripts/.local/scripts/takess): slurp, grim, satty | [slurp](configs/.config/mango/slurp), [satty](configs/.config/satty) |
| colour picker | wcolor, made here | [picker](configs/.config/eww/picker) |
| lock screen | swaylock | [swaylock](configs/.config/swaylock) |
| music | mpd, ncmpcpp | [mpd](configs/.config/mpd), [ncmpcpp](configs/.config/ncmpcpp) |
| video, images, pdf | mpv, nsxiv, sioyek | [mpv](configs/.config/mpv), [sioyek](configs/.config/sioyek) |
| wifi, bluetooth | iwd with impala, bluez with bluetui | |
| fonts | Geist, Fragment Mono (its bolder weights are made [here](configs/.config/gruvbox/fonts)), Inter | [fontconfig](configs/.config/fontconfig) |

# Install
For a fresh Void Linux (glibc) with a user that can use `sudo`. Run the blocks in order, as that user, in one terminal. Everything goes into your home, except the packages, mango (`/usr/bin`) and a few system settings in step 6.

The programs that are built from source are pinned to versions that work with these configs, so this keeps working when they change.

### 0. Void itself
Skip this if you already have a Void with your own user.
1. Put the **base** image, `x86_64` and **glibc**, from [voidlinux.org/download](https://voidlinux.org/download/) on a USB stick and boot it.
2. Log in as `root` with the password `voidlinux` and run `void-installer`. Go through the menu from top to bottom. As the source take *Network*. When it makes your user, leave the group `wheel` on: that is what allows `sudo`.
3. Reboot without the stick and log in as your user. Check that you are online with `ping -c 1 voidlinux.org`. A cable just works; for wifi see the [handbook](https://docs.voidlinux.org/config/network/wpa_supplicant.html).

Nothing below needs a desktop yet. To copy the blocks instead of typing them, log in over `ssh` from another computer.

### 1. Packages
```bash
sudo xbps-install -Syu
```
The desktop and its apps:
```bash
sudo xbps-install -y dbus elogind acpid polkit xorg-server-xwayland mesa-dri \
	xdg-desktop-portal xdg-desktop-portal-gtk xdg-desktop-portal-wlr xdg-utils desktop-file-utils libnotify \
	rofi mako swaybg swaylock foot grim slurp satty wl-clipboard hyprpicker wf-recorder \
	light ddcutil inotify-tools jq bc bottom wmctrl wlr-randr xrdb \
	pipewire wireplumber libspa-bluetooth pulseaudio-utils pamixer pavucontrol pulsemixer \
	bluez bluetui iwd impala dhcpcd \
	mpd mpc ncmpcpp mpv nsxiv sioyek firefox syncthing transmission tremc newsboat \
	zsh zsh-syntax-highlighting neovim lf bat chafa ffmpeg ffmpegthumbnailer poppler-utils mediainfo-cli ImageMagick 7zip unzip \
	dolphin kio-extras Thunar tumbler gvfs pcmanfm nautilus \
	kvantum qt5ct qt6ct qt5-wayland qt6-wayland kf6-kconfig glib gsettings-desktop-schemas xfconf noto-fonts-emoji
```
What is needed to build the rest:
```bash
sudo xbps-install -y git stow base-devel curl meson ninja pkg-config cargo python3 python3-gobject \
	scenefx-devel wlroots-devel cJSON-devel pcre2-devel libinput-devel libxkbcommon-devel pixman-devel libdrm-devel MesaLib-devel \
	wayland-devel wayland-protocols pango-devel cairo-devel xcb-util-wm-devel \
	gtk+3-devel gtk-layer-shell-devel libdbusmenu-gtk3-devel \
	gtkmm-devel jsoncpp-devel fmt-devel spdlog chrono-date-devel libnl3-devel libmpdclient-devel libevdev-devel \
	qt6-base-devel libX11-devel libXft-devel gd-devel ncurses
```
And for the hardware. This is for Intel; on AMD take `mesa-vulkan-radeon mesa-vaapi` instead.
```bash
sudo xbps-install -y linux-firmware mesa-vulkan-intel intel-video-accel sof-firmware
```

The bar's clock and rofi need the language set in `/etc/locale.conf` to exist. The Void installer takes care of that. After a manual install, uncomment it (`en_US.UTF-8` by default) in `/etc/default/libc-locales` and run `sudo xbps-reconfigure -f glibc-locales`.

### 2. Dotfiles
The folders come first: `stow` would otherwise turn a folder that doesn't exist yet, like `~/mus` or `~/.local/share`, into a link to this repo, and your files would end up in here.
```bash
mkdir -p ~/{mus,dox/notes,dlds,vids/captures,pix/scrots,pix/walls/new,pix/assets} \
	~/.config/{dwm,xfce4} ~/.local/{bin,state,repos/savar95x} ~/.local/run/{x11,pipewire} \
	~/.local/share/{applications,cache,dbus-1/services,fonts,icons/hicolor,music/playlists,music/lyrics,plank,themes,xfce4,zsh}
chmod 700 ~/.local/run
git clone --depth 1 https://github.com/savar95x/dotfiles ~/.local/repos/savar95x/dotfiles
cd ~/.local/repos/savar95x/dotfiles
./stow.sh
```
If `stow` says that files are in the way, it has linked nothing: move those files away and run it again. `./linkdots.sh` does that for you, for a home that already has many configs.

```bash
ln -s ~/.config/zsh/profile ~/.zprofile
ln -s ~/.config/zsh/rc ~/.zshrc
ln -s ~/.local/share/themes ~/.themes
ln -s ~/.local/share/icons ~/.icons
export PATH="$HOME/.local/bin:$PATH"
```
A few files have my home in them. This puts yours there:
```bash
sed -i "s|/home/savar|$HOME|g" ~/.config/{gtk-2.0/gtkrc-2.0,gtk-3.0/bookmarks,mpv/mpv.conf,zsh/rc} ~/.local/scripts/watchvid
```

### 3. Build
mango, with the patch that hides the bar per tag (`SUPER`+`B`) and adds `SUPER`+`F`:
```bash
git clone https://github.com/mangowm/mango ~/.local/repos/mangowc/mango
cd ~/.local/repos/mangowc/mango
git checkout -b pertag-bar 0.19.20
git apply ~/.config/mango/patches/pertag-bar.patch
meson setup build -Dprefix=/usr -Dbuildtype=release
ninja -C build
sudo ninja -C build install
```
waybar. The release doesn't know mango yet, so this is from git. It runs from this folder:
```bash
git clone https://github.com/Alexays/Waybar ~/.local/repos/waybar/Waybar
cd ~/.local/repos/waybar/Waybar
git checkout -b mango 3672eee0
meson setup build -Dbuildtype=release -Dcava=disabled -Dtests=disabled
ninja -C build
```
eww, for Wayland:
```bash
git clone https://github.com/elkowar/eww ~/.local/repos/misc/eww
cd ~/.local/repos/misc/eww
git checkout -b wayland 48f5aa8b379adf29da0b0bb9ca04164f65d8bdaa
CARGO_TARGET_DIR=target cargo build --release --no-default-features --features=wayland
install -Dm755 target/release/eww ~/.local/bin/eww
```
The colour picker, the area picker of the screenshots, and st:
```bash
make -C ~/.config/eww/picker install
make -C ~/.config/mango/slurp install
git clone https://github.com/savar95x/st ~/.local/repos/savar95x/st
cd ~/.local/repos/savar95x/st && ./compilest
```

### 4. Fonts, cursor, wallpaper
```bash
cd ~/.local/share/fonts
get() { curl -fL -o "$1.zip" "$2" && unzip -qo "$1.zip" -d "$1" && rm "$1.zip"; }
get geist https://github.com/vercel/geist-font/releases/download/1.5.1/geist-font-1.5.1.zip
get inter https://github.com/rsms/inter/releases/download/v4.1/Inter-4.1.zip
get fragment-mono https://github.com/weiweihuanghuang/fragment-mono/releases/download/1.21/fragment-mono-1.21.zip
get fontawesome https://github.com/FortAwesome/Font-Awesome/releases/download/7.0.1/fontawesome-free-7.0.1-desktop.zip
get symbolsnerdfont https://github.com/ryanoasis/nerd-fonts/releases/download/v3.4.0/NerdFontsSymbolsOnly.zip
curl -fL -o MaterialSymbolsRounded.ttf 'https://github.com/google/material-design-icons/raw/master/variablefont/MaterialSymbolsRounded%5BFILL%2CGRAD%2Copsz%2Cwght%5D.ttf'
fc-cache -f
```
The cursor is [Simp1e](https://gitlab.com/cursors/simp1e). The icons are for notifications.
```bash
cd ~/.local/repos/savar95x/dotfiles
tar xf .assets/Simp1e.tar.xz -C ~/.local/share/icons
mkdir -p ~/.local/share/icons/default
printf '[Icon Theme]\nInherits=Simp1e\n' > ~/.local/share/icons/default/index.theme
cp -r .assets/icons ~/pix/assets/
cp mokhalad-musavi-Y3QO0bAC2gk-unsplash.jpg ~/pix/walls/new/
```
Each login picks a random picture from `~/pix/walls/new`.

### 5. Theme
Themes, icons and settings for GTK, Qt and KDE apps, then the defaults of the file managers:
```bash
cd ~/.local/repos/savar95x/dotfiles
dbus-run-session make -C ~/.config/gruvbox install
./setup-defaults.sh
```
`setup-defaults.sh` also restyles Firefox's menus, but Firefox makes its profile only when it first starts. So after step 7 open Firefox once, close it and run `./setup-defaults.sh` again. The colours of its bars are the theme [gruv](https://addons.mozilla.org/firefox/downloads/file/4682270/gruvbox_material_nvim-1.0.xpi).

For Heroic, set `~/.config/gruvbox/heroic` as the custom themes path in its settings and pick gruvbox-hard.

### 6. System
```bash
sudo usermod -aG audio,video,input,network,bluetooth "$USER"
sudo chsh -s /usr/bin/zsh "$USER"
echo i2c-dev | sudo tee /etc/modules-load.d/i2c.conf # brightness of an external screen
for s in dbus elogind acpid bluetoothd iwd dhcpcd; do sudo ln -sfn /etc/sv/$s /var/service/$s; done
```
For a laptop: closing the lid locks the screen, mutes the speakers and sleeps. [This script](setup-system.sh) adds three small files to `/etc` for it:
```bash
sudo ~/.local/repos/savar95x/dotfiles/setup-system.sh
```
Wifi is done by iwd. If `wpa_supplicant` runs too, turn it off last, since you may be online through it:
```bash
sudo rm -f /var/service/wpa_supplicant
```
The bar looks for the wifi card `wlan0`. If `ip link` calls yours something else, change `interface` in `~/.config/waybar/config.jsonc`. Or keep the old names, like I do: add `net.ifnames=0` to `GRUB_CMDLINE_LINUX` in `/etc/default/grub` and run `sudo update-grub`.

### 7. Log in
Reboot and log in on tty1. mango starts by itself, with sound, the bar and the wallpaper. For wifi press `SUPER`+`SHIFT`+`W`, and for all the keys `SUPER`+`/`.

Things that are about my laptop, to change if yours differs:
- [monitor.conf](configs/.config/mango/monitor.conf): a 1920x1200 screen called `eDP-1`, and one on HDMI. `mmsg get all-monitors` shows yours.
- `xkb_rules_layout` in [config.conf](configs/.config/mango/config.conf): a US keyboard, with Caps Lock as Escape.
- the brightness of the laptop's own screen is changed by `acpid`; [bright](configs/.config/mango/scripts/bright) only shows it, and does the changing for an external screen. If the keys show a number that never moves, `light -A 5` and `light -U 5` do it by hand: put them in [bind.conf](configs/.config/mango/bind.conf).

### Extras
None of the rest depends on these.
- [auto-cpufreq](https://github.com/AdnanHodzic/auto-cpufreq), for the battery: clone it and run `sudo ./auto-cpufreq-installer`
- [Zed](https://zed.dev): `curl -f https://zed.dev/install.sh | sh`. Its theme and settings are already here
- `earlyoom` and `chrony`: install them and link their services like in step 6
- `~/.config/etc` has old system configs (iwd, hostapd, X11) that I look things up in

### Updating
```bash
cd ~/.local/repos/savar95x/dotfiles && git pull --rebase --autostash && ./stow.sh
dbus-run-session make -C ~/.config/gruvbox install
```
If a Qt update breaks the small Kvantum plugin, apps fall back to plain Kvantum. `make -C ~/.config/gruvbox places` builds it again.

# Keys
`SUPER` is the windows key. `SUPER`+`/` shows all of them, and you can search in it. It reads [bind.conf](configs/.config/mango/bind.conf), so it is always up to date. These are the ones to start with:

| Key | What it does |
| --- | --- |
| `SUPER`+`/` | every key |
| `SUPER`+`Enter` | terminal |
| `SUPER`+`P` | launcher |
| `SUPER`+`SHIFT`+`E` | control center |
| `SUPER`+`V` | clipboard history |
| `SUPER`+`S` | list of my [scripts](scripts/.local/scripts) |
| `SUPER`+`SHIFT`+`S` | screenshot: click a window or drag an area. Add `CTRL` for the whole screen |
| `SUPER`+`R` / `M` | lf / ncmpcpp |
| `SUPER`+`SHIFT`+`W` / `B` / `M` / `G` | wifi / bluetooth / volume / processes |
| `SUPER`+`SHIFT`+`C` | close the window |
| `SUPER`+arrows, or `SUPER`+`J` / `K` | focus the window there, or the next / previous one |
| `SUPER`+`SHIFT`+arrows | swap with the window there |
| `SUPER`+`SHIFT`+`Space` | float, or back into the layout |
| `SUPER`+drag | swap windows, or move one that floats. The right button resizes |
| `SUPER`+`H` / `L` | narrower / wider |
| `SUPER`+`I` / `D` | one more / one fewer window on the main side |
| `ALT`+`S` | swap with the main window |
| `SUPER`+`X` | minimize. Add `SHIFT` to bring it back |
| `SUPER`+`N` | next layout: tile, scroller, monocle |
| `SUPER`+`F` | monocle without the bar |
| `SUPER`+`B` | hide the bar on this tag |
| `ALT`+`F` | fullscreen |
| `SUPER`+`A` | every window gets a letter: press it to go there |
| `SUPER`+`W` | all tags at once, with windows you can drag between them |
| ``SUPER``+`` ` `` | a hidden tag. Add `SHIFT` to put the window there |
| `SUPER`+`1`...`9` | go to a tag. Add `SHIFT` to send the window there |
| `SUPER`+`SHIFT`+`Backspace` | lock |
| `SUPER`+`CTRL`+`SHIFT`+`R` | reload the config |
| `SUPER`+`SHIFT`+`CTRL`+`Q` | log out |

On the bar: left click opens a panel, right click opens the full app, and scrolling changes the tag, song, brightness or volume.
