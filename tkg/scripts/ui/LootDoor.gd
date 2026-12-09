class_name LootDoor
extends Control

## SECTOR LOOT IN ONE FIXED SPOT (Jon, Dec 8, pick C): "always at the bottom middle of the screen
## whenever there's loot", and "Make it bigger, so it's hard to miss." The loot door's own look, MARK
## brackets and HOT words, at twice a tag's size on whole pixels; it opens the pile (`_open_loose`).
## Why: docs/why/ShipChoices.md#sector-loot-door

## The door's foot above LOCAL's bottom edge, px.
const FOOT := 16.0

var screen: Control = null
var events: LocalEventDrawer = null
## The door itself: a loot word, `big` (`ShipChoices.Tag`), named SectorLoot for `LocalTag.word_on`.
var door: ShipChoices.Tag = null
var _loose := -1


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	name = "LootDoor"


## LOCAL's door on screen `on`, made the first time, counted for system n.
static func fill_on(on: Control, n: MapGen.MapNode, ev: LocalEventDrawer) -> void:
	var d := of(on)
	if d == null:
		d = LootDoor.new()
		d.screen = on
		on.add_child(d)
	d.events = ev
	d.fill(n)


## The door on screen `on`, or null.
static func of(on: Control) -> LootDoor:
	if on == null or not is_instance_valid(on):
		return null
	for c in on.get_children():
		if c is LootDoor:
			return c
	return null


## Where the door stands on screen `on`, global, while it shows; else `Rect2()`. What must keep off
## it (your ship's tags, the event tag, the reward stack, A.S.H.) reads this.
static func rect_on(on: Control) -> Rect2:
	var d := of(on)
	if d == null or not d.is_visible_in_tree() or d.door == null:
		return Rect2()
	return d.door.get_global_rect()


## Loose things in system n's pile (`Run.sector_loot`: its floor and the opened wrecks), the door's
## count; 0 where it shows none (a run over, the Custodian's body waiting, anywhere but a system).
static func count_at(n: MapGen.MapNode) -> int:
	if n == null or Run.dead or Router.final_loot \
			or not n.type in [MapGen.NodeType.SYSTEM, MapGen.NodeType.STATION]:
		return 0
	var pile := Run.sector_loot(n)
	return Run.jetsam_left(n, pile) if pile != null else 0


func fill(n: MapGen.MapNode) -> void:
	var k := count_at(n)
	if k == _loose:
		return
	_loose = k
	if door == null:
		door = ShipChoices.Tag.new()
		door.loot = true
		door.big = true
		door.name = LocalTag.word_name("SECTOR LOOT")
		add_child(door)
		door.pressed.connect(func() -> void:
			if screen != null and is_instance_valid(screen):
				screen.call(&"_open_loose"))
		door.hovered.connect(func(on: bool) -> void:
			door.hot = on
			door.queue_redraw())
	door.verb = "SECTOR LOOT · %d" % k
	door.size = door.want()
	door.queue_redraw()


func _process(_d: float) -> void:
	var hide := _loose <= 0 or door == null or Run.dead or Router.final_loot \
		or (events != null and is_instance_valid(events) and events.page != &"") \
		or ShipChoices.covered(events) \
		or (screen != null and screen.has_method(&"fighting") and bool(screen.call(&"fighting"))) \
		or (screen != null and screen.has_method(&"has_open_container") and bool(screen.call(&"has_open_container")))
	visible = not hide
	if hide:
		return
	var room := get_parent_area_size()
	var at := Vector2(roundf((room.x - door.size.x) * 0.5), roundf(room.y - FOOT - door.size.y))
	if door.position != at:
		door.position = at
