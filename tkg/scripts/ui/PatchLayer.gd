class_name PatchLayer
extends Control

## A Probate hull's damage spots and plates, over a ShipView and under its parts (Jon's mock, Dec 1).
## LOCAL shows them; the cutaway (`live`) also points, tags and patches. Why: docs/why/PatchLayer.md#the-layer

## The job's beats, from the mock: the plate drops and thuds, the bead runs round it, then a hold.
const DROP_S := 0.1
const WELD_S := 1.0
const HOLD_S := 0.35
## The seam cools white, orange, then brown.
const COOL_S := 1.4
const SEAM: Array[Color] = [Color8(255, 236, 176), Color8(255, 157, 61), Color8(214, 110, 50)]
const SPARK: Array[Color] = [Color8(255, 244, 208), Color8(255, 192, 96), Color8(224, 106, 40)]
const SMOKE_HI := Color8(107, 102, 96)
const SMOKE_LO := Color8(74, 71, 68)
const TORCH := Color8(255, 214, 150)
const EMBER := Color8(255, 120, 40)
const RING := Color8(184, 245, 216)
const RING_QUEUED := Color8(111, 165, 138)
const TAG_BG := Color(0.03, 0.047, 0.07, 0.92)
const TAG_LINE := Color8(61, 77, 97)
const BAYER: Array[Array] = [[0, 2], [3, 1]]
## A hole's radius is at least this on screen (Jon, Dec 1, "Yes"): the heavy's cutaway opens at 1x and
## drew its spots half size. A plate is then at least 21x18 px. The 2x views are already past it.
const MIN_SCREEN_R := 6
## What pointing at a spot says, by `RunState.patch_refusal`.
const SAYS := {&"station": "AT A STATION", &"scrap": "NO SCRAP", &"fight": "AFTER THE FIGHT"}

var view: ShipView
## The cutaway's: points, tags and patches. LOCAL's is false: spots show and take no click.
var live := false
var hover: PatchSpot = null

var _over: ImageTexture = null
var _over_key := ""
var _now := 0.0
var _queue: Array[PatchSpot] = []
var _job: PatchSpot = null
var _job_t := 0.0
var _cooled: Dictionary = {}
var _motes: Array[Mote] = []
var _glow: Glow
## The minimum radius the image was built at; a zoom that moves it rebuilds the image.
var _built_r_min := -1
## The bob, zoom and ember step last drawn at: a change is a redraw.
var _drawn_at := Vector3.ZERO


## A grain of grit, smoke or a spark, in sheet pixels.
class Mote:
	var p: Vector2
	var v: Vector2
	var age := 0.0
	var life := 0.3
	var spark := false


## Light is added, not painted over: its own child, blended additively.
class Glow extends Control:
	var layer: PatchLayer
	func _draw() -> void:
		layer.draw_light(self)


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _ready() -> void:
	_glow = Glow.new()
	_glow.layer = self
	_glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_glow.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_glow.material = add
	add_child(_glow)
	Sig.resources_changed.connect(refresh)
	Sig.ship_changed.connect(refresh)
	refresh()


## Under the view's parts, so a part drawn over a spot covers it.
static func attach(v: ShipView, is_live: bool) -> PatchLayer:
	var l := PatchLayer.new()
	l.view = v
	l.live = is_live
	v.add_child(l)
	v.move_child(l, 0)
	return l


func _shows() -> bool:
	return view != null and view.canvas() != null and Run.is_probate() and _is_own()


## Only your own ship: a partner's or a showroom view draws none (own screen only, Dec 1).
func _is_own() -> bool:
	return view.showing_own()


func _sheet() -> float:
	return 0.5 if view.is_half() else 1.0


## Rebuild the overlay when the spots or what shows of them changed; cheap to call often.
func refresh() -> void:
	if not _shows():
		_over = null
		queue_redraw()
		return
	var spots := Run.spots()
	var key := "%d|%s|%d" % [view.canvas().get_width(), str(view.is_half()), _r_min()]
	for s in spots:
		key += "|%d%d%d" % [s.serial, 1 if _shows_plate(s) else 0, 1 if _lifted() == s else 0]
	if key == _over_key and _over != null:
		return
	_over_key = key
	var open: Array[PatchSpot] = []
	var plated: Array[PatchSpot] = []
	for s in spots:
		if _shows_plate(s):
			plated.append(s)
		else:
			open.append(s)
	# (a view not painted yet has no hull to mark: try again next frame)
	if not spots.is_empty() and not _painted(spots[0]):
		_over_key = ""
	_built_r_min = _r_min()
	var img := PatchArt.build(view.canvas(), view.sheet_dy(), _sheet(), open, plated, _lifted(), _r_min())
	if _over == null:
		_over = ImageTexture.create_from_image(img)
	else:
		_over.set_image(img)
	queue_redraw()


## Whether the view's canvas has hull under a spot yet.
func _painted(s: PatchSpot) -> bool:
	var c := view.canvas()
	var p := Vector2i((Vector2(s.at) * _sheet()).round()) + Vector2i(0, view.sheet_dy())
	return p.x >= 0 and p.y >= 0 and p.x < c.get_width() and p.y < c.get_height() and c.get_pixel(p.x, p.y).a > 0.5


## A plate shows once its job has dropped it; one still queued is a hole on screen.
func _shows_plate(s: PatchSpot) -> bool:
	return s.plated and not _queue.has(s)


func _lifted() -> PatchSpot:
	return _job if _job != null and _job_t < DROP_S * 0.5 else null


# ------------------------------------------------------------------ geometry

## A spot's middle, in this layer's pixels.
func at(s: PatchSpot) -> Vector2:
	return view.canvas_to_local(Vector2(s.at)) + Vector2.ONE * 0.5 * view.zoom_level()


func _k() -> float:
	return float(view.zoom_level())


## The open spot under a point (this layer's pixels), or null; the nearest wins.
func spot_at(p: Vector2) -> PatchSpot:
	if not _shows():
		return null
	var best: PatchSpot = null
	var best_d := INF
	var k := _k()
	for s in Run.spots():
		if s.plated:
			continue
		var c := at(s)
		var q := (p - c) / k
		if Vector2(q.x / (_r(s) + 8.0), q.y / (_r(s) + 6.0)).length() > 1.0:
			continue
		if c.distance_to(p) < best_d:
			best_d = c.distance_to(p)
			best = s
	return best


## Point at a spot (or null): the ring and the tag follow it. True when a click would patch it.
func point(s: PatchSpot) -> bool:
	if s != hover:
		hover = s
		queue_redraw()
	return s != null and Run.patch_refusal(s) == &""


## A click on a spot: it patches, or says why not (the denied thud, the hull bar's or the piles' blink).
## True: handled.
func press(s: PatchSpot) -> bool:
	if s == null or not live:
		return false
	var why := Run.patch_refusal(s)
	if why != &"":
		Audio.denied()
		if Router.hud != null and why == &"station":
			Router.hud.flash_station()
		elif why == &"scrap":
			# no SCRAP figure on the HUD now: the piles in the hold blink (Jon, Dec 2)
			Sig.scrap_short.emit()
		queue_redraw()
		return true
	if not Run.patch(s):
		return true
	_queue.append(s)
	_show_counts()
	refresh()
	return true


## Whether a weld is playing or waiting.
func busy() -> bool:
	return _job != null or not _queue.is_empty()


# ------------------------------------------------------------------ the weld

## Runs while shown: the weld, the smoke and embers, and the ship's bob, which moves the spots.
func _process(delta: float) -> void:
	if not _shows():
		if _over != null:
			refresh()
		return
	_now += delta
	# (and when the zoom moved the minimum size: the cutaway builds this before it pushes in)
	if _over_key == "" or _r_min() != _built_r_min:
		refresh()
	_step_job(delta)
	_step_motes(delta)
	_show_counts()
	var where := Vector3(view.sheet_dy(), view.zoom_level(), int(_now * 8.0))
	if where != _drawn_at or busy() or not _motes.is_empty() or _cooling():
		_drawn_at = where
		queue_redraw()
		_glow.queue_redraw()


func _step_job(delta: float) -> void:
	if _job == null and not _queue.is_empty():
		_job = _queue.pop_front()
		_job_t = 0.0
		refresh()
	if _job == null:
		return
	var was := _job_t
	_job_t += delta
	if was < DROP_S * 0.5 and _job_t >= DROP_S * 0.5:
		refresh()
		_grit(_job)
		# the plate's thud, then the torch along the bead (Jon, Dec 8). Why: docs/why/Audio.md#probate-sounds
		Audio.play(Audio.PATCH_SFX, 0.03)
	if _job_t >= DROP_S and _job_t < DROP_S + WELD_S:
		_sparks(_tip(_job, (_job_t - DROP_S) / WELD_S))
	if was < DROP_S + WELD_S and _job_t >= DROP_S + WELD_S:
		_cooled[_job] = _now
	if _job_t >= DROP_S + WELD_S + HOLD_S or (_job_t >= DROP_S + WELD_S and not _queue.is_empty()):
		_job = null


## HULL counts with the bead; real once the last weld is done. The piles show their own count.
func _show_counts() -> void:
	var hull := -1
	if busy():
		var left := float(_queue.size())
		if _job != null:
			left += 1.0 - clampf((_job_t - DROP_S) / WELD_S, 0.0, 1.0)
		hull = Run.hp - int(round(left * Run.PATCH))
	if hull != SectorScreen.shown_hull:
		SectorScreen.shown_hull = hull
		if Router.hud != null:
			Router.hud.refresh()


## The bead's tip, a share of the way round the plate, in sheet pixels.
func _tip(s: PatchSpot, k: float) -> Vector2:
	var rc := _plate_rect(s)
	var per := 2.0 * (rc.size.x + rc.size.y)
	var u := clampf(k, 0.0, 1.0) * per
	if u < rc.size.x:
		return Vector2(rc.position.x + u, rc.position.y)
	u -= rc.size.x
	if u < rc.size.y:
		return Vector2(rc.end.x - 1, rc.position.y + u)
	u -= rc.size.y
	if u < rc.size.x:
		return Vector2(rc.end.x - 1 - u, rc.end.y - 1)
	u -= rc.size.x
	return Vector2(rc.position.x, rc.end.y - 1 - u)


func _plate_rect(s: PatchSpot) -> Rect2i:
	var c := Vector2i((Vector2(s.at) * _sheet()).round())
	return PatchArt.plate_rect(c, _r(s))


## The smallest radius a spot is drawn at in the sheet's pixels, so it is `MIN_SCREEN_R` on screen
## at this view's zoom. The zoom changes (the cutaway pushes in), so the image is rebuilt with it.
func _r_min() -> int:
	return int(ceil(float(MIN_SCREEN_R) / float(maxi(1, view.zoom_level()))))


## A spot's radius as drawn, in the sheet's pixels.
func _r(s: PatchSpot) -> int:
	return PatchArt.radius(s, _sheet(), _r_min())


func _grit(s: PatchSpot) -> void:
	var rc := _plate_rect(s)
	for n in 8:
		var m := Mote.new()
		var side := rc.position.x - 1 if n % 2 == 1 else rc.end.x
		m.p = Vector2(side, rc.end.y - 1 - n % 3)
		m.v = Vector2((-1.0 if n % 2 == 1 else 1.0) * (8.0 + n * 2.0), -3.0 - n)
		m.life = 0.35
		_motes.append(m)


func _sparks(tip: Vector2) -> void:
	for n in 4:
		var m := Mote.new()
		var a := randf() * TAU
		var sp := 18.0 + randf() * 46.0
		m.p = tip
		m.v = Vector2(cos(a) * sp, sin(a) * sp + 10.0)
		m.life = 0.12 + randf() * 0.3
		m.spark = true
		_motes.append(m)


func _step_motes(delta: float) -> void:
	# idle smoke off open holes, five a second each (cosmetic, so the global generator)
	for s in _open_holes():
		if randf() < delta * 5.0:
			var m := Mote.new()
			m.p = Vector2(s.at) * _sheet() + Vector2(randf() - 0.5, 0.0) * 3.0
			m.v = Vector2(-6.0 - randf() * 6.0, -5.0 - randf() * 5.0)
			m.life = 1.1 + randf() * 0.6
			_motes.append(m)
	for m in _motes:
		m.age += delta
		m.p += m.v * delta
	_motes = _motes.filter(func(m: Mote) -> bool: return m.age < m.life)


func _open_holes() -> Array[PatchSpot]:
	var out: Array[PatchSpot] = []
	if not _shows():
		return out
	for s in Run.spots():
		if s.kind == PatchSpot.Kind.HOLE and not _shows_plate(s):
			out.append(s)
	return out


func _cooling() -> bool:
	for s in _cooled:
		if _now - float(_cooled[s]) < COOL_S:
			return true
	return false


# ------------------------------------------------------------------ drawing

func _draw() -> void:
	if _over == null or not _shows():
		return
	var k := _k()
	var o := view.canvas_to_local(Vector2.ZERO)
	draw_texture_rect(_over, Rect2(o, Vector2(_over.get_size()) * k), false)
	for m in _motes:
		_mote(m, o, k)
	_seams(o, k)
	if live:
		_ring(k)
		_tag(k)


func _px(o: Vector2, k: float, p: Vector2, c: Color) -> void:
	draw_rect(Rect2(o + p.floor() * k, Vector2(k, k)), c, true)


func _mote(m: Mote, o: Vector2, k: float) -> void:
	var f := 1.0 - m.age / m.life
	var q := m.p.round()
	if m.spark:
		var c: Color = SPARK[0] if f > 0.6 else (SPARK[1] if f > 0.3 else SPARK[2])
		_px(o, k, q, c)
		if f > 0.6:
			_px(o, k, (m.p - m.v * 0.016).round(), c)
		return
	if f < 0.35 and (int(q.x) + int(q.y)) & 1:
		return
	_px(o, k, q, SMOKE_HI if f > 0.7 else SMOKE_LO)
	if f > 0.5:
		_px(o, k, q + Vector2.RIGHT, SMOKE_HI if f > 0.7 else SMOKE_LO)


## The bead as it runs, then the seam cooling white, orange, brown.
func _seams(o: Vector2, k: float) -> void:
	for s in Run.spots():
		if not _shows_plate(s):
			continue
		var heat := 1.0
		var done := 1.0
		if s == _job and _job_t < DROP_S + WELD_S:
			done = clampf((_job_t - DROP_S) / WELD_S, 0.0, 1.0)
		elif _cooled.has(s):
			heat = 1.0 - (_now - float(_cooled[s])) / COOL_S
			if heat <= 0.0:
				continue
		else:
			continue
		var c: Color = SEAM[0] if heat > 0.66 else (SEAM[1] if heat > 0.33 else SEAM[2])
		var rc := _plate_rect(s)
		var per := 2 * (rc.size.x + rc.size.y)
		var n := int(done * per)
		for i in n:
			_px(o, k, _tip(s, float(i) / per), c)


## The game's mark ink round a spot a click would patch; nothing round one it would not.
func _ring(k: float) -> void:
	for s in [hover] + _queue:
		if s == null:
			continue
		var queued: bool = _queue.has(s)
		if not queued and (s.plated or Run.patch_refusal(s) != &""):
			continue
		var c := at(s)
		var rx: float = (_r(s) + 8.0) * k
		var ry: float = (_r(s) + 6.0) * k
		for a in range(0, 360, 2):
			var t := deg_to_rad(a)
			var p := (c + Vector2(cos(t) * rx, sin(t) * ry)).floor()
			draw_rect(Rect2(p, Vector2(k, k)), RING_QUEUED if queued else RING, true)


## What a click would do, above the spot: "+5 HULL  -5 SCRAP", or why it cannot.
func _tag(k: float) -> void:
	if hover == null or hover.plated:
		return
	var why := Run.patch_refusal(hover)
	var text := "+%d HULL  -%d SCRAP" % [Run.PATCH, Run.PATCH]
	var col := UITheme.ICE
	if why == &"station":
		col = UITheme.WARN
	elif why == &"scrap" or why == &"fight":
		col = UITheme.LEAVE
	if why != &"":
		text = String(SAYS.get(why, ""))
	if text == "":
		return
	var f := UITheme.pixel_font()
	var w := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, UITheme.FS_SMALL).x + 8.0
	var c := at(hover)
	var box := Rect2(Vector2(c.x - w * 0.5, c.y - (_r(hover) + 8.0) * k - 14.0).floor(), Vector2(w, 12))
	box.position.x = clampf(box.position.x, 2.0, maxf(2.0, size.x - w - 2.0))
	draw_rect(box, TAG_BG, true)
	draw_rect(box, TAG_LINE, false, 1.0)
	draw_string(f, box.position + Vector2(4, 2 + f.get_ascent(UITheme.FS_SMALL)), text,
		HORIZONTAL_ALIGNMENT_LEFT, -1, UITheme.FS_SMALL, col)


## The torch on the hull and the embers in open holes, stepped and dithered (the Glow child calls it).
func draw_light(on: Control) -> void:
	if _over == null or not _shows():
		return
	var k := _k()
	var o := view.canvas_to_local(Vector2.ZERO)
	var step := int(_now * 8.0)
	for s in _open_holes():
		var rnd := PatchArt.Lcg.new(s.look + step * 13)
		_light(on, o, k, Vector2(s.at) * _sheet() + Vector2.ONE, 4.0, EMBER, 0.35 + rnd.next() * 0.35)
	if _job != null and _job_t >= DROP_S and _job_t < DROP_S + WELD_S:
		var f := 0.85 + 0.3 * sin(_now * 60.0) * sin(_now * 23.0)
		_light(on, o, k, _tip(_job, (_job_t - DROP_S) / WELD_S), 13.0, TORCH, 0.9 * f)


func _light(on: Control, o: Vector2, k: float, c: Vector2, radius: float, col: Color, amount: float) -> void:
	var r := int(ceil(radius))
	for y in range(-r, r + 1):
		for x in range(-r, r + 1):
			var d := Vector2(x, y).length() / radius
			if d >= 1.0:
				continue
			var p := (c + Vector2(x, y)).floor()
			var dith := float(BAYER[int(p.y) & 1][int(p.x) & 1]) / 4.0
			var v := floorf(pow(1.0 - d, 2.0) * amount * 4.0 + dith) / 4.0
			if v <= 0.0:
				continue
			on.draw_rect(Rect2(o + p * k, Vector2(k, k)), Color(col.r * v, col.g * v, col.b * v), true)
