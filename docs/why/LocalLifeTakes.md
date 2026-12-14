The reasoning behind `tkg/scripts/ui/LocalLifeTakes.gd` and its helpers (`LocalLifeCraft.gd`,
`LocalLifePlumes.gd`, `LocalLifeLaunch.gd`, `shaders/local_eclipse.gdshader`); each heading is
referenced from the code by a `Why:` line.

# Local life takes

Jon kept four LOCAL ideas on the Dec 14 ideas page (mockups drawn over stills in
`tk-scratch/one-style/wow5/`), with notes:

1. Satellites: "YES and maybe traffic around the planet? Probably slower too? IDK. Could have a lot of diversity."
2. Ice plumes: "YES!! More intermittent, though."
3. Launches: "AND LANDINGS. These should be slower, though."
4. The moon over the sun: "This should be rare, but I love it. Should look like a real solar eclipse."

Each idea has three takes, each a different idea rather than three strengths of one, behind
`-- life=sats:N,plumes:N,launch:N,eclipse:N` (N 1 to 3, 0 or absent for today). With no switch
`LocalLife` never builds any of it, so LOCAL is exactly as before.

Everything is worked out from the sky's clock alone (`LocalSky.t`, held in PAINTED's and ONE's
poses as the traffic is), so the same moment always shows the same thing, reduced motion holds it
still (the sky's clock stops), and a harness can film every take on one clock. Everything is a
block of the sky's 480 x 270 picture, drawn over RADIANT's and ONE's glow (so none of it glows
soft). It fades out with the traffic whenever LOCAL is not quiet (an event's subject up, a fight,
a zoom), so none of it can be read as part of an encounter.

It stands only where it makes sense: satellites and launches round a settled system's world that
people could live on (`SETTLED_GROUND`), plumes on an ice world (`ice`, `europa`), the eclipse
where a sun (not a pulsar or the core) is in view clear of the world you orbit and that world has
a moon.

## Satellites

Take 1, a slow ring of mixed satellites: dots, panel satellites, bigger ones with wide panels and
beacons, on low and high orbits, steep and flat, a few going the other way. Each flashes in three
steps as it comes out of the world's shadow (the same shadow test the moons use), and a panel
satellite glints once an orbit. Periods are 2 to 5 minutes (Jon: slower). ONE lights the world
from a little behind, so most of the space in front of it is in the world's shadow; over half
the orbits are dawn-dusk ones (their plane square to the sunlight, as real Sun-synchronous orbits
are), which stay lit, so the ring reads at all; the bigger ones blink in the shadow. Take 2 adds small craft
among them: climbing from the ground to an orbit, coming down glowing through the air, or passing
along an orbit. Take 3 is a busy orbit: a small station with blinking lights, shuttles up to it,
docked a while (its green light on) and down again, and a tug out to a satellite and back.

## Plumes

Take 1: one geyser at a time, now and then (a slot every 17 s, three in four used), rising and
falling back. Take 2: a row of vents along a crack on the limb, waking one after another, then
quiet for half a minute. Take 3: a burst whose finest spray does not fall back but drifts away
from the sun as a thin haze, lit where it is in sunlight. Every particle is lit only out of the
world's shadow, so a plume that rises out of the night side lights up where it climbs into the
sun (the picture Jon liked).

## Launches

Take 1: slow lift-offs on lines of exhaust that lean over downrange and linger, and landings that
come down glowing, then a retro burn at the ground. Take 2: launches climb to a depot on orbit
and dock (its light blinks), and craft leave it, burn and come down glowing. Take 3: launches
seen against the night side and its city lights: an orange point rising, its exhaust opening into
a pale lit plume once it climbs into the sunlight (the twilight plume), and landings as glowing
streaks across the night. A night launch leans toward the sun and climbs higher than take 1's, or
from deep on the night side it would never reach the light.

## Eclipse

RARE BY DEFAULT: one system in three that has a moon lines up (a fixed roll per system), and
there the first eclipse comes 1 to 4 minutes after LOCAL opens, then one every 8 minutes, each 20
s long. A visit shorter than a minute never sees one; a player who stays to read an event or
sort the hold in the right system may. `eclipse_at=S` (or a harness setting
`LocalLifeTakes.eclipse_at`) puts the first one S seconds in wherever an eclipse can happen, to
film it. None with reduced motion.

The moon that crosses is one of the world's moons too far out to be drawn lit: against the sun it
shows its night side, a black disc a little larger than the sun's, with a faint crescent of light
off the world. It slows over the sun (its path eased), so totality lasts about four seconds of
the twenty. As the sun goes, the sky dims and the world you orbit, its moons and its air take less
light (their own `k_light`, so the city lights stay bright).

Take 1, the diamond ring: a bead and a cross of light at the last of the sun as it goes and as it
comes back, and in totality a thin pearly ring, a block or two wide, round the moon. Take 2, the
corona: long streamers along the sun's equator tapering to points, short brushes at its poles, in
four dithered steps, pink prominences at the limb, and Baily's beads (the sun through the valleys
of the moon's edge) at the contacts. Take 3, the shadow: a thin ring only, but the moon's shadow
crosses the world's lit face (cast as the moons' shadows are, `moon_sh`), the sky goes deeper
and bluer and the stars come out one by one. Every take puts stars out in the dark of the sky.
This is the one place a sun has anything round it (Jon asked for the corona and the ring of light).
