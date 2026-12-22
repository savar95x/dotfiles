# Design

How this rice should look, move and behave, and why. Written so that someone (or some agent)
can work on one piece of it, such as Waybar or an app theme, and have it fit the rest.

The eww control center is the reference: `configs/.config/eww/eww.scss` and `eww.yuck`.

How to read this:

- **Rules** were settled by trying things and keeping what worked. Follow them.
- **Defaults** are good starting values. Change them if the piece needs it, and say why.
- **Open** is unexplored. Be creative there.

## The idea

Dark, solid, quiet, warm. A tool used all day, not a screenshot. Surfaces are near-black
neutrals, text is gruvbox cream, and colour appears only when it tells you something.

It should be **practical first, then good looking, then coherent with everything else**.
Modern and sleek, but not a copy of macOS and not a trend piece.

## Rules

1. **Solid, no blur, no transparency.** Frosted glass was tried. It looked great alone and
   wrong next to everything else. The one exception is the blurred cover art behind the player.
2. **Colour means state.** Buttons are neutral grey. A hue shows up when something is on,
   connected, muted or urgent. Never tint things for decoration; it looked cheap.
3. **Only the music player takes colour from album art**, very dark, at the same brightness
   as the cards around it. No wallpaper-generated palettes anywhere.
4. **Small corners.** 5px outside, 4px inside, to match mango's `border_radius = 5`.
5. **Give everything its own space.** Generous, even padding. Congestion was the most
   frequent complaint; when unsure, add space.
6. **Fewer things.** No clusters of mini buttons. If it is not used every day, leave it out.
7. **Open instantly, move quickly.** Nothing should feel like it takes effort.
8. **Hierarchy through surface, not decoration.** Things to press look like cards. Things to
   read are rows in one card. Don't make both look the same.
9. **Hover must tell the truth.** Only the part that does something reacts. If only the ×
   removes a notification, the whole row must not light up.
10. **Keep the sheen on cards, at the strength given under Depth.** It took several rounds to
    settle. Not stronger, not gone.
11. **Don't replace what already works.** Change what was asked for, keep the rest.

## Colour

Extra-hard gruvbox: the usual hues, on much darker and more neutral greys.

### Surfaces

| Role | Value | Used for |
|---|---|---|
| Background | `#151515` | panel, terminal, Waybar |
| Card | `#1c1c1c` | cards on the background |
| Open | `#242424` | a card and its drop-down, while open |
| Hover | `#252525` | a hovered card or row |
| Tile | `#2c2c2c` | icon tiles, small buttons |
| Well | `#0e0e0e` | slider troughs, empty slots |
| Border | `#302e2c` | 1px edge of a floating panel; keep it dim |

Each step is small on purpose. Neighbouring surfaces should be just distinguishable.

### Text

| Role | Value |
|---|---|
| Main | `#ebdbb2` |
| Secondary | `#a89984` |
| On a coloured fill | `#1c1c1c` |

### Hues

| Hue | Value | Meaning so far |
|---|---|---|
| Aqua | `#7daea3` | Wifi, connected |
| Purple | `#cb8e9e` | Bluetooth |
| Red | `#d57b76` | muted, urgent, remove |
| Green | `#a3ae6d` | fine, active, charging |
| Yellow | `#d1a866` | warning |
| Beige | `#cdbb95` | slider fill, neutral emphasis |

One hue per element, on a small area such as an icon tile. The text beside it stays cream.

### Depth

- **Sheen:** cards have a trace of light from the top left,
  `linear-gradient(160deg, rgba(#ebdbb2, 0.045), transparent 65%)`. It should be felt, not noticed.
- **Edge:** `inset 0 0 0 1px rgba(#ebdbb2, 0.05)`.
- **Shadow:** `0 3px 4px -1px rgba(0, 0, 0, 0.4)`. Downwards only.

Apps that can't do these should just use the flat surface colours.

## Type

- **Interface:** Geist. 14px body, semibold (600) for labels, 12px secondary text for details,
  17px for the one title that matters most.
- **Terminal and code:** Fragment Mono 12.
- **Icons:** Font Awesome 7 Free Solid in eww, Papirus-Dark for app icons in rofi.
- Label on top, detail below it in the secondary colour. Sentence case.
- No numbers where a shape already says it: sliders carry no percentages.

## Space and shape

Defaults, all from the control center:

- 20px inside every panel and card edge
- 14px between cards, and between an icon and its text
- 40px icon tiles in a 76px button, 60px list rows, 26px slider bars, 32px small buttons
- 440px panel width, 8px from the screen edge
- Hairlines between rows: `rgba(#ebdbb2, 0.06)`

Padding should be even on all sides. Don't force a tight gap to make something line up.

## Motion

- **Hover:** in over 30ms, out over 110ms. Colour and opacity only.
- **Opening a section:** about 110ms. The space opens first, then the content fades in whole.
  Nothing should be visible while half cut off.
- **Swapping:** what is open closes first, then the new thing opens.
- **Becoming a page:** neighbours fade (60ms), the card grows in place, its content fades in.
  The clicked icon stays put; if it must change places, it fades across instead of jumping.
- Never move or resize things on hover. No zoom, no bounce, no slow easing.
- The control center itself just appears. A slide-in was tried and dropped.

## What was tried

| Kept | Dropped |
|---|---|
| Large cover with progress and controls beside it | Cover zoom on hover, a crowded player |
| Two-column cards: icon tile, name, state | Rows of small icon-only buttons |
| Icon inside a fairly thick slider bar | Percentages, heavy bars |
| Grey buttons, one coloured tile when on | Tinted icons and coloured bars everywhere |
| Drop-down joined to its button as one shape | A drop-down that looked like one more card |
| Notifications as rows in one card, removed by × | Outlined rows (looked unfinished), click anywhere to remove |
| Slight sheen, dim border | Frosted glass, bright panel border |
| Mic mute and level, colour picker with recent picks | Night light, energy, screenshot, share, lock, do not disturb |
| Rofi: one column, app icons, clear selection | Round corners larger than mango's |

## Per app

- **eww:** the reference. Two layouts are being compared, drop-downs (default, currently
  preferred) and tabs. The switch is temporary and marked `TEMP switch`.
- **rofi:** liked as it is. It blended into the terminal at first, so it has a brighter border
  (`#4a4643`) and a `#1c1c1c` background. That is a deliberate exception.
- **mango:** 5px corners, 1px borders, 3px gaps. Everything else follows its corners.
- **foot:** background `#151515`, foreground `#fbf1c7`. Its hues are the source for the table above.
- **Waybar:** same `#151515` background, stays the bar because of its built-in tag support.
  Not redesigned yet.
- **mako:** colours predate this document. Not redesigned yet.

### Known mismatches

Not decisions, just things nobody has aligned yet:

- Waybar uses Inter and `#ddc7a1`; the panel uses Geist and `#ebdbb2`.
- Mako popups use `#202020`, 4px corners and generic system fonts.
- Waybar's critical battery red (`#ff5c57`) is not the palette's red.
- GTK apps use stock dark Adwaita. Zathura uses an older, lighter gruvbox.

## Open

Ideas are welcome here. Nothing below is decided.

- **Waybar:** how state is shown, how tags look, whether modules get any surface at all.
- **App themes:** GTK, Zathura, Zed, btop. The surfaces table is the starting point; an app
  with more layers may need steps in between.
- **Notifications popups:** could share the look of the rows in the control center.
- **Character in the idle state:** with no music and nothing connected, things can look empty.
  Solve it with better composition, not with more colour.
- **Quickshell:** possible later if a true morph animation is worth a full rewrite. In a small
  test it idled at 0% CPU like eww, with about 20MB more memory.
- **New roles, sizes or hues:** fine when a real need appears. Add them here.

## Working on it

- Go in small steps and look at a screenshot each time (`grim`). Judge it next to a terminal
  and Waybar, not alone.
- Try real content: long titles, no music, many notifications, nothing connected, mic muted.
- Keep a copy before a big visual change, so it is easy to go back.
- If a change goes against a rule, show it as an experiment beside the original.
- When something is settled or rejected, update this file.

### Notes for eww

- Close the panel before `eww reload`; reloading while it is open resets its state.
- The window has a fixed height so it doesn't resize on every frame. GTK3 draws on the CPU, so
  animate opacity and colour, and keep anything that changes layout short.
- `:visible` does nothing on a custom widget; wrap it in a `box`. Don't hide a `scroll`; give it
  a height instead.
- `eventbox` ignores padding; put it on the box inside.
- Never put outside text (song titles, network names) into an `:onclick` command. Pass an id.
