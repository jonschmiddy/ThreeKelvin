extends Node

## ONE's map and chart motion and shadows as Jon picked them (Dec 14, round 4): the gas's drift on the
## frame's own clock with its swirls eased in, the supernova's ring on the frame's clock, the bolder world
## shadows, and a moon's shadow on its world on the map cast from the moon along its world's light.
## Headless: what each frame hands the shaders. Why: docs/why/OneMotion.md#map-drift

var h := Harness.new()
const SkyBakeS := preload("res://scripts/ui/sysmap/SkyBake.gd")
## the system whose moon's shadow crosses its world (seed 4242), and the frames watched there
const ECL_NODE := 10
const ECL_FRAMES := 1500


func _ok(what: String, c: bool) -> bool:
	return h._ok(what, c)


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	await get_tree().process_frame
	Rng.forced = 4242
	DisplaySettings.render_style = &"one"
	Run.start_new_run(&"graevor", int(HullData.Weight.MEDIUM))
	_static_checks()
	_chart_nova()
	var neb := -1
	for n: MapGen.MapNode in Run.map:
		if n.in_nebula and n.type == MapGen.NodeType.SYSTEM:
			neb = n.index
			break
	if _ok("seed 4242 has a system in a cloud (%d)" % neb, neb >= 0):
		await _cloud(neb)
	await _dust_where()
	await _eclipses(ECL_NODE)
	await _other_styles()
	h.verdict("onemaptest")
	get_tree().quit(h.code())


## A clear sky's lit dust, with no switch (Jon, Dec 17, "Dust = A"): on in a clear sky at take A's strength,
## off in a cloud (its gas is what the shadows fall on), round the black hole and at a pulsar (no shadow
## pass); and the drift a third of round 4's on a cloud's map ("Drift = a third").
func _dust_where() -> void:
	var want := {&"clear": -1, &"cloud": -1, &"pulsar": -1, &"core": -1}
	for n: MapGen.MapNode in Run.map:
		if n.type == MapGen.NodeType.STATION:
			continue
		var star := SystemLayout.of(n).star
		var k: StringName = &"pulsar" if star == SystemLayout.StarKind.PULSAR else &"core" if star == SystemLayout.StarKind.CORE \
			else &"cloud" if n.in_nebula else &"clear"
		if int(want[k]) < 0:
			want[k] = n.index
	for k: StringName in want:
		if int(want[k]) < 0:
			print("  (seed 4242 has no %s system)" % k)
			continue
		var map := await _open(int(want[k]))
		if not _ok("the %s map is up (%d)" % [k, int(want[k])], map != null):
			continue
		var sh: Dictionary = map.view.get_meta(&"one_shadow", {})
		var sm: ShaderMaterial = sh.get("scene")
		var on: bool = sm != null and sm.get_shader_parameter("dust_on") == true
		if k == &"clear":
			_ok("a clear sky's map draws the lit dust, at take A's %.2f (%d)" % [OneShadow.DUST, int(want[k])],
				on and is_equal_approx(float(sm.get_shader_parameter("dust_k")), OneShadow.DUST) and map.view._neb_mat == null)
		else:
			_ok("the %s map draws no dust (%d)" % [k, int(want[k])], not on)
		if k == &"cloud":
			await Harness.frames(get_tree(), 5)
			var dk: Variant = (map.view._neb_mat as ShaderMaterial).get_shader_parameter("one_drift_k") if map.view._neb_mat != null else null
			_ok("the cloud's drift is a third of round 4's (%s)" % [dk], dk != null and is_equal_approx(float(dk), 1.0 / 3.0))


## The map of system `sys`, opened as a player opens it.
func _open(sys: int) -> SystemMapScreen:
	Run.at = sys
	Run.map[sys].visited = true
	Router.show_system()
	await Harness.frames(get_tree(), 40)
	return Router.current as SystemMapScreen


func _static_checks() -> void:
	# (the shader's own caps, read from its file, are the ones the script sizes the margin by)
	var src := FileAccess.get_file_as_string("res://shaders/one_drift.gdshaderinc")
	_ok("one_drift's swirl cap is OneMotion.SWIRL_MOST (%.0f)" % OneMotion.SWIRL_MOST,
		src.contains("const float ONE_SWIRL_MOST = %.1f;" % OneMotion.SWIRL_MOST))
	_ok("one_drift's slide cap is OneMotion.SLIDE_MOST (%.0f)" % OneMotion.SLIDE_MOST,
		src.contains("const float ONE_SLIDE_MOST = %.1f;" % OneMotion.SLIDE_MOST))
	var most := OneMotion.SWIRL_MOST + OneMotion.SLIDE_MOST
	_ok("one_drift's swirl period is OneMotion.SWIRL_PERIOD (%.0f s)" % OneMotion.SWIRL_PERIOD,
		src.contains("6.2831853 * t / %.1f" % OneMotion.SWIRL_PERIOD))
	_ok("the swirls and a layer's slide stay inside the bake's margin (%.0f of %d px)" % [most, SkyBakeS.FIELD_MB * 2 - 4],
		most <= SkyBakeS.FIELD_MB * 2 - 4)
	_ok("no held poses left in the drift (the takes' switch and the round 2 poses gone)",
		not src.contains("one_drift_take") and not src.contains("floor(") and not ("move(" in FileAccess.get_file_as_string("res://scripts/ui/OneMotion.gd")))
	_ok("the shadow is bolder than round 2's (step %.3f over 0.18) and its darkest still lets light through (%.2f)" % [OneShadow.STEP, 4.0 * OneShadow.STEP],
		OneShadow.STEP > 0.18 and 4.0 * OneShadow.STEP < 1.0)
	# LESS DRIFT (Jon, Dec 17: "half to a 1/3 as much. Keep the smoothness"; picked "a third"): the offsets
	# scaled, the clock not
	_ok("the drift's movement is a third of round 4's, swirls and slides alike, never its clock (%.3f)" % OneMotion.DRIFT_K,
		src.contains("sp - one_drift_k * oneSwirls(sp, one_drift.x)") and src.contains("return one_drift_k * (")
		and not src.contains("one_drift.x * one_drift_k") and is_equal_approx(OneMotion.DRIFT_K, 1.0 / 3.0))
	# LIT DUST (Jon, Dec 17; picked "Dust = A"): a clear sky's, in the shadow pass, with no switch
	var shp := FileAccess.get_file_as_string("res://shaders/one_shadow.gdshader")
	var osg := FileAccess.get_file_as_string("res://scripts/ui/OneShadow.gd")
	_ok("a clear sky's lit dust is drawn in the shadow pass, under the shadows, at take A's %.2f with no switch" % OneShadow.DUST,
		shp.contains("one_dust.gdshaderinc") and shp.contains("(sky + dl) * k") and is_equal_approx(OneShadow.DUST, 0.06)
		and not osg.contains("dust=") and not FileAccess.get_file_as_string("res://scripts/ui/OneMotion.gd").contains("driftk="))
	# SMOOTH MOTION (Jon, Dec 17: "the star in the back so laggy"): no held poses on the map, LOCAL or a fight
	var sv: Node = (load("res://scripts/ui/sysmap/SystemView.gd") as GDScript).new()
	sv.set("painted", true)
	var ls := LocalSky.new()
	ls.style = DisplaySettings.ONE
	ls.painted = true
	_ok("ONE moves every frame: no held poses on the map or LOCAL (%.3f, %.3f)" % [float(sv.call("pose", 1.37, 4.0)), ls.pose(1.37, 4.0)],
		is_equal_approx(float(sv.call("pose", 1.37, 4.0)), 1.37) and is_equal_approx(ls.pose(1.37, 8.0), 1.37))
	sv.free()
	ls.free()
	var pl := FileAccess.get_file_as_string("res://shaders/planet.gdshader")
	_ok("ONE steps a world's light by its brightness, in its own colour (no rings of red, yellow and green)",
		pl.contains("q = lm > 1e-5 ? lq / lm"))
	_ok("ONE's diamond glints hold steady, with no cross, and its water glint is light, not a flat oval",
		pl.contains("one_lit ? 0.75 :") and pl.contains("k < (one_lit ? 0 : 4)") and pl.contains("painted && !one_lit"))
	# reduced motion: no drift
	var was := DisplaySettings.reduced_motion
	DisplaySettings.reduced_motion = true
	var m := ShaderMaterial.new()
	OneMotion.map(m, null, Vector2.ZERO, 30.0)
	_ok("reduced motion: the gas does not drift", m.get_shader_parameter("one_drift") == null)
	DisplaySettings.reduced_motion = was


## The chart's supernova: its age the frame's own, not held in half seconds.
func _chart_nova() -> void:
	var g := {"b_sn": PackedVector2Array([Vector2(0.2, 0.1), Vector2(-0.3, 0.2)])}
	var t := -1.0
	for k in 2400:
		var sn := ChartSky.supernova_at(g.b_sn, k * 0.25, false)
		if not sn.is_empty() and float(sn.age) > 2.0 and float(sn.age) < 8.0:
			t = k * 0.25
			break
	if not _ok("a chart supernova to watch (t %.2f)" % t, t >= 0.0):
		return
	var m := ShaderMaterial.new()
	var ages: Array[float] = []
	for f in 30:
		OneMotion.chart(m, g, t + f / 60.0, false)
		ages.append((m.get_shader_parameter("u_one_sn") as Vector4).z)
	var even := true
	for f in range(1, ages.size()):
		even = even and absf(ages[f] - ages[f - 1] - 1.0 / 60.0) < 1e-4
	_ok("the chart's supernova ring runs on the frame's clock (age %.3f to %.3f, a 60th a frame)" % [ages[0], ages[-1]], even)


## The map in a cloud: the drift's clock a frame at a time, its swirls eased in, the supernova's age
## the frame's own, and the bolder shadows on the gas and the plane.
func _cloud(sys: int) -> void:
	var map := await _open(sys)
	if not _ok("the map in a cloud is up (%d)" % sys, map != null and map.view._neb_mat != null):
		return
	var v = map.view
	var m: ShaderMaterial = v._neb_mat
	var xs: Array[float] = []
	for f in 360:
		await get_tree().process_frame
		var d: Variant = m.get_shader_parameter("one_drift")
		xs.append((d as Vector2).x if d != null else -1.0)
	var moved := 0
	for f in range(1, xs.size()):
		moved += 1 if xs[f] > xs[f - 1] else 0
	_ok("the drift's clock moves every frame, no held poses (%d of %d)" % [moved, xs.size() - 1], moved == xs.size() - 1)
	# (the swirls are found in the bake read back from the GPU: none headless, so checked only where found)
	if m.has_meta(&"one_swirl"):
		var x0 := float(m.get_meta(&"one_swirl_x"))
		var worst := 0.0
		for s: Vector4 in (m.get_meta(&"one_swirl") as PackedVector4Array):
			worst = maxf(worst, absf(sin(TAU * x0 / OneMotion.SWIRL_PERIOD + s.w)))
		_ok("each swirl starts unwound where it was found (sin of its turn %.4f)" % worst, worst < 1e-3)
	else:
		print("  (no swirls found headless: the bake is not read back without a GPU)")
	# the supernova
	v._nova.auto = false
	v.nova_now(Vector2(385, 135))
	var ages: Array[float] = []
	for f in 40:
		await get_tree().process_frame
		var nv: Variant = m.get_shader_parameter("one_nova")
		ages.append((nv as Vector4).z if nv != null else -1.0)
	var steps := 0
	for f in range(1, ages.size()):
		steps += 1 if ages[f] > ages[f - 1] and ages[f - 1] >= 0.0 else 0
	_ok("the map's supernova ring grows every frame, not in half-second steps (%d of %d)" % [steps, ages.size() - 1], steps >= ages.size() - 2)
	# the shadows
	var meta: Dictionary = v.get_meta(&"one_shadow", {})
	_ok("the map's world shadows are on", not meta.is_empty())
	if not meta.is_empty():
		var mats: Array = [meta.scene, meta.lines, v._fabric._mat]
		var all := true
		for sm: ShaderMaterial in mats:
			all = all and is_equal_approx(float(sm.get_shader_parameter("sh_step")), OneShadow.STEP)
		_ok("the gas, the orbits and the grid all take the bolder step (%.3f)" % OneShadow.STEP, all)


## A moon's shadow on its world, on the map: cast from where the moon is drawn, along its world's light,
## which points from the world toward the sun; wide on the map (`ecl_map`), and seen on the face.
func _eclipses(sys: int) -> void:
	var map := await _open(sys)
	if not _ok("the map of system %d is up" % sys, map != null):
		return
	var v = map.view
	var worlds := 0
	var flagged := true
	for i: int in v._views:
		var vm: ShaderMaterial = v._views[i].world_mat()
		if vm == null:
			continue
		worlds += 1
		flagged = flagged and vm.get_shader_parameter("ecl_map") == true and vm.get_shader_parameter("ecl") == true
	_ok("every world on ONE's map draws its moons' shadows wide (%d worlds)" % worlds, worlds > 0 and flagged)
	await _fine_worlds(v)
	var checked := 0
	var wrong := 0
	var seen := 0
	var away := 0
	for f in ECL_FRAMES:
		await get_tree().process_frame
		var ml: Array = v._moons.positions(0.0)
		for i: int in v._views:
			var vm: ShaderMaterial = v._views[i].world_mat()
			var n := int(vm.get_shader_parameter("n_moon_sh")) if vm != null else 0
			if n == 0:
				continue
			var ms: PackedVector4Array = vm.get_shader_parameter("moon_sh")
			var L: Vector3 = (vm.get_shader_parameter("light") as Vector3).normalized()
			var r := float(vm.get_shader_parameter("r"))
			var mine: Array = ml.filter(func(e: Dictionary) -> bool: return int(e.i) == i)
			# its light points from the world toward the sun as the screen shows it
			var to_sun: Vector2 = v.star_screen(-1) - v.world_c(i)
			if to_sun.length() > 1.0 and Vector2(L.x, L.y).dot(to_sun) <= 0.0:
				away += 1
			for k in mini(n, mine.size()):
				checked += 1
				var e: Dictionary = mine[k]
				var rel: Vector2 = (e.c as Vector2) - v.world_c(i)
				var M := Vector3(ms[k].x, ms[k].y, ms[k].z)
				if M.distance_to(Vector3(rel.x, rel.y, float(e.z))) > 0.01:
					wrong += 1
				# where the line from the moon away from the light meets the world
				var b := M.dot(L)
				var disc := b * b - (M.dot(M) - r * r)
				if disc < 0.0 or b - sqrt(disc) <= 0.0:
					continue
				var p := M - L * (b - sqrt(disc))
				if p.z > 0.0 and (p / r).dot(L) > 0.0:
					seen += 1
	_ok("each moon's shadow is cast from where the moon is drawn, frame by frame (%d of %d off)" % [wrong, checked], checked > 0 and wrong == 0)
	_ok("each world's light points toward its sun on the screen, so the shadow falls away from it (%d frames not)" % away, away == 0)
	_ok("a moon's shadow lands on the lit face it shows in %d of %d world frames" % [seen, checked], seen > 0)
	await _moon_zoom(map)


## A moon's shadow on the map narrows as the map zooms out (Jon, Dec 16: "too big when the planet is zoomed
## out"): today's width at the closest zoom, the moon's own at the opening zoom, smoothly by zoom, on every
## world every frame, so no frame of a wheel jumps.
func _moon_zoom(map: SystemMapScreen) -> void:
	_ok("the moon's shadow is today's at the closest zoom (%.1f) and the moon's size at the opening zoom (%.3f)"
		% [OneShadow.MOON_NEAR, OneShadow.MOON_FAR],
		is_equal_approx(OneShadow.moon_k(OneShadow.MOON_NEAR), 1.0) and is_equal_approx(OneShadow.moon_k(OneShadow.MOON_FAR), 0.0)
		and is_equal_approx(OneShadow.moon_k(0.2), 0.0) and is_equal_approx(OneShadow.moon_k(9.0), 1.0))
	var prev := OneShadow.moon_k(0.3)
	var most := 0.0
	var rises := true
	for s in 600:
		var k := OneShadow.moon_k(0.3 * pow(4.2 / 0.3, float(s) / 599.0))
		most = maxf(most, absf(k - prev))
		rises = rises and k >= prev
		prev = k
	_ok("its width only grows as you zoom in, never by more than %.3f a 600th of the range (no step)" % most, rises and most < 0.01)
	var v = map.view
	var bad := 0
	var frames := 0
	var zooms := PackedFloat32Array()
	map._zoom_to = v.ZOOM_MAX
	for f in 90:
		await get_tree().process_frame
		var k := OneShadow.moon_k(v.zoom)
		frames += 1
		zooms.append(v.zoom)
		for i: int in v._views:
			var vm: ShaderMaterial = v._views[i].world_mat()
			if vm != null and not is_equal_approx(float(vm.get_shader_parameter("ecl_zoom_k")), k):
				bad += 1
	_ok("while the map zooms in (%.3f to %.3f) every world's shadow follows the zoom each frame (%d off)"
		% [zooms[0], zooms[zooms.size() - 1], bad], frames > 0 and bad == 0 and zooms[zooms.size() - 1] > zooms[0])


## ONE's map (Jon, Dec 17, "Can't they glide smoothly?"): every world at its true place each frame, moving
## by fractions of a pixel, its blocks fixed to it and mixed only across a seam (`one_glide.gdshaderinc`).
func _fine_worlds(v) -> void:
	var sampled := true
	for i: int in v._views:
		sampled = sampled and v._views[i].half_px
	_ok("ONE's worlds draw over the half-size picture, their blocks fixed to them (%d worlds)" % v._views.size(),
		v.fine and v._worlds.get_parent() == v and not v._views.is_empty() and sampled)
	var off := 0
	var part := 0
	var moved := 0
	var steps := 0
	var last := {}
	for f in 120:
		await get_tree().process_frame
		for i: int in v._views:
			var a: Vector2 = v.at[i]
			var p: Vector2 = v.pos[i]
			var ex: Vector2 = v.screen(p.x, p.y)
			if a.distance_to(ex) > 1e-3:
				off += 1
			if not is_equal_approx(a.x, roundf(a.x)) or not is_equal_approx(a.y, roundf(a.y)):
				part += 1
			if last.has(i):
				steps += 1
				var d: Vector2 = a - last[i]
				if d.length() > 1e-4 and d.length() < 1.0:
					moved += 1
			last[i] = a
	_ok("the worlds sit at their true places (%d off), between pixels (%d of the places)" % [off, part], off == 0 and part > 0)
	_ok("a world moves by a fraction of a pixel a frame (%d of %d steps)" % [moved, steps], steps > 0 and moved * 10 >= steps * 9)
	var src := ""
	for f: String in ["res://shaders/planet.gdshader", "res://shaders/planet_ring.gdshader", "res://shaders/shattered.gdshader", "res://shaders/sun.gdshader"]:
		src += FileAccess.get_file_as_string(f)
	_ok("the world, its ring, the broken world and the sun glide alike (`one_glide`)",
		src.count('#include "res://shaders/one_glide.gdshaderinc"') == 4 and src.count("vec4 w = glide_w(u, fwidth(u), b0);") == 4)
	var fs: Variant = Router.field.get("_painted") if Router.field != null else null
	var dm: ShaderMaterial = (fs as LocalSky).deep_mat if fs is LocalSky else null
	var dr: Variant = dm.get_shader_parameter("one_drift") if dm != null else null
	if dm == null:
		print("  (no field sky to drift: %s, glow %s)" % [fs, v._glow != null])
	else:
		_ok("the clear sky's clouds drift on the map's clock (%s)" % [dr], dr is Vector2 and (dr as Vector2).y == 1.0 and (dr as Vector2).x > 1.0)
	var fd := FileAccess.get_file_as_string("res://shaders/field_deep.gdshader")
	_ok("the clear sky's clouds drift as a cloud system's gas does (`one_drift`, its layers)",
		fd.contains('#include "res://shaders/one_drift.gdshaderinc"') and fd.contains("oneLayer(lay, dp)") and not fd.contains("one_cloud"))


## Off ONE (PAINTED) the map's worlds keep their shadows as they were; ONE's LOCAL keeps its own.
func _other_styles() -> void:
	DisplaySettings.render_style = &"painted"
	var map := await _open(ECL_NODE)
	if _ok("PAINTED's map is up", map != null):
		var off := true
		for i: int in map.view._views:
			var vm: ShaderMaterial = map.view._views[i].world_mat()
			off = off and (vm == null or vm.get_shader_parameter("ecl_map") != true)
		var no_k := true
		for i: int in map.view._views:
			var vm: ShaderMaterial = map.view._views[i].world_mat()
			no_k = no_k and (vm == null or vm.get_shader_parameter("ecl_zoom_k") == null)
		_ok("PAINTED's worlds keep their moon shadows as they were (no ecl_map)", off)
		_ok("PAINTED's worlds' moon shadows do not narrow by zoom (no ecl_zoom_k)", no_k)
		var nm: ShaderMaterial = map.view._neb_mat
		_ok("PAINTED's gas has no ONE drift", nm == null or nm.get_shader_parameter("one_drift") == null)
		var blocks := true
		for i: int in map.view._views:
			blocks = blocks and int(map.view.at[i].x) % 2 == 0 and int(map.view.at[i].y) % 2 == 0 and not map.view._views[i].half_px
		_ok("PAINTED's worlds stay in the half-size picture, on its blocks", not map.view.fine and map.view._worlds.get_parent() == map.view._scene and blocks)
	DisplaySettings.render_style = &"one"
	# (LOCAL builds no worlds headless: its stills hold it 0 px; here, nothing on LOCAL's side sets it)
	var local_sets := 0
	for f: String in ["res://scripts/ui/LocalSky.gd", "res://scripts/ui/LocalLife.gd", "res://scripts/ui/planets/PlanetView.gd"]:
		local_sets += FileAccess.get_file_as_string(f).count("ecl_map")
	var sh := FileAccess.get_file_as_string("res://scripts/ui/OneShadow.gd")
	_ok("only the map's dressing sets ecl_map, so LOCAL's eclipses stay as they were (%d on LOCAL's side)" % local_sets,
		local_sets == 0 and sh.count("ecl_map") == 1 and sh.find("ecl_map") > sh.find("static func dress_map") and sh.find("ecl_map") < sh.find("static func step_map"))
