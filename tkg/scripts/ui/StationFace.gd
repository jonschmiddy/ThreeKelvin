class_name StationFace
extends Control

## LOCAL at a station: its side pinned right, hallway open at your ship's height (Jon's design).
## One mouth fits every ship, sized for the tallest fitted hull; layers move in whole pixels.
## Why: docs/why/StationFace.md#station-face

## Pinned further right so only the end ring and hallway show: `SHOWN` px, down from 317 (Jon).
## Why: docs/why/StationFace.md#plate-position
const IN_FROM_RIGHT := 312.0
const SHOWN := 230.0
const ROW := 266.0
## The hallway in plate px: open at x 90, inner door 222 to 234, rows 203 to 333 between the lips.
const SLOT := Rect2(90, 203, 132, 130)
const DOOR_X := 222.0
const LIP_X := 83.0
const EDGE_X := 82.0
## Only the bay's recess is drawn behind your ship;
## other hull draws over it, so it flies into the hole.
## Why: docs/why/StationFace.md#recess-mask
const RECESS := Rect2(0, 206, 212, 126)
const TAIL_IN := 380.0
const SHIP_END_SCALE := 0.62
const SHIP_END_LEN := 125.0
const SHIP_END_H := 56.0
## the camera's anchor along row `ROW` as it follows you in, k 0 -> 1
const A0 := 110.0
const A1 := 175.0
## The hull the camera pans through: each side's window of its plate, tiled at this scale.
const HULL_K := 2.0
const HULL_RUN := 1600.0

## the lamps (plate px), each a rect of `_lamps` with its own power-on
const GUIDE_TOP := [Rect2(90, 203, 6, 3), Rect2(97, 203, 3, 3), Rect2(101, 203, 3, 3), Rect2(105, 203, 3, 3),
	Rect2(109, 203, 3, 3), Rect2(113, 203, 3, 3), Rect2(117, 203, 3, 3), Rect2(121, 203, 3, 3), Rect2(125, 203, 3, 3),
	Rect2(129, 203, 3, 3), Rect2(133, 203, 3, 3), Rect2(137, 203, 3, 3), Rect2(141, 203, 3, 3), Rect2(145, 203, 3, 3),
	Rect2(149, 203, 3, 3), Rect2(153, 203, 3, 3), Rect2(157, 203, 3, 3), Rect2(161, 203, 3, 3), Rect2(165, 203, 3, 3),
	Rect2(169, 203, 3, 3), Rect2(173, 203, 3, 3), Rect2(177, 203, 3, 3), Rect2(181, 203, 3, 3), Rect2(185, 203, 3, 3),
	Rect2(189, 203, 3, 3), Rect2(193, 203, 3, 3), Rect2(197, 203, 3, 3), Rect2(201, 203, 3, 3), Rect2(205, 203, 3, 3),
	Rect2(209, 203, 9, 3)]
## the lower lip's lamps: every 4 px, 2 rows (its lower row in the front layer)
const GUIDE_LOW_X0 := 89.0
const GUIDE_LOW_N := 33
const GUIDE_LOW_Y := 332.0
## the lamp strip beside the inner door, in slices that come on bottom to top
const STRIP := Rect2(223, 200, 14, 138)
const DOOR_SLICES := 6

## A lamp standing by shows this much light, dead in its housing (Jon wanted far more drama).
const STANDBY := 0.0
## the hull's plating seen by starlight alone while the station sleeps, of how it
## is seen once its own lights are on
const HULL_SLEEP := 0.8
## a lamp's light spills this much further round it than it used to
const SPILL := 1.5
## Warning lights on each lip tip: amber and red in turn while waiting, green once cleared.
const WARN_AT := [Vector2(86, 198), Vector2(86, 338)]
const AMBER := Color("#ffb030")
const GREEN := Color("#5ae678")
## the bay's light standing by, of its lit picture over its dark one
const BAY_REST := 0.0
## Power-on timing along the approach; the dock's step
## is 1.3 s, so a lamp still stutters a quarter second.
const ON_DOOR := 0.0
const ON_SEAM := 0.18
const ON_GUIDE := 0.42
const ON_SPREAD := 0.3
const FLICKER := 0.21
## where the other sides' lamps come on outward from (plate px): the hallway
const ON_FROM := Vector2(160, 269)

## Heard from the game's own sounds, nothing generated, levelled against the dock's burn and clamps.
## Why: docs/why/StationFace.md#power-on-sound
const POWER_CLUNK := &"lab_outpost_lamp"
const POWER_CLUNK_DB := -6.0
const POWER_CLUNK_PITCH := 0.85
const POWER_FLICKER := &"lab_outpost_flicker"
const POWER_FLICKER_DB := 2.0
const POWER_FLICKER_PITCH := 1.0
const POWER_CHIME := &"lab_outpost_status"
const POWER_CHIME_DB := -2.0
const POWER_CHIME_PITCH := 1.0
## each bank a little different, as three breakers would be
const POWER_PITCH_VAR := 0.04

## Layers move in whole pixels, held `PAR_HOLD` past
## a step so none flickers; far boxes end 7 px behind.
## Why: docs/why/StationFace.md#parallax
const PAR_GAIN := 0.06
const PAR_HOLD := 0.6

const HEAT := [Color("#5c280c"), Color("#964214"), Color("#cc641c"), Color("#ffa63c"), Color("#ffdca0"), Color("#fff6e2")]
const RED := Color("#ff4a36")
const INK := Color("#07090e")

## DOCK BY THE MOUTH, look A (Jon, Nov 15): under the pointer the bay's lamps come up, warm light
## spills out of the open side, the back-wall strip goes full and DOCK is lit on the grating (W1).
## Why: docs/why/StationFace.md#dock-by-the-mouth
const HOVER_S := 0.15
const SPILL_OUT := 120.0
const SPILL_PLATE := 20.0
const SPILL_IN := 0.55
const SPILL_A: Array[float] = [0.0, 0.07, 0.14, 0.22]
const SPILL_COL := Color("#ffb35c")
const BAY_LAMPS: Array[Vector2] = [Vector2(125, 214), Vector2(178, 214), Vector2(125, 326), Vector2(178, 326)]
const LAMP_CORE := Color("#fff6dc")
const BAYER4: Array[int] = [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]
## The word: the 5 x 7 face at WORD_Q px a cell, a cell's gap between letters, WORD_LIFT above the middle.
const WORD := "DOCK"
const WORD_Q := 4
const WORD_LIFT := 3
const GLYPHS := {
	"D": ["11110", "10001", "10001", "10001", "10001", "10001", "11110"],
	"O": ["01110", "10001", "10001", "10001", "10001", "10001", "01110"],
	"C": ["01111", "10000", "10000", "10000", "10000", "10000", "01111"],
	"K": ["10001", "10010", "10100", "11000", "10100", "10010", "10001"]}
## W1, caught on the slats: a ridge's top row brighter, the rest of it dimmer, a groove never lit.
const RIDGE_TOP := Color("#ffd79a")
const RIDGE_TOP_A := 0.42
const RIDGE := Color("#ffb35c")
const RIDGE_A := 0.26
## A row of the back wall is a groove when it is this much darker than the wall's middling row.
const GROOVE_DROP := 0.15
const GROOVE_MIN := 3.0

var front := false
## the mouth's hit area, whose pointer lights the bay (`hover`, eased over HOVER_S)
var hover_of: DockMouth = null
var hover := 0.0
## your ship's middle (this control's own px), which the hallway is level with
var ship_y := 270.0
## the star's light, which the plate is seen in
var tint := Color(1, 1, 1)
## how far into the dock the camera is (0 at rest, 1 in the bay): the guide
## lights run in faster as it goes
var dock_k := 0.0
## the station's lights coming on to meet you, 0 (asleep) to 1 (all on); heard
## as it rises while `audible` (`_power_heard`)
var power := 0.0:
	set(v):
		var was := power
		power = v
		if audible and not front and v > was:
			_power_heard(was, v)
## the warning lights at the mouth: 0 off, 1 flashing (your ship waiting), 2
## green (cleared to come in), on to 3 (gone); the chime as they go green
var warn := 0.0:
	set(v):
		var was := warn
		warn = v
		if audible and not front and was < 2.0 and v >= 2.0 and v < 3.0:
			_heard(POWER_CHIME, POWER_CHIME_DB, POWER_CHIME_PITCH)
## Set by whoever plays the power-on; off for a station lit at once. The back face alone speaks.
var audible := false
## the side drawn, and its interior's two pictures ([] for the side's own bay)
var side: StationSides.SideArt = null
var interior: Array = []
## each layer's parallax step now (parallax -> whole plate px)
var par := {}
var _clock := 0.0
var _since := 0.0
var _chase := 0.0
var _glow: Control = null


static func make_pair(n: MapGen.MapNode, _view: Control) -> Array:
	var back := StationFace.new()
	var fr := StationFace.new()
	fr.front = true
	var pk := StationSides.pick(n)
	for f: StationFace in [back, fr]:
		f.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		f.mouse_filter = Control.MOUSE_FILTER_IGNORE
		f.use_side(pk.side, pk.interior)
	return [back, fr]


## Draw this side, with this interior (`StationSides.NONE`: the side's own bay).
func use_side(id: StringName, interior_id: StringName = StationSides.NONE) -> void:
	if id == &"":
		id = &"drum1"
	side = StationSides.side(id)
	interior = StationSides.interior(interior_id)
	par = {}
	_word_tex = word_texture(wall_texture(), wall_at())
	# (the parallax follows the camera this frame: processed after the ladder
	# that moves it)
	process_priority = 100
	queue_redraw()


func _init() -> void:
	side = StationSides.side(&"drum1")


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	spill_texture()
	# THE LIGHTS, added to what is under them (light, not paint)
	_glow = _Glow.new()
	_glow.face = self
	_glow.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_glow.material = add
	add_child(_glow)


func _process(delta: float) -> void:
	_clock += delta
	_hover_step(delta)
	# (the chase's own clock, once the guide lights are on: faster the further in)
	if power >= ON_GUIDE + ON_SPREAD:
		_chase += delta * lerpf(40.0, 150.0, clampf(dock_k * 1.6, 0.0, 1.0))
	if front:
		_parallax()
	_since += delta
	if _since >= 1.0 / 30.0:
		_since = 0.0
		queue_redraw()
		if _glow != null:
			_glow.queue_redraw()


## The camera's look across the plate: the middle of the view this face is
## in, in plate px.
func _look() -> Vector2:
	var p := get_parent() as Control
	if p == null:
		return Vector2.ZERO
	return get_global_transform().affine_inverse() * UiRect.of(p).get_center() - origin()


func _parallax() -> void:
	if dock_k <= 0.0:
		# at rest (and in any zoom that is not the dock's): every layer where
		# the art has it
		if not par.is_empty():
			par = {}
		return
	# (at rest this face fills its view: the view's middle is its own)
	var travel := _look().x - (size.x * 0.5 - origin().x)
	for l: Array in side.layers:
		var p: float = l[1]
		if p >= 1.0:
			continue
		var want := (1.0 - p) * PAR_GAIN * travel
		var now := float(par.get(p, 0))
		if absf(want - now) > PAR_HOLD:
			par[p] = int(roundf(want))
			queue_redraw()


## The plate's top-left corner (this control's px).
func origin() -> Vector2:
	return Vector2(roundf(size.x - IN_FROM_RIGHT), roundf(ship_y - ROW))


## A point of the plate, in this control's px / on screen.
func plate_local(p: Vector2) -> Vector2:
	return origin() + p


func plate_g(p: Vector2) -> Vector2:
	return get_global_transform() * plate_local(p)


## Where this side's hull tiles start past the plate (plate px, a seam).
func hull_x0() -> float:
	return side.hull_x0


## The hallway, in this control's px.
func mouth() -> Rect2:
	return Rect2(origin() + SLOT.position, SLOT.size)


## The hallway's middle on screen.
func mouth_g() -> Vector2:
	return get_global_transform() * mouth().get_center()


# ------------------------------------------------------------------ the power-on

## One lamp's power at the station's `power`: standing by until its turn, then
## a stutter on (on, off, on, a blink, on) over `FLICKER`, then on.
static func lamp_on(p: float, at: float) -> float:
	if p <= at:
		return 0.0
	var u := (p - at) / FLICKER
	if u >= 1.0:
		return 1.0
	# the stutter, in fifths of the flicker
	return 1.0 if int(floorf(u * 5.0)) % 2 == 0 else 0.15


## Where each bank's first lamp comes on, in `power`: the door, the side's own
## lamps (when it has any that sleep), the guide lights.
func banks() -> Array[float]:
	var out: Array[float] = [_door_at(DOOR_SLICES - 1)]
	if side != null:
		var first := INF
		for i in side.extra.size():
			var at := _extra_at(i)
			if at >= 0.0:
				first = minf(first, at)
		if first < INF:
			out.append(first)
	out.append(_guide_at(0, 2))
	return out


## Every sound the power-on plays (for a hush).
static func power_sounds() -> Array[StringName]:
	return [POWER_CLUNK, POWER_FLICKER, POWER_CHIME] as Array[StringName]


## `power` risen from `was` to `now`: each bank whose first lamp lit on the way.
func _power_heard(was: float, now: float) -> void:
	for at: float in banks():
		if was <= at and now > at:
			_heard(POWER_CLUNK, POWER_CLUNK_DB, POWER_CLUNK_PITCH)
			_heard(POWER_FLICKER, POWER_FLICKER_DB, POWER_FLICKER_PITCH)


func _heard(name: StringName, db: float, pitch: float) -> void:
	Audio.play(name, POWER_PITCH_VAR, 0, db, pitch)


## How lit one lamp is (0..1 of its full light), its turn `at`.
func _lamp(at: float) -> float:
	return lerpf(STANDBY, 1.0, lamp_on(power, at))


## A side's own lamps (seam, windows, strings): outward from the hallway.
func _extra_at(i: int) -> float:
	var l: Dictionary = side.extra[i]
	# (Drum 1's beacon and lit window: always on, as they always were)
	if l.group == &"always":
		return -1.0
	var d := (l.rect as Rect2).get_center().distance_to(ON_FROM) / 300.0
	return ON_SEAM + ON_SPREAD * clampf(d, 0.0, 1.0) + 0.02 * float(i % 3)


func _guide_at(i: int, n: int) -> float:
	# from the hallway's mouth in toward the door, leading you in
	return ON_GUIDE + ON_SPREAD * float(i) / float(maxi(n - 1, 1))


func _door_at(j: int) -> float:
	return ON_DOOR + 0.025 * float(DOOR_SLICES - 1 - j)


## How much of the door's light is on (0..1): the bay is lit by it.
func door_on() -> float:
	var on := 0.0
	for j in DOOR_SLICES:
		on += lamp_on(power, _door_at(j)) / float(DOOR_SLICES)
	return on


## How lit the bay (or its interior) is: some of the door's light standing by
## (a dark bay at rest read as a hole), all of it once the door is on.
func bay_lit() -> float:
	return lerpf(BAY_REST, 1.0, door_on())


func _draw() -> void:
	# GROUNDED IN THE STAR'S LIGHT: the plate seen in this sky's star
	var m := Color(1, 1, 1).lerp(tint, 0.2)
	_draw_side(m, Vector2(origin()))


## The entrance's lamps (every side has the Drum's): both lips' guide lights and
## the strip beside the door, from `lamps`, each at its own power.
func _draw_entrance_lamps(lamps: Texture2D, m: Color, strip: Rect2) -> void:
	for i in GUIDE_TOP.size():
		_lit(lamps, GUIDE_TOP[i], _lamp(_guide_at(i, GUIDE_TOP.size())), m)
	for i in GUIDE_LOW_N:
		_lit(lamps, Rect2(GUIDE_LOW_X0 + 4.0 * float(i), GUIDE_LOW_Y, 4, 3), _lamp(_guide_at(i, GUIDE_LOW_N)), m)
	var sl := strip.size.y / float(DOOR_SLICES)
	for j in DOOR_SLICES:
		var r := Rect2(strip.position.x, strip.position.y + sl * float(j), strip.size.x, ceilf(sl))
		_lit(lamps, r, maxf(_lamp(_door_at(j)), hover_k()), m)


## The interior in the recess, over the bay: dark, and lit at the door's power.
func _draw_interior(m: Color, o: Vector2) -> void:
	if interior.is_empty():
		return
	var at := o + StationSides.INTERIOR_AT
	draw_texture(interior[0], at, _lv(m, _off_k()))
	var k := bay_lit()
	if k > 0.01:
		draw_texture(interior[1], at, _lv(m, ZoomLadder.LIGHT_ON, k))


## Behind your ship its bay (or interior), lit from the door; over it the
## hull's layers, its lamps.
func _draw_side(m: Color, o: Vector2) -> void:
	var s := side
	if not front:
		draw_texture(s.bay_dark, o + s.bay_at, _lv(m, _off_k()))
		var k := bay_lit()
		if k > 0.01:
			draw_texture(s.bay_lit, o + s.bay_at, _lv(m, ZoomLadder.LIGHT_ON, k))
		_draw_interior(m, o)
		return
	# (where the camera is as this frame is drawn)
	_parallax()
	# the plate up to where its hull window starts, then the window tiled on
	var cut := s.hull_x0
	var h := float(s.solid.get_height())
	var mh := _lv(m, lerpf(HULL_SLEEP, 1.0, _ease(power)))
	var m0 := m
	m = mh
	draw_texture_rect_region(s.solid, Rect2(o, Vector2(cut, h)), Rect2(0, 0, cut, h), m)
	for l: Array in s.layers:
		var dx := float(par.get(l[1], 0))
		draw_texture_rect_region(l[0], Rect2(o + Vector2(dx, 0), Vector2(cut, h)), Rect2(0, 0, cut, h), m)
	var lk := lerpf(STANDBY, 1.0, power)
	draw_hull(self, Rect2(o.x + cut, o.y, HULL_RUN, h), o.x + cut, o.y + ROW, m, 1.0, s, par, lk, false)
	_draw_entrance_lamps(s.lamps, m, STRIP)
	for i in s.extra.size():
		var l: Dictionary = s.extra[i]
		var r: Rect2 = l.rect
		if r.position.x >= cut:
			continue
		var k := _lamp(_extra_at(i))
		if l.kind == &"beacon_lamp":
			k = 0.55 + 0.45 * _pulse(2.4, 0.0)
		_lit(s.lamps, r, k, m0)
	_warn_cores(o)


## The warning lights' cores, a 3 x 3 lamp on each lip's tip (their light is
## drawn as light, `_warn_lights`).
func _warn_cores(o: Vector2) -> void:
	for i in WARN_AT.size():
		var c := _warn_color(i)
		if c.a <= 0.01:
			continue
		var p: Vector2 = o + WARN_AT[i] - Vector2(1, 1)
		draw_rect(Rect2(p, Vector2(3, 3)), Color(c.r, c.g, c.b, c.a))


## One warning light's colour: off asleep, amber and red
## in turn, then steady green. Reduced motion: amber.
func _warn_color(i: int) -> Color:
	if warn <= 0.0 or warn >= 3.0:
		return Color(0, 0, 0, 0)
	if warn < 2.0:
		if DisplaySettings.reduced_motion:
			return Color(AMBER.r, AMBER.g, AMBER.b, 1.0)
		var ph := fposmod(_clock * ZoomLadder.DOCK_WARN_HZ + 0.5 * float(i), 1.0)
		var on := ph < 0.5
		var c: Color = AMBER if (int(floorf(_clock * ZoomLadder.DOCK_WARN_HZ)) + i) % 2 == 0 else RED
		return Color(c.r, c.g, c.b, 1.0 if on else 0.0)
	return Color(GREEN.r, GREEN.g, GREEN.b, clampf(3.0 - warn, 0.0, 1.0))


## `m` brightened or darkened by `k` (and `a` as its alpha).
static func _lv(m: Color, k: float, a: float = 1.0) -> Color:
	return Color(m.r * k, m.g * k, m.b * k, a)


## The bay's dark picture is its art at 0.45: this much of it shows asleep.
func _off_k() -> float:
	return ZoomLadder.LIGHT_OFF / 0.45


static func _ease(u: float) -> float:
	u = clampf(u, 0.0, 1.0)
	return u * u * (3.0 - 2.0 * u)


## Part of the lamps layer over the unlit plate, at `k` of its light.
func _lit(lamps: Texture2D, r: Rect2, k: float, m: Color) -> void:
	if k <= 0.01:
		return
	var b := ZoomLadder.LIGHT_ON
	draw_texture_rect_region(lamps, Rect2(origin() + r.position, r.size), r, Color(m.r * b, m.g * b, m.b * b, clampf(k, 0.0, 1.0)))


# ------------------------------------------------------------------ the light

## A light's glow, gathered: full at its middle, falling off as the square of the
## distance in four steps, the step edges dithered (`_glow_tex`). Drawn added.
static var _glows := {}


static func _glow_tex(r: int) -> Texture2D:
	if _glows.has(r):
		return _glows[r]
	var n := 2 * r + 1
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var bayer := [0.0, 0.5, 0.75, 0.25]
	for y in n:
		for x in n:
			var d := Vector2(x - r, y - r).length() / (float(r) + 0.5)
			var v := clampf(1.0 - d, 0.0, 1.0)
			v = v * v
			# four steps, the in-between pixels dithered to the step above
			var s := v * 4.0
			var lo := floorf(s)
			if s - lo > bayer[(x % 2) + (y % 2) * 2]:
				lo += 1.0
			img.set_pixel(x, y, Color(1, 1, 1, clampf(lo / 4.0, 0.0, 1.0)))
	var t := ImageTexture.create_from_image(img)
	_glows[r] = t
	return t


func _light(c: CanvasItem, p: Vector2, r: int, col: Color, k: float) -> void:
	k *= ZoomLadder.LIGHT_GLOW
	if k <= 0.01:
		return
	r = int(roundf(float(r) * SPILL))
	var o := origin() + p - Vector2(r, r)
	c.draw_texture(_glow_tex(r), o.round(), Color(col.r, col.g, col.b, clampf(k, 0.0, 1.0)))


func _pulse(period: float, offset: float) -> float:
	var u := fposmod(_clock + offset, period) / period
	return 0.5 - 0.5 * cos(u * TAU)


func _strobe(period: float, offset: float) -> float:
	var u := fposmod(_clock + offset, period) / period
	return clampf(1.0 - u * 9.0, 0.0, 1.0)


## The light round each lamp, at its own power (only what is lit throws light).
func draw_lights(c: CanvasItem) -> void:
	_side_lights(c)


## The inner door's light on its jamb, slice by slice.
func _door_lights(c: CanvasItem, _flick: float) -> void:
	for i in 5:
		var on := lamp_on(power, _door_at(i))
		_light(c, Vector2(234, 212 + i * 26), 3, HEAT[2], (0.18 + 0.05 * _pulse(1.7, float(i) * 0.3)) * on)


func _strip_lights(c: CanvasItem, flick: float) -> void:
	for j in 6:
		var on := lamp_on(power, _door_at(clampi(DOOR_SLICES - 1 - j, 0, DOOR_SLICES - 1)))
		var sk := lerpf(0.2 * flick * on, 0.35, hover_k())
		_light(c, Vector2(STRIP.position.x + 6.0, STRIP.position.y + 9.0 + float(j) * 22.0), 9, HEAT[3], sk)


## A side's light: the entrance, each lamp as it comes on, and the strobes; none behind your ship.
func _side_lights(c: CanvasItem) -> void:
	if not front:
		_bay_lights(c)
		_mouth_word(c)
		return
	_mouth_spill(c)
	var sk := Color(1, 1, 1).lerp(tint, 0.2)
	var flick := 0.92 + 0.08 * sin(_clock * 9.0) * sin(_clock * 3.7)
	_guides(c, GUIDE_LOW_Y + 1.0, GUIDE_LOW_N, 0.35)
	_door_lights(c, flick)
	_strip_lights(c, flick)
	_guides(c, 204.0, GUIDE_TOP.size(), 0.3)
	_warn_lights(c)
	var s := side
	for i in s.extra.size():
		var l: Dictionary = s.extra[i]
		var r: Rect2 = l.rect
		if r.position.x >= s.hull_x0:
			continue
		var on := lamp_on(power, _extra_at(i))
		if on <= 0.0:
			continue
		var at := r.get_center()
		match l.kind:
			&"seam":
				# breathing in a slow wave along the seam, as the Drum's
				var w := 0.5 + 0.5 * sin(_clock * 1.6 - at.x * 0.03 - at.y * 0.02)
				_light(c, at, int(l.radius), HEAT[3] * sk, on * (0.14 + 0.2 * w))
			&"window":
				_light(c, at, int(l.radius), HEAT[3], on * 0.22 * flick)
			&"beacon_lamp":
				_light(c, at, int(l.radius), RED, 0.12 + 0.3 * _pulse(2.4, 0.0))
			&"string":
				# each bulb on its own slow clock
				var tw := 0.5 + 0.5 * sin(_clock * (1.1 + 0.37 * float(i % 5)) + float(i) * 1.7)
				_light(c, at, int(l.radius), l.color, on * (0.25 + 0.3 * tw))
			_:
				_light(c, at, int(l.radius), l.color, on * 0.2)
	for cl: Dictionary in s.code:
		if (cl.at as Vector2).x >= s.hull_x0:
			continue
		if cl.kind == &"strobe":
			_light(c, cl.at, int(cl.radius), cl.color, 0.75 * _strobe(float(cl.period), float(cl.offset)))
		else:
			_light(c, cl.at, int(cl.radius), cl.color, 0.12 + 0.3 * _pulse(float(cl.period), float(cl.offset)))


## The bay's light behind your ship: faint red emergency
## glow asleep, warm pools from the door awake.
func _bay_lights(c: CanvasItem) -> void:
	var d := door_on()
	var e := (1.0 - d) * 0.06
	if e > 0.004:
		for p in [Vector2(125, 214), Vector2(178, 214), Vector2(125, 326), Vector2(178, 326)]:
			_light(c, p, 3, RED, e)
	if d <= 0.01:
		return
	var flick := 0.95 + 0.05 * sin(_clock * 7.0) * sin(_clock * 2.3)
	# (along the floor, outward from the door)
	for j in 6:
		var x := 152.0 - float(j) * 13.0
		_light(c, Vector2(x, 324), 9, HEAT[3], (0.16 - 0.022 * float(j)) * d * flick)
	# (round the door, on the walls either side)
	for p in [Vector2(118, 240), Vector2(185, 240), Vector2(118, 296), Vector2(185, 296)]:
		_light(c, p, 8, HEAT[2], 0.09 * d * flick)


## The warning lights' light, as light.
func _warn_lights(c: CanvasItem) -> void:
	for i in WARN_AT.size():
		var col := _warn_color(i)
		if col.a <= 0.01:
			continue
		_light(c, WARN_AT[i], 6, Color(col.r, col.g, col.b), 0.42 * col.a)


## The guide lights' light along one lip as each comes on; once all are on, a
## run of three lit lamps every sixteen travelling in toward the door.
func _guides(c: CanvasItem, row: float, n: int, base: float) -> void:
	var head := fposmod(_chase / 4.0, 16.0)
	var running := power >= ON_GUIDE + ON_SPREAD + FLICKER
	for i in n:
		var on := lamp_on(power, _guide_at(i, n))
		if on <= 0.0:
			continue
		var run := 0.0
		if running:
			var ph := fposmod(float(i) - head, 16.0)
			run = 1.0 if ph < 1.0 else (0.6 if ph < 2.0 else (0.3 if ph < 3.0 else 0.0))
		var k := (base * 0.6 + run * (0.55 + 0.45 * clampf(dock_k * 2.0, 0.0, 1.0))) * on
		_light(c, Vector2(GUIDE_LOW_X0 + 2.0 + float(i) * 4.0, row), 3 if run >= 0.5 else 2, HEAT[4], k)


# ------------------------------------------------------------------ the hull

## Tiles the side's window of every layer across `r`; the pan uses dark ink, LOCAL's own uses space.
## Why: docs/why/StationFace.md#station-hull-draw
static func draw_hull(c: CanvasItem, r: Rect2, x0: float, row_y: float, mod: Color = Color(1, 1, 1), k: float = HULL_K,
		s: StationSides.SideArt = null, pars: Dictionary = {}, lamp_k: float = 1.0, ink: bool = true) -> void:
	if r.size.x <= 0.0 or r.size.y <= 0.0:
		return
	if s == null:
		s = StationSides.side(&"drum1")
	_draw_side_hull(c, r, x0, row_y, mod, k, s, pars, lamp_k, ink)
static func _draw_side_hull(c: CanvasItem, r: Rect2, x0: float, row_y: float, mod: Color, k: float,
		s: StationSides.SideArt, pars: Dictionary, lamp_k: float, ink: bool) -> void:
	if ink:
		c.draw_rect(r, INK, true)
	var src0 := s.hull_src
	var tw := src0.size.x * k
	var top := roundf(row_y - (ROW - src0.position.y) * k)
	var full := Rect2(r.position.x, top, r.size.x, src0.size.y * k).intersection(r)
	if full.size.x <= 0.0 or full.size.y <= 0.0:
		return
	# every pass: [texture, its shift in plate px, its modulate]
	var passes: Array = [[s.solid, 0.0, mod]]
	for l: Array in s.layers:
		passes.append([l[0], float(pars.get(l[1], 0)), mod])
	if lamp_k > 0.01:
		passes.append([s.lamps, 0.0, Color(mod.r, mod.g, mod.b, clampf(lamp_k, 0.0, 1.0))])
	for p: Array in passes:
		var dx := roundf(float(p[1]) * k)
		var area := Rect2(full.position.x + dx, full.position.y, full.size.x, full.size.y).intersection(r)
		if area.size.x <= 0.0:
			continue
		var i := floori((area.position.x - x0 - dx) / tw)
		while true:
			var tx := roundf(x0 + dx + float(i) * tw)
			if tx >= area.end.x:
				break
			var tile := Rect2(tx, top, tw, src0.size.y * k).intersection(area)
			if tile.size.x > 0.0:
				var src := Rect2(src0.position + (tile.position - Vector2(tx, top)) / k, tile.size / k)
				c.draw_texture_rect_region(p[0], tile, src, p[2])
			i += 1


# ------------------------------------------------------------------ dock by the mouth

## The mouth's hit area kept on the opening, and `hover` eased toward the pointer on it.
func _hover_step(delta: float) -> void:
	if hover_of == null or not is_instance_valid(hover_of):
		return
	var r := mouth()
	if hover_of.position != r.position or hover_of.size != r.size:
		hover_of.position = r.position
		hover_of.size = r.size
	var want := 1.0 if hover_of.lit() else 0.0
	var cue := hover_of.cue if hover_of.live() else 0.0
	if want != hover or cue != _cue:
		hover = move_toward(hover, want, delta / HOVER_S)
		_cue = cue
		queue_redraw()
		if _glow != null:
			_glow.queue_redraw()


## The hover's light now, eased so the fade starts and ends soft; or the tutorial's cue on it.
func hover_k() -> float:
	return maxf(_ease(hover), _cue)


var _cue := 0.0


## The back wall behind the word: the interior's lit picture, or the side's own bay.
func wall_texture() -> Texture2D:
	if not interior.is_empty():
		return interior[1]
	return side.bay_lit if side != null else null


func wall_at() -> Vector2:
	if not interior.is_empty():
		return StationSides.INTERIOR_AT
	return side.bay_at if side != null else Vector2.ZERO


## The word's box on the plate: centred on the mouth, WORD_LIFT above its middle, whole pixels.
static func word_rect() -> Rect2:
	var w := float((WORD.length() * 6 - 1) * WORD_Q)
	var h := float(7 * WORD_Q)
	var c := SLOT.get_center()
	return Rect2(Vector2(roundf(c.x - w * 0.5), roundf(c.y - WORD_LIFT - h * 0.5)), Vector2(w, h))


## THE GRATING, read off the wall's own picture across the word's columns: one entry a row of the
## word's box, the row above it first. 0 a groove, 1 a ridge, 2 a ridge's top row.
## Why: docs/why/StationFace.md#caught-on-the-slats
static func slats(tex: Texture2D, at: Vector2) -> PackedByteArray:
	var wr := word_rect()
	var n := int(wr.size.y) + 1
	var out := PackedByteArray()
	out.resize(n)
	out.fill(1)
	var img: Image = tex.get_image() if tex != null else null
	if img == null or img.is_empty():
		return out
	if img.is_compressed():
		img.decompress()
	var lum := PackedFloat32Array()
	for i in n:
		var y := int(wr.position.y) - 1 + i - int(at.y)
		var sum := 0.0
		var cnt := 0
		for x in range(int(wr.position.x), int(wr.end.x)):
			var tx := x - int(at.x)
			if y >= 0 and tx >= 0 and y < img.get_height() and tx < img.get_width():
				var c := img.get_pixel(tx, y)
				if c.a > 0.0:
					sum += c.get_luminance() * 255.0
					cnt += 1
		lum.append(sum / float(cnt) if cnt > 0 else -1.0)
	var sorted := lum.duplicate()
	sorted.sort()
	var mid := sorted[sorted.size() >> 1]
	var cut := mid - maxf(GROOVE_MIN, GROOVE_DROP * mid)
	for i in n:
		out[i] = 0 if lum[i] >= 0.0 and lum[i] < cut else 1
	for i in range(1, n):
		if out[i] == 1 and out[i - 1] == 0:
			out[i] = 2
	return out


## How many rows apart the grooves start, most often: the grating's period (0 for a flat wall).
static func slat_period(rows: PackedByteArray) -> int:
	var starts: Array[int] = []
	for i in range(1, rows.size()):
		if rows[i] == 0 and rows[i - 1] != 0:
			starts.append(i)
	var count := {}
	for i in range(1, starts.size()):
		var d := starts[i] - starts[i - 1]
		count[d] = int(count.get(d, 0)) + 1
	var best := 0
	for d: int in count:
		if best == 0 or int(count[d]) > int(count[best]):
			best = d
	return best


static var _words := {}
var _word_tex: Texture2D = null


## The lit word for one back wall, baked once: the letters' cells on the wall's ridges only.
static func word_texture(tex: Texture2D, at: Vector2) -> Texture2D:
	var key := "%d:%s" % [tex.get_instance_id() if tex != null else 0, at]
	if _words.has(key):
		return _words[key]
	var rows := slats(tex, at)
	var wr := word_rect()
	var img := Image.create(int(wr.size.x), int(wr.size.y), false, Image.FORMAT_RGBA8)
	for k in WORD.length():
		var g: Array = GLYPHS[WORD[k]]
		for j in 7:
			for i in 5:
				if String(g[j])[i] != "1":
					continue
				for yy in WORD_Q:
					var y := j * WORD_Q + yy
					var kind := rows[y + 1]
					if kind == 0:
						continue
					var col := Color(RIDGE_TOP, RIDGE_TOP_A) if kind == 2 else Color(RIDGE, RIDGE_A)
					for xx in WORD_Q:
						img.set_pixel(k * 6 * WORD_Q + i * WORD_Q + xx, y, col)
	var t := ImageTexture.create_from_image(img)
	_words[key] = t
	return t


static var _spill: Texture2D = null


## The light out of the mouth, baked once at full: three alpha steps on a Bayer 4 x 4, reaching
## SPILL_OUT out of the open side and SPILL_PLATE along the plate; SPILL_IN over the opening.
static func spill_texture() -> Texture2D:
	if _spill != null:
		return _spill
	var box := spill_rect()
	var img := Image.create(int(box.size.x), int(box.size.y), false, Image.FORMAT_RGBA8)
	for y in int(box.size.y):
		for x in int(box.size.x):
			var p := box.position + Vector2(x, y) + Vector2(0.5, 0.5)
			var dx := maxf(maxf(SLOT.position.x - p.x, 0.0), p.x - SLOT.end.x)
			var dy := maxf(maxf(SLOT.position.y - p.y, 0.0), p.y - SLOT.end.y)
			var reach := SPILL_OUT if p.x < SLOT.position.x else SPILL_PLATE
			var v := SPILL_IN if SLOT.has_point(p) else pow(maxf(0.0, 1.0 - Vector2(dx, dy).length() / reach), 2.0)
			if v <= 0.02:
				continue
			var lvl := mini(int(floorf(v * 3.0 + float(BAYER4[(y % 4) * 4 + (x % 4)]) / 16.0)), 3)
			if lvl > 0:
				img.set_pixel(x, y, Color(SPILL_COL, SPILL_A[lvl]))
	_spill = ImageTexture.create_from_image(img)
	return _spill


## Where the spill lies on the plate.
static func spill_rect() -> Rect2:
	var x0 := SLOT.position.x - SPILL_OUT
	var y0 := SLOT.position.y - SPILL_OUT
	return Rect2(x0, y0, SLOT.end.x + SPILL_PLATE - x0, SLOT.end.y + SPILL_OUT - y0)


## Over the plate, your ship and space: the warm light out of the open bay (the front's glow).
func _mouth_spill(c: CanvasItem) -> void:
	var k := hover_k()
	if k <= 0.01 or _spill == null:
		return
	c.draw_texture(_spill, origin() + spill_rect().position, Color(1, 1, 1, k))


## Behind your ship, in the bay: its four lamps up and the word on the grating (the back's glow).
func _mouth_word(c: CanvasItem) -> void:
	var k := hover_k()
	if k <= 0.01:
		return
	for p: Vector2 in BAY_LAMPS:
		_light(c, p, 9, HEAT[4], 0.45 * k)
		c.draw_rect(Rect2(origin() + p - Vector2(1, 1), Vector2(2, 2)), Color(LAMP_CORE, k))
	if _word_tex == null:
		return
	var wr := word_rect()
	var at := origin() + wr.position
	# (LOCAL mirrored: the letters turned back about their own middle so the word reads; the rows
	# are the wall's own, so the slats stay lined up)
	if get_global_transform().x.x < 0.0:
		c.draw_set_transform(Vector2(2.0 * at.x + wr.size.x, 0.0), 0.0, Vector2(-1.0, 1.0))
		c.draw_texture(_word_tex, at, Color(1, 1, 1, k))
		c.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	else:
		c.draw_texture(_word_tex, at, Color(1, 1, 1, k))


class _Glow extends Control:
	var face: StationFace

	func _draw() -> void:
		if face != null:
			face.draw_lights(self)
