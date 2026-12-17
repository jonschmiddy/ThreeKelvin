extends Node

## One event filmed start to finish with a drawn pointer, for Jon's page on events that lodge malfunctions (Dec 17):
## `tools/dev/render.sh --path tkg --fixed-fps 30 --write-movie <dir>/x.avi -- sheet=EventMalfFilm [id=dead_hull]`.
## The event opens on your ship, the pointer rests on each choice (the price, then the card), then takes the first.
## Why: docs/why/OptionTable.md#malfunctions

const PTR := preload("res://scripts/sim/DeckFlyFilm.gd")

var _ptr := Vector2(480, 300)
var _cursor: Control = null
var _over: Control = null


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	var tree := get_tree()
	await tree.process_frame
	DisplayServer.window_set_size(DisplaySettings.HARNESS_WINDOW)
	for i in 4:
		await RenderingServer.frame_post_draw
	Router.animate_in_harness = true
	ZoomLadder.force = 1
	Rng.forced = Harness.seed_arg(1)
	Run.start_new_run(&"graevor", int(HullData.Weight.MEDIUM))
	var n: MapGen.MapNode = Run.map[11]
	Run.at = n.index
	n.visited = true
	OptionTable.ensure(n)
	SectorScreen._approached_at = n.index
	n.options.assign([StringName(Harness.arg("id", "dead_hull"))])
	Router.show_local()
	var top := CanvasLayer.new()
	top.layer = 127
	GameShell.input_target(tree).add_child(top)
	_cursor = PTR.Ptr.new()
	_cursor.size = Vector2(960, 540)
	_cursor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(_cursor)
	_move(_ptr)
	await _wait(2.5)
	var sc := Router.current as SectorScreen
	var d: LocalEventDrawer = sc.get("_events") if sc != null else null
	if d == null:
		print("eventmalffilm: no drawer")
		tree.quit(1)
		return
	d.open(0)
	var f := 0
	var ov: ShipChoices = null
	while f < 600:
		ov = d.get("_ship") as ShipChoices
		if ov != null and ov.showing and float(ov.get("_on_ship")) >= 1.0:
			break
		await tree.process_frame
		f += 1
	await _wait(0.6)
	for nm in ["Choice0", "Choice1", "Choice0"]:
		var t := ov.find_child(nm, false, false) as Control
		if t == null:
			continue
		await _glide(UiRect.of(t).get_center().round())
		_hover(t)
		await _wait(2.0)
	var go := ov.find_child("Choice0", false, false) as Control
	_push(_ptr, 1)
	await _wait(0.1)
	_push(_ptr, 0)
	await _wait(0.2)
	if d.page != &"result" and go != null:
		d.choose(0)
	_hover(null)
	await _glide(_ptr + Vector2(0, 120))
	await _wait(4.0)
	print("eventmalffilm: done at frame %d, dross %s" % [Engine.get_frames_drawn(), Run.dross])
	tree.quit()


func _wait(s: float) -> void:
	for i in maxi(1, roundi(s * 30.0)):
		await get_tree().process_frame


func _move(at: Vector2) -> void:
	_push(at)


func _push(at: Vector2, down: int = -1) -> void:
	var vp := GameShell.input_target(get_tree())
	if down >= 0:
		var mb := InputEventMouseButton.new()
		mb.button_index = MOUSE_BUTTON_LEFT
		mb.pressed = down == 1
		mb.position = at
		mb.global_position = at
		vp.push_input(mb)
	else:
		var mm := InputEventMouseMotion.new()
		mm.position = at
		mm.global_position = at
		mm.relative = at - _ptr
		vp.push_input(mm)
	_ptr = at
	_cursor.set("at", at)
	_cursor.queue_redraw()


func _glide(to: Vector2, s: float = 0.6) -> void:
	var from := _ptr
	var n := maxi(1, int(s * 30.0))
	for i in n:
		var u := float(i + 1) / float(n)
		_push(from.lerp(to, u * u * (3.0 - 2.0 * u)).round())
		await get_tree().process_frame


## Told, not felt: on the hidden desktop a pushed motion does not raise `mouse_entered` (`DeckFlyFilm._hover`).
func _hover(c: Control) -> void:
	if _over == c:
		return
	if _over != null and is_instance_valid(_over):
		_over.mouse_exited.emit()
	_over = c
	if c != null:
		c.mouse_entered.emit()
