class_name MeltdownFx
extends Control

## Meltdown's hits drawn as heat, not shots, in three takes for Jon's pick (`-- meltdownfx=1|2|3`):
## 1 a ring of haze from your ship, 2 a rolling wall of heat, 3 every hull heats at once. Each hit
## lands as the heat reaches its enemy. Without the switch nothing here is made.
## Why: docs/why/MeltdownFx.md#meltdown-takes

const HEAT := preload("res://shaders/meltdown_heat.gdshader")
const HAZE := preload("res://shaders/meltdown_haze.gdshader")
## Fire and haze change shape this often a second.
const TICK_HZ := 10.0
## How long the ring takes to cross the field, and the wall.
const RING_S := 0.9
const WALL_S := 0.9
## How much the wave slows as it spreads (0 a steady pace).
const EASE := 0.4
## Take 3: the hulls catch this long after your ship flares.
const FLARE_S := 0.1
## A light's steps after it catches, in its own time (s, level): in, held, then down step by step.
const COOL := [[0.04, 0.55], [0.16, 1.0], [0.3, 0.8], [0.46, 0.6], [0.64, 0.4], [0.82, 0.22], [1.0, 0.1]]
const EMBER := [Color("#fff6e2"), Color("#ffdca0"), Color("#ffa63c"), Color("#cc641c"), Color("#964214"), Color("#5c280c")]
## Smoke lit from the hot hull under it: warm grey, cooling to the sky.
const SMOKE := [Color("#8a7868"), Color("#6c5e54"), Color("#4c4440"), Color("#30302f")]

static var _take := -1


## The take in force, 0 for none (today's shots).
static func take() -> int:
	if _take < 0:
		_take = 0
		for a: String in OS.get_cmdline_user_args():
			if a.begins_with("meltdownfx="):
				var n := a.trim_prefix("meltdownfx=").to_int()
				_take = n if n in [1, 2, 3] else 0
	return _take


## The light on one hull's own pixels: an overlay of its picture through `HEAT`.
class Paint extends RefCounted:
	var host: TextureRect
	var rect: TextureRect
	var mat: ShaderMaterial
	## s since it caught, < 0 before; its steps stretched over `span`, up to `peak`
	var lit := -1.0
	var span := 1.0
	var peak := 1.0
	## lit whole, from inside, whatever the take (reduced motion's flash)
	var whole := false
	## a few of its solid pixels, host-local, for embers and smoke
	var spots: PackedVector2Array = []

class Hit extends RefCounted:
	var id := -1
	var who := -1
	var at := 0.0
	var done := false

class Mote extends RefCounted:
	var at: Vector2
	var vel: Vector2
	var age := 0.0
	var life := 0.6
	var smoke := false
	var seed := 0

var _view: EncounterView
var _land: Callable
## s since the heat left your ship; < 0 when no wave is out
var _t := -1.0
var _hits: Array[Hit] = []
var _paints: Dictionary = {}
var _motes: Array[Mote] = []
var _bbc: BackBufferCopy = null
var _haze: ColorRect = null
var _haze_mat: ShaderMaterial = null
## your ship's middle, the way to the enemies, where the wall starts and the furthest it goes (local px)
var _from := Vector2.ZERO
var _dir := 1.0
var _x0 := 0.0
var _far := 1.0
## the ring's radius or the wall's distance from `_x0` now
var _reach := 0.0


## Made beside the view's shots (just under them, so the numbers stay on top). `land` is the screen's
## own landing for a volley id.
static func attach(view: EncounterView, land: Callable) -> MeltdownFx:
	var m := MeltdownFx.new()
	m._view = view
	m._land = land
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	m.set_process(false)
	view.add_child(m)
	view.move_child(m, view.fx.get_index())
	return m


## Takes a held or pushed hit when it is Meltdown's: true when it is now this effect's to land.
func take_hit(q: Dictionary, id: int) -> bool:
	if not bool(q.get("melt", false)) or bool(q.get("to_player", false)):
		return false
	var who := int(q.who)
	if not Router.animating():
		# no motion: it lands now, as a shot would; reduced motion shows a short flash on the hull
		_land.call(id)
		if DisplaySettings.reduced_motion:
			_flash(who)
		return true
	if _t < 0.0 or _t > _wave_s():
		_begin()
	var h := Hit.new()
	h.id = id
	h.who = who
	h.at = _reach_s(who)
	_hits.append(h)
	_enemy_paint(who)
	set_process(true)
	return true


## Meltdown's hits out of a held turn, fired together as the burn shows (`Combat._overheat` runs
## them before the enemy's turn); back once each has landed, with the steps left.
func lead(steps: Array, fire: Callable) -> Array[Dictionary]:
	var rest: Array[Dictionary] = []
	var mine := false
	for st: Dictionary in steps:
		if bool(st.get("melt", false)):
			fire.call(st)
			mine = true
		else:
			rest.append(st)
	while mine and busy() and is_inside_tree():
		await get_tree().process_frame
	return rest


## A hit still on its way.
func busy() -> bool:
	for h in _hits:
		if not h.done:
			return true
	return false


# ------------------------------------------------------------------ the wave

func _wave_s() -> float:
	match take():
		1:
			return RING_S
		2:
			return WALL_S
	return FLARE_S


## The heat leaves your ship: where from, how far it goes, your hull's own flare.
func _begin() -> void:
	_t = 0.0
	_hits.clear()
	var ship := _local_rect(_view.ship_view())
	_from = ship.get_center()
	_dir = 1.0
	_far = 1.0
	var i := 0
	while _view.enemy_view(i) != null:
		var r := _local_rect(_view.enemy_view(i))
		_dir = signf(r.get_center().x - _from.x) if i == 0 else _dir
		_far = maxf(_far, (r.get_center() - _from).length() + r.size.length() * 0.5 + 40.0)
		i += 1
	_dir = 1.0 if _dir == 0.0 else _dir
	_x0 = ship.end.x - 12.0 if _dir > 0.0 else ship.position.x + 12.0
	if take() == 2:
		_far = (size.x - _x0 if _dir > 0.0 else _x0) + 48.0
	var sp := _ship_paint()
	sp.lit = 0.0
	if take() == 3:
		sp.span = 0.9
		_view.fx.flash(_from, true, true)
	else:
		sp.peak = 0.4
		sp.span = 0.5
		_haze_on()


## How far the wave is out `t` s after it left: a little quicker off the hull, easing as it spreads.
func _reach_at(t: float, dur: float) -> float:
	var u := clampf(t / dur, 0.0, 1.0)
	return _far * u * (1.0 + EASE - EASE * u)


## When the heat reaches enemy `who`: the ring or the wall a little way into its hull.
func _reach_s(who: int) -> float:
	var art := _view.enemy_view(who)
	if take() == 3 or art == null:
		return FLARE_S
	var r := _local_rect(art)
	var d := 0.0
	if take() == 1:
		d = (r.get_center() - _from).length() - r.size.x * 0.35
	else:
		var near := r.position.x if _dir > 0.0 else r.end.x
		d = (near - _x0) * _dir + r.size.x * 0.15
	var f := clampf(d / _far, 0.0, 1.0)
	var b := 1.0 + EASE
	return (b - sqrt(b * b - 4.0 * EASE * f)) / (2.0 * EASE) * _wave_s()


func _haze_on() -> void:
	if _haze == null:
		_bbc = BackBufferCopy.new()
		_bbc.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
		_haze = ColorRect.new()
		_haze.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_haze.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_haze_mat = ShaderMaterial.new()
		_haze_mat.shader = HAZE
		_haze.material = _haze_mat
		# over the sky, under the ships: only the space behind them ripples
		_view.add_child(_bbc)
		_view.move_child(_bbc, _view.backdrop.get_index() + 1)
		_view.add_child(_haze)
		_view.move_child(_haze, _bbc.get_index() + 1)
	var ring := take() == 1
	_haze_mat.set_shader_parameter("shape", 0 if ring else 1)
	_haze_mat.set_shader_parameter("origin", _from if ring else Vector2(_x0, _from.y))
	_haze_mat.set_shader_parameter("dir", _dir)
	_haze_mat.set_shader_parameter("band", 26.0 if ring else 40.0)
	_haze_mat.set_shader_parameter("glow", 0.5 if ring else 1.0)
	_haze_mat.set_shader_parameter("front", 0.0)
	_bbc.visible = true
	_haze.visible = true


# ------------------------------------------------------------------ the hulls

func _ship_paint() -> Paint:
	if not _paints.has(-1):
		_paints[-1] = _paint(_view.ship_view())
	var p: Paint = _paints[-1]
	p.lit = -1.0
	p.span = 1.0
	p.peak = 1.0
	return p


func _enemy_paint(who: int) -> Paint:
	if not _paints.has(who):
		var art := _view.enemy_view(who)
		if art == null:
			return null
		var p := _paint(art)
		p.spots = _spots(art)
		_paints[who] = p
	var q: Paint = _paints[who]
	q.lit = -1.0
	q.span = [0.55, 0.85, 1.0][take() - 1] if take() > 0 else 0.3
	return q


func _paint(host: TextureRect) -> Paint:
	var p := Paint.new()
	p.host = host
	p.mat = ShaderMaterial.new()
	p.mat.shader = HEAT
	var r := TextureRect.new()
	r.texture = host.texture
	r.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	r.material = p.mat
	host.add_child(r)
	p.rect = r
	return p


## Up to 32 solid pixels of an enemy's picture, art-local, for embers and smoke to leave from.
func _spots(art: EnemyArt) -> PackedVector2Array:
	var out := PackedVector2Array()
	var img := art.snapshot()
	var at := ((art.size - Vector2(img.get_size())) * 0.5).floor()
	var box := art.ink_rect()
	for i in 240:
		if out.size() >= 32:
			break
		var x := box.position.x + randi() % maxi(1, box.size.x)
		var y := box.position.y + randi() % maxi(1, box.size.y)
		if x < img.get_width() and y < img.get_height() and img.get_pixel(x, y).a > 0.5:
			out.append(at + Vector2(x, y))
	return out


## Reduced motion: a short glow on the hull, nothing travelling.
func _flash(who: int) -> void:
	var p := _enemy_paint(who)
	if p == null:
		return
	p.lit = 0.0
	p.span = 0.4
	p.peak = 1.0
	p.whole = true
	set_process(true)


func _local_rect(c: Control) -> Rect2:
	if c == null:
		return Rect2(size * 0.5, Vector2.ZERO)
	var inv := get_global_transform().affine_inverse()
	var r := UiRect.of(c)
	return Rect2(inv * r.position, Vector2.ZERO).expand(inv * r.end)


# ------------------------------------------------------------------ each frame

func _process(delta: float) -> void:
	var tick := floorf(maxf(_t, 0.0) * TICK_HZ)
	if _t >= 0.0:
		_t += delta
		tick = floorf(_t * TICK_HZ)
		_reach = _reach_at(_t, _wave_s())
		for h in _hits:
			if not h.done and _t >= h.at:
				h.done = true
				_caught(h.who)
				_land.call(h.id)
		_step_haze(tick)
	var live := _step_paints(delta, tick)
	live = _step_motes(delta) or live
	queue_redraw()
	if not live and (_t < 0.0 or (_t > _wave_s() and not busy())):
		_stop()


## Enemy `who` caught: its hull lights now; take 1 throws a little light, 2 smokes after, 3 embers.
func _caught(who: int) -> void:
	var p: Paint = _paints.get(who, null)
	if p == null:
		return
	p.lit = 0.0
	var art := p.host
	if not is_instance_valid(art):
		return
	var xf := get_global_transform().affine_inverse() * art.get_global_transform()
	if take() == 1:
		_view.fx.flash(xf * (art.size * 0.5), false, true)
	for i in p.spots.size():
		var m := Mote.new()
		m.at = xf * p.spots[i]
		m.seed = randi()
		if take() == 2:
			if i % 2 != 0:
				continue
			m.smoke = true
			m.age = -randf_range(0.15, 0.35)
			m.life = randf_range(0.7, 1.0)
			m.vel = Vector2(randf_range(-6.0, 6.0) + 12.0 * _dir, randf_range(-30.0, -16.0))
		elif take() == 3:
			m.age = -randf_range(0.0, 0.35)
			m.life = randf_range(0.5, 0.9)
			m.vel = Vector2(randf_range(-30.0, 30.0), randf_range(-60.0, -18.0))
		else:
			continue
		_motes.append(m)


func _step_haze(tick: float) -> void:
	if _haze == null or not _haze.visible:
		return
	var u := _t / _wave_s()
	if u >= 1.0:
		_haze.visible = false
		_bbc.visible = false
		return
	# full while it spreads, then down in two steps as it thins out
	var amp := 1.0 if u < 0.7 else (0.6 if u < 0.85 else 0.3)
	_haze_mat.set_shader_parameter("front", _reach)
	_haze_mat.set_shader_parameter("amp", amp)
	_haze_mat.set_shader_parameter("tick", tick)


## Each hull's light this frame. True while any is still lit.
func _step_paints(delta: float, tick: float) -> bool:
	var live := false
	for who: int in _paints:
		var p: Paint = _paints[who]
		if not is_instance_valid(p.host) or not is_instance_valid(p.rect):
			continue
		var lvl := 0.0
		if p.lit >= 0.0:
			p.lit += delta
			lvl = _level(p.lit / p.span) * p.peak
			live = live or p.lit < p.span * 1.0
		# (hidden with its hull: a breakup clears the picture by its alpha, not its visibility)
		p.rect.visible = lvl > 0.0 and p.host.self_modulate.a > 0.0
		if not p.rect.visible:
			continue
		var inv := p.host.get_global_transform().affine_inverse() * get_global_transform()
		p.mat.set_shader_parameter("level", lvl)
		p.mat.set_shader_parameter("tick", tick + float(who) * 5.0)
		p.mat.set_shader_parameter("mid", p.host.size * 0.5)
		p.mat.set_shader_parameter("half_size", p.host.size * 0.5)
		_aim(p, who, inv)
	return live


## Where the heat comes from on this hull, in its own pixels.
func _aim(p: Paint, who: int, inv: Transform2D) -> void:
	var shape := 2
	var front := 100000.0
	var origin := p.host.size * 0.5
	var dir := 1.0
	var wave := who >= 0 and not p.whole
	if wave and take() == 1:
		shape = 0
		origin = inv * _from
		front = _reach
	elif wave and take() == 2:
		shape = 1
		origin = inv * Vector2(_x0, _from.y)
		dir = signf((inv * Vector2(_x0 + _dir, _from.y)).x - origin.x)
		front = _reach
	p.mat.set_shader_parameter("shape", shape)
	p.mat.set_shader_parameter("origin", origin)
	p.mat.set_shader_parameter("front", front)
	p.mat.set_shader_parameter("dir", dir if dir != 0.0 else 1.0)


## A light `k` of the way through its steps (`COOL`).
static func _level(k: float) -> float:
	for st: Array in COOL:
		if k < float(st[0]):
			return float(st[1])
	return 0.0


func _step_motes(delta: float) -> bool:
	var kept: Array[Mote] = []
	for m in _motes:
		m.age += delta
		if m.age >= m.life:
			continue
		if m.age > 0.0:
			m.at += m.vel * delta
			m.vel *= 0.97
		kept.append(m)
	_motes = kept
	return not _motes.is_empty()


func _draw() -> void:
	var tick := int(floorf(maxf(_t, 0.0) * TICK_HZ))
	for m in _motes:
		if m.age < 0.0:
			continue
		var k := m.age / m.life
		# a new shape ten times a second: size and a pixel's jitter from the tick
		var roll := (m.seed + tick * 7919) % 97
		var at := m.at.round() + Vector2(float(roll % 3) - 1.0, 0.0)
		if m.smoke:
			var s := 3.0 + float(roll % 2) + (1.0 if k > 0.5 else 0.0)
			if k > 0.7 and (tick + m.seed) % 2 == 0:
				continue
			# a puff, its corners off
			var c: Color = SMOKE[mini(int(k * 4.0), 3)]
			draw_rect(Rect2(at + Vector2(1, 0), Vector2(s - 2.0, s)), c)
			draw_rect(Rect2(at + Vector2(0, 1), Vector2(s, s - 2.0)), c)
		else:
			var s2 := 2.0 if roll % 3 == 0 and k < 0.6 else 1.0
			draw_rect(Rect2(at, Vector2(s2, s2)), EMBER[mini(int(k * 5.0 + float(roll % 2)), 5)])


func _stop() -> void:
	_t = -1.0
	_hits.clear()
	_motes.clear()
	for who: int in _paints:
		var p: Paint = _paints[who]
		if is_instance_valid(p.rect):
			p.rect.queue_free()
	_paints.clear()
	if _haze != null:
		_haze.visible = false
		_bbc.visible = false
	set_process(false)
	queue_redraw()
