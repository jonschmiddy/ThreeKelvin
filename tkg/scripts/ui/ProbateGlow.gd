class_name ProbateGlow
extends RefCounted

## Probate's painted light, live: the weld beads smoulder and a hot bead crawls along each seam,
## the heavy's magnet rim hums, the glass holds steady, the light's nozzle strips breathe and the
## flame lights the nozzle lips; a C's welds cool in patches and sputter, an S burns even.
## Why: docs/why/ProbateGlow.md#weld-light

const PART_WELD := 1
const PART_SEAM := 2
const PART_GLASS := 3
const PART_STRIP := 4
const RAMP_W := 32
const SHADER := preload("res://shaders/probate_glow.gdshader")
const WARM := Color(1.0, 0.56, 0.22)

var size := Vector2i.ZERO
var data: ImageTexture
var ramps: ImageTexture
var ramp_n := Vector3i.ONE
var seed := 0
## Light thrown past the welds onto the hull round them, and the nozzle lips the flame lights.
var halo: PackedVector2Array = []
var lips: PackedVector2Array = []

static var _cache := {}


## The glow for a graded hull key ("probate/hull_heavy_zero"), or null for a hull without one.
static func of(key: String, src: Texture2D) -> ProbateGlow:
	if _cache.has(key):
		return _cache[key]
	var g: ProbateGlow = null
	var at := HullGrade.places(key)
	if key.begins_with("probate/") and at.has("lit") and src != null:
		g = ProbateGlow.new()
		g._build(src, at.lit, key)
	_cache[key] = g
	return g


static func material() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = SHADER
	return m


# ------------------------------------------------------------------ the light map

func _build(src: Texture2D, lit: Dictionary, key: String) -> void:
	var img := src.get_image()
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	size = img.get_size()
	seed = absi(key.hash()) % 9973
	var map := Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
	var groups: Array[Dictionary] = [{}, {}, {}]
	var parts := {"welds": PART_WELD, "seams": PART_SEAM, "glass": PART_GLASS, "strips": PART_STRIP}
	for name: String in parts:
		var part: int = parts[name]
		for r: Array in lit.get(name, []):
			for x in range(int(r[0]), int(r[0]) + int(r[2])):
				var y := int(r[1])
				var c := img.get_pixel(x, y)
				if c.a <= 0.0:
					continue
				# g: the pixel's place along its seam (welds run up and down the hull)
				map.set_pixel(x, y, Color8(part * 40, y % 256, int(round(HullGrade.luma(c) * 255.0)), 255))
				groups[[0, 0, 1, 2][part - 1]][HullGrade.key(c)] = c
	for r: Array in lit.get("lips", []):
		for x in range(int(r[0]), int(r[0]) + int(r[2])):
			lips.append(Vector2(x, int(r[1])))
	data = ImageTexture.create_from_image(map)
	_ramps(groups)
	_halo(map)


## Each part's colours dark to light, the most saturated at each lightness step, and white-hot:
## row 0 the welds and the seam, row 2 the glass, row 4 the strips (a luma row under each).
func _ramps(groups: Array[Dictionary]) -> void:
	var img := Image.create(RAMP_W, 6, false, Image.FORMAT_RGBA8)
	var counts: Array[int] = []
	for gi in 3:
		var buckets := {}
		for c: Color in groups[gi].values():
			var b := int(HullGrade.luma(c) / 0.045)
			if not buckets.has(b) or c.s > (buckets[b] as Color).s:
				buckets[b] = c
		var keys := buckets.keys()
		keys.sort()
		var cols: Array[Color] = []
		for b: int in keys:
			cols.append(buckets[b])
		if cols.size() >= RAMP_W:
			cols.resize(RAMP_W - 1)
		# the glass has no white-hot top: a pane only dims
		if gi != 1 or cols.is_empty():
			cols.append(Color8(255, 246, 228))
		for i in cols.size():
			img.set_pixel(i, gi * 2, cols[i])
			var l := HullGrade.luma(cols[i])
			img.set_pixel(i, gi * 2 + 1, Color(l, l, l))
		counts.append(cols.size())
	ramp_n = Vector3i(counts[0], counts[1], counts[2])
	ramps = ImageTexture.create_from_image(img)


## One ring of pixels round the welds and the seam, on the hull or off it, not on other light.
func _halo(map: Image) -> void:
	var ring := {}
	for y in size.y:
		for x in size.x:
			var c := map.get_pixel(x, y)
			var part := int(round(c.r8 / 40.0))
			if c.a <= 0.0 or (part != PART_WELD and part != PART_SEAM):
				continue
			for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var q := Vector2i(x, y) + d
				if q.x >= 0 and q.y >= 0 and q.x < size.x and q.y < size.y and map.get_pixelv(q).a <= 0.0:
					ring[q] = true
	for p: Vector2i in ring:
		halo.append(Vector2(p))


# --------------------------------------------------------------- the behaviour

## 0 at S, 1 at C: how far from even the welds burn (Solari's furnace steps, `SolariFurnace.chaos`).
static func chaos(grade: int) -> float:
	return [0.65, 0.4, 0.18, 0.0][clampi(grade, 0, 3)]


func _h(a: int, b: int) -> float:
	return HullGrade.noise(a, b, seed + 29)


## The welds' common breath at `t` (the shader adds each cell's shimmer and the crawl).
func breath(grade: int, t: float) -> float:
	var v := 0.5 + 0.5 * sin(t * TAU / 2.6 + float(seed % 7))
	# a C's sputter: now and then a quarter second where every bead dims
	var k := floori(t / 0.25)
	if _h(k, 3) < 0.12 * chaos(grade):
		v *= 0.3
	return v


## The glass: steady, but for a rare short shallow dip on a worn hull (as Solari's cab).
func glass_level(grade: int, t: float) -> float:
	if grade >= 2:
		return 1.0
	var per := 3.0 if grade == 0 else 8.0
	var k := floori(t / per)
	var at := _h(k, 41) * (per - 0.3)
	var u := t - float(k) * per
	if u > at and u < at + 0.12:
		return 0.75 if grade == 0 else 0.85
	return 1.0


## The light's nozzle strips: lit with the drive, a slow breath, a worn hull's flutter.
func strip_level(grade: int, t: float) -> float:
	var v := 1.0 + 0.12 * (0.5 + 0.5 * sin(t * TAU / 1.8))
	var k := floori(t * 10.0)
	if _h(k, 51) < 0.25 * chaos(grade):
		v -= 0.3
	return v


## The flame's light on the nozzle lips, ten changes a second.
func lip_level(grade: int, t: float) -> float:
	var k := floori(t * 10.0)
	var v := 0.65 + 0.35 * _h(k, 61)
	if _h(k, 62) < 0.3 * chaos(grade):
		v *= 0.4
	return v


## Everything the shader needs at `t`, set on `mat`.
func apply(mat: ShaderMaterial, grade: int, t: float) -> void:
	mat.set_shader_parameter("ramps", ramps)
	mat.set_shader_parameter("ramp_n", ramp_n)
	mat.set_shader_parameter("size", Vector2(size))
	mat.set_shader_parameter("t", t)
	mat.set_shader_parameter("chaos", chaos(grade))
	mat.set_shader_parameter("breath", breath(grade, t))
	mat.set_shader_parameter("glass", glass_level(grade, t))
	mat.set_shader_parameter("strip", strip_level(grade, t))
	mat.set_shader_parameter("seed", float(seed))


## The glow drawn into `ci` (its material this shader's), the picture's pixels at `scale`.
func draw(ci: CanvasItem, grade: int, t: float, scale: float) -> void:
	var mat := ci.material as ShaderMaterial
	if mat == null:
		return
	apply(mat, grade, t)
	ci.draw_texture_rect(data, Rect2(Vector2.ZERO, Vector2(size) * scale), false)


## The light the welds throw round them and the flame throws on the lips, added with the hull lights.
func draw_halo(ci: CanvasItem, grade: int, t: float, scale: float) -> void:
	var a := WARM * (0.08 + 0.1 * breath(grade, t))
	for p in halo:
		ci.draw_rect(Rect2(p * scale, Vector2(scale, scale)), a)
	var l := WARM * (0.32 * lip_level(grade, t))
	for p in lips:
		ci.draw_rect(Rect2(p * scale, Vector2(scale, scale)), l)
