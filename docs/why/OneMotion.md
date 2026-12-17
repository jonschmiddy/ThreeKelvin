The reasoning behind ONE's motion (`OneMotion`, `one_motion.gdshaderinc`, `one_map.gdshaderinc`); each heading is referenced from the code by a `Why:` line.

## Motion

Jon, Dec 14, on round 2's ideas for ONE: all four of the motion ones, built three takes each. His picks
(Dec 14) are ONE's motion now, with no switch; in every other style none of it runs (`u_one` false, the
map's `one_drift` and `one_nova` off):

- **drift** (the map's cloud): round 4's, below (`#map-drift`). Off with reduced motion.
- **coredisc** (the chart's black hole, `holeAt`, take 1): the disc's own streaks twice as fast as
  PAINTED's, and over them two broad bright arcs going round once in 12 s, a glint on each. Smoothed
  (`#smooth`).
- **knots** (the chart's pink knots, take 3): each on its own 8 to 16 s cycle, lighting the gas round it
  a band up as it nears its brightest. Smoothed (`#smooth`).
- **supernova** (the chart, and the map in a cloud): round 4's ring, below (`#map-supernova`,
  `#chart-supernova`). It never paints the empty sky, so it is no halo. On the chart it replaces the
  old light echo's ring (`u_echo`), and the star is drawn as a plus at most, never frame 2's four-point
  star.

What the motion keeps to, from what Jon kept and cut before: light only where there is gas; the clean
stars (no rays, no halo); the twinkling crosses and the light running out from the core stay cut.

## Smooth

Jon, Dec 14, on picks 9 and 10: the disc and the knots, "but smoother". Round 2 held both in poses:
the disc's streaks on a clock of 4 poses a second and its arcs on the same steps, the knots in three
poses a full band apart. At the chart's scale a pose change moved whole arcs and whole knots at once,
so they jumped (the disc changed about 9,000 pixels of the 960 x 540 picture every 7 or 8 frames and
little between; a knot went from big to a small diamond to a dot in single steps).

Both now read the frame's own clock, a pose a frame, and are still drawn as the chart draws everything:
in whole blocks and whole bands of their ramps, with no blur and nothing between pixels. So an arc or
a streak moves a fraction of a block a frame and the blocks it crosses change one at a time, and a
knot's size and light pass through every block and band between its dimmest and brightest (its step
`ONE_KNOT_STEP`: a quarter band and a quarter of its size at the top). The lit gas round a knot grows
out from it as it brightens (to 2.2 knot radii, its inner 1.6 a little brighter) and draws back, in
place of switching on whole. The arcs are where take 1's were at the same moment.

The cost of smooth in pixel art is that more pixels change each frame, a few at a time (the disc's
crop about 3,000 to 4,500 a frame against PAINTED's 2,000); the held poses changed few, in jumps.

## Map drift

Round 2's drift (take 1) carried the whole cloud along its current in whole blocks, two held poses a
second. Jon, Dec 14, on round 3's films: it "could be smoother and swirlier? The gasses are moving as a
single unit right now." Round 4 found why: every block of the cloud moved on the same frame twice a
second (50,000 to 70,000 of the 960 x 540 picture's pixels) and nothing between, and B's own block
drift (`blk_drift`) stepped a whole layer a block at once every few seconds. Of three takes (eddies,
depth layers, swirls) he picked the layers, then: "Maybe a combo of 2 and three? Make the animation
smoother."

What ships, ONE only, on the frame's own clock (`one_drift`, a pose a frame):

- **the layers** (take 2, `oneLayer`): the far gas, the body and the veil (`flowed`'s three speeds)
  each slide their own way and speed, the far one slow, the veil fastest, so gas slides past gas, with
  a slow ripple in each so no layer moves as one sheet;
- **the swirls** (take 3, `oneSwirls`), under all three layers: the gas turning slowly round the
  sun's place and the two thickest places in view (found once in the bake, `SkyBake.field_img0`),
  the inner gas faster, winding into a spiral and back over 150 s. They are found a few frames after
  the map opens (the bake is read back from the GPU), so each starts unwound at that moment (its
  phase), in place of appearing already turned, a jump of up to 44 px;
- **smooth**: neither is rounded to whole blocks any more. The bake is read with its own linear
  filter, so each block's gas changes a little every frame and the band memory and paint flip blocks
  one at a time where the gas crosses a band, never a sheet at once. B's own block drift is off under
  it (`blk_drift`, `one_drift.y`).

The drift moves where the cloud is read, not the picture, so the band memory and the paint band the
moved cloud as they band the still one, and nothing past the bake's margin (48 blocks, 96 px) is ever
read: a swirl carries the gas 44 px at most and a layer's slide 40 (`ONE_SWIRL_MOST`,
`ONE_SLIDE_MOST`, `OneMotion.SWIRL_MOST` and `SLIDE_MOST`; `OneMapTest` holds the two to each other and
to the margin). The sun's light on it and the stars stay where they were (its weather goes with it).
The clear sky's clouds drift the same way (`#map-clouds`).

## Map clouds

Jon on round 2's map (Dec 17): "Why are the nebula holding still?" In a clear sky (seed 4242's system 1,
and most systems) the map's clouds are the field's far clouds (`field_deep`'s `clouds`), drawn fresh each
frame with no clock in them; the drift above moved only the cloud a system sits inside (`sky_nebula`).
Three new motions went to him in round 3; he took none: "Wait, didn't we do a whole thing where we worked
on how the gas moves in the ONE render workup?" So the three are gone, and the clear sky's clouds take
that drift, his Dec 14 pick (`#map-drift`), with no new motion: the same code (`one_drift.gdshaderinc`,
which both shaders include), the same clock from the map's opening, the same speeds, reach and ripple.

The one difference is how the layers fall. The cloud a system sits in is one baked picture read three
times, as far gas, body and veil, and each read slides at its own speed. The field's clouds are not baked:
each is drawn on its own at its own depth (`fz_depth`), so each cloud is one layer, its speed set by how
near it is, from the far gas's (0.35) for the farthest to the veil's (1.1) for the nearest; with depth off
every cloud is the body (0.65). So near clouds slide past far ones, as the layers do. The swirls turn
round the sun's place and the two most coloured places of the field's picture in view (read back once,
2 s after the map opens, `OneMotion.field_clouds`; the cloud's own drift finds its two thickest places in
its bake), at the same period and reach, each unwound at the moment it is found. Both are worked
in game px on the screen (`oneK` turns them into the clouds' own units), so they are the same size on the
screen as the cloud's.

Measured on the films (seed 4242, system 1, a 300 x 300 px box of the cloud on the right, 5,625 blocks):
round 3 changed a median 2 blocks a frame, none on 105 of 240 frames, 2.5% of the box different after
8 s; now a median 177 a frame, on every frame, 67% different after 8 s (a system inside a cloud, 172:
193 a frame, 90%). The drift goes still again when the map is put away (`field_clouds_off`), so LOCAL,
the chart, the title and every zoom between draw the clouds as before; with reduced motion they stay
still, as the cloud's drift does.

## Less drift

Jon, Dec 17, on round 4's cloud close-up: "This is good, but let's have the clear-sky AND the nebula drift
like half to a 1/3 as much. Keep the smoothness." Both skies use the one drift (`one_drift.gdshaderinc`),
so one number scales both: `one_drift_k` multiplies the swirls' and the slides' offsets, so the reach and
the speed go down together, and the clock is not touched, so the gas still moves a little on every frame,
with no held pose. Nothing in the drift is rounded (the bake is read with its own filter, the field's
clouds are worked out per block from the moved point), so a third as much is a third as fast and as
smooth. Of two takes side by side, half and a third, he picked "Drift = a third" (`OneMotion.DRIFT_K`):
on seed 4242's system 1 a box of the clear sky's cloud changes about 92 of its 5,625 blocks a frame (round
4's, 177), and system 172's cloud 39, with no frame unchanged.

## Map supernova

The map's distant supernova (`SystemView._Nova`) is drawn under the gas, so in a cloud it mostly
cannot be seen. Its light is drawn in the painted cloud's own pass (`paint_cloud`, beside the weather's
light), so the band memory bands it as it bands the rest: B's puffs (emission, reflection, dark) whole
steps up their own ramp; a shell or a remnant's strands, which keep their own drawing, light in
proportion to the gas there, so the bright gas brightens most and the empty sky not at all. The star
keeps its plus but loses its spikes and its tinted glow patch. The light outlasts the star (`_Nova`
lets its event go at 6.8 s), so `OneMotion` keeps the last one for 20 s.

Round 4: Jon, Dec 14, on round 3's films, the map's "I don't know what is happening here. The gas
ripping is weird". Of three takes (today's bands smoothed, one wash, a ring) he picked the ring (take
3), on the map and the chart; on the chart's earlier "It could be brighter and more smooth". What ships
(`oneNovaStep`): a ring of light running out through the gas from where the star went, a light echo,
out at 26 px a second and about 30 px wide, five steps up at first, two by 12 s, gone by 13; lit only
where the ring is. Its centre is the star's own point carried by the swirls as the cloud is, so the
ring stays round the star on the screen while the gas turns (first built from the un-swirled point, it
sat up to 44 px off). It is read on the frame's clock and in fractions of a step (round 2's light came in
whole steps and half-second poses, so its bands jumped), so the band memory cuts it along the gas's own
shading and its edge runs out a block at a time. Brighter than the take Jon saw (5.4 steps at first
against 4).

## Chart supernova

The chart's (`oneSnLight`, `ChartSky.supernova_at`'s star and age): the same ring as the map's, in the
plane's units (out at 0.01 of the plane a second, 0.012 wide and widening), five bands up the gas's own
ramp at first, two by 12 s, gone by 13, never over the sky. Read in fractions of a band on the frame's
own clock, so the chart's ramp cuts it along the gas's shading and it moves a block at a time. Jon, on
round 3's chart film: "It could be brighter and more smooth"; the take he picked was 4.6 bands at
first, rounded to whole bands.
