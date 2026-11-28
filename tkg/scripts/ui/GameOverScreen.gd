class_name GameOverScreen
extends Control

## JON'S THANK-YOU NOTE, shown on the win screen when the core's boss is beaten.
## The text lives in `AlphaNotes.ALPHA_THANKS`, beside his welcome note.
const ALPHA_THANKS := AlphaNotes.ALPHA_THANKS
const WIN_TITLE := "YOU WON"
const LOST_TITLE := "RUN ENDED"

## The ending's letter (`NoteCard`): on a win Jon's note, on a death the reason; the numbers,
## the buttons.
var card: NoteCard = null

## `still` is the picture the run ended on, drawn under the panel; `look` is how the panel arrives.
func setup(still: Texture2D = null, look: StringName = &"") -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if Run.won:
		_win()
		return
	if still != null:
		# The whole game picture, wherever this screen sits in it.
		# (not top_level: that draws it over everything, the panel included)
		var pic := TextureRect.new()
		pic.texture = still
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode = TextureRect.STRETCH_SCALE
		pic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(pic)
		_still = pic
		_place_still()
	_lost()
	if still != null and look != &"":
		_arrive(card.panel.get_parent() as Control)


var _stats_label: Control = null
var _still: TextureRect = null


## The kept picture over the whole game picture, wherever this screen has been
## laid out: the HUD going away moves this screen up a frame after it arrives.
func _place_still() -> void:
	if _still == null or not is_inside_tree():
		return
	_still.position = -get_global_transform().origin
	_still.size = get_viewport_rect().size


func _process(_d: float) -> void:
	if _still != null:
		_place_still()

## THE PANEL ARRIVES over the picture the run ended on, and nothing can be
## pressed until its buttons are up.
func _arrive(centre: Control) -> void:
	var buttons: Array[Button] = []
	for b in find_children("*", "Button", true, false):
		(b as Button).disabled = true
		buttons.append(b)
	var block := Control.new()
	block.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	block.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(block)
	var tw := create_tween()
	# Fades and rises in, 10 px (C's typed-in title was retired with C, Nov 14).
	centre.modulate.a = 0.0
	centre.position.y += 10.0
	var y0 := centre.position.y - 10.0
	tw.tween_property(centre, "modulate:a", 1.0, 0.4).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(centre, "position:y", y0, 0.4).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func() -> void:
		for b in buttons:
			if is_instance_valid(b):
				b.disabled = false
		block.queue_free())


## The win is Jon's note as a letter in the welcome
## note's look; the dim is lighter so the sky shows.
func _win() -> void:
	card = NoteCard.new()
	card.build(WIN_TITLE, ALPHA_THANKS, 0.5)
	add_child(card)
	card.add_section(_stats())
	# TITLE is the primary, as the alpha ends at the core; NEW RUN beside it. No SAVE MY LOGS, as on
	# the death letter: Godot writes the logs itself (Jon, Nov 29). Why: docs/why/GameOverScreen.md#death-letter
	card.add_buttons([
		NoteCard.primary("TITLE", to_title),
		Widgets.button("NEW RUN", func(): Router.new_run()),
	])


## THE DEATH IS A LETTER TOO (Jon, Nov 28, 8A): the win's case, the reason and the numbers as
## its words, NEW RUN the one plate, TITLE a smaller plate under it. No SAVE MY LOGS: Godot writes
## the logs on its own, and Settings keeps the button. Why: docs/why/GameOverScreen.md#death-letter
func _lost() -> void:
	card = NoteCard.new()
	# Cut to its words (Jon, Nov 28: "a lot of dead space"): the measure of the longest line.
	card.build(LOST_TITLE, "", 0.6, LOST_W, Vector2(12, 16))
	card.tighten(8)
	add_child(card)
	var title := card.find_child("NoteTitle", true, false) as Label
	if title != null:
		# The endings differ in colour: reaching the core is the one thing that goes right.
		title.add_theme_color_override("font_color", UITheme.BAD)
	_stats_label = _stats()
	card.set_note(_stats_label)
	var again := NoteCard.primary("NEW RUN", func(): Router.new_run())
	again.custom_minimum_size.x = PLATE_W
	card.add_buttons([again])
	# A PLAIN WAY BACK TO THE TITLE (the tutorial audit, Oct 22): the only one was Esc, then ABANDON.
	# A real plate, NEW RUN's width, the game's own look (Jon, Nov 28: "TITLE can be bigger").
	var back := Widgets.button("TITLE", to_title)
	back.name = "Title"
	back.custom_minimum_size = Vector2(PLATE_W, TITLE_H)
	back.add_theme_font_size_override("font_size", UITheme.FS_HEAD)
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	card.add_footer(back)


## The death letter's measure and its two plates' width and TITLE's height.
const LOST_W := 264.0
const PLATE_W := 132.0
const TITLE_H := 28.0


## Left as the escape menu's quit leaves a run; the record is kept and the save already gone.
static func to_title() -> void:
	Run.hull = null
	Router.show_launcher()


func _stats() -> Label:
	var lines: PackedStringArray = []
	if Run.won:
		lines.append("You reach the core with %d hull left." % Run.hp)
	else:
		lines.append(Run.death_reason)
	# The routines bought (science) on the jumps line; left off with none
	var did: PackedStringArray = ["%d jumps" % Run.jumps, "%d kills" % Run.kills]
	var routines := Run.owned_routines().size()
	if routines > 0:
		did.append("%d routine%s" % [routines, "" if routines == 1 else "s"])
	did.append("danger %d when it ended" % Run.node_at().danger)
	lines.append(" · ".join(did))
	# The whole ledger counts: unbenched exotics were as much carried as unspent scrap.
	var held: PackedStringArray = ["%d credits unspent" % Run.credits]
	for stock in Run.material_stock():
		held.append("%d %s" % [int(stock.count), str(stock.name).to_lower()])
	lines.append(" · ".join(held))
	var body := UITheme.body("\n".join(lines), UITheme.COLD, UITheme.FS_BODY)
	body.name = "RunStats"
	body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return body


## Where SAVE MY LOGS says the zip went, under the buttons.
## For the harness: whether the note fits whole (no scroll), and the panel's
## rect in this screen.
func note_scrolls() -> bool:
	return card != null and card.note_scrolls()

func panel_rect() -> Rect2:
	return card.panel_rect() if card != null else Rect2()
