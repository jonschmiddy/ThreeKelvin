class_name AtmosHost
extends RefCounted

## WHAT THE ROOMS' AIR READS OFF A ROOM (`RoomAtmos`): where its layers go, its clock, where it sits on the
## screen, and the hooks that say what it is doing now. A ship-select room (`ShipRoom`) is one, and so is a
## station's Shipyard hall (`YardAtmos`).
## Why: docs/why/RoomAtmos.md#hosts

## Its key in `RoomAtmosDials`.
var id: StringName = &""
## `under` is behind every stand and hull, `above` in front of them and under the banners (or the yard's signs).
var under: Control
var above: Control
## Seconds on the room's own clock (GameClock time, so films run true).
var t := 0.0
## The lamps' beat from outside (a launch's stutter): 1 is as the room lights itself.
var lamp_k := 1.0


## The room's size in its own pixels.
func atmos_size() -> Vector2:
	return Vector2(960, 540)


## Where the passes that read the bare room go: their parent, and the index of the first (after the picture).
func atmos_early() -> Control:
	return under


func atmos_early_at() -> int:
	return 1


## The room's corner and scale in its viewport, and the viewport's size: what the passes that read the screen
## need (a ship-select room fills its 960x540 from the corner).
func atmos_canvas() -> Transform2D:
	return Transform2D.IDENTITY


func atmos_viewport() -> Vector2:
	return Vector2(960, 540)


## What in the room's picture burns on its own (R over 0: a lamp's glass, a lit window), which the air's shade
## leaves alone; null for none.
func atmos_own() -> Texture2D:
	return null


## A post, a tarp's stand or anything standing in the room, lit as the room is there.
func thing_material() -> Material:
	return null


## Each lamp's level this frame for the room's air, one a lamp of its `RoomAtmosDials` scene; a lamp past
## the end burns steady (1). The room's launch beat (`lamp_k`) multiplies it.
func atmos_levels() -> PackedFloat32Array:
	return PackedFloat32Array()


## The work burning at room time `at`, for the air's sparks, embers and heat shimmer: each
## [tip: Vector2, kind (0 a weld, 1 a grinder), the deck's row under it, and optionally its size by depth (1 the front)].
func atmos_work(_at: float) -> Array[Array]:
	return []


## The room's steam and smoke sources running at room time `at`, for the air's puffs: each [where: Vector2,
## puffs a second, size (1 a full puff), rise px/s, drift px/s, 1 smoke or 0 steam, life s].
func atmos_steam(_at: float) -> Array[Array]:
	return []


## The crew on their feet at room time `at`, for the dust they kick and the wake they leave in the mist and
## the puddles: each (x, feet row, x speed px/s, 1 when drawn in front of the hulls).
func atmos_walkers(_at: float) -> Array[Vector4]:
	return []


## The torch cuts burning at room time `at`, for the slag off them: each [tip: Vector2, the deck's row under it].
func atmos_cuts(_at: float) -> Array[Array]:
	return []


## The room's own back door at room time `at`, when it draws its opening itself, or null.
func atmos_door(_at: float) -> RoomAtmos.Door:
	return null


## The crane's load at room time `at` (its shadow), or an empty rect.
func atmos_crane(_at: float) -> Rect2:
	return Rect2()


## Something heavy landing on the frame of room time `at` (dust shaken off the rafters): each (x, the rafters'
## row, strength).
func atmos_thumps(_at: float) -> Array[Vector3]:
	return []


## The room's own drip sources, when its puddles are its own: each (x, the drop's first row, the puddle's row).
func atmos_drips() -> Array[Vector3]:
	return []
