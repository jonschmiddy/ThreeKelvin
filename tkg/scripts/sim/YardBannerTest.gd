extends Node

## The ship-select banners' row and rigs (Jon, Dec 8, on the locked hall): seven banners evenly spaced and centred
## on the frame, so on the screen at every window size; the Old hangar's lamp, its cone and its pool over the
## middle one; each room's chains run up to its ceiling; the chains and rods dark with the lamp out; each
## manufacturer's own foot, its tails parted, and a chosen one's others dimmed (Jon, Dec 9). Why: docs/why/YardBanner.md#centred,
## docs/why/YardBanner.md#chains, docs/why/YardBanner.md#rig-light, docs/why/YardBanner.md#feet, docs/why/YardBanner.md#chosen

const ROOMS: Array[StringName] = [&"korvan", &"thalpyr", &"probate", &"old"]
const OLD := "res://art/sprites/station/shiprooms/old/"
## Window sizes a player runs at (the shell's whole-number scale and centring, `GameShell._fit`).
const WINDOWS: Array[Vector2i] = [Vector2i(1280, 720), Vector2i(1366, 768), Vector2i(1920, 1080), Vector2i(2560, 1440),
	Vector2i(3440, 1440), Vector2i(3840, 2160)]

var h := Harness.new()


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	await Harness.frames(get_tree(), 2)
	await _row()
	_lamp()
	_chains()
	_rig()
	_feet()
	_chosen()
	h.verdict("yardbannertest")
	get_tree().quit(h.code())


## A chosen banner's others dim inside the room's light (Jon, Dec 9): none before a click, the six others at
## `DIM` after, the chosen one lifted to `LIFT` (Jon's B), and the one pointed at full so it still reads as clickable.
func _chosen() -> void:
	var y := YardFront.new()
	add_child(y)
	y.setup()
	var none := y.chosen == -1 and YardCloth.gains(7, y.chosen, -1) == _all(1.0)
	h._ok("the hall opens with no banner chosen and every banner in its full light", none)
	y.banners[2].pressed.emit()
	var a := YardCloth.gains(7, y.chosen, -1)
	var b := YardCloth.gains(7, y.chosen, 5)
	var want_a := _all(YardCloth.DIM)
	want_a[2] = YardCloth.LIFT
	var want_b := want_a.duplicate()
	want_b[5] = 1.0
	h._ok("a clicked banner is chosen (%d); the others dim to %.1f, it lifts to %.1f, the one pointed at full (%s; %s)"
		% [y.chosen, YardCloth.DIM, YardCloth.LIFT, a, b], y.chosen == 2 and a == want_a and b == want_b and YardCloth.LIFT > 1.0)
	y.queue_free()


func _all(v: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(7)
	out.fill(v)
	return out


func _mid() -> float:
	return float(YardFront.BANNER_X[3]) + YardBanner.BW / 2.0


## Evenly spaced, centred on the frame, and the hall's banners hung where the row says.
func _row() -> void:
	var xs: Array = YardFront.BANNER_X
	var gaps: Array[int] = []
	for i in range(1, xs.size()):
		gaps.append(int(xs[i]) - int(xs[i - 1]))
	var mids: Array[float] = []
	for x: int in xs:
		mids.append(x + YardBanner.BW / 2.0)
	h._ok("seven banners, evenly spaced (gaps %s)" % [gaps], xs.size() == 7 and gaps.all(func(g: int) -> bool: return g == gaps[0]))
	var row := (mids[0] + mids[6]) / 2.0
	h._ok("the row's middle is the frame's (%.1f, frame %.1f; centres %s)" % [row, YardFront.W / 2.0, mids],
		is_equal_approx(row, YardFront.W / 2.0) and is_equal_approx(_mid(), YardFront.W / 2.0))
	var far := 0.0
	var said := PackedStringArray()
	for win in WINDOWS:
		var k := maxi(1, floori(minf(win.x / 960.0, win.y / 540.0)))
		var home := floorf((win.x - 960.0 * k) * 0.5)
		var on_screen := home + k * row
		far = maxf(far, absf(on_screen - win.x / 2.0))
		said.append("%dx%d: x%d, row %.0f of %.0f" % [win.x, win.y, k, on_screen, win.x / 2.0])
	h._ok("centred on the screen at every window size, within the shell's half pixel (%s)" % ", ".join(said), far <= 0.5)
	var y := YardFront.new()
	add_child(y)
	y.setup()
	var hung := 0
	for i in y.banners.size():
		var b := y.banners[i]
		if b.hall_x == int(xs[i]) and is_equal_approx(b.position.x + b.size.x / 2.0, mids[i]):
			hung += 1
	h._ok("the hall hangs each banner where the row says, its click box round it (%d of 7)" % hung, hung == 7)
	y.queue_free()
	await Harness.frames(get_tree(), 1)


## The Old hangar's lamp (its bulb, its cone down the wall and its pool on the floor, as its pictures hold them) and
## its light on the banners and in the air, over the middle banner.
func _lamp() -> void:
	var mid := _mid()
	var em := Image.load_from_file(ProjectSettings.globalize_path(OLD + "emissive.png"))
	var lo := 9999
	var hi := -1
	for y in em.get_height():
		for x in em.get_width():
			if em.get_pixel(x, y).a > 0.0:
				lo = mini(lo, x)
				hi = maxi(hi, x)
	var bulb := (lo + hi + 1) / 2.0
	h._ok("the lamp's bulb hangs over the middle banner (bulb %.1f, banner %.1f)" % [bulb, mid], absf(bulb - mid) <= 0.5)
	var lamp := Image.load_from_file(ProjectSettings.globalize_path(OLD + "lamp.png"))
	var off := 0.0
	var said := PackedStringArray()
	for row in [40, 100, 160, 200, 300, 350]:
		var c := _lit_middle(lamp, row)
		said.append("row %d: %.1f" % [row, c])
		off = maxf(off, absf(c - mid))
	h._ok("its cone down the wall and its pool on the floor are centred on it (%s)" % ", ".join(said), off <= 1.0)
	h._ok("its light on the banners comes from there (%.0f)" % YardClothLight.SODIUM.x,
		is_equal_approx(YardClothLight.SODIUM.x, mid))
	var air: Dictionary = (RoomAtmosDials.SCENES[&"old"]["lamps"] as Array)[0]
	h._ok("and its beam in the air (%.0f)" % (air["p"] as Vector2).x, absf((air["p"] as Vector2).x - mid) <= 1.0)


## The middle of a row's lamp-lit span (over half the row's brightest) in `lamp.png`.
func _lit_middle(img: Image, row: int) -> float:
	var best := 0.0
	for x in img.get_width():
		var c := img.get_pixel(x, row)
		best = maxf(best, c.r + c.g + c.b)
	var lo := -1
	var hi := -1
	for x in img.get_width():
		var c := img.get_pixel(x, row)
		if c.r + c.g + c.b > best * 0.5:
			hi = x
			if lo < 0:
				lo = x
	return (lo + hi + 1) / 2.0


## Every room says where its ceiling is, above the old mid-air gantry, and the chains' mesh reaches the frame's top.
func _chains() -> void:
	var tops := PackedStringArray()
	var ok := true
	for id in ROOMS:
		var r := ShipRoom.make(id)
		var top := r.banner_top()
		tops.append("%s %d" % [id, top])
		ok = ok and top >= 0 and top < YardBanner.TRUSS_Y
		if id == &"korvan":
			ok = ok and top == ShipRoomKorvan.BEAM_FOOT
		else:
			ok = ok and top == 0
	h._ok("each room's chains run up to its ceiling, not the old gantry's row %d (%s)" % [YardBanner.TRUSS_Y,
		", ".join(tops)], ok)
	var bx := PackedFloat32Array(YardFront.BANNER_X)
	var m := YardClothMesh.rig_2d(bx, 7, 2)
	var quads := m.surface_get_array_len(0) / 4
	h._ok("the chains' shadow has every row from the frame's top to the rod (%d quads, want %d)" % [quads, 7 * 2 * 34],
		quads == 7 * 2 * 34)


## In the Old hangar the chains and rods take the lamp's light as it is now: REDLINE's lit with it, every banner's
## as dark as the rest with it out, over the lamp's whole 30 s cycle as the cloth reads it (`YardCloth.levels`).
func _rig() -> void:
	var room := ShipRoom.make(&"old")
	var r := YardClothLight.room(&"old")
	var bxs: Array[int] = []
	bxs.assign(YardFront.BANNER_X)
	YardClothLight.fit(r, bxs)
	var amb := YardClothLight.rig_at(r, float(bxs[0]), PackedFloat32Array([0.0]))
	var lit := YardClothLight.rig_at(r, float(bxs[3]), PackedFloat32Array([1.0]))
	var side := YardClothLight.rig_at(r, float(bxs[2]), PackedFloat32Array([1.0]))
	h._ok("with the lamp on, REDLINE's chains are lit past its neighbour's (%s, %s)" % [lit, side], lit.x > side.x)
	var dark := 0
	var dark_ok := 0
	var on_ok := 0
	var frames := int(ShipRoomOld.LAMP * 30.0)
	for f in frames:
		room.t = f / 30.0
		var lv := YardCloth.levels(r, room, f / 30.0)
		var mid := YardClothLight.rig_at(r, float(bxs[3]), lv)
		if lv[0] <= 0.0:
			dark += 1
			var same := true
			for x: int in bxs:
				same = same and YardClothLight.rig_at(r, float(x), lv) == amb
			dark_ok += 1 if same and mid == amb else 0
		elif lv[0] >= 0.95:
			on_ok += 1 if mid.x > amb.x else 0
	h._ok("each of the %d frames the lamp is out, every banner's chains are as dark as the rest (%d)" % [dark, dark_ok],
		dark > 30 and dark_ok == dark)
	h._ok("and lit again with it (%d lit frames brighter)" % on_ok, on_ok * 2 > frames)


## Each manufacturer's own foot (Jon, Dec 9): seven different feet, three ideas a round, every one whole above row 74 (the
## name and emblem), its cuts parting real gaps, its tails' triangles their own, and the bake hung for these feet.
func _feet() -> void:
	var masks := {}
	var used := {}
	var own := true
	for m: StringName in DB.STARTABLE:
		var f := YardFeet.of(m)
		masks[YardFeet.mask(f)] = true
		used[f] = true
		own = own and YardFeet.FOOT.has(m) and YardFeet.CUTS.has(f)
	h._ok("every manufacturer has its own foot, and every foot drawn is one that hangs (%s)" % [YardFeet.CUTS.keys()],
		own and used.size() == YardFeet.CUTS.size())
	var threads := 0
	for r in YardFeet.H:
		for x in YardFeet.W:
			threads += 1 if YardFeet.thread(YardFeet.of(&"verity"), x, r) > 0 else 0
	h._ok("Verity's tassels are painted threads (%d px)" % threads, threads > 40)
	h._ok("the seven picks are seven different feet (%d)" % masks.size(), masks.size() == DB.STARTABLE.size())
	var bad := PackedStringArray()
	for s: StringName in YardFeet.CUTS:
		var why := _foot_fault(s)
		if why != "":
			bad.append("%s: %s" % [s, why])
	h._ok("every foot whole above row 74, its threads on its cloth, its cuts at most three, two columns apart, below row 75, and no cloth across a cut below its first row (%s)"
		% ("; ".join(bad) if not bad.is_empty() else "all %d" % YardFeet.CUTS.size()), bad.is_empty())
	_feet_hall()
	_feet_mesh()
	var hj: Variant = JSON.parse_string(FileAccess.get_file_as_string(YardCloth.hung_path().get_basename() + ".json"))
	var want: Array[String] = []
	for i in 7:
		want.append(String(YardFeet.of(DB.STARTABLE[i])))
	var baked: Array = hj.get("feet", []) if hj is Dictionary else []
	h._ok("banner/hung.png was hung for today's picks (%s; picks %s): re-bake it after a pick changes" % [baked, want],
		baked == want)


## What is wrong with a foot, or "".
static func _foot_fault(s: StringName) -> String:
	var m := YardFeet.mask(s)
	for r in 74 + YardFeet.D:
		for x in YardFeet.W:
			if m[r * YardFeet.W + x] == 0:
				return "a hole at (%d, %d)" % [x, r]
	for r in YardFeet.H:
		for x in YardFeet.W:
			if YardFeet.thread(s, x, r) > 0 and m[r * YardFeet.W + x] == 0:
				return "a thread off the cloth at (%d, %d)" % [x, r]
	var cs := YardFeet.cuts(s)
	if cs.size() > YardFeet.MAX_CUTS:
		return "%d cuts" % cs.size()
	var last := -9
	for c: Array in cs:
		var col: int = c[0]
		if col < 1 or col > YardCloth.NX - 2 or col - last < 2 or int(c[1]) * YardFeet.H / 24.0 < 75.0 + YardFeet.D:
			return "cut %s" % [c]
		last = col
		# (a cut's gap is the two pixel columns at its node column's left, as wide as the take spreads them)
		var px := col * YardFeet.W / 12
		for r in range(ceili(int(c[1]) * YardFeet.H / 24.0), YardFeet.H):
			if YardFeet.inside(s, px - 1, r) and YardFeet.inside(s, px, r):
				return "cloth across column %d at row %d" % [col, r]
	return ""


## The hall as a fresh record hangs it (Korvan named, the rest ???): each banner its manufacturer's foot, open or
## locked; its click area its cloth exactly; each ??? cloth its own (one per manufacturer), in the atlas's own slot.
func _feet_hall() -> void:
	var y := YardFront.new()
	add_child(y)
	y.setup()
	var right := 0
	var click := 0
	var keys := {}
	for b in y.banners:
		right += 1 if b.shape == YardFeet.of(b.manufacturer) else 0
		keys[YardBanner.cloth_key(b.manufacturer, b.open, b.shape)] = true
		var same := true
		for r in YardBanner.CLOTH:
			for x in YardBanner.BW:
				var p := Vector2(x + YardBanner.MARGIN + 0.5, r + YardBanner.ROD_Y - YardBanner.TRUSS_Y + 4 + 0.5)
				var on := YardFeet.inside(b.shape, x, r)
				same = same and b._has_point(p) == on and (b.cloth.get_pixel(x, r).a > 0.0) == on
		click += 1 if same else 0
	h._ok("each banner hangs its manufacturer's foot, open or locked (%d of %d)" % [right, y.banners.size()],
		right == y.banners.size())
	h._ok("each banner's click area and flat cloth are its foot's silhouette, pixel for pixel (%d of %d)" % [click,
		y.banners.size()], click == y.banners.size())
	h._ok("every banner's cloth its own, ??? ones too, one each in the atlas's seven slots (%d)" % keys.size(),
		keys.size() == y.banners.size() and y.banners.size() <= 7)
	var grey := true
	for m: StringName in DB.STARTABLE:
		var img := YardBanner.flat_cloth(m, false, YardFeet.of(m))
		grey = grey and img.get_pixel(3, 60 + YardBanner.DROP) == YardBanner.LOCKED_FIELD
		for r in YardBanner.CLOTH:
			grey = grey and (img.get_pixel(1, r).a > 0.0) == YardFeet.inside(YardFeet.of(m), 1, r)
	h._ok("a locked banner keeps its manufacturer's foot in the ??? grey (Jon, Dec 9, A)", grey)
	y.queue_free()


## The cloth's triangles: no triangle spans a cut below its first row (each tail's cells end on its own vertex there),
## and no cut's own column is drawn there; every foot over the whole hall at once.
func _feet_mesh() -> void:
	var bx := PackedFloat32Array()
	var fake: Array[YardBanner] = []
	var all: Array = YardFeet.CUTS.keys()
	var bad := 0
	var tris := 0
	for k in range(0, all.size(), 7):
		bx.clear()
		fake.clear()
		for i in 7:
			var b := YardBanner.new()
			b.shape = all[mini(k + i, all.size() - 1)]
			fake.append(b)
			bx.append(120.0 + 112.0 * i)
		var cuts := YardCloth.cut_uniform(fake, 7)
		var g := YardClothMesh.grid(bx, 7, cuts)
		for t in range(0, g.idx.size(), 3):
			tris += 1
			if _spans(g, cuts, [g.idx[t], g.idx[t + 1], g.idx[t + 2]]):
				bad += 1
		for b in fake:
			b.free()
	h._ok("no triangle of any foot spans a cut, nor draws a cut's own column (%d of %d)" % [bad, tris], bad == 0)


## Does a triangle (vertex indices `v`) span one of its banner's cuts, or use a cut column's own node?
static func _spans(g: YardClothMesh.Grid, cuts: PackedVector2Array, v: Array) -> bool:
	var b := int(g.uvs[v[0]].y) / YardCloth.NY
	for k in YardFeet.MAX_CUTS:
		var c := cuts[b * YardFeet.MAX_CUTS + k]
		if c.x < 0.5:
			continue
		var sides := {}
		for q: int in v:
			var code := int(g.uvs[q].x)
			var i := code % 16
			var j := int(g.uvs[q].y) % YardCloth.NY
			if j < int(c.y):
				continue
			if i == int(c.x) and code < 16:
				return true
			var x := float(i) + (0.5 if code >= 32 else (-0.5 if code >= 16 else 0.0))
			sides[x > c.x] = true
		if sides.size() > 1:
			return true
	return false
