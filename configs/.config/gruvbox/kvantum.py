#!/usr/bin/env python3
"""Draws the Qt widgets: writes ../Kvantum/Gruvbox-Hard/Gruvbox-Hard.svg (make qt).

Kvantum puts every widget together from pieces of that drawing: a middle, four edges and four
corners, once for each state. The sizes and spaces around them are in Gruvbox-Hard.kvconfig.
"focused" is Kvantum's word for hovered, "toggled" for selected or switched on."""
import pathlib

BG, CARD, RAISED, TILE, WELL = '#151515', '#1c1c1c', '#242424', '#2c2c2c', '#0e0e0e'
FLOAT, EDGE, LINE = '#202020', '#3a3836', '#302e2c'
FG, MUTED, DIM, INK = '#ebdbb2', '#a89984', '#6e665a', '#1c1c1c'
FILL, BLUE, SELECTED = '#cdbb95', '#7daea3', '#374542'
TROUGH = '#3b3933'  # the empty part of a bar, as light as in the player of the control center
NONE = None


def over(colour, part=0.05):
    """Hover is 5% of the cream mixed in, press 10%, like in eww."""
    mix = lambda i: round(int(FG[i:i + 2], 16) * part + int(colour[i:i + 2], 16) * (1 - part))
    return '#%02x%02x%02x' % (mix(1), mix(3), mix(5))


out, x, y = [], 0, 0


def place(width):
    global x, y
    if x + width > 1000:
        x, y = 0, y + 60
    at = x
    x += width + 10
    return at, y


def fill(colour):
    return f'fill="{colour}"' if colour else 'fill="#000" fill-opacity="0"'


def box(name, colour, r=4, edge=NONE, w=1, sides='all', inner=True):
    """A rounded box of 9 pieces, with an edge of w px if it has a colour."""
    m = 12  # the middle, which is stretched
    X, Y = place(2 * r + m)
    far = r + m
    if inner:
        out.append(f'<rect id="{name}" x="{X + r}" y="{Y + r}" width="{m}" height="{m}" {fill(colour)}/>')
    for side, (a, b, c, d) in {'top': (r, 0, m, r), 'bottom': (r, far, m, r), 'left': (0, r, r, m), 'right': (far, r, r, m)}.items():
        s = f'<rect x="{X + a}" y="{Y + b}" width="{c}" height="{d}" {fill(colour)}/>'
        if edge:
            e = {'top': (a, b, c, w), 'bottom': (a, b + r - w, c, w), 'left': (a, b, w, d), 'right': (a + r - w, b, w, d)}[side]
            s += f'<rect x="{X + e[0]}" y="{Y + e[1]}" width="{e[2]}" height="{e[3]}" {fill(edge)}/>'
        out.append(f'<g id="{name}-{side}">{s}</g>')
    for corner, cx, cy, sx, sy in (('topleft', r, r, -1, -1), ('topright', far, r, 1, -1), ('bottomleft', r, far, -1, 1), ('bottomright', far, far, 1, 1)):
        cx, cy = X + cx, Y + cy
        turn = 1 if sx * sy > 0 else 0

        def pie(q, c):
            return f'<path d="M{cx},{cy} L{cx + sx * q},{cy} A{q},{q} 0 0 {turn} {cx},{cy + sy * q} Z" {fill(c)}/>'
        q = r - w
        ring = (f'<path d="M{cx + sx * r},{cy} A{r},{r} 0 0 {turn} {cx},{cy + sy * r} L{cx},{cy + sy * q} '
                f'A{q},{q} 0 0 {1 - turn} {cx + sx * q},{cy} Z" {fill(edge)}/>')
        out.append(f'<g id="{name}-{corner}">' + pie(r, colour) + (ring if edge else '') + '</g>')


def line_box(name, colour, line):
    """Flat, square, with a 1px line below: headers and toolbars."""
    X, Y = place(20)
    out.append(f'<rect id="{name}" x="{X + 1}" y="{Y + 1}" width="12" height="12" {fill(colour)}/>')
    out.append(f'<rect id="{name}-bottom" x="{X + 1}" y="{Y + 13}" width="12" height="1" {fill(line)}/>')
    out.append(f'<rect id="{name}-top" x="{X + 1}" y="{Y}" width="12" height="1" {fill(colour)}/>')
    for s, a in (('left', 0), ('right', 13)):
        out.append(f'<rect id="{name}-{s}" x="{X + a}" y="{Y + 1}" width="1" height="12" {fill(colour)}/>')
        out.append(f'<rect id="{name}-bottom{s}" x="{X + a}" y="{Y + 13}" width="1" height="1" {fill(line)}/>')
        out.append(f'<rect id="{name}-top{s}" x="{X + a}" y="{Y}" width="1" height="1" {fill(colour)}/>')


def sign(name, shapes, size=16):
    """A small picture. The empty square keeps its size and position."""
    X, Y = place(size)
    out.append(f'<g id="{name}" transform="translate({X} {Y})"><rect width="{size}" height="{size}" fill="#000" fill-opacity="0"/>{shapes}</g>')


def stroke(d, colour, w=1.6):
    return f'<path d="{d}" fill="none" stroke="{colour}" stroke-width="{w}" stroke-linecap="round" stroke-linejoin="round"/>'


def states(name, draw, colours):
    for state, colour in colours.items():
        draw(f'{name}-{state}', colour)


# buttons, on a window and in a toolbar
button = {'normal': TILE, 'focused': over(TILE), 'pressed': over(TILE, 0.1), 'toggled': SELECTED}
states('button', box, button)
states('tbutton', box, {'normal': NONE, 'focused': over(CARD, 0.08), 'pressed': over(CARD, 0.14), 'toggled': SELECTED})
sign('button-default-indicator', '')
for s in ('normal', 'toggled'):
    X, Y = place(6)
    for part, a, h in (('-top', 0, 4), ('', 4, 12), ('-bottom', 16, 4)):
        out.append(f'<rect id="button-separator-{s}{part}" x="{X}" y="{Y + a}" width="1" height="{h}" {fill(EDGE)}/>')

# fields
box('lineedit-normal', RAISED)
box('lineedit-focused', RAISED, edge=BLUE)

# lists and menus
states('itemview', box, {'normal': NONE, 'focused': over(CARD, 0.06), 'pressed': BLUE, 'toggled': BLUE})
box('menu-normal', FLOAT, 5, EDGE)
states('menuitem', box, {'normal': NONE, 'focused': over(FLOAT, 0.09), 'pressed': over(FLOAT, 0.09), 'toggled': over(FLOAT, 0.09)})
sign('menuitem-tearoff-normal', stroke('M2,8 H14', EDGE)); sign('menuitem-tearoff-focused', stroke('M2,8 H14', MUTED))
states('menubaritem', box, {'normal': NONE, 'focused': over(CARD, 0.08), 'pressed': over(CARD, 0.08), 'toggled': over(CARD, 0.08)})
box('tooltip-normal', FLOAT, 5, EDGE)

# parts of a window
line_box('menubar-normal', CARD, CARD)
line_box('toolbar-normal', CARD, LINE)
line_box('header-normal', BG, LINE); line_box('header-focused', over(BG), LINE)
line_box('header-pressed', over(BG, 0.1), LINE); line_box('header-toggled', BG, LINE)
line_box('titlebar-normal', CARD, CARD); line_box('titlebar-focused', CARD, CARD)
box('common-normal', NONE, 4, LINE); box('common-focused', NONE, 4, LINE)
box('group-normal', '#191919', 5, LINE)
box('tabframe-normal', NONE, 5, LINE)
box('dock-normal', NONE, 4, NONE); box('dock-focused', NONE, 4, NONE)
states('tab', box, {'normal': NONE, 'focused': over(CARD, 0.06), 'pressed': TILE, 'toggled': TILE})
box('tabbarframe-normal', NONE, 4, NONE)

# what the keyboard is on. In the colour of a selection: Dolphin also draws it around the file that was
# just clicked, and there it must not show (kvantum-places leaves it out for files)
X, Y = place(20)
for part, (a, b, c, d), (e, f, g, h) in (('top', (2, 0, 12, 2), (2, 0, 12, 1)), ('bottom', (2, 14, 12, 2), (2, 15, 12, 1)),
                                         ('left', (0, 2, 2, 12), (0, 2, 1, 12)), ('right', (14, 2, 2, 12), (15, 2, 1, 12))):
    out.append(f'<g id="focus-{part}"><rect x="{X + a}" y="{Y + b}" width="{c}" height="{d}" {fill(NONE)}/><rect x="{X + e}" y="{Y + f}" width="{g}" height="{h}" {fill(BLUE)}/></g>')
for corner, a, b in (('topleft', 0, 0), ('topright', 14, 0), ('bottomleft', 0, 14), ('bottomright', 14, 14)):
    out.append(f'<rect id="focus-{corner}" x="{X + a}" y="{Y + b}" width="2" height="2" {fill(NONE)}/>')
sign('toolbar-handle', ''); sign('toolbar-separator', stroke('M8,2 V14', LINE, 1)); sign('resize-grip-normal', '')
for s in ('normal', 'focused', 'pressed'):
    sign(f'splitter-grip-{s}', '' if s == 'normal' else stroke('M8,2 V14', EDGE, 2))

# how far along something is
box('progress-normal', TROUGH, 3); box('progress-pattern-normal', FILL, 3); box('progress-pattern-disabled', DIM, 3)
box('slider-normal', TROUGH, 2); box('slider-toggled', FILL, 2)
for kind in ('', '-tickless'):
    for s, c in {'normal': FG, 'focused': '#f5e8c4', 'pressed': '#f5e8c4', 'disabled': DIM}.items():
        sign(f'slidercursor{kind}-{s}', f'<circle cx="8" cy="8" r="7" fill="{c}"/>')
sign('slider-tick-normal', stroke('M8,4 V12', EDGE))
states('scrollbarslider', lambda n, c: box(n, c, 3), {'normal': '#5a544b', 'focused': '#7c7263', 'pressed': MUTED})
sign('dial', f'<circle cx="8" cy="8" r="7.5" fill="{TILE}"/>'); sign('dial-notches', ''); sign('dial-handle', f'<circle cx="8" cy="8" r="6" fill="{FG}"/>')

# ticks and dots, next to text, in lists and in menus
TICK, DASH = 'M4.4,8.3 L7,10.8 L11.6,5.6', 'M5,8 H11'
for s, c, edge in (('normal', FILL, '#7c7263'), ('focused', FG, MUTED)):
    square = lambda f, e: f'<rect x="0.75" y="0.75" width="14.5" height="14.5" rx="3.6" {fill(f)} stroke="{e}" stroke-width="1.5"/>'
    ring = lambda f, e: f'<circle cx="8" cy="8" r="7.25" {fill(f)} stroke="{e}" stroke-width="1.5"/>'
    for where in ('', 'item-', 'menu-'):
        sign(f'{where}checkbox-{s}', square(NONE, edge))
        sign(f'{where}checkbox-checked-{s}', square(c, c) + stroke(TICK, INK, 1.9))
        sign(f'{where}checkbox-tristate-{s}', square(c, c) + stroke(DASH, INK, 1.9))
        if where != 'item-':
            sign(f'{where}radio-{s}', ring(NONE, edge))
            sign(f'{where}radio-checked-{s}', ring(c, c) + f'<circle cx="8" cy="8" r="3" fill="{INK}"/>')

# arrows
way = {'down': 'M4,6 L8,10 L12,6', 'up': 'M4,10 L8,6 L12,10', 'right': 'M6,4 L10,8 L6,12', 'left': 'M10,4 L6,8 L10,12'}
way |= {'plus': 'M8,3.5 V12.5 M3.5,8 H12.5', 'minus': 'M3.5,8 H12.5'}
for s, c in {'normal': MUTED, 'focused': FG, 'pressed': FG, 'toggled': FG, 'disabled': DIM}.items():
    for d in ('down', 'up', 'right', 'left'):
        sign(f'arrow-{d}-{s}', stroke(way[d], c)); sign(f'flat-arrow-{d}-{s}', stroke(way[d], c))
    for d in ('down', 'up', 'plus', 'minus'):
        sign(f'iarrow-{d}-{s}', stroke(way[d], c))
    sign(f'tree-plus-{s}', stroke(way['right'], c)); sign(f'tree-minus-{s}', stroke(way['down'], c))
    if s != 'toggled':
        cross = stroke('M5,5 L11,11 M11,5 L5,11', c)
        sign(f'tab-close-{s}', ('' if s in ('normal', 'disabled') else f'<circle cx="8" cy="8" r="8" fill="{over(TILE, 0.12)}"/>') + cross)
        sign(f'mdi-close-{s}', cross); sign(f'mdi-minimize-{s}', stroke('M4,8 H12', c)); sign(f'mdi-shade-{s}', stroke(way['up'], c))
        sign(f'mdi-maximize-{s}', stroke('M4.5,4.5 H11.5 V11.5 H4.5 Z', c)); sign(f'mdi-restore-{s}', stroke('M5.5,5.5 H10.5 V10.5 H5.5 Z', c))
sign('mdi-menu-normal', stroke('M4,5 H12 M4,8 H12 M4,11 H12', MUTED)); sign('tab-tear', stroke('M8,2 V14', EDGE))

here = pathlib.Path(__file__).resolve().parent.parent / 'Kvantum/Gruvbox-Hard'
here.mkdir(parents=True, exist_ok=True)
(here / 'Gruvbox-Hard.svg').write_text(f'<svg xmlns="http://www.w3.org/2000/svg" width="1040" height="{y + 60}">\n' + '\n'.join(out) + '\n</svg>\n')
