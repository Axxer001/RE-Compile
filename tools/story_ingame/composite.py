"""The game's own assets painted into three of Astra's story panels [Sir, 2026-11-30].

Inputs: Astra's panels (assets/story/story_NN_<id>.png, never modified) and the flat captures from
tools/story_ingame/capture_assets.gd. Each asset is warped onto the drawn object's corners at 8x, area-averaged down to
the panel's 320x240 grid, toned to the region it replaces, and mapped onto the panels' 5-colour sepia ramp. Hands
that overlap the object are laid back on top from the original.

    python tools/story_ingame/composite.py <captures dir> <evidence dir> [--all]

Writes assets/story/story_04_adventurer_ingame.png (the one the story uses [Sir, 2026-12-01]), plus before/after pairs
and 3x views in <evidence dir>. Panels 3 and 5 keep Astra's originals [Sir, 2026-12-01]; --all also writes their
in-game versions again (for comparison only).
"""
import os
import sys
from PIL import Image, ImageDraw, ImageFilter

STORY = os.path.join(os.path.dirname(__file__), "..", "..", "assets", "story")
# Astra's palette, dark to light (all six panels use exactly these five colours).
PAL = [(16, 11, 8), (72, 48, 25), (135, 83, 35), (203, 138, 52), (244, 189, 98)]
K = 8  # supersampling: warp at 8x, then area-average down to the panel's pixels
BAYER = [[-0.5, 0.0], [0.25, -0.25]]  # a light 2x2 ordered dither between neighbouring ramp steps


def lum(c):
    return (0.299 * c[0] + 0.587 * c[1] + 0.114 * c[2]) / 255.0


PAL_L = [lum(c) for c in PAL]


def coeffs(dst, src):
    """PIL PERSPECTIVE coefficients mapping output points `dst` to input points `src` (4 pairs)."""
    import numpy as np
    a = []
    b = []
    for (x, y), (u, v) in zip(dst, src):
        a.append([x, y, 1, 0, 0, 0, -u * x, -u * y]); b.append(u)
        a.append([0, 0, 0, x, y, 1, -v * x, -v * y]); b.append(v)
    return list(np.linalg.solve(np.array(a, float), np.array(b, float)))


def warp(asset, quad, size=(320, 240)):
    """`asset` (RGBA) onto `quad` (TL, TR, BR, BL in panel pixels): an RGBA image at panel size, area-averaged."""
    w, h = asset.size
    big = asset.transform((size[0] * K, size[1] * K), Image.PERSPECTIVE,
                          coeffs([(x * K, y * K) for x, y in quad], [(0, 0), (w, 0), (w, h), (0, h)]),
                          Image.BICUBIC)
    return big.resize(size, Image.BOX)


def place(asset, box, angle=0.0, size=(320, 240)):
    """`asset` (RGBA, trimmed to its alpha) rotated and fitted into `box` (x0, y0, x1, y1), aspect kept."""
    a = asset.crop(asset.getchannel("A").getbbox())
    if angle: a = a.rotate(angle, Image.BICUBIC, expand=True)
    a = a.crop(a.getchannel("A").getbbox())
    bw, bh = (box[2] - box[0]) * K, (box[3] - box[1]) * K
    s = min(bw / a.width, bh / a.height)
    a = a.resize((max(1, int(a.width * s)), max(1, int(a.height * s))), Image.LANCZOS)
    big = Image.new("RGBA", (size[0] * K, size[1] * K), (0, 0, 0, 0))
    big.paste(a, (box[0] * K + (bw - a.width) // 2, box[1] * K + (bh - a.height) // 2), a)
    return big.resize(size, Image.BOX)


def stats(img, mask):
    vals = [lum(img.getpixel((x, y))) for y in range(img.height) for x in range(img.width) if mask.getpixel((x, y)) > 127]
    if not vals: return 0.5, 0.2
    m = sum(vals) / len(vals)
    sd = (sum((v - m) ** 2 for v in vals) / len(vals)) ** 0.5
    return m, max(sd, 1e-3)


def quantize(layer, ref, mask, contrast=1.0, lift=0.0, light=None):
    """The layer's pixels on Astra's ramp: its brightness matched to what it replaces (mean and spread of `ref`
    under `mask`), an optional light falloff (`light` = (x, y, strength): brighter toward that panel point), then each
    pixel to the nearest ramp step with a light ordered dither."""
    rgb = layer.convert("RGB")
    lm, ls = stats(rgb, mask)
    rm, rs = stats(ref.convert("RGB"), mask)
    out = Image.new("RGB", layer.size)
    for y in range(layer.height):
        for x in range(layer.width):
            v = (lum(rgb.getpixel((x, y))) - lm) / ls * rs * contrast + rm + lift
            if light:
                d = ((x - light[0]) ** 2 + (y - light[1]) ** 2) ** 0.5 / 200.0
                v += light[2] * (0.5 - min(d, 1.0))
            v += BAYER[y % 2][x % 2] * 0.08
            i = min(range(len(PAL)), key=lambda k: abs(PAL_L[k] - v))
            out.putpixel((x, y), PAL[i])
    return out


def composite(panel, layer, keep_polys=(), contrast=1.0, lift=0.0, light=None, outline=False):
    """`layer` (RGBA at panel size) over `panel`; pixels inside `keep_polys` stay Astra's (hands in front). With
    `outline`, a 1-pixel darkest-ink edge round the object, as Astra draws hers."""
    alpha = layer.getchannel("A").point(lambda a: 255 if a > 140 else 0)
    painted = quantize(layer, panel, alpha, contrast, lift, light)
    out = panel.copy()
    out.paste(painted, (0, 0), alpha)
    if outline:
        edge = Image.eval(alpha.filter(ImageFilter.MinFilter(3)), lambda a: 255 - a)
        edge = Image.composite(edge, Image.new("L", panel.size, 0), alpha)
        out.paste(Image.new("RGB", panel.size, PAL[0]), (0, 0), edge)
    if keep_polys:
        keep = Image.new("L", panel.size, 0)
        d = ImageDraw.Draw(keep)
        for poly in keep_polys: d.polygon(poly, fill=255)
        out.paste(panel, (0, 0), keep)
    return out


def save_pair(name, before, after, ev):
    os.makedirs(ev, exist_ok=True)
    after.save(os.path.join(STORY, name + "_ingame.png"))
    before.save(os.path.join(ev, name + "_before.png"))
    after.save(os.path.join(ev, name + "_after.png"))
    for tag, im in (("before", before), ("after", after)):
        im.resize((960, 720), Image.NEAREST).save(os.path.join(ev, "%s_%s_x3.png" % (name, tag)))
    side = Image.new("RGB", (960 * 2 + 24, 720), (16, 11, 8))
    side.paste(before.resize((960, 720), Image.NEAREST), (0, 0))
    side.paste(after.resize((960, 720), Image.NEAREST), (984, 0))
    side.save(os.path.join(ev, name + "_before_after_x3.png"))


def main(cap, ev, everything=False):
    # 4. The guild card -> the game's Player ID card, held at its bottom-left; a portrait card, so it stands taller.
    p4 = Image.open(os.path.join(STORY, "story_04_adventurer.png")).convert("RGB")
    card = Image.open(os.path.join(cap, "player_id_card.png")).convert("RGBA")
    l4 = warp(card, [(110, 28), (204, 25), (205, 161), (111, 165)])
    thumb = [(93, 182), (94, 152), (101, 141), (110, 136), (119, 138), (125, 146), (125, 160), (121, 182)]
    save_pair("story_04_adventurer", p4, composite(p4, l4, [thumb], contrast=1.15, light=(210, 20, 0.22), outline=True), ev)
    if not everything:
        print("ok")
        return
    # 5. The drawn pages -> the game's COUT and CIN spell pages, as view mode draws them.
    p5 = Image.open(os.path.join(STORY, "story_05_the_find.png")).convert("RGB")
    left = Image.open(os.path.join(cap, "page_cout.png")).convert("RGBA")
    right = Image.open(os.path.join(cap, "page_cin.png")).convert("RGBA")
    l5 = warp(left, [(68, 53), (149, 58), (148, 177), (61, 177)])
    r5 = warp(right, [(163, 58), (254, 51), (261, 177), (164, 177)])
    l5.alpha_composite(r5)
    thumbs = [[(44, 140), (46, 112), (57, 104), (70, 108), (74, 122), (68, 136), (56, 142)],
              [(252, 122), (256, 108), (268, 104), (282, 110), (284, 136), (270, 142), (258, 136)]]
    save_pair("story_05_the_find", p5, composite(p5, l5, thumbs, contrast=1.1), ev)
    # 3. The drawn book -> the game's Grimoire model, open on the ledge; Astra's streaming pages stay above it.
    p3 = Image.open(os.path.join(STORY, "story_03_scattered.png")).convert("RGB")
    book = Image.open(os.path.join(cap, "grimoire_open.png")).convert("RGBA")
    l3 = place(book, (40, 150, 132, 208), angle=-8.0)
    save_pair("story_03_scattered", p3, composite(p3, l3, contrast=1.2, light=(245, 15, 0.3), outline=True), ev)
    print("ok")


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2], "--all" in sys.argv[3:])
