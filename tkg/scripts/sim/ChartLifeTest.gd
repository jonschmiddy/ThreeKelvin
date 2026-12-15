extends Node

## ONE's chart life (`ChartLife`, Jon's picks, Dec 14) is ONE's alone: births and the turning pulsar
## marks on in ONE, off in every other style, off under reduced motion, none in a galaxy with no gas.
## Why: docs/why/ChartLife.md

var _tree: SceneTree
var h := Harness.new()

## Seed 4242's grand-design spiral (gas 0.94, one pulsar) and its anemic spiral (gas 0.22).
const KIND_GAS := 0
const KIND_ANEMIC := 4
const STYLES: Array[StringName] = [&"one", &"painted", &"radiant", &"simplified"]


func _ok(what: String, c: bool) -> bool:
	return h._ok(what, c)


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	_tree = get_tree()
	await Harness.frames(_tree, 2)
	var was := DisplaySettings.render_style
	_rates()
	await _chart()
	DisplaySettings.reduced_motion = false
	DisplaySettings.render_style = was
	h.verdict("chartlifetest")
	_tree.quit(h.code())


## The place pass's births a minute, as `ChartPainted.feed_events` sets them, per style and galaxy.
func _rates() -> void:
	var gas := GalaxyGen.roll(KIND_GAS)
	var anemic := GalaxyGen.roll(KIND_ANEMIC)
	print("  [rates] grand-design gas %.2f, anemic gas %.2f" % [float(gas.gas), float(anemic.gas)])
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/chart_b_place.gdshader")
	for st in STYLES:
		DisplaySettings.render_style = st
		for calm: bool in [false, true]:
			DisplaySettings.reduced_motion = calm
			ChartLife.chart(m, {"p": gas})
			var life := float(m.get_shader_parameter("u_life"))
			var want := st == DisplaySettings.ONE and not calm
			_ok("%s%s: the chart's life is %s (on %s, births a minute %.3f)" % [st, " calm" if calm else "",
				"on" if want else "off", ChartLife.on(), life], ChartLife.on() == want and (life > 0.0) == want)
		DisplaySettings.reduced_motion = false
		ChartLife.chart(m, {"p": anemic})
		_ok("%s: the anemic spiral makes no new stars (%.3f)" % [st, float(m.get_shader_parameter("u_life"))],
			float(m.get_shader_parameter("u_life")) == 0.0)
	# every kind: births only where the galaxy still has gas
	DisplaySettings.render_style = DisplaySettings.ONE
	var bad: Array[String] = []
	for k in GalaxyGen.count():
		var p := GalaxyGen.roll(k)
		if (ChartLife.birth_rate(p) > 0.0) != (float(p.get("gas", 0.0)) >= ChartLife.BIRTH_GAS):
			bad.append(GalaxyGen.type_name(k))
	_ok("every kind makes stars only with gas %.1f or more %s" % [ChartLife.BIRTH_GAS, bad], bad.is_empty())


## The real chart on the grand-design's pulsar: ONE takes its mark onto the turning layer, the other
## styles and reduced motion leave it to `ChartGlyphs`.
func _chart() -> void:
	Rng.forced = 4242
	Run.start_new_run(&"graevor", int(HullData.Weight.MEDIUM))
	Run.galaxy_kind = KIND_GAS
	Run.galaxy = GalaxyGen.roll(KIND_GAS)
	Run.map = MapGen.generate(Run.MAP_CANVAS)
	Run.at = 0
	Run.trail = PackedInt32Array([0])
	Run._range_cache.clear()
	Run.chart_from(Run.node_at())
	var psr: MapGen.MapNode = null
	for raw in Run.map:
		if (raw as MapGen.MapNode).type == MapGen.NodeType.PULSAR:
			psr = raw
			break
	if not _ok("seed 4242's grand-design has a pulsar", psr != null):
		return
	Router.show_starchart()
	await Harness.frames(_tree, 6)
	var ch := Router.current as StarchartScreen
	if not _ok("the star chart is up", ch != null and ch._chart != null):
		return
	ch.dismiss_primer()
	var mc := ch._chart
	mc.show_all = true
	for st: StringName in [&"one", &"painted", &"radiant", &"simplified", &"one"]:
		for calm: bool in ([false, true] if st == DisplaySettings.ONE else [false]):
			DisplaySettings.render_style = st
			DisplaySettings.reduced_motion = calm
			Sig.render_style_changed.emit()
			mc._go_to(1.6, -mc._proj_unit(psr.gal) * 1.6, false)
			mc.queue_redraw()
			await Harness.frames(_tree, 4)
			var mk := (mc.get_meta(&"chart_life") as ChartLife.Marks) if mc.has_meta(&"chart_life") else null
			var turning := mk != null and mk.is_inside_tree() and mk.list.any(func(e: Array) -> bool: return e[0] == psr)
			var want := st == DisplaySettings.ONE and not calm
			_ok("%s%s: the pulsar is drawn (%s), its mark %s" % [st, " calm" if calm else "", mc.drawn_ink.has(psr.index),
				"turning on the layer" if want else "ChartGlyphs' own"], mc.drawn_ink.has(psr.index) and turning == want)
