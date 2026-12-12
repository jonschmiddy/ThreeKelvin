class_name YardClothMesh
extends RefCounted

## The banners' meshes and pictures for the GPU (`YardCloth`): one vertex a cloth node, its place read from
## the state texture; the cloths' atlas and each row's field colour; the room's lights as uniforms.
## Why: docs/why/YardBanner.md#pixels

const NX := YardCloth.NX
const NY := YardCloth.NY
static var CW: int = YardBanner.cloth_size().x
static var CH: int = YardBanner.cloth_size().y

## Cloths made in their material, by cloth key (built once a session).
static var _made := {}


## The banners' grid: vertices at rest (frame px), their UVs, the triangles.
class Grid extends RefCounted:
	var verts := PackedVector2Array()
	var uvs := PackedVector2Array()
	var idx := PackedInt32Array()


## The atlas of the hall's cloths (`CW` px a banner; alpha 255 cloth, 128 a painted mark, 192 an accent
## thread, 0 none) and, beside it, each pixel's field colour (the rims' colour).
## Every yard's atlas and meshes, by what they are made from: the same each time the hall is built, so a
## session makes them once, and the title's yard made off the screen (`YardAhead`) makes them for the hall.
## Why: docs/why/YardBanner.md#made-once-a-session
static var _kept := {}


static func atlas(banners: Array[YardBanner], n: int) -> Array[ImageTexture]:
	var key := "atlas|%d" % n
	for b in n:
		key += "|" + str(YardBanner.cloth_key(banners[b].manufacturer, banners[b].open, banners[b].shape))
	if not _kept.has(key):
		_kept[key] = _atlas(banners, n)
	return _kept[key]


static func _atlas(banners: Array[YardBanner], n: int) -> Array[ImageTexture]:
	var img := Image.create(CW * 7, CH, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var fld := Image.create(CW * 7, CH, false, Image.FORMAT_RGBA8)
	fld.fill(Color(0, 0, 0, 1))
	for b in n:
		var m := made(banners[b])
		var d := m.data.get_data()
		for y in CH:
			for x in CW:
				var t := y * CW + x
				if d[t * 4 + 3] == 0:
					continue
				var a := YardClothTex.A_INK if m.ink[t] != 0 else (YardClothTex.A_GOLD if m.gold[t] != 0 else YardClothTex.A_CLOTH)
				img.set_pixel(b * CW + x, y, Color8(d[t * 4], d[t * 4 + 1], d[t * 4 + 2], a))
				fld.set_pixel(b * CW + x, y, Color8(m.field[t * 3], m.field[t * 3 + 1], m.field[t * 3 + 2]))
	return [ImageTexture.create_from_image(img), ImageTexture.create_from_image(fld)]


## A banner's cloth in its material, made once a session.
static func made(bn: YardBanner) -> YardClothTex.Made:
	var key := YardBanner.cloth_key(bn.manufacturer, bn.open, bn.shape)
	if not _made.has(key):
		_made[key] = YardClothTex.make(bn.cloth, YardBanner.look_key(bn.manufacturer, bn.open), bn.shape)
	return _made[key]


## Every banner's grid as triangles (the page's eachTri), UV = (i, j + 25 b) naming the node; `cuts` is each
## banner's three (`YardCloth.cut_uniform`). Where a cut parts the tails, each tail's cells end on a vertex of
## its own at the cut (UV.x + 16 seen from the left, + 32 from the right, `tk_place`), so no triangle spans it.
## Why: docs/why/YardBanner.md#feet
static func cloth_3d(bx: PackedFloat32Array, n: int, cuts: PackedVector2Array) -> ArrayMesh:
	var key := "3d|%s|%d|%s" % [bx, n, cuts]
	if not _kept.has(key):
		_kept[key] = _cloth_3d(bx, n, cuts)
	return _kept[key]


static func _cloth_3d(bx: PackedFloat32Array, n: int, cuts: PackedVector2Array) -> ArrayMesh:
	var g := grid(bx, n, cuts)
	var verts := PackedVector3Array()
	for p: Vector2 in g.verts:
		verts.append(Vector3(p.x, -p.y, 0.0))
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = verts
	a[Mesh.ARRAY_TEX_UV] = g.uvs
	a[Mesh.ARRAY_INDEX] = g.idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	m.custom_aabb = AABB(Vector3(-200, -600, -200), Vector3(1400, 800, 400))
	return m


static func cloth_2d(bx: PackedFloat32Array, n: int, cuts: PackedVector2Array) -> ArrayMesh:
	var key := "2d|%s|%d|%s" % [bx, n, cuts]
	if not _kept.has(key):
		_kept[key] = _cloth_2d(bx, n, cuts)
	return _kept[key]


static func _cloth_2d(bx: PackedFloat32Array, n: int, cuts: PackedVector2Array) -> ArrayMesh:
	var g := grid(bx, n, cuts)
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = g.verts
	a[Mesh.ARRAY_TEX_UV] = g.uvs
	a[Mesh.ARRAY_INDEX] = g.idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m


## The grid's vertices at rest (frame px), their UVs and the triangles: one vertex a node, and a vertex a side
## for each node of a cut's column from its first row down.
static func grid(bx: PackedFloat32Array, n: int, cuts: PackedVector2Array) -> Grid:
	var g := Grid.new()
	var verts := g.verts
	var uvs := g.uvs
	var idx := g.idx
	for b in n:
		var at := {}
		for j in NY:
			for i in NX:
				for side in 3:
					if side > 0 and not strand(cuts, b, i, j):
						continue
					at[Vector3i(i, j, side)] = verts.size()
					verts.append(Vector2(bx[b] + i * CW / 12.0, 38.0 + j * CH / 24.0))
					uvs.append(Vector2(i + 16 * side, j + NY * b))
		for j in NY - 1:
			for i in NX - 1:
				# the cell's own vertex at each corner: a cut's column seen from this cell's side
				var c := PackedInt32Array()
				for k in 4:
					var ci := i + (k & 1)
					var cj := j + (k >> 1)
					var side := 0
					if strand(cuts, b, ci, cj):
						side = 1 if ci == i + 1 else 2
					c.append(at[Vector3i(ci, cj, side)])
				idx.append_array([c[0], c[1], c[2], c[1], c[3], c[2]])
	g.verts = verts
	g.uvs = uvs
	g.idx = idx
	return g


## Is node (i, j) of banner b on a cut's column, at or below its first row (`tk_strand`)?
static func strand(cuts: PackedVector2Array, b: int, i: int, j: int) -> bool:
	for k in YardFeet.MAX_CUTS:
		var c := cuts[b * YardFeet.MAX_CUTS + k]
		if c.x > 0.5 and i == roundi(c.x) and j >= roundi(c.y):
			return true
	return false


## The rig's pixels as one quad each (UV = (1000 b + pixel, corner)): part 2 the two chains (rows 0-33 each, the
## shader leaving out those above the room's ceiling), part 1 the rod (`CW` + 8 x 4, its bent ends a row lower and three deep).
static func rig_2d(bx: PackedFloat32Array, n: int, part: int) -> ArrayMesh:
	var key := "rig|%s|%d|%d" % [bx, n, part]
	if not _kept.has(key):
		_kept[key] = _rig_2d(bx, n, part)
	return _kept[key]


static func _rig_2d(bx: PackedFloat32Array, n: int, part: int) -> ArrayMesh:
	var ids := PackedInt32Array()
	if part == 2:
		for k in 68:
			ids.append(k)
	else:
		for xo in CW + 8:
			for r in 4:
				if not ((xo <= 2 or xo >= CW + 5) and r == 3):
					ids.append(xo * 4 + r)
	var verts := PackedVector2Array()
	var uvs := PackedVector2Array()
	var idx := PackedInt32Array()
	for b in n:
		for id in ids:
			var p := verts.size()
			for c in 4:
				verts.append(Vector2(bx[b] + (c & 1), 30 + (c >> 1)))
				uvs.append(Vector2(1000 * b + id, c))
			idx.append_array([p, p + 1, p + 2, p + 1, p + 3, p + 2])
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = verts
	a[Mesh.ARRAY_TEX_UV] = uvs
	a[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m


## The room's lights into the cloth's, the rims' and the wall's uniforms (the flicker goes in each frame).
static func light_uniforms(r: YardClothLight.Room, lit: ShaderMaterial, show: ShaderMaterial,
		wall: Array[ShaderMaterial], n: int) -> void:
	var lp := PackedVector4Array()
	var lc := PackedVector4Array()
	var lk := PackedVector4Array()
	var rp := PackedVector4Array()
	var rk := PackedVector2Array()
	for L in r.lights:
		lp.append(Vector4(L.p.x, L.p.y, L.p.z, 1.0 if L.point else 0.0))
		lc.append(Vector4(L.col.x, L.col.y, L.col.z, L.pw))
		lk.append(Vector4(L.wrap, L.trans, L.ir2, 1.0 if L.spec else 0.0))
		if L.rim > 0.0:
			rp.append(Vector4(L.p.x, L.p.y, L.p.z, 1.0 if L.point else 0.0))
			rk.append(Vector2(L.ir2, 1.0 if L.point and L.p.z < 0.0 else 0.0))
	lp.resize(16)
	lc.resize(16)
	lk.resize(16)
	rp.resize(8)
	rk.resize(8)
	lit.set_shader_parameter(&"nl", r.lights.size())
	lit.set_shader_parameter(&"lp", lp)
	lit.set_shader_parameter(&"lc", lc)
	lit.set_shader_parameter(&"lk", lk)
	lit.set_shader_parameter(&"amb", r.amb)
	lit.set_shader_parameter(&"expo", r.expo)
	var rig := PackedVector3Array(r.rig)
	rig.resize(7)
	show.set_shader_parameter(&"nr", _rims(r))
	show.set_shader_parameter(&"rp", rp)
	show.set_shader_parameter(&"rk", rk)
	show.set_shader_parameter(&"rig", rig)
	show.set_shader_parameter(&"expo", r.expo)
	var sl := PackedVector4Array()
	var ss := PackedFloat32Array()
	sl.resize(7)
	ss.resize(7)
	for b in n:
		var L: YardClothLight.Light = r.sh[b]
		if L != null:
			sl[b] = Vector4(L.p.x, L.p.y, L.p.z, 1.0 if L.point else 0.0)
			ss[b] = roundf(r.sh_s[b] * 255.0)
	for m in wall:
		m.set_shader_parameter(&"sl", sl)
		m.set_shader_parameter(&"ss", ss)


static func _rims(r: YardClothLight.Room) -> int:
	var k := 0
	for L in r.lights:
		if L.rim > 0.0:
			k += 1
	return mini(k, 8)
