class_name ShipRoom
extends AtmosHost

## THE SHIP-SELECT ROOM behind a manufacturer's three stands (Jon, Nov 22-24): `under` is the
## room and its back life, `above` its front life and air (over the hulls, under the banners).
## Why: docs/why/ShipRoom.md#rooms

const W := 960
const H := 540
const DIR := "res://art/sprites/station/shiprooms/%s/"
## The wall's foot row: the floor starts on the next.
const WALL_FOOT := 207
## Each weight's berth (PORT.md): its middle, the stands' old spread, the feet's row,
## and the row a hull's belly sits two below.
const CENTRE := {HullData.Weight.LIGHT: 200, HullData.Weight.MEDIUM: 776, HullData.Weight.HEAVY: 480}
const APART := {HullData.Weight.LIGHT: 84, HullData.Weight.MEDIUM: 108, HullData.Weight.HEAVY: 180}
const FEET := {HullData.Weight.LIGHT: 372, HullData.Weight.MEDIUM: 372, HullData.Weight.HEAVY: 334}
const SEAT := {HullData.Weight.LIGHT: 295, HullData.Weight.MEDIUM: 295, HullData.Weight.HEAVY: 267}
## A tarp's hem row over the stand tops, by weight (PORT.md, Old's tarps).
const HEM := {HullData.Weight.LIGHT: 34, HullData.Weight.MEDIUM: 34, HullData.Weight.HEAVY: 30}
## The least room between two hulls' pixels, and between a hull and the picture's edge.
const GAP := 14
const EDGE := 10

var layout: Dictionary = {}
## This set's berth middles (`berths`), where its hulls would crowd at `CENTRE`.
var centres: Dictionary[int, int] = {}
## Light a launch throws (`ShipLift`): [x, y, rx, ry, k, Color, ...] each, as `YardLife.extra`.
var extra: Array = []
## The stand sets, once the hulls are placed (`placed`).
var sets: Array = []

## The room's air (`RoomAtmos`), or null when it has none.
var atmos: RoomAtmos = null

## How many rooms have been built: once a room change, never a pick (`YardPerfTest`).
static var builds := 0
## Each walker drawn, [look, its left column on the frame, its feet row], kept only while `tracing` (`YardWalkTest`).
static var walk_trace: Array[Array] = []
static var tracing := false

var _mat_room: ShaderMaterial
var _mat_thing: ShaderMaterial
var _mat_hull: ShaderMaterial
var _post_img: Image = null
var _tuck := -1
var _stands: Dictionary[String, Variant] = {}
var _shadows: TextureRect = null


## The room a set is shown in: a locked manufacturer's tarps in the Old hangar, Solari's ships on
## the casting bed, Probate's on its Hook line, and every other open manufacturer's in Korvan's depot.
static func id_for(m: StringName, open: bool) -> StringName:
	if not open:
		return &"old"
	if m == &"solari" or m == &"probate":
		return m
	return &"korvan"


## A berth's middle for the set standing now.
func centre(w: HullData.Weight) -> int:
	return int(centres.get(w, CENTRE[w]))


## Each berth's middle for hulls of these ink widths (by weight): `CENTRE`, unless two hulls would
## come within GAP of each other; then the light and the medium step out, the heavy only if the
## edge stops them. Every room stands every hull at its pixels' own size.
## Why: docs/why/ShipRoom.md#berths-make-room
static func berths(widths: Dictionary) -> Dictionary[int, int]:
	var L := HullData.Weight.LIGHT
	var M := HullData.Weight.MEDIUM
	var Hv := HullData.Weight.HEAVY
	var cl := float(CENTRE[L])
	var cm := float(CENTRE[M])
	var ch := float(CENTRE[Hv])
	var hl := float(widths.get(L, 0)) / 2.0
	var hm := float(widths.get(M, 0)) / 2.0
	var hh := float(widths.get(Hv, 0)) / 2.0
	# the light out to the left, as far as the edge; what is left moves the heavy
	var short := (cl + hl + GAP) - (ch - hh)
	if short > 0.0:
		var room := maxf(0.0, cl - hl - EDGE)
		cl -= minf(short, room)
		ch += maxf(0.0, short - room)
	short = (ch + hh + GAP) - (cm - hm)
	if short > 0.0:
		var room2 := maxf(0.0, W - EDGE - (cm + hm))
		cm += minf(short, room2)
		ch -= maxf(0.0, short - room2)
	return {L: int(round(cl)), M: int(round(cm)), Hv: int(round(ch))}


static func make(room_id: StringName) -> ShipRoom:
	var r: ShipRoom
	match room_id:
		&"solari":
			r = ShipRoomSolari.new()
		&"old":
			r = ShipRoomOld.new()
		&"probate":
			r = ShipRoomProbate.new()
		_:
			r = ShipRoomKorvan.new()
	r.id = room_id
	return r


## Rooms built once and kept for the session, by id and what their build reads (`kept`).
static var _kept := {}
static var _keeper: Keeper = null


## The room `room_id`, built the first time it is asked for and kept for the session: a room is 30 to 200 ms
## of loading and building, paid on a banner's click each time its room changed (Jon, Dec 9: "lags a TON").
## Shown again, it goes on from where it was left. Why: docs/why/ShipRoom.md#kept-for-the-session
static func kept(room_id: StringName) -> ShipRoom:
	var key := "%s|%s|%s" % [room_id, DisplaySettings.graphics_low, RoomAtmosDials.on()]
	var r: ShipRoom = _kept.get(key)
	if r == null:
		r = make(room_id)
		r.build()
		_kept[key] = r
		if _keeper == null:
			_keeper = Keeper.new()
			_keeper.name = "ShipRoomsKept"
			(Engine.get_main_loop() as SceneTree).root.add_child.call_deferred(_keeper)
	return r


## Whether rooms are kept: not once the game is closing (the keeper leaves the tree first).
static func keeping() -> bool:
	return _keeper != null and is_instance_valid(_keeper)


## Whether `room_id` is built and kept.
static func is_kept(room_id: StringName) -> bool:
	return _kept.has("%s|%s|%s" % [room_id, DisplaySettings.graphics_low, RoomAtmosDials.on()])


## Every node a room shows outside its own two layers (its air's twins of the pick light), with them.
## Only live ones: when the game closes, the layers that were on the screen are freed before the keeper asks.
func nodes() -> Array[CanvasItem]:
	var all: Array = [under, above]
	if is_instance_valid(atmos):
		all.append_array([atmos.ghost_lit, atmos.ghost_wake])
	var out: Array[CanvasItem] = []
	for n: Variant in all:
		if is_instance_valid(n):
			out.append(n)
	return out


## Taken off the screen, kept for its next showing: what it lit and stood is let go.
func park() -> void:
	for n in nodes():
		if is_instance_valid(n) and n.get_parent() != null:
			n.get_parent().remove_child(n)
	extra = []
	sets = []
	if atmos != null:
		atmos.pick(null, 0.0)


## Frees the kept rooms not on the screen when the game closes (those on it go with it).
class Keeper extends Node:
	func _exit_tree() -> void:
		for r: ShipRoom in ShipRoom._kept.values():
			for n in r.nodes():
				if is_instance_valid(n) and n.get_parent() == null:
					n.free()
		ShipRoom._kept.clear()
		ShipRoom._keeper = null


static func tex(room_id: StringName, file: String) -> Texture2D:
	var p := (DIR % String(room_id)) + file
	return load(p) as Texture2D if ResourceLoader.exists(p) else null


## Build the layers and the room's own life (`_build`).
func build() -> void:
	builds += 1
	var f := FileAccess.get_file_as_string((DIR % String(id)) + "layout.json")
	var d: Variant = JSON.parse_string(f) if f != "" else null
	layout = d if d is Dictionary else {}
	under = _layer("ShipRoomUnder")
	above = _layer("ShipRoomAbove")
	var post := tex(id, "post.png")
	_post_img = post.get_image() if post != null else null
	if _post_img != null and _post_img.get_format() != Image.FORMAT_RGBA8:
		_post_img.convert(Image.FORMAT_RGBA8)
	_mat_room = _material(0)
	_mat_thing = _material(1)
	_mat_hull = _material(2)
	var pic := ColorRect.new()
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pic.size = Vector2(W, H)
	pic.material = _mat_room
	under.add_child(pic)
	_shadows = TextureRect.new()
	_shadows.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shadows.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var mul := CanvasItemMaterial.new()
	mul.blend_mode = CanvasItemMaterial.BLEND_MODE_MUL
	_shadows.material = mul
	under.add_child(_shadows)
	_build()
	atmos = RoomAtmos.make(self)
	if atmos != null:
		atmos.build()


static func _layer(n: String) -> Control:
	var c := Control.new()
	c.name = n
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.size = Vector2(W, H)
	return c


func _material(mode: int) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/ship_room.gdshader")
	m.set_shader_parameter(&"mode", mode)
	m.set_shader_parameter(&"albedo", tex(id, "albedo.png"))
	m.set_shader_parameter(&"light", tex(id, "light.png"))
	m.set_shader_parameter(&"emissive", tex(id, "emissive.png"))
	m.set_shader_parameter(&"gain", float(layout.get("light_gain", 1.0)))
	m.set_shader_parameter(&"hull_amb", hull_amb())
	return m


## The room's own layers on top of the package's picture (a room class's life).
func _build() -> void:
	pass


## A hull's light where it stands: each hull sets its `rows` (top, foot) itself.
func hull_material() -> Material:
	return _mat_hull


func thing_material() -> Material:
	return _mat_thing


func hull_amb() -> float:
	return 0.6


## The near-black the floor fades into under the band (`YardFront.fall_texture`).
func band_colour() -> Color:
	return Color8(14, 16, 22)


## How far the floor fades into the band at the frame's bottom: 1 all the way (Korvan, Solari, Old).
func fall_top() -> float:
	return 1.0


## The room's ceiling lamps as (x, reach), for a launch's smoke tops (`ShipLift.lamps`).
func ceiling_lamps() -> Array[Vector2]:
	return []


## The row the banners' chains hang from: the room's ceiling, the frame's top where the room shows none (Jon, Dec 8:
## "do not go all the way to the ceiling"). Why: docs/why/YardBanner.md#chains
func banner_top() -> int:
	return 0


## Rows a post's top is tucked up behind the belly: its dark cradle pad, so its lit lip is the first
## thing under the hull (`post_lip`, read off the room's post art by art/tools/room_stands.py).
## Why: docs/why/ShipRoom.md#the-lit-lip-meets-the-hull
func tuck() -> int:
	if _tuck < 0:
		_tuck = int(stands().get("post_lip", 0))
		if _tuck <= 0:
			push_error("ship room %s: no post_lip in stands.json (run art/tools/room_stands.py)" % id)
			_tuck = 3
	return _tuck


## What art/tools/room_stands.py baked off the room's pictures (`stands.json`), read once.
func stands() -> Dictionary[String, Variant]:
	if _stands.is_empty():
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string((DIR % String(id)) + "stands.json"))
		if d is Dictionary:
			_stands.assign(d)
		else:
			_stands["_"] = true
	return _stands


## The tallest post of the room's stand A, every post built from it (`post_rows`).
func post_image() -> Image:
	return _post_img


## The hulls (or tarps) and their posts are placed: the posts' contact shadows go down.
func placed(s: Array) -> void:
	sets = s
	var key := sets_key(s)
	var tex: Texture2D = _kept_shadows.get(key) if key != "" else null
	if tex == null:
		tex = ImageTexture.create_from_image(contact_shadows(s))
		if key != "":
			if _kept_shadows.size() >= 24:
				_kept_shadows.clear()
			_kept_shadows[key] = tex
	_shadows.texture = tex
	_placed()
	for st: Variant in s:
		var v := (st as YardStandSet).view() if st is YardStandSet else null
		if v != null:
			v.set_meta(&"rest_rows", v.get_instance_shader_parameter(&"rows"))
	if atmos != null:
		atmos.placed(s)


## A hull off its posts takes its own grade up with it: the rows its light is graded over (top to foot) move
## `off` from where it stood (its lift and the screen's shake), so no edge of that grade stays in the room for it
## to rise through. Why: docs/why/ShipRoom.md#the-grade-rises-with-the-hull
func hull_moved(s: YardStandSet, off: Vector2) -> void:
	var v := s.view()
	if v == null:
		return
	var o := off.round()
	var r: Variant = v.get_meta(&"rest_rows", null)
	if r is Vector2:
		v.set_instance_shader_parameter(&"rows", (r as Vector2) + Vector2(o.y, o.y))
	_rows_moved(s, o)


## A room whose hull light keeps more than `rows` where the hull stood moves it `off` (whole px) too.
func _rows_moved(_s: YardStandSet, _off: Vector2) -> void:
	pass


## The rows a hull's light is graded over now (top, foot), as its room's shader reads them.
func hull_rows(s: YardStandSet) -> Vector2:
	var v := s.view()
	var r: Variant = v.get_instance_shader_parameter(&"rows") if v != null else null
	return r if r is Vector2 else Vector2(-1, -1)


func _placed() -> void:
	pass


## Sets stood off the screen (`YardFront.warm_step`): their placing worked out and kept, so `placed` with the same
## sets finds it. Why: docs/why/ShipRoom.md#stood-once
func warm(s: Array) -> void:
	var key := sets_key(s)
	if key == "":
		return
	if not _kept_shadows.has(key):
		if _kept_shadows.size() >= 24:
			_kept_shadows.clear()
		_kept_shadows[key] = ImageTexture.create_from_image(contact_shadows(s))
	_warm(s, key)


## A room's own placing for `warm`.
func _warm(_s: Array, _key: String) -> void:
	pass


## The posts' contact shadows by the sets that stood them (`sets_key`), kept for the session.
static var _kept_shadows: Dictionary[String, Texture2D] = {}


## The sets as stood (`YardStandSet.stood`), one key: empty when one is not a hull worked out so (a tarp), whose
## room then works its placing out again. Why: docs/why/ShipRoom.md#stood-once
static func sets_key(s: Array) -> String:
	var keys := PackedStringArray()
	for st: Variant in s:
		var set := st as YardStandSet
		if set == null or set.stood == null:
			return ""
		keys.append("%d:%s" % [set.weight, set.stood.key])
	return "#".join(keys)


func tick(dt: float) -> void:
	t += dt
	for m in [_mat_room, _mat_thing, _mat_hull]:
		(m as ShaderMaterial).set_shader_parameter(&"lamp_k", lamp_k)
	_tick(dt)
	if atmos != null:
		atmos.tick()


func _tick(_dt: float) -> void:
	pass


## A sound that follows something the room draws, 0 to 1 this frame (`HangarCues.Cue.follow`): none here.
func sound_level(_what: StringName) -> float:
	return 1.0


## The 4x4 ordered dither the films stepped light on, at a frame pixel: 0 to 15/16.
static func bayer4(x: int, y: int) -> float:
	const B := [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]
	return float(B[(y & 3) * 4 + (x & 3)]) / 16.0


## Every post's contact shadow (PORT.md, "Contact shadow"), as a multiply over the frame:
## an ellipse round its feet, solid inside, its rim ordered-dithered, never a block.
## Why: docs/why/ShipRoom.md#contact-shadows
static func contact_shadows(s: Array) -> Image:
	var img := Image.create(W, H, false, Image.FORMAT_RGBA8)
	img.fill(Color(1, 1, 1, 1))
	for st: Variant in s:
		var set := st as YardStandSet
		if set == null:
			continue
		for x in set.post_x:
			_contact(img, x - 2, x + set.post_w + 2, set.feet, 6, 0.5)
	return img


static func _contact(img: Image, x0: int, x1: int, feet: int, length: int, dark: float) -> void:
	var cx := (x0 + x1) / 2.0
	var rx := maxf(2.0, (x1 - x0) / 2.0 + 3.0)
	var ry := float(length)
	for dy in range(-1, length + 1):
		var y := feet + dy
		if y < 0 or y >= H:
			continue
		for x in range(maxi(0, int(cx - rx) - 1), mini(W, int(cx + rx) + 2)):
			var r := sqrt(pow((x - cx) / rx, 2.0) + pow((dy + 1) / (ry + 1.0), 2.0))
			var k := clampf(1.0 - r, 0.0, 1.0)
			var on := k > 0.35 or (k > 0.0 and bayer4(x, y) < k / 0.35)
			if not on:
				continue
			var f := 1.0 - dark * clampf(0.45 + k, 0.0, 1.0)
			var c := img.get_pixel(x, y)
			img.set_pixel(x, y, Color(c.r * f, c.g * f, c.b * f, 1.0))
