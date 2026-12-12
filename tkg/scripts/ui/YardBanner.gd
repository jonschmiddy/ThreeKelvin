class_name YardBanner
extends Control

## One manufacturer's banner on the front door's gantry (Jon's W2 v10, Nov 10):
## long cloth on a rod, the name high up, the emblem under it, a forked foot.
## Clicking it picks the manufacturer. The cloth hangs and moves in `YardCloth` (Jon, Nov 24, the banner page:
## "The movement is PERFECT"); this is its click target, at rest, and its picture, with its manufacturer's own
## foot (`YardFeet`, Jon, Dec 9). Why: docs/why/YardBanner.md#cloth

signal pressed

## Wider for the new names, and maybe shorter (Jon, Dec 11: "Let's give everyone a wider banner... it might need
## to be a bit shorter too?"): takes behind `-- banner=A|B|C`, off by default. Why: docs/why/YardBanner.md#takes
const TAKES := {"A": Vector2i(60, 100), "B": Vector2i(60, 88), "C": Vector2i(60, 80)}
## The take hung ("" today's), read once from the command line.
static var take := _take_arg()
static var BW: int = size_of(take).x
## A third longer than the mockup's 76 (Jon, Nov 11: "the banners can be longer"), less a shorter take's.
static var CLOTH: int = size_of(take).y
## How far a shorter take's foot rides up: the head keeps its rows, the feet their shapes.
static var DROP: int = CLOTH - 100
## The click rect's margin either side of the cloth (the rod's overhang).
const MARGIN := 4
const TRUSS_Y := 18
const ROD_Y := 34
## The cloths' three flat bands' first rows, and the ??? cloths as the films hang them.
const HEAD_END := 22
static var MID_END: int = 86 + DROP
## The ??? cloth (Jon, Nov 24): dark grey in the three lighting bands, its marks light grey.
const LOCKED_FIELD := Color8(38, 40, 48)
const LOCKED_INK := Color8(168, 173, 184)
## The name on a light field (Verity's, Calyx's) is dark ink; the emblem keeps the manufacturer's colour.
const DARK_INK := Color8(34, 24, 14)
## Korvan's grey with orange marks and a trim along its foot; Thalpyr's amber with dark marks (Jon, Nov 24):
## head, mid, foot, ink, outline, trim.
const MANUFACTURER_CLOTH := {
	&"korvan": [Color8(126, 132, 142), Color8(106, 112, 122), Color8(86, 90, 98), Color8(224, 136, 46), Color8(20, 22, 26), true],
	&"thalpyr": [Color8(236, 160, 52), Color8(214, 140, 42), Color8(178, 112, 32), Color8(44, 26, 12), Color8(40, 22, 10), false],
}
## The game's emblems (`CardView.draw_emblem`), as rects in mark units, for the cloth's pixels.
const EMBLEM := {
	&"korvan": [[-4.5, -5, 9, 2], [-3.5, -1, 7, 2], [-2.5, 3, 5, 2]],
	&"thalpyr": [[-0.5, -4.5, 1, 9], [-4.5, -0.5, 9, 1], [-1.5, -1.5, 3, 3]],
	&"probate": [[-4.5, -4.5, 9, 2], [-3.5, -2.5, 7, 2], [-2.5, -0.5, 5, 2], [-2.5, 2.5, 1, 2], [-0.5, 2.5, 1, 2], [1.5, 2.5, 1, 2]],
	&"redline": [[-4.5, -1.5, 4, 3], [0.5, -1.5, 4, 3]],
	&"verity": [[-4.5, -2.5, 9, 2], [-4.5, 0.5, 9, 2]],
	&"cygnet": [[-1.5, -0.5, 3, 3], [-4.5, -2.5, 9, 1], [-3.5, -4.5, 7, 1], [-0.5, 2.5, 1, 2]],
	&"calyx": [[-1.5, -4.5, 3, 9], [-4.5, -1.5, 9, 3]],
}

var index: int = 0
var manufacturer: StringName = &""
## Named and marked, or a ??? cloth.
var open: bool = true
## Its foot (`YardFeet`): its manufacturer's, locked or not.
var shape: StringName = YardFeet.TODAY
## The frame x of the rod's left end (the cloth's left edge).
var hall_x: int = 0
var hover: bool = false
## The flat cloth (bands, marks, outline, trim), `BW` x `CLOTH`, before its material (`YardClothTex`).
var cloth: Image = null

## Flat cloths by manufacturer, lock and foot: built once a session, not once a visit.
static var _cloths := {}
## A film's own hall (`ShipRoomShot dress=`): banner index -> [manufacturer, foot], read as the yard hangs them.
static var dress := {}


static func _take_arg() -> String:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("banner="):
			var t := a.get_slice("=", 1).to_upper()
			return t if TAKES.has(t) else ""
	return ""


## The take's cloth, width and rows, from the command line alone: the other classes' statics read this, never
## `BW`, which may not be set yet when they are (YardFeet and YardBanner load each other).
static func take_size() -> Vector2i:
	return size_of(_take_arg())


## A take's cloth, width and rows; "" is today's 48 x 100.
static func size_of(t: String) -> Vector2i:
	return TAKES.get(t, Vector2i(48, 100))


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND


## Build the cloth once for this manufacturer, open or locked; `ships` false names a set under tarps.
func setup(i: int, m: StringName, is_open: bool, x: int, ships: bool = true) -> void:
	index = i
	shape = YardFeet.of(m)
	if dress.has(i):
		m = dress[i][0]
		shape = dress[i][1]
	manufacturer = m
	open = is_open
	hall_x = x
	position = Vector2(x - MARGIN, TRUSS_Y)
	size = Vector2(BW + 2 * MARGIN, ROD_Y - TRUSS_Y + 4 + CLOTH)
	var md: ManufacturerData = DB.manufacturers.get(m)
	tooltip_text = Widgets.tip("%s
%s" % [md.name if open else "????", "\n".join(md.about())]) if md != null else ""
	if not open or not ships:
		tooltip_text += Widgets.tip("

%s" % Unlocks.lock_line(m))
	cloth = flat_cloth(m, open, shape)


## The cloth in code (Jon, Nov 24: "weird artifacts"): three flat bands, the emblem and the name (or the
## ??? marks) in the pixel font, a 1 px outline round the silhouette (its foot included), Korvan's trim.
## Why: docs/why/YardBanner.md#cloth
static func flat_cloth(m: StringName, is_open: bool, shape: StringName = YardFeet.TODAY) -> Image:
	var key := cloth_key(m, is_open, shape)
	if _cloths.has(key):
		return _cloths[key]
	var md: ManufacturerData = DB.manufacturers.get(m)
	var bands := _bands(LOCKED_FIELD)
	var outline := _scaled(LOCKED_FIELD, 0.35)
	var trim := false
	var ink := LOCKED_INK
	var word_ink := LOCKED_INK
	if is_open and md != null:
		var mc: Array = MANUFACTURER_CLOTH.get(m, [])
		if mc.is_empty():
			bands = _bands(md.field)
			outline = _scaled(md.field, 0.2)
			ink = md.colour
			var light := md.field.r8 + md.field.g8 + md.field.b8 > 1.76 * 255.0
			word_ink = DARK_INK if light else md.colour
		else:
			bands.assign([mc[0], mc[1], mc[2]])
			ink = mc[3]
			word_ink = ink
			outline = mc[4]
			trim = mc[5]
	var img := Image.create(BW, CLOTH, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var mk := YardFeet.mask(shape)
	for r in CLOTH:
		var c: Color = bands[0] if r < HEAD_END else (bands[1] if r < MID_END else bands[2])
		for x in BW:
			if mk[r * BW + x] != 0:
				img.set_pixel(x, r, c)
	if is_open and md != null:
		_emblem(img, m, ink)
		YardClothTex.word(img, DB.short_name(md.name).to_upper(), UITheme.FS_SMALL, 7, word_ink)
	else:
		YardClothTex.word(img, "???", UITheme.FS_SMALL, 7, ink)
		YardClothTex.word(img, "???", UITheme.FS_HEAD, 30, ink)
	var edge := _outline(img, outline, mk)
	if trim:
		_trim(img, edge, mk, Color8(int(ink.r8 * 0.9), int(ink.g8 * 0.9), int(ink.b8 * 0.9)))
	_cloths[key] = img
	return img


## A cloth is its manufacturer's (its look: `look_key`) and its foot. Every ??? cloth is the same grey cloth, so
## the ??? cloths of one foot are one cloth.
static func cloth_key(m: StringName, is_open: bool, shape: StringName = YardFeet.TODAY) -> String:
	return "%s/%s" % [look_key(m, is_open), shape]


## Whose damask and accent a cloth wears (`YardClothTex`): its manufacturer's, or the ???'s.
static func look_key(m: StringName, is_open: bool) -> String:
	return String(m) if is_open else "???"


## The game's emblem (`CardView.draw_emblem`), in mark units of two pixels, round row 36.
static func _emblem(img: Image, m: StringName, ink: Color) -> void:
	var rects: Array = EMBLEM.get(m, [[-3.5, -3.5, 7, 7]])
	for e: Array in rects:
		var x0 := int(round(BW / 2.0 + float(e[0]) * 2.0))
		var y0 := int(round(36.0 + float(e[1]) * 2.0))
		for yy in int(float(e[3]) * 2.0):
			for xx in int(float(e[2]) * 2.0):
				var px := x0 + xx
				var py := y0 + yy
				if px >= 0 and px < BW and py >= 0 and py < CLOTH:
					img.set_pixel(px, py, ink)


## Korvan's thin orange line just inside its foot's edge.
static func _trim(img: Image, edge: PackedByteArray, mk: PackedByteArray, col: Color) -> void:
	for x in BW:
		var low := -1
		for r in CLOTH:
			if mk[r * BW + x] != 0:
				low = r
		var rb := low - 1
		if rb > 60 + DROP and edge[rb * BW + x] == 0:
			img.set_pixel(x, rb, col)


## The silhouette's own edge pixels in `col` (not the top, which meets the rod); returns which.
static func _outline(img: Image, col: Color, mk: PackedByteArray) -> PackedByteArray:
	var e := PackedByteArray()
	e.resize(BW * CLOTH)
	for r in range(1, CLOTH):
		for x in BW:
			var t := r * BW + x
			if mk[t] == 0:
				continue
			var inner := r + 1 < CLOTH and mk[t + BW] != 0 and x > 0 and mk[t - 1] != 0 and x < BW - 1 and mk[t + 1] != 0
			if not inner:
				e[r * BW + x] = 1
				img.set_pixel(x, r, col)
	return e


## A field's three lighting bands (the banner page's make_cloths): the head lifted 15 % (at most 22 a
## channel), the body itself, the foot at 82 %.
static func _bands(f: Color) -> Array[Color]:
	var head := Color8(mini(f.r8 + 22, even(f.r8 * 1.15)), mini(f.g8 + 22, even(f.g8 * 1.15)), mini(f.b8 + 22, even(f.b8 * 1.15)))
	var out: Array[Color] = [head, Color8(f.r8, f.g8, f.b8), _scaled(f, 0.82)]
	return out


static func _scaled(c: Color, k: float) -> Color:
	return Color8(clampi(even(c.r8 * k), 0, 255), clampi(even(c.g8 * k), 0, 255), clampi(even(c.b8 * k), 0, 255))


## Rounded half to even, as the page's Python and its Uint8ClampedArray round.
static func even(v: float) -> int:
	var f := floorf(v)
	var d := v - f
	if d > 0.5 or (d == 0.5 and int(f) % 2 != 0):
		return int(f) + 1
	return int(f)


## Only the cloth is the thing, as it hangs at rest: not the chains, the air beside it, or anything
## below its foot, which once picked from the floor (Jon, Nov 11). Its moving picture never moves this.
func _has_point(p: Vector2) -> bool:
	return on_cloth(p, shape)


## Is `p` (in this control) on the cloth at rest, its foot and all?
static func on_cloth(p: Vector2, foot: StringName = YardFeet.TODAY) -> bool:
	var r := int(floorf(p.y)) - (ROD_Y - TRUSS_Y + 4)
	if r < 0 or r >= CLOTH:
		return false
	var x := int(floorf(p.x)) - MARGIN
	return x >= 0 and x < BW and YardFeet.inside(foot, x, r)


func _gui_input(e: InputEvent) -> void:
	var mb := e as InputEventMouseButton
	if mb != null and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		Audio.click()
		pressed.emit()


func _notification(what: int) -> void:
	if what == NOTIFICATION_MOUSE_ENTER:
		# (no hover blip: the cloth's push is its sound, `HangarSound.banner_push`)
		hover = true
	elif what == NOTIFICATION_MOUSE_EXIT:
		hover = false
