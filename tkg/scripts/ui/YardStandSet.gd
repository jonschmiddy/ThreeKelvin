class_name YardStandSet
extends Control

## One berth on the ship-select screen: a hull on two of its room's posts, or a locked
## manufacturer's tarp. The hull (or tarp) is what you click; the posts stand behind it, placed by
## PORT.md's rule (clear of the belly guns, both level, tucked behind the belly).
## Why: docs/why/ShipRoom.md#posts-clear-the-guns

signal pressed
signal hovered(on: bool)

const WEIGHTS := [HullData.Weight.LIGHT, HullData.Weight.MEDIUM, HullData.Weight.HEAVY]
## Each locked manufacturer's own tarp (Jon, Nov 12); one with none of its own wears Pyrath's.
const TARP_DIR := "res://art/sprites/station/yard/tarps/%s_%s.png"
const TARP_WEIGHT := {HullData.Weight.LIGHT: "light", HullData.Weight.MEDIUM: "medium", HullData.Weight.HEAVY: "heavy"}
## The tarps drop one after another, the heavy first, and each hem ripples on its own clock.
const TARP_DELAY := {HullData.Weight.HEAVY: 0.0, HullData.Weight.MEDIUM: 0.18, HullData.Weight.LIGHT: 0.36}
const TARP_SEED := {HullData.Weight.HEAVY: 0.0, HullData.Weight.MEDIUM: 1.4, HullData.Weight.LIGHT: 2.9}
const TARP_LIFT := 12
## A post is 39 wide, centred on its column; a gun's span keeps 3 px either side clear of it.
const POST_HALF := 19
const GUN_MARGIN := 3
## A post seats on the median underside over its column +-8, all 17 present, 12 in from the hull's ends.
const SEAT_REACH := 8
const END_IN := 12
## A hull's underside is its solid hull's: the lowest row of a run at least this many rows tall, so a
## cable hanging under it, or a thin loop, never holds it up off its cradle (Jon, Nov 29).
## Why: docs/why/ShipRoom.md#seated-on-solid-hull
const SOLID := 6
## Where it can, a post stands under flat hull: its 17 columns' undersides within this many rows.
const FLAT := 10
## Where it can, a pair's two seats are within this many rows of each other, so its posts stand about
## level (Jon, Nov 29: "I don't like how uneven the stands are"): the widest the approved Graevor and
## Pyrath sets have, Graevor's light's 15. Why: docs/why/ShipRoom.md#posts-about-level
const LEVEL := 15
## The pair keeps at least this share of the berth's old spread.
const MIN_SPREAD := 0.8
## A post's saddle and cradle: its top rows, kept whole when it is cut or grown.
const POST_HEAD := 41
const SHAFT_ROW := 47
## A post's bolted base (its plate and the housing the column stands in): its bottom rows, the same 18 in all
## three rooms' pictures. LAUNCH lowers the rest `ShipLift.SINK_ROWS` into it. Why: docs/why/ShipRoom.md#posts-sink-into-their-bases
const POST_BASE := 18
## Posts placed by hand, each post's middle in columns from the hull's left end: Orvaken's heavy and medium,
## whose rule pair stood at their ends (Jon, Dec 15). Why: docs/why/ShipRoom.md#posts-by-hand
const BY_HAND := {&"orvaken": {HullData.Weight.HEAVY: [62, 240], HullData.Weight.MEDIUM: [70, 178]}}

var weight: HullData.Weight = HullData.Weight.MEDIUM
var room: ShipRoom
var tarped: bool = false
## The hull (or tarp) box in frame pixels: the click area and what the band ties to.
var thing: Rect2i
## The posts' feet row.
var feet: int = 0
var hover: bool = false

var _view: ShipView = null
## The weapons drawn on the hull (`YardMounts.mount`), or null under a tarp.
var mounts: MountPoints = null
var _tarp: Tarp = null
## The hover's sharp silhouette (`focus_mask`), built once a stand.
var _mask: ImageTexture = null
var _mask_at := Vector2i.ZERO
## Each post's left column, their width and their (level) top row.
var post_x: Array[int] = []
var post_w: int = 39
var post_top: int = 0
## The belly guns' spans (with their margin) the posts keep clear of, in frame columns.
var guns: Array[Vector2i] = []
## A post stands behind a belly gun, seated on the hull over it (no clear level pair: Jon, Dec 1).
var behind_gun := false
## Each post's saddle and column (`_posts`, it sinks) and its base (`_bases`, it never moves, drawn over the column).
var _posts: Array[TextureRect] = []
var _bases: Array[TextureRect] = []
var _post_texs: Array[Texture2D] = []
## What this hull's standing was worked out as (`Stood`), or null for a tarp.
var stood: Stood = null
## Rows the posts' columns have sunk into their bases (`ShipLift`, as the hull lifts off).
var retract: int = 0:
	set(v):
		retract = v
		_sink_posts()
## Off its posts (`ShipLift`).
var lifted := false


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND


## Stand `hull` with its launch `kit` here, or the weight's tarp when `hull` is null.
func setup(r: ShipRoom, w: HullData.Weight, hull: HullData, kit: Array[ModuleData], manufacturer: StringName) -> void:
	room = r
	weight = w
	tarped = hull == null
	for c in get_children():
		remove_child(c)
		c.queue_free()
	_view = null
	_tarp = null
	_mask = null
	mounts = null
	stood = null
	_posts.clear()
	_bases.clear()
	_post_texs.clear()
	post_x.clear()
	retract = 0
	lifted = false
	position = Vector2.ZERO
	size = Vector2.ZERO
	feet = int(ShipRoom.FEET[w])
	# a locked manufacturer's tarps are not ships: the arrow over them, and no hover or click (Jon, Nov 24)
	# Why: docs/why/ChassisSelect.md#tarps-are-not-ships
	mouse_default_cursor_shape = Control.CURSOR_ARROW if tarped else Control.CURSOR_POINTING_HAND
	if hull != null:
		_stand_hull(hull, kit)
	else:
		_stand_tarp(manufacturer)


func _stand_hull(hull: HullData, kit: Array[ModuleData]) -> void:
	var v := ShipView.new()
	# a hull on stands: no idle flame, no running lights
	v._engines_off = true
	v.setup_preview(hull, 0, 1)
	var body := v.canvas()
	var b := belly_of(body)
	# the belly's median row two under the seat, the body's middle on the berth's (PORT.md, "Hulls")
	var at := Vector2i(room.centre(weight) - b.y, int(ShipRoom.SEAT[weight]) + 2 - b.x)
	var ink := body.get_used_rect()
	thing = Rect2i(at + ink.position, ink.size)
	_frame_to(at, Vector2i(body.get_width(), body.get_height()))
	v.position = Vector2(at) - position
	v.size = Vector2(body.get_width(), body.get_height())
	v.material = room.hull_material()
	v.set_instance_shader_parameter(&"rows", Vector2(thing.position.y, thing.end.y - 1))
	_view = v
	add_child(v)
	mounts = YardMounts.mount(v, hull, kit)
	var pics: Array = mounts.gun_pictures_canvas() if mounts != null else []
	var key := _stood_key(body, at, pics)
	stood = _stood.get(key)
	if stood != null:
		guns.assign(stood.guns)
		behind_gun = stood.behind_gun
		post_x.assign(stood.post_x)
		post_top = stood.post_top
		_stand_posts(stood.posts)
	else:
		var under := undersides(body, at.x, at.y, SOLID)
		guns = belly_guns(body, at, under, pics)
		var hand: Array[int] = []
		for c: int in (BY_HAND.get(hull.manufacturer, {}) as Dictionary).get(weight, []):
			hand.append(thing.position.x + c)
		_place_posts(under, room.tuck(), _hull_with_guns(body, at, pics), hand)
		stood = Stood.new()
		stood.key = key
		stood.guns.assign(guns)
		stood.behind_gun = behind_gun
		stood.post_x.assign(post_x)
		stood.post_top = post_top
		stood.posts.assign(_post_texs)
		if _stood.size() >= STOOD_MOST:
			_stood.clear()
		_stood[key] = stood
	v.move_to_front()


## What standing a hull works out (its belly guns, its posts' places and pictures, the shadow it casts), kept for the
## session by its room, berth and pixels: a grade chip stood the same three hulls again on every click (Jon, Dec 10).
## Why: docs/why/ShipRoom.md#stood-once
class Stood:
	var key := ""
	var guns: Array[Vector2i] = []
	var behind_gun := false
	var post_x: Array[int] = []
	var post_top := 0
	var posts: Array[Texture2D] = []
	## The set's picture for the room's air (`caster_image`), made the first time it is asked for.
	var caster: Image = null


const STOOD_MOST := 96
static var _stood: Dictionary[String, Stood] = {}


## Everything standing reads: the room and its berth, the hull's pixels and where its guns hang.
func _stood_key(body: Image, at: Vector2i, pics: Array) -> String:
	var g := PackedStringArray()
	for p: Array in pics:
		var img: Image = p[1]
		g.append("%s:%d" % [p[0], hash(img.get_data()) if img != null else 0])
	return "%s|%d|%d|%s|%d|%d|%s" % [room.id, weight, room.tuck(), at, body.get_width(), hash(body.get_data()), ",".join(g)]


## Where a hull meets its posts: (the median lowest row over its middle half, its columns' middle).
static func belly_of(img: Image) -> Vector2i:
	var r := img.get_used_rect()
	var x0 := r.position.x
	var x1 := r.end.x - 1
	var low: Array[int] = []
	for c in range(x0 + (x1 - x0) / 4, x1 - (x1 - x0) / 4):
		for y in range(r.end.y - 1, r.position.y - 1, -1):
			if img.get_pixel(c, y).a8 > 0:
				low.append(y)
				break
	if low.is_empty():
		return Vector2i(r.end.y - 1, (x0 + x1) / 2)
	low.sort()
	var n := low.size()
	var med := low[n / 2] if n % 2 == 1 else int(floorf((low[n / 2 - 1] + low[n / 2]) / 2.0))
	return Vector2i(med, (x0 + x1) / 2)


## Per frame column, the lowest opaque row of `img` with its top left at (`x`, `top`); -1 where none.
## With `solid` over 1, the lowest row of an opaque run at least that tall (a hull's solid underside).
static func undersides(img: Image, x: int, top: int, solid: int = 1) -> PackedInt32Array:
	var out := PackedInt32Array()
	out.resize(ShipRoom.W)
	out.fill(-1)
	for c in img.get_width():
		var X := x + c
		if X < 0 or X >= ShipRoom.W:
			continue
		var run := 0
		var end := -1
		for y in range(img.get_height() - 1, -1, -1):
			if img.get_pixel(c, y).a8 > 0:
				if run == 0:
					end = y
				run += 1
				if run >= solid:
					out[X] = top + end
					break
			else:
				run = 0
	return out


## How far the undersides over a post's 17 columns spread, or a big number where one is missing.
static func roughness(under: PackedInt32Array, c: int) -> int:
	var lo := 1 << 20
	var hi := -1
	for x in range(c - SEAT_REACH, c + SEAT_REACH + 1):
		if x < 0 or x >= under.size() or under[x] < 0:
			return 1 << 20
		lo = mini(lo, under[x])
		hi = maxi(hi, under[x])
	return hi - lo


## The guns' pixels that hang below the body's median underside less 6 rows, each run of
## four columns or more with a 3 px margin, in frame columns.
## Why: docs/why/ShipRoom.md#posts-clear-the-guns
static func belly_guns(body: Image, at: Vector2i, under: PackedInt32Array, pics: Array) -> Array[Vector2i]:
	var vals: Array[int] = []
	for v in under:
		if v >= 0:
			vals.append(v - at.y)
	vals.sort()
	var mid := vals[vals.size() / 2] if not vals.is_empty() else body.get_height()
	var low := PackedByteArray()
	low.resize(body.get_width())
	for p: Array in pics:
		_mark_low(body, p[0], p[1], mid - 6, low)
	var spans: Array[Vector2i] = []
	var start := -1
	for x in body.get_width() + 1:
		var on := x < body.get_width() and low[x] == 1
		if on and start < 0:
			start = x
		elif not on and start >= 0:
			if x - 1 - start >= 3:
				spans.append(Vector2i(at.x + start - GUN_MARGIN, at.x + x - 1 + GUN_MARGIN))
			start = -1
	return spans


## The columns where gun `img` (drawn in canvas rect `r`) has a pixel off the body from row `from` down.
static func _mark_low(body: Image, r: Rect2, img: Image, from: int, low: PackedByteArray) -> void:
	if img == null or r.size.x <= 0.0 or r.size.y <= 0.0:
		return
	var sx := float(img.get_width()) / r.size.x
	var sy := float(img.get_height()) / r.size.y
	for y in range(maxi(int(r.position.y), from), int(r.end.y)):
		for x in range(int(r.position.x), int(r.end.x)):
			if x < 0 or x >= body.get_width() or low[x] == 1:
				continue
			var gx := int((x - r.position.x) * sx)
			var gy := int((y - r.position.y) * sy)
			if gx < 0 or gy < 0 or gx >= img.get_width() or gy >= img.get_height() or img.get_pixel(gx, gy).a8 == 0:
				continue
			if y >= 0 and y < body.get_height() and body.get_pixel(x, y).a8 > 0:
				continue
			low[x] = 1


## The hull with its guns' pixels on it, for the posts' contact line.
static func _hull_with_guns(body: Image, at: Vector2i, pics: Array) -> Image:
	var m := body.duplicate() as Image
	if m.get_format() != Image.FORMAT_RGBA8:
		m.convert(Image.FORMAT_RGBA8)
	for p: Array in pics:
		var r: Rect2 = p[0]
		var img: Image = p[1]
		if img == null:
			continue
		var g := img.duplicate() as Image
		g.convert(Image.FORMAT_RGBA8)
		if Vector2i(r.size) != g.get_size() and r.size.x >= 1.0 and r.size.y >= 1.0:
			g.resize(int(r.size.x), int(r.size.y), Image.INTERPOLATE_NEAREST)
		m.blend_rect(g, Rect2i(Vector2i.ZERO, g.get_size()), Vector2i(r.position))
	m.set_meta(&"at", at)
	m.set_meta(&"body", body)
	return m


## The two posts by the rule: the clear pair nearest the berth's old posts, both level. Where no
## level pair clears the belly guns, a post may stand behind one, seated on the hull's own underside
## (Jon, Dec 1: "the guns hang down"). Why: docs/why/ShipRoom.md#posts-clear-the-guns
func _place_posts(under: PackedInt32Array, tuck: int, over: Image, hand: Array[int] = []) -> void:
	# (by hand where both seat on the hull; a post may stand behind a gun)
	if hand.size() == 2 and seat_at(under, hand[0]) >= 0 and seat_at(under, hand[1]) >= 0:
		behind_gun = not (_clear(hand[0]) and _clear(hand[1]))
		post_top = mini(seat_at(under, hand[0]), seat_at(under, hand[1])) - tuck
		post_x.assign([hand[0] - POST_HALF, hand[1] - POST_HALF])
		_build_posts(over)
		return
	var c0 := room.centre(weight)
	var half := int(ShipRoom.APART[weight]) / 2
	var old := [c0 - half, c0 + half]
	var x0 := -1
	var x1 := -1
	for x in ShipRoom.W:
		if under[x] >= 0:
			x1 = x
			if x0 < 0:
				x0 = x
	# each column's seat worked out once, not once a pair (a click spent 40 ms a tarp on it)
	var seats := PackedInt32Array()
	seats.resize(under.size())
	seats.fill(-1)
	for c in range(maxi(0, x0 + END_IN), mini(under.size(), x1 - END_IN + 1)):
		seats[c] = seat_at(under, c)
	var clear := _candidates(under, seats, x0, x1, old, true)
	behind_gun = false
	var best := _best_pair(clear, seats, old, true)
	if best[0] < 0:
		best = _best_pair(_candidates(under, seats, x0, x1, old, false), seats, old, true)
		behind_gun = best[0] >= 0
	if best[0] < 0:
		best = _best_pair(clear, seats, old, false)
	if best[0] < 0:
		# no pair at all: say which hull and span, and stand it at the old spots
		push_error("ship room: no pair of posts clears the %s's belly guns %s" % [HullData.weight_name(weight), guns])
		best = PackedInt32Array([0, int(old[0]), int(old[1])])
	post_top = mini(seat_at(under, best[1]), seat_at(under, best[2])) - tuck
	post_x.assign([int(best[1]) - POST_HALF, int(best[2]) - POST_HALF])
	_build_posts(over)


## The columns a post may stand on: solid hull 12 in from its ends, clear of the belly guns unless
## `clear` is off; the flat ones where they can hold a pair.
func _candidates(under: PackedInt32Array, seats: PackedInt32Array, x0: int, x1: int, old: Array, clear: bool) -> Array[int]:
	var cands: Array[int] = []
	var flat: Array[int] = []
	for c in range(x0 + END_IN, x1 - END_IN + 1):
		if (not clear or _clear(c)) and seats[c] >= 0:
			cands.append(c)
			if roughness(under, c) <= FLAT:
				flat.append(c)
	# flat hull where it can hold the pair, and any solid hull where it cannot
	if FLAT > 0 and _pair(flat, old):
		return flat
	return cands


## [cost, a, b]: the pair of `cands` far enough apart nearest the old posts, both seats within LEVEL
## rows when `level`; cost -1 when there is none. `seats` is `seat_at` by column.
func _best_pair(cands: Array[int], seats: PackedInt32Array, old: Array, level: bool) -> PackedInt32Array:
	var need := maxf(2.0 * POST_HALF + 4.0, MIN_SPREAD * float(old[1] - old[0]))
	var o0: int = old[0]
	var o1: int = old[1]
	var best := PackedInt32Array([-1, -1, -1])
	var bc := -1
	var n := cands.size()
	for i in n:
		var a := cands[i]
		var sa := seats[a]
		var ca := absi(a - o0)
		for j in n:
			var b := cands[j]
			if float(b - a) < need:
				continue
			if level and absi(sa - seats[b]) > LEVEL:
				continue
			var cost := ca + absi(b - o1)
			if bc < 0 or cost < bc:
				bc = cost
				best = PackedInt32Array([cost, a, b])
	return best


## Whether any two of `cands` make a pair far enough apart.
func _pair(cands: Array[int], old: Array) -> bool:
	var need := maxf(2.0 * POST_HALF + 4.0, MIN_SPREAD * float(old[1] - old[0]))
	return not cands.is_empty() and float(cands.max() - cands.min()) >= need


func _clear(c: int) -> bool:
	for g in guns:
		if not (c + POST_HALF < g.x or c - POST_HALF > g.y):
			return false
	return true


## The median underside over a post's column +-8, or -1 unless all 17 columns have one.
static func seat_at(under: PackedInt32Array, c: int) -> int:
	var v: Array[int] = []
	for x in range(c - SEAT_REACH, c + SEAT_REACH + 1):
		if x >= 0 and x < under.size() and under[x] >= 0:
			v.append(under[x])
	if v.size() < 2 * SEAT_REACH + 1:
		return -1
	v.sort()
	return v[v.size() / 2]


## A post `h` rows tall from the room's tallest: its head kept, the shaft cut or repeated.
static func post_rows(src: Image, h: int) -> Image:
	var w := src.get_width()
	var out := Image.create(w, maxi(1, h), false, Image.FORMAT_RGBA8)
	var rest := src.get_height() - POST_HEAD
	var need := h - POST_HEAD
	out.blit_rect(src, Rect2i(0, 0, w, mini(POST_HEAD, h)), Vector2i.ZERO)
	if need <= 0:
		return out
	if need <= rest:
		out.blit_rect(src, Rect2i(0, src.get_height() - need, w, need), Vector2i(0, POST_HEAD))
		return out
	var grow := need - rest
	for k in grow:
		out.blit_rect(src, Rect2i(0, SHAFT_ROW, w, 1), Vector2i(0, POST_HEAD + k))
	out.blit_rect(src, Rect2i(0, POST_HEAD, w, rest), Vector2i(0, POST_HEAD + grow))
	return out


## The posts behind the hull: never a pixel over it, and a 1 px dark line where they meet
## its underside (with its guns), x0.45 (Jon, Nov 22: "Why are the clamps over the ship?").
## Each is two pieces: its saddle and column, and its bolted base over them, which never moves.
func _build_posts(over: Image) -> void:
	var src := room.post_image()
	if src == null:
		return
	var at: Vector2i = over.get_meta(&"at", Vector2i.ZERO) if over != null else Vector2i.ZERO
	var texs: Array[Texture2D] = []
	for px in post_x:
		var img := post_rows(src, feet - post_top)
		if over != null:
			_contact_line(img, over, at, px)
		texs.append(ImageTexture.create_from_image(img))
	_stand_posts(texs)


## The posts' pictures (one a post, in `post_x`'s order) stood at `post_x`, each as its column and its base.
func _stand_posts(texs: Array[Texture2D]) -> void:
	var src := room.post_image()
	if src == null:
		return
	post_w = src.get_width()
	_post_texs.assign(texs)
	var h0 := feet - post_top
	for tex in texs:
		_posts.append(_post_piece(tex, Rect2(0, 0, post_w, h0 - POST_BASE)))
		_bases.append(_post_piece(tex, Rect2(0, h0 - POST_BASE, post_w, POST_BASE)))
	_frame_to(Vector2i(post_x.min(), post_top), Vector2i(post_x.max() + post_w - post_x.min(), h0))
	pin_posts()


## One piece of a post: `rows` of its picture, drawn at their own size and nothing more.
## Why: docs/why/ShipRoom.md#posts-sink-into-their-bases
func _post_piece(tex: Texture2D, rows: Rect2) -> TextureRect:
	var piece := AtlasTexture.new()
	piece.atlas = tex
	piece.region = rows
	var tr := TextureRect.new()
	tr.texture = piece
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tr.stretch_mode = TextureRect.STRETCH_KEEP
	tr.clip_contents = true
	tr.material = room.thing_material()
	add_child(tr)
	return tr


## The post's pixels in the first row under the hull (with its kit), column by column, x0.45.
func _contact_line(img: Image, over: Image, at: Vector2i, px: int) -> void:
	var body: Image = over.get_meta(&"body", null)
	for c in img.get_width():
		var ox := px + c - at.x
		if ox < 0 or ox >= over.get_width():
			continue
		var last := _lowest(over, ox)
		# (where a gun hangs below the hull it covers the post: no contact line under the gun)
		if body != null and last != _lowest(body, ox):
			continue
		var r := at.y + last + 1 - post_top
		if last >= 0 and r >= 0 and r < img.get_height():
			var p := img.get_pixel(c, r)
			if p.a8 > 0:
				img.set_pixel(c, r, Color(p.r * 0.45, p.g * 0.45, p.b * 0.45, p.a))


## The lowest opaque row of column `x`, or -1.
static func _lowest(img: Image, x: int) -> int:
	for y in range(img.get_height() - 1, -1, -1):
		if img.get_pixel(x, y).a8 > 0:
			return y
	return -1


## Rows sunk: each column drawn lower and cut where it meets its base.
func _sink_posts() -> void:
	pin_posts()


## The posts where they stand in the frame, however the berth has moved (a launch flies it): each base on its
## feet, and over it each column `retract` rows lower, drawing only its rows above the base's top
## (`YardStands.sunk_post`, as the deck's stands). Why: docs/why/ShipRoom.md#posts-sink-into-their-bases
func pin_posts() -> void:
	var cut := YardStands.sunk_post(post_w, feet - post_top, POST_BASE, retract)
	var h := int(cut[1].size.y)
	for i in mini(_posts.size(), post_x.size()):
		var at := Vector2(post_x[i], post_top) - position
		var tr := _posts[i]
		if is_instance_valid(tr):
			tr.position = at + cut[1].position
			tr.size = cut[1].size
			(tr.texture as AtlasTexture).region = Rect2(cut[0].position, Vector2(post_w, maxi(1, h)))
			tr.visible = h > 0
		var base := _bases[i]
		if is_instance_valid(base):
			base.position = at + cut[3].position
			base.size = cut[3].size


## Grow the control to cover a frame rect, keeping every child where it stands in the frame.
func _frame_to(at: Vector2i, sz: Vector2i) -> void:
	var r := Rect2(position, size) if size != Vector2.ZERO else Rect2(Vector2(at), Vector2.ZERO)
	var n := r.merge(Rect2(Vector2(at), Vector2(sz)))
	var d := n.position - position
	for c in get_children():
		(c as Control).position -= d
	position = n.position
	size = n.size


func _stand_tarp(manufacturer: StringName) -> void:
	_tarp = Tarp.new()
	_tarp.file = tarp_file(manufacturer, weight)
	_tarp.setup(TarpMark.texture(_tarp.file), float(TARP_DELAY[weight]), float(TARP_SEED[weight]))
	var bb := _tarp.image.get_used_rect() if _tarp.image != null else Rect2i()
	var at := tarp_at(_tarp.image, weight)
	thing = Rect2i(at, Vector2i(_tarp.tex_w, _tarp.tex_h))
	_frame_to(Vector2i(at.x - 4, at.y - TARP_LIFT), Vector2i(_tarp.tex_w + 8, _tarp.tex_h + TARP_LIFT + 12))
	_tarp.material = room.hull_material()
	_tarp.set_instance_shader_parameter(&"rows", Vector2(at.y + bb.position.y, at.y + bb.end.y - 1))
	add_child(_tarp)
	guns.clear()
	if _tarp.image != null:
		_place_posts(tarps_under(weight), room.tuck(), null)
	_tarp.position = Vector2(at.x - 4, at.y - TARP_LIFT) - position
	_tarp.move_to_front()


## Where a tarp of this weight hangs on the frame: its art's middle on the berth, its hem over the stand tops
## (PORT.md: hem 34/34/30).
static func tarp_at(img: Image, w: HullData.Weight) -> Vector2i:
	var bb := img.get_used_rect() if img != null else Rect2i()
	return Vector2i(int(ShipRoom.CENTRE[w]) - (bb.position.x + bb.end.x) / 2,
		int(ShipRoom.SEAT[w]) + int(ShipRoom.HEM[w]) - bb.end.y)


## Every manufacturer's tarp of a weight stands on one pair of posts, so switching locked manufacturers moves
## no stand (Jon, Dec 10: "The ships under the tarps are exactly the same, so the stands should be exactly the
## same"): the posts go on the tarps' shared underside, a column only where every tarp has cloth, at the
## highest hem there, so each tarp's cloth reaches its posts' tops. Worked out once a session.
## Why: docs/why/ShipRoom.md#tarps-share-their-posts
static var _tarps_under: Dictionary[int, PackedInt32Array] = {}


static func tarps_under(w: HullData.Weight) -> PackedInt32Array:
	if _tarps_under.has(w):
		return _tarps_under[w]
	var shared := PackedInt32Array()
	var files: Array[String] = []
	for m: StringName in DB.STARTABLE:
		var f := tarp_file(m, w)
		if not f in files:
			files.append(f)
	for f in files:
		var t := TarpMark.texture(f)
		var img := t.get_image() if t != null else null
		if img == null:
			continue
		var at := tarp_at(img, w)
		var under := undersides(img, at.x, at.y)
		if shared.is_empty():
			shared = under
			continue
		for x in shared.size():
			shared[x] = -1 if shared[x] < 0 or under[x] < 0 else mini(shared[x], under[x])
	_tarps_under[w] = shared
	return shared


## The manufacturer's tarp for this weight (one with none of its own wears Pyrath's).
static func tarp_file(manufacturer: StringName, w: HullData.Weight) -> String:
	var f := TARP_DIR % [String(manufacturer), String(TARP_WEIGHT[w])]
	return f if ResourceLoader.exists(f) else TARP_DIR % ["pyrath", String(TARP_WEIGHT[w])]


## Where the band's words tie to this berth: the hull's middle at its posts' feet.
func tie_point() -> Vector2:
	return Vector2(thing.position.x + thing.size.x / 2, feet - 2)


## Only the hull's or the tarp's own pixels are the thing: the posts, the air and
## the box's empty corners are "away", where a click clears the pick (Jon, Nov 11).
func _has_point(p: Vector2) -> bool:
	return on_ink(p + position)


## Is the frame point `at` on the hull's (or the settled tarp's) opaque pixels?
func on_ink(at: Vector2) -> bool:
	if not thing.has_point(Vector2i(at)):
		return false
	var img: Image = null
	var corner := Vector2.ZERO
	if _view != null:
		img = _view.canvas()
		corner = position + _view.position
	elif _tarp != null:
		img = _tarp.image
		corner = Vector2(thing.position)
	if img == null:
		return true
	var q := Vector2i((at - corner).floor())
	if q.x < 0 or q.y < 0 or q.x >= img.get_width() or q.y >= img.get_height():
		return false
	return img.get_pixel(q.x, q.y).a8 >= 128


## A click on a hull picks it; one on a tarp is taken and does nothing (not even the click away).
func _gui_input(e: InputEvent) -> void:
	var mb := e as InputEventMouseButton
	if mb != null and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		if tarped:
			return
		Audio.click()
		pressed.emit()


## A tarp never hovers; leaving always clears, so a hover held over a set that became tarps ends.
func _notification(what: int) -> void:
	if what == NOTIFICATION_MOUSE_ENTER and not tarped:
		hover = true
		Audio.hover()
		hovered.emit(true)
	elif what == NOTIFICATION_MOUSE_EXIT and hover:
		hover = false
		hovered.emit(false)


## The hull's view on its posts, or null for a tarp (the room's air wakes its lights).
func view() -> ShipView:
	return _view


## What the hover keeps sharp: the hull with its guns (alpha), or the settled tarp, laid over `focus_rect`; the
## room drawn there stays as it is, the crew in front of it included (`YardFront._keep_sharp`).
func focus_mask() -> ImageTexture:
	if _mask == null:
		var img: Image = null
		_mask_at = Vector2i.ZERO
		if _view != null:
			img = _hull_and_guns()
		elif _tarp != null and _tarp.image != null:
			img = _tarp.image
		if img != null:
			_mask = ImageTexture.create_from_image(img)
	return _mask


## Where `focus_mask` lies on the frame now (a launch flies the hull).
func focus_rect() -> Rect2:
	if focus_mask() == null:
		return Rect2()
	var at := position + _view.position if _view != null else Vector2(thing.position)
	return Rect2(at + Vector2(_mask_at), Vector2(_mask.get_width(), _mask.get_height()))


## The hull's canvas and every gun picture on it, guns hanging past the canvas included (Orvaken's light's belly
## gun does); its corner from the canvas's in `_mask_at`.
func _hull_and_guns() -> Image:
	var body := _view.canvas()
	var pics: Array = mounts.gun_pictures_canvas() if mounts != null else []
	var box := Rect2i(Vector2i.ZERO, body.get_size())
	for p: Array in pics:
		var r: Rect2 = p[0]
		if p[1] != null and r.size.x >= 1.0 and r.size.y >= 1.0:
			box = box.merge(Rect2i(Vector2i(r.position.floor()), Vector2i(r.size.ceil())))
	var img := Image.create(box.size.x, box.size.y, false, Image.FORMAT_RGBA8)
	var b := body.duplicate() as Image
	b.convert(Image.FORMAT_RGBA8)
	img.blend_rect(b, Rect2i(Vector2i.ZERO, b.get_size()), -box.position)
	for p: Array in pics:
		var r: Rect2 = p[0]
		if p[1] == null or r.size.x < 1.0 or r.size.y < 1.0:
			continue
		var g := (p[1] as Image).duplicate() as Image
		g.convert(Image.FORMAT_RGBA8)
		if Vector2i(r.size) != g.get_size():
			g.resize(int(r.size.x), int(r.size.y), Image.INTERPOLATE_NEAREST)
		img.blend_rect(g, Rect2i(Vector2i.ZERO, g.get_size()), Vector2i(r.position) - box.position)
	_mask_at = box.position
	return img


## The set as it stands, its hull (with its guns) or its settled tarp and its posts, as one picture the
## size of the set (alpha is what is there): the room's air takes its shadows from it (`RoomAtmos`).
func caster_image() -> Image:
	if stood != null and stood.caster != null:
		return stood.caster
	var img := Image.create(maxi(1, int(size.x)), maxi(1, int(size.y)), false, Image.FORMAT_RGBA8)
	if _view != null:
		var pics: Array = mounts.gun_pictures_canvas() if mounts != null else []
		var hull := _hull_with_guns(_view.canvas(), Vector2i.ZERO, pics)
		img.blend_rect(hull, Rect2i(Vector2i.ZERO, hull.get_size()), Vector2i(_view.position))
	elif _tarp != null and _tarp.image != null:
		img.blend_rect(_tarp.image, Rect2i(Vector2i.ZERO, _tarp.image.get_size()),
			Vector2i(_tarp.position) + Vector2i(4, TARP_LIFT))
	_cast_posts(img, position)
	if stood != null:
		stood.caster = img
	return img


## The posts alone, the set's picture as if its corner stood at `corner`: what it casts once a launch has lifted
## the hull off them (`RoomAtmos.launched`).
func posts_caster_image(corner: Vector2) -> Image:
	var img := Image.create(maxi(1, int(size.x)), maxi(1, int(size.y)), false, Image.FORMAT_RGBA8)
	_cast_posts(img, corner)
	return img


func _cast_posts(img: Image, corner: Vector2) -> void:
	var src := room.post_image() if room != null else null
	if src != null and feet > post_top:
		var post := post_rows(src, feet - post_top)
		if post.get_format() != Image.FORMAT_RGBA8:
			post.convert(Image.FORMAT_RGBA8)
		for px in post_x:
			img.blend_rect(post, Rect2i(Vector2i.ZERO, post.get_size()), Vector2i(px, post_top) - Vector2i(corner))


## Each post's pieces as they are drawn now (a column sunk by a launch, its base), as (texture, frame rect):
## what a room's brushed deck mirrors.
func post_pieces() -> Array[Array]:
	var out: Array[Array] = []
	for tr: TextureRect in _posts + _bases:
		if is_instance_valid(tr) and tr.visible:
			out.append([tr.texture, Rect2(position + tr.position, tr.size)])
	return out


## Start the tarps falling now (a locked set just came in).
func drop_tarp() -> void:
	if _tarp != null:
		_tarp.drop()


## THE TARP: the art posed row by row in whole pixels. It falls from twelve
## rows up, lands, sags, springs back and settles; at rest, every few seconds,
## the hall's air ripples the loose hem sideways while the body never moves.
## A room may give it wind instead (`set_wind`): its material moves the cloth.
class Tarp extends Control:
	## A wind texture's margin round the art, each side and below.
	const WIND_PAD := 6
	## The wind eases in over this long once the tarp has settled.
	const WIND_IN := 0.6
	var texture: Texture2D
	## The art's file (the texture may be a stencilled copy, `TarpMark`, with no path of its own).
	var file := ""
	var image: Image
	var tex_w: int = 0
	var tex_h: int = 0
	var delay: float = 0.0
	var seed_s: float = 0.0
	## The room's wind texture (the art padded by WIND_PAD, its hold field under it), or null.
	var wind: Texture2D = null
	var _u: float = -1.0
	var _dropping: bool = false
	var _last_key := ""

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	func setup(t: Texture2D, d: float, s: float) -> void:
		texture = t
		delay = d
		seed_s = s
		image = t.get_image() if t != null else null
		if image != null and image.get_format() != Image.FORMAT_RGBA8:
			image.convert(Image.FORMAT_RGBA8)
		tex_w = t.get_width() if t != null else 0
		tex_h = t.get_height() if t != null else 0
		size = Vector2(tex_w + 8, tex_h + TARP_LIFT + 12)
		_u = 10.0

	func drop() -> void:
		_u = -delay
		_dropping = true

	## Draw the cloth from a room's wind texture: its material ripples it in place (Old hangar).
	func set_wind(t: Texture2D) -> void:
		wind = t
		queue_redraw()

	## How much of the wind the cloth takes: none while it drops, easing in once it has settled.
	func wind_k() -> float:
		return clampf((maxf(_u, 0.0) - 0.56) / WIND_IN, 0.0, 1.0)

	func _process(dt: float) -> void:
		_u += dt
		var key := str(pose()) + (str(snappedf(wind_k(), 0.02)) if wind != null else "")
		if key != _last_key:
			_last_key = key
			queue_redraw()

	## (lift, stretch at the top, sag at the hem, flutter phase or -1) at this moment.
	func pose() -> Array[float]:
		var u := maxf(_u, 0.0)  # (waiting its turn, it hangs at the top of its fall: a stand is never bare)
		if u < 0.26:
			var f := pow(u / 0.26, 2.0)
			return [-12.0 + 12.0 * f, 3.0 * (1.0 - f), 0.0, -1.0]
		if u < 0.40:
			return [0.0, 0.0, 3.0 * sin((u - 0.26) / 0.14 * PI), -1.0]
		if u < 0.56:
			return [0.0, 0.0, -1.2 * sin((u - 0.40) / 0.16 * PI), -1.0]
		var cyc := fmod(u + seed_s, 4.2)
		if cyc < 0.6:
			return [0.0, 0.0, 0.0, cyc / 0.6]
		return [0.0, 0.0, 0.0, -1.0]

	func _draw() -> void:
		paint(self, Vector2.ZERO)

	## The posed rows at `at` (the control's top left) into any canvas item.
	func paint(ci: CanvasItem, at: Vector2) -> void:
		if texture == null:
			return
		var p := pose()
		if p.is_empty():
			return
		var lift := float(p[0])
		var stretch := float(p[1])
		var sag := float(p[2])
		var flutter := float(p[3])
		var ox := at.x + 4.0
		var oy := at.y + TARP_LIFT
		# with wind, the rows come from the wind texture (art WIND_PAD in), its draw colour saying how much wind
		var tx := wind if wind != null else texture
		var sx := float(WIND_PAD) if wind != null else 0.0
		if lift != 0.0 or stretch != 0.0 or sag != 0.0:
			var still := Color(0.0, 1.0, 1.0, 1.0) if wind != null else Color.WHITE
			var last_y := -1000
			for r in tex_h:
				var f := float(r) / float(maxi(1, tex_h - 1))
				var y := r + int(round(lift - stretch * (1.0 - f) + sag * f * f))
				var row := Rect2(sx, r, tex_w, 1)
				# a row that leaves a gap under the one above fills it with itself
				while last_y > -1000 and last_y + 1 < y:
					last_y += 1
					ci.draw_texture_rect_region(tx, Rect2(ox, oy + last_y, tex_w, 1), row, still)
				if y > last_y:
					ci.draw_texture_rect_region(tx, Rect2(ox, oy + y, tex_w, 1), row, still)
					last_y = y
			return
		if wind != null:
			var pad := float(WIND_PAD)
			var box := Vector2(tex_w + 2.0 * pad, tex_h + pad)
			ci.draw_texture_rect_region(wind, Rect2(Vector2(ox - pad, oy), box), Rect2(Vector2.ZERO, box), Color(wind_k(), 1.0, 1.0, 1.0))
			return
		var hem := maxi(0, tex_h - 12)
		ci.draw_texture_rect_region(texture, Rect2(ox, oy, tex_w, hem), Rect2(0, 0, tex_w, hem))
		var env := sin(flutter * PI) if flutter >= 0.0 else 0.0
		for r in range(hem, tex_h):
			if env <= 0.0:
				ci.draw_texture_rect_region(texture, Rect2(ox, oy + r, tex_w, 1), Rect2(0, r, tex_w, 1))
				continue
			# a small wave along the hem: runs of the row shifted by whole pixels
			var depth := float(r - hem) / 11.0
			var amp := 2.0 * depth * env
			var run0 := 0
			var dx0 := _wave(0, amp, flutter)
			for x in range(1, tex_w + 1):
				var dx := _wave(x, amp, flutter) if x < tex_w else 1000
				if dx != dx0:
					ci.draw_texture_rect_region(texture, Rect2(ox + run0 + dx0, oy + r, x - run0, 1), Rect2(run0, r, x - run0, 1))
					run0 = x
					dx0 = dx

	static func _wave(x: int, amp: float, phase: float) -> int:
		return int(round(amp * sin(TAU * (float(x) / 40.0 - phase * 1.5))))
