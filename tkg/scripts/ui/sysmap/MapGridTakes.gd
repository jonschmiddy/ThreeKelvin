extends RefCounted

## THE GRID'S TAKES set on each new system's map (`SystemMapScreen.grid_take`): the fabric's
## shader and look, or a pass of its own over the map where the fabric would be.
## Why: docs/why/SystemMapScreen.md#grid-takes-round-2

const FABRIC_A := preload("res://shaders/map_fabric_a.gdshader")
const SKY := preload("res://shaders/map_grid_sky.gdshader")
## the fabric's look for a take drawn as the grid (A D E I K)
const FABRIC_LOOK := {1: 0, 4: 1, 5: 2, 9: 3, 11: 4}
## the sky pass's look for a take with no grid (F G H J)
const SKY_LOOK := {6: 0, 7: 1, 8: 2, 10: 3}
## D: its wells deeper and wider
const D_WELLS := Vector2(1.6, 2.0)
## the fabric's values the sky pass reads too, copied each frame
const SHARED: Array[String] = ["origin", "zoom", "tilt", "edge", "star_d", "star_w", "wells", "n_wells",
	"hole", "worlds", "n_worlds", "field_tex", "field_at", "field_on"]


## Take `take` on `view`'s new fabric; the sky pass it needs (or null), `old`'s freed.
static func setup(view: Control, take: int, old: Node) -> Node:
	if old != null and is_instance_valid(old):
		old.queue_free()
	var fab: Node2D = view.get("_fabric")
	if fab == null:
		return null
	var fm: ShaderMaterial = fab.material
	if FABRIC_LOOK.has(take):
		fm.shader = FABRIC_A
		fm.set_shader_parameter("look", FABRIC_LOOK[take])
	fm.set_shader_parameter("wells_lit", take == 3)
	fm.set_shader_parameter("well_k", D_WELLS if take == 4 else Vector2.ONE)
	if not SKY_LOOK.has(take):
		return null
	fab.visible = false
	var r := GridPass.new()
	r.fab = fab
	r.size = Vector2(960, 540)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.process_priority = 1000
	var m := ShaderMaterial.new()
	m.shader = SKY
	m.set_shader_parameter("look", SKY_LOOK[take])
	r.material = m
	view.add_child(r)
	view.move_child(r, fab.get_index() + 1)
	return r


## The pass over the map for a take with no grid, on the fabric's values (after the view has set them).
class GridPass extends ColorRect:
	var fab: Node2D
	var clock := 0.0

	func _process(delta: float) -> void:
		if fab == null or not is_instance_valid(fab):
			return
		clock += delta
		var fm := fab.material as ShaderMaterial
		var m := material as ShaderMaterial
		for k: String in SHARED:
			m.set_shader_parameter(k, fm.get_shader_parameter(k))
		m.set_shader_parameter("clock", clock)
		m.set_shader_parameter("ma", fab.modulate.a)
