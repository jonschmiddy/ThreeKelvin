"""Install Orvaken's parts from Jon's picked module drawings (Nov 30) and its cards' pictures.

    uv run --with pillow --with numpy python tkg/art/tools/orvaken_parts.py SRC_DIR [CARDS_DIR]

SRC_DIR is the export of the picks (tk-scratch/makers/orvaken/art/modules_final): <key>.png at
full drawn size and manifest.json (key, kind, cells, size, facing, mount in drawn pixels).
Every part in `PARTS` (drawing key to module id) is installed. Writes, for each:
    art/sprites/modules/hold/<id>.png   the hold's picture, cells x 40, ink clear of the edge
    art/sprites/modules/<id>.png        the 20 px a cell sprite (shelf, cutaway, ship loss)
and for a gun, through `ship_guns.install(..., keep_others=True)`, its on-ship top and belly
pictures beside Graevor's and Pyrath's, which then also remakes the manufacturer yard guns.
Every picture is SHRUNK from the big drawing, never redrawn (Jon, Nov 19: hold icons need
big drawings): an area shrink on premultiplied colour, hard alpha, each pixel the drawing's
own nearest colour so the weld glow and the green LEDs survive, a light pixel on the
silhouette darkened to the outline unless the part is one pixel thin there, orphans dropped.
CARDS_DIR is the locked card pictures (art/cards_final): <slug>.png at 92x60 and manifest.json
(name, module_key). Each card of a part in `PARTS` is copied as it is, made RGBA, to
art/sprites/cards/<art key>.png, the key `CardData.art_key` makes of the card's name.
Why: docs/why/ShipGun.md#orvaken-parts
"""
import io
import json
import os
import shutil
import sys
import tempfile

import numpy as np
from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import ship_guns
from relight import luma

HERE = os.path.dirname(os.path.abspath(__file__))
MODULES = os.path.join(HERE, "..", "sprites", "modules")
CARDS = os.path.join(HERE, "..", "sprites", "cards")
CARD_SIZE = (92, 60)

# drawing key -> module id, all 25 (Dec 4). Three keys are other parts' ids (`torch` the yard's
# Cutting Torch, `keel` the Precursor Keel, `bulkhead` Graevor's Bulkhead Array), so those three
# install under ids of their own. Why: docs/why/Database.md#orvaken-parts
PARTS = {"cannon": "breaker", "rig": "ripper", "claw": "claw", "slag": "slag",
         "refinery": "refinery", "reclaim": "reclaim", "trunk": "trunkline",
         "torch": "breakertorch", "pry": "pry", "bailiff": "bailiff", "hopper": "hopper",
         "keel": "keelsaw", "cage": "cage", "radiator": "radiator", "nameplate": "nameplate",
         "bulkhead": "donorbulkhead", "press": "press", "grave": "grave", "chute": "chute",
         "seam": "seam", "winch": "winch", "loom": "loom", "scanner": "scanner",
         "transponder": "transponder", "seal": "seal"}
# Guns whose blade points away from the ship on every mount (Jon, Dec 1: "The blade should sit
# away from the ships"): drawn blade down, so the drawing is the belly picture and the top its flip.
BLADE_OUT = {"cannon"}
# The 20 px sprite runs to its box's edge, but the chute's pipe end fills the top-right corner the
# AUGMENTED wedge is drawn on: over AttrTest's 5% of the art at 1x (5.2%), so it keeps a pixel clear.
SPRITE_MARGIN = {"chute": 1}
# A gun on two legs is seated between them (Jon, Dec 4, in the Mount Placer, of the Keel Saw: "center the
# center of the mounting point ... on the space between the two legs"): x the gap's middle (feet x 25-47 and
# 92-108 in the drawing), y past its last row, as before, or the disc's lowest teeth hang past the contact row.
SEAT = {"keel": (69, 52)}
HOLD_CELL = 40
SPRITE_CELL = 20
# A gun stands as long as a Graevor gun of the same cells: Graevor's 0.6 of 52 px a cell.
GUN_PX_PER_CELL = ship_guns.SCALE * 52.0
EDGE_LUMA = 70


def shrink(im, cw, ch, margin):
    """`im` fitted inside cw x ch less `margin` (never enlarged), centred on that canvas."""
    im = im.crop(im.getbbox())
    s = min(1.0, (cw - 2 * margin) / im.width, (ch - 2 * margin) / im.height)
    small = ship_guns.shrink_own(im, s) if s < 1.0 else im.copy()
    clean(small)
    out = Image.new("RGBA", (cw, ch), (0, 0, 0, 0))
    out.alpha_composite(small, ((cw - small.width) // 2, (ch - small.height) // 2))
    return out


def clean(im):
    """Light silhouette pixels to the darkest colour (thin parts kept), orphans removed."""
    w, h = im.size
    p = im.load()
    src = im.copy().load()
    op = lambda x, y: 0 <= x < w and 0 <= y < h and src[x, y][3] > 0
    cols = [src[x, y] for x in range(w) for y in range(h) if src[x, y][3]]
    if not cols:
        return
    dark = min(cols, key=luma)
    for y in range(h):
        for x in range(w):
            if not src[x, y][3]:
                continue
            n4 = sum(op(x + dx, y + dy) for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)))
            if n4 == 0:
                p[x, y] = (0, 0, 0, 0)
                continue
            thin = (not op(x - 1, y) and not op(x + 1, y)) or (not op(x, y - 1) and not op(x, y + 1))
            if n4 < 4 and not thin and luma(src[x, y]) > EDGE_LUMA:
                p[x, y] = dark


def install(src_dir):
    manifest = json.load(io.open(os.path.join(src_dir, "manifest.json"), encoding="utf-8"))
    by_key = {e["key"]: e for e in manifest}
    tmp = tempfile.mkdtemp(prefix="orvaken_guns_")
    spec = {}
    for key, mid in PARTS.items():
        e = by_key[key]
        drawn = Image.open(os.path.join(src_dir, e["file"])).convert("RGBA")
        cx, cy = e["cells"]
        shrink(drawn, cx * HOLD_CELL, cy * HOLD_CELL, 1).save(os.path.join(MODULES, "hold", mid + ".png"))
        shrink(drawn, cx * SPRITE_CELL, cy * SPRITE_CELL, SPRITE_MARGIN.get(key, 0)).save(
            os.path.join(MODULES, mid + ".png"))
        print("  %-9s %-9s %dx%d cells, drawn %dx%d" % (key, mid, cx, cy, drawn.width, drawn.height))
        if e["kind"] != "gun":
            continue
        drawn.save(os.path.join(tmp, "gun_%s.png" % mid))
        mx, my = e["mount"]
        # ship_guns' anchor is the row past a top gun's foot; the manifest's is the foot's own row
        ay = my + 1 if my >= drawn.height - 1 else my
        if key in SEAT:
            mx, ay = SEAT[key]
        side = "top"
        if key in BLADE_OUT:
            # the drawing as it is stands under the hull, its top row on it; the top copy is its flip
            side, ay = "belly", 0
        spec[mid] = {"side_drawn": side, "anchor": [mx, ay],
                     "scale": round(GUN_PX_PER_CELL / (drawn.width / cx), 4),
                     "own_colours": True, "relight": False}
    io.open(os.path.join(tmp, "guns.json"), "w", encoding="utf-8", newline="\n").write(json.dumps(spec, indent=1))
    ship_guns.install(tmp, keep_others=True)
    shutil.rmtree(tmp, ignore_errors=True)


def art_key(name):
    """`CardData.art_key`: lower case, each run of anything but a-z and 0-9 one "_", none at the ends."""
    out, gap = "", False
    for ch in name.lower():
        if "a" <= ch <= "z" or "0" <= ch <= "9":
            out, gap = out + ch, False
        elif not gap and out:
            out, gap = out + "_", True
    return out.rstrip("_")


def install_cards(cards_dir):
    """Each locked card picture of a part in PARTS, as it is, at its card's art key."""
    manifest = json.load(io.open(os.path.join(cards_dir, "manifest.json"), encoding="utf-8"))
    n = 0
    for e in manifest:
        if e["module_key"] not in PARTS:
            continue
        im = Image.open(os.path.join(cards_dir, e["file"])).convert("RGBA")
        if im.size != CARD_SIZE:
            sys.exit("%s is %dx%d, a card picture is %dx%d" % ((e["file"], im.width, im.height) + CARD_SIZE))
        im.save(os.path.join(CARDS, art_key(e["name"]) + ".png"))
        n += 1
    print("  %d card pictures to %s" % (n, os.path.normpath(CARDS)))


if __name__ == "__main__":
    if len(sys.argv) < 2:
        sys.exit(__doc__)
    install(sys.argv[1])
    if len(sys.argv) > 2:
        install_cards(sys.argv[2])
