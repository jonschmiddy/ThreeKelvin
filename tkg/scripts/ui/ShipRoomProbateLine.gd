class_name ShipRoomProbateLine
extends RefCounted

## Probate's Hook line (Jon, Dec 1: the hangar mock, hook line A, motion C, drop C on belt 532): six hung
## rejects step along the rail, stop at the cut spot, lose one part each stop, and the part falls to the belt.
## Every rule is the mock's (brief.js, strip.js), on its 30 fps frame clock; the hull stages, the parts at
## 24 angles and each part's fall were baked from the mock itself (tools/dev/probate_hangar/bake.py).
## Why: docs/why/ShipRoomProbate.md#the-line

const DIR := "res://art/sprites/station/shiprooms/probate/"
const FPS := 30
const HOOKS := 6
## The belt's speed: one pixel a frame.
const BELT_V := 1
## The cycle (Jon, Dec 1: "They should swing more... the ships should also come to a rest before the cutting
## begins"), 17 s as the mock ran it, 12 s in the game (Jon, Dec 3, 3B): every beat scaled by K. The line moves 5 s
## x K, then stands; the torch lights 7.0 s x K into the stand and the part drops at 8.3 x K.
const PERIOD := 12.0
const K := PERIOD / 17.0
const MOVE := 5.0 * K
const TS := 7.0 * K
const TC := 8.3 * K
## The swing after the stop's bang: 6.5 px, its period by the hull's height times K, damped 0.54 a second, so every
## hull is under 0.5 px by 4.75 s (the torch at 4.94).
const SWING_A := 6.5
const SWING_Z := 0.54

## A hull stage: what is left on the hook after so many cuts.
class Stage:
	var tex: Texture2D
	var heat: Texture2D
	var x0 := 0
	var y0 := 0
	var w := 0
	var h := 0
	var count := 1
	## the sling lugs: half their spread, the stage's middle column, and the top rows under each lug
	var cx := 0
	var hw := 0
	var lug_l := 0
	var lug_r := 0


## A part cut off: its picture at each of the 24 angles side by side, and its fall, frame by frame.
class Part:
	var atlas: Texture2D
	var heat: Texture2D
	var d := 0
	var n := 0
	var heft := 0
	var cut := Vector2i.ZERO
	var x0 := 0
	var y0 := 0
	var w := 0
	var h := 0
	var below: PackedInt32Array
	var wid: PackedInt32Array
	var rest := 0
	## (x, y, angle) a frame from the cut, until it locks to the belt
	var frames: Array[Vector3i] = []
	var impact := -1
	var lock := Vector3i.ZERO


class Hook:
	var h := 60
	var cw := 0
	var ch := 0
	var pad := 0
	var stages: Array[Stage] = []
	var parts: Array[Part] = []


## A hook this frame: where it hangs, its sway, how long it has stood, and what is left of its hull.
class HookAt:
	var x := 0
	var sway := 0
	var ts := 0.0
	var moving := true
	var removed := 0
	var cut := -1
	var age := 99.0


## A part on its way down or riding the belt this frame.
class PartAt:
	var i := 0
	var j := 0
	var k := 0
	var x := 0
	var y := 0
	var ai := 0
	## frames since it was cut free, and since it first hit the belt (-1: not yet)
	var d := 0
	var age := -1
	var locked := false


var step := 228
var stx := 732
var hf := 158
var period := 10.0
var ang := 24
var cool_s := 9.0
var rail_top := 18
var hooks: Array[Hook] = []
var belt: Dictionary = {}
var meta: Dictionary = {}


func _init() -> void:
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(DIR + "line.json"))
	meta = d if d is Dictionary else {}
	belt = meta.get("belt", {})
	var ln: Dictionary = meta.get("line", {})
	step = int(ln.get("step", step))
	stx = int(ln.get("stx", stx))
	hf = int(ln.get("hf", hf))
	period = PERIOD
	ang = int(ln.get("ang", ang))
	cool_s = float(ln.get("cool_s", cool_s))
	rail_top = int(ln.get("rail_top", rail_top))
	var i := 0
	for hd: Dictionary in ln.get("hooks", []):
		hooks.append(_hook(hd, i))
		i += 1
	if hooks.size() != HOOKS:
		push_error("probate line: %d hooks in line.json, want %d (run tools/dev/probate_hangar/bake.py)" % [hooks.size(), HOOKS])


func _hook(hd: Dictionary, i: int) -> Hook:
	var hk := Hook.new()
	hk.h = int(hd.get("h", 60))
	hk.cw = int(hd.cw)
	hk.ch = int(hd.ch)
	hk.pad = int(hd.pad)
	var k := 0
	for sd: Dictionary in hd.stages:
		var s := Stage.new()
		s.tex = load(DIR + "line/h%d_s%d.png" % [i, k]) as Texture2D
		s.heat = load(DIR + "line/h%d_s%d_heat.png" % [i, k]) as Texture2D if sd.get("heat", false) else null
		s.x0 = int(sd.x0)
		s.y0 = int(sd.y0)
		s.w = int(sd.w)
		s.h = int(sd.h)
		s.count = int(sd.count)
		s.cx = int(sd.cx)
		s.hw = int(sd.hw)
		s.lug_l = int(sd.lug_l)
		s.lug_r = int(sd.lug_r)
		hk.stages.append(s)
		k += 1
	var j := 0
	for pd: Dictionary in hd.parts:
		hk.parts.append(_part(pd, i, j))
		j += 1
	return hk


func _part(pd: Dictionary, i: int, j: int) -> Part:
	var p := Part.new()
	p.atlas = load(DIR + "line/h%d_p%d.png" % [i, j]) as Texture2D
	p.heat = load(DIR + "line/h%d_p%d_heat.png" % [i, j]) as Texture2D if pd.get("heat", false) else null
	p.d = int(pd.D)
	p.n = int(pd.n)
	p.cut = Vector2i(int(pd.cut.x), int(pd.cut.y))
	p.x0 = int(pd.x0)
	p.y0 = int(pd.y0)
	p.w = int(pd.w)
	p.h = int(pd.h)
	p.rest = int(pd.get("rest", 0))
	p.below = PackedInt32Array(pd.below)
	p.wid = PackedInt32Array(pd.wid)
	var sim: Dictionary = pd.sim
	for f: Array in sim.frames:
		p.frames.append(Vector3i(int(f[0]), int(f[1]), int(f[2])))
	p.impact = int(sim.impact)
	p.heft = int(sim.heft)
	p.lock = Vector3i(int(sim.lock[0]), int(sim.lock[1]), int(sim.lock[2]))
	return p


# ------------------------------------------------------------------ the mock's arithmetic
## JavaScript's Math.round: halves go up, negatives too (GDScript's round goes away from zero).
static func jsround(v: float) -> int:
	return int(floorf(v + 0.5))


static func smooth(u: float) -> float:
	if u < 0.0:
		return 0.0
	if u > 1.0:
		return 1.0
	return u * u * (3.0 - 2.0 * u)


## The mock's hash: the same pseudo-random number for the same n.
static func hash1(n: float) -> float:
	var v := sin(n * 127.1) * 43758.5453
	return v - floorf(v)


static func fmod_pos(a: float, b: float) -> float:
	return fposmod(a, b)


## The frame on show: the room's clock on the mock's 30 fps.
static func frame_of(t: float) -> int:
	return jsround(t * FPS)


# ------------------------------------------------------------------ the line (lineState, motion C)
## Every hook this frame: x, sway, time stopped and whether the line is moving. The hook stays put and the hull
## swings under it: leaning back up to 3 px while the line moves, then a damped swing from the stop's bang.
func line_at(t: float) -> Array[HookAt]:
	var tot := step * HOOKS
	var k := floorf(t / period)
	var u := fmod_pos(t, period)
	var moving := u < MOVE
	var off := k * step + (smooth(u / MOVE) if moving else 1.0) * step
	var ts := 0.0 if moving else u - MOVE
	var out: Array[HookAt] = []
	for i in HOOKS:
		var h := HookAt.new()
		h.x = jsround(fmod_pos(i * step + off, tot) - 180.0)
		h.sway = -jsround(3.0 * sin(PI * (u / MOVE))) if moving else jsround(swing(i, ts))
		h.ts = ts
		h.moving = moving
		_strip(i, t, h)
		out.append(h)
	return out


## A hull's swing ts seconds into the stand, unrounded: its period by its height (a big one swings slower).
func swing(i: int, ts: float) -> float:
	var hh := hooks[i].h if i < hooks.size() else 60
	var period_s := clampf(1.9 + hh * 0.012, 2.2, 3.6) * K
	return SWING_A * exp(-ts * SWING_Z) * sin(ts * TAU / period_s)


## The cycles in which hook i stops at the cut spot: k = rot(i) mod 6.
static func rot(i: int) -> int:
	return posmod(3 - i, HOOKS)


func stops_by(i: int, t: float) -> int:
	var r := rot(i)
	if t < r * period + MOVE:
		return 0
	return int(floorf((t - MOVE - r * period) / (HOOKS * period))) + 1


func _cut_age(i: int, t: float, m: int) -> float:
	return t - ((rot(i) + HOOKS * (m - 1)) * period + MOVE + TC)


## stripState: how many parts the hook has lost, the part being torched now (or -1), its last cut's age.
func _strip(i: int, t: float, h: HookAt) -> void:
	var np := hooks[i].parts.size() if i < hooks.size() else 0
	var L := np + 1
	var m := stops_by(i, t)
	h.cut = -1
	h.age = 99.0
	if h.x < stx - 4:
		h.removed = m % L
		if h.removed > 0:
			h.age = _cut_age(i, t, m)
		return
	if m == 0:
		h.removed = 0
		return
	var j := (m - 1) % L
	var at := absi(h.x - stx) <= 4 and not h.moving
	var done := h.ts > TC if at else true
	h.removed = j + (1 if done else 0) if j < np else np
	if at and j < np and h.ts > TS and h.ts < TC:
		h.cut = j
	if j < np and done:
		h.age = _cut_age(i, t, m)
	elif h.removed > 0:
		h.age = _cut_age(i, t, m - 1)


## stopPart: the hook that stops in cycle k and the part it loses there (-1: the bare stop, nothing cut).
func stop_part(k: int) -> Vector2i:
	var i := posmod(3 - k, HOOKS)
	var np := hooks[i].parts.size()
	var m := int(floorf(float(k - rot(i)) / HOOKS)) + 1
	if m < 1:
		return Vector2i(i, -1)
	var j := (m - 1) % (np + 1)
	return Vector2i(i, j if j < np else -1)


## Where hook i's hull canvas sits when it hangs at x (its sway in), in frame pixels.
func origin(i: int, wx: int) -> Vector2i:
	var hk := hooks[i]
	return Vector2i(jsround(wx - hk.cw / 2.0), jsround(hf - hk.ch + hk.pad))


## The cut point of hook i's part j with the hull hung at x.
func cut_at(i: int, j: int, wx: int) -> Vector2i:
	return origin(i, wx) + hooks[i].parts[j].cut


## The heat left on a cut edge: 1 fresh, 0 cold (heatK).
func heat_k(age: float) -> float:
	return 0.0 if age < 0.0 else maxf(0.0, 1.0 - age / cool_s)


# ------------------------------------------------------------------ the fall and the belt
## The frame cycle k's part is cut free (MOVE + TC into the cycle).
func free_frame(k: int) -> int:
	return jsround((k * period + MOVE + TC) * FPS)


## Every part falling or riding this frame, oldest first (the mock draws cycles K-3 to K).
func parts_at(f: int) -> Array[PartAt]:
	var out: Array[PartAt] = []
	var t := float(f) / FPS
	var big_k := int(floorf(t / period))
	for k in range(big_k - 3, big_k + 1):
		if t - (k * period + MOVE + TC) < 0.0:
			continue
		var sp := stop_part(k)
		if sp.y < 0:
			continue
		var p := hooks[sp.x].parts[sp.y]
		var d := f - free_frame(k)
		if d < 0:
			continue
		var q := PartAt.new()
		q.i = sp.x
		q.j = sp.y
		q.k = k
		q.d = d
		var n1 := p.frames.size()
		var st := p.frames[d] if d < n1 else Vector3i(p.lock.x + (d - n1 + 1), p.lock.y, p.lock.z)
		q.x = st.x
		q.y = st.y
		q.ai = st.z
		q.locked = d >= n1 - 1
		q.age = d - p.impact if p.impact >= 0 else -1
		out.append(q)
	return out


## When in the line's step (s) the cutters' lift sets off for its next cut, and how long it takes: it arrives
## 4.5 s in, just after the line stands, well before the torch at 8.5 (Jon, Dec 3, 3B: the 12 s cycle).
const GO := 0.5
const GLIDE := 4.0


## The cutters' lift: x and its deck's row (Jon, Dec 2: "cutters stay", as the welders do). It holds still up at
## its last cut, the torch off, until the line steps the next part in, then goes straight to that cut in one
## GLIDE s ease (GO into the step): no folding down, no slide along the floor. The cuts lie up to 106 px and 56 rows
## apart, so it cannot hold one spot for good. A stop with no part to cut leaves it where it is.
func lift_at(t: float) -> Vector2i:
	var big_k := int(floorf(t / period))
	var tt := t - big_k * period
	var a := _held(big_k - 1)
	var b := _held(big_k)
	var u := smooth((tt - GO) / GLIDE)
	return Vector2i(jsround(a.x + (b.x - a.x) * u), jsround(a.y + (b.y - a.y) * u))


## The aim the lift holds in cycle k: that cycle's cut, or the last cut before it (a stop with no part).
func _held(k: int) -> Vector3i:
	for back in HOOKS * 2:
		var a := _aim(k - back)
		if a.z >= 0:
			return a
	return _aim(k)


func _aim(k: int) -> Vector3i:
	var sp := stop_part(k)
	if sp.y < 0:
		return Vector3i(704, hf + 12, -1)
	var cp := cut_at(sp.x, sp.y, stx)
	return Vector3i(cp.x - 14, mini(196, cp.y + 12), cp.x)


# ------------------------------------------------------------------ for the sound (HangarCues, later)
## What happens on the line between two frames, for a sound plan: each [kind, frame, x, y, heft].
## kinds: &"move" (the line starts a step), &"torch" (a cut starts), &"free" (a part comes loose), &"land".
func events(f0: int, f1: int) -> Array[Array]:
	var out: Array[Array] = []
	var k0 := int(floorf(float(f0) / FPS / period)) - 1
	var k1 := int(floorf(float(f1) / FPS / period)) + 1
	for k in range(k0, k1 + 1):
		var at := jsround(k * period * FPS)
		if at >= f0 and at < f1:
			out.append([&"move", at, stx, rail_top, 0])
		var sp := stop_part(k)
		if sp.y < 0:
			continue
		var p := hooks[sp.x].parts[sp.y]
		var cp := cut_at(sp.x, sp.y, stx)
		var torch := jsround((k * period + MOVE + TS) * FPS)
		if torch >= f0 and torch < f1:
			out.append([&"torch", torch, cp.x, cp.y, p.heft])
		var fr := free_frame(k)
		if fr >= f0 and fr < f1:
			out.append([&"free", fr, cp.x, cp.y, p.heft])
		if p.impact >= 0 and fr + p.impact >= f0 and fr + p.impact < f1:
			var hit := p.frames[p.impact]
			out.append([&"land", fr + p.impact, hit.x, int(belt.get("top", 186)), p.heft])
	return out
