"""Install Probate's parts from Jon's picked module drawings (Nov 30).

    uv run --with pillow --with numpy python tkg/art/tools/probate_parts.py SRC_DIR

SRC_DIR is the export of the picks (tk-scratch/makers/probate/art/modules_final): <key>.png at
full drawn size and manifest.json (key, kind, cells, size, facing, mount in drawn pixels).
Only parts the game has are installed (`PARTS`, drawing key to module id); the rest wait for
their rules. Writes, for each:
    art/sprites/modules/hold/<id>.png   the hold's picture, cells x 40, ink clear of the edge
    art/sprites/modules/<id>.png        the 20 px a cell sprite (shelf, cutaway, ship loss)
and for a gun, through `ship_guns.install(..., keep_others=True)`, its on-ship top and belly
pictures beside Korvan's and Solari's, which then also remakes the manufacturer yard guns.
Every picture is SHRUNK from the big drawing, never redrawn (Jon, Nov 19: hold icons need
big drawings): an area shrink on premultiplied colour, hard alpha, each pixel the drawing's
own nearest colour so the weld glow and the green LEDs survive, a light pixel on the
silhouette darkened to the outline unless the part is one pixel thin there, orphans dropped.
Why: docs/why/ShipGun.md#probate-parts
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

# drawing key -> module id, for the parts the game has today
PARTS = {"cannon": "breaker", "rig": "ripper", "claw": "claw", "slag": "slag",
         "refinery": "refinery", "reclaim": "reclaim", "trunk": "trunkline"}
# Guns whose blade points away from the ship on every mount (Jon, Dec 1: "The blade should sit
# away from the ships"): drawn blade down, so the drawing is the belly picture and the top its flip.
BLADE_OUT = {"cannon"}
HOLD_CELL = 40
SPRITE_CELL = 20
# A gun stands as long as a Korvan gun of the same cells: Korvan's 0.6 of 52 px a cell.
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
    tmp = tempfile.mkdtemp(prefix="probate_guns_")
    spec = {}
    for key, mid in PARTS.items():
        e = by_key[key]
        drawn = Image.open(os.path.join(src_dir, e["file"])).convert("RGBA")
        cx, cy = e["cells"]
        shrink(drawn, cx * HOLD_CELL, cy * HOLD_CELL, 1).save(os.path.join(MODULES, "hold", mid + ".png"))
        shrink(drawn, cx * SPRITE_CELL, cy * SPRITE_CELL, 0).save(os.path.join(MODULES, mid + ".png"))
        print("  %-9s %-9s %dx%d cells, drawn %dx%d" % (key, mid, cx, cy, drawn.width, drawn.height))
        if e["kind"] != "gun":
            continue
        drawn.save(os.path.join(tmp, "gun_%s.png" % mid))
        mx, my = e["mount"]
        # ship_guns' anchor is the row past a top gun's foot; the manifest's is the foot's own row
        ay = my + 1 if my >= drawn.height - 1 else my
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


if __name__ == "__main__":
    if len(sys.argv) < 2:
        sys.exit(__doc__)
    install(sys.argv[1])
