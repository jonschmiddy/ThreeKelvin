class_name ProbateGlow
extends RefCounted

## Probate's lights, live: the small lamps, LEDs and amber lenses on the hull glow steady, one
## LED blinks slowly; a C has one dead and one stuttering, an S has them all working. The welds,
## glass and strips stay as drawn (Jon, Nov 29). Why: docs/why/ProbateGlow.md#hull-lights

const MAX_LIGHTS := 32
const RAMP_W := 32
const SHADER := preload("res://shaders/probate_glow.gdshader")
## How far past a light its glow reaches, and how strong at each step (a stepped falloff).
const HALO := [0.3, 0.13]

var size := Vector2i.ZERO
var data: ImageTexture
var ramps: ImageTexture
var ramp_n := 1
var seed := 0
## Per light: its kind ("led", "lamp", "lens"), its glow colour and its two glow rings.
var kinds: Array[String] = []
var tints: Array[Color] = []
var rings: Array[Array] = []

static var _cache := {}


## The lights of a graded hull key ("probate/hull_heavy_zero"), or null for a hull without any.
static func of(key: String, src: Texture2D) -> ProbateGlow:
	if _cache.has(key):
		return _cache[key]
	var g: ProbateGlow = null
	var lit: Dictionary = HullGrade.places(key).get("lit", {})
	if key.begins_with("probate/") and src != null and not (lit.get("lights", []) as Array).is_empty():
		g = ProbateGlow.new()
		g._build(src, lit.lights, key)
	_cache[key] = g
	return g


static func material() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = SHADER
	return m


# ------------------------------------------------------------------ the light map

func _build(src: Texture2D, lights: Array, key: String) -> void:
	var img := src.get_image()
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	size = img.get_size()
	seed = absi(key.hash()) % 9973
	var map := Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
	var cols := {}
	for i in mini(lights.size(), MAX_LIGHTS):
		var lt: Dictionary = lights[i]
		kinds.append(String(lt.kind))
		var sum := Color(0, 0, 0, 0)
		var pts: Array[Vector2i] = []
		for r: Array in lt.px:
			for x in range(int(r[0]), int(r[0]) + int(r[2])):
				var c := img.get_pixel(x, int(r[1]))
				pts.append(Vector2i(x, int(r[1])))
				# g: which light; b: the art's own lightness
				map.set_pixel(x, int(r[1]), Color8(40, i, int(round(HullGrade.luma(c) * 255.0)), 255))
				cols[HullGrade.key(c)] = c
				sum += c
		var mean := sum / maxf(1.0, float(pts.size()))
		# a lens is drawn unlit: its glow is amber, not its dull copper
		tints.append(Color(1.0, 0.62, 0.25) if kinds[i] == "lens" else Color(mean.r, mean.g, mean.b).lightened(0.25))
		rings.append(_ring(map, pts))
	# the ramp: every warm, bright colour the hull has (its lamps and its welds), and white-hot
	for y in size.y:
		for x in size.x:
			var c := img.get_pixel(x, y)
			if c.a > 0.0 and (c.h < 0.14 or c.h > 0.93) and c.s > 0.4 and c.v > 0.5:
				cols[HullGrade.key(c)] = c
	data = ImageTexture.create_from_image(map)
	_ramp(cols.values())


## The colours dark to light, the most saturated at each lightness step, and white-hot on top.
func _ramp(colours: Array) -> void:
	var buckets := {}
	for c: Color in colours:
		var b := int(HullGrade.luma(c) / 0.045)
		if not buckets.has(b) or c.s > (buckets[b] as Color).s:
			buckets[b] = c
	var keys := buckets.keys()
	keys.sort()
	var out: Array[Color] = []
	for b: int in keys:
		out.append(buckets[b])
	if out.size() >= RAMP_W:
		out.resize(RAMP_W - 1)
	out.append(Color8(255, 246, 228))
	var img := Image.create(RAMP_W, 2, false, Image.FORMAT_RGBA8)
	for i in out.size():
		img.set_pixel(i, 0, out[i])
		var l := HullGrade.luma(out[i])
		img.set_pixel(i, 1, Color(l, l, l))
	ramp_n = out.size()
	ramps = ImageTexture.create_from_image(img)


## The light's rings of glow round it, off every light's own pixels.
func _ring(map: Image, pts: Array[Vector2i]) -> Array[PackedVector2Array]:
	var inside := {}
	for p in pts:
		inside[p] = true
	var out: Array[PackedVector2Array] = []
	var last := inside
	for d in HALO.size():
		var ring := {}
		for p: Vector2i in last:
			for o: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var q := p + o
				if q.x < 0 or q.y < 0 or q.x >= size.x or q.y >= size.y or inside.has(q) or map.get_pixelv(q).a > 0.0:
					continue
				ring[q] = true
		var arr := PackedVector2Array()
		for q: Vector2i in ring:
			arr.append(Vector2(q))
			inside[q] = true
		out.append(arr)
		last = ring
	return out


# --------------------------------------------------------------- the behaviour

func _h(a: int, b: int) -> float:
	return HullGrade.noise(a, b, seed + 29)


## Which light blinks (the first LED, else the first light), which dies at C, which stutters.
func roles() -> Vector3i:
	var blink := maxi(0, kinds.find("led"))
	var n := kinds.size()
	var dead := (blink + n - 1) % n if n > 1 else -1
	var stutter := (blink + 1) % n if n > 2 else -1
	return Vector3i(blink, dead, stutter)


## A light's brightness at `t`: 1 on, 0 off (darker than drawn), in between a blink's ease.
func level(i: int, grade: int, t: float) -> float:
	var r := roles()
	if i == r.y and grade == 0:
		return 0.0
	if i == r.z and grade <= 1:
		# a bad contact: now and then half a second of stutter, at C every few seconds, at B rarer
		var per := 3.0 if grade == 0 else 7.0
		var k := floori(t / per)
		var at := _h(k, 9) * (per - 0.6)
		var u := t - float(k) * per
		if u > at and u < at + 0.5:
			return 0.15 if fposmod((u - at) * 9.0, 1.0) < 0.45 else 1.0
		return 1.0
	if i == r.x:
		# the slow blink: on 1.8 s, off 0.6 s, eased in and out
		var u2 := fposmod(t + _h(i, 3) * 2.4, 2.4)
		if u2 < 1.8:
			return 1.0
		var q := (u2 - 1.8) / 0.6
		return clampf(absf(q * 2.0 - 1.0) * 1.6 - 0.3, 0.0, 1.0)
	return 1.0


## Everything the shader needs at `t`, set on `mat`.
func apply(mat: ShaderMaterial, grade: int, t: float) -> void:
	var lv := PackedFloat32Array()
	var lens := PackedFloat32Array()
	lv.resize(MAX_LIGHTS)
	lens.resize(MAX_LIGHTS)
	for i in kinds.size():
		lv[i] = level(i, grade, t)
		lens[i] = 1.0 if kinds[i] == "lens" else 0.0
	mat.set_shader_parameter("ramps", ramps)
	mat.set_shader_parameter("ramp_n", ramp_n)
	mat.set_shader_parameter("size", Vector2(size))
	mat.set_shader_parameter("levels", lv)
	mat.set_shader_parameter("lens", lens)


## The lights drawn into `ci` (its material this shader's), the picture's pixels at `scale`.
func draw(ci: CanvasItem, grade: int, t: float, scale: float) -> void:
	var mat := ci.material as ShaderMaterial
	if mat == null:
		return
	apply(mat, grade, t)
	ci.draw_texture_rect(data, Rect2(Vector2.ZERO, Vector2(size) * scale), false)


## Each light's glow round it, added with the hull lights.
func draw_halo(ci: CanvasItem, grade: int, t: float, scale: float) -> void:
	for i in kinds.size():
		var lv := level(i, grade, t)
		if lv <= 0.02:
			continue
		for d in rings[i].size():
			var a: Color = tints[i] * (float(HALO[d]) * lv)
			for p: Vector2 in rings[i][d]:
				ci.draw_rect(Rect2(p * scale, Vector2(scale, scale)), a)
