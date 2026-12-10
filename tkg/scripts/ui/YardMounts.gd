class_name YardMounts
extends RefCounted

## The fitted weapons on the front door: drawn on a hull standing, and the kit a chassis
## launches with (`YardInfo` keeps the band's words).

## The fitted weapons drawn on a hull standing in the yard (`MountPoints`, passive).
static func mount(view: ShipView, hull: HullData, kit: Array[ModuleData]) -> MountPoints:
	var pts := MountPoints.new()
	pts.ship = hull
	pts.fitted = kit
	view.add_child(pts)
	pts.attach(view)
	pts.passive()
	pts.use_parent_material = true
	pts.refresh()
	return pts


## What a chassis launches with, fitted on `Run` for a moment and put back. Nothing hears the moment: the ship it
## was is the ship it is (its listeners cost a grade chip 20 ms, Jon, Dec 10). Why: docs/why/ShipRoom.md#stood-once
static func kit_for(m: StringName, w: HullData.Weight, tier: int) -> Array[ModuleData]:
	var hull := Run.hull
	var was := Run.installed.duplicate()
	var hp := Run.hp
	var quiet := Sig.is_blocking_signals()
	Sig.set_block_signals(true)
	Run.fit_chassis(m, w, tier)
	Sig.set_block_signals(quiet)
	var out: Array[ModuleData] = []
	out.assign(Run.installed)
	Run.hull = hull
	Run.installed.assign(was)
	Run.hp = hp
	return out
