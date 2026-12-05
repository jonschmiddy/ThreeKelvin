class_name TowBar
extends HBoxContainer

## The tow on the chart's and the map's row (Jon, Dec 2): HITCH a partner's wreck here (the map
## only), TOWING with UNHITCH while one is in tow, and a wreck's own DISABLED.
## Why: docs/why/TowBar.md#tow-bar

const HITCH_TIP := "Tow their wreck to a station to repair it to 1/4 hull, free. Jumps cost 2x fuel."
const UNHITCH_TIP := "Let go. The wreck stays here."

## The system map offers HITCH; the chart only shows the tow and lets go of it.
var hitch_here := false
var _say: Label
var _btn: Button
## The wreck HITCH would take, or 0.
var _wreck := 0


static func make(on_map: bool) -> TowBar:
	var t := TowBar.new()
	t.hitch_here = on_map
	return t


func _ready() -> void:
	add_theme_constant_override("separation", 7)
	_say = UITheme.body("", UITheme.WARN, UITheme.FS_SMALL)
	_say.name = "TowWords"
	add_child(_say)
	_btn = Widgets.button("", _press)
	_btn.name = "TowButton"
	_btn.custom_minimum_size = Vector2(0, 14)
	add_child(_btn)
	Sig.party_changed.connect(refresh)
	Sig.resources_changed.connect(refresh)
	refresh()


func refresh() -> void:
	if _say == null:
		return
	_wreck = 0
	var words := ""
	var press := ""
	var me := Net.local_id()
	var towing := Net.towing_of(me)
	if Run.disabled:
		var by := Net.tower_of(me)
		words = ("DISABLED · IN TOW BY %s" % Net.name_of(by).to_upper()) if by != 0 \
			else "DISABLED · WAITING FOR A TOW"
		_say.add_theme_color_override("font_color", UITheme.BAD)
	elif towing != 0:
		words = "TOWING %s · FUEL X2" % Net.name_of(towing).to_upper()
		press = "UNHITCH"
		_btn.tooltip_text = Widgets.tip(UNHITCH_TIP)
		_say.add_theme_color_override("font_color", UITheme.WARN)
	elif hitch_here:
		var here := Net.wrecks_here()
		if not here.is_empty():
			_wreck = here[0]
			press = "HITCH %s" % Net.name_of(_wreck).to_upper()
			_btn.tooltip_text = Widgets.tip(HITCH_TIP)
	_say.text = words
	_say.visible = words != ""
	_btn.text = press
	_btn.visible = press != ""
	visible = _say.visible or _btn.visible


func _press() -> void:
	if Run.disabled:
		return
	if Net.towing_of(Net.local_id()) != 0:
		Net.unhitch()
	elif _wreck != 0:
		Net.hitch(_wreck)
