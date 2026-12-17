class_name ChartLife
extends RefCounted

## ONE's chart life (Jon's picks, Dec 14): new stars in the pink knots, each one's light pushing a bubble
## of pink gas out through the arm, and the pulsar marks' beams sweeping past you. ONE only, never under
## reduced motion; in any other style nothing here runs. Why: docs/why/ChartLife.md

## A galaxy makes new stars when it still has gas: GalaxyGen's `gas`, the share its clouds and knots
## are rolled from. Under this none (the anemic spiral, the lenticulars, the old balls, the merger).
## Why: docs/why/ChartLife.md#which-galaxies
const BIRTH_GAS := 0.5
## Births a minute in each pink knot, at a gas of 1 (a starburst's 1.9 makes them twice as often).
const BIRTH_RATE := 1.4
## A pulsar mark's turn: seconds a turn, the least and the spread between pulsars.
const SPIN := Vector2(2.6, 1.4)
## The beams' cone: how far the spin axis leans from the line of sight, and the beams from the axis (rad).
## Equal, so once a turn a beam points straight at you.
const CONE := 0.75


## The chart's life is on: ONE, and not under reduced motion.
static func on() -> bool:
	return OneStyle.on() and not DisplaySettings.reduced_motion


## Births a minute in a pink knot of this galaxy: none where it has too little gas to make stars.
static func birth_rate(p: Dictionary) -> float:
	var gas := float(p.get("gas", 0.0))
	return 0.0 if gas < BIRTH_GAS else BIRTH_RATE * gas


## The painted chart's place pass each frame (`ChartPainted.feed_events`): the births a minute, zero
## when off, so the other styles draw as they did.
static func chart(m: ShaderMaterial, g: Dictionary) -> void:
	m.set_shader_parameter("u_life", birth_rate(g.get("p", {}) as Dictionary) if on() else 0.0)


## At the start of the chart's marks (`MapChart._draw_chart`): the pulsars it draws this time are noted
## afresh, and the layer that turns them made the first time.
static func begin(chart: Control) -> void:
	var mk := (chart.get_meta(&"chart_life") as Marks) if chart.has_meta(&"chart_life") else null
	if not on():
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
	if n.type != MapGen.NodeType.PULSAR or not on():
		return false
	var mk := (chart.get_meta(&"chart_life") as Marks) if chart.has_meta(&"chart_life") else null
	if mk == null:
		return false
	mk.list.append([n, size, main, under, flat])
	return true


## One pulsar's turning mark centred on `cp` (the glyph's centre pixel): the beams swing round a cone
## leaning toward you, so they shorten as one comes round to face you, and the star flashes white as
## it does; the far one points away. Each pulsar turns at its own speed from its own angle.
static func draw_pulsar(ci: CanvasItem, cp: Vector2, index: int, size: int, main: Color, under: Color,
		flat: bool, t: float) -> void:
	var reach := 5.7 if size >= ChartGlyphs.BIG else 4.3
	# lit pixels: offset -> code (MapGlyphs': 0 M the ink, 1 m it faded, 2 I ice)
	var lit: Dictionary[Vector2i, int] = {Vector2i.ZERO: 2}
	for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		lit[d] = 0
	var per := SPIN.x + SPIN.y * fposmod(float(index) * 0.3819, 1.0)
	var w := TAU * t / per + float(index) * 1.7
	var az := float(index) * 2.39996
	var ax := Vector3(sin(CONE) * cos(az), sin(CONE) * sin(az), cos(CONE))
	var e1 := Vector3(cos(CONE) * cos(az), cos(CONE) * sin(az), -sin(CONE))
	var e2 := ax.cross(e1)
	var b := ax * cos(CONE) + (e1 * cos(w) + e2 * sin(w)) * sin(CONE)
	var fl := Vector2(b.x, b.y)
	if fl.length() > 0.05:
		_beams(lit, fl.normalized(), 2.0 + (reach - 2.0) * fl.length())
	# facing you: the plus goes white, then the four corners light
	var face := clampf((b.z - 0.86) / 0.14, 0.0, 1.0)
	if face > 0.3:
		for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			lit[d] = 2
	if face > 0.7:
		for d: Vector2i in [Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1)]:
			lit[d] = 0
	_put(ci, cp, lit, main, under, flat)


## The two beams along `u` out to `reach` px, bright near the star and faded past 3.6 px, in whole pixels.
static func _beams(lit: Dictionary[Vector2i, int], u: Vector2, reach: float) -> void:
	var r := 2.0
	while r <= reach + 0.01:
		for s in [1.0, -1.0]:
			var q := Vector2i((u * r * s).round())
			if absi(q.x) + absi(q.y) > 1 and not lit.has(q):
				lit[q] = 0 if r < 3.6 else 1
		r += 0.35


static func _put(ci: CanvasItem, cp: Vector2, lit: Dictionary[Vector2i, int], main: Color, under: Color,
		flat: bool) -> void:
	if under.a > 0.0:
		var rim: Dictionary[Vector2i, bool] = {}
		for c: Vector2i in lit:
			for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				if not lit.has(c + d):
					rim[c + d] = true
		for q: Vector2i in rim:
			ci.draw_rect(Rect2(cp + Vector2(q), Vector2.ONE), under, true)
	for c: Vector2i in lit:
		ci.draw_rect(Rect2(cp + Vector2(c), Vector2.ONE), MapGlyphs.ink(lit[c], main, flat), true)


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
		for e: Array in list:
			var n: MapGen.MapNode = e[0]
			var cp := ChartGlyphs.centre((chart as MapChart).screen_pos(n))
			ChartLife.draw_pulsar(self, cp, n.index, int(e[1]), e[2], e[3], bool(e[4]), t)
