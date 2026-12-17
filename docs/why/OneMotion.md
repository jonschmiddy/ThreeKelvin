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
The clear sky's far clouds (`field_deep`) have no clock and stay still.

## Map clouds

Jon on round 2's map (Dec 17): "Why are the nebula holding still?" They have never had motion. In a clear
sky (seed 4242's system 1, and most systems) the map's clouds are the field's far clouds (`field_deep`'s
`clouds`), drawn fresh each frame from the run's seed and the system's place with no clock in them. The
drift above (`#map-drift`) only moves the cloud a system sits inside (`sky_nebula`). Measured on the films,
a box of the cloud changed on 2 frames of 91 in round 1's, and in round 2's (on the frame's clock) a
300 x 300 px box ended 8 s with 5% of its blocks changed, all of it the turning pair of suns' light on it.

Three ideas for him to pick one of, each a switch (`OneMotion.cloud_move`, the harnesses' `nebmove=a|b|c`;
0, still, until he picks), each on the frame's own clock from the map's opening and drawn in the clouds'
own blocks and four steps, nothing blurred:

- **A, the clouds drift** (`oneDriftCloud`): each cloud slides along the galaxy's current at 1.2 px a
  second, the near ones faster than the far ones, and turns back slowly after about 70 px.
- **B, the gas boils** (`oneBoilEdge`, `oneBoilFold`): nothing goes anywhere; the noise that ragged its
  edges turns over slowly, so the edges roll in and out, and its folds' warp is read round a slow loop
  (6 minutes), so they curl and uncurl in place.
- **C, a current in the gas** (`oneAlong`): the cloud stays; knots of brighter gas run along its own
  lines (the contours of its big shapes) at about 4 px a second, read twice half a cycle apart and
  crossfaded so they never stretch. At 1.5 px a second the knots hardly crossed a step of the cloud's
  four in 10 s (3.5% of a box's blocks changed, as still); at 4, 14%. Every kind but the young stars'
  haze.

A and B start from the still cloud as the map opens (C's knots are there from the start); each goes
still again when the map is put away (`field_clouds_off`), so LOCAL, the chart and every zoom between
draw the clouds as before. On the films each changes about 32 of a 300 x 300 px box's 5,625 blocks a
frame, on every frame: B first changed 69 a frame and reshaped the cloud in 10 s, so it was slowed
(its noise's rate 0.014 to 0.004, its loop's reach 0.6 to 0.25).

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
