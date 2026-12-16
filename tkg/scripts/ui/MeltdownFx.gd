class_name MeltdownFx
extends Control

## Meltdown's hits drawn as heat, not shots (Jon's pick, Dec 15): a wall of heat rolls from your
## ship over the enemies, each hull lights from the edge it hits and smokes after, and each hit
## lands as the wall reaches its enemy.
## Why: docs/why/MeltdownFx.md#meltdown-heat

## The wall leaves your ship (or, with no motion, the hits land): the Dec 16 perk mock names it (`PerkShow`).
signal began

const HEAT := preload("res://shaders/meltdown_heat.gdshader")
const HAZE := preload("res://shaders/meltdown_haze.gdshader")
## Fire, haze and smoke change shape this often a second.
const TICK_HZ := 10.0
## How long the wall takes to cross the field.
const WALL_S := 0.9
## How much the wall slows as it goes (0 a steady pace).
const EASE := 0.4
## A light's steps after it catches, in its own time (s, level): in, held, then down step by step.
const COOL := [[0.04, 0.55], [0.16, 1.0], [0.3, 0.8], [0.46, 0.6], [0.64, 0.4], [0.82, 0.22], [1.0, 0.1]]
## Smoke lit from the hot hull under it: warm grey, cooling to the sky.
const SMOKE := [Color("#8a7868"), Color("#6c5e54"), Color("#4c4440"), Color("#30302f")]


## The light on one hull's own pixels: an overlay of its picture through `HEAT`.
class Paint extends RefCounted:
	var host: TextureRect
	var rect: TextureRect
	var mat: ShaderMaterial
	## s since it caught, < 0 before; its steps stretched over `span`, up to `peak`
	var lit := -1.0
	var span := 1.0
	var peak := 1.0
	## lit whole, from inside (your ship, and reduced motion's flash)
	var whole := false
	## a few of its solid pixels, host-local, for smoke to rise from
	var spots: PackedVector2Array = []
	## the box its pixels fill, host-local (an enemy's picture sits in a much larger box)
	var ink := Rect2()

class Hit extends RefCounted:
	var id := -1
	var who := -1
	var at := 0.0
	var done := false

class Puff extends RefCounted:
	var at: Vector2
	var vel: Vector2
	var age := 0.0
	var life := 0.8
	var seed := 0

var _view: EncounterView
var _land: Callable
## s since the wall left your ship; < 0 when none is out
var _t := -1.0
var _hits: Array[Hit] = []
var _paints: Dictionary = {}
var _puffs: Array[Puff] = []
var _bbc: BackBufferCopy = null
var _haze: ColorRect = null
var _haze_mat: ShaderMaterial = null
## your ship's middle, the way to the enemies, where the wall starts and the furthest it goes (local px)
var _from := Vector2.ZERO
var _dir := 1.0
var _x0 := 0.0
var _far := 1.0
## the wall's distance from `_x0` now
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


## True when a held turn's steps carry Meltdown's hits.
static func melts(steps: Array) -> bool:
	for st: Dictionary in steps:
		if bool(st.get("melt", false)):
			return true
	return false


## Takes a held or pushed hit when it is Meltdown's: true when it is now this effect's to land.
func take_hit(q: Dictionary, id: int) -> bool:
	if not bool(q.get("melt", false)) or bool(q.get("to_player", false)):
		return false
	var who := int(q.who)
	if not Router.animating():
		# no motion: it lands now, as a shot would; reduced motion shows a short flash on the hull
		Audio.meltdown()
		began.emit()
		_land.call(id)
		if DisplaySettings.reduced_motion:
			_flash(who)
		return true
	if _t < 0.0 or _t > WALL_S:
		_begin()
	var h := Hit.new()
	h.id = id
	h.who = who
	h.at = _reach_s(_enemy_paint(who))
	_hits.append(h)
	set_process(true)
	return true


## Meltdown's hits out of a held turn, fired together as the burn shows (`Combat._overheat` runs
## them before the enemy's turn); back once each has landed, with the steps left.
func lead(steps: Array, fire: Callable) -> Array[Dictionary]:
	var rest: Array[Dictionary] = []
	for st: Dictionary in steps:
		if bool(st.get("melt", false)):
			fire.call(st)
		else:
			rest.append(st)
	while busy() and is_inside_tree():
		await get_tree().process_frame
	return rest


## A hit still on its way.
func busy() -> bool:
	for h in _hits:
		if not h.done:
			return true
	return false


# ------------------------------------------------------------------ the wall

## The wall leaves your ship: where from, how far it goes, your hull's own glow.
func _begin() -> void:
	_t = 0.0
	_hits.clear()
	Audio.meltdown()
	began.emit()
	var ship := _local_rect(_view.ship_view())
	_from = ship.get_center()
	_dir = 1.0
	var i := 0
	while _view.enemy_view(i) != null:
		var r := _local_rect(_view.enemy_view(i))
		_dir = signf(r.get_center().x - _from.x) if i == 0 else _dir
		i += 1
	_dir = 1.0 if _dir == 0.0 else _dir
	_x0 = ship.end.x - 12.0 if _dir > 0.0 else ship.position.x + 12.0
	_far = (size.x - _x0 if _dir > 0.0 else _x0) + 48.0
	if not _paints.has(-1):
		_paints[-1] = _paint(_view.ship_view())
	var sp: Paint = _paints[-1]
	sp.lit = 0.0
	sp.peak = 0.4
	sp.span = 0.5
	sp.whole = true
	_haze_on()


## How far the wall is out `t` s after it left: a little quicker off the hull, easing as it goes.
func _reach_at(t: float) -> float:
	var u := clampf(t / WALL_S, 0.0, 1.0)
	return _far * u * (1.0 + EASE - EASE * u)


## When the wall reaches a hull's drawn pixels, a little way in (`_reach_at` solved for t).
func _reach_s(p: Paint) -> float:
	if p == null or not is_instance_valid(p.host):
		return 0.0
	var xf := get_global_transform().affine_inverse() * p.host.get_global_transform()
	var r := Rect2(xf * p.ink.position, Vector2.ZERO).expand(xf * p.ink.end)
	var near := r.position.x if _dir > 0.0 else r.end.x
	var d := (near - _x0) * _dir + r.size.x * 0.15
	var f := clampf(d / _far, 0.0, 1.0)
	var b := 1.0 + EASE
	return (b - sqrt(b * b - 4.0 * EASE * f)) / (2.0 * EASE) * WALL_S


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
	_haze_mat.set_shader_parameter("origin", Vector2(_x0, _from.y))
	_haze_mat.set_shader_parameter("dir", _dir)
	_haze_mat.set_shader_parameter("front", 0.0)
	_bbc.visible = true
	_haze.visible = true


# ------------------------------------------------------------------ the hulls

func _enemy_paint(who: int) -> Paint:
	if not _paints.has(who):
		var art := _view.enemy_view(who)
		if art == null:
			return null
		var p := _paint(art)
		_find_ink(p, art)
		_paints[who] = p
	var q: Paint = _paints[who]
	q.lit = -1.0
	q.span = 0.85
	q.peak = 1.0
	q.whole = false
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


## Where an enemy's picture draws, art-local: the box its pixels fill, and up to 32 of its solid
## pixels for smoke to rise from.
func _find_ink(p: Paint, art: EnemyArt) -> void:
	var img := art.snapshot()
	var at := ((art.size - Vector2(img.get_size())) * 0.5).floor()
	var box := art.ink_rect()
	p.ink = Rect2(at + Vector2(box.position), Vector2(box.size))
	for i in 240:
		if p.spots.size() >= 32:
			break
		var x := box.position.x + randi() % maxi(1, box.size.x)
		var y := box.position.y + randi() % maxi(1, box.size.y)
		if x < img.get_width() and y < img.get_height() and img.get_pixel(x, y).a > 0.5:
			p.spots.append(at + Vector2(x, y))


## Reduced motion: a short glow on the hull, nothing travelling.
func _flash(who: int) -> void:
	var p := _enemy_paint(who)
	if p == null:
		return
	p.lit = 0.0
	p.span = 0.4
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
	var tick := 0.0
	if _t >= 0.0:
		_t += delta
		tick = floorf(_t * TICK_HZ)
		_reach = _reach_at(_t)
		for h in _hits:
			if not h.done and _t >= h.at:
				h.done = true
				_caught(h.who)
				_land.call(h.id)
		_step_haze(tick)
	var live := _step_paints(delta, tick)
	live = _step_puffs(delta) or live
	queue_redraw()
	if not live and (_t < 0.0 or (_t > WALL_S and not busy())):
		_stop()


## Enemy `who` caught: its hull lights now, and smoke rises from every other spot a moment later.
func _caught(who: int) -> void:
	var p: Paint = _paints.get(who, null)
	if p == null:
		return
	p.lit = 0.0
	var art := p.host
	if not is_instance_valid(art):
		return
	var xf := get_global_transform().affine_inverse() * art.get_global_transform()
	for i in range(0, p.spots.size(), 2):
		var m := Puff.new()
		m.at = xf * p.spots[i]
		m.seed = randi()
		m.age = -randf_range(0.15, 0.35)
		m.life = randf_range(0.7, 1.0)
		m.vel = Vector2(randf_range(-6.0, 6.0) + 12.0 * _dir, randf_range(-30.0, -16.0))
		_puffs.append(m)


func _step_haze(tick: float) -> void:
	if _haze == null or not _haze.visible:
		return
	var u := _t / WALL_S
	if u >= 1.0:
		_haze.visible = false
		_bbc.visible = false
		return
	# full while it rolls, then down in two steps as it thins out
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
			live = live or p.lit < p.span
		# (hidden with its hull: a breakup clears the picture by its alpha, not its visibility)
		p.rect.visible = lvl > 0.0 and p.host.self_modulate.a > 0.0
		if not p.rect.visible:
			continue
		var inv := p.host.get_global_transform().affine_inverse() * get_global_transform()
		p.mat.set_shader_parameter("level", lvl)
		p.mat.set_shader_parameter("tick", tick + float(who) * 5.0)
		p.mat.set_shader_parameter("mid", p.host.size * 0.5)
		p.mat.set_shader_parameter("half_size", p.host.size * 0.5)
		# the wall's edge on this hull, in its own pixels; lit whole, the heat is from inside
		var origin := inv * Vector2(_x0, _from.y)
		var dir := signf((inv * Vector2(_x0 + _dir, _from.y)).x - origin.x)
		p.mat.set_shader_parameter("whole", p.whole)
		p.mat.set_shader_parameter("origin", origin)
		p.mat.set_shader_parameter("front", 100000.0 if p.whole else _reach)
		p.mat.set_shader_parameter("dir", dir if dir != 0.0 else 1.0)
	return live


## A light `k` of the way through its steps (`COOL`).
static func _level(k: float) -> float:
	for st: Array in COOL:
		if k < float(st[0]):
			return float(st[1])
	return 0.0


func _step_puffs(delta: float) -> bool:
	var kept: Array[Puff] = []
	for m in _puffs:
		m.age += delta
		if m.age >= m.life:
			continue
		if m.age > 0.0:
			m.at += m.vel * delta
			m.vel *= 0.97
		kept.append(m)
	_puffs = kept
	return not _puffs.is_empty()


func _draw() -> void:
	var tick := int(floorf(maxf(_t, 0.0) * TICK_HZ))
	for m in _puffs:
		if m.age < 0.0:
			continue
		var k := m.age / m.life
		# a new shape ten times a second: size and a pixel's jitter from the tick
		var roll := (m.seed + tick * 7919) % 97
		if k > 0.7 and (tick + m.seed) % 2 == 0:
			continue
		var at := m.at.round() + Vector2(float(roll % 3) - 1.0, 0.0)
		var s := 3.0 + float(roll % 2) + (1.0 if k > 0.5 else 0.0)
		# a puff, its corners off
		var c: Color = SMOKE[mini(int(k * 4.0), 3)]
		draw_rect(Rect2(at + Vector2(1, 0), Vector2(s - 2.0, s)), c)
		draw_rect(Rect2(at + Vector2(0, 1), Vector2(s, s - 2.0)), c)


func _stop() -> void:
	_t = -1.0
	_hits.clear()
	_puffs.clear()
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
