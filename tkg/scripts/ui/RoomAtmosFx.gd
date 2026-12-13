class_name RoomAtmosFx
extends RefCounted

## The pieces `RoomAtmos` draws with: a multimesh of 1 px quads (motes, sparks, steam), its births on the
## CPU into a data texture the GPU flies them from, each post's mirror on the brushed deck, and Graevor's
## bar lamps hung on their cables.
## Why: docs/why/RoomAtmos.md#one-kit


static func quad_mesh() -> ArrayMesh:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)])
	a[Mesh.ARRAY_TEX_UV] = PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)])
	a[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2, 0, 2, 3])
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return mesh


## A steady hash of a number, 0 to 1 (the films' own).
static func hash1(n: float) -> float:
	return fposmod(sin(n * 12.9898 + 78.233) * 43758.5453, 1.0)


## Nothing the air draws can be pointed at or clicked.
static func ignore(c: Control, sz: Vector2 = Vector2(ShipRoom.W, ShipRoom.H)) -> Control:
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.size = sz
	return c


## Many quads in one draw, each placed by its shader from its instance number.
class Swarm extends Control:
	var mm: MultiMesh

	func _init(count: int, mat: Material, sz: Vector2 = Vector2(ShipRoom.W, ShipRoom.H)) -> void:
		RoomAtmosFx.ignore(self, sz)
		material = mat
		mm = MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_2D
		mm.mesh = RoomAtmosFx.quad_mesh()
		mm.instance_count = count
		mm.custom_aabb = AABB(Vector3(-64, -64, 0), Vector3(sz.x + 128, sz.y + 128, 1))
		for i in count:
			mm.set_instance_transform_2d(i, Transform2D.IDENTITY)

	func _draw() -> void:
		draw_multimesh(mm, null)


## A swarm whose members are born on the CPU (a spark when the weld burns, a puff when a base bleeds):
## each birth is a row of the data texture, (x, y, vx, vy) and (birth, life, kind, floor), in a ring.
class Births extends Swarm:
	var img: Image
	var tex: ImageTexture
	var head := 0
	var born := 0
	## How many of each kind were born (the tests).
	var by_kind: Dictionary[int, int] = {}
	var _dirty := false

	func _init(count: int, mat: ShaderMaterial, sz: Vector2 = Vector2(ShipRoom.W, ShipRoom.H)) -> void:
		super(count, mat, sz)
		img = Image.create(2, count, false, Image.FORMAT_RGBAF)
		img.fill(Color(-500.0, -500.0, 0.0, 0.0))
		for i in count:
			img.set_pixel(1, i, Color(-1000.0, 0.0, 0.0, 0.0))
		tex = ImageTexture.create_from_image(img)
		mat.set_shader_parameter(&"data", tex)

	func spawn(at: Vector2, v: Vector2, birth: float, life: float, kind: float, floor_y: float) -> void:
		img.set_pixel(0, head, Color(at.x, at.y, v.x, v.y))
		img.set_pixel(1, head, Color(birth, life, kind, floor_y))
		head = (head + 1) % mm.instance_count
		born += 1
		by_kind[int(kind)] = int(by_kind.get(int(kind), 0)) + 1
		_dirty = true

	func flush() -> void:
		if _dirty:
			_dirty = false
			tex.update(img)


## One stand set's posts mirrored in the brushed deck: each piece flipped about the set's feet row.
class Mirror extends Control:
	var set: YardStandSet
	var _key := ""

	func _init(s: YardStandSet, mat: Material) -> void:
		RoomAtmosFx.ignore(self)
		set = s
		material = mat

	## Redraw only when a piece moved (a launch sinks the columns).
	func follow() -> void:
		if not is_instance_valid(set):
			return
		var k := str(set.retract) + str(set.position)
		if k != _key:
			_key = k
			queue_redraw()

	func _draw() -> void:
		if not is_instance_valid(set):
			return
		draw_set_transform(Vector2(0, 2 * set.feet), 0.0, Vector2(1, -1))
		for pc: Array in set.post_pieces():
			draw_texture_rect(pc[0] as Texture2D, pc[1] as Rect2, false)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Graevor's bar lamps (the Cathedral look's fixtures): a chamfered housing lit from above, end caps, a
## dark lip, the lens, and two steel cables up out of the frame. Drawn once; a dead lamp's glass is dull.
class Fixtures extends Control:
	var lamps: Array[Dictionary] = []
	## A dead lamp's glass while it sputters: its level this frame (0 dull).
	var glass: Dictionary[int, float] = {}

	func _init(l: Array[Dictionary]) -> void:
		RoomAtmosFx.ignore(self)
		lamps = l

	func set_glass(i: int, k: float) -> void:
		if float(glass.get(i, 0.0)) != k:
			glass[i] = k
			queue_redraw()

	func _px(x: int, y: int, w: int, c: Color) -> void:
		draw_rect(Rect2(x, y, w, 1), c)

	func _draw() -> void:
		for l in lamps:
			var p: Vector2 = l["p"]
			var x := int(p.x)
			var y := int(p.y)
			for side in [-8, 8]:
				for yy in y - 7:
					_px(x + side, yy, 1, Color8(104, 112, 128) if (yy / 2) % 2 == 0 else Color8(72, 78, 92))
				_px(x + side, y - 7, 1, Color8(38, 42, 50))
			_px(x - 10, y - 6, 21, Color8(150, 158, 172))
			_px(x - 11, y - 5, 23, Color8(104, 112, 126))
			_px(x - 12, y - 4, 25, Color8(92, 99, 113))
			_px(x - 12, y - 3, 25, Color8(70, 76, 88))
			for yy in [y - 4, y - 3]:
				_px(x - 12, yy, 1, Color8(38, 42, 50))
				_px(x + 12, yy, 1, Color8(38, 42, 50))
			_px(x - 12, y - 2, 25, Color8(26, 29, 36))
			var dead := bool(l.get("dead", false))
			var on := float(glass.get(lamps.find(l), 0.0))
			if dead and on > 0.0:
				dead = false
			_px(x - 9, y - 1, 19, Color8(54, 62, 76) if dead else Color8(226, 236, 250).lerp(Color8(120, 132, 150), 1.0 - on if on > 0.0 else 0.0))
			if dead:
				_px(x - 4, y - 1, 1, Color8(84, 94, 110))


## A wall pipe the room's picture lacks (the Old hangar's, down a column's face, cracked where its steam leaks):
## three columns of pipe, a flange top and bottom, lit as the room is there.
class Pipe extends Control:
	var r: Rect2i

	func _init(rect: Rect2i, mat: Material) -> void:
		RoomAtmosFx.ignore(self)
		r = rect
		material = mat

	func _draw() -> void:
		var x := r.position.x
		for y in range(r.position.y, r.end.y):
			draw_rect(Rect2(x, y, 1, 1), Color8(22, 18, 15))
			draw_rect(Rect2(x + 1, y, 1, 1), Color8(62, 50, 40))
			draw_rect(Rect2(x + 2, y, 1, 1), Color8(40, 32, 26))
			draw_rect(Rect2(x + 3, y, 1, 1), Color8(14, 11, 9))
		for y: int in [r.position.y, r.end.y - 2, r.position.y + r.size.y / 2]:
			draw_rect(Rect2(x - 1, y, 6, 2), Color8(34, 28, 22))
			draw_rect(Rect2(x - 1, y, 6, 1), Color8(58, 48, 38))
		# the crack: a dark split with a rust lip
		var cy := r.position.y + r.size.y / 3
		draw_rect(Rect2(x + 1, cy, 2, 1), Color8(8, 6, 5))
		draw_rect(Rect2(x + 1, cy + 1, 1, 1), Color8(84, 42, 20))


## The pick light's draw: one stand set's caster where the set stands now, with its own material (`RoomAtmos`).
class PickLit extends Control:
	var set_node: YardStandSet = null
	var tex: Texture2D = null
	var k := 0.0

	func _init(mat: ShaderMaterial) -> void:
		RoomAtmosFx.ignore(self)
		material = mat
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	func show_set(s: YardStandSet, t: Texture2D) -> void:
		if s == set_node and t == tex:
			return
		set_node = s
		tex = t
		if s != null and is_instance_valid(s):
			var th := s.thing
			(material as ShaderMaterial).set_shader_parameter(&"rows", Vector2(th.position.y, th.end.y - 1) if th.size.y > 0
				else Vector2(s.position.y, s.feet))
		queue_redraw()

	func set_k(v: float) -> void:
		if v != k:
			k = v
			(material as ShaderMaterial).set_shader_parameter(&"k", v)
			queue_redraw()

	func _process(_dt: float) -> void:
		if k > 0.0 and set_node != null and is_instance_valid(set_node) and set_node.position != get_meta(&"at", Vector2.ZERO):
			set_meta(&"at", set_node.position)
			queue_redraw()

	func _draw() -> void:
		if k <= 0.0 or tex == null or set_node == null or not is_instance_valid(set_node):
			return
		draw_texture(tex, set_node.position)


## Your pick wakes up (`RoomAtmos`): the pointed-at ship's running lights blink on in a short stutter and then
## run as the hull's own; its engines idle with a faint glow at each nozzle, flickering 10 times a second.
## Why: docs/why/RoomAtmos.md#round-2
class WakeLit extends Control:
	var set_node: YardStandSet = null
	var k := 0.0
	var t := 0.0
	var since := 0.0
	## Each nozzle in the frame (x, y, the flame's side: -1 left, 1 right), for the heat behind it.
	var nozzles: Array[Vector3] = []
	var _hull: HullData = null

	func _init() -> void:
		RoomAtmosFx.ignore(self)
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		var m := CanvasItemMaterial.new()
		m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		material = m

	func show_wake(s: YardStandSet, level: float, at: float, from: float) -> void:
		if s != set_node:
			set_node = s
			_find()
		k = level if set_node != null and is_instance_valid(set_node) and set_node.view() != null else 0.0
		t = at
		since = from
		queue_redraw()

	func _origin() -> Vector2:
		return set_node.position + set_node.view().position

	func _find() -> void:
		nozzles.clear()
		_hull = null
		if set_node == null or not is_instance_valid(set_node) or set_node.view() == null:
			return
		var v: ShipView = set_node.view()
		_hull = v.shown_hull()
		var fx := ThrusterFx.for_view(_hull, false) if _hull != null and _hull.has_exhaust() else null
		if fx == null:
			return
		for nz: Dictionary in fx.nozzles:
			for q: Vector2 in (nz.pts as PackedVector2Array):
				var at := _origin() + v.canvas_to_local(q)
				nozzles.append(Vector3(at.x, at.y, float(nz.get("dir", -1))))

	func _draw() -> void:
		if k <= 0.0 or _hull == null or set_node == null or not is_instance_valid(set_node):
			return
		# the lights come on in a stutter: off, on, off, on and staying
		var on := since > 0.15 and not (since > 0.3 and since < 0.42) and not (since > 0.55 and since < 0.6)
		var v: ShipView = set_node.view()
		if on and HullGrade.key_for(_hull) != "":
			draw_set_transform(_origin() + v.canvas_to_local(Vector2.ZERO), 0.0, Vector2.ONE * float(v.px_scale()))
			HullGrade.draw_lights(self, _hull, t, 1.0)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		# the idle glow, a little after the lights
		var g := clampf((since - 0.4) / 0.6, 0.0, 1.0) * k
		if g <= 0.0:
			return
		var f := int(floorf(t * 10.0))
		for i in nozzles.size():
			var n := nozzles[i]
			var fl := 0.75 + 0.25 * RoomAtmosFx.hash1(f * 3.0 + i)
			var e := 0.55 * g * fl
			var c := Color(1.0 * e, 0.62 * e, 0.3 * e)
			var x := int(n.x + n.z)
			var y := int(n.y)
			draw_rect(Rect2(x, y, 1, 1), Color(c.r * 1.4, c.g * 1.4, c.b * 1.4))
			for o: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				draw_rect(Rect2(x + o.x, y + o.y, 1, 1), Color(c.r * 0.6, c.g * 0.6, c.b * 0.6))
			draw_rect(Rect2(x + int(n.z) * 2, y, 1, 1), Color(c.r * 0.35, c.g * 0.35, c.b * 0.35))


## A back door's strobes (`RoomAtmos`): two amber lamps at its jambs turning in turn while it moves and
## stands open, each a pixel pair and a stepped glow on the wall round it.
class DoorFx extends Control:
	var rect := Rect2i()
	var on := false
	var t := 0.0
	var k := 1.0

	func _init() -> void:
		RoomAtmosFx.ignore(self)
		var m := CanvasItemMaterial.new()
		m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		material = m

	func show_door(r: Rect2i, strobing: bool, at: float, level: float) -> void:
		rect = r
		on = strobing
		t = at
		k = level
		queue_redraw()

	func _draw() -> void:
		if not on or rect.size.x <= 0:
			return
		var f := int(floorf(t * 6.0))
		for side in 2:
			if (f + side) % 2 == 1:
				continue
			# at the jambs a third of the way down (over the head a banner can hang in front)
			var x := rect.position.x - 3 if side == 0 else rect.end.x + 1
			var y := rect.position.y + rect.size.y / 3
			draw_rect(Rect2(x, y, 2, 2), Color(1.0 * k, 0.62 * k, 0.18 * k))
			for r: int in [2, 4]:
				var a := (0.22 if r == 2 else 0.1) * k
				draw_rect(Rect2(x - r, y - r / 2, 2 + 2 * r, 2 + r), Color(1.0 * a, 0.62 * a, 0.18 * a))
