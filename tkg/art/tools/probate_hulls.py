"""Probate's three hulls into the game, from the artist's finals, and everything read off them.

    uv run --with pillow python -I tkg/art/tools/probate_hulls.py [SRC] [--no-copy]
    uv run --with pillow python -I tkg/art/tools/anchors.py --splice

SRC is the folder of finals (default tk-scratch/makers/probate/final beside the repo):
light_final.png (else L1_final.png), medium_final.png, heavy_final.png, facing right.
Re-run both after replacing any of them (Jon may swap the heavy's front): nothing here is
tuned to a pixel of the art, only to columns on the parts that stay.

1. copies each final to art/sprites/hulls/probate/hull_<weight>_zero.png, byte for byte, and
   writes its half (every second pixel, as the other folders' halves are);
2. finds the glowing weld beads (the only light the set carries, README) and the cockpit's
   teal glass, and writes them as `lit` boxes, one per row run, into art/hull_grade.json, so
   HullGrade puts them back as drawn after every pass and HullScars keeps off them (a junker's
   torn plate took the medium's windshield for a panel);
3. puts each weapon mount on the art: a top mount on the column's first opaque row, a belly
   mount on the row under the column's last, and splices Probate's HULL_MOUNTS into Database.gd;
4. checks every system and utility mount and every HullParts spot is on the picture.
Why: docs/why/HullGrade.md#probate-ramps
"""
import colorsys
import io
import json
import os
import re
import shutil
import sys

from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
TKG = os.path.normpath(os.path.join(HERE, "..", ".."))
OUT = os.path.join(TKG, "art", "sprites", "hulls", "probate")
PLACES = os.path.join(TKG, "art", "hull_grade.json")
DB_GD = os.path.join(TKG, "scripts", "autoload", "Database.gd")
PARTS_GD = os.path.join(TKG, "scripts", "data", "HullParts.gd")
SRC = os.path.normpath(os.path.join(TKG, "..", "..", "tk-scratch", "makers", "probate", "final"))
if not os.path.isdir(SRC):
    # a worktree sits one folder deeper (GitHub/tk-wt/<name>)
    SRC = os.path.normpath(os.path.join(TKG, "..", "..", "..", "tk-scratch", "makers", "probate", "final"))

FILES = {"light": ["light_final.png", "L1_final.png"], "medium": ["medium_final.png"],
         "heavy": ["heavy_final.png"]}

# The mounts, in the order the grades open them (C first, then A's gun, then S's system).
# Weapons are (column, side): the row comes off the art. Light 2 guns at S, medium 3, heavy 4,
# one spare each; nothing on the heavy past column 330, where its front (the magnet) is still
# being redrawn. Systems and utilities are points inside the hull.
MOUNTS = {
    "light": dict(
        weapon=[(200, "top"), (196, "belly"), (124, "top")],
        system=[(140, 66), (132, 24), (100, 66)],
        utility=[(150, 32), (224, 29), (120, 80)]),
    "medium": dict(
        weapon=[(292, "top"), (230, "belly"), (124, "top"), (122, "belly")],
        system=[(205, 60), (120, 60), (262, 62)],
        utility=[(150, 60), (240, 62), (298, 72)]),
    "heavy": dict(
        weapon=[(312, "top"), (294, "belly"), (100, "top"), (196, "belly"), (250, "belly")],
        system=[(250, 86), (115, 78), (300, 86)],
        utility=[(205, 86), (252, 25)]),
}


def hsv(c):
    return colorsys.rgb_to_hsv(c[0] / 255.0, c[1] / 255.0, c[2] / 255.0)


def hot(c):
    """A weld's glow or its highlight: warm, saturated and bright."""
    h, s, v = hsv(c)
    return h < 0.13 and s >= 0.5 and (v >= 0.88 or core(c))


def core(c):
    """A weld bead's own orange (#c4622d and kin), not the light's orange paint."""
    h, s, v = hsv(c)
    return h <= 0.08 and v >= 0.68 and s >= 0.6


def glass(c):
    """Cockpit glass: the only teal on the set."""
    h, s, v = hsv(c)
    return 0.42 < h < 0.62 and s > 0.2 and v > 0.3


def weld_runs(im):
    """Row runs [x, y, w, 1] of every hot pixel joined (8-way) to a weld bead's orange, and of the glass."""
    w, h = im.size
    px = im.load()
    is_hot = [[px[x, y][3] > 0 and hot(px[x, y]) for x in range(w)] for y in range(h)]
    keep = [[False] * w for _ in range(h)]
    seen = [[False] * w for _ in range(h)]
    for y0 in range(h):
        for x0 in range(w):
            if not is_hot[y0][x0] or seen[y0][x0]:
                continue
            comp, stack, has_core = [], [(x0, y0)], False
            seen[y0][x0] = True
            while stack:
                x, y = stack.pop()
                comp.append((x, y))
                has_core = has_core or core(px[x, y])
                for dy in (-1, 0, 1):
                    for dx in (-1, 0, 1):
                        q, r = x + dx, y + dy
                        if 0 <= q < w and 0 <= r < h and is_hot[r][q] and not seen[r][q]:
                            seen[r][q] = True
                            stack.append((q, r))
            if has_core:
                for x, y in comp:
                    keep[y][x] = True
    for y in range(h):
        for x in range(w):
            if px[x, y][3] > 0 and glass(px[x, y]):
                keep[y][x] = True
    runs = []
    for y in range(h):
        x = 0
        while x < w:
            if keep[y][x]:
                x1 = x
                while x1 < w and keep[y][x1]:
                    x1 += 1
                runs.append([x, y, x1 - x, 1])
                x = x1
            else:
                x += 1
    return runs


def install(src, weight):
    for name in FILES[weight]:
        p = os.path.join(src, name)
        if os.path.exists(p):
            dst = os.path.join(OUT, "hull_%s_zero.png" % weight)
            shutil.copyfile(p, dst)
            im = Image.open(dst).convert("RGBA")
            half = Image.new("RGBA", (im.width // 2, im.height // 2))
            hp, fp = half.load(), im.load()
            for y in range(half.height):
                for x in range(half.width):
                    hp[x, y] = fp[2 * x, 2 * y]
            half.save(os.path.join(OUT, "half", "hull_%s_zero.png" % weight))
            print("  %-6s %s -> hull_%s_zero.png %dx%d" % (weight, name, weight, im.width, im.height))
            return
    sys.exit("no final for the %s in %s" % (weight, src))


def column(im, x):
    ys = [y for y in range(im.height) if im.getpixel((x, y))[3] > 0]
    assert ys, "column %d is empty" % x
    return ys[0], ys[-1]


def mounts(im, weight):
    d = MOUNTS[weight]
    weapon, guns = [], []
    for x, side in d["weapon"]:
        top, bottom = column(im, x)
        weapon.append((x, top if side == "top" else bottom + 1))
        guns.append(side)
    for kind in ("system", "utility"):
        for p in d[kind]:
            assert im.getpixel(p)[3] > 0, "%s %s mount %s is off the picture" % (weight, kind, p)
    return weapon, guns, d["system"], d["utility"]


def vecs(pts):
    return ", ".join("Vector2(%d, %d)" % p for p in pts)


def splice_mounts(entries):
    src = io.open(DB_GD, encoding="utf-8").read()
    i = src.index("const HULL_MOUNTS := {")
    end = src.index("\n}\n", i)
    blk = src[i:end]
    for key, text in entries:
        m = re.search(r'\n\t"%s": \{.*?\n\t\},' % re.escape(key), blk, re.S)
        if m:
            blk = blk[:m.start()] + "\n" + text + blk[m.end():]
        else:
            blk = blk + "\n" + text
    io.open(DB_GD, "w", encoding="utf-8", newline="\n").write(src[:i] + blk + src[end:])


def check_parts(ims):
    src = io.open(PARTS_GD, encoding="utf-8").read()
    for weight, im in ims.items():
        m = re.search(r'"probate/hull_%s_zero": \{(.*?)\n\t\}' % weight, src, re.S)
        if not m:
            print("  HullParts has no probate/hull_%s_zero" % weight)
            continue
        for part, x, y in re.findall(r'(\w+) = Vector2i\((\d+), (\d+)\)', m.group(1)):
            if im.getpixel((int(x), int(y)))[3] == 0:
                print("  HullParts probate %s %s (%s, %s) is OFF the picture" % (weight, part, x, y))


def main():
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    src = os.path.abspath(args[0]) if args else SRC
    os.makedirs(os.path.join(OUT, "half"), exist_ok=True)
    if "--no-copy" not in sys.argv:
        for weight in FILES:
            install(src, weight)
    table = json.load(io.open(PLACES, encoding="utf-8"))
    entries, ims = [], {}
    for weight in FILES:
        im = Image.open(os.path.join(OUT, "hull_%s_zero.png" % weight)).convert("RGBA")
        ims[weight] = im
        key = "probate/hull_%s_zero" % weight
        runs = weld_runs(im)
        e = {"band": False, "windows": [], "nav": [], "markers": []}
        if runs:
            e["lit"] = {"boxes": runs}
        table[key] = e
        print("  %-6s %d weld and glass pixels in %d runs" % (weight, sum(r[2] for r in runs), len(runs)))
        weapon, guns, system, utility = mounts(im, weight)
        entries.append((key, "\t\"%s\": {\n\t\tweapon = [%s],\n\t\tguns = [%s],\n\t\tsystem = [%s],\n"
                        "\t\tutility = [%s],\n\t}," % (key, vecs(weapon), ", ".join('&"%s"' % g for g in guns),
                                                       vecs(system), vecs(utility))))
        print("  %-6s weapons %s" % (weight, weapon))
    io.open(PLACES, "w", encoding="utf-8", newline="\n").write(json.dumps(table, indent=1) + "\n")
    splice_mounts(entries)
    check_parts(ims)
    print("wrote the hulls, art/hull_grade.json and HULL_MOUNTS; now run anchors.py --splice")


if __name__ == "__main__":
    main()
