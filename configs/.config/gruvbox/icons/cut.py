#!/usr/bin/env python3
"""cut.py NAME...: takes icons out of the installed Material Symbols font (Rounded, Apache licence), weight 500 to
NAME.svg and weight 400 to 400/NAME.svg, like the ones from fonts.google.com/icons. Then give them a job in icons.sh."""
import pathlib, sys
from fontTools.pens.svgPathPen import SVGPathPen
from fontTools.pens.transformPen import TransformPen
from fontTools.ttLib import TTFont

here = pathlib.Path(__file__).resolve().parent
font = TTFont(next((pathlib.Path.home() / '.local/share/fonts').rglob('MaterialSymbolsRounded*.ttf')))
for weight, folder in ((500, here), (400, here / '400')):
    glyphs = font.getGlyphSet(location={'FILL': 0, 'GRAD': 0, 'opsz': 20, 'wght': weight})
    for name in sys.argv[1:]:
        pen = SVGPathPen(glyphs, lambda n: f'{n:.1f}'.rstrip('0').rstrip('.'))
        glyphs[name].draw(TransformPen(pen, (1, 0, 0, -1, 0, 0)))
        (folder / f'{name}.svg').write_text(f'<svg xmlns="http://www.w3.org/2000/svg" height="20" viewBox="0 -960 960 960" width="20"><path d="{pen.getCommands()}"/></svg>')
