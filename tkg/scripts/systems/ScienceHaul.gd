class_name ScienceHaul
extends RefCounted

## What a science mini game pays: ONE material, into the hold (Jon, Nov 28, direction A). Its score
## decides the grade up to the site's ceiling (depth raises the ceiling, not the floor, and a
## failure still pays common), and the grade pays one material from the site's source.
## Why: docs/why/MiniGame.md#the-haul

## The material each site group pays (Jon, Nov 18 groups; the material list's sources, Nov 19).
const SOURCE := {&"rock": &"mining", &"comet": &"cosmic", &"sky": &"cosmic", &"pulsar": &"cosmic", &"life": &"fauna",
	&"wreck": &"wreck"}
## The group a reading's site is in: worlds and belts are rock, a comet its own (cosmic since Dec 17,
## as COMET ICE always was), stars and giants sky, derelicts wreck. A group's own name stands for itself.
const GROUP := {&"barren": &"rock", &"belt": &"rock", &"comet": &"comet", &"star": &"sky", &"giant": &"sky",
	&"derelict": &"wreck"}
## The highest grade the ladder shows: legendary.
const TOP := 4

## WHAT A READING PAYS, BY THE BODY IT READ (Dec 17): each profile's ids at common, uncommon, rare,
## epic and legendary. One source a profile. Why: docs/why/MiniGame.md#pays-what-you-read
const PROFILES: Dictionary[StringName, Array] = {
	&"dry_rock": [[&"core_samples"], [&"impact_glass", &"titanium_sand"], [&"vein_crystals"], [&"impact_iridium"],
		[&"deep_rock_core"]],
	&"dry_moon": [[&"ballast_sand", &"iron_ore", &"core_samples"], [&"impact_glass", &"titanium_sand"],
		[&"helium_dust", &"vein_crystals"], [&"impact_iridium"], [&"deep_rock_core"]],
	&"dry_hot": [[&"core_samples"], [&"impact_glass", &"titanium_sand"], [&"vein_crystals"], [&"flare_glass"],
		[&"deep_rock_core"]],
	&"dry_carbon": [[&"graphite_flakes", &"core_samples"], [&"titanium_sand", &"impact_glass"], [&"vein_crystals"],
		[&"diamond_rock"], [&"deep_rock_core"]],
	&"belt_stone": [[&"core_samples", &"nickel_slugs"], [&"cobalt_ore", &"impact_glass"], [&"native_gold", &"vein_crystals"],
		[&"impact_iridium"], [&"nickel_iron_core"]],
	&"belt_metal": [[&"nickel_slugs"], [&"cobalt_ore"], [&"platinum_ore", &"native_gold"], [&"impact_iridium"],
		[&"nickel_iron_core"]],
	&"belt_carbon": [[&"carbon_grit", &"core_samples"], [&"impact_glass"], [&"vein_crystals"], [&"impact_iridium"],
		[&"deep_rock_core"]],
	&"belt_glazed": [[&"core_samples"], [&"impact_glass"], [&"beam_glass"], [&"impact_iridium"], [&"deep_rock_core"]],
	&"belt_ice": [[&"asteroid_ice"], [&"bubble_ice"], [&"lithium_brine"], [&"banded_ice"], [&"deep_ice_core"]],
	&"comet_coma": [[&"comet_gas"], [&"comet_ice"], [&"comet_salts"], [&"comet_organics"], [&"comet_core"]],
	&"comet_dust": [[&"comet_dust"], [&"comet_ice"], [&"comet_salts"], [&"comet_organics"], [&"comet_core"]],
	&"comet_crust": [[&"comet_crust"], [&"comet_ice"], [&"comet_salts"], [&"comet_organics"], [&"comet_core"]],
}
## A barren reading's world (`SystemLayout.DRY`, `DRY_PULSAR`) to its profile.
const WORLD_PROFILE: Dictionary[StringName, StringName] = {&"rock": &"dry_rock", &"rogue": &"dry_rock",
	&"moon": &"dry_moon", &"scorched": &"dry_hot", &"carbonA": &"dry_carbon", &"carbonC": &"dry_carbon"}
## A belt reading's composition (`SystemLayout.BELT_KINDS`, and a pulsar's rubble) to its profile.
const BELT_PROFILE: Dictionary[String, StringName] = {"ROCK AND METAL": &"belt_stone", "ICE AND DUST": &"belt_ice",
	"CARBON, DARK": &"belt_carbon", "NICKEL-IRON": &"belt_metal", "RUBBLE, GLAZED BY THE BEAM": &"belt_glazed"}
## A comet reading's own profile, by its option.
const COMET_PROFILE: Dictionary[StringName, StringName] = {&"comet_coma": &"comet_coma", &"comet_dust": &"comet_dust",
	&"comet_crust": &"comet_crust"}
## A site's profile when its body is none of the above.
const SITE_PROFILE: Dictionary[StringName, StringName] = {&"barren": &"dry_rock", &"belt": &"belt_stone",
	&"comet": &"comet_coma"}
## The profiles with ice in them: only these deal the ICE CORE puzzle (`MiniGames.deal`).
const ICY: Array[StringName] = [&"belt_ice", &"comet_coma", &"comet_dust", &"comet_crust"]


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


## The profile of the reading at option `i` of system `n` (`PROFILES`): the comet's by its option,
## a world's by its world, a belt's by its make-up; &"" when `site` is not that option's own (a
## developer's `site=`), so the site's source pays as before.
static func profile_of(n: MapGen.MapNode, i: int, site: StringName) -> StringName:
	if n == null or i < 0 or i >= n.options.size():
		return &""
	var oid: StringName = n.options[i]
	if StringName(OptionTable.by_id(oid).get("site", &"")) != site:
		return &""
	if COMET_PROFILE.has(oid):
		return COMET_PROFILE[oid]
	var L := SystemLayout.of(n)
	var p := L.place_of(i)
	if p >= 0 and p < L.bodies.size():
		var b: SystemLayout.Body = L.bodies[p]
		if site == &"barren" and WORLD_PROFILE.has(b.world):
			return WORLD_PROFILE[b.world]
		if site == &"belt" and BELT_PROFILE.has(b.comp):
			return BELT_PROFILE[b.comp]
	return SITE_PROFILE.get(site, &"")


## Whether the reading at option `i` reads ice: only there is the ICE CORE puzzle dealt.
static func icy(n: MapGen.MapNode, i: int, site: StringName) -> bool:
	return profile_of(n, i, site) in ICY


## The source the reading at option `i` pays from: its profile's, else the site's.
static func source_at(n: MapGen.MapNode, i: int, site: StringName) -> StringName:
	var p := profile_of(n, i, site)
	if p == &"":
		return source_of(site)
	return StringName(MaterialTable.by_id((PROFILES[p][0] as Array)[0]).get("source", source_of(site)))


## The rows grade `tier` may pay at option `i`: the profile's at that grade, else every rolled row of
## the site's source at it. The desk's reel, the grant and the sim all draw from this one list.
static func eligible(tier: int, site: StringName, n: MapGen.MapNode, i: int) -> Array[Dictionary]:
	var p := profile_of(n, i, site)
	if p == &"":
		return MaterialTable.rows_of(source_of(site), tier_key(tier))
	var out: Array[Dictionary] = []
	for id: StringName in PROFILES[p][clampi(tier, 0, TOP)]:
		out.append(MaterialTable.by_id(id))
	return out


## The material grade `tier` pays at option `i` (`site`) of system `n`, decided before any reel
## spins: one row of `eligible`, off the system's own stream. With no profile (a developer's site) a
## source short of the grade pays the nearest lower one it has (`MaterialTable.pick`).
static func roll(tier: int, site: StringName, n: MapGen.MapNode, i: int = -1) -> Dictionary[String, Variant]:
	var out: Dictionary[String, Variant] = {}
	if n == null:
		return out
	var r := Rng.derive(&"science_haul", n.index)
	if profile_of(n, i, site) == &"":
		return MaterialTable.pick(source_of(site), tier_key(tier), r)
	var rows := eligible(tier, site, n, i)
	out.assign(rows[r.randi() % rows.size()])
	return out


## Pays the haul: the rolled material into the hold, or onto the system's SECTOR LOOT when it does
## not fit. Returns {name, tier, source, held, names}, or {} when nothing was paid; `names` is what
## the reel ticks past (the eligible rows of the grade paid).
static func pay(tier: int, site: StringName, n: MapGen.MapNode, i: int = -1) -> Dictionary[String, Variant]:
	var out: Dictionary[String, Variant] = {}
	var m := MaterialData.of(roll(tier, site, n, i))
	if m == null:
		return out
	var held := Run.has_room_for(m) and Run.stow(m)
	if not held:
		Run.sector_jetsam(n).items.append(m)
		Sig.map_changed.emit()
	Sig.resources_changed.emit()
	var at := MaterialTable.TIERS.find(m.tier)
	out.assign({name = m.name, tier = m.tier, source = m.source, held = held,
		names = reel(at if at >= 0 else tier, site, n, i)})
	return out


## The names a reel ticks past before it lands: the eligible rows of that grade.
static func reel(tier: int, site: StringName, n: MapGen.MapNode = null, i: int = -1) -> Array[String]:
	var out: Array[String] = []
	for row in eligible(tier, site, n, i):
		out.append(String(row.name))
	return out
