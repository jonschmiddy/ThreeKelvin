"""Probate's three hulls into the game, from the artist's finals, and everything read off them.

    uv run --with pillow python -I tkg/art/tools/probate_hulls.py [SRC] [--no-copy]
    uv run --with pillow python -I tkg/art/tools/anchors.py --splice

SRC is the folder of finals (default tk-scratch/makers/probate/final beside the repo):
light_final.png (else L1_final.png), medium_final.png, heavy_final.png, facing right (final
Nov 29). Re-run both after replacing any of them; the hand-set boxes below (glass, strips,
nozzles, mounts) are the only things tied to where the parts are drawn.

1. copies each final to art/sprites/hulls/probate/hull_<weight>_zero.png, byte for byte, and
   writes its half (every second pixel, as the other folders' halves are);
2. reads off the art what stays as drawn at every grade, the weld beads, the magnet's rim seam,
   the cockpit glass, the light's nozzle strips and the lights, as row runs [x, y, w, 1] in the
   hull's `lit.boxes` in art/hull_grade.json (HullGrade puts them back after every pass and
   HullScars keeps off them: a junker's torn plate took the medium's windshield for a panel),
   and the small lights that glow, `lit.lights` (`ProbateGlow` lights them);
3. puts each weapon mount on the art: a top mount on the column's first opaque row, a belly
   mount on the row under the column's last, and splices Probate's HULL_MOUNTS into Database.gd;
4. checks every system and utility mount and every HullParts spot is on the picture;
5. writes the cables lying across plates (`cables`), traced by hand below.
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
# one spare each; nothing on the heavy's front (the junction box and magnet past column 300). The
# heavy's and medium's first belly guns are at the nose, so their stands hold them amidships.
# A third value "seat" sinks the mount until the issued gun rests on solid hull (`seated_row`).
# An int instead is the mount's row as set by hand on the mount editor (`apply_mounts.py`).
# Systems and utilities are points inside the hull.
MOUNTS = {
    "light": dict(
        weapon=[(200, "top", "seat"), (196, "belly"), (124, "top")],
        system=[(140, 66), (132, 24), (100, 66)],
        utility=[(150, 32), (224, 29), (120, 80)]),
    "medium": dict(
        weapon=[(292, "top"), (286, "belly"), (124, "top"), (122, "belly")],
        system=[(205, 60), (120, 60), (262, 62)],
        utility=[(150, 60), (240, 62), (298, 72)]),
    "heavy": dict(
        weapon=[(284, "top"), (296, "belly"), (70, "top"), (166, "belly"), (220, "belly")],
        system=[(220, 86), (85, 78), (270, 86)],
        utility=[(175, 86), (222, 25)]),
}


# Where the light is that colour alone cannot find, in each final's pixels (hand-set, Nov 29).
# glass: (box, rule) -- teal finds the medium's windshield anywhere; the heavy cab's dark
# panes and the light's grey canopy are told from their frames inside a box.
GLASS = {
    "light": [((163, 6, 20, 8), "grey")],
    "medium": [((0, 0, 324, 112), "teal")],
    "heavy": [((220, 21, 26, 5), "dark")],
}
# the light's two lit strips on its nozzle (the lip and the collar ring), every pixel of them
STRIPS = {"light": [(63, 49, 1, 33), (90, 49, 2, 33)]}
# The small lights on the hull that glow (Jon, Nov 29: "the computery LED parts can glow"), read
# off the art: (kind, box); a box's lit pixels are one light, a `panel`'s each patch an LED, a
# `lens` an amber lamp drawn unlit (the medium's only two, on its top block), lit in the game.
# The cockpits, welds and strips stay as drawn.
LIGHTS = {
    "light": [("led", (126, 60, 9, 12)), ("led", (151, 60, 9, 12)), ("lamp", (138, 79, 12, 6)),
              ("lamp", (164, 57, 7, 24))],
    "medium": [("lens", (173, 9, 9, 9)), ("lens", (182, 9, 10, 9))],
    "heavy": [("panel", (317, 73, 14, 18)), ("lamp", (332, 57, 12, 14)), ("lamp", (332, 91, 12, 14))],
}
# The flight lights, as Korvan's hulls carry them (HullGrade's nav and markers; Jon, Nov 29: "some
# ... flight lights?"): a white light at the nose, amber at the tail's top and bottom corners, the
# beacon on the mast or cab roof (S only); surface markers on the hull (A and S) and at an
# antenna's tip (S only). Each nav light's 2x2 sits on the hull's own pixels.
NAV = {
    "light": dict(nav=[[264, 30, "white"], [88, 16, "amber"], [85, 84, "amber"], [127, 3, "beacon"]],
                  markers=[[150, 4, "white", "hull"], [200, 20, "white", "hull"], [140, 88, "amber", "hull"]]),
    "medium": dict(nav=[[321, 64, "white"], [97, 30, "amber"], [97, 92, "amber"], [246, 14, "beacon"]],
                   markers=[[160, 10, "white", "hull"], [200, 90, "amber", "hull"], [247, 8, "white", "tip"]]),
    "heavy": dict(nav=[[386, 75, "white"], [53, 44, "amber"], [50, 110, "amber"], [212, 11, "beacon"]],
                  markers=[[180, 51, "white", "hull"], [296, 48, "white", "hull"], [220, 129, "amber", "hull"],
                           [200, 7, "white", "tip"]]),
}
# the heavy's magnet: a weld bead right of this column is its rim seam
SEAM_FROM = {"heavy": 360}
# Cables lying across plates, traced by their middle (the medium's loop over its three grey
# plates): the dark pixels within CABLE_HALF rows of the line are `cables`, which HullScars'
# plate finder sees through, so a plate under a cable is one plate, not two.
CABLES = {
    "medium": [[(174, 47), (180, 55), (186, 62), (194, 68), (202, 73), (208, 76), (232, 76),
                (240, 70), (250, 62), (258, 53), (264, 46)]],
}
CABLE_HALF = 5
CABLE_DARK = 0.36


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


def luma(c):
    return (0.299 * c[0] + 0.587 * c[1] + 0.114 * c[2]) / 255.0


def runs_of(keep, w, h):
    """Row runs [x, y, w, 1] of a mask."""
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


def mask(w, h):
    return [[False] * w for _ in range(h)]


def glass_mask(im, weight):
    w, h = im.size
    px = im.load()
    keep = mask(w, h)
    for (bx, by, bw, bh), rule in GLASS.get(weight, []):
        for y in range(by, by + bh):
            for x in range(bx, bx + bw):
                c = px[x, y]
                if c[3] == 0:
                    continue
                hh, s, v = hsv(c)
                if rule == "teal":
                    on = glass(c)
                elif rule == "dark":
                    on = luma(c) <= 0.32 and s < 0.3
                else:
                    on = 0.35 <= luma(c) <= 0.65 and s < 0.3
                keep[y][x] = keep[y][x] or on
    return keep


def strip_mask(im, weight):
    w, h = im.size
    px = im.load()
    keep = mask(w, h)
    for bx, by, bw, bh in STRIPS.get(weight, []):
        for y in range(by, by + bh):
            for x in range(bx, bx + bw):
                keep[y][x] = px[x, y][3] > 0
    return keep


def lit_colour(c):
    """A light's own pixels: amber and bright, or an LED's bright red (not the faded red paint)."""
    hh, sat, v = hsv(c)
    if c[3] == 0:
        return False
    return (0.02 < hh < 0.14 and sat > 0.4 and v > 0.55) or ((hh < 0.02 or hh > 0.93) and sat > 0.6 and v > 0.7)


def lens_colour(c):
    """An unlit amber lens: warm, saturated, mid-bright."""
    hh, sat, v = hsv(c)
    return c[3] > 0 and 0.02 < hh < 0.14 and sat > 0.4 and v > 0.4


def light_spots(im, weight):
    """Each light: {kind, px: row runs}: a box's lit-coloured pixels, or a `panel` box's each
    8-way patch of them (one LED each)."""
    w, h = im.size
    px = im.load()
    out = []
    for kind, (bx, by, bw, bh) in LIGHTS.get(weight, []):
        seen = set()
        groups = []
        for y0 in range(by, by + bh):
            for x0 in range(bx, bx + bw):
                on = lens_colour if kind == "lens" else lit_colour
                if (x0, y0) in seen or not on(px[x0, y0]):
                    continue
                comp, stack = [], [(x0, y0)]
                seen.add((x0, y0))
                while stack:
                    x, y = stack.pop()
                    comp.append((x, y))
                    for dy in (-1, 0, 1):
                        for dx in (-1, 0, 1):
                            q = (x + dx, y + dy)
                            if bx <= q[0] < bx + bw and by <= q[1] < by + bh and q not in seen and on(px[q]):
                                seen.add(q)
                                stack.append(q)
                if len(comp) < 2:
                    continue
                groups.append(comp)
        if kind != "panel" and groups:
            groups = [[p for g in groups for p in g]]
        for comp in groups:
            m = mask(w, h)
            for x, y in comp:
                m[y][x] = True
            out.append({"kind": "led" if kind == "panel" else kind, "px": runs_of(m, w, h)})
    return out


def cable_runs(im, weight):
    """Row runs of the dark pixels along each traced cable."""
    w, h = im.size
    px = im.load()
    keep = mask(w, h)
    for line in CABLES.get(weight, []):
        for (x0, y0), (x1, y1) in zip(line, line[1:]):
            for x in range(x0, x1 + 1):
                yc = y0 + (y1 - y0) * (x - x0) / max(1, x1 - x0)
                for y in range(int(round(yc)) - CABLE_HALF, int(round(yc)) + CABLE_HALF + 1):
                    if 0 <= y < h and px[x, y][3] > 0 and luma(px[x, y]) < CABLE_DARK:
                        keep[y][x] = True
    return runs_of(keep, w, h)


def light_parts(im, weight):
    """The hull's `lit`: the boxes HullGrade restores as drawn (welds, the magnet seam, glass,
    the light's strips, the lights) and the lights `ProbateGlow` lights."""
    w, h = im.size
    welds = weld_mask(im)
    seams = mask(w, h)
    for y in range(h):
        for x in range(SEAM_FROM.get(weight, w), w):
            seams[y][x], welds[y][x] = welds[y][x], False
    lights = light_spots(im, weight)
    shown = mask(w, h)
    for part in (welds, seams, glass_mask(im, weight), strip_mask(im, weight)):
        for y in range(h):
            for x in range(w):
                shown[y][x] = shown[y][x] or part[y][x]
    for lt in lights:
        for x, y, n, _ in lt["px"]:
            for k in range(n):
                shown[y][x + k] = True
    lit = {"boxes": runs_of(shown, w, h)}
    if lights:
        lit["lights"] = lights
    return lit


def weld_mask(im):
    """Every hot pixel joined (8-way) to a weld bead's orange."""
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
    return keep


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


# The gun Probate launches with, and where the installed guns are (ship_guns.py, probate_parts.py).
ISSUED = "breaker"
GUNS = os.path.join(TKG, "art", "sprites", "guns")


def gun_air(im, x, y, side, gid=ISSUED):
    """Pixels of gun `gid` on mount (x, y) that hang past its contact row with no hull under them,
    and the most rows of air between its foot and the hull."""
    e = json.load(io.open(os.path.join(GUNS, "guns.json"), encoding="utf-8"))[gid][side]
    g = Image.open(os.path.join(GUNS, e["file"])).convert("RGBA")
    ax, ay = e["anchor"]
    solid = lambda hx, hy: 0 <= hx < im.width and 0 <= hy < im.height and im.getpixel((hx, hy))[3] > 0
    air, gap = 0, 0
    foot = ay - 1 if side == "top" else ay
    for gy in range(g.height):
        for gx in range(g.width):
            if not g.getpixel((gx, gy))[3]:
                continue
            hx, hy = x - ax + gx, y - ay + gy
            if (gy >= ay if side == "top" else gy < ay) and not solid(hx, hy):
                air += 1
            if gy == foot:
                ys = [r for r in range(im.height) if solid(hx, r)]
                gap = max(gap, 99 if not ys else max(0, ys[0] - y if side == "top" else y - 1 - ys[-1]))
    return air, gap


def seated_row(im, x, row, side):
    """The row nearest the hull's edge at column x where the issued gun rests on solid hull: nothing
    past its contact row over air, its foot within a row of the hull (the yard's posts' rule)."""
    step = 1 if side == "top" else -1
    for d in range(0, 24):
        air, gap = gun_air(im, x, row + step * d, side)
        if air == 0 and gap <= 1:
            return row + step * d
    sys.exit("%s mount at column %d: the %s never rests on solid hull" % (side, x, ISSUED))


def mounts(im, weight):
    d = MOUNTS[weight]
    weapon, guns = [], []
    for w in d["weapon"]:
        x, side = w[0], w[1]
        top, bottom = column(im, x)
        row = top if side == "top" else bottom + 1
        if "seat" in w[2:]:
            row = seated_row(im, x, row, side)
        # a row set by hand on the mount editor page (apply_mounts.py) wins over the art's
        rows = [v for v in w[2:] if isinstance(v, int)]
        if rows:
            row = rows[0]
        weapon.append((x, row))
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
        lit = light_parts(im, weight)
        e = {"band": False, "windows": [], "nav": NAV[weight]["nav"], "markers": NAV[weight]["markers"]}
        for x, y, kind in e["nav"]:
            on = sum(1 for dx in (0, 1) for dy in (0, 1) if im.getpixel((x + dx, y + dy))[3] > 0)
            assert on == 4, "%s %s nav light at %d,%d is %d of 4 on the hull" % (weight, kind, x, y, on)
        for x, y, _c, _w in e["markers"]:
            assert im.getpixel((x, y))[3] > 0, "%s marker %d,%d is off the hull" % (weight, x, y)
        if lit["boxes"]:
            e["lit"] = lit
        cables = cable_runs(im, weight)
        if cables:
            e["cables"] = cables
        table[key] = e
        print("  %-6s lights: %s" % (weight, ", ".join("%s %d px" % (lt["kind"], sum(r[2] for r in lt["px"]))
                                                      for lt in lit.get("lights", []))))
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
