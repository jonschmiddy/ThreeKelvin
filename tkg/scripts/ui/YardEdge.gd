class_name YardEdge
extends Node

## The elevator's column as the yard's hall runs on into it: kept out of the picture
## while it is away, its dark drawn behind its header and gaps, the clips let go.
## Why: docs/why/StationScreen.md#yard-edge

var screen: StationScreen

## Whether the ladder is panning this screen in or out right now.
func _panning() -> bool:
	return ZoomLadder.busy() and ZoomLadder.active._pan_view != null \
		and is_instance_valid(ZoomLadder.active._pan_view) and ZoomLadder.active._pan_view.visible
var _rest_x := NAN
var _on := false
var _clipped: Array = []
## Whether the screen is clipping the zoomed yard, and what its clip was before.
var _held := false
var _screen_clip := false

func _process(_d: float) -> void:
	var r := screen._rail if screen != null else null
	var sc: YardScene = screen._scene if screen != null else null
	if r == null or not is_instance_valid(r) or sc == null or not is_instance_valid(sc):
		return
	if not r.draw.is_connected(_dark):
		r.draw.connect(_dark)
	# (your cutaway or the ship for sale's, `YardSaleView`: either has the yard zoomed)
	var zoomed := (screen._cutaway != null and is_instance_valid(screen._cutaway)) \
		or (screen._sale != null and is_instance_valid(screen._sale))
	# (the elevator's own place: the ladder's note of it, or learned while it
	# stands in it)
	if not screen._lad.is_empty() and not is_nan(float(screen._lad.get("rail_x", NAN))):
		_rest_x = float(screen._lad.rail_x)
	elif screen._rail_slide == null and not zoomed:
		_rest_x = r.position.x
	# (not while the cutaway has the yard zoomed: the hall is not where it was)
	var away := not is_nan(_rest_x) and r.position.x < _rest_x - 0.5 and not zoomed
	# The elevator fully away is not drawn, so the pan and flight never show it through.
	var gone := away and r.position.x <= _rest_x - r.size.x + 0.5
	# (and through the whole flight in, wherever its row puts it back for a
	# frame while the screen is laid out)
	if not screen._lad.is_empty() and not bool(screen._lad.get("out", false)):
		gone = true
	# (by its alpha, not `visible`: hidden, the row it stands in would close up)
	r.modulate.a = 0.0 if gone else screen._rail_a * screen._lab_rail_a
	r.z_index = 2 if screen._lab_lift else (1 if (away and not gone and not _panning()) or zoomed else 0)
	# Zoomed, the yard's own picture fills the column the elevator leaves, or it stood empty and dark
	# until the panel came in: Jon read it as the panel, empty. Why: docs/why/YardSaleView.md#the-column
	var open := away or zoomed
	# (and the screen holds it, so the zoomed hall never climbs over the HUD above the station)
	if zoomed != _held:
		_held = zoomed
		if zoomed:
			_screen_clip = screen.clip_contents
			_measure_cover(r, sc)
		screen.clip_contents = true if zoomed else _screen_clip
		r.queue_redraw()
	if open == _on:
		return
	_on = open
	r.queue_redraw()
	# The yard's hall runs on into the elevator's
	# column, under the ships, with the elevator over it.
	sc.set_edge(open)
	# (every box between the yard and this screen that would clip it)
	if open:
		_clipped = []
		var c: Node = sc
		while c != null and c != screen:
			if c is Control and (c as Control).clip_contents:
				_clipped.append(c)
				(c as Control).clip_contents = false
			c = c.get_parent()
	else:
		for c in _clipped:
			if is_instance_valid(c):
				(c as Control).clip_contents = true
		_clipped = []


## Sliding away, the elevator keeps the screen's dark behind its header and gaps: the
## hall run on into its column showed through them, the title afloat on it.
func _dark() -> void:
	var r := screen._rail if screen != null else null
	if _on and r != null and is_instance_valid(r):
		r.draw_rect(Rect2(Vector2.ZERO, r.size), UITheme.VOID)
	if _held and r != null and is_instance_valid(r) and _cover.has_area():
		# the column as it stood, the yard's frame line at its edge, going out with the elevator
		r.draw_rect(_cover, UITheme.VOID)
		var b := _frame
		r.draw_rect(b, _frame_bg)
		r.draw_rect(Rect2(b.position, Vector2(1, b.size.y)), _frame_line)
		r.draw_rect(Rect2(b.position, Vector2(b.size.x, 1)), _frame_line)
		r.draw_rect(Rect2(b.position + Vector2(0, b.size.y - 1), Vector2(b.size.x, 1)), _frame_line)


## THE COLUMN'S STRIP, carried by the elevator while the yard is zoomed: the screen's dark from its left edge to
## the yard's box, and the yard panel's frame and margin over it, in the elevator's own pixels at rest. Unclipped,
## the zoomed yard drew over them while the elevator still stood (Jon). Why: docs/why/YardSaleView.md#the-column
var _cover := Rect2()
var _frame := Rect2()
var _frame_bg := UITheme.PANEL
var _frame_line := UITheme.LINE


func _measure_cover(r: Control, sc: YardScene) -> void:
	var at := r.get_global_rect().position - Vector2((r.position.x - _rest_x) if not is_nan(_rest_x) else 0.0, 0.0)
	var box := (sc.get_parent() as Control).get_global_rect()
	var sg := screen.get_global_rect()
	_cover = Rect2(sg.position - at, Vector2(box.position.x - sg.position.x, sg.size.y))
	_frame = Rect2()
	var c: Node = sc.get_parent()
	while c != null and c != screen and not c is PanelContainer:
		c = c.get_parent()
	var yw := c as PanelContainer
	if yw == null:
		return
	var yg := yw.get_global_rect()
	_frame = Rect2(yg.position - at, Vector2(box.position.x - yg.position.x, yg.size.y))
	var sb := yw.get_theme_stylebox(&"panel") as StyleBoxFlat
	if sb != null:
		_frame_bg = sb.bg_color
		_frame_line = sb.border_color


## For the harness: the strip the elevator carries now, on screen, or Rect2() when it carries none.
func strip_rect() -> Rect2:
	var r := screen._rail if screen != null else null
	if not _held or r == null or not is_instance_valid(r) or not _cover.has_area():
		return Rect2()
	return Rect2(r.get_global_rect().position + _cover.position, _cover.size)
