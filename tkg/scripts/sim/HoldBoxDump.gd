extends Node

## `holdbox=<file.json>` with `hold=CxR`: every hold grid on screen box-tested against its
## panel, the window and every other visible thing, rewritten each few frames until the run quits.
## Keyed by the view that holds the grid, so a shot that passes through several keeps each.

var out := ""
## `holdshot=<file{host}.png>`: the window too, per view, at the game's 960x540.
var shot := ""
var _seen := {}
var _tick := 0


func _ready() -> void:
	shot = Harness.arg("holdshot")
	get_window().size = Vector2i(960, 540)


func _process(_dt: float) -> void:
	_tick += 1
	if _tick % 5 != 0:
		return
	var screen := get_viewport().get_visible_rect()
	for g in _grids(get_tree().root):
		var c := g as Control
		if not c.is_visible_in_tree():
			continue
		var host := _host(c)
		_seen[host] = _test(c, screen)
		if shot != "":
			get_viewport().get_texture().get_image().save_png(shot.replace("{host}", host))
	var f := FileAccess.open(out, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(_seen, "\t"))


func _grids(n: Node) -> Array:
	var got: Array = []
	if n is HoldGrid or n is OldHold:
		got.append(n)
	for k in n.get_children():
		got.append_array(_grids(k))
	return got


## The nearest screen-sized owner, so each view's grid has its own key.
func _host(c: Control) -> String:
	var n: Node = c
	while n != null:
		for want in ["CutawayView", "TransferView", "TransferScreen", "StationScreen", "ShipScreen", "PartyScreen"]:
			var s: Script = n.get_script()
			if s != null and s.get_global_name() == want:
				return want + ("_old" if c is OldHold else "")
		n = n.get_parent()
	return "other"


func _rect(c: CanvasItem, r: Rect2) -> Rect2:
	var t := c.get_global_transform_with_canvas()
	return Rect2(t * r.position, t.basis_xform(r.size))


func _a(r: Rect2) -> Array:
	return [roundi(r.position.x), roundi(r.position.y), roundi(r.size.x), roundi(r.size.y)]


func _test(g: Control, screen: Rect2) -> Dictionary:
	var cols: int = g.get("_cols")
	var rows: int = g.get("_rows")
	var cells := _rect(g, Rect2(Vector2.ZERO, Vector2(cols, rows) * float(HoldGrid.CELL)))
	var d := {"grid": "%dx%d" % [cols, rows], "cells": _a(cells), "screen": _a(screen),
		"past_screen": _past(cells, screen)}
	# Every ancestor that bounds it: the panel it sits in, and any that clips.
	var chain: Array = []
	var n := g.get_parent()
	while n != null and n is Control:
		var pc := n as Control
		var pr := _rect(pc, Rect2(Vector2.ZERO, pc.size))
		if pc is PanelContainer or pc is ScrollContainer or pc.clip_contents:
			chain.append({"node": _name(pc), "rect": _a(pr), "clips": pc.clip_contents,
				"grid_past_it": _past(cells, pr), "it_past_screen": _past(pr, screen)})
		n = n.get_parent()
	d["bounds"] = chain
	# Items drawn past the cells.
	var stray: Array = []
	for k in g.get_children():
		if k is Control and (k as Control).visible:
			var kr := _rect(k, Rect2(Vector2.ZERO, (k as Control).size))
			var p := _past(kr, cells)
			if p.max() > 0:
				stray.append({"node": _name(k), "past": p})
	d["items_past_cells"] = stray
	# Anything else visible over the cells: not its own ancestors or children, not backdrops.
	var hits: Array = []
	var top: Node = get_tree().root
	for o in _all(top):
		var oc := o as Control
		if oc == g or g.is_ancestor_of(oc) or oc.is_ancestor_of(g) or not oc.is_visible_in_tree():
			continue
		var orr := _rect(oc, Rect2(Vector2.ZERO, oc.size))
		if orr.get_area() <= 0.0 or orr.get_area() > screen.get_area() * 0.4:
			continue
		if not (oc is Label or oc is BaseButton or oc is TextureRect or oc is PanelContainer
				or oc is RichTextLabel or oc.get_script() != null):
			continue
		var x := orr.intersection(cells)
		if x.get_area() >= 4.0:
			hits.append({"node": _name(oc), "rect": _a(orr), "overlap": _a(x)})
	d["overlaps"] = hits
	# The Exchange's frame: the opening the grid stands in.
	var ex := _find(top, "ExchangeScene")
	if ex != null and ex.is_visible_in_tree():
		var op: Rect2 = ex.call("hold_opening")
		var fr: Rect2 = ex.call("frame_rect")
		if op.has_area():
			d["frame"] = String(ex.get("hold_size"))
			d["opening"] = _a(_rect(ex, op))
			d["frame_rect"] = _a(_rect(ex, fr))
			d["grid_past_opening"] = _past(cells, _rect(ex, op))
	return d


## How far `a` runs past `b` on each side: [left, top, right, bottom], 0 when inside.
func _past(a: Rect2, b: Rect2) -> Array:
	return [maxi(0, roundi(b.position.x - a.position.x)), maxi(0, roundi(b.position.y - a.position.y)),
		maxi(0, roundi(a.end.x - b.end.x)), maxi(0, roundi(a.end.y - b.end.y))]


func _name(c: Node) -> String:
	var s: Script = c.get_script()
	var cls: String = s.get_global_name() if s != null and s.get_global_name() != "" else c.get_class()
	var t := ""
	if c is Label:
		t = " '%s'" % (c as Label).text.left(30)
	elif c is Button:
		t = " '%s'" % (c as Button).text.left(30)
	return cls + t


func _all(n: Node) -> Array:
	var got: Array = []
	for k in n.get_children():
		if k is Control:
			got.append(k)
		got.append_array(_all(k))
	return got


func _find(n: Node, cls: String) -> Node:
	var s: Script = n.get_script()
	if s != null and s.get_global_name() == cls:
		return n
	for k in n.get_children():
		var f := _find(k, cls)
		if f != null:
			return f
	return null
