#!/usr/bin/env python3
"""filetypes.py DIR...: gives Papirus' file icons the hues of design.md, a bit darker so that the light
signs on them stay readable, and warms their greys. Shapes stay as they are."""
import colorsys, pathlib, re, sys

HUES = ((20, '#b0605b'), (70, '#ad8850'), (165, '#838d55'), (255, '#5f8b82'), (345, '#a56f7d'), (361, '#b0605b'))
DARK, LIGHT = (28, 26, 24), (247, 239, 220)


def tone(found):
    c = [int(found[0][i:i + 2], 16) for i in (1, 3, 5)]
    hue, light, full = colorsys.rgb_to_hls(*(v / 255 for v in c))
    if full < 0.2 or not 0.06 < light < 0.96:
        return '#%02x%02x%02x' % tuple(round(d + (l - d) * light) for d, l in zip(DARK, LIGHT))
    near = next(colour for upto, colour in HUES if hue * 360 < upto)
    h, l, s = colorsys.rgb_to_hls(*(int(near[i:i + 2], 16) / 255 for i in (1, 3, 5)))
    # lighter and darker parts of one icon stay lighter and darker
    return '#%02x%02x%02x' % tuple(round(v * 255) for v in colorsys.hls_to_rgb(h, min(0.85, max(0.15, l + (light - 0.5) * 0.45)), s))


for folder in sys.argv[1:]:
    for file in pathlib.Path(folder).glob('*.svg'):
        if not file.is_symlink():
            file.write_text(re.sub(r'#[0-9a-fA-F]{6}\b', tone, file.read_text()))
