The reasoning behind ONE's chart life (`ChartLife`, `chart_life.gdshaderinc`); each heading is referenced from the code by a `Why:` line.

## Chart life

Jon, Dec 14, on the ideas page of things that could make ONE's chart more alive (wow 5): he kept two,
10 (new stars light up in the pink knots: a white flash, then a small blue star) and 11 (the chart's
pulsar marks turn, their two beams sweeping round). Only galaxies that still make stars get 10; an
anemic one that makes none does not. He left no notes on them; the same day he asked for "smoother"
on the disc, the knots and the gas, so every take moves a little every frame and never jumps between
held poses.

They are takes for him to pick from, behind a harness's `chartlife=birth:N,pulsar:N` (N 1 to 3), in
ONE only (`style=one`) and never under reduced motion. Without the switch, or in any other style, the
chart is drawn exactly as one-picks draws it: the place pass's `u_life` and `u_life_np` stay zero and
the pulsars keep `ChartGlyphs`' mark.

Star birth (`chart_life.gdshaderinc`, the place pass, after everything else in `scene`): each pink
knot (the knot loop's own rule, its cells looked up again two round so a birth beside a knot is
found) has its own births, on a clock of slots, each a hash of the knot and the slot. Each new star
stands in the disc's plane, so it turns with the galaxy and is squashed with it.

1. a flash and a lasting blue star: a white plus that draws back to its middle, the knot's gas lit
   a band round it for the moment, then a small blue star for about half a minute;
2. a knot kindling into a cluster: the knot swells and brightens over four seconds, three or four
   blue stars light in it one after another, then it settles a little, still bigger and brighter
   than it was, the new stars in its pink, and goes back to the knot it was as they fade (a first
   try used the pink up after the burst, a band or two dimmer: on the pale arm a dim knot read as
   no knot at all, and its blue stars as nothing);
3. a bubble: a new star in the knot whose light pushes a ring of bright pink gas out through the knot
   and the arm round it, the gas inside a band darker, the ring slowing and fading.

Pulsars (`ChartLife.Marks`, a layer over the chart's marks that draws only the pulsars, every frame:
the chart's marks are drawn only when something moves):

1. lighthouse: the mark's two beams turn round its middle, each pulsar at its own speed (a turn in
   2.6 to 4 s);
2. a beam that sweeps past you: the beams swing round a cone leaning toward you, shortening as one
   comes round to face you, and the star flashes white as it does;
3. beams in the gas: the beams reach out through the remnant round the pulsar and light its gas two
   bands as they cross it (never the empty sky), a band of wake behind; the mark keeps their near
   part. They leave the mark itself (where the marks' layer drew it last frame), so only a pulsar the
   chart shows has them, and they reach just past its remnant as the chart draws it.

How often: each pink knot has a birth about every 15 s at a gas of 1 (`BIRTH_RATE`, 4 a minute; at
1.5 a minute a twelve-second view of an arm showed four or five in all), take 2 at 0.3 of that and
take 3 at 0.35, since theirs are bigger and last longer.

## Which galaxies

A galaxy makes new stars when it still has gas. GalaxyGen's `gas` is the one number for it: the
clouds (`NebulaField`, "a galaxy that stopped forming stars gets no clouds") and the knots
(`ChartSky._make_knots`) are rolled from it, and the kinds' own blurbs agree. At 0.5 and over:
the grand-design, barred, multi-arm and flocculent spirals, the Magellanic irregular, the irregular,
the interacting pair, the starburst spiral and the blue compact dwarf. Under it, none: the anemic
spiral ("lost its gas and makes no new stars", 0.22), the two lenticulars, the three ellipticals, the
merger remnant (0.30) and the dwarf spheroidal. A starburst (1.9) has births about twice as often as a
grand-design (1.0).

The blue compact dwarf passes the test but gets none yet: it is a ball, and a ball's knots are drawn by
their own loop (`scene`'s "A BALL'S STAR BIRTH", in the ball's own frame), which the takes do not
reach. The spirals' knot loop is the one they follow. If Jon picks a take it goes into the ball's loop too.
