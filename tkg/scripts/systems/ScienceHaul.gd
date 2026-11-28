class_name ScienceHaul
extends RefCounted

## What a science mini game pays: ONE material, into the hold (Jon, Nov 28, direction A). Its score
## decides the grade up to the site's ceiling (depth raises the ceiling, not the floor, and a
## failure still pays common), and the grade pays one material from the site's source.
## Why: docs/why/MiniGame.md#the-haul

## The material each site group pays (Jon, Nov 18 groups; the material list's sources, Nov 19).
const SOURCE := {&"rock": &"mining", &"sky": &"cosmic", &"pulsar": &"cosmic", &"life": &"fauna", &"wreck": &"wreck"}
## The group a reading's site is in: worlds, belts and comets are rock (today's science readings),
## stars and giants sky, derelicts wreck. A group's own name stands for itself.
const GROUP := {&"barren": &"rock", &"belt": &"rock", &"comet": &"rock", &"star": &"sky", &"giant": &"sky",
	&"derelict": &"wreck"}
## The highest grade the ladder shows: legendary.
const TOP := 4


## The sector's ceiling: sectors 1-2 top out at RARE, 3-4 at EPIC, 5 at LEGENDARY.
static func ceiling(depth: int) -> int:
	return mini(TOP, 2 + (clampi(depth, 1, 5) - 1) / 2)


## A comet spot's ceiling: one under the sector's far out, the sector's near, one over at the star
## (far uncommon, near rare, at the star epic in sector 1). Why: docs/why/MiniGame.md#comet-ceilings
static func spot_ceiling(depth: int, spot: int) -> int:
	return clampi(ceiling(depth) - 1 + clampi(spot, 0, 2), 0, TOP)


## The ceiling of the reading at `site` in system `n`: a comet's by the spot it was met at.
static func ceiling_at(n: MapGen.MapNode, site: StringName) -> int:
	var depth := MapGen.tier(n.danger) if n != null else 1
	if site == &"comet":
		return spot_ceiling(depth, CometPath.spot_here())
	return ceiling(depth)


## The first sector whose ceiling reaches grade `tier` (the ladder's dark rungs say "SECTOR 5+").
static func unlocks_at(tier: int) -> int:
	for d in range(1, 6):
		if ceiling(d) >= tier:
			return d
	return 5


## The grade a score earns in sector `depth` (its ceiling): only a near-perfect run reaches the top.
static func tier_of(score: float, depth: int) -> int:
	return tier_under(score, ceiling(depth))


## The grade a score earns under ceiling `top`.
static func tier_under(score: float, top: int) -> int:
	top = clampi(top, 0, TOP)
	return maxi(0, mini(top, int(floorf(clampf(score, 0.0, 1.0) * top + 0.15))))


## The tier's key in the material ladder (`MaterialTable.TIERS`: common .. artifact).
static func tier_key(tier: int) -> StringName:
	return MaterialTable.TIERS[clampi(tier, 0, MaterialTable.TIERS.find(&"artifact"))]


## The source a site's haul comes from: its group's, rock when the site is not a science place.
static func source_of(site: StringName) -> StringName:
	return SOURCE.get(GROUP.get(site, site), &"mining")


## The material grade `tier` pays at `site` of system `n`, decided before any reel spins: one row
## of the grade (or the nearest lower one the source has) off the site's own stream.
static func roll(tier: int, site: StringName, n: MapGen.MapNode) -> Dictionary[String, Variant]:
	if n == null:
		return {}
	return MaterialTable.pick(source_of(site), tier_key(tier), Rng.derive(&"science_haul", n.index))


## Pays the haul: the rolled material into the hold, or onto the system's SECTOR LOOT when it does
## not fit. Returns {name, tier, source, held}, or {} when nothing was paid.
static func pay(tier: int, site: StringName, n: MapGen.MapNode) -> Dictionary[String, Variant]:
	var out: Dictionary[String, Variant] = {}
	var m := MaterialData.of(roll(tier, site, n))
	if m == null:
		return out
	var held := Run.has_room_for(m) and Run.stow(m)
	if not held:
		Run.sector_jetsam(n).items.append(m)
		Sig.map_changed.emit()
	Sig.resources_changed.emit()
	out.assign({name = m.name, tier = m.tier, source = m.source, held = held})
	return out


## The names a reel ticks past before it lands: the source's materials of that grade.
static func reel(tier: int, site: StringName) -> Array[String]:
	var out: Array[String] = []
	for row in MaterialTable.rows_of(source_of(site), tier_key(tier)):
		out.append(String(row.name))
	return out
