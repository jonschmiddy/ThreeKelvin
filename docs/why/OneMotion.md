The reasoning behind ONE's motion (`OneMotion`, `one_motion.gdshaderinc`, `one_map.gdshaderinc`); each heading is referenced from the code by a `Why:` line.

## Motion

Jon, Dec 14, on round 2's ideas for ONE: all four of the motion ones, built three takes each. His picks
(Dec 14) are ONE's motion now, with no switch; in every other style none of it runs (`u_one` false, the
map's `one_drift` and `one_nova` off):

- **drift** (the map's cloud, take 1): the whole cloud carried along its current (up to 70 px, to and
  fro over about four minutes, 2 px a second at most) and curled (a smooth field of offsets up to 6 px,
  turning), in whole blocks, in 2 held poses a second. Off with reduced motion.
- **coredisc** (the chart's black hole, `holeAt`, take 1): the disc's own streaks twice as fast as
  PAINTED's, and over them two broad bright arcs going round once in 12 s, a glint on each. Smoothed
  (`#smooth`).
- **knots** (the chart's pink knots, take 3): each on its own 8 to 16 s cycle, lighting the gas round it
  a band up as it nears its brightest. Smoothed (`#smooth`).
- **supernova** (the chart, and the map in a cloud, take 3): the light falling off with distance in
  whole bands up the gas's own ramp, its reach growing as it steps down from three bands to none at
  12 s, in half-second steps. It never paints the empty sky, so it is no halo. On the chart it replaces
  the light echo's ring (`u_echo`), and the star is drawn as a plus at most, never frame 2's four-point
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

The drift moves where the cloud is read, not the picture, so the band memory and the paint band the
moved cloud as they band the still one, and nothing past the bake's margin (48 blocks) is ever read:
the slide, the curl and B's own drift together stay under 46. The sun's light on it and the stars stay
where they were (its weather goes with it). The clear sky's far clouds (`field_deep`) have no clock and
stay still.

## Map supernova

The map's distant supernova (`SystemView._Nova`) is drawn under the gas, so in a cloud it mostly
cannot be seen. Its light is drawn in the painted cloud's own pass (`paint_cloud`, beside the weather's
light), so the band memory bands it as it bands the rest: B's puffs (emission, reflection, dark) whole
steps up their own ramp; a shell or a remnant's strands, which keep their own drawing, light in
proportion to the gas there, so the bright gas brightens most and the empty sky not at all. The star
keeps its plus but loses its spikes and its tinted glow patch. The light outlasts the star (`_Nova`
lets its event go at 6.8 s), so `OneMotion` keeps the last one for 20 s.
