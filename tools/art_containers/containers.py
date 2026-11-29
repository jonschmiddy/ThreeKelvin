"""Material containers, one design per SOURCE (Jon, Nov 18: "the crate is the source, group them by type").

A prototype of what MaterialIcon._draw would do, in game pixels, for any footprint, tinted by tier:
- each container is a lit solid: per-pixel normals (box faces, cylinders, a sphere, rock facets),
  one key light from the top left, quantised to six levels with a 2x2 dither only where a surface
  curves (cylinders, sphere, glass), flat steps on flat faces;
- a 1 px ink rim round the silhouette, bevel highlights on top-left edges, a contact shadow;
- tier = the tint of the body, the full-colour accent (stripe, crystals, liquid, gauge, chevrons,
  stencil), the pallet edge and the pip, as today's crate carries it in edge, pip and tint.
"""
import colorsys
import math
import random

INK = (11, 15, 22)
TIER = {
    "common": (0x98, 0xa0, 0xa8), "uncommon": (0x4f, 0xbf, 0x82), "rare": (0x6a, 0x9a, 0xd4), "epic": (0x8b, 0x4f, 0xd4),
    "legendary": (0xd9, 0x9b, 0x29), "exotic": (0xe0, 0x5f, 0xa8), "artifact": (0xe0, 0x40, 0x2e), "contraband": (0xb9, 0xb3, 0xa6),
}
TIERS = list(TIER)
SOURCES = ["wreck", "mining", "sky", "fight", "fauna", "event"]
# each source's own stuff, before the tier tints it
MATERIAL = {"wreck": (128, 132, 138), "mining": (120, 106, 94), "sky": (138, 146, 156),
            "fight": (106, 116, 92), "fauna": (54, 78, 86), "event": (132, 118, 96)}
STEEL = (150, 156, 166)
BAYER = ((0, 2), (3, 1))
L = (-0.5, -0.62, 0.6)
_ln = math.sqrt(sum(c * c for c in L))
L = tuple(c / _ln for c in L)
LEVELS = 6


def _hsv(c):
    return colorsys.rgb_to_hsv(c[0] / 255, c[1] / 255, c[2] / 255)


def _rgb(h, s, v):
    r, g, b = colorsys.hsv_to_rgb(h % 1.0, max(0, min(1, s)), max(0, min(1, v)))
    return (round(r * 255), round(g * 255), round(b * 255))


def lerp(a, b, t):
    return tuple(round(a[i] + (b[i] - a[i]) * t) for i in range(3))


def ramp(c, lift=1.0):
    """six steps of one colour: shadows cooler and more saturated, lights warmer and paler"""
    h, s, v = _hsv(c)
    out = []
    for k in range(LEVELS):
        t = k / (LEVELS - 1)
        vv = v * lift * (0.26 + 1.02 * t)
        ss = s * (1.25 - 0.55 * t)
        hh = h + (0.035 * (0.5 - t) if s > 0.08 else 0)
        out.append(_rgb(hh, ss, vv))
    return out


def body_colour(src, tier, k=0.5):
    if tier == "contraband" and CONTRA_B:
        return lerp(MATERIAL[src], CONTRA_BODY, 0.82)
    t = TIER[tier]
    h, s, v = _hsv(t)
    tint = _rgb(h, s * 0.7, 0.62)
    return lerp(MATERIAL[src], tint, k)


class Canvas:
    """RGBA in game pixels, plus a 'solid' mask for the rim pass"""

    def __init__(self, w, h):
        self.w, self.h = w, h
        self.px = [[None] * w for _ in range(h)]
        self.solid = [[False] * w for _ in range(h)]

    def put(self, x, y, c, solid=True):
        x, y = int(x), int(y)
        if 0 <= x < self.w and 0 <= y < self.h:
            self.px[y][x] = c
            if solid:
                self.solid[y][x] = True

    def get(self, x, y):
        if 0 <= x < self.w and 0 <= y < self.h:
            return self.px[y][x]
        return None


def shade(n, x, y, rmp, dither=True, ambient=0.18, bias=0.0):
    nl = math.sqrt(n[0] ** 2 + n[1] ** 2 + n[2] ** 2) or 1
    d = (n[0] * L[0] + n[1] * L[1] + n[2] * L[2]) / nl
    li = ambient + (1 - ambient) * max(0.0, d) + bias
    f = li * (LEVELS - 1)
    if dither:
        f += (BAYER[y % 2][x % 2] + 0.5) / 4 - 0.5
    k = max(0, min(LEVELS - 1, int(round(f))))
    return rmp[k]


# ------------------------------------------------------------------ primitives
def box(cv, x, y, w, h, d, rmp, top=4, front=3, side=1, grad=True):
    """an oblique box: front face, a lit top band d high skewed back-right, a dark right side"""
    fx, fy, fw, fh = x, y + d, w - d, h - d
    for yy in range(fh):
        for xx in range(fw):
            k = front
            if grad and yy > fh * 0.66 and BAYER[(fy + yy) % 2][(fx + xx) % 2] >= 2:
                k = front - 1
            cv.put(fx + xx, fy + yy, rmp[k])
    for yy in range(d):
        off = d - yy
        for xx in range(fw):
            cv.put(fx + xx + off, y + yy, rmp[top])
    for xx in range(d):
        for yy in range(fh):
            cv.put(fx + fw + xx, fy + yy - xx - 1 + 1, rmp[side])
        for yy in range(d - xx):
            pass
    # the edge where top meets front catches the light
    for xx in range(fw):
        cv.put(fx + xx, fy, rmp[min(LEVELS - 1, top + 1)])
    # vertical highlight down the front's left edge, shadow on its bottom
    for yy in range(fh):
        cv.put(fx, fy + yy, rmp[min(LEVELS - 1, front + 1)])
    for xx in range(fw):
        cv.put(fx + xx, fy + fh - 1, rmp[max(0, front - 2)])
    return (fx, fy, fw, fh)


def hcyl(cv, x, y, w, h, rmp, caps=True):
    """a horizontal cylinder, rounded ends"""
    r = h / 2.0
    cy = y + r - 0.5
    cap = min(r * 0.55, w / 4)
    for yy in range(h):
        v = ((y + yy) - cy) / r
        if abs(v) > 1:
            continue
        z = math.sqrt(max(0, 1 - v * v))
        for xx in range(w):
            u = 0.0
            if caps:
                if xx < cap:
                    u = -(cap - xx) / cap
                elif xx > w - 1 - cap:
                    u = (xx - (w - 1 - cap)) / cap
                if u * u + v * v > 1.0:
                    continue
            n = (u, v * (1 - abs(u) * 0.3), z * math.sqrt(max(0, 1 - u * u)) + 0.05)
            cv.put(x + xx, y + yy, shade(n, x + xx, y + yy, rmp))


def vcyl(cv, x, y, w, h, rmp, top_dome=0, dither=True, ambient=0.18, bias=0.0):
    r = w / 2.0
    cx = x + r - 0.5
    for yy in range(h):
        for xx in range(w):
            u = ((x + xx) - cx) / r
            if abs(u) > 1:
                continue
            z = math.sqrt(max(0, 1 - u * u))
            vy = 0.0
            if top_dome and yy < top_dome:
                vy = -(top_dome - yy) / top_dome
                if u * u + vy * vy > 1.0:
                    continue
            n = (u, vy, z * math.sqrt(max(0, 1 - vy * vy)) + 0.05)
            cv.put(x + xx, y + yy, shade(n, x + xx, y + yy, rmp, dither, ambient, bias))


def sphere(cv, cx, cy, r, rmp):
    for yy in range(int(cy - r) - 1, int(cy + r) + 2):
        for xx in range(int(cx - r) - 1, int(cx + r) + 2):
            u, v = (xx - cx) / r, (yy - cy) / r
            if u * u + v * v > 1:
                continue
            cv.put(xx, yy, shade((u, v, math.sqrt(max(0.0, 1 - u * u - v * v))), xx, yy, rmp))


def poly_fill(cv, pts, colour_at):
    ys = [p[1] for p in pts]
    for yy in range(int(min(ys)), int(max(ys)) + 1):
        xs = []
        n = len(pts)
        for i in range(n):
            (x1, y1), (x2, y2) = pts[i], pts[(i + 1) % n]
            if (y1 <= yy + 0.5 < y2) or (y2 <= yy + 0.5 < y1):
                xs.append(x1 + (yy + 0.5 - y1) * (x2 - x1) / (y2 - y1))
        xs.sort()
        for i in range(0, len(xs) - 1, 2):
            for xx in range(int(math.ceil(xs[i] - 0.5)), int(math.floor(xs[i + 1] - 0.5)) + 1):
                c = colour_at(xx, yy)
                if c:
                    cv.put(xx, yy, c)


def rock(cv, cx, cy, rx, ry, rmp, seed, crystal=None):
    """a faceted lump: facets fan from a peak up and left of centre, each lit flat"""
    r = random.Random(seed)
    n = r.randint(6, 8)
    pts = []
    for i in range(n):
        a = (i + r.uniform(-0.3, 0.3)) / n * math.tau
        k = r.uniform(0.78, 1.0)
        pts.append((cx + math.cos(a) * rx * k, cy + math.sin(a) * ry * k * (0.85 if math.sin(a) < 0 else 1.0)))
    px_, py_ = cx - rx * 0.22, cy - ry * 0.28

    def at(xx, yy):
        a = math.atan2(yy - py_, xx - px_)
        d = math.hypot((xx - px_) / rx, (yy - py_) / ry)
        nx, ny = math.cos(a), math.sin(a)
        # facet by angle: quantise the direction so each facet is one flat colour
        step = math.tau / 7
        aq = round(a / step) * step + seed * 0.0
        nx, ny = math.cos(aq), math.sin(aq)
        tilt = min(1.0, d * 1.3)
        return shade((nx * tilt, ny * tilt, 1.0 - tilt * 0.55), xx, yy, rmp, dither=False, ambient=0.22)

    poly_fill(cv, pts, at)
    n2 = len(pts)
    for i in range(n2):
        (x1, y1), (x2, y2) = pts[i], pts[(i + 1) % n2]
        mx, my = (x1 + x2) / 2 - cx, (y1 + y2) / 2 - cy
        if mx + my > 0:
            for k in range(12):
                t = k / 11
                cv.put(x1 + (x2 - x1) * t, y1 + (y2 - y1) * t, rmp[0])
    if crystal:
        for _ in range(max(1, int(rx * ry / 40))):
            ax = cx + r.uniform(-0.5, 0.4) * rx
            ay = cy + r.uniform(-0.4, 0.3) * ry
            # a crystal: a 2-3 px shard, lit tip, dark root
            ln = r.choice((2, 3))
            for k in range(ln):
                c = crystal[5] if k == 0 else crystal[3] if k < ln - 1 else crystal[1]
                cv.put(ax + k * 0.6, ay + k, c)
            cv.put(ax + 1, ay, crystal[4])


def rim(cv, ink=INK, lit=None):
    """ink round the silhouette; the top-left solid edge one step lighter (a bevel), when `lit`"""
    out = []
    for y in range(cv.h):
        for x in range(cv.w):
            if cv.solid[y][x]:
                continue
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                xx, yy = x + dx, y + dy
                if 0 <= xx < cv.w and 0 <= yy < cv.h and cv.solid[yy][xx]:
                    out.append((x, y))
                    break
    for x, y in out:
        cv.put(x, y, ink, solid=False)


def rivet(cv, x, y, rmp):
    cv.put(x, y, rmp[5])
    cv.put(x + 1, y + 1, rmp[0])


# ------------------------------------------------------------------ the six containers
def c_event(cv, w, h, tier, src="event"):
    """a supply crate: plank frame, recessed slats, steel corner brackets, a stencil band in the tier"""
    b = ramp(body_colour(src, tier, 0.42))
    acc = ramp(tier_ink(tier), 1.05)
    st = ramp(lerp(STEEL, TIER[tier], 0.15))
    d = 3 if h < 30 else 4
    fx, fy, fw, fh = box(cv, 2, 3, w - 4, h - 5, d, b, top=4, front=3, side=1)
    fr = 3 if fh < 30 else 4
    # inner panel, recessed: a shadow on its top and left edge, lit on its bottom and right
    ix, iy, iw, ih = fx + fr, fy + fr, fw - 2 * fr, fh - 2 * fr
    for yy in range(ih):
        for xx in range(iw):
            cv.put(ix + xx, iy + yy, b[2])
    for xx in range(iw):
        cv.put(ix + xx, iy, b[0])
        cv.put(ix + xx, iy + ih - 1, b[4])
    for yy in range(ih):
        cv.put(ix, iy + yy, b[1])
    # slats every 6 px, each a lit edge and a dark gap
    for xx in range(ix + 5, ix + iw - 2, 6):
        for yy in range(iy + 1, iy + ih - 1):
            cv.put(xx, yy, b[0])
            cv.put(xx + 1, yy, b[3])
    # the stencil band across the panel, in the tier
    lw = max(8, min(iw - 4, iw // 3 if iw > 40 else iw - 6))
    lh = max(5, min(ih - 4, 7 if ih < 40 else 11))
    lx, ly = ix + (iw - lw) // 2, iy + (ih - lh) // 2
    for yy in range(lh):
        for xx in range(lw):
            k = 4 if yy == 0 or xx == 0 else 1 if yy == lh - 1 or xx == lw - 1 else 3
            cv.put(lx + xx, ly + yy, acc[k])
    # the stencil's marks
    for xx in range(lx + 2, lx + lw - 2, 3):
        for yy in range(ly + 2, ly + lh - 2):
            cv.put(xx, yy, acc[0])
    # corner brackets
    for (bx, by, sx, sy2) in ((fx, fy, 1, 1), (fx + fw - 1, fy, -1, 1), (fx, fy + fh - 1, 1, -1), (fx + fw - 1, fy + fh - 1, -1, -1)):
        for k in range(4):
            cv.put(bx + sx * k, by, st[4 if sy2 > 0 else 2])
            cv.put(bx, by + sy2 * k, st[4 if sx > 0 else 2])
        rivet(cv, bx + sx * 1 - (1 if sx < 0 else 0), by + sy2 * 1 - (1 if sy2 < 0 else 0), st)


def c_wreck(cv, w, h, tier, src="wreck"):
    """scrap plates: two or three torn plates stacked, rivet rows, a strap, a scrap of paint in the tier"""
    b = ramp(body_colour(src, tier, 0.4))
    acc = ramp(tier_ink(tier), 1.05)
    strap = ramp((70, 62, 54))
    r = random.Random(w * 7 + h)
    n = 2 if h < 30 else 3
    th = max(5, (h - 8) // (n + 1))
    plates = []
    for i in range(n):
        y0 = 4 + i * (th + 1) + (h - 8 - n * (th + 1)) // 2
        x0 = 3 + (i % 2) * 2
        x1 = w - 4 - ((i + 1) % 2) * 3
        plates.append((x0, y0, x1, th))
    for (x0, y0, x1, t) in plates:
        d = 2
        # the torn end: a zigzag on the right
        tear = [r.randint(0, 3) for _ in range(t + d)]
        for yy in range(t + d):
            right = x1 - tear[yy]
            for xx in range(x0 + (d - yy if yy < d else 0), right):
                if yy < d:
                    k = 4
                elif yy == d:
                    k = 5
                elif yy >= t + d - 1:
                    k = 1
                else:
                    k = 3 if (xx + yy) % 9 else 2
                cv.put(xx, y0 + yy, b[k])
            cv.put(right - 1, y0 + yy, b[1] if yy >= d else b[3])
        for xx in range(x0 + 3, x1 - 5, 5):
            rivet(cv, xx, y0 + d + 2, b)
        # a scrap of the old paint, in the tier
        px = x0 + (x1 - x0) // 3 + r.randint(-3, 3)
        for xx in range(px, min(x1 - 6, px + max(4, (x1 - x0) // 4))):
            for yy in range(d + 1, t + d - 1):
                if r.random() > 0.12:
                    cv.put(xx, y0 + yy, acc[3] if yy > d + 1 else acc[4])
    # a strap round the stack
    sx = w // 2 + r.randint(-2, 2) if w < 60 else w // 3
    for k in range(1 if w < 60 else 2):
        xx0 = sx + k * (w // 3)
        for yy in range(plates[0][1] - 1, plates[-1][1] + plates[-1][3] + 3):
            cv.put(xx0, yy, strap[3])
            cv.put(xx0 + 1, yy, strap[1])
        cv.put(xx0 - 1, plates[0][1] + 3, strap[4])
        cv.put(xx0 + 2, plates[0][1] + 3, strap[0])


def c_mining(cv, w, h, tier, src="mining"):
    """ore: faceted lumps, the biggest at the back, crystals of the tier in them"""
    b = ramp(body_colour(src, tier, 0.38))
    acc = ramp(tier_ink(tier), 1.1)
    r = random.Random(w * 13 + h * 3)
    if h >= 60:
        spots = [(0.3, 0.62, 0.3, 0.32), (0.72, 0.6, 0.28, 0.32), (0.5, 0.32, 0.32, 0.28), (0.5, 0.8, 0.26, 0.17)]
    elif w <= 40:
        spots = [(0.45, 0.52, 0.42, 0.38), (0.78, 0.74, 0.2, 0.2)]
    else:
        n = max(2, round(w / 30))
        spots = []
        for i in range(n):
            fx = (i + 0.5) / n + r.uniform(-0.05, 0.05)
            spots.append((fx, 0.55 + (0.06 if i % 2 else -0.04), 0.62 / n + 0.04, 0.38 + (0.0 if i % 2 else 0.04)))
        spots.append((r.uniform(0.2, 0.8), 0.8, 0.12, 0.16))
    spots.sort(key=lambda s: s[1])
    for i, (fx, fy, rx, ry) in enumerate(spots):
        cx, cy, Rx, Ry = w * fx, h * fy, w * rx, h * ry
        # inside the canvas with a pixel of air: shrink first, then nudge
        # lumps, not lozenges: never much wider than tall; shrink both together to fit
        Rx = min(Rx, Ry * 1.3)
        f = min(1.0, (w - 3) / 2.0 / Rx, (h - 3) / 2.0 / Ry)
        Rx, Ry = Rx * f, Ry * f
        cx = min(max(cx, Rx + 1.5), w - 2.5 - Rx)
        cy = min(max(cy, Ry + 1.5), h - 2.5 - Ry)
        rock(cv, cx, cy, Rx, Ry, b, seed=w * 31 + h + i * 17, crystal=acc)


def c_sky(cv, w, h, tier, src="sky"):
    """a gas tank: a steel cylinder (a sphere at 2x2), hoops, a valve, a gauge glowing in the tier"""
    b = ramp(body_colour(src, tier, 0.4))
    acc = ramp(tier_ink(tier), 1.15)
    st = ramp(STEEL)
    if h >= 60:
        cx, cy, r = w / 2, h / 2 + 3, min(w, h) / 2 - 7
        sphere(cv, cx, cy, r, b)
        for xx in range(int(cx - r) + 2, int(cx + r) - 1):
            u = (xx - cx) / r
            yy = int(cy + 0.2 * r * math.sqrt(max(0, 1 - u * u)))
            cv.put(xx, yy, b[0])
            cv.put(xx, yy + 1, b[4])
        # cradle legs
        for lx in (cx - r * 0.6, cx + r * 0.6):
            for yy in range(int(cy + r * 0.7), h - 3):
                cv.put(lx, yy, st[2])
                cv.put(lx + 1, yy, st[1])
        _valve(cv, int(cx) - 2, int(cy - r) - 4, st)
        _gauge(cv, int(cx + r * 0.2), int(cy - r * 0.15), acc, st)
        return
    if w <= 40:
        # upright bottle
        bw, top = w - 12, 6
        vcyl(cv, 6, top + 3, bw, h - top - 6, b, top_dome=5)
        for yy in (top + 12, h - 9):
            for xx in range(6, 6 + bw):
                if cv.get(xx, yy):
                    cv.put(xx, yy, b[0])
                    cv.put(xx, yy + 1, b[4] if xx < 7 + bw // 2 else b[2])
        _valve(cv, w // 2 - 2, top - 1, st)
        _gauge(cv, 6 + bw // 2 - 3, top + 15, acc, st)
        return
    th = h - 10
    hcyl(cv, 3, 5, w - 6, th, b)
    for hx in range(10, w - 8, 18 if w < 100 else 22):
        for yy in range(5, 5 + th):
            if cv.get(hx, yy) and cv.solid[yy][hx]:
                cv.put(hx, yy, b[0])
                cv.put(hx + 1, yy, b[4] if yy < 5 + th // 2 else b[2])
    _valve(cv, 8, 1, st)
    _gauge(cv, w // 2 - 3, 5 + th // 2 - 3, acc, st)


def _valve(cv, x, y, st):
    for xx in range(x, x + 5):
        cv.put(xx, y, st[4])
        cv.put(xx, y + 1, st[2])
    cv.put(x + 2, y + 2, st[3])
    cv.put(x + 2, y + 3, st[1])
    cv.put(x + 1, y + 3, st[2])
    cv.put(x + 3, y + 3, st[1])


def _gauge(cv, x, y, acc, st):
    """a round window lit from inside: a hot core and a falloff, in a steel bezel"""
    n = 7
    c = (n - 1) / 2
    for yy in range(n):
        for xx in range(n):
            d = math.hypot(xx - c, yy - c)
            if d > c + 0.5:
                continue
            if d > c - 0.6:
                cv.put(x + xx, y + yy, st[4] if xx + yy < n - 1 else st[1])
            else:
                g = 1 - d / c
                cv.put(x + xx, y + yy, acc[max(1, min(5, int(round(1.5 + g * 4 + (BAYER[yy % 2][xx % 2] + 0.5) / 4 - 0.5))))])


def c_fight(cv, w, h, tier, src="fight"):
    """an ammo box: olive steel, a lid seam, latches, a handle, chevrons stencilled in the tier"""
    b = ramp(body_colour(src, tier, 0.42))
    acc = ramp(tier_ink(tier), 1.05)
    st = ramp(STEEL)
    boxes = [(2, 4, w - 4, h - 6)]
    if h >= 60:
        boxes = [(4, 4, w - 10, h // 2 - 2), (2, h // 2 + 1, w - 4, h // 2 - 3)]
    for (x, y, bw, bh) in boxes:
        d = 3
        if w <= 40 and h < 60:
            x, bw = 7, w - 14
        fx, fy, fw, fh = box(cv, x, y + 2, bw, bh - 2, d, b, top=4, front=3, side=1)
        # handle on the lid
        hx = x + bw // 2 - 4
        for xx in range(hx, hx + 8):
            cv.put(xx, y, st[1])
        cv.put(hx, y + 1, st[2])
        cv.put(hx + 7, y + 1, st[1])
        # lid seam
        sy = fy + 3
        for xx in range(fx + 1, fx + fw - 1):
            cv.put(xx, sy, b[0])
            cv.put(xx, sy + 1, b[5])
        # latches
        for lx in ([fx + 3, fx + fw - 6] if fw > 30 else [fx + fw // 2 - 1]):
            for yy in range(sy - 1, sy + 3):
                cv.put(lx, yy, st[4])
                cv.put(lx + 1, yy, st[3])
                cv.put(lx + 2, yy, st[1])
        # chevrons in the tier, along the face
        cy0, cy1 = sy + 3, fy + fh - 2
        ch = cy1 - cy0
        if ch >= 4:
            step = ch + 2
            for k, x0 in enumerate(range(fx + 3 if fw < 30 else fx + 4, fx + fw - ch // 2 - 3, step)):
                for yy in range(ch):
                    off = abs(yy - ch // 2)
                    for t in range(2):
                        xx = x0 + off + t
                        cv.put(xx, cy0 + yy, acc[4] if t == 0 else acc[2])


def c_fauna(cv, w, h, tier, src="fauna"):
    """specimen jars: glass, a steel lid, liquid glowing in the tier, something curled in it"""
    if h >= 60:
        _jar(cv, 10, 4, w - 20, h - 7, tier, big=True)
        return
    n = max(1, round(w / 26)) if w > 40 else 1
    slot = (w - 4) / n
    r = random.Random(w + h)
    for i in range(n):
        jw = int(min(slot - 3, 20 if w > 40 else 22))
        jh = h - 6 - (r.randint(0, 5) if n > 1 else 0)
        x = int(2 + i * slot + (slot - jw) / 2)
        _jar(cv, x, h - 3 - jh, jw, jh, tier, seed=i)


def _jar(cv, x, y, jw, jh, tier, big=False, seed=0):
    glass = ramp(body_colour("fauna", tier, 0.25), 0.9)
    liq = ramp(tier_ink(tier), 1.0)
    st = ramp(STEEL)
    lid = 4 if not big else 6
    # lid: a short steel cylinder
    vcyl(cv, x - 1, y, jw + 2, lid, st, dither=False)
    for xx in range(x - 1, x + jw + 1):
        cv.put(xx, y + lid - 1, st[0])
    # glass body; below the line, liquid lit from inside (the core of the jar brightest)
    top = y + lid
    gh = jh - lid
    fill = top + int(gh * (0.3 if big else 0.34))
    r = jw / 2.0
    cx = x + r - 0.5
    for yy in range(top, top + gh):
        for xx in range(x, x + jw):
            u = (xx - cx) / r
            if abs(u) > 1:
                continue
            if yy >= fill:
                # glow: brighter toward the middle and the top of the liquid
                g = (1 - abs(u)) * 0.8 + (1 - (yy - fill) / max(1, top + gh - fill)) * 0.35
                k = 1 + g * 3.2 + (BAYER[yy % 2][xx % 2] + 0.5) / 4 - 0.5
                cv.put(xx, yy, liq[max(0, min(5, int(round(k))))])
            else:
                cv.put(xx, yy, shade((u, 0, math.sqrt(1 - u * u)), xx, yy, glass, ambient=0.1))
    # the meniscus
    for xx in range(x + 1, x + jw - 1):
        cv.put(xx, fill, liq[5])
    # the thing in it: a dark body with a tail and one lit eye
    sx, sy = cx, fill + (top + gh - fill) * 0.55
    rx = max(2.5, jw * (0.3 if big else 0.28))
    ry = max(1.8, (top + gh - fill) * (0.22 if big else 0.2))
    for yy in range(int(sy - ry) - 1, int(sy + ry) + 2):
        for xx in range(int(sx - rx) - 1, int(sx + rx) + 2):
            if ((xx - sx) / rx) ** 2 + ((yy - sy) / ry) ** 2 <= 1:
                cv.put(xx, yy, liq[0])
    for k in range(int(rx * 0.8)):
        tx = int(sx + rx + k)
        if tx < x + jw - 1:
            cv.put(tx, int(sy) - k // 2, liq[0])
            cv.put(tx, int(sy) + k // 2, liq[0])
    cv.put(int(sx - rx * 0.45), int(sy - ry * 0.3), liq[5])
    # glass: a vertical highlight down the left, a dark edge on the right, a bubble
    for yy in range(top + 1, top + gh - 2):
        cv.put(x + max(1, jw // 5), yy, (226, 238, 240) if yy < fill else liq[5])
        cv.put(x + jw - 1, yy, glass[0] if yy < fill else liq[1])
    cv.put(x + jw // 2 + 2, fill + 3, liq[5])
    cv.put(x + jw // 2 + 1, fill + 6, liq[4])
    # the base ring
    for xx in range(x, x + jw):
        cv.put(xx, top + gh - 1, glass[1])


DRAW = {"event": c_event, "wreck": c_wreck, "mining": c_mining, "sky": c_sky, "fight": c_fight, "fauna": c_fauna}


def container(src, tier, cells, cell=40):
    """the icon for a `cells` footprint (cw, ch) at `cell` px a cell, as a list of rows of RGBA"""
    cw, ch = cells
    W, H = cw * cell - 2 - 2 * INSET, ch * cell - 2 - 2 * INSET
    cv = Canvas(W, H)
    DRAW[src](cv, W, H, tier)
    rim(cv)
    return cv


# the container's canvas starts this far inside the tray: the ring (1), then a pixel of air
INSET = 2
# Jon's pick (Nov 18, treatment b): contraband is near-black with a sickly green; its ring is
# a warning tape, acid and black, so it reads by shape as well as colour
CONTRA_B = True
ACID = (0xa3, 0xc2, 0x3b)
CONTRA_BODY = (44, 49, 40)


def tier_ink(tier):
    return ACID if (tier == "contraband" and CONTRA_B) else TIER[tier]


def ring_colour(tier, x, y, w, h):
    """the tray's edge: the tier's colour; contraband's is a warning tape (3 acid, 2 dark, round the edge)"""
    if tier == "contraband" and CONTRA_B:
        k = x if y in (0, h - 1) else y
        return ACID if (k // 3) % 5 < 3 else (30, 34, 24)
    return lerp((14, 18, 26), TIER[tier], 0.75)


def pallet(tier, w, h):
    """the slot under it: a dark tray tinted by the tier, its edge in the tier (today's edge), chamfered"""
    t = tier_ink(tier) if tier != "contraband" else (40, 52, 26)
    floor = lerp((14, 18, 26), t, 0.16)
    edge = lerp((14, 18, 26), t, 0.75)
    out = [[None] * w for _ in range(h)]
    for y in range(h):
        for x in range(w):
            corner = (x in (0, w - 1)) and (y in (0, h - 1))
            if corner:
                continue
            e = x in (0, w - 1) or y in (0, h - 1)
            out[y][x] = edge if e else floor
    return out


def compose(img, x, y, src, tier, cells, cell=40, pip=True, shadow=True):
    """tray floor, contact shadow, the container inside the ring, then the ring and the pip ON TOP"""
    cw, ch = cells
    W, H = cw * cell - 2, ch * cell - 2
    ox, oy = x + 1, y + 1
    pal = pallet(tier, W, H)
    for yy in range(1, H - 1):
        for xx in range(1, W - 1):
            img.putpixel((ox + xx, oy + yy), pal[yy][xx])
    cv = container(src, tier, cells, cell)
    cx0, cy0 = ox + INSET, oy + INSET
    if shadow:
        for yy in range(cv.h):
            for xx in range(cv.w):
                if cv.px[yy][xx] is None and xx >= 1 and yy >= 2 and cv.px[yy - 2][xx - 1] is not None:
                    c = img.getpixel((cx0 + xx, cy0 + yy))
                    img.putpixel((cx0 + xx, cy0 + yy), lerp(c, (0, 0, 0), 0.45))
    for yy in range(cv.h):
        for xx in range(cv.w):
            c = cv.px[yy][xx]
            if c is not None:
                img.putpixel((cx0 + xx, cy0 + yy), c)
    # the ring, last
    for yy in range(H):
        for xx in range(W):
            if (xx in (0, W - 1) or yy in (0, H - 1)) and not ((xx in (0, W - 1)) and (yy in (0, H - 1))):
                img.putpixel((ox + xx, oy + yy), ring_colour(tier, xx, yy, W, H))
    # the pip, last, with its dark keyline
    if pip:
        t = tier_ink(tier)
        for k in range(5):
            img.putpixel((ox + 1 + k, oy + 5), INK)
            img.putpixel((ox + 5, oy + 1 + k), INK)
        for yy in range(3):
            for xx in range(3):
                img.putpixel((ox + 2 + xx, oy + 2 + yy), lerp(t, (255, 255, 255), 0.35) if (xx, yy) == (0, 0) else t)
    return cv


def clip_report():
    """every source, size and tier: how many container pixels sit on its canvas's outer edge (cut off)"""
    bad = []
    for src in SOURCES:
        for cells in ((1, 1), (2, 1), (3, 1), (4, 1), (2, 2)):
            for tier in TIERS:
                cv = container(src, tier, cells)
                n = 0
                for yy in range(cv.h):
                    for xx in range(cv.w):
                        if (xx in (0, cv.w - 1) or yy in (0, cv.h - 1)) and cv.solid[yy][xx]:
                            n += 1
                if n:
                    bad.append((src, cells, tier, n))
    return bad
