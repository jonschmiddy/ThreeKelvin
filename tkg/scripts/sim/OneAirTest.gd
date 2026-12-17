extends Node

## ONE'S AIR AS THICK AS THE WORLD'S (Jon, Dec 16): every kind with air has a level (`OneStyle.AIR`),
## every kind without has none, the giants the thickest, and `planet.gdshader`'s depth and strength rise
## level by level. `tools/dev/godot.sh --headless --path tkg -- sheet=OneAirTest`
## Why: docs/why/OneStyle.md#lit-air

const SHADER := "res://shaders/planet.gdshader"

var h := Harness.new()


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	for k: StringName in Worlds.WORLD:
		var W: Dictionary = Worlds.WORLD[k]
		var lv := OneStyle.air_of(k)
		if W.has("atm"):
			h._ok("%s has air, level %d" % [k, lv], lv >= OneStyle.AIR_THIN and lv <= OneStyle.AIR_GIANT)
			h._ok("%s is listed in OneStyle.AIR" % k, OneStyle.AIR.has(k))
		else:
			h._ok("%s has no air and gets none" % k, lv == 0)
		if bool(W.get("giant", false)):
			h._ok("%s, a giant, has the thickest air" % k, lv == OneStyle.AIR_GIANT)
	for k: StringName in OneStyle.AIR:
		h._ok("OneStyle.AIR's %s is a world with air" % k, Worlds.WORLD.has(k) and (Worlds.WORLD[k] as Dictionary).has("atm"))
	for k: StringName in [&"verdant", &"ocean"]:
		h._ok("%s, an earth-like world, has a modest air" % k, OneStyle.air_of(k) == OneStyle.AIR_MODEST)
	for k: StringName in [&"desert", &"iron"]:
		h._ok("%s, a Mars, has a thin air" % k, OneStyle.air_of(k) == OneStyle.AIR_THIN)
	for k: StringName in [&"rock", &"moon", &"scorched"]:
		h._ok("%s, a Mercury, has none" % k, OneStyle.air_of(k) == 0)
	# (the shader's depth and strength per level, thin to a giant's, each more than the last)
	var src := FileAccess.get_file_as_string(SHADER)
	for name: String in ["ONE_AIR_D", "ONE_AIR_S"]:
		var re := RegEx.create_from_string("const float %s\\[4\\] = float\\[4\\]\\(([^)]*)\\)" % name)
		var m := re.search(src)
		var vals: Array[float] = []
		if m != null:
			for p: String in m.get_string(1).split(","):
				vals.append(float(p.strip_edges()))
		var rising := vals.size() == 4
		for i in range(1, vals.size()):
			rising = rising and vals[i] > vals[i - 1]
		h._ok("%s rises from thin to a giant's (%s)" % [name, vals], rising)
	h.verdict("oneairtest")
	get_tree().quit(h.code())
