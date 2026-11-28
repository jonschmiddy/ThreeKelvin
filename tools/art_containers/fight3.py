"""FIGHT, round 3: drawn in code like the kept five (containers.py), after two PixelLab heap rounds ("kinda muddy",
"I don't like any of the fight heap"). Three different ideas, each one big shape:

  A  flight recorder: the beaten ship's black box; a rugged case, a carry handle, two bands in the tier,
     a recessed status window lit from inside
  B  drum magazine: a fat round drum seen side-on, its face plate in the tier, a short feed chute,
     a few linked rounds spilling out of it
  C  missile pod: a squat armoured box, a grid of launch tubes (2x2 small, 3x2 wide), one empty and scorched,
     the tube rims in the tier

Same rules as containers.py: one key light from the top left, six levels, 2x2 dither only on curves, a 1 px ink rim,
inside the tray, ring and pip on top. Writes m/f3_set.png and m/f3_sheet.png (2x).
"""
import json
import math
import os
import sys

from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import build as B  # noqa: E402
import containers as C  # noqa: E402
import redo_containers as RC  # noqa: E402

ROOT = os.path.dirname(HERE)
BAYER = C.BAYER
VOID = (6, 8, 14)
BRASS = (184, 146, 74)
TIPS = (122, 86, 64)        # the round's copper-jacketed head
WARHEAD = (172, 176, 182)   # a missile's nose cone
SOOT = (24, 22, 22)


class Sprite:
    """a loose layer: draw a part on its own, then stamp it with an ink keyline where it sits over something solid"""

    def __init__(self):
        self.px = {}

    def put(self, x, y, c, solid=True):
        self.px[(int(x), int(y))] = c

    def get(self, x, y):
        return self.px.get((int(x), int(y)))


def stamp(cv, sp, keyline=True):
    if keyline:
        for (x, y) in sp.px:
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                q = (x + dx, y + dy)
                if q in sp.px:
                    continue
                if 0 <= q[0] < cv.w and 0 <= q[1] < cv.h and cv.solid[q[1]][q[0]]:
                    cv.put(q[0], q[1], C.INK)
    for (x, y), c in sp.px.items():
        cv.put(x, y, c)


def disk(cv, cx, cy, r, at):
    for y in range(int(cy - r) - 1, int(cy + r) + 2):
        for x in range(int(cx - r) - 1, int(cx + r) + 2):
            u, v = (x - cx) / r, (y - cy) / r
            d = math.hypot(u, v)
            if d <= 1.0:
                c = at(x, y, u, v, d)
                if c:
                    cv.put(x, y, c)


def dith(x, y):
    return (BAYER[y % 2][x % 2] + 0.5) / 4 - 0.5


# ---------------------------------------------------------------- A  flight recorder
def recorder(cv, x, y, bw, bh, tier, src="f3_a"):
    b = C.ramp(C.body_colour(src, tier, 0.3))
    acc = C.ramp(C.tier_ink(tier), 1.1)
    st = C.ramp(C.lerp(C.STEEL, (70, 74, 80), 0.2))
    big = bh >= 50
    hh = 6 if big else 3          # the handle's rise above the lid
    d = 8 if big else 4           # how much lid shows: a thick block, not a flat case
    fx, fy, fw, fh = C.box(cv, x, y + hh, bw, bh - hh, d, b, top=4, front=3, side=1)
    top_y = y + hh
    # the carry handle: a steel bail standing on the lid, two posts and a grip
    hw = max(10, min(fw // 2, 22 if big else 14))
    hx = fx + (fw - hw) // 2 + d // 2
    sp = Sprite()
    th = 3 if big else 2
    foot = top_y + d // 2 + 1
    for yy in range(y, foot):
        for t in range(th):
            sp.put(hx + t, yy, st[4] if t == 0 else st[2])
            sp.put(hx + hw - th + t, yy, st[3] if t == 0 else st[1])
    for xx in range(hx, hx + hw):
        for t in range(th):
            sp.put(xx, y + t, st[5] if t == 0 else (st[3] if t < th - 1 else st[1]))
    stamp(cv, sp)
    # the two bands, in the tier, round the front and over the lid
    bwid = 5 if big else 3
    ins = max(2, fw // 9)
    for bx in (fx + ins, fx + fw - ins - bwid):
        for yy in range(fh):
            for t in range(bwid):
                k = 4 if t == 0 else 2 if t == bwid - 1 else 3
                if yy == fh - 1:
                    k = 1
                cv.put(bx + t, fy + yy, acc[k])
        cv.put(bx, fy, acc[5])
        for yy in range(d):
            off = d - yy
            for t in range(bwid):
                cv.put(bx + t + off, top_y + yy, acc[5] if t < bwid - 1 else acc[3])
    # the status window, recessed between the bands and lit from inside
    gap = 3 if big else 1
    wx0 = fx + ins + bwid + gap
    wx1 = fx + fw - ins - bwid - gap
    ww = wx1 - wx0
    wh = max(6, min(int(fh * 0.38), 18 if big else 9))
    wy = fy + max(3, (fh - wh) // 3)
    cwx, cwy = wx0 + (ww - 1) / 2, wy + (wh - 1) / 2
    for yy in range(wh):
        for xx in range(ww):
            X, Y = wx0 + xx, wy + yy
            if yy == 0 or xx == 0:
                c = b[0]
            elif yy == wh - 1 or xx == ww - 1:
                c = b[5]
            else:
                e = math.hypot((X - cwx) / (ww / 2), (Y - cwy) / (wh / 2))
                k = int((1.15 - e) * 5.2 + dith(X, Y))
                c = acc[min(5, k)] if k >= 1 else VOID
            cv.put(X, Y, c)
    # a glint on the glass
    cv.put(wx0 + 1, wy + 1, (220, 232, 240))
    if wh >= 8:
        cv.put(wx0 + 2, wy + 1, (220, 232, 240))
        cv.put(wx0 + 1, wy + 2, (160, 176, 190))
    # below the window: two vent slots, a lit lower lip each
    vy = wy + wh + (3 if big else 2)
    vrows = 3 if big else 2
    if vy + vrows * 3 <= fy + fh - 2:
        for i in range(vrows):
            yy = vy + i * 3
            for xx in range(wx0 + 1, wx1 - 1):
                cv.put(xx, yy, b[0])
                cv.put(xx, yy + 1, b[4])
    # corner bolts
    for (rx, ry) in ((fx + 1, fy + 2), (fx + fw - 3, fy + 2), (fx + 1, fy + fh - 4), (fx + fw - 3, fy + fh - 4)):
        C.rivet(cv, rx, ry, st)


def fight3_a(cv, w, h, tier):
    if h >= 60:
        recorder(cv, 5, 6, w - 10, h - 9, tier)
        return
    if w <= 40:
        recorder(cv, 2, 2, w - 4, h - 4, tier)
        return
    # near-square blocks side by side (one long one read as a briefcase), every other one a little lower
    n = max(2, round(w / 40))
    slot = (w - 2) / n
    for i in range(n):
        x0 = int(1 + i * slot) + 1
        sh = 0 if i % 2 == 0 else 3
        recorder(cv, x0, 2 + sh, int(slot) - 2, h - 4 - sh, tier)


# ---------------------------------------------------------------- B  drum magazine
def cartridge(sp, x, ybot, rw, rh, brass, tips):
    tip = max(3, int(round(rh * 0.38)))
    ctop = ybot - rh + tip
    C.vcyl(sp, x, ctop, rw, ybot - ctop + 1, brass)
    for xx in range(x, x + rw):
        sp.put(xx, ybot, brass[1])            # the base rim
        if rw >= 5:
            sp.put(xx, ybot - 2, brass[1])    # the extractor groove
    for k in range(tip):
        half = (rw / 2) * min(1.0, ((k + 1) / tip) ** 0.55)
        for xx in range(x, x + rw):
            u = (xx + 0.5 - (x + rw / 2)) / max(0.5, half)
            if abs(u) > 1.0:
                continue
            n = (u, -0.6 * (1 - k / tip), math.sqrt(max(0, 1 - u * u)) + 0.05)
            sp.put(xx, ctop - tip + k, C.shade(n, xx, ctop - tip + k, tips))


def drum(cv, cx, cy, r, t, tier, rounds, rw, rh, floor, xmax, src="f3_b"):
    b = C.ramp(C.body_colour(src, tier, 0.35))
    acc = C.ramp(C.tier_ink(tier), 1.1)
    st = C.ramp(C.STEEL)
    brass = C.ramp(BRASS)
    tips = C.ramp(TIPS)
    # the feed chute: a short box out of the drum's upper right, its mouth dark
    chh = max(5, int(r * 0.42))
    cyc = cy - r * 0.62 - t * 0.5
    cy0 = int(cyc - chh / 2)
    mouth = int(cx + r + t + max(2, r * 0.25))
    for yy in range(cy0, cy0 + chh):
        for xx in range(int(cx), mouth + 1):
            k = 5 if yy == cy0 else 4 if yy == cy0 + 1 else 1 if yy == cy0 + chh - 1 else 3
            cv.put(xx, yy, b[k])
    for yy in range(cy0 + 1, cy0 + chh - 1):
        cv.put(mouth, yy, VOID)
        cv.put(mouth + 1, yy, b[2])
    cv.put(mouth + 1, cy0, b[5])
    cv.put(mouth + 1, cy0 + chh - 1, b[1])
    # the drum's depth: the back face up and right, its round side lit on top, dark to the right
    for s in range(t, 0, -1):
        ox, oy = cx + s, cy - s

        def side(x, y, u, v, d):
            return C.shade((u, v, 0.25), x, y, b)
        disk(cv, ox, oy, r, side)

    # the face: a raised lip, a flat ring, the plate in the tier, a steel hub with a winding key
    def face(x, y, u, v, d):
        if d > 0.86:
            return C.shade((u * 0.7, v * 0.7, 0.7), x, y, b)
        if d > 0.8:
            return b[1] if u + v > -0.3 else b[2]
        if d > 0.62:
            return b[3]
        if d > 0.56:
            return acc[5] if u + v < -0.35 else acc[1] if u + v > 0.35 else acc[3]
        if d > 0.24:
            return acc[3] if (u + v > -0.2 or d < 0.4) else acc[4]
        return C.shade((u * 0.8, v * 0.8, 0.6), x, y, st)
    disk(cv, cx, cy, r, face)
    # the hub's axle bolt
    cv.put(round(cx), round(cy), st[0])
    # bolts on the ring
    for a in (225, 315, 45, 135):
        ar = math.radians(a)
        bx, by = cx + math.cos(ar) * r * 0.72, cy + math.sin(ar) * r * 0.72
        cv.put(int(bx), int(by), b[5])
        if r >= 14:
            cv.put(int(bx) + 1, int(by) + 1, b[0])
    # the linked rounds: out of the mouth, dropping to the floor
    if rounds:
        sp = Sprite()
        top = cy0 + chh // 2 - rh // 2 + 2
        x_first = min(mouth + 2 - rw // 2, xmax - rounds * (rw + 1) + 1)
        xs = []
        for i in range(rounds):
            f = i / max(1, rounds - 1)
            yb = int(round(top + rh + (floor - (top + rh)) * math.sin(f * math.pi / 2) ** 0.8))
            xs.append((x_first + i * (rw + 1), yb))
        # the belt: a steel strip from round to round, then a link clipped round each case
        ly = int(rh * 0.3)
        for i in range(rounds - 1):
            (x0, y0), (x1, y1) = xs[i], xs[i + 1]
            n = max(2, abs(x1 - x0) + abs(y1 - y0))
            for k in range(n + 1):
                tt = k / n
                X = round(x0 + rw / 2 + (x1 - x0) * tt)
                Y = round(y0 - ly + (y1 - y0) * tt)
                sp.put(X, Y, st[4])
                sp.put(X, Y + 1, st[1])
        for (x, yb) in xs:
            cartridge(sp, x, yb, rw, rh, brass, tips)
            for xx in range(x, x + rw):
                sp.put(xx, yb - ly, st[5] if xx == x else st[3])
                sp.put(xx, yb - ly + 1, st[1])
        stamp(cv, sp)


def fight3_b(cv, w, h, tier):
    if h >= 60:
        r = 20.5
        drum(cv, 23, h / 2 + 7, r, 5, tier, rounds=4, rw=6, rh=17, floor=h - 3, xmax=w - 3)
        return
    if w <= 40:
        r = 9.5
        drum(cv, 11, h - 3 - r - 2, r, 3, tier, rounds=2, rw=4, rh=10, floor=h - 3, xmax=w - 3)
        return
    n = 1 if w < 100 else 2
    slot = (w - 2) / n
    for i in range(n):
        r = 11.5
        x0 = 1 + i * slot
        room = slot - (2 * r + 3 + 8)
        k = max(2, min(6, int(room // 6)))
        drum(cv, x0 + r + 2, h - 3 - r - 1, r, 3, tier, rounds=k, rw=5, rh=11, floor=h - 3,
             xmax=int(x0 + slot) - 2)


# ---------------------------------------------------------------- C  missile pod
def tube(cv, cx, cy, R, ring, acc, wh, b, empty):
    def at(x, y, u, v, d):
        if d > 1 - ring / R:
            s = u + v
            return acc[5] if s < -0.5 else acc[4] if s < 0.1 else acc[2] if s < 0.7 else acc[1]
        if empty:
            # an empty tube: dark all the way down, the far wall faintly lit
            dd = d / (1 - ring / R)
            return b[1] if (dd > 0.72 and u + v > 0.5) else VOID
        ri = R - ring
        dd = d * R / ri
        if dd > 0.8 and u + v < 0:
            return b[0]                        # the rim's shadow inside the tube
        # the nose cone seen head-on: a cone lights by direction, not by distance, so it reads pointed
        a = math.hypot(u, v) or 1e-6
        n = (u / a * 0.9, v / a * 0.9, 0.75)
        return C.shade(n, x, y, wh, dither=(abs(u / a + v / a) < 0.5))
    disk(cv, cx, cy, R, at)
    if not empty:
        cv.put(round(cx), round(cy), wh[5])    # the tip


def scorch(cv, cx, cy, R, region, seed):
    """a soot plume off the empty tube's upper rim, going up (the blast went out and up): a solid dark core, one
    dithered step at its edge, nothing below the tube"""
    x0, y0, x1, y1 = region
    for y in range(int(cy - R * 3.2), int(cy)):
        for x in range(int(cx - R * 1.6), int(cx + R * 1.6)):
            if not (x0 <= x < x1 and y0 <= y < y1):
                continue
            up = (cy - y) / R                  # 0 at the tube's middle, 1 at its top
            half = 0.55 + 0.32 * up            # the plume widens as it rises
            e = abs((x - cx) / R + 0.12 * up) / half
            fade = up / 3.0
            v = (1 - e) * 2.0 - fade * 1.6 + dith(x, y)
            if math.hypot(x - cx, y - cy) <= R + 0.2:
                continue
            c = cv.get(x, y)
            if not c:
                continue
            if v > 0.75:
                cv.put(x, y, C.lerp(c, SOOT, 0.82))
            elif v > 0.2:
                cv.put(x, y, C.lerp(c, SOOT, 0.45))


def pod(cv, x, y, pw, ph, cols, rows, tier, empty, seed, src="f3_c"):
    b = C.ramp(C.body_colour(src, tier, 0.38))
    acc = C.ramp(C.tier_ink(tier), 1.1)
    wh = C.ramp(WARHEAD)
    big = ph >= 50
    d = 6 if big else 4
    fx, fy, fw, fh = C.box(cv, x, y, pw, ph, d, b, top=4, front=3, side=1)
    m = 4 if big else 2
    g = 2 if big else 1
    dia = min((fw - 2 * m - (cols - 1) * g) / cols, (fh - 2 * m - (rows - 1) * g) / rows)
    dia = int(dia)
    gw = cols * dia + (cols - 1) * g
    gh = rows * dia + (rows - 1) * g
    gx = fx + (fw - gw) // 2
    gy = fy + (fh - gh) // 2
    # the tube panel is set back: a shadow along its top and left, a lit lip at the bottom and right
    px0, py0, px1, py1 = gx - 1, gy - 1, gx + gw, gy + gh
    for xx in range(px0, px1 + 1):
        cv.put(xx, py0, b[1])
        cv.put(xx, py1, b[4])
    for yy in range(py0, py1 + 1):
        cv.put(px0, yy, b[1])
        cv.put(px1, yy, b[4])
    for yy in range(py0 + 1, py1):
        for xx in range(px0 + 1, px1):
            cv.put(xx, yy, b[2])
    ring = 2 if dia >= 14 else 1
    R = dia / 2
    centres = []
    for j in range(rows):
        for i in range(cols):
            centres.append(((i, j), gx + i * (dia + g) + R - 0.5, gy + j * (dia + g) + R - 0.5))
    for (ij, cx, cy) in centres:
        tube(cv, cx, cy, R, ring, acc, wh, b, ij == empty)
    for (ij, cx, cy) in centres:
        if ij == empty:
            scorch(cv, cx, cy, R, (fx, y, fx + fw + d, fy + fh), seed)
            # its own rim, scorched dark on top but still the tier below
            def rr(x_, y_, u, v, dd):
                if dd > 1 - ring / R and v < -0.2:
                    return C.lerp(cv.get(x_, y_) or acc[1], SOOT, 0.6)
                return None
            disk(cv, cx, cy, R, rr)
    # bolts in the armour's corners
    if fw - gw >= 6 or big:
        for (bx, by) in ((fx + 1, fy + 1), (fx + fw - 3, fy + 1), (fx + 1, fy + fh - 3), (fx + fw - 3, fy + fh - 3)):
            C.rivet(cv, bx, by, b)


def fight3_c(cv, w, h, tier):
    if h >= 60:
        pod(cv, 3, 10, w - 6, h - 13, 3, 2, tier, empty=(2, 0), seed=w + h)
        return
    if w <= 40:
        pod(cv, 2, 2, w - 4, h - 4, 2, 2, tier, empty=(1, 0), seed=w + h)
        return
    pw = 46
    n = max(1, min(3, int((w - 2) // (pw + 3))))
    total = n * pw + (n - 1) * 4
    x0 = (w - total) // 2
    emp = [(2, 0), (0, 0), (1, 0)]  # top row only: the plume rises off the pod, not over a loaded tube
    for i in range(n):
        pod(cv, x0 + i * (pw + 4), 2, pw, h - 4, 3, 2, tier, empty=emp[i % 3], seed=w * 7 + i)


DESIGNS = {"f3_a": fight3_a, "f3_b": fight3_b, "f3_c": fight3_c}
MAT = {"f3_a": (82, 86, 92), "f3_b": C.MATERIAL["fight"], "f3_c": C.MATERIAL["fight"]}
for k, f in DESIGNS.items():
    C.DRAW[k] = f
    C.MATERIAL[k] = MAT[k]

SIZES5 = [(1, 1), (2, 1), (3, 1), (4, 1), (2, 2)]


def sheet(names, out, tiers=("uncommon", "contraband")):
    W = 8 + sum(cw * 40 + 6 for cw, ch in SIZES5)
    rows = [(n, t) for n in names for t in tiers]
    img = Image.new("RGB", (W, len(rows) * 84 + 4), (11, 16, 23))
    y = 4
    for n, t in rows:
        x = 4
        for (cw, ch) in SIZES5:
            C.compose(img, x, y, n, t, (cw, ch))
            x += cw * 40 + 6
        y += 84
    B.save(img, out)


def clip_check():
    bad = []
    for s in DESIGNS:
        for cells in SIZES5:
            for t in C.TIERS:
                cv = C.container(s, t, cells)
                n = sum(1 for yy in range(cv.h) for xx in range(cv.w)
                        if (xx in (0, cv.w - 1) or yy in (0, cv.h - 1)) and cv.solid[yy][xx])
                if n:
                    bad.append((s, cells, t, n))
    return bad


if __name__ == "__main__":
    B.SIZES.update(json.load(open(os.path.join(ROOT, "sizes.json"))))
    names = list(DESIGNS)
    RC.row(["cosmic_a"] + names, "f3_set.png")
    sheet(names, "f3_sheet.png")
    if len(sys.argv) > 1 and sys.argv[1] == "all":
        sheet(names, "f3_all.png", tiers=C.TIERS)
    print("edge pixels:", clip_check())
    json.dump(B.SIZES, open(os.path.join(ROOT, "sizes.json"), "w"), indent=1)
    print("wrote f3", B.SIZES.get("f3_set.png"), B.SIZES.get("f3_sheet.png"))
