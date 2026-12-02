class_name ScrapIcon
extends ItemIcon

## A scrap pile in the hold: a heap of rust and torn plate with its count on it. PLACEHOLDER art,
## drawn in code (Jon, Dec 2: no generated art yet). Why: docs/why/ScrapPile.md#scrap-piles

var pile: ScrapPile = null
## A cell is 20 art pixels drawn at 2x, as a part's hold picture is.
const ART_CELL := 20
## The Probate plates' rust and greys (`PatchArt`), dark to light.
const RUST: Array[Color] = [Color8(46, 28, 20), Color8(84, 46, 28), Color8(120, 64, 34),
	Color8(158, 86, 44), Color8(198, 120, 70)]
const STEEL: Array[Color] = [Color8(76, 80, 84), Color8(114, 112, 104), Color8(150, 152, 150)]
const RIM := Color8(18, 16, 16)
const RIVET := Color8(232, 222, 196)
## The count's plate.
const TAG_BG := Color(0.03, 0.047, 0.07, 0.86)
## A patch refused for want of scrap: the piles blink red this long (as the old HUD figure did).
const FLASH_S := 0.7

## One heap picture per size, built once.
static var _art: Dictionary = {}
var _flash := 0.0


func setup(p: ScrapPile, from: StringName) -> void:
	pile = p
	origin = from
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	tooltip_text = tip_text(p)
	if not Sig.resources_changed.is_connected(_on_changed):
		Sig.resources_changed.connect(_on_changed)
		Sig.scrap_short.connect(flash)
	queue_redraw()


## The tooltip's words; also the cutaway's card for it (`MaterialIcon.tip_for`).
static func tip_text(p: ScrapPile) -> String:
	return Widgets.tip("%d SCRAP\n%s, holds %d.\n\nProbate ships patch their hull with it. Drop a pile on a pile to join them."
		% [p.amount, "Big pile" if p.is_big() else "Small pile", p.cap()])


func held_item() -> HoldItem:
	return pile


func _ghost() -> Control:
	var g := ScrapIcon.new()
	g.setup(pile, origin)
	return ItemIcon.wrap_ghost(g, global_position)


func _on_changed() -> void:
	if pile != null:
		tooltip_text = tip_text(pile)
	queue_redraw()


## Blink red, for a patch refused for want of scrap.
func flash() -> void:
	_flash = FLASH_S
	set_process(true)


## Whether the red blink is lit now (a harness reads it).
func flashing() -> bool:
	return _flash > 0.0 and int((FLASH_S - _flash) * 6.0) % 2 == 0


func _process(delta: float) -> void:
	_flash = maxf(0.0, _flash - delta)
	if _flash <= 0.0:
		set_process(false)
	queue_redraw()


func _draw() -> void:
	if pile == null:
		return
	var tex := heap(pile.is_big())
	draw_texture_rect(tex, Rect2(Vector2.ZERO, size), false)
	if flashing():
		draw_rect(Rect2(Vector2.ONE, size - Vector2(2, 2)), Color(UITheme.LEAVE, 0.28), true)
		draw_rect(Rect2(Vector2.ONE, size - Vector2(2, 2)), UITheme.LEAVE, false, 2.0)
	# The count, bottom right on a dark plate, read at a glance.
	var f := UITheme.pixel_font()
	var text := str(pile.amount)
	var w := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, UITheme.FS_SMALL).x
	var box := Rect2(Vector2(size.x - w - 6.0, size.y - 13.0).floor(), Vector2(w + 4.0, 11.0))
	draw_rect(box, TAG_BG, true)
	draw_string(f, box.position + Vector2(2, 1 + f.get_ascent(UITheme.FS_SMALL)), text,
		HORIZONTAL_ALIGNMENT_LEFT, -1, UITheme.FS_SMALL,
		UITheme.LEAVE if flashing() else UITheme.ICE)


## The heap for a size, in art pixels: a mound of rust with torn grey plate in it, lit from the
## upper left, a dark rim. Fixed seed, so every pile of a size is the same picture.
static func heap(big: bool) -> ImageTexture:
	if _art.has(big):
		return _art[big]
	var n := ART_CELL * (2 if big else 1)
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var seed_v := [1103 if big else 271]
	var rnd := func() -> float:
		seed_v[0] = (seed_v[0] * 1103515245 + 12345) & 0x7fffffff
		return float(seed_v[0] % 10000) / 10000.0
	var base := n - 3
	var cx := n * 0.5
	var rx := n * 0.46
	var top := n * (0.66 if big else 0.6)
	var height := PackedFloat32Array()
	for x in n:
		var u := (float(x) + 0.5 - cx) / rx
		var h := 0.0 if absf(u) >= 1.0 else top * pow(1.0 - u * u, 0.8)
		height.append(maxf(0.0, h + (rnd.call() - 0.5) * 2.0) if h > 0.0 else 0.0)
	for x in n:
		for y in n:
			var up := float(base - y)
			if up < 0.0 or up >= height[x]:
				continue
			# Lit from the upper left: the top and the left face catch it.
			var lit := 1.0 - up / maxf(1.0, height[x])
			var side := (cx - float(x)) / rx
			var k := clampi(int(round(1.4 + lit * 1.6 + side * 1.2 + (rnd.call() - 0.5) * 1.6)), 0, RUST.size() - 1)
			img.set_pixel(x, y, RUST[k])
	# Torn plate in the heap: grey shards, a lit top edge, the odd rivet.
	var shards := 9 if big else 4
	for i in shards:
		var w := 2 + int(rnd.call() * (5 if big else 3))
		var hh := 1 + int(rnd.call() * 2)
		var sx := int(cx - rx * 0.7 + rnd.call() * rx * 1.4)
		var sy := base - int(rnd.call() * top * 0.8)
		var g := STEEL[int(rnd.call() * STEEL.size())]
		for dx in w:
			for dy in hh:
				var px := sx + dx
				var py := sy - dy
				if px < 0 or px >= n or py < 0 or py >= n or img.get_pixel(px, py).a == 0.0:
					continue
				img.set_pixel(px, py, g.lightened(0.18) if dy == hh - 1 else g)
		if rnd.call() < 0.5 and sx >= 0 and sx < n and sy - hh >= 0 and img.get_pixel(sx, sy - hh + 1).a > 0.0:
			img.set_pixel(sx, sy - hh + 1, RIVET)
	# A one-pixel dark rim round the heap, and its shadow on the floor.
	var rim := img.duplicate() as Image
	for x in n:
		for y in n:
			if img.get_pixel(x, y).a > 0.0:
				continue
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var q: Vector2i = Vector2i(x, y) + d
				if q.x >= 0 and q.x < n and q.y >= 0 and q.y < n and img.get_pixelv(q).a > 0.0:
					rim.set_pixel(x, y, RIM)
					break
	for x in range(int(cx - rx), int(cx + rx) + 1):
		if x >= 0 and x < n and base + 1 < n and rim.get_pixel(x, base + 1).a == 0.0:
			rim.set_pixel(x, base + 1, Color(0, 0, 0, 0.45))
	var tex := ImageTexture.create_from_image(rim)
	_art[big] = tex
	return tex
