class_name ChartLife
extends RefCounted

## TAKES FOR JON (Dec 14, ideas 10 and 11): new stars in the pink knots, and the pulsar marks turning,
## three takes each behind a harness's `chartlife=birth:N,pulsar:N`. ONE only, never under reduced
## motion; without the switch nothing here runs and the chart is one-picks'. Why: docs/why/ChartLife.md

## A galaxy makes new stars when it still has gas: GalaxyGen's `gas`, the share its clouds and knots
## are rolled from. Under this none (the anemic spiral, the lenticulars, the old balls, the merger).
## Why: docs/why/ChartLife.md#which-galaxies
const BIRTH_GAS := 0.5
## Births a minute in each pink knot, at a gas of 1 (a starburst's 1.9 makes them twice as often).
const BIRTH_RATE := 4.0
## At most this many pulsars' beams in the gas (take 3), the place pass's `u_life_psr`.
const MAX_PSR := 8
## A pulsar mark's turn: seconds a turn, the least and the spread between pulsars.
const SPIN := Vector2(2.6, 1.4)
## Take 2's cone: how far the spin axis leans from the line of sight, and the beams from the axis (rad).
## Equal, so once a turn a beam points straight at you.
const CONE := 0.75

static var _takes := {}
static var _read := false
## Pulsar take 3: each drawn pulsar's mark, node index -> (chart px x, y, its beams' reach px), as the
## marks' layer drew it last, so the beams in the gas leave the mark itself; and each remnant's reach.
static var _beams_at: Dictionary[int, Vector3] = {}
static var _reach: Dictionary[int, float] = {}


## The take of `idea` (&"birth", &"pulsar") a harness's `chartlife=` names, 1 to 3; 0 for none,
## off ONE and under reduced motion.
static func take(idea: StringName) -> int:
	if not OneStyle.on() or DisplaySettings.reduced_motion:
		return 0
	if not _read:
		_read = true
		for a in OS.get_cmdline_user_args():
			if a.begins_with("chartlife="):
				for part in a.substr(10).split(","):
					var kv := part.split(":")
					if kv.size() == 2:
						_takes[StringName(kv[0])] = clampi(int(kv[1]), 0, 3)
	return int(_takes.get(idea, 0))


## Births a minute in a pink knot of this galaxy: none where it has too little gas to make stars.
static func birth_rate(p: Dictionary) -> float:
	var gas := float(p.get("gas", 0.0))
	return 0.0 if gas < BIRTH_GAS else BIRTH_RATE * gas


## The painted chart's place pass each frame (`ChartPainted.feed_events`): the birth take and its rate,
## and for pulsar take 3 the beams' places and angles. Zero when off, so PAINTED draws as it did.
static func chart(m: ShaderMaterial, g: Dictionary, t: float) -> void:
	var b := take(&"birth")
	var rate := birth_rate(g.get("p", {}) as Dictionary) if b > 0 else 0.0
	m.set_shader_parameter("u_life", Vector4(float(b) if rate > 0.0 else 0.0, rate, 0.0, 0.0))
	if take(&"pulsar") != 3:
		m.set_shader_parameter("u_life_np", 0)
		return
	var arr := PackedVector4Array()
	arr.resize(MAX_PSR)
	var n := 0
	for idx: int in _beams_at:
		if n >= MAX_PSR:
			break
		var e: Vector3 = _beams_at[idx]
		arr[n] = Vector4(e.x, e.y, e.z, spin(idx, t))
		n += 1
	m.set_shader_parameter("u_life_psr", arr)
	m.set_shader_parameter("u_life_np", n)


## How far a pulsar's beams reach on the screen (px): past the remnant it sits in, as the chart draws it
## (`MapChart._proj`'s scale), or a little way where it has none.
static func beam_px(chart: MapChart, n: MapGen.MapNode) -> float:
	if not _reach.has(n.index):
		var reach := 0.04
		var cl := NebulaField.shell_of(n.gal)
		if cl != null:
			for l in cl.lobes.size():
				reach = maxf(reach, (cl.lobes[l] as Vector2).length() + cl.lobe_r[l] * NebulaField.EXTENT)
		_reach[n.index] = reach
	return float(_reach[n.index]) * chart.chart_radius() * MapChart.DISC * chart.zoom * 1.1


## A pulsar's beam on the screen at clock t (rad): each turns at its own speed from its own angle.
static func spin(index: int, t: float) -> float:
	var per := SPIN.x + SPIN.y * fposmod(float(index) * 0.3819, 1.0)
	return fposmod(float(index) * 2.39996 + TAU * t / per, TAU)


## At the start of the chart's marks (`MapChart._draw_chart`): the pulsars it draws this time are noted
## afresh, and the layer that turns them made the first time.
static func begin(chart: Control) -> void:
	var mk := (chart.get_meta(&"chart_life") as Marks) if chart.has_meta(&"chart_life") else null
	if take(&"pulsar") == 0:
		if mk != null:
			mk.list.clear()
		return
	if mk == null:
		mk = Marks.new()
		mk.chart = chart
		mk.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		mk.mouse_filter = Control.MOUSE_FILTER_IGNORE
		# (its rims are the chart's key green, made the void only over bright sky by the chart's material)
		mk.use_parent_material = true
		chart.set_meta(&"chart_life", mk)
		# (not while the chart draws)
		chart.add_child.call_deferred(mk)
	mk.list.clear()
	mk.queue_redraw()


## A pulsar's mark, drawn by the layer that turns it instead of `ChartGlyphs`: true when it took it.
static func pulsar_mark(chart: Control, n: MapGen.MapNode, size: int, main: Color, under: Color, flat: bool) -> bool:
	if n.type != MapGen.NodeType.PULSAR or take(&"pulsar") == 0:
		return false
	var mk := (chart.get_meta(&"chart_life") as Marks) if chart.has_meta(&"chart_life") else null
	if mk == null:
		return false
	mk.list.append([n, size, main, under, flat])
	return true


## One pulsar's turning mark centred on `cp` (the glyph's centre pixel), in the take's way.
static func draw_pulsar(ci: CanvasItem, cp: Vector2, index: int, size: int, main: Color, under: Color,
		flat: bool, t: float) -> void:
	var k := take(&"pulsar")
	var reach := 5.7 if size >= ChartGlyphs.BIG else 4.3
	# lit pixels: offset -> code (MapGlyphs': 0 M the ink, 1 m it faded, 2 I ice)
	var on: Dictionary[Vector2i, int] = {Vector2i.ZERO: 2}
	for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		on[d] = 0
	if k == 2:
		_cone(on, index, t, reach)
	else:
		var a := spin(index, t)
		var u := Vector2(cos(a), sin(a))
		# (take 3's beams are seen in the gas, `chart_life`: the mark keeps their near, bright part)
		_beams(on, u, 3.2 if k == 3 else reach)
	_put(ci, cp, on, main, under, flat)


## Take 2: the beams swing round a cone leaning toward you, so they shorten as one comes round to
## face you, and the star flashes white as it does; the far one points away.
static func _cone(on: Dictionary[Vector2i, int], index: int, t: float, reach: float) -> void:
	var per := SPIN.x + SPIN.y * fposmod(float(index) * 0.3819, 1.0)
	var w := TAU * t / per + float(index) * 1.7
	var az := float(index) * 2.39996
	var ax := Vector3(sin(CONE) * cos(az), sin(CONE) * sin(az), cos(CONE))
	var e1 := Vector3(cos(CONE) * cos(az), cos(CONE) * sin(az), -sin(CONE))
	var e2 := ax.cross(e1)
	var b := ax * cos(CONE) + (e1 * cos(w) + e2 * sin(w)) * sin(CONE)
	var flat := Vector2(b.x, b.y)
	if flat.length() > 0.05:
		_beams(on, flat.normalized(), 2.0 + (reach - 2.0) * flat.length())
	# facing you: the plus goes white, then the four corners light
	var face := clampf((b.z - 0.86) / 0.14, 0.0, 1.0)
	if face > 0.3:
		for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			on[d] = 2
	if face > 0.7:
		for d: Vector2i in [Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1)]:
			on[d] = 0


## The two beams along `u` out to `reach` px, bright near the star and faded past 3.6 px, in whole pixels.
static func _beams(on: Dictionary[Vector2i, int], u: Vector2, reach: float) -> void:
	var r := 2.0
	while r <= reach + 0.01:
		for s in [1.0, -1.0]:
			var q := Vector2i((u * r * s).round())
			if absi(q.x) + absi(q.y) > 1 and not on.has(q):
				on[q] = 0 if r < 3.6 else 1
		r += 0.35


static func _put(ci: CanvasItem, cp: Vector2, on: Dictionary[Vector2i, int], main: Color, under: Color,
		flat: bool) -> void:
	if under.a > 0.0:
		var rim: Dictionary[Vector2i, bool] = {}
		for c: Vector2i in on:
			for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				if not on.has(c + d):
					rim[c + d] = true
		for q: Vector2i in rim:
			ci.draw_rect(Rect2(cp + Vector2(q), Vector2.ONE), under, true)
	for c: Vector2i in on:
		ci.draw_rect(Rect2(cp + Vector2(c), Vector2.ONE), MapGlyphs.ink(on[c], main, flat), true)


## The layer over the chart's marks that draws its pulsars every frame, turning; the chart's own marks
## are drawn only when something moves, so they cannot turn there.
class Marks extends Control:
	var chart: Control = null
	## [node, size, ink, under, flat] for each pulsar the chart drew last
	var list: Array = []

	func _process(_delta: float) -> void:
		if not list.is_empty():
			queue_redraw()

	func _draw() -> void:
		var t := MapChart.clock()
		ChartLife._beams_at.clear()
		for e: Array in list:
			var n: MapGen.MapNode = e[0]
			var cp := ChartGlyphs.centre((chart as MapChart).screen_pos(n))
			ChartLife._beams_at[n.index] = Vector3(cp.x + 0.5, cp.y + 0.5, ChartLife.beam_px(chart as MapChart, n))
			ChartLife.draw_pulsar(self, cp, n.index, int(e[1]), e[2], e[3], bool(e[4]), t)
