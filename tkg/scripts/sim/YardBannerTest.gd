extends Node

## The ship-select banners' row and rigs (Jon, Dec 8, on the locked hall): seven banners evenly spaced and centred
## on the frame, so on the screen at every window size; the Old hangar's lamp, its cone and its pool over the
## middle one; each room's chains run up to its ceiling; the chains and rods dark with the lamp out.
## Why: docs/why/YardBanner.md#centred, docs/why/YardBanner.md#chains, docs/why/YardBanner.md#rig-light

const ROOMS: Array[StringName] = [&"korvan", &"solari", &"probate", &"old"]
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
	h.verdict("yardbannertest")
	get_tree().quit(h.code())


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
