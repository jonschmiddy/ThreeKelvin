"""Bake the material containers Jon approved (Nov 18-19) into the game's art.

The drawings are the approved scripts, unchanged: `containers.py` (wreck plates, mining rocks, the
fauna jar, the event crate), `redo_containers.py` (`cosmic_a`, the field bottle) and `fight3.py`
(`f3_a`, the flight recorder). Their set is `grade_up/m/f3_set.png`, columns 1 to 6. This only
calls their `compose` (the tray, the container, the ring and the pip at 40 px a cell, the hold's
cell) and `container` (the same drawing, box-filtered down to 16 px, for a tag, a reel or a row:
drawn straight onto a small canvas it broke into pieces), and writes PNGs.

    uv run --with pillow python -I tools/art_containers/bake.py [OUT_DIR]

Why: docs/why/MaterialIcon.md#approved-containers
"""
import os
import sys
import types

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
# the scripts import their page builder for sheets this bake never draws
_stub = types.ModuleType("build")
_stub.SIZES = {}
_stub.ROOT = HERE
_stub.save = lambda *a, **k: None
sys.modules["build"] = _stub

from PIL import Image  # noqa: E402

import containers as C  # noqa: E402
import redo_containers  # noqa: E402,F401  (registers cosmic_a)
import fight3  # noqa: E402,F401  (registers f3_a)

# the game's source -> the approved design's name in the scripts
DESIGN = {"wreck": "wreck", "mining": "mining", "fauna": "fauna", "event": "event",
          "cosmic": "cosmic_a", "fight": "f3_a"}
SIZES = [(1, 1), (2, 1), (3, 1), (4, 1), (2, 2)]
CELL = 40
# the small read for a tag, a reel or a row: the 1x1 drawing, box-filtered into this square
SMALL = 16


def hold(src, tier, cells):
    cw, ch = cells
    img = Image.new("RGBA", (cw * CELL, ch * CELL), (0, 0, 0, 0))
    C.compose(img, 0, 0, DESIGN[src], tier, cells)
    return img


def small(src, tier):
    cv = C.container(DESIGN[src], tier, (1, 1), CELL)
    img = Image.new("RGBA", (cv.w, cv.h), (0, 0, 0, 0))
    for y in range(cv.h):
        for x in range(cv.w):
            c = cv.px[y][x]
            if c is not None:
                img.putpixel((x, y), tuple(c[:3]) + (255,))
    img = img.crop(img.getbbox())
    img.thumbnail((SMALL, SMALL), Image.BOX)
    # whole pixels: an edge either is or is not there
    img.putalpha(img.split()[3].point(lambda v: 255 if v > 110 else 0))
    out = Image.new("RGBA", (SMALL, SMALL), (0, 0, 0, 0))
    out.paste(img, ((SMALL - img.width) // 2, SMALL - img.height), img)
    return out


def main():
    out = sys.argv[1] if len(sys.argv) > 1 else os.path.join(HERE, "..", "..", "tkg", "art", "sprites", "materials", "containers")
    os.makedirs(out, exist_ok=True)
    n = 0
    for src in DESIGN:
        for tier in C.TIERS:
            for cells in SIZES:
                hold(src, tier, cells).save(os.path.join(out, "%s_%s_%dx%d.png" % (src, tier, cells[0], cells[1])))
                n += 1
            small(src, tier).save(os.path.join(out, "%s_%s_small.png" % (src, tier)))
            n += 1
    print("baked %d pictures into %s" % (n, os.path.normpath(out)))


if __name__ == "__main__":
    main()
