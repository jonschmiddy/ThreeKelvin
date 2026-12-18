extends RefCounted

## A world's GRAVITY and MASS rows for the sector panel (Jon, Dec 17: "Report mass of the
## planets in KG?"). Only words: a giant's flight pull stays its `gm_frac`.
## Why: docs/why/WorldMass.md#world-mass

## Earth's mass (kg). 1 G here is Earth's own surface pull, GM/R^2 at its mean radius.
const EARTH_KG := 5.972e24
## How far one world's size strays from its kind's, either way.
const SPREAD := 0.08

## Each kind's size in Earth radii, after a real body of that kind.
## Why: docs/why/WorldMass.md#size-table
const SIZE := {
	&"rock": 0.53,       # Mars: a bare rocky planet
	&"moon": 0.27,       # the Moon
	&"desert": 0.80,     # between Mars and Venus: a dry rocky planet
	&"iron": 0.38,       # Mercury: an iron core with a thin crust
	&"ice": 0.41,        # Ganymede, the largest ice body known
	&"lava": 1.47,       # Kepler-10b, a molten super-Earth close to its star
	&"verdant": 1.00,    # Earth
	&"ocean": 1.50,      # a water world, puffed up by its deep ocean
	&"toxic": 0.95,      # Venus
	&"city": 1.00,       # Earth: people settle Earth-like worlds
	&"crystal": 0.70,    # a small mineral world; no known twin
	&"eyeball": 0.92,    # TRAPPIST-1e, locked to a red dwarf
	&"cracked": 0.29,    # Io, cracked by tides
	&"hurricane": 1.20,  # a wet super-Earth
	&"haze": 0.40,       # Titan: nitrogen and methane smog
	&"volcanic": 1.00,   # a young Earth
	&"biolum": 1.10,     # a living world a little over Earth's size
	&"megacity": 1.00,   # Earth, built over
	&"shattered": 1.00,  # an Earth-size world, weighed whole
	&"carbonA": 1.30,    # a carbon planet, graphite crust
	&"carbonB": 1.50,    # a carbon planet under tar seas
	&"carbonC": 1.88,    # 55 Cancri e, the "diamond planet"
	&"scorched": 1.30,   # LHS 3844 b, bare rock its star stripped of air
	&"rogue": 1.00,      # a free-floating Earth-size world
	&"aurora": 1.10,     # a big iron core, so a strong field
	&"lightning": 1.05,  # Earth-like, stormy air
	&"comet": 3.40,      # TOI-849b, a giant's core boiled bare
	&"europa": 0.245,    # Europa
	&"swamp": 1.00,      # Earth-like, wet
}

## A gas giant's real mass (kg) and its spread (least, most times), for its kind.
const GIANT_KG := {
	&"banded": [1.90e27, 0.3, 3.0],    # Jupiter
	&"storm": [1.90e27, 0.3, 3.0],     # Jupiter
	&"hotjup": [1.90e27, 0.3, 3.0],    # Jupiter, close in
	&"icegiant": [1.02e26, 0.5, 2.0],  # Neptune
	&"violet": [1.02e26, 0.5, 2.0],    # Neptune
}


## The pull at its surface, in G, as the GRAVITY row shows it before rounding.
static func gravity(b: SystemLayout.Body) -> float:
	var giant: bool = Worlds.WORLD[b.world].get("giant", false)
	return (1.6 + b.r * 0.12) if giant else (0.1 + b.r * 0.11)


## The GRAVITY row's words.
static func gravity_line(b: SystemLayout.Body) -> String:
	return "%.2f G" % gravity(b)


## Where in its kind's spread this world is, 0 to 1: the same every visit.
static func _roll(b: SystemLayout.Body) -> float:
	return Rng.derive(&"world_mass", b.seed).randf()


## Its size in Earth radii: its kind's, strayed by up to SPREAD.
static func radius(b: SystemLayout.Body) -> float:
	return float(SIZE.get(b.world, 1.0)) * lerpf(1.0 - SPREAD, 1.0 + SPREAD, _roll(b))


## M = g R^2 / G, in Earth units: g in G, r in Earth radii.
static func kg_from(g: float, r: float) -> float:
	return g * r * r * EARTH_KG


## Its mass (kg): a gas giant's from its kind, any other from the GRAVITY row as shown.
static func kg(b: SystemLayout.Body) -> float:
	if GIANT_KG.has(b.world):
		var gk: Array = GIANT_KG[b.world]
		return float(gk[0]) * exp(lerpf(log(float(gk[1])), log(float(gk[2])), _roll(b)))
	return kg_from(float(gravity_line(b).split(" ")[0]), radius(b))


## "5.97E24 KG": two decimals, E, the power, KG.
static func kg_line(m: float) -> String:
	var e := floori(log(m) / log(10.0))
	var x := m / pow(10.0, e)
	if snappedf(x, 0.01) >= 10.0:
		x /= 10.0
		e += 1
	elif snappedf(x, 0.01) < 1.0:
		x *= 10.0
		e -= 1
	return "%.2fE%d KG" % [x, e]
