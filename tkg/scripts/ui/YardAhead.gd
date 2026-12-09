class_name YardAhead
extends Node

## The hull pick's work done behind the title: the next run's seed rolled now (`Rng.next_master`) and
## its open hulls sent to workers, one a frame; then, a quiet frame each, a yard drawn off the screen
## showing every room the hull pick can show, each built and kept (`ShipRoom.kept`), its shaders compiled.
## Why: docs/why/ChassisSelect.md#baked-behind-the-title

static var _node: YardAhead = null
## Held off by a bench's before (`YardLagBench rooms=0`): every room built and first drawn in the hall.
static var rooms_off := false
var _list: Array[HullData] = []
var _rooms: Array[StringName] = []
## The yard drawn off the screen, in a viewport of its own that is never shown and never ticks.
var _vp: SubViewport = null
var _yard: YardFront = null


## Begin, each time the title shows: nothing in a headless run, whose tests roll their own seeds.
static func start() -> void:
	if DisplayServer.get_name() == "headless":
		return
	if _node == null:
		_node = YardAhead.new()
		_node.name = "YardAhead"
		(Engine.get_main_loop() as SceneTree).root.add_child.call_deferred(_node)
	# (a bake already made or out for one is skipped by `bake_ahead`, a room kept is not shown again)
	_node._list = ChassisSelect.hulls_to_bake(0)
	_node._rooms = [] if rooms_off else rooms()


## Each room the hull pick can show, the hall's first: an open banner's, and the Old hangar for a locked one.
static func rooms() -> Array[StringName]:
	var out: Array[StringName] = []
	for m: StringName in DB.STARTABLE:
		var rid := ShipRoom.id_for(m, Unlocks.flyable(m))
		if not rid in out:
			out.append(rid)
	return out


## The seed a hull is baked with for the run about to start.
static func seed_of(h: HullData) -> int:
	return HullWear.seed_for(h, "", Rng.next_master())


func _input(event: InputEvent) -> void:
	ShaderWarm.note_input(event)


func _process(_dt: float) -> void:
	var title := Router.current is LauncherScreen
	# one hull a frame to a worker
	if title and not _list.is_empty():
		HullGrade.bake_ahead([_list.pop_front()], seed_of)
		return
	# one finished a frame made a texture, here or in the hall, so no click does it
	if HullGrade.take_done():
		return
	if not title:
		_drop_yard()
	# a step a quiet frame, never while the map's shaders compile: the yard, then each room in it
	elif not ShaderWarm.held() and (ShaderWarm.done() or ShaderWarm._node == null):
		while not _rooms.is_empty() and ShipRoom.is_kept(_rooms[0]):
			_rooms.pop_front()
		if not _rooms.is_empty():
			if _yard == null:
				_set_up()
			else:
				_show(_rooms.pop_front())
			return
		_drop_yard()
	if _yard == null and (not title or _rooms.is_empty()) and HullGrade._ahead.is_empty():
		queue_free()


## The yard, its banners and their cloth, drawn once with no room: a frame of its own.
func _set_up() -> void:
	_vp = SubViewport.new()
	_vp.size = Vector2i(YardFront.W, YardFront.H)
	_vp.disable_3d = true
	_vp.process_mode = Node.PROCESS_MODE_DISABLED
	_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(_vp)
	_yard = YardFront.new()
	_vp.add_child(_yard)
	_yard.setup()
	# (the hover's blur drawn too)
	_yard._blur.visible = true


## `rid` shown in the yard and drawn once.
func _show(rid: StringName) -> void:
	if rid == &"old":
		# a locked banner's tarps, which bake nothing
		var m: StringName = DB.STARTABLE[DB.STARTABLE.size() - 1]
		for x: StringName in DB.STARTABLE:
			if not Unlocks.flyable(x):
				m = x
		_yard.show_set(m, false, 0)
	else:
		# the room alone: a hull on its stands would bake with the last run's seed
		_yard.show_room(rid)
	# (no room sound from a yard nobody sees)
	if HangarSound.shared().room == _yard.room:
		HangarSound.shared().show_room(null, null)
	_vp.render_target_update_mode = SubViewport.UPDATE_ONCE


func _drop_yard() -> void:
	if _vp != null:
		_vp.queue_free()
	_vp = null
	_yard = null


func _exit_tree() -> void:
	if _node == self:
		_node = null
