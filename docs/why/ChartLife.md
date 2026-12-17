The reasoning behind ONE's chart life (`ChartLife`, `chart_life.gdshaderinc`); each heading is referenced from the code by a `Why:` line.

## Chart life

Jon, Dec 14, on the ideas page of things that could make ONE's chart more alive (wow 5): he kept two,
10 (new stars light up in the pink knots) and 11 (the chart's pulsar marks turn). Three takes of each
went to him on a pick page the same day, and he picked one of each: for star birth "Do Take 3. :)",
the bubble; for the pulsars take 2, the beams that lean toward you. Those two are now ONE's chart,
with no switch; the other takes and the harness's `chartlife=` switch are gone.

They draw in ONE only (`style=one`) and never under reduced motion (`ChartLife.on`). In any other
style the place pass's `u_life` stays zero and the pulsars keep `ChartGlyphs`' mark, so PAINTED,
SIMPLIFIED and RADIANT draw the chart exactly as before. The same day Jon asked for "smoother" on the
disc, the knots and the gas, so both move a little every frame and never jump between held poses.

Star birth, the bubble (`chart_life.gdshaderinc`, the place pass, after everything else in `scene`):
each pink knot (the knot loop's own rule, its cells looked up again two round so a birth beside a knot
is found) has its own births, on a clock of 15 s slots, each a hash of the knot and the slot. A new
star lights white in the knot and settles to a small blue star for about half a minute; its light
pushes a ring of bright pink gas out through the knot and the arm round it, lying in the disc's plane
(so it turns with the galaxy and is squashed with it), the gas inside a band darker. The ring slows,
steps down a band at 6 s and another at 12, and is gone into the gas by 16 s; the inside fills back in
at 14 s. The ring only lights gas, never the empty sky.

Pulsars, a beam that sweeps past you (`ChartLife.Marks`, a layer over the chart's marks that draws
only the pulsars, every frame: the chart's marks are drawn only when something moves): the mark's two
beams swing round a cone whose axis leans 0.75 rad toward you, as far as the beams lean from it, so
once a turn a beam points straight at you. A beam shortens as it comes round to face you, and the
star flashes white as it does: the plus goes white, then its four corners light. Each pulsar turns at
its own speed (a turn in 2.6 to 4 s) from its own angle.

How often: each pink knot has a birth about every 43 s at a gas of 1 (`BIRTH_RATE`, 1.4 a minute).
The takes were tried at 4 a minute, about one every 15 s, and the bubble ran at 0.35 of that since it
is bigger and lasts longer than the first take's flash; 1.4 is that rate, as Jon saw it on the page.

What was tried and dropped (Dec 14, the takes Jon did not pick): for births, a white plus that drew
back to a lasting blue star, and a knot that swelled into a small cluster of three or four blue stars;
for pulsars, a lighthouse (the beams turning flat round the mark), and beams reaching out through the
remnant and lighting its gas. On a busy arm take 1 left two or three old stars in every knot, which
washed the small knots' pink out to pale blue.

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
their own loop (`scene`'s "A BALL'S STAR BIRTH", in the ball's own frame), which the bubble does not
reach. The spirals' knot loop is the one it follows. Bringing it to the ball is a change of its own,
left for a later pass.
