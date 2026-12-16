The reasoning behind `tkg/scripts/ui/LocalLifeOrbit.gd` and its helpers (`LocalLifeCraft.gd`,
`LocalLifePlumes.gd`, `LocalLifeLaunch.gd`); the eclipse is `docs/why/LocalEclipse.md`. Each heading
is referenced from the code by a `Why:` line.

# Local life round the world

Jon kept four LOCAL ideas on the Dec 14 ideas page, with notes:

1. Satellites: "YES and maybe traffic around the planet? Probably slower too? IDK. Could have a lot of diversity."
2. Ice plumes: "YES!! More intermittent, though."
3. Launches: "AND LANDINGS. These should be slower, though."
4. The moon over the sun: "This should be rare, but I love it. Should look like a real solar eclipse."

Each was built in three takes behind a switch (`cfe704fe`), and Jon picked one of each (Dec 14):
satellites take 3, the busy orbit; plumes take 1, one geyser now and then; launches take 1,
lift-offs on lingering exhaust lines and glowing landings; the eclipse take 2, the corona. The
other takes and the `-- life=` switch are gone; what he picked is LOCAL's, with no switch.

Everything is worked out from the sky's clock alone (`LocalSky.t`, held in PAINTED's and ONE's
poses as the traffic is), so the same moment always shows the same thing, reduced motion holds it
still (the sky's clock stops), and a harness films it on a known clock. Everything is a block of
the sky's 480 x 270 picture, drawn over RADIANT's and ONE's glow (so none of it glows soft), in
every style.

It stands only where it makes sense: the busy orbit and the launches round a settled system's
world that people could live on (`SETTLED_GROUND`), the geyser on an ice world (`ice`, `europa`),
the eclipse where a sun is in view clear of the world you orbit and that world has a moon. Where
none of it stands nothing is built, so LOCAL there is as before.

## Kept on while an event is up

The takes faded out with the traffic whenever an event's subject stood in LOCAL. Jon chose to
keep them on (Dec 14: "KEEP them on"), so the life pulls back only toward the map's scale (the
zoom), as the traffic does. The moons still hold still while anything is staged (`LocalLife`,
Jon's Oct 11 rule, `MoonTest`), the crossing moon with them.

## The busy orbit

Jon's pick, take 3: a ring of mixed satellites (dots, panel satellites, bigger ones with wide
panels and beacons, on low and high orbits, steep and flat, a few going the other way), two thirds
as many as a ring alone would have, so the station's traffic reads; a small station with blinking
lights; shuttles up to it, docked a while (its green light on) and down again, glowing as they
come down through the air; and a tug out to a satellite and back.

Each satellite flashes in three steps as it comes out of the world's shadow (the same shadow test
the moons use), and a panel satellite glints once an orbit. Periods are 2 to 5 minutes (Jon:
slower). ONE lights the world from a little behind, so most of the space in front of it is in the
world's shadow; over half the orbits are dawn-dusk ones (their plane square to the sunlight, as
real Sun-synchronous orbits are), which stay lit, so the ring reads at all.

## The geyser

Jon's pick, take 1, one geyser now and then: "I like this, but have the physics of the geyser make
more sense. Like a real planetary geyser." The take sprayed like a fountain in air and drew its
unlit spray as dark dots, so it seemed to start in the air. It now follows the cryovolcanic jets
of Enceladus and Triton:

- It comes from a fissure on the ground, a short crack along the surface just inside the limb
  (drawn dark on the lit ground while it sprays), not from a point.
- There is no air. Every grain leaves the crack fast, in a narrow jet (a lean of up to 0.15
  radians for the whole jet, each grain within about 0.26 of it), and flies its own ballistic
  arc under the world's gravity: `P = base + v t - g t^2 / 2` along the vent's up. Nothing drifts
  or hangs. A grain that comes back down to the ground is gone.
- Many grains are slow and few are fast (`v = vmax (0.25 + 0.75 u^1.8)`), so the jet is dense at
  the crack and thins as it climbs; the fan opens with height from the spread of directions, and
  most of the spray falls back along those arcs.
- A grain is drawn only in sunlight (the world's shadow test): a jet that rises out of the shadow
  lights up from that height, and nothing of it shows in the dark. Cracks are chosen on the sunlit
  limb where there is one, so the jet is seen leaving the ground. Backlit ice throws the light
  forward, so a jet is a little brighter with the sun behind it (ONE's light).
- Size and pace as the take: the fastest grain tops out a fifth of the world's radius up (10 to
  42 px of the sky), 3.2 s after it left; it sprays for 5 s; a slot every 20 s, seven in ten used,
  each geyser 13 s from its first grain to its last one down.

## Launches and landings

Jon's pick, take 1: slow lift-offs on lines of exhaust that lean over downrange and linger
(the line pale where it is in sunlight, dark where it is not), and landings that come down glowing
through the air, then a retro burn at the ground. A slot every 11 s, eight in ten used, each 22 s.

Jon saw a landing filmed on Dec 16 and picked MAKE IT EASIER TO SEE: at game size the craft was one
grey pixel for its first 4 to 5 s, a short orange spark through the air, then gone as it touched the
edge. Now, still a block or two, as a craft seen from orbit should be: a lit craft (dim in the world's
shadow) with a red running light a block behind it, blinking; through the air (0.04 to 0.42 of the
radius up) a long wake, white-hot to orange to red, sixteen points 0.12 of the way down long; over
the ground a retro burn two blocks long, flickering; a white flash with a cross of blue as it sets
down (0.7 s); then the pad's light, slow-blinking, for 6 s, and out. All of it inside the 22 s slot.
