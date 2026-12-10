extends Node

## Stills of the banner shipyard as a player sees it: rest, picked, pointed at,
## the tarps, a tarp pointed at and clicked (nothing answers), an unmade set's COMING SOON, and with `dev` every
## other set with nothing picked (its badge, lore and bonus) and its heavy picked (or its tarps, unfinished).
## `-- sheet=YardFrontShot out=<dir> [dev|nodev]`, needs a window; `nodev`: a fresh profile's banners from the editor.
## `set=<id> [won=<id>]`: one still of that set settled, on a record won up to `won` (the scratch profile's).

var _out := ""


func _ready() -> void:
	_out = Harness.arg("out", "user://yardfront")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_out))
	_run.call_deferred()


func _run() -> void:
	await Harness.frames(get_tree(), 2)
	if OS.get_cmdline_user_args().has("dev") and DevMode.available:
		DevMode.enabled = true
	if OS.get_cmdline_user_args().has("nodev"):
		DevMode.enabled = false
	if Harness.arg("set", "") != "":
		await _one_set(StringName(Harness.arg("set", "")), StringName(Harness.arg("won", "")))
		return
	Router.new_run(4242)
	await _secs(3.0)
	var cs := Router.current as ChassisSelect
	if cs == null:
		print("yardfrontshot: no hull pick")
		get_tree().quit(1)
		return
	_shot("1_rest")
	cs._pick_weight(HullData.Weight.MEDIUM)
	await _secs(1.0)
	_shot("2_picked")
	cs._band.key.notification(Control.NOTIFICATION_MOUSE_ENTER)
	await _secs(0.3)
	_shot("2b_launch_hover")
	cs._band.key.notification(Control.NOTIFICATION_MOUSE_EXIT)
	var heavy: YardStandSet = cs._yard.set_of(HullData.Weight.HEAVY)
	heavy.notification(Control.NOTIFICATION_MOUSE_ENTER)
	await _secs(0.8)
	_shot("3_hover")
	heavy.notification(Control.NOTIFICATION_MOUSE_EXIT)
	await _secs(0.5)
	cs._select(DB.STARTABLE.find(&"thalpyr"))
	await _secs(0.3)
	_shot("4_locked_drop")
	await _secs(2.5)
	_shot("5_locked")
	var light: YardStandSet = cs._yard.set_of(HullData.Weight.LIGHT)
	light.notification(Control.NOTIFICATION_MOUSE_ENTER)
	await _secs(0.8)
	_shot("6_locked_hover")
	light.notification(Control.NOTIFICATION_MOUSE_EXIT)
	cs._pick_weight(HullData.Weight.LIGHT)
	await _secs(0.6)
	_shot("7_locked_tarp_clicked")
	cs._select(DB.STARTABLE.find(&"redline"))
	await _secs(2.5)
	_shot("7b_coming_soon")
	if DevMode.enabled:
		for i in DB.STARTABLE.size():
			if DB.STARTABLE[i] == &"korvan":
				continue
			cs._select(i)
			if cs.open():
				cs.deselect()
				await _secs(0.6)
				_shot("8_%s_rest" % DB.STARTABLE[i])
			cs._pick_weight(HullData.Weight.HEAVY)
			# an unfinished manufacturer's tarps (Jon, Dec 3) are shot settled, not mid-drop
			await _secs(0.6 if cs.open() else 2.5)
			_shot("8_%s" % DB.STARTABLE[i])
	print("yardfrontshot: done, %s" % _out)
	get_tree().quit()


## The record won with every manufacturer up to `won`, a new run, `m`'s set, its tarps settled.
func _one_set(m: StringName, won: StringName) -> void:
	var runs: Array = []
	for c: StringName in Unlocks.CHAIN.slice(0, Unlocks.CHAIN.find(won) + 1):
		runs.append({"outcome": int(RunHistory.Outcome.WON), "chassis_manufacturer": String(c)})
	var f := FileAccess.open(RunHistory.path, FileAccess.WRITE)
	f.store_string(JSON.stringify({"version": RunHistory.VERSION, "runs": runs}))
	f.close()
	Router.new_run(4242)
	await _secs(2.0)
	var cs := Router.current as ChassisSelect
	if cs == null:
		print("yardfrontshot: no hull pick")
		get_tree().quit(1)
		return
	cs._select(DB.STARTABLE.find(m))
	await _secs(3.0)
	_shot("set_%s_%s" % [m, "dev" if DevMode.enabled else ("won_" + String(won) if won != &"" else "fresh")])
	print("yardfrontshot: done, %s" % _out)
	get_tree().quit()


func _secs(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _shot(name: String) -> void:
	var img := get_tree().root.get_texture().get_image()
	img.save_png("%s/%s.png" % [_out, name])
	print("  wrote %s/%s.png (%dx%d)" % [_out, name, img.get_width(), img.get_height()])
