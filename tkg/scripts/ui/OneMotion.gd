class_name OneMotion
extends RefCounted

## ONE's motion (Jon's round 2 picks, Dec 14): the map's gas drifts, the core's disc turns, the pink
## knots breathe, a supernova lights the gas. ONE only; every other style never sets any of it.
## Why: docs/why/OneMotion.md

## the map gas's drift: how fast, and how many held poses a second (Jon: take 1, 2 a second)
const DRIFT := Vector2(1.0, 2.0)

## the map's last supernova, its light kept after its star goes
static var _nova_last: Dictionary = {}


static func on() -> bool:
	return OneStyle.on()


## The painted chart's place pass (`chart_b_place`, its `one_motion` part) each frame: on, and the
## supernova's age and place for its light (`ChartSky.supernova_at`, the chart's own).
static func chart(m: ShaderMaterial, g: Dictionary, t: float, calm: bool) -> void:
	if not on():
		return
	m.set_shader_parameter("u_one", true)
	var sn: Dictionary = {} if calm else ChartSky.supernova_at(g.b_sn, t, false)
	m.set_shader_parameter("u_one_sn", Vector4(-9.0, -9.0, -1.0, 0.0) if sn.is_empty() else Vector4(sn.xy.x, sn.xy.y, sn.age, 0.0))


## The map's cloud (`OneStyle.cut_map` each frame, `one_map.gdshaderinc`), `x` seconds after it opened: the drift's
## clock, held in its poses, and the supernova's place on the gas's sky and its age. Its light outlasts
## the star (`_Nova` lets its event go at 6.8 s).
static func map(m: ShaderMaterial, nova: Node2D, gas_off: Vector2, x: float) -> void:
	if not on():
		return
	if not DisplaySettings.reduced_motion:
		m.set_shader_parameter("one_drift", Vector2(floorf(x * DRIFT.y) / DRIFT.y * DRIFT.x, 1.0))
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
