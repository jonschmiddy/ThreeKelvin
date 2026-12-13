# ShipRoomOrvaken: Orvaken's Hook line

Orvaken's ship-select room (Jon, Dec 1, the hangar mock: artifact UFYW9E4C4sWWfyBjvawSVw, with its build
sheet, `build_sheet.md`, in the mock's folder in tk-scratch). Hall 403 with its painted floor, grimed as a
filthy shop; the Hook line of six hung rejects stripped one part a stop onto belt 532; the cutters on lift
612; three welders on the yard's scissor lifts; the shipyard's drones; the floor crew on job loops. Lit by
the hall's own wall lamps, its four roof lamps, a work lamp over the cut and the torches.

## The line

Everything moves on the mock's 30 fps frame clock: `F = round(t × 30)` (JavaScript's rounding:
halves up), and the room's `t` is GameClock time, so films run true. The rules are the mock's own,
ported line for line from `brief.js` (`lineState`, the lift's aim, the belt, the floor crew) and
`strip.js` (`stripState`, `stopPart`, `fallSim`):

- Six hooks 228 px apart. The mock's cycle was 17 s; the game's is 12 s (Jon, Dec 3, 3B), every beat scaled by
  12/17 (`ShipRoomOrvakenLine.K`): the line moves one pitch in 3.5 s (smoothstep), then stands; the hulls swing
  (their periods times K, damped 0.54 a second) and are at rest by 4.75 s into the stand; the torch lights at
  4.94 and the part comes free at 5.86. The cutters still hold raised at their last cut and glide once, 0.5 s
  into the step, in 4 s (`GO`, `GLIDE`).
- Hook i stops at the cut spot (x 732) in the cycles k ≡ (3 − i) mod 6. The torch runs 4.94-5.86 s into
  the stand; the part comes free at its end. Each stop takes the next part; the last
  stop of a round is bare, and a hook that has wrapped shows its hull whole again.
- A part falls, rebounds at most 2 px once, tips onto a stable side, then locks to the belt and moves
  exactly 1 px a frame (the belt runs 30 px/s).

The hull stages, the parts at 24 angles (15° apart, rotated nearest-neighbour, so Godot never rotates
pixel art), the heat glow over each cut and every part's fall were baked by running the mock's own page
code in Chrome (`tools/dev/orvaken_hangar/bake.py`). The game plays the baked fall back frame by frame,
so a part lands where it landed in the mock, every time; `ShipRoomOrvakenTest` holds it to the mock's
rules. Rebake after the mock changes; the bake follows whatever the mock's page draws now.

## Light

The mock lights the room with a CPU light map at half resolution (480 × 270): an ambient 0.40, the
roof lamps, the fills, the eight wall lamps, the work lamp (with shadows from the hulls and posts) and
additive haze, stepped 0.2 a step (haze 18) with a 2 × 2 ordered dither. The steady part is baked off
the mock's own buffers (the scene run at frame 60, crew off) into `light_hi/lo.png` (L × 10000 as 16
bits) and `haze_hi/lo.png` (haze × 100). The shader adds the moving lights before it steps (the torch,
the cooling cut edges, the lamp tech's hand lamp, a launch's plume), so a band edge sits where the mock's
did.

The tired lamp (x 79) dips on whole frames every 601, about 20 s (Jon, Dec 3, 7B; the mock's was every 201):
0.45, 0.45, 0.8, then 0.6 on the sixth. The mock
scales its light before stepping; the game multiplies the stepped light by its share instead (`lamp0.png`,
baked from the mock at a dipped frame), so the band edges never creep (light-a-painted-scene).

`lamp_k` (a launch's stutter) scales the light, never the glass.

## Drama

Jon, Dec 3: "The lighting isn't as good as the previous two rooms (Korvan and Solari)... what happened to the
dramatic lighting and shadows?" The baked map lit Orvaken evenly: an ambient 0.40 everywhere, the lamps adding
little over it, and the hulls taking the same map as the wall, so they sat at 0.4-0.6 with nothing graded down
them. The three rooms' light and shadow, at the same frame (switched off and diffed where the room has a switch):

| | Graevor | Pyrath | Orvaken before | Orvaken now |
|---|---|---|---|---|
| Light on the wall | stepped tube cones (light0-6), beacons, haze cones | the furnaces' fire, breathing | baked map: wall lamps, roof lamps weak over 0.40 ambient | the same, plus the roof lamps' stepped cones |
| Light on the hulls | its berth's band (light7), graded down the hull (off: bellies 52 brighter), moving lights (off: 37 darker) | the furnace wall's key, hull lights, floor bounce, rim where it faces a light, brass catching fire | the room's map, even | the cones, whole where a hull stands in one, a halo between |
| Pools on the floor | under the work lamps, the welder's pool | big warm fields (fields.png) | the welders' small pools | the cones' footprints, the welders' pools |
| Shadows | crane load on the hulls (332 px, 14 darker: not the drama), posts side-lit | dark between the fields | the hook line on the wall, the welders' hull shadows on the floor | the same, plus every hull and post cutting the cones: shadows on the floor and wall (43,000 px, 15 darker) |
| Darkness between | dark blue floor and wall between the cones | dark between the fields | none: 0.40 everywhere | the ambient 0.28 lower (`AMB_CUT`) |
| Contrast over the hull band (p90 - p10) | 113 | 77 | 49 | 117 |

What Orvaken gained (`ship_room_orvaken.gdshader` `cones`, `ShipRoomOrvaken.CONE_*`): each of the four roof lamps
throws a stepped cone from its shade (0.34 px wide per row down each side, strength 2.8, gone by 420 px) with a soft
halo out to 2.6 widths at 0.28, so the light hull, between two lamps, still takes some. Jon, Dec 3 (1B): "bring it
up to Korvan's drama": the cones went from 1.3 to 2.8 and the ambient cut from 0.20 to 0.28, so the contrast went
from 76 to 117 (Graevor 113) while the room's mean rose (31.6 to 38.4): brighter cones, darker gaps, not a darker
room. The light hull sits at 69 on average, the heavy at 64, the medium at 62. On the hall the hulls
and posts block each cone along its ray (five points), so they throw their shadows on the floor and the wall;
what stands in a cone (hulls, crew, parts) takes it whole. The baked ambient drops by 0.28, so the gaps go dark, fading out over rows 400-470 so the near floor keeps the
baked ambient and its tiles read down to the frame's bottom;
the torch reaches 210 px at 1.9 (it was 170 at 1.6). Orvaken's own look stays: rust and bronze, the hook line,
the sparks. Graevor's ship-darkening that 65359746 turned off was only its crane load's column on its own hulls
(332 px); it never touched Orvaken, and its drama is the berth light graded down each hull, which the cones now
give Orvaken in their own way.

Jon, Dec 3: "It's weird that the korvan/solari ships are evenly lit all over, but the probate's ships are unevenly
lit and all three are white with light at some parts." The cones stamped hot patches on the hulls. Now the hulls
have their own mode (`ship_room_orvaken.gdshader` mode 2, `ShipRoomOrvaken.HULL_*`), as Graevor's hulls do: an even
warm key over each whole hull, graded down to the belly (45 % darker by its bottom rows, a smoothstep from 30 % of
its height, read off each hull's own rows), in steps of 0.1, the cones only 12 % on a hull and the moving lights
(torch, welders) half; the key at 1.35, up to 1.3 so the paint is lifted as Graevor's hulls are, and rolled off
above 0.82 as Graevor's pale plate is, so nothing goes white. Measured inside each hull's box at the same frame:
spread (p90 - p10) 151-194 (Graevor 135-188, Pyrath 145-201), mean 63-81 (Graevor 64-85), near-white under 0.1 %
(it was 7.7 % on the heavy), the room's contrast 107 (Graevor 113). The cones still light the wall, the
floor, the posts and the crew, and the hulls still throw their shadows on the floor and the wall.

Jon, Dec 3: "make sure that the lights on the probate lighting the ships actually have a lamp or something
physical... the lights currently come from nothing." Every light now starts on a lamp you can see, hung in the
banners' gaps so none covers a banner, a hull or anything clickable (`ShipRoomOrvakenLife.CAGED`, `FLOODS`):

Jon, Dec 3 (then): reuse the Old hangar's hanging lamps, one kind of lamp throughout, every light on a cord from
the ceiling. `tools/dev/orvaken_hangar/pendants.py` cuts the Old hangar's two dome pendants out of its albedo (each
row grown from the lamp's centre to the dark gap at the wall, the cord kept whole, the light painted on its wall
left out) with their glowing rims (its emissive; the small one's rim is painted in the albedo):

- The big dome pendant (`orvaken/pendant.png`, 45 x 29) at x 62, 318 and 540: three of the cones start on its rim
  (row 52), and the hook line's shadows on the wall are thrown from them.
- The work lamp over the cut (x 764), the room's own art, is the fourth cone's source.
- The small dome pendant (`orvaken/flood.png`, 23 x 29) at x 206, 428, 652 and 903: the hulls' even key light comes
  from these and the big pendants, from above. Jon ("yes a beam is good"): each throws a faint beam from its rim
  (row 47; `ShipRoomOrvaken.BEAM_*`, 0.22 px wide per row, strength 0.5 against the cones' 2.8, no halo), fading
  out at the top of the ship below it, on the wall, posts and crew only, never on a hull.

Jon, Dec 3: "Why is the beam of light SO SMALL compared to the lamp?" A cone started at a point, so under the 45 px
pendant it was a sliver for its first 60 rows. Each cone and beam is now a trapezoid as wide as its lamp where
the light leaves it (`cone_r`, `ShipRoomOrvaken.ROOF_RIM` and `BEAM_RIM`: the big rim ±16, the work lamp's face
±6, the small rim ±9), spreading at the same rate below; the hulls' share of the cones keeps the point, so their
approved key is unchanged (58 of 47,104 hull pixels moved, all where the welders stand in front).

Each picture's bottom-centre pixel is its rim's bottom centre (`ShipRoomOrvakenLife._lamp`), its top row (the cord
alone) is stretched up to the frame's top so the cord runs to the ceiling in its own colour and width, it is drawn
in the lit layer so the room lights it, and its rim (`*_glow.png`) is added over it so the rim stays bright. The
code-drawn caged lamps and floods are gone, and so are the four amber marks on the truss that lit nothing.

All of it is warm (tungsten: the bulbs and lenses `LAMP_GLOW`, the cones and the key `ROOF_LAMP` and `HULL_KEY`).

## Solid things

Jon, Dec 1: falling and riding parts are solid; no light behind them shows through. The rule (build
sheet §9): additive light (haze, the work lamp's beam) and the wall lamps' glass belong to the wall,
added only to the hall's own pixels. So the room picture takes them, and every layer over it (wrecks,
parts, the belt, the lift, crew, posts and hulls) is only lit by the stepped map. The torch's glow is
front haze, added everywhere. In the mock the glass was a full-frame overlay; here a wreck or part in
front of a lamp hides its glass, as it hides its haze.

## Crew

Jon, Dec 1: the floor crew and the cutters are the Graevor and Pyrath rooms' own people, as drawn there,
with no recolour, each on a loop of real jobs (`ShipRoomOrvakenCrew`). Jon, Dec 2 (the review film): "what are
these goobers doing... Just give them real jobs instead of having them walk around." Jon, Dec 3 (6A): the
signaller and the sorter are cut, with their baton, their pallet and their sounds. Who is on the floor now:

- The carrier (`look_loader`, with a headlamp) pushes his scrap tub (27 px, rusted steel with a lit rim, five
  offcuts over the rim) in off the left edge, along the front of the deck at row 386 and off the right edge, then
  comes round again: 34.7 s on the frame in a 48 s loop (four line cycles), from room time 0 (`cart_at`). Jon, Dec
  5, on a still of him coming down the right side: "can we have the cart guy just go from left to right across the
  bottom? moving from the top of the screen to the bottom is kinda awkward." Before that (Dec 3, 6A) he loaded the
  part reaching the belt's end into his tub, pushed it down the right side, along the front (right to left) and up
  to the junk heap by the left wall, tipped it and wheeled it back empty; the parts now ride on off the belt's end.
  Row 386 is the front leg he already walked: in front of every post's feet and the rest of the crew, under the
  "SELECT A SHIP" line, so nothing he passes is behind him on the screen and nothing clickable moves. Jon, Dec 3: he
  "swings his arms while he pushes the cart with his body", then "doesn't move his upper body when he pushes the
  cart... he's floating along". While he pushes, his body is `carrier_push` (`ShipRoomOrvakenLife.push_strip`):
  each walk frame's legs under a standing frame's upper body, its hanging forearm painted out and drawn reaching
  forward, both hands on the tub's handle (which rises straight from the tub to them); the body leaned a pixel into
  the push and riding the stride, down on the contact frames and up on the passing ones (`PUSH_BOB`), the elbow
  bending a pixel on the passing frames (`PUSH_ELBOW`). Off the frame he is not drawn, lit or counted as a walker.
  ShipRoomOrvakenTest follows him frame by frame.
- The lamp tech (`look_rigger`) holds his beam on the light hull's belly gun 14 s at a time and logs at the post
  screen for 2.5 s: the beam is lit on 57 % of frames (`ShipRoomOrvakenTest` prints it).
- The two cutters ride lift 612; three welders (`life_welder_strip`, Graevor's grinder tech) work the bellies from
  the yard's scissor lifts in bursts, never all three at once.

Everyone has a contact shadow and the near walkers Pyrath's flattened walker shadow; they are drawn nearest last
by the feet. Nobody stands behind a hull or a post on its pixels or in front of the cut, and nothing a player can
click moves.

## Floor

Jon, Dec 2, floor A: the floor carries nothing loose, as Graevor's and Pyrath's floors (clean painted plate;
the only things on them are in use: crates on trucks and stacks, carried plates). The mock's props layer
(bucket, jug, wheel, wrench, pipe, lantern) and the two other options (cut parts at rest by the posts; one
heap where the carrier tips) were shown side by side and dropped. The floor's grime is in the hall itself.

Jon, Dec 3: "The floors should continue all the way down." Every room's floor fades into the band colour from
row 372 (`YardFront.fall_texture`), fully at the frame's bottom. Graevor's and Pyrath's floors are lit near the
stands, so theirs reads as a floor falling off into the dark (Graevor 73 to 14 in mean brightness, row 360 to the
bottom). Orvaken's was as dark as the band already at row 360 (19 to 13), and Orvaken used the default blue-black
band, so its tiles seemed to stop in a flat band. Now the floor takes the roof lamps' light (see Drama) and fades
only 20 % into a warm black (`ShipRoomOrvaken.fall_top`, `band_colour`), so its tiles and seams reach the bottom.

Jon, Dec 3 (2B): "The floor near the bottom is at the wrong angle compared to the rest of the floor." The mock's
hall painted the floor in perspective down to its seam at row 406 and filled the rows under it with a copy of rows
309-406: the copied slanted seams restarted at their own positions and slants (a kink at row 406, and a join at
x 480), and the horizontal seams kept their 45-52 px spacing instead of widening (the painted ones widen about
15 % a row: 262, 309, 354, 406). `tools/dev/orvaken_hangar/floor_extend.py` rebuilds rows 407-539 from the last
painted tile row: every painted seam carried straight on along its own line (one more past each edge), new
horizontal seams at 466 and 535, each new tile the painted tile above stretched between its own seams, the brick
pile at the left not carried down. Graevor's floor is painted flat-on to the bottom, so it never needed this.

## Swappable

The atmosphere ("atmos") is still Jon's to pick: the light map is baked by `bake.py` from the mock's settings
plus `ORVAKEN_PICKS` (for example `,atm:'A'`), so a pick is a rebake and, for an atmosphere's air and fog, a
shader pass on top.

## The test

`-- sheet=ShipRoomOrvakenTest` (headless, in the gate) holds the room to the rules the mock passed
(5,400 frames, 17 cuts, no failures, when the sheet was written), over three full loops of the strip:
each hook's stops come round every (parts + 1) × 6 cycles, so a loop is the least common multiple of
those over the six hooks, times 6 cycles of 10 s.

- Every hull stage is one 8-connected piece (counted off its picture, not trusted from the bake), and
  each sling's lug sits on the stage's top row at its column.
- Every part's fall lands on the belt's top, rebounds 2 px at most and locks resting on the belt.
- Frame by frame: a locked part moves exactly 1 px right and nothing else; no part is ever below the
  belt's top or, once locked, above it or off its left end; the same stop in a later loop falls the same,
  frame for frame; every hook holds a stage it has.
- On the real front door: nothing a player can click (the stand sets, hulls and posts) moves over 60 s
  of the room's life; the room's layers take no clicks; the floor crew never overlap a hull, a post or the
  cut point; the hall takes the wall's haze and the hulls, posts and life do not (solid things).
- The swing: every hull is within 0.5 px of rest (unrounded) when the torch lights, and draws at rest.
- The flashlight: a spot found, lit on some frames, no beam pixel on a post or anything solid, and the
  beam's last row next to the plating under 0.08 (it fades; it never ends hard).
- The welders: no lift (or welder) box overlaps a placed belly gun, the lifts never move, each holds his
  pose off the arc, the three loops differ, all three burn together under 15 % of 330 s and the room is
  never quiet for 2 s. The heavy's welder and lift are drawn at the back berth's 0.889, measured off the pictures,
  his torch still on the heavy's plating ([The far welder](#the-far-welder)).
- Routing: Orvaken's open set goes to this room; Graevor, Pyrath and every locked set to the rooms they
  went to before.

## Cast shadows

Jon, Dec 1: "the hanging ships in the background should cast shadows on the back wall". The mock's
`api.shade`: for a light cell on a receiving row, the mask is sampled at O = L + (P − L)·q from five points
across the light (± soft px); the covered share of that light's own term goes into a shadow buffer that
the hall's own pixels subtract before the step, so a shadow lands in the room's dithered steps, never
darkens the thing that throws it, and goes when the light does.

- The roof lamps (q 0.72, soft 8), the work lamp (0.6, 5) and the cutting torch (0.7, 9, only while it
  burns) throw the hook line on the wall. The line is drawn each frame into a small SubViewport (960 × 208)
  in flat white (`ship_room_orvaken_mask.gdshader`): rail, trolleys, blocks, slings, the hull stages and the
  lugs, as the mock's `lineMask` takes everything above the floor that is not the hall's own pixel.
- The welders' torches throw the hulls and posts on the floor, faint (0.62, 2, at 0.6): the mask is built
  once per set from the hull pictures (with their guns) and the post boxes, at the game's own positions.

The wall lamps throw nothing: they sit on the wall behind everything they light.

## The lifts

Jon, Dec 1: "The scissor lift STRETCHES instead of expanding like in real life", then "are these the same lifts
as the other manufacturers ship selection rooms?" Every lift in the Hook line, the cutters' and the three
welders', is Graevor's own ship-select lift (`graevor/atlas.png`, piece "lift", 227,0,44,50, as
`ShipRoomGraevorFront._lift` draws it), recoloured the way Graevor's post was for Orvaken's stands: alpha kept,
his yellow to the post's bronze ramp, the rest to its rust ramp (`tools/dev/orvaken_hangar/klift.py` writes
`orvaken/klift.png`, equal to the mock's `r4/klift_orvaken.png`). Jon has not picked the colour:
`ShipRoomOrvakenLift.LOOK` is the one line that puts Graevor's yellow back.

- At its own height (feet 38 rows over the floor) the sprite is drawn whole: the heavy's and medium's welders
  stand there (x 333 and 696), the torch on the belly.
- At any other height the platform (rows 0-13) and the base (rows 40-49) are the art's own rows and the arms
  between them are the mock's `scissor.js` mechanism: 4 stages of crossed arms of length 27, never stretched,
  pinned at their middles, rollers sliding in as it rises, in the sprite's own arm colours. The light's welder
  (a 92-row rise) and the cutters' lift at every height draw this way.
- The welders are parked (Jon: "they should be stationary"), as Graevor's lift welder: light 252, heavy 333,
  medium 696, clear of the posts and the launch belly guns. Jon, Dec 2: "why do all the welders have the same
  animation?" Each holds his welding pose; only the arc, its light and its sparks come and go, each on his own
  beat (`ShipRoomOrvakenLift.WELD`, read through `welder_at` / `weld_on` / `weld_windows` by the picture, the
  light, the sparks and the sound): the light on Graevor's lift welder's three runs on 11 s, the heavy on
  Graevor's ladder welder (7.5 s, two burns), the medium on one long run of Pyrath's welder on 10 s, offset
  0, 6.5 and 2 s. The loops meet every 330 s; all three burn together about 10 % of the time and the room is
  never quiet for 2 s (measured, `ShipRoomOrvakenTest`). With his arc off, the torch's hot pixels are cooled
  (Pyrath's `cool_strip`).
- Jon, Dec 2: "the three welders all have the same welding animation." Three jobs, as Graevor's and Pyrath's
  rooms mix theirs, all art already in the game (`ShipRoomOrvakenLift.JOB`): the light welds overhead
  (`life_welder_strip` 0-2), the heavy at his chest with the torch forward (6-8, Graevor's ladder welder), the
  medium grinds (Graevor's grinder tech, his atlas's `tech_tg`, the grinder drawn as `ShipRoomGraevorFront._grinder`
  draws it; its spark fan is drawn here in code, as Graevor's is a shader layer placed for his room). Each lift is
  raised at placement so its worker's tool meets the belly at its column, off the game's own hull mask: a torch's
  tip a row under the plating's lowest row (the mock's rule; see [Welders' aim](#welders-aim)); the grinder's disc 5 rows in, on the lower face of
  the medium's rear block, its sparks thrown back along the underside (Jon, Dec 2: "the medium welder is aiming
  lower than the medium ship": his disc sat on the block's bottom edge with his sparks spraying down at his legs;
  the tech's arm is drawn at his chest, so the tool cannot go over his head). The grinder throws no arc: a small warm spot and its sparks. `kind(j)` and
  `grind_windows` let the sound tell the grinder from the welders.
- The cutters stay up (Jon, Dec 2: "cutters stay", the welders' rule): after a cut the lift holds still at it,
  torch off, until the line steps the next part in, then goes straight to that cut in one 4 s ease, 0.8 s into
  the step, and is there before the torch lights (`ShipRoomOrvakenLine.lift_at`). It used to fold to deck 172,
  slide along while down and rise again. The cuts lie up to 106 px and 56 rows apart, so the lift cannot stand
  in one place for good; a stop with no part to cut leaves it where it is.

## The far welder

Jon, Dec 5, on a still of the light's and the heavy's welders: "The two guys are basically identically the same
size... even though the guy working on the heavy ship is roughly 15 feet behind the guy working on the light ship. The
size of the people AND the scissor lift should be proportional... right now it looks like they're side-by-side."

The heavy's lift stands on the back berth's floor (row 334), the light's and the medium's on the front's (372), and all
three were drawn at the front's size. The nearer two are right; the heavy's is the one that changed. How much smaller,
from the room's own measures:

- The yard's depth rule (`YardSlot`: size goes as the row's distance from the floor's vanishing row, 30, the rule
  `YardLife.zat` and the front door's stand sizes use for these same two rows): (334 - 30) / (372 - 30) = 0.889.
- The deck's KD = 0.45 rows per px of depth (`RoomAtmosDials`), with that vanishing row, is a camera 342 / 0.45 = 760
  px back; the 38 rows between the floors are 84 px of depth at KD (95 in that perspective), about 15 ft against a
  34 px welder (Jon's estimate), and 760 / (760 + 95) is the same 0.889.
- Orvaken's painted floor is near flat: its slanted seams meet 749 rows over the frame's top, which gives 0.97, and
  its tile spacing barely changes (87 px across at 372, 86 at 334). It is the mock's painting, not the room's depth.
- The stand posts are the same picture at every berth in the ship-select rooms, so they say nothing either way.

So the heavy's welder and lift are drawn at 0.889 (`ShipRoomOrvakenLift.depth_k`). Pixel art is never filtered:
`tools/dev/orvaken_hangar/far_lift.py` drops whole rows and columns, one in each of as many equal bands as must go,
the one that differs least from its neighbour summed over every frame (so the three frames lose the same ones and
his weld holds still), never two side by side, so he shrinks evenly, head as much as legs, and every outline stays a
pixel. He went from 27 x 35 px of ink to 24 x 31 (`welder_far.png`, his frames 6-8); the lift from 44 to 39 wide, its
platform 14 rows to 12, its base 10 to 9 (`klift_far.png`, and `klift_far_graevor.png` for `LOOK`), its arms the same
scissor mechanism at length 24 and span 25 instead of 27 and 28. `far.json` holds where his feet, the lift's middle
and his torch's tip land in the smaller pictures; nothing needed a hand fix at 2x.

What follows him: `place` raises the lift by his smaller tip (7, -14 became 6, -12), so the torch still meets the
bell's lip three rows up and the lift's base still stands on row 334; his torch's light, its floor pool, its front
haze, the hull shadows it throws, the sparks' spread, the hose coil's offset and the air's heat column over the weld
(`atmos_work`'s fourth value, read by `RoomAtmos`) are 0.889 of the front's. The lift has no floor mirror (only the
stand posts do), and nothing a player can click moved.

## Welders' aim

Jon, Dec 2: "The middle guy is still aiming too low." The middle of the three by position is the heavy's welder,
the chest torch. Two things put his flame in open air at 333. `JOB` gave his tip as 27 rows up, which is the glint
on his visor; the flame in frames 6-8 is 14 up and 7 forward. And `place` took the lowest solid pixel of the hull
mask at that column as the belly, which under the heavy is the gas hoses and cables hanging below the plating.

Now `place` looks for plating: the lowest row with a 7 x 5 block of hull solid up from it (`plated`), which a
hanging hose or cable never fills. The heavy's lift moved to x 297, under his bottom engine bell's mouth: his
torch is on the bell's lip, 3 rows up from its lowest row, and his head is in open air left of the bell, his back
under the light's nose. Raising
him at 333 instead would put his head and shoulders inside the hull, since a chest torch can only reach plating
from below with the head above it. He keeps his job: chest weld, between the light's overhead torch and the
medium's grinder. `ShipRoomOrvakenTest` checks each tip against the plating, not the raw mask, and checks
each welder's head clear of the hull.

## The flashlight

Jon, Dec 1: "What about the flash light guy?" The lamp tech carries Graevor's approved flashlight (Nov 22;
his one note, "he doesn't look like he's aiming the flashlight", was fixed there): the arm raised along a
stepped aim (42, 57 or 72 degrees, mix18.tech_pose), the barrel and lens, a cone widening to the belly and
the lens's glow. On Orvaken's `look_rigger` figure it is drawn as Pyrath's lamp tech draws it (his hanging
hand painted out, `ShipRoomPyrathCrew._cool_strip`). Two changes for this room:

- The spot is chosen on the light hull as it stands: the column nearest the mock's (x 98) whose lowest solid
  pixel the cone reaches in 50 px or less (Graevor's run 30-40), without touching a post or anything solid on
  the way. The mock's own stops (spots near 98 and 176) land on the game's posts. On the game's light hull the
  posts and the belly gun (landed Dec 1) cover the belly from x 92 to 232, and the only bare plating is the
  nose, about 130 px up, so the beam ends on the belly gun's underside: he checks the gun.
  He stands 26 px left of it with the lamp up, then logs at the post screen; the beam is off while he logs.
- Jon flagged "guys flashlight ends harsh on solari heavy": here the cone ends column by column at the
  plating and fades over its last five rows, and the spot on the belly is Graevor's stepped glow, lit only
  on the plating.

## soft-shadows

Jon, Dec 5: "weird shadow on probate": a hard-edged dark wedge on the deck from a stand's post, running down-left
away from the work lamp over the cut (the fourth `ROOF` cone, at 764), and a hard-topped patch under a hull from a
pendant's cone. Both were the room's own cone shadows (`cones`, mode 0), there before the room's air: each floor
point tested five points up the ray to its lamp against the hulls' and posts' mask, all or nothing, so a post threw
a long wedge with ruler edges. A point now tests three rays a little apart, across and along, spreading with
distance, with a far blocker counting for less, and the result is stepped in quarters on the cell's dither: a
shadow is darkest at a post's foot, falls away from its lamp, and goes soft at its edges and its end.
