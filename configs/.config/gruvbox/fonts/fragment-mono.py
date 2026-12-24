# Makes the heavier weights of Fragment Mono, which only comes as regular and italic:
# fragment-mono.py FragmentMono-Regular.ttf FragmentMono-Italic.ttf FOLDER
# Every point of an outline moves outwards along its normal, further to the sides than up and down, like in a drawn
# bold. The width of a letter stays 618, so columns still line up.
# Fragment Mono is under the SIL Open Font License, see OFL-FragmentMono.txt
import math, sys
from fontTools.ttLib import TTFont

WEIGHTS = {"Medium": (500, 7, 4), "SemiBold": (600, 15, 7), "Bold": (700, 23, 11)}


def direction(a, b):
    x, y = b[0] - a[0], b[1] - a[1]
    n = math.hypot(x, y)
    return (x / n, y / n) if n else None


def thicken(points, dx, dy):
    out, n = [], len(points)
    for i, p in enumerate(points):
        before = next((d for k in range(1, n) if (d := direction(points[i - k], p))), None)
        after = next((d for k in range(1, n) if (d := direction(p, points[(i + k) % n]))), None)
        if not before or not after:
            out.append(p)
            continue
        # outer contours run clockwise and holes the other way, so outside is always on the left
        n1, n2 = (-before[1], before[0]), (-after[1], after[0])
        f = max(1 + n1[0] * n2[0] + n1[1] * n2[1], 0.5)  # no long spikes on sharp corners
        out.append((round(p[0] + (n1[0] + n2[0]) / f * dx), round(p[1] + (n1[1] + n2[1]) / f * dy)))
    return out


def build(source, folder, name, italic):
    weight, dx, dy = WEIGHTS[name]
    font = TTFont(source)
    glyf, chars = font["glyf"], font.getBestCmap()
    # boxes and blocks have to meet their neighbours exactly
    keep = {g for c, g in chars.items() if 0x2500 <= c <= 0x259F}
    for g in font.getGlyphOrder():
        glyph = glyf[g]
        if g in keep or glyph.isComposite() or glyph.numberOfContours <= 0:
            continue
        old, start = [tuple(p) for p in glyph.coordinates], 0
        for end in glyph.endPtsOfContours:
            for i, p in enumerate(thicken(old[start:end + 1], dx, dy)):
                glyph.coordinates[start + i] = p
            start = end + 1
    for g in font.getGlyphOrder():
        glyph = glyf[g]
        if hasattr(glyph, "program"):
            glyph.program.fromBytecode(b"")
        if glyph.numberOfContours:
            glyph.recalcBounds(glyf)
            font["hmtx"][g] = (font["hmtx"][g][0], glyph.xMin)
    for table in ("fpgm", "prep", "cvt ", "gasp", "DSIG"):  # hints of the regular, wrong for these outlines
        if table in font:
            del font[table]

    style = name + (" Italic" if italic else "")
    linked = name == "Bold"  # regular, italic, bold and bold italic share a name, the others need their own
    ps = "FragmentMono-" + style.replace(" ", "")
    family = "Fragment Mono" if linked else "Fragment Mono " + name
    sub = ("Bold Italic" if italic else "Bold") if linked else ("Italic" if italic else "Regular")
    for i, v in ((1, family), (2, sub), (3, ps), (4, "Fragment Mono " + style), (6, ps), (16, "Fragment Mono"), (17, style)):
        font["name"].setName(v, i, 3, 1, 0x409)
        if font["name"].getName(i, 1, 0, 0):
            font["name"].setName(v, i, 1, 0, 0)
    os2 = font["OS/2"]
    os2.usWeightClass = weight
    os2.fsSelection = (os2.fsSelection & ~0b1100001) | (1 if italic else 0) | (32 if linked else 0) | (0 if italic or linked else 64)
    font["head"].macStyle = (1 if linked else 0) | (2 if italic else 0)
    font.save(f"{folder}/{ps}.ttf")


regular, slanted, folder = sys.argv[1:]
for name in WEIGHTS:
    build(regular, folder, name, False)
    build(slanted, folder, name, True)
