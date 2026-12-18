The reasoning behind `tkg/scripts/ui/sysmap/WorldMass.gd`; each heading is referenced from the code by a `Why:` line.

## World mass

Jon, Dec 17: "Report mass of the planets in KG?", then his picks. Every world's page on the
sector panel has a MASS row in kilograms, `5.97E24 KG`: two decimals, E, the power, KG, upper
case as the panel's other rows are. It sits under GRAVITY.

A world that is not a gas giant gets a believable size for its kind (`SIZE`, Earth radii),
strayed up to 8% either way by a roll on `Rng.derive(&"world_mass", b.seed)`, so it is the same
on every visit and two worlds of a kind differ a little. Its mass is worked out from the GRAVITY
row as the panel shows it (rounded to two places), M = g R^2 / G, so the two rows always agree.
In Earth units that is g (in G) times r^2 (in Earth radii) times Earth's 5.972E24 kg, with 1 G
taken as Earth's own surface pull at its mean radius (GM/R^2, 9.82 m/s^2). Standard gravity,
9.80665 m/s^2, would have read an Earth at 1.00 G as 5.96E24.

A gas giant (banded, storm, hotjup, icegiant, violet: `Worlds.WORLD`'s `giant`) reads a real gas
giant's mass for its kind (`GIANT_KG`): Jupiter's 1.90E27 kg times 0.3 to 3, or Neptune's 1.02E26
times 0.5 to 2, spread evenly in log by the same roll. **This number does not match the giant's
pull in flight, on purpose** (Jon, Dec 17, REALISTIC KG over its true game weight). The pull is
still ruling 20's `gm_frac`, a quarter to a tenth of the star's, so flights bend past it; a real
Jupiter is a thousandth of the Sun. The row used to read that fraction ("1/4 OF ITS STAR"); it
now reads only the KG, never both.

The giant's page still drops its FAUNA row (always NONE on a giant) so MASS does not add a row
there, as before (`SystemPanel._place_head`). Every other world's page gains the MASS row.

The EVAPORATING WORLD (`comet`) is laid out as a giant (`SystemLayout.HOT_GIANTS`, with a
`gm_frac`), but it is not a gas giant in `Worlds.WORLD`: its MASS comes from its GRAVITY and
TOI-849b's size, like any rocky world.

## Size table

Each kind after a real body of that kind (Earth radii):

| Kind | Size | After |
|---|---|---|
| rock | 0.53 | Mars, a bare rocky planet |
| moon | 0.27 | the Moon |
| desert | 0.80 | between Mars and Venus |
| iron | 0.38 | Mercury, an iron core with a thin crust |
| ice | 0.41 | Ganymede, the largest ice body known |
| lava | 1.47 | Kepler-10b, a molten super-Earth |
| verdant | 1.00 | Earth |
| ocean | 1.50 | a water world, puffed up by its ocean |
| toxic | 0.95 | Venus |
| city, megacity | 1.00 | Earth, settled or built over |
| crystal | 0.70 | a small mineral world; no known twin |
| eyeball | 0.92 | TRAPPIST-1e, locked to a red dwarf |
| cracked | 0.29 | Io, cracked by tides |
| hurricane | 1.20 | a wet super-Earth |
| haze | 0.40 | Titan, nitrogen and methane smog |
| volcanic | 1.00 | a young Earth |
| biolum | 1.10 | a living world a little over Earth's size |
| shattered | 1.00 | an Earth-size world, weighed whole |
| carbonA / B / C | 1.30 / 1.50 / 1.88 | carbon planets; C is 55 Cancri e |
| scorched | 1.30 | LHS 3844 b, bare rock stripped of air |
| rogue | 1.00 | a free-floating Earth-size world |
| aurora | 1.10 | a big iron core, so a strong field |
| lightning | 1.05 | Earth-like, stormy air |
| comet | 3.40 | TOI-849b, a giant's core boiled bare |
| europa | 0.245 | Europa |
| swamp | 1.00 | Earth-like, wet |

The game's GRAVITY runs 0.49 to 1.42 G for every kind (it follows the drawn size, `b.r`), so
the small kinds held to their real sizes come out dense: a barren moon at 0.87 G and the Moon's
size implies about 18 g/cc, where the real Moon pulls 0.17 G. The masses still read as numbers
such bodies could have; only GRAVITY over size gives it away.
