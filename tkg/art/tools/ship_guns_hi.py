"""Install the sharp on-ship gun pictures, drawn at 1 game px a pixel where the ship is drawn at 2x.

    uv run --with pillow --with numpy python -I tkg/art/tools/ship_guns_hi.py [SRC_DIR]

Run it after `ship_guns.py`: it reads the installed ship pictures (art/sprites/guns/guns.json) for
their canvas and anchor. SRC_DIR (default tk-scratch/guns_big/src beside the repo) holds
gun_<id>.png, the big picture of the side each gun was drawn for (hard alpha), and guns.json, per gun:
    side_drawn        "top" or "belly"
    made              "redrawn": a hand redraw at exactly K x the ship picture's ink
                      "drawing": the original drawing, already within about 5% of K x, used as is
    ship_scale        the shrink ship_guns.py gave the drawing
    relight           false: the other side is a plain flip (ship_guns.py's "relight": false)
    own_colours       true: no lights are stamped back (ship_guns.py's "own_colours")
    stencil_drawn_px  lettering boxes [x, y, w, h] in the original drawing's px

Writes art/sprites/guns/hi/:
    <id>_<side>.png   both sides, the other one made as ship_guns.py makes it (relit or a plain
                      flip, lettering stamped back upright, the outline closed, the lights stamped back)
    guns.json         {id: {side: {file, anchor}}}, the anchor in the big picture's px; read by ShipGun.gd
and art/sprites/guns/<manufacturer>/hi/ the same for the unbranded guns in each manufacturer's
colours (manufacturer_guns.manufacturer_gun_hi). Why: docs/why/ShipGun.md#sharp-guns
"""
import io
import json
import os
import sys

import numpy as np
from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import manufacturer_guns as MG  # noqa: E402
import ship_guns as SG  # noqa: E402
from relight import relight  # noqa: E402

HERE = os.path.dirname(os.path.abspath(__file__))
GUNS = os.path.normpath(os.path.join(HERE, "..", "sprites", "guns"))
TKG = os.path.normpath(os.path.join(HERE, "..", ".."))
SRC = os.path.normpath(os.path.join(TKG, "..", "..", "tk-scratch", "guns_big", "src"))
if not os.path.isdir(SRC):
    # a worktree sits one folder deeper (GitHub/tk-wt/<name>)
    SRC = os.path.normpath(os.path.join(TKG, "..", "..", "..", "tk-scratch", "guns_big", "src"))
# The sharp picture against the ship picture: the refit view draws the ship at 2x.
K = 2


def hard(im):
    """Alpha to 0 or 255."""
    a = np.asarray(im.convert("RGBA")).copy()
    a[..., 3] = np.where(a[..., 3] >= 128, 255, 0)
    return Image.fromarray(a)


def big_side(gid, g, big, ship, anchor):
    """The drawn side's sharp picture and its anchor. A redraw stands on a canvas K x the ship
    picture's, where the ship picture's ink is, so its anchor is K x the ship's; a drawing is its own
    canvas, its anchor the drawn anchor (the ship anchor over the shrink)."""
    ax, ay = anchor
    if g["made"] == "redrawn":
        bx0, by0, bx1, by1 = ship.getchannel("A").getbbox()
        want = ((bx1 - bx0) * K, (by1 - by0) * K)
        if big.size != want:
            raise SystemExit("%s: the redraw is %dx%d, not %dx%d (K x the ship picture's ink)" % (gid, *big.size, *want))
        can = Image.new("RGBA", (ship.width * K, ship.height * K), (0, 0, 0, 0))
        can.alpha_composite(big, (bx0 * K, by0 * K))
        return can, [ax * K, ay * K]
    if g["made"] != "drawing":
        raise SystemExit("%s: made is %r, not redrawn or drawing" % (gid, g["made"]))
    s = float(g["ship_scale"])
    # (a top gun's contact row is the row past its foot: it stays the row past the drawing's foot)
    return big, [round(ax / s), big.height if ay >= ship.height else round(ay / s)]


def other_side(gid, g, can):
    """The other side from the drawn one, the way ship_guns.py makes the ship picture's."""
    s = float(g["ship_scale"])
    flip = relight(can) if g["relight"] else relight(can, "plain")
    # the lettering boxes, from the drawing's px into the big picture's
    boxes = [[int(bx * s * K), int(by * s * K), int(np.ceil(bw * s * K)) + 1, int(np.ceil(bh * s * K)) + 1]
             for bx, by, bw, bh in g["stencil_drawn_px"]]
    flip = SG.restamp(can, flip, boxes)
    SG.close_outline(flip)
    if not g["own_colours"]:
        # the lights found on the big picture itself, so they land on its own pixels
        h = can.height
        lit = SG.lights(can)
        SG.stamp_lights(flip, [(x0, h - 1 - y1, x1, h - 1 - y0, c) for x0, y0, x1, y1, c in lit], 1.0,
                        min((c for c in flip.get_flattened_data() if c[3]), key=SG.luma))
    return flip


def write_table(od, table):
    """guns.json, and a picture no longer made goes with its import, as ship_guns.py does."""
    made = {e["file"] for sides in table.values() for e in sides.values()}
    for f in os.listdir(od):
        png = f[:-len(".import")] if f.endswith(".import") else f
        if png.endswith(".png") and png not in made:
            os.remove(os.path.join(od, f))
    io.open(os.path.join(od, "guns.json"), "w", encoding="utf-8", newline="\n").write(
        json.dumps(table, indent=1, sort_keys=True) + "\n")


def install(src_dir):
    spec = json.load(io.open(os.path.join(src_dir, "guns.json"), encoding="utf-8"))
    ship_table = json.load(io.open(os.path.join(GUNS, "guns.json"), encoding="utf-8"))
    od = os.path.join(GUNS, "hi")
    os.makedirs(od, exist_ok=True)
    table = {}
    pics = {}
    for gid in sorted(ship_table):
        if gid not in spec:
            raise SystemExit("%s: installed on the ship but not in %s" % (gid, os.path.join(src_dir, "guns.json")))
        g = spec[gid]
        e = ship_table[gid]
        side = g["side_drawn"]
        if side not in e:
            raise SystemExit("%s: drawn for the %s, but its ship picture has no %s side" % (gid, side, side))
        ship = Image.open(os.path.join(GUNS, e[side]["file"])).convert("RGBA")
        big = hard(Image.open(os.path.join(src_dir, "gun_%s.png" % gid)))
        can, anc = big_side(gid, g, big, ship, e[side]["anchor"])
        can.save(os.path.join(od, e[side]["file"]))
        table[gid] = {side: {"file": e[side]["file"], "anchor": anc}}
        pics[(gid, side)] = can
        o = SG.other(side)
        if o in e:
            flip = other_side(gid, g, can)
            flip.save(os.path.join(od, e[o]["file"]))
            table[gid][o] = {"file": e[o]["file"], "anchor": [anc[0], can.height - anc[1]]}
            pics[(gid, o)] = flip
        print("  %-13s %-8s drawn %-5s ship %3dx%-3d hi %3dx%-3d (%.3f of %dx)  anchor %s"
              % (gid, g["made"], side, ship.width, ship.height, can.width, can.height,
                 can.width / (ship.width * K), K, anc))
    write_table(od, table)
    print("wrote %d guns to %s" % (len(table), od))
    for mk in MG.MANUFACTURERS:
        t = os.path.join(GUNS, mk, "guns.json")
        if not os.path.exists(t):
            continue
        mod = os.path.join(GUNS, mk, "hi")
        os.makedirs(mod, exist_ok=True)
        mtable = {}
        for gid, sides in sorted(json.load(io.open(t, encoding="utf-8")).items()):
            # the details are placed on the ship picture's grid times K: only a redraw stands on it
            if spec[gid]["made"] != "redrawn":
                raise SystemExit("%s: %s's copy needs a redraw on the K x grid" % (gid, mk))
            for side, e in sorted(sides.items()):
                MG.manufacturer_gun_hi(pics[(gid, side)].copy(), gid, side, mk, K).save(os.path.join(mod, e["file"]))
                mtable.setdefault(gid, {})[side] = table[gid][side]
        write_table(mod, mtable)
        print("wrote %s's %s to %s" % (mk, "/".join(sorted(mtable)), mod))


if __name__ == "__main__":
    install(sys.argv[1] if len(sys.argv) > 1 else SRC)
