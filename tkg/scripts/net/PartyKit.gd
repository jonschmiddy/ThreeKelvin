class_name PartyKit
extends RefCounted

## What a partner's card shows beside the ship (PROTOCOL 22): fuel, credits and the hold's shape.
## Off the build on purpose: a build that changes repaints the hull. Sent with presence, on change.
## Why: docs/why/PartyKit.md#party-kit

## [fuel, tank, credits, cols, rows, then x, y, w, h for each thing in the hold].
const HEAD := 5
## Bounds on what a peer may say: past any hold (6 x 6 today) and any purse in play.
const SIDE_MAX := 8
const ITEMS_MAX := 64
const NUM_MAX := 1000000

var fuel := 0
var tank := 1
var credits := 0
var cols := 0
var rows := 0
var items: Array[Rect2i] = []


## This ship's, as the wire carries it. Empty before a run.
static func local() -> PackedInt32Array:
	var out := PackedInt32Array()
	if Run.hull == null:
		return out
	var g := Run.hold_grid()
	out.append_array([Run.fuel, maxi(1, Run.fuel_cap()), Run.credits, g.x, g.y])
	for m in Run.cargo:
		if m.hold_at.x < 0 or out.size() >= HEAD + 4 * ITEMS_MAX:
			continue
		var f := m.footprint()
		out.append_array([m.hold_at.x, m.hold_at.y, f.x, f.y])
	return out


## A said kit read as every machine reads it, or null when it is not one. Things off the grid are cut.
static func read(p: PackedInt32Array) -> PartyKit:
	if p.size() < HEAD or (p.size() - HEAD) % 4 != 0 or p.size() > HEAD + 4 * ITEMS_MAX:
		return null
	var k := PartyKit.new()
	k.fuel = clampi(p[0], 0, NUM_MAX)
	k.tank = clampi(p[1], 1, NUM_MAX)
	k.credits = clampi(p[2], 0, NUM_MAX)
	k.cols = p[3]
	k.rows = p[4]
	if k.cols < 1 or k.rows < 1 or k.cols > SIDE_MAX or k.rows > SIDE_MAX:
		return null
	var grid := Rect2i(0, 0, k.cols, k.rows)
	for i in range(HEAD, p.size(), 4):
		var r := Rect2i(p[i], p[i + 1], p[i + 2], p[i + 3])
		if r.size.x >= 1 and r.size.y >= 1 and grid.encloses(r):
			k.items.append(r)
	return k


## Cells used, each counted once: a crafted kit could say two things share a cell.
func taken() -> Dictionary[Vector2i, bool]:
	var out: Dictionary[Vector2i, bool] = {}
	for r in items:
		for y in range(r.position.y, r.end.y):
			for x in range(r.position.x, r.end.x):
				out[Vector2i(x, y)] = true
	return out


func room() -> int:
	return cols * rows - taken().size()


## Where a thing of `size` would land, first fit as the receiver's own hold places it, or (-1,-1).
## A hint only: the receiver decides when the give arrives (`PartyGive.accept`).
func landing(size: Vector2i) -> Vector2i:
	var t := taken()
	for y in rows - size.y + 1:
		for x in cols - size.x + 1:
			var ok := true
			for dy in size.y:
				for dx in size.x:
					if t.has(Vector2i(x + dx, y + dy)):
						ok = false
			if ok:
				return Vector2i(x, y)
	return -Vector2i.ONE
