"""Jon: "containers: redo sky, fight". Three new ideas each, drawn as the kept four are (containers.py:
lit from the top left, ink rim, inside the tray, ring and pip on top), at every size and tier.

COSMIC (was SKY: stars, giants, pulsars, nebulae)
  A  a field bottle: end caps and coil rings, a core of star-stuff floating free in the middle
  B  a plasma cage: a lattice sphere on a foot, the plasma inside lit from its own core
  C  a slice of sky: an armoured frame round a dark window full of stars and a wisp of nebula
FIGHT (off ships you beat)
  A  a shell clip: rounds stood in a clip, a driving band of the tier on each
  B  a dud missile on a cradle: body, nose, fins, a warning band
  C  a gun barrel: breech block, the barrel, a slotted muzzle brake
"""
import json
import math
import os
import random
import sys

from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import build as B  # noqa: E402
import containers as C  # noqa: E402

BAYER = C.BAYER


def glow(cv, cx, cy, r, acc, core=1.0):
    """light, not paint: a hot core, a falloff in steps, dithered at each step's edge"""
    for y in range(int(cy - r) - 1, int(cy + r) + 2):
        for x in range(int(cx - r) - 1, int(cx + r) + 2):
            d = math.hypot(x - cx, y - cy) / r
            if d > 1:
                continue
            v = (1 - d) * 5.4 * core + (BAYER[y % 2][x % 2] + 0.5) / 4 - 0.5
            k = int(v)
            if k <= 0:
                continue
            cv.put(x, y, acc[min(5, k)])


# ---------------------------------------------------------------- COSMIC
def cosmic_a(cv, w, h, tier):
    st = C.ramp(C.lerp(C.STEEL, C.tier_ink(tier), 0.12))
    acc = C.ramp(C.tier_ink(tier), 1.25)
    horiz = w > h * 1.3
    if not horiz:
        # upright: caps top and bottom, coils between, the core in the middle
        cw = w - 12
        x0 = 6
        C.vcyl(cv, x0, 2, cw, 6, st, dither=False)
        C.vcyl(cv, x0, h - 9, cw, 6, st, dither=False)
        for yy in (12, h - 14) if h < 60 else (12, h // 2, h - 14):
            for xx in range(x0 + 1, x0 + cw - 1):
                cv.put(xx, yy, st[4] if xx < x0 + cw // 2 else st[2])
            cv.put(x0, yy, st[1])
            cv.put(x0 + cw - 1, yy, st[1])
        # the field lines, dotted, cap to cap
        for xx in (x0 + 2, x0 + cw - 3):
            for yy in range(8, h - 9, 2):
                cv.put(xx, yy, acc[2], solid=False)
        r = max(4, min(cw, h) * (0.22 if h < 60 else 0.2))
        glow(cv, w / 2, h / 2, r * 1.8, acc, 0.55)
        glow(cv, w / 2, h / 2, r, acc, 1.2)
        return
    ch = h - 10
    y0 = 5
    for ex in (2, w - 9):
        for yy in range(ch):
            for xx in range(7):
                k = 4 if xx < 2 else 2 if xx < 5 else 1
                if yy < 2:
                    k = 5
                if yy > ch - 3:
                    k = 0
                cv.put(ex + xx, y0 + yy, st[k])
    n = max(1, round(w / 40))
    for i in range(n):
        cx = 9 + (w - 18) * (i + 0.5) / n
        for d in (-12, 12):
            xx = int(cx + d)
            for yy in range(y0 + 2, y0 + ch - 2):
                cv.put(xx, yy, st[4] if yy < y0 + ch // 2 else st[1])
                cv.put(xx + 1, yy, st[2])
        r = min(ch * 0.3, 9)
        glow(cv, cx, y0 + ch / 2, r * 1.8, acc, 0.55)
        glow(cv, cx, y0 + ch / 2, r, acc, 1.2)
    for yy in (y0 + 3, y0 + ch - 4):
        for xx in range(9, w - 9, 2):
            cv.put(xx, yy, acc[2], solid=False)


def cosmic_b(cv, w, h, tier):
    st = C.ramp(C.lerp(C.STEEL, C.tier_ink(tier), 0.12))
    acc = C.ramp(C.tier_ink(tier), 1.25)
    n = 1 if (w < 60 or h >= 60) else max(2, round(w / 40))
    slot = w / n
    for i in range(n):
        cx = slot * (i + 0.5)
        r = min(slot, h) / 2 - (6 if h < 60 else 9)
        cy = h / 2 - 2
        glow(cv, cx, cy, r * 0.95, acc, 1.0)
        # the cage: three meridians and two parallels in steel, lit on the upper left
        for a in range(0, 360, 4):
            t = math.radians(a)
            for k in (1.0, 0.5, 0.0):
                x = cx + r * math.cos(t) * k
                y = cy + r * math.sin(t)
                lit = math.cos(t) < 0 and math.sin(t) < 0
                cv.put(x, y, st[4] if lit else st[1])
            for yk in (-0.45, 0.45):
                x = cx + r * math.cos(t) * math.sqrt(1 - yk * yk)
                y = cy + r * yk + 0.25 * r * math.sin(t) * 0.2
                cv.put(x, y, st[3] if math.cos(t) < 0 else st[1])
        # the foot
        fy = int(cy + r)
        for yy in range(fy, h - 2):
            for xx in range(int(cx - 4), int(cx + 4)):
                cv.put(xx, yy, st[3] if xx < cx - 1 else st[1])
        for xx in range(int(cx - 8), int(cx + 8)):
            cv.put(xx, h - 3, st[4] if xx < cx else st[1])
            cv.put(xx, h - 2, st[0])


def cosmic_c(cv, w, h, tier):
    b = C.ramp(C.body_colour("sky", tier, 0.35))
    acc = C.ramp(C.tier_ink(tier), 1.2)
    fx, fy, fw, fh = C.box(cv, 2, 3, w - 4, h - 5, 3, b, top=4, front=3, side=1)
    # the window: deep black, its rim shadowed above and lit below (it's set back in the frame)
    ix, iy, iw, ih = fx + 4, fy + 4, fw - 8, fh - 8
    for yy in range(ih):
        for xx in range(iw):
            cv.put(ix + xx, iy + yy, (6, 8, 16))
    for xx in range(iw):
        cv.put(ix + xx, iy, b[0])
        cv.put(ix + xx, iy + ih - 1, b[4])
    for yy in range(ih):
        cv.put(ix, iy + yy, b[0])
        cv.put(ix + iw - 1, iy + yy, b[3])
    r = random.Random(w * 17 + h)
    # a wisp of nebula in the tier, dithered thin, then the stars
    cx, cy = ix + iw * 0.6, iy + ih * 0.5
    for yy in range(iy + 1, iy + ih - 1):
        for xx in range(ix + 1, ix + iw - 1):
            d = abs((yy - cy) - 0.35 * (xx - cx)) / max(3, ih * 0.22)
            e = math.hypot((xx - cx) / max(4, iw * 0.45), (yy - cy) / max(3, ih * 0.6))
            v = (1 - d) * (1 - e) * 2.6 + (BAYER[yy % 2][xx % 2] + 0.5) / 4 - 0.5
            if v > 0.6:
                cv.put(xx, yy, acc[min(3, int(v))])
    for _ in range(max(4, iw * ih // 40)):
        x, y = r.randrange(ix + 2, ix + iw - 2), r.randrange(iy + 2, iy + ih - 2)
        cv.put(x, y, (190, 205, 225) if r.random() > 0.3 else (120, 130, 160))
    sx, sy = ix + iw // 4, iy + ih // 3
    for dx, dy in ((0, 0), (1, 0), (-1, 0), (0, 1), (0, -1)):
        cv.put(sx + dx, sy + dy, (240, 248, 255) if (dx, dy) == (0, 0) else acc[4])
    # bolts on the frame
    for (bx, by) in ((fx + 1, fy + 1), (fx + fw - 3, fy + 1), (fx + 1, fy + fh - 3), (fx + fw - 3, fy + fh - 3)):
        cv.put(bx, by, b[5])
        cv.put(bx + 1, by + 1, b[0])


# ---------------------------------------------------------------- FIGHT
def fight_a(cv, w, h, tier):
    b = C.ramp(C.body_colour("fight", tier, 0.4))
    brass = C.ramp(C.lerp((170, 140, 80), C.tier_ink(tier), 0.25))
    acc = C.ramp(C.tier_ink(tier), 1.1)
    sw = 7 if h < 60 else 10
    n = max(2, (w - 8) // (sw + 2))
    total = n * (sw + 2) - 2
    x0 = (w - total) // 2
    top = 4 if h < 60 else 6
    base = h - 7
    for i in range(n):
        x = x0 + i * (sw + 2)
        # the round: a brass case, the tier's driving band, a dark tip, pointed
        C.vcyl(cv, x, top + sw // 2 + 2, sw, base - top - sw // 2 - 2, brass)
        tip = top
        for k in range(sw // 2 + 3):
            half = (sw / 2) * (k / (sw / 2 + 2))
            for xx in range(int(x + sw / 2 - half), int(x + sw / 2 + half + 1)):
                cv.put(xx, tip + k, b[4] if xx < x + sw / 2 else b[1])
        by = top + sw // 2 + 4
        for xx in range(x, x + sw):
            cv.put(xx, by, acc[4])
            cv.put(xx, by + 1, acc[2])
    # the clip: a steel strap across, and its foot
    for xx in range(x0 - 2, x0 + total + 2):
        cv.put(xx, base - (base - top) // 3, b[1])
        cv.put(xx, base - (base - top) // 3 + 1, b[0])
        for yy in range(base, h - 2):
            cv.put(xx, yy, b[3] if yy == base else b[1])


def fight_b(cv, w, h, tier):
    b = C.ramp(C.body_colour("fight", tier, 0.35))
    acc = C.ramp(C.tier_ink(tier), 1.1)
    if w <= 40 or h >= 60:
        # stood on its fins
        mw = 10 if h < 60 else 18
        x = (w - mw) // 2
        ny = 2
        nose = mw // 2 + 4
        C.vcyl(cv, x, ny + nose, mw, h - ny - nose - 5, b)
        for k in range(nose):
            half = (mw / 2) * ((k + 1) / nose)
            for xx in range(int(x + mw / 2 - half), int(x + mw / 2 + half)):
                cv.put(xx, ny + k, b[4] if xx < x + mw / 2 else b[1])
        by = ny + nose + 3
        for yy in range(by, by + 3):
            for xx in range(x, x + mw):
                cv.put(xx, yy, acc[4] if yy == by else acc[2])
        fl = 6 if h < 60 else 10
        for k in range(fl):
            for t in range(k // 2 + 1):
                cv.put(x - 1 - t, h - 5 - fl + k, b[3])
                cv.put(x + mw + t, h - 5 - fl + k, b[1])
        for xx in range(x - 5, x + mw + 5):
            cv.put(xx, h - 4, b[4] if xx < w // 2 else b[1])
            cv.put(xx, h - 3, b[0])
        return
    mh = h - 14
    y = 5
    nose = mh + 4
    C.hcyl(cv, 8, y, w - 8 - nose - 4, mh, b, caps=False)
    for k in range(nose):
        half = (mh / 2) * (1 - k / nose)
        for yy in range(int(y + mh / 2 - half), int(y + mh / 2 + half + 1)):
            cv.put(w - 4 - nose + k, yy, b[4] if yy < y + mh / 2 else b[1])
    for xx in range(w - nose - 14, w - nose - 10):
        for yy in range(y, y + mh):
            cv.put(xx, yy, acc[4] if xx == w - nose - 14 else acc[2])
    for k in range(8):
        for yy in (y - 1 - k // 2, y + mh + k // 2):
            cv.put(4 + k, yy, b[3])
    # the cradle
    for cx in (w // 3, 2 * w // 3):
        for yy in range(y + mh, h - 2):
            cv.put(cx, yy, b[1])
            cv.put(cx + 1, yy, b[0])
    for xx in range(6, w - 6):
        cv.put(xx, h - 3, b[3])
        cv.put(xx, h - 2, b[0])


def fight_c(cv, w, h, tier):
    b = C.ramp(C.body_colour("fight", tier, 0.35))
    st = C.ramp(C.lerp(C.STEEL, (60, 64, 70), 0.3))
    acc = C.ramp(C.tier_ink(tier), 1.1)
    if h >= 60:
        bw, bh = w // 2, h // 2
    else:
        bw, bh = (w // 3 if w > 40 else 16), h - 10
    # the breech block, a box seen a little from above
    fx, fy, fw, fh = C.box(cv, 2, h - bh - 4, bw, bh, 3, b, top=4, front=3, side=1)
    for yy in range(fy + 2, fy + fh - 2):
        cv.put(fx + 2, yy, acc[4])
        cv.put(fx + 3, yy, acc[2])
    # the barrel, then the muzzle brake with its slots
    bh2 = max(6, bh // 2 if h < 60 else 10)
    by = fy + fh // 2 - bh2 // 2
    mb = 10 if w > 40 else 8
    C.hcyl(cv, fx + fw, by, w - (fx + fw) - mb - 3, bh2, st, caps=False)
    for xx in range(w - mb - 3, w - 3):
        for yy in range(by - 2, by + bh2 + 2):
            k = 4 if yy == by - 2 else 1 if yy == by + bh2 + 1 else 2
            cv.put(xx, yy, b[k])
    for sx in range(w - mb - 1, w - 4, 3):
        for yy in range(by, by + bh2):
            cv.put(sx, yy, (8, 10, 12))


DESIGNS = {"cosmic_a": cosmic_a, "cosmic_b": cosmic_b, "cosmic_c": cosmic_c,
           "fight_a": fight_a, "fight_b": fight_b, "fight_c": fight_c}
for k, f in DESIGNS.items():
    C.DRAW[k] = f
    C.MATERIAL[k] = C.MATERIAL["sky" if k.startswith("cosmic") else "fight"]


def sheet(name):
    sizes = [(1, 1), (2, 1), (3, 1), (4, 1), (2, 2)]
    W = 8 + sum(cw * 40 + 6 for cw, ch in sizes)
    img = Image.new("RGB", (W, 8 * 84 + 6), (11, 16, 23))
    y = 4
    for t in C.TIERS:
        x = 4
        for (cw, ch) in sizes:
            for yy in range(ch * 40):
                for xx in range(cw * 40):
                    e = xx % 40 == 0 or yy % 40 == 0
                    img.putpixel((x + xx, y + yy), (27, 34, 44) if e else (15, 20, 28))
            C.compose(img, x, y, name, t, (cw, ch))
            x += cw * 40 + 6
        y += 84
    B.save(img, "redo_%s.png" % name)


def row(names, path):
    """the options side by side at 1x1 and 2x1 in three tiers, beside the kept four, to judge as a set"""
    keep = ["wreck", "mining", "fauna", "event"]
    tiers = ["common", "rare", "legendary"]
    img = Image.new("RGB", (8 + (len(keep) + len(names)) * 128, 3 * 46 + 6), (11, 16, 23))
    for ti, t in enumerate(tiers):
        for i, s in enumerate(keep + names):
            C.compose(img, 4 + i * 128, 4 + ti * 46, s, t, (1, 1))
            C.compose(img, 4 + i * 128 + 42, 4 + ti * 46, s, t, (2, 1))
    B.save(img, path)


def clip_check():
    bad = 0
    for s in DESIGNS:
        for cells in ((1, 1), (2, 1), (3, 1), (4, 1), (2, 2)):
            for t in C.TIERS:
                cv = C.container(s, t, cells)
                for yy in range(cv.h):
                    for xx in range(cv.w):
                        if (xx in (0, cv.w - 1) or yy in (0, cv.h - 1)) and cv.solid[yy][xx]:
                            bad += 1
    return bad


if __name__ == "__main__":
    B.SIZES.update(json.load(open(os.path.join(B.ROOT, "sizes.json"))))
    for n in DESIGNS:
        sheet(n)
    row(["cosmic_a", "cosmic_b", "cosmic_c"], "redo_cosmic_set.png")
    row(["fight_a", "fight_b", "fight_c"], "redo_fight_set.png")
    print("edge pixels:", clip_check())
    json.dump(B.SIZES, open(os.path.join(B.ROOT, "sizes.json"), "w"), indent=1)
    print("wrote redo")
