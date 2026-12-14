class_name OneMotion
extends RefCounted

## Round 2's motion takes for ONE (Jon, Dec 14: all four), three of each, side by side: a harness's
## `onetake=drift:N,coredisc:N,knots:N,supernova:N` (N 1-3) only. Without it ONE is as it was.
## Why: docs/why/OneMotion.md

const IDEAS := ["drift", "coredisc", "knots", "supernova"]
## the map gas's drift (`drift` 1-3): how fast, and how many held poses a second
const DRIFT := [Vector2.ZERO, Vector2(1.0, 2.0), Vector2(1.5, 4.0), Vector2(2.0, 8.0)]

static var _takes: Dictionary = {}
static var _read := false
## the map's last supernova, its light kept after its star goes
static var _nova_last: Dictionary = {}


## The take of `idea` (0: none): ONE's only, from the command line once.
static func take(idea: String) -> int:
	if not _read:
		_read = true
		for a: String in OS.get_cmdline_user_args():
			if not a.begins_with("onetake="):
				continue
			for part: String in a.substr(8).split(","):
				var kv := part.split(":")
				if kv.size() == 2 and kv[0] in IDEAS:
					_takes[kv[0]] = clampi(int(kv[1]), 0, 3)
	return int(_takes.get(idea, 0)) if OneStyle.on() else 0


## The painted chart's place pass (`chart_b_place`, its `one_motion` part) each frame: the takes, and
## the supernova's age and place for its light (`ChartSky.supernova_at`, the chart's own).
static func chart(m: ShaderMaterial, g: Dictionary, t: float, calm: bool) -> void:
	var on := Vector4i(take("coredisc"), take("knots"), take("supernova"), 0)
	if on == Vector4i.ZERO:
		return
	m.set_shader_parameter("u_one", on)
	var sn: Dictionary = {} if calm or on.z == 0 else ChartSky.supernova_at(g.b_sn, t, false)
	m.set_shader_parameter("u_one_sn", Vector4(-9.0, -9.0, -1.0, 0.0) if sn.is_empty() else Vector4(sn.xy.x, sn.xy.y, sn.age, 0.0))


## The map's cloud (`SystemView.step`, `one_map.gdshaderinc`), `x` seconds after it opened: a drift
## take's clock, held in its poses, and the supernova's place on the gas's sky, its age and the take.
## Its light outlasts the star (`_Nova` lets its event go at 6.8 s).
static func map(m: ShaderMaterial, nova: Node2D, gas_off: Vector2, x: float) -> void:
	var dk := take("drift")
	if dk > 0 and not DisplaySettings.reduced_motion:
		var d: Vector2 = DRIFT[dk]
		m.set_shader_parameter("one_drift", Vector2(floorf(x * d.y) / d.y * d.x, float(dk)))
	var k := take("supernova")
	if k == 0 or nova == null:
		return
	var ev: Dictionary = nova.get("_ev")
	if not ev.is_empty():
		_nova_last = {"q": ev.q, "t0": ev.t0}
	var age: float = float(nova.get("view").wclock()) - float(_nova_last.get("t0", 0.0))
	if _nova_last.is_empty() or age > 20.0 or age < 0.0:
		m.set_shader_parameter("one_nova", Vector4(-9999.0, -9999.0, -1.0, float(k)))
		return
	var at: Vector2 = (_nova_last.q as Vector2) + (nova.get("off") as Vector2) - gas_off
	m.set_shader_parameter("one_nova", Vector4(at.x, at.y, age, float(k)))
