class_name TitleGlide
extends Node
## Round 6's take 1 (`-- titlefix=1`): the title's marks at the screen's own pixels, not the game's.
## The game's frame drawn k times over in a canvas the screen's size, the marks over it each where
## it is to the screen pixel, and the shell shows the canvas in the game's place (`GameShell.cover`).
## Why: docs/why/TitleRun.md#round-six

var marks: TitleRun = null
## Whether the shell shows the canvas now.
var on := false
var _vp: SubViewport = null
var _back: TextureRect = null
var _paint: Node2D = null
var _k := 0
## A system's dot and the ship's, as the marks' canvas draws them on a block's middle.
var _stamps: Array[ImageTexture] = []
## This frame's marks: what was drawn, where the marks sat, their fade. The canvas holds the game's
## frame of the same moment (the proof harness measured it), so these go over it as they are.
var _now: Dictionary = {}

func _process(_delta: float) -> void:
	var want := marks != null and marks.is_visible_in_tree() and GameShell.instance != null \
		and not (marks.covered.is_valid() and bool(marks.covered.call()))
	if want:
		_build()
	if want != on:
		on = want
		_now = {}
		GameShell.cover(_vp.get_texture() if on else null)
	if not on:
		return
	var fade := 1.0
	var n: Node = marks
	while n is CanvasItem:
		fade *= (n as CanvasItem).modulate.a
		n = n.get_parent()
	_now = {"m": marks.drawn(), "at": marks.get_global_transform_with_canvas().origin, "a": fade}
	_paint.queue_redraw()

func _exit_tree() -> void:
	if on:
		GameShell.cover(null)
		on = false
	if _vp != null:
		_vp.queue_free()

func texture() -> Texture2D:
	return _vp.get_texture() if on else null

## The canvas at the shell's whole-number size (`GameShell._fit`'s k), outside the game's frame so
## it never draws itself.
func _build() -> void:
	var gs := GameShell.instance
	var win := gs.get_viewport_rect().size
	var k := maxi(1, floori(minf(win.x / float(GameShell.BASE.x), win.y / float(GameShell.BASE.y))))
	if _vp != null and k == _k:
		return
	_k = k
	if _vp == null:
		_vp = SubViewport.new()
		_vp.disable_3d = true
		_vp.transparent_bg = false
		_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		gs.add_child(_vp)
		_back = TextureRect.new()
		_back.texture = gs.view.get_texture()
		_back.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_back.stretch_mode = TextureRect.STRETCH_SCALE
		_back.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_vp.add_child(_back)
		_paint = Node2D.new()
		_paint.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_paint.draw.connect(_draw_marks)
		_vp.add_child(_paint)
		_stamps = [_stamp(TitleRun.STAR, TitleRun.DOT * 0.5), _stamp(TitleRun.HERE, (TitleRun.DOT + 1.0) * 0.5)]
	_vp.size = GameShell.BASE * k
	_back.size = Vector2(_vp.size)
	if on:
		GameShell.cover(_vp.get_texture())

## Each dot a block (2 game px) square on the screen's pixels, each system and the ship its stamp.
func _draw_marks() -> void:
	if _now.is_empty():
		return
	var q := _now
	var m: Dictionary = q.m
	var o: Vector2 = q.at
	var k := float(_k)
	for d: Vector4 in m.dots:
		var c := TitleRun.LINE
		c.a *= pow(d.z, TitleRun.LIGHT) * float(q.a)
		_paint.draw_rect(Rect2(((o + Vector2(d.x, d.y)) * k - Vector2(k, k)).round(), Vector2(k, k) * 2.0), c)
	var fade := Color(1.0, 1.0, 1.0, float(q.a))
	for p: Vector2 in m.stars:
		_paint.draw_texture_rect(_stamps[0], Rect2(((o + p) * k - Vector2(k, k) * 5.0).round(), Vector2(k, k) * 10.0),
			false, fade)
	for p: Vector2 in m.here:
		_paint.draw_texture_rect(_stamps[1], Rect2(((o + p) * k - Vector2(k, k) * 5.0).round(), Vector2(k, k) * 10.0),
			false, fade)

## A dot of `r` blocks round the middle of 5x5 blocks, each block lit by how much of it the dot covers
## (its edge eased over a block, as the marks' canvas draws a circle).
static func _stamp(col: Color, r: float) -> ImageTexture:
	var img := Image.create(5, 5, false, Image.FORMAT_RGBA8)
	for by in 5:
		for bx in 5:
			var cov := 0.0
			for sy in 8:
				for sx in 8:
					var d := Vector2(bx + (sx + 0.5) / 8.0, by + (sy + 0.5) / 8.0).distance_to(Vector2(2.5, 2.5))
					cov += clampf(r + 0.5 - d, 0.0, 1.0)
			img.set_pixel(bx, by, Color(col.r, col.g, col.b, cov / 64.0))
	return ImageTexture.create_from_image(img)
