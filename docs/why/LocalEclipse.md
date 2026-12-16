The reasoning behind `tkg/scripts/ui/LocalEclipse.gd`, the crossing moon in `LocalLife`, the eclipse
in `LocalLifeOrbit` and `shaders/local_eclipse.gdshader`. Each heading is referenced from the code by
a `Why:` line.

# The moon over the sun

Jon asked for it Dec 14 ("This should be rare, but I love it. Should look like a real solar
eclipse.") and picked take 2, the corona: streamers, pink prominences at the edge and Baily's
beads. His notes on it:

- "Can the eclipse look a bit better here?"
- "Also the animation is really jittery."
- "Also the moon should not spawn out from nowhere."
- "Also we should get the moons shadow on the world, but it should be in the right spot compared
  to its star, if that makes sense."

## The real moon

The take drew a dark disc that eased in beside the sun and out again. Now the eclipse is the
system's own moon on a real orbit. Where one lines up (`moon_r`: the same rarity as the take, one
system in three that has a moon, by a fixed roll; a sun, not a pulsar or the core, on screen and
clear of the world), the world's first moon is drawn a little wider than the sun (3 px of the
960 x 540 more in radius, so totality lasts a few seconds), and `LocalLife` puts it on an orbit
that carries it over the sun's middle: a circle round the world, `a (cos ph p0 + sin ph v0)`, its
period 8 minutes, so it crosses once every 8 minutes, the first crossing 1 to 4 minutes after
LOCAL opens (the take's timing). It goes round all the time, as the other moons do, so it is seen
coming in and going away; it holds still with them while anything is staged.

Its orbit is chosen so the crossing is slow enough to see (its plane tipped toward or away from
you until its disc is on the sun's for about 20 s), keeps clear of your ship, a station's side and
the dock's corridor all the way round (`MoonTest`), and keeps its shadow on the world's lit face
all through the crossing. Best is one with the moon on screen 8 s before and after; LOCAL's sun
sits near the top of the screen, though, so mostly the moon comes in past the screen's edge
instead (never out from behind the world). Where the slow orbit's arc would cross your ship (a big
world close by, the sun beyond your ship), a quicker, flatter one is tried, its disc on the sun's
for 14 or 10 s. If no orbit does all that, the moon is just a big moon on an ordinary orbit. Over
four runs, 30 of the 37 worlds that line up get a crossing: about one world with moons in five.

As it nears the sun on screen it turns its night side to you: its light swings round from the one
the moons always take to one from behind it and a little to the side (`moon_light`), starting
six radii out, so it is a thin crescent on its way in and dark only over the sun (a moon in front
of the sun is a new moon). Fully backlit any sooner, it was a black disc you could hardly see
coming.

## Smooth crossing

The take's disc moved a whole block at a time, eased fast-slow-fast, on PAINTED's and ONE's
8-a-second poses, so it jumped. The moon now goes at an even speed on the moons' own smooth clock,
and its disc is drawn round its true middle between blocks (`PlanetView.set_drift`), so over the
sun its edge creeps a block at a time along the edge instead of the whole disc jumping. Everything
the eclipse shows (how much of the sun is covered, totality, the beads, the diamond ring) is
worked out from that true place.

## The shadow

The sunlight past the moon lands on the world where a line from the moon along the world's light
(the direction toward its star, as the world is lit) meets the world's face (`shadow_on`). The
orbit is chosen so that, at the crossing's middle, it lands on the lit face on the line from the
sun toward the world's middle (`orbits`, `f`), as far out as makes it round: the light comes in
slanted, which stretches a spot one way, and the face curves away from you, which squashes it the
other; at `f = (1 - Lz) / sqrt(|Lxy|^2 + (1 - Lz)^2)` of the radius the two cancel. Nearer the
middle, the first try, it was a long smear that raced toward the terminator. As the moon moves its
shadow moves with it, along the same light. That is the right spot compared to its star: the shadow is
always offset from the moon the way the light travels, as every moon's shadow is drawn on its
world (`moon_sh`, `OneShadow`). It is drawn as a dark middle with a soft edge (a radius given
negative: two steps of half-light in ONE and PAINTED, a smooth edge in the others), on the day
side only. The rest of the world keeps its light: in space nothing but the shadow's own spot goes
dark.

## The corona

`local_eclipse.gdshader`, drawn only round the sun while the moon is within a few px of it:

- The moon's own disc is darkened to its night side (with a faint crescent of light off the world
  on the side toward it), so it is the same silhouette in every style.
- Baily's beads: the moon's edge dips in valleys a block deep, and as the last of the sun goes
  and comes back it shines through them; the diamond ring is a bead and a short cross at the last
  point of the sun.
- The corona: a thin bright ring at the limb, long streamers along the sun's equator tapering to
  points, short brushes at its poles, pink prominences. Each block is the mean of four quarter
  blocks, so at this size the ring reads round (the take's ring was eight-sided), in six steps,
  dithered only in its faint outer reach.
- The sun's glare goes in totality: for each ring round the sun, the part of its mean light above
  the far sky's is taken off. The take darkened a ring round the sun as a flat disc (RADIANT's lit
  cloud round the sun showed as a brown disc); this takes only what is the sun's own. The rest of
  the scene goes dark as well since Dec 16 (below, the light goes).
- PAINTED paints its halo rings round the sun after all of this, from the sun's size, so they
  were left standing in totality as a dull red disc round the moon. While the moon is on the sun
  they are drawn round a sun shrunk by what is left of it (the square root of the part uncovered,
  and none in totality), so they thin as the sun goes and come back as it does.

## Near the sun

Jon, Dec 16, on round 3: "Everything is good, but the black outline around the moon before and after
it crosses is ... weird ? Is that right?" It was not. Turned to its night side six radii out, the moon's
disc went to about the sky's own colour, and ONE's dark outline round every moon (a block outside its
disc) was left as a black ring round nothing; within a few px of the sun the shader then painted the
disc darker than the sky round it. Stars, twinkles and the near dust's glints showed over it, so it
read as a hole.

A moon that close to the sun in the sky is a new moon: its night side toward you and a thin lit
crescent on the side facing the sun. Within `LOOK` (6) times the two radii of the sun's middle,
`local_eclipse.gdshader` draws that (`look_k`, eased in from 3 to 6 radii out):

- The disc is the other moons' night-side tone (`TONE`, 29, 33, 46 against their 31, 34, 47; a
  little lighter on the side toward the world, its light), not black and never darker than the sky's
  darkest. It goes down to round 3's silhouette only as it covers the sun (by 60% covered), where a
  black disc against the light is what you see.
- The crescent: lit by `LocalEclipse.crescent_light`, from behind the moon and toward the sun, 55
  degrees behind at first contact and 15 at six radii, so it narrows as it comes in, a sliver at first
  contact, and is gone once the moon is on the sun (90 degrees, straight from behind). Pale, a little of
  the sun's tint, and whiter where the sky just past it is bright (RADIANT's glow round the sun),
  where a pale grey crescent was lost in it.
- No ring: a block of its outline darker than the sky one block further out is that sky, on its way in,
  across the sun (outside the sun's disc) and on its way out. In totality the corona's own ring is there.
- Nothing shows over it: the stars and far points under it are covered by the disc itself, and the near
  dust (`LocalDust`, drawn in front of the whole sky) keeps out of its box (`moon_keep`), as it keeps out
  of your ship's.

Over the sun and in totality it is as round 3: Jon said everything else is good.

## The light goes

Jon, Dec 16, on the finished eclipse: "The sky should darken? Like in smooth steps. It's SOOO MUCH
better now though. Incredible." Round 2 did it in twelve small held steps; he then picked DARKER:
"Have the stars come out a bit more. The transitions from light to dark and dark to light should me
smoother.. not so stepped."

- How dark (`LocalEclipse.dark_of`): one smooth ramp from the share of the sun covered, `cover^1.6`,
  slow at first and quicker near totality, as the last sliver is most of what light is left; 1 in
  totality. The held steps read as steps at 2x, so they are gone. On the 20 s crossing it goes down
  over about 8 s, holds about 2 s and comes back over about 6.
- The world and its moons (`local_eclipse_dark.gdshader`, the sky's finished picture read back once,
  before the corona is drawn over it): each block's light goes down one rising curve
  (`LocalEclipse.body_light`, its numbers passed to the shader): up to 0.1 it keeps 0.6 of itself (the
  night side), past that only 0.2 more for each step up (the day side), so ONE's day side keeps a third
  of its light and RADIANT's less. Round 2 took the day side down by its own factor and left the night
  side, and past about half the day side fell below the night side and read as the light turned inside
  out; one rising curve for every block cannot do that, however dark. City lights (bright, warm, no
  more than two neighbours nearly as bright; an edge of the ground has three or more) keep theirs.
- The sky: its glow goes toward the void, to 0.4 (the nebula and the glow round the sun). A point of
  light, over all eight of its neighbours but one, is a star, and comes out: it is lifted over its
  neighbours by up to 1.1 times its lead, so the faint ones show. Beacons (coloured) and glints and
  satellites (bright) are left as they are. A faint dither block of the glow round the sun is a point
  too and lit up as a dotted halo, so only clear points away from the glare (past three sun radii) are
  lifted; the rest go with the sky. A checkered ring (the small station's) has bright diagonals, so it
  is not a point and goes dark with the sky; round 2 asked only the four side neighbours and kept it
  lit. The sun's own disc is left: it is the light. Totality's light leans a little cold.
- In front of the sky (`LocalEclipse.dim_view`): your ship's hull and your party's (their
  `self_modulate`, so the flames, hull lights and furnaces, drawn on their own layers, keep theirs),
  an event's subject and the near dust, to about 0.3, a little cold. A hit's white flash is left
  alone; at the end everything is set back to white once.
- It shows wherever the eclipse does: LOCAL, in ONE, RADIANT, PAINTED and SIMPLIFIED alike, and
  pulls back with the rest of the life toward the map's scale. None with reduced motion (no moon
  crosses).
