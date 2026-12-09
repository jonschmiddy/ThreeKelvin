class_name CueHop
extends Control

## THE LIT-AND-BOUNCE CUE (Jon, Dec 8): one look for the first fight's attack card and the hold's
## new part. A child over its host: the host's mint hover outline, and the host hopping on a loop,
## until it is picked up (`Hints`). The hop rides the host's rest height and stands still while
## `still` says so (held, pointed at, the hand sliding it). Why: docs/why/Hints.md#lit-and-bounce

const HOP_S := 0.9
const HOP_UP_S := 0.32
const HOP_PX := 6.0
const NAME := "CueHop"

## The outline's width, px (a card draws at its own scale).
var px := float(UITheme.MARK_PX)
## The host's rest y now; and true while the host must not hop.
var rest: Callable
var still: Callable
var _t := 0.0


## Lights the cue on `host` or puts it out. `rest` and `still` as above; unset, the rest is the
## host's y when lit and it never stands still.
static func light(host: Control, on: bool, w: float = float(UITheme.MARK_PX),
		rest_of: Callable = Callable(), still_if: Callable = Callable()) -> void:
	var c := of(host)
	if on and c == null:
		c = CueHop.new()
		c.px = w
		var y0 := host.position.y
		c.rest = rest_of if rest_of.is_valid() else func() -> float: return y0
		c.still = still_if
		host.add_child(c)
	elif not on and c != null:
		c.stop()


## The cue on `host`, or null.
static func of(host: Control) -> CueHop:
	if host == null or not is_instance_valid(host):
		return null
	var c := host.get_node_or_null(NAME) as CueHop
	return c if c != null and not c.is_queued_for_deletion() else null


## The hop's height at `t` s lit, px up: a quick arc, then a rest till the next.
static func hop_at(t: float) -> float:
	var u := fmod(t, HOP_S)
	if u >= HOP_UP_S:
		return 0.0
	var x := u / HOP_UP_S
	return HOP_PX * 4.0 * x * (1.0 - x)


func _init() -> void:
	name = NAME
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


## Out: the host back at its rest, unless something else holds it now.
func stop() -> void:
	var host := get_parent() as Control
	if host != null and not _still():
		host.position.y = float(rest.call())
	queue_free()


func _still() -> bool:
	return still.is_valid() and bool(still.call())


func _process(delta: float) -> void:
	_t += delta
	var host := get_parent() as Control
	if host == null or _still():
		return
	host.position.y = roundf(float(rest.call()) - hop_at(_t))


func _draw() -> void:
	MarkOutline.draw_rect_mark(self, Rect2(Vector2.ZERO, size), px, UITheme.MARK)
