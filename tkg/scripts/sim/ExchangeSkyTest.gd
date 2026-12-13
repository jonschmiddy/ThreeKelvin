extends Node

## The Exchange's sky at the passing ships' scale (Jon, Dec 12: "way lower res than the ships that
## pass"): at every level, for `systems=N` stations, through the room's own `_ensure_sky`, the world
## is drawn one room pixel a pixel, stands where the coarse world stood, covers every pixel of the
## hole it shows through, and averages back to the coarse world. `-- sheet=ExchangeSkyTest`, headless.
## Why: docs/why/ExchangeScene.md#sky-scale

## Mean difference a channel between the fine world averaged back down and the coarse one: the
## same world measured 0.026 to 0.063 over 200 skies (Dec 12), another system's 0.143 and up.
const SAME_WORLD := 0.09

var h := Harness.new()


func _ready() -> void:
	_run.call_deferred()


## Mean |fine block averaged - coarse pixel| a channel, alpha-weighted, over the coarse pixels the
## fine picture covers whole; and how many there were.
static func block_diff(coarse: SpaceBackdrop, fine: SpaceBackdrop) -> Vector2:
	var ci := coarse._body.get_image()
	var fi := fine._body.get_image()
	var s := coarse._body_px
	var ox := int(fine._body_off.x)
	var oy := int(fine._body_off.y)
	var sum := 0.0
	var count := 0
	for cy in ci.get_height():
		var y0 := cy * s - oy
		if y0 < 0 or y0 + s > fi.get_height():
			continue
		for cx in ci.get_width():
			var x0 := cx * s - ox
			if x0 < 0 or x0 + s > fi.get_width():
				continue
			var acc := Color(0, 0, 0, 0)
			for j in s:
				for i in s:
					var c := fi.get_pixel(x0 + i, y0 + j)
					acc += Color(c.r * c.a, c.g * c.a, c.b * c.a, c.a)
			acc /= float(s * s)
			var k := ci.get_pixel(cx, cy)
			if acc.a == 0.0 and k.a == 0.0:
				continue
			sum += (absf(acc.r - k.r * k.a) + absf(acc.g - k.g * k.a) + absf(acc.b - k.b * k.a) + absf(acc.a - k.a)) / 4.0
			count += 1
	return Vector2(sum / maxf(1.0, float(count)), float(count))


## Every span of every opening's hole, in room pixels, read here apart from the room's own sum.
static func hole_spans(room: Dictionary) -> Array[Rect2]:
	var out: Array[Rect2] = []
	for o: Dictionary in room.get("openings", []):
		for run: Array in o.get("runs", []):
			out.append(Rect2(float(o.x) + float(run[1]), float(o.y) + float(run[0]), float(run[2]), 1.0))
	return out


## The sky as the sector screen bakes it, no window given: the coarse world to measure against.
func _coarse(n: MapGen.MapNode, frame: Rect2) -> SpaceBackdrop:
	var sky := SpaceBackdrop.new()
	sky.size = ShopScene.PANEL
	sky.frame_in = frame
	sky.setup(n)
	return sky


func _level(dev: int, systems: int, times: Array[Vector2]) -> void:
	var lv := ShopScene.level_name(dev)
	var bad := {"scale": [], "place": [], "hole": [], "world": [], "coarse": []}
	var worst := 0.0
	for i in systems:
		var n: MapGen.MapNode = Run.map[i]
		var was := [n.type, n.development]
		n.type = MapGen.NodeType.STATION
		n.development = dev
		var ex := ExchangeScene.new()
		ex.room = ExchangeScene.exchange_room_for(dev, i)
		ex.sky_node = n
		var t0 := Time.get_ticks_usec()
		ex._ensure_sky()
		var t1 := Time.get_ticks_usec()
		var sky := ex._sky
		var ref := _coarse(n, sky.frame_in)
		times.append(Vector2(float(t1 - t0), float(Time.get_ticks_usec() - t1)))
		# The sky's view pixels are the room's, and its world's pixels are one of them each.
		if sky._body == null or sky._body_k != 1 or sky.size != ShopScene.PANEL \
				or ex._sky_vp.size != Vector2i(ShopScene.PANEL):
			bad.scale.append(i)
		var at := sky._body_origin(sky._body_box)
		if at != ref._body_origin(ref._body_box) or sky._body_box != ref._body_box \
				or sky._disc_r != ref._disc_r or sky._disc_top != ref._disc_top:
			bad.place.append(i)
		var drawn := Rect2(at + sky._body_off, Vector2(sky._body.get_size()) if sky._body != null else Vector2.ZERO)
		var box := Rect2(at, sky._body_box)
		for span in hole_spans(ex.room):
			var want := span.intersection(box)
			if want.has_area() and not (sky.bake_in.encloses(span) and drawn.encloses(want)):
				bad.hole.append(i)
				break
		if sky._body != null and ref._body != null:
			var d := block_diff(ref, sky)
			worst = maxf(worst, d.x)
			if d.x >= SAME_WORLD or d.y < 100.0:
				bad.world.append("%d (%.3f over %d)" % [i, d.x, int(d.y)])
		if ref._body_k != ref._body_px or ref._body_k < 2 or ref._body_off != Vector2.ZERO:
			bad.coarse.append(i)
		ref.free()
		ex.free()
		n.type = was[0]
		n.development = was[1]
	h._ok("%s: every world drawn one room pixel a pixel, as the ships are (off: %s)" % [lv, bad.scale],
		bad.scale.is_empty())
	h._ok("%s: every world stands where the coarse one stood, its disc the same (off: %s)" % [lv, bad.place],
		bad.place.is_empty())
	h._ok("%s: every pixel of the hole a world covers is baked (short: %s)" % [lv, bad.hole], bad.hole.is_empty())
	h._ok("%s: every world averages back to the coarse one, worst %.3f under %.2f (off: %s)" % [lv, worst,
		SAME_WORLD, bad.world], bad.world.is_empty())
	h._ok("%s: with no window given the sky keeps its coarse bake (off: %s)" % [lv, bad.coarse], bad.coarse.is_empty())


func _run() -> void:
	h.seed_run(7)
	Run.start_new_run(&"graevor", int(HullData.Weight.MEDIUM))
	var systems := int(Harness.arg("systems", "8"))
	var times: Array[Vector2] = []
	for dev in [0, 1, 2, 3, 4]:
		_level(dev, systems, times)
	# Wall time, printed and not asserted: the bake rides ahead in slices (`RoomsAhead`).
	var fine: Array = times.map(func(v: Vector2) -> float: return v.x / 1000.0)
	var coarse: Array = times.map(func(v: Vector2) -> float: return v.y / 1000.0)
	fine.sort()
	coarse.sort()
	print("  bake ms over %d skies: fine median %.1f max %.1f, coarse median %.1f max %.1f" % [times.size(),
		fine[int(fine.size() / 2.0)], fine.back(), coarse[int(coarse.size() / 2.0)], coarse.back()])
	h.verdict("exchangeskytest")
	get_tree().quit(h.code())
