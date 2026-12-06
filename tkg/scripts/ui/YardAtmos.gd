class_name YardAtmos
extends AtmosHost

## A STATION'S SHIPYARD HALL as a room the air draws in (`RoomAtmos`): Korvan's depot's air in each of the five
## halls (Jon, Dec 5). Its lamps are the hall's own (their levels the yard's, flicker and tired lamp included),
## its work the welder under the ship for sale and the grinder at the bench, its walkers the floor's crew and
## the forklift. Everything sits under the yard's own signs, names, deal TV and drones.
## Why: docs/why/RoomAtmos.md#shipyards

var scene: YardScene
var atmos: RoomAtmos = null
## Where the passes that read the bare hall go: straight after the hall's picture, before the wall's life.
var early: Control
var _lamp_of := PackedInt32Array()
var _walkers: Array[Vector4] = []
var _was: Dictionary = {}
var _was_t := -1.0


## Whether a hall at this level has air (it has a scene, and no `atmos=off`).
static func has_air(level: String) -> bool:
	return RoomAtmosDials.on() and not RoomAtmosDials.scene(StringName("yard_" + level)).is_empty()


## The air for a yard's hall (`has_air`). Its three layers are the yard's own, placed by it (`YardScene.setup`).
static func make(s: YardScene, e: Control, u: Control, a: Control) -> YardAtmos:
	var key := StringName("yard_" + s.level)
	var y := YardAtmos.new()
	y.id = key
	y.scene = s
	y.early = e
	y.under = u
	y.above = a
	for l: Dictionary in RoomAtmosDials.scene(key).get("lamps", []):
		y._lamp_of.append(int(l.get("yard", -1)))
	y.atmos = RoomAtmos.make(y)
	if y.atmos == null:
		return null
	y.atmos.build()
	return y


func atmos_size() -> Vector2:
	return Vector2(YardScene.W, YardScene.H)


func atmos_early() -> Control:
	return early


func atmos_early_at() -> int:
	return 0


func atmos_canvas() -> Transform2D:
	return scene.get_global_transform() if scene.is_inside_tree() else Transform2D.IDENTITY


## The hall's own lights (its lamps' glass, the city's windows, the string bulbs) stay as bright as the hall paints them.
func atmos_own() -> Texture2D:
	return scene.light.own_texture()


func atmos_viewport() -> Vector2:
	return scene.get_viewport().get_visible_rect().size if scene.is_inside_tree() else Vector2(960, 540)


## This yard tick: the hall's clock and who is walking, then the air.
func tick(at: float) -> void:
	t = at
	_walk(at)
	if atmos != null:
		atmos.tick()


## The yard is going: the kit and this host hold each other, so the kit lets go.
func release() -> void:
	if atmos != null:
		atmos.room = null
	atmos = null


## The cutaway moved or scaled the yard between ticks (`YardScene.sync_light`).
func sync() -> void:
	if atmos != null:
		atmos.place_on_screen()


## Each lamp's level: the yard's own weight for that ceiling lamp (E4's flicker, a tired lamp, a bulb's pop).
func atmos_levels() -> PackedFloat32Array:
	var out := PackedFloat32Array()
	var L := scene.light
	for i in _lamp_of:
		var n := int(L.ceil_idx[i]) if i >= 0 and i < L.ceil_idx.size() else -1
		out.append(clampf(L.nw[n], 0.0, 1.5) if n >= 0 and n < L.nw.size() else 1.0)
	return out


## The welder's torch while it burns (the lift's deck under it), and the bench grinder's wheel while it spins.
func atmos_work(_at: float) -> Array[Array]:
	var out: Array[Array] = []
	var life := scene.life
	if life == null:
		return out
	if bool(life.weld_now.get("on", false)):
		out.append([Vector2(float(life.weld_now["x"]), float(life.weld_now["y"])), 0, YardLife.LIFT.y])
	if bool(life.GRINDLIT.get("on", false)):
		out.append([Vector2(float(life.GRINDLIT["x"]), float(life.GRINDLIT["y"])), 1, YardLife.BENCH.y])
	return out


func atmos_walkers(_at: float) -> Array[Vector4]:
	return _walkers


## The crew on the floor and the forklift, each (x, feet row, x speed, 1 when drawn in front of the hulls),
## their speed from where the last tick had them.
func _walk(at: float) -> void:
	var life := scene.life
	_walkers.clear()
	if life == null:
		return
	var dt := at - _was_t if _was_t >= 0.0 else 0.0
	var now: Dictionary = {}
	for c: Dictionary in life.CREW + life.RUN:
		if not c.has("lastX"):
			continue
		var x := float(c["lastX"])
		var key := str(c.get("name", "")) + str(c.get("y", 0))
		now[key] = x
		var v := (x - float(_was.get(key, x))) / dt if dt > 0.0 else 0.0
		var y := float(c["y"])
		_walkers.append(Vector4(x, y, clampf(v, -60.0, 60.0), 0.0 if y < YardLife.SHIP_ROW else 1.0))
	if bool(life.FORKLIT.get("on", false)):
		var fx := float(life.FK.get("x", -999.0)) + 20.0
		var v2 := (fx - float(_was.get("fork", fx))) / dt if dt > 0.0 else 0.0
		now["fork"] = fx
		_walkers.append(Vector4(fx, float(life.FORKLIT["lane"]), clampf(v2, -60.0, 60.0), 1.0))
	_was = now
	_was_t = at
	# the kit takes eight: the nearest (the far lanes' tiny figures by the wall go first)
	if _walkers.size() > 8:
		_walkers.sort_custom(func(a: Vector4, b: Vector4) -> bool: return a.y > b.y)
		_walkers.resize(8)
