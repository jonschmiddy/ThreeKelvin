class_name ScrapIcon
extends ItemIcon

## A scrap pile in the hold: a rust tote (Jon's pick C, Dec 2) that fills by stages, with its live
## count stencilled on its front panel. Why: docs/why/ScrapPile.md#scrap-piles

var pile: ScrapPile = null
## The tote's fill stages (Jon, Dec 2): the small tote shows 5 up to 5 and 10 above; the big one the
## highest stage at or under its count, 20 below 20. The baked digits are painted out
## (tk-scratch/scrap-hold/clean_totes.py).
const SMALL_STAGES: Array[int] = [5, 10]
const BIG_STAGES: Array[int] = [20, 35, 50]
## Where the stencil was, in the art's pixels, and its paint, sampled off the art.
const SMALL_AT := Vector2(20.5, 26.5)
const BIG_AT := Vector2(27.0, 57.0)
## The small tote's paint is a shade darker and its digits 2 px thick (Jon, Dec 2: "bolder small
## number"): at 5 px tall the art's own paint and a 1 px stroke were hard to read.
const SMALL_INK := Color("#33140a")
const BIG_INK := Color("#40291f")
## The count's font size per tote: Silkscreen's digits are 5 of 8, so 5 px and 10 px tall.
const SMALL_FS := 8
const BIG_FS := 16
## Below this a cell (the party and exchange previews) shows the tote alone: no digits fit.
const MIN_CELL_FOR_COUNT := 20.0
## A patch refused for want of scrap: the totes blink red this long (as the old HUD figure did).
const FLASH_S := 0.7

static var _tex: Dictionary = {}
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


## Jon's words (Dec 2), count and cap first; also the cutaway's card (`MaterialIcon.tip_for`).
static func tip_text(p: ScrapPile) -> String:
	return Widgets.tip("SCRAP %d / %d\nA %s bin of scrap.\nProbate ships patch their hull with scrap. The max stack size is %d."
		% [p.amount, p.cap(), "large" if p.is_big() else "small", p.cap()])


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


## The fill stage a count shows (5, 10; or 20, 35, 50).
static func stage(amount: int, big: bool) -> int:
	if not big:
		return SMALL_STAGES[0] if amount <= SMALL_STAGES[0] else SMALL_STAGES[1]
	var stages := BIG_STAGES
	var out := stages[0]
	for s in stages:
		if amount >= s:
			out = s
	return out


## The tote's picture for a count. Loaded once per stage.
static func tote(amount: int, big: bool) -> Texture2D:
	var key := "tote_%s_%d" % ["big" if big else "small", stage(amount, big)]
	if not _tex.has(key):
		_tex[key] = load("res://art/sprites/scrap/%s.png" % key)
	return _tex[key]


## Whether the count is drawn at this size: not on a preview's tiny cells.
func shows_count() -> bool:
	return pile != null and size.x / float(pile.footprint().x) >= MIN_CELL_FOR_COUNT


func _draw() -> void:
	if pile == null:
		return
	var tex := tote(pile.amount, pile.is_big())
	if tex == null:
		return
	# Unscaled in the hold (40 and 80 px); a preview's grid draws it at its own cell.
	draw_texture_rect(tex, Rect2(Vector2.ZERO, size), false)
	if flashing():
		draw_rect(Rect2(Vector2.ONE, size - Vector2(2, 2)), UITheme.LEAVE, false, 2.0)
	if not shows_count():
		return
	var k := size.x / float(tex.get_width())
	var fs := (BIG_FS if pile.is_big() else SMALL_FS) * maxi(1, int(round(k)))
	var f := UITheme.pixel_font()
	var text := str(pile.amount)
	var w := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var at := (BIG_AT if pile.is_big() else SMALL_AT) * k
	var tall := float(fs) * 5.0 / 8.0
	var base := Vector2(round(at.x - w * 0.5), round(at.y + tall * 0.5))
	var ink := UITheme.LEAVE if flashing() else (BIG_INK if pile.is_big() else SMALL_INK)
	# the small count bold: drawn twice, 1 px apart, and centred on both
	var passes := 1 if pile.is_big() else 2
	base.x -= float(passes - 1) * 0.5
	base.x = round(base.x)
	for i in passes:
		draw_string(f, base + Vector2(i, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, ink)
