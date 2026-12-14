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

## Round 4

Jon, Dec 14, on round 3's films: the drift "could be smoother and swirlier? The gasses are moving as a
single unit right now"; the map's supernova "I don't know what is happening here. The gas ripping is
weird"; the chart's "could be brighter and more smooth". Three takes of each, behind a harness's
`onemove=drift:N,nova:N,shadow:N` (`OneMotion.move`, N 1 to 3, ONE only; the shadows are
`OneShadow.md#round-4`). With no switch ONE draws as before.

What made the gas move as one, found first (seed 4242, system 170, frames 1/30 s apart):

- The drift's poses: two a second, every block of the cloud moved on the same frame (50,000 to 70,000
  of the 960 x 540 picture's pixels), and nothing between.
- B's own block drift (`blk_drift`): each of the cloud's layers slides to and fro a whole block at a
  time on the gas's own clock, so every few seconds one whole layer stepped a block on one frame.
- The supernova's light in half-second steps, on its own clock, so with the drift something jumped
  about every quarter second.
- The weather: round 3's films ran the map's weather on its own dice and the real clock, so an event
  could light or change the gas in one film and not another. The round 4 films turn it off.

Under any drift take the clock is the frame's own (a pose a frame) and B's own block drift is off; a
take moves the cloud in whole blocks, and each block steps when its own offset crosses a block, so the
steps spread across the cloud. `drift:0` holds the cloud still (today's pose at one clock, B's drift
off), to film the light alone.

- **drift 1, eddies**: a stream function's curl at two scales (50 and 24 px), each wandering round its
  own loop, so each patch turns on its own and none bunches or thins, over a slower slide along the
  current (48 px to and fro).
- **drift 2, depth layers**: each layer of the cloud slides on its own (B's far, mid and near sheets; a
  shell's far gas, body and veil): the far ones slow and one way, the near faster and another, so gas
  slides past gas; a slow ripple in each keeps a layer from stepping all at once. In a remnant the
  strands are one layer, so less of it shows than in a cloud of sheets.
- **drift 3, swirls**: the gas turning round the sun's place and the two thickest places in view
  (`SkyBake.field_img0`), the inner gas faster, winding into a spiral and back over minutes.

Each stays inside the bake's margin: its offset and B's (off under the takes) under 46 blocks.

- **nova 1**: today's bands, on the frame's clock, a band brighter at the top and reaching further.
- **nova 2, one wash**: all the gas near it brightens together and fades by 12 s; the light is a fraction
  of a step, so the band memory (the map) or the ramp (the chart) cuts it along the gas's own shading
  and its edge follows the gas, not a circle.
- **nova 3, a ring**: a ring of light running out through the gas (a light echo), lit only where the ring
  is, dimming as it goes.

On the chart every take is brighter than today's (a band more at its height).
