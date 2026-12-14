class_name OneMotion
extends RefCounted

## ONE's motion (Jon's round 2 picks, Dec 14): the map's gas drifts, the core's disc turns, the pink
## knots breathe, a supernova lights the gas. ONE only; every other style never sets any of it.
## Why: docs/why/OneMotion.md

const SkyBakeS := preload("res://scripts/ui/sysmap/SkyBake.gd")

## the map gas's drift: how fast, and how many held poses a second (Jon: take 1, 2 a second)
const DRIFT := Vector2(1.0, 2.0)
## round 4's drift held still (`onemove=drift:0`): today's drift at this clock, so only the light moves
const DRIFT_HELD := 20.0

## the map's last supernova, its light kept after its star goes
static var _nova_last: Dictionary = {}
## round 4's takes, read once from a harness's `onemove=drift:N,nova:N,shadow:N`
static var _moves := {}
static var _moves_read := false


static func on() -> bool:
	return OneStyle.on()


## Round 4's take of `idea` (`&"drift"`, `&"nova"`, `&"shadow"`) a harness's `onemove=` names: 1 to 3 a
## take, 0 the idea held (drift) or dropped (shadow), -1 none (today's). Always -1 off ONE.
## Why: docs/why/OneMotion.md#round-4
static func move(idea: StringName) -> int:
	if not on():
		return -1
	if not _moves_read:
		_moves_read = true
		for a in OS.get_cmdline_user_args():
			if a.begins_with("onemove="):
				for part in a.substr(8).split(","):
					var kv := part.split(":")
					if kv.size() == 2:
						_moves[StringName(kv[0])] = int(kv[1])
	return int(_moves.get(idea, -1))


## The painted chart's place pass (`chart_b_place`, its `one_motion` part) each frame: on, and the
## supernova's age and place for its light (`ChartSky.supernova_at`, the chart's own).
static func chart(m: ShaderMaterial, g: Dictionary, t: float, calm: bool) -> void:
	if not on():
		return
	m.set_shader_parameter("u_one", true)
	var sn: Dictionary = {} if calm else ChartSky.supernova_at(g.b_sn, t, false)
	m.set_shader_parameter("u_one_sn", Vector4(-9.0, -9.0, -1.0, 0.0) if sn.is_empty() else Vector4(sn.xy.x, sn.xy.y, sn.age, 0.0))
	if move(&"nova") > 0:
		m.set_shader_parameter("u_one_sn_take", move(&"nova"))


## The map's cloud (`OneStyle.cut_map` each frame, `one_map.gdshaderinc`), `x` seconds after it opened: the drift's
## clock, held in its poses, and the supernova's place on the gas's sky and its age. Its light outlasts
## the star (`_Nova` lets its event go at 6.8 s).
static func map(m: ShaderMaterial, nova: Node2D, gas_off: Vector2, x: float) -> void:
	if not on():
		return
	var dk := move(&"drift")
	if not DisplaySettings.reduced_motion:
		if dk < 0:
			m.set_shader_parameter("one_drift", Vector2(floorf(x * DRIFT.y) / DRIFT.y * DRIFT.x, 1.0))
		elif dk == 0:
			# (held: today's pose at one clock, B's own block drift off with it, `blk_drift`)
			m.set_shader_parameter("one_drift_take", -1)
			m.set_shader_parameter("one_drift", Vector2(DRIFT_HELD, 1.0))
		else:
			_drift_take(m, nova, gas_off, x, dk)
	if move(&"nova") > 0:
		m.set_shader_parameter("one_nova_take", move(&"nova"))
	if nova == null:
		return
	var ev: Dictionary = nova.get("_ev")
	if not ev.is_empty():
		_nova_last = {"q": ev.q, "t0": ev.t0}
	var age: float = float(nova.get("view").wclock()) - float(_nova_last.get("t0", 0.0))
	if _nova_last.is_empty() or age > 20.0 or age < 0.0:
		m.set_shader_parameter("one_nova", Vector4(-9999.0, -9999.0, -1.0, 1.0))
		return
	var at: Vector2 = (_nova_last.q as Vector2) + (nova.get("off") as Vector2) - gas_off
	m.set_shader_parameter("one_nova", Vector4(at.x, at.y, age, 1.0))


## A round 4 drift take (`one_drift_take`): on the frame's own clock, a pose a frame; take 3's swirls
## set once a map, round the sun's place on the gas's sky and the two densest knots in view.
static func _drift_take(m: ShaderMaterial, nova: Node2D, gas_off: Vector2, x: float, k: int) -> void:
	m.set_shader_parameter("one_drift_take", k)
	m.set_shader_parameter("one_drift", Vector2(x * DRIFT.x, 1.0))
	if k != 3 or m.has_meta(&"one_swirl"):
		return
	var v = nova.get("view") if nova != null else null
	# (the knots are found in the baked cloud, so not before its bake is read back)
	if v == null or v._bake == null or v._bake.field_img0 == null:
		return
	var sun: Vector2 = v.star_exact(-1) - gas_off
	var sw := PackedVector4Array([Vector4(sun.x, sun.y, 160.0, 0.0)])
	for q: Vector2 in _dense_knots(v, gas_off, sun):
		sw.append(Vector4(q.x, q.y, 110.0, PI if sw.size() == 1 else 0.5))
	m.set_meta(&"one_swirl", sw)
	var n := sw.size()
	sw.resize(3)
	m.set_shader_parameter("one_swirl", sw)
	m.set_shader_parameter("one_swirl_n", n)


## The two places in view where the baked cloud is thickest (`SkyBake.field_img0`, every channel
## summed over 32 px cells), on the gas's sky, clear of the sun's swirl and of each other.
static func _dense_knots(v, gas_off: Vector2, sun: Vector2) -> Array[Vector2]:
	var out: Array[Vector2] = []
	var img: Image = v._bake.field_img0
	var w: Rect2 = (v.window as Rect2).grow(-60.0)
	var cells: Array = []
	for cy in range(0, img.get_height() - 16, 16):
		for cx in range(0, img.get_width() - 16, 16):
			# (a texel of the bake is a block of the gas's sky, `sky_nebula`'s `fuv`)
			var sp := Vector2(cx + 8, cy + 8) * 2.0 - Vector2(2.0, 2.0) * SkyBakeS.FIELD_MB
			if not w.has_point(sp + gas_off) or sp.distance_to(sun) < 200.0:
				continue
			var s := 0.0
			for yy in range(cy, cy + 16, 4):
				for xx in range(cx, cx + 16, 4):
					var c := img.get_pixel(xx, yy)
					s += c.r + c.b + c.a
			cells.append([s, sp])
	cells.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	for c: Array in cells:
		if out.size() >= 2:
			break
		if out.is_empty() or (c[1] as Vector2).distance_to(out[0]) > 220.0:
			out.append(c[1])
	return out
