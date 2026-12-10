# RoomAtmos

## one-kit

Jon, Dec 3 to 4: the four ship-select rooms (Korvan's depot, Thalpyr's casting bed, Probate's Hook line and the Old
hangar for a locked manufacturer) were to get "WAY more atmosphere". Ten looks were made outside the game
(`tk-scratch/wow-rooms/`). He called them all "too much ... like a bloom or HDR filter", kept Cathedral (the lamps'
beams in haze) and set it on a dial page per room (Dec 4 evening): haze, metal (a brushed deck), dust and steam,
rejecting the light shafts and the window band. The dial page painted its layers over recorded frames and had to
guess from pixels what was a wall, a ship, a crewman or a lamp; every wrong guess was a flash, a halo or a hole in
his screenshots (`tk-scratch/wow-rooms/dial/jon/`). In the game nothing is guessed: each layer is built from what
the room knows (its lamps, its stands, its wall's foot, its work's own clock) and from where it is drawn.

`RoomAtmos` is that kit, one for every room, built by `ShipRoom.build` after the room's own layers and fed by
`placed` and `tick`. `RoomAtmosDials` is the one place for the numbers: Jon's dials per room (`DIALS`, his values
for haze, metal, dust and steam; the page's starting values for the rest) and what each room has (`SCENES`: its
lamps, its heat, its kind of embers, its colours). A room's class says only what changes with its clock:
`atmos_levels` (a lamp's level, the Old hangar's sodium lamp) and `atmos_work` (the welders and grinders burning
at a moment, from the same functions its picture, light and sound read). A shipyard joins by adding a key to
`SCENES` and `DIALS` and, if it has work or a failing lamp, those two hooks.

- **The render style.** The rooms are not drawn per style (SIMPLIFIED, PAINTED and RADIANT change the chart,
  the sector and LOCAL), so the air is the same in every style.
- **GRAPHICS LOW** drops what reads the screen a second time early (the shimmer, the brushed deck and the plate),
  halves the dust and the puddles, and marches 3 steps instead of 8 for the shadow volumes.
- **Tuning.** There is no natural place for live sliders in developer mode (it opens manufacturers and tabs, and
  has no tuning panel anywhere), so the dials are tuned by `atmos=haze:50,metal:0,...` on any run (`ShipRoomShot`,
  or the game itself) and set in `DIALS`. `atmos=off` builds none of it, for a before.
- **Cost**, measured Dec 5 on Jon's PC (`ShipRoomShot perf=1`, the yard's 960x540 view, 300 frames): the GPU's
  whole frame went 1.53 to 2.02 ms in Korvan's depot (eight lamps), 1.32 to 1.69 ms on Thalpyr's bed, 0.39 to
  0.47 ms in the Old hangar (a busy machine later read 2 to 4 times those, with and without it). `RoomAtmos.tick` is
  about 0.1 ms of GDScript a frame in Korvan's depot.

## lamps

A lamp has a place in the hall, not only on the screen (the Cathedral look's model): it hangs `d` world px in front
of the back wall, and the deck is seen at `KD` = 0.45 screen rows per px of depth, so a deck pixel's row says how
deep it is and a lamp's height over the deck is its row against the deck's row under it. Its pool on the deck is
worked out in the hall (the angle from the cone's axis, the falloff along it), and its beam in the air is the
cone between the glass and where its axis meets the deck. The lamps are each room's own: Korvan's eight bar lamps
over the berths and lanes (the Cathedral's fixtures, drawn in code on their cables between the banners, the far
right one dead), Thalpyr's six furnace portholes (fans tilted 58 degrees into the hall), Probate's three dome
pendants and four floods where its Hook line hangs them, and the Old hangar's sodium lamp.

A lamp's light holds steady, as Jon asked of Korvan's flicker on the dial page ("the light it throws must not
flash"), with one exception: the Old hangar's lamp, whose outages and flicker bursts are the room's soul and whose
own pool and wall cone already go out with it, takes its beam and its dust with it (`ShipRoomOld.atmos_levels`).
A launch's lamp beat (`ShipRoom.lamp_k`) dims every beam with the room. Every level multiplies after the stepping,
so a band's edge never moves when a level does.

## where-each-layer-sits

Nothing reads pixels to find out what is where; the draw order makes each layer right:

| Where | What | Why there |
|---|---|---|
| `under`, straight after the room's picture | the shimmer and the brushed wall band (one pass reading the screen) | the screen then holds the bare room and nothing standing, so only air wobbles and only wall is mirrored |
| `under`, after that | Korvan's bar lamps, then each stand set's post mirrors | behind every crewman and stand, so only bare deck shows a reflection; before the contact shadows, which darken them |
| `under`, before the light pass | the wet deck (one pass reading the screen) | after the room's back life, so its walkers stand in the puddles and are mirrored; before the stands, which mirror from their casters |
| `under`, last | the light pass (shade, pools and their shadows, beams, mist), then the dust and the room's loose embers | over the room and its back life, under every stand and hull: none of it ever lies on a ship |
| `above`, first | light on your pick (and its twin after the hover's sharp copy) | on the hulls, under the front crew |
| `above`, last | what the room throws (sparks, seams, drips, flakes, slag, dust kicked up) and its steam | in front of the hulls (the work is), under the banners and the fade into the band; a thing behind a stand is hidden where the stand is |

## the-light-pass

One full-frame pass over a fresh copy of the screen:

- **Shade:** the frame's edges round the stands' ellipse and the back wall a step or two darker, in sixths with
  the dither only on a band's seam (`step6`), at most 0.5 of a dial's 100.
- **Pools:** each lamp's light on the deck multiplies the deck's own colour (light is light on paint, never a flat
  wash), at a tenth to a fifth of the deck's brightness under the lamp. The stands' shadows are cut out of it in
  the hall: a deck point misses a lamp where a stand set's slab (three slices through its thickness) lies between
  them, seen from three points across the glass, so a shadow is sharp at a post's foot, softer where it lands far
  off, falls away from its lamp, and moves with its stand. No global tone-down: each room keeps its approved light.
- **Beams:** each lamp's cone in the air, fading fast from the glass, stepped in sixths. Only a stand as deep in the
  hall as the beam is cuts a volume out of it (marching 8 steps to the lamp), so the air under a hull is in its
  shadow for a lamp hung over it, and a lamp in front of a hull lights the air below it.
- **Mist:** two banks of flat grain drifting sideways in whole pixels, only on the front of the deck, thin.

The casters are the stand sets' own pictures (`YardStandSet.caster_image`: the hull with its guns, or the settled
tarp, and its posts), one texture a set, placed where the set stands each frame (a hull moved on its stands takes its
caster with it; a launched one casts nothing once clear of its posts, `launched-hulls`). The crew and the forklift cast nothing in the air: they are drawn over it, and their own approved
contact and wall shadows are theirs.

## the-early-pass

Drawn before any life or stand, so its screen copy is the bare room:

- **Shimmer:** over each heat source (Thalpyr's furnace grates, the Old hangar's hot lamp housing, a weld or a grind
  while it burns) a pixel takes its neighbour a whole pixel across where a rising wave clears the dial; the field
  changes 12 times a second. Ships and crew are drawn after it and never move.
- **The wall's band in the brushed deck:** under the wall's foot, the wall mirrored, a row's grain slipping it a
  pixel and dimming it, stepped, gone in 16 rows.
- **The plate:** the deck's grain and its sheen under each lamp (dec-5-picks).

## the-brushed-deck

Since Dec 5 the brushed deck is the `metal` dial and the floor's grain is `plate` (the-early-pass). Jon's metal: "a dim, rough reflection of what stands on it, aligned to each contact line and fading fast;
metallic, not wet". Each post's own pieces (its column, sunk or not, and its base: `YardStandSet.post_pieces`) are
drawn again flipped about their set's feet row, tinted by the room, rough (each row slips a pixel or not and takes
its own sheen), stepped, and gone in 30 rows. A hull's reflection would start 60 to 80 rows below its feet and is
gone long before, so it is not drawn. The wall's band is in the early pass.

## motes

Dust (and past 100 its 2 to 3 px flecks), Probate's falling grit and the Old hangar's paint flakes are seen only
where a lamp's beam falls on them, in the beam's colour; Thalpyr's embers rise off its furnace grates and burn by
themselves. Each is placed by its shader from its own instance number: it drifts in a straight line in whole pixels
(never a step back), fades in and out in thirds, and is born again somewhere new, so nothing is stored or stepped
on the CPU.

## work

Everything the room throws is one buffer of births (`RoomAtmos.Kind`): sparks and Korvan's weld embers, a weld's
seam, drips and their rings, rust flakes, slag and kicked-up dust. Sparks and Korvan's weld embers are born on the CPU on each 30 fps frame of the room's clock that its work burns
(`atmos_work`, the same rule the room's own picture, light and sound read), a burst on four frames in ten, each
frame's throws from its own seed so a film shows the same ones every time; the GPU flies them from their birth
(a 1 px head and a stepped tail under gravity; an ember drifting and cooling).

- **Sparks bounce:** a spark that meets the deck under its work before it burns out hops once (a fifth as high,
  half as far) and leaves a dot cooling orange to dark over 1.4 s. Korvan's sparks are baked into its film and
  cannot hop, so the kit throws only the hops there (`own_sparks`): unseen until they meet the deck, under the
  same burning work, at about half the film's rate. Thalpyr's and Probate's own drawn sparks do not hop; the kit's do.
- **Hot welds cool:** while a weld burns, a pixel every other frame at the torch, along a short run either side,
  glowing white-yellow, then orange, then a dull red, gone in about 3 s.
- **Slag:** about seven glowing drops a second off each Probate torch cut (its cuts last 0.9 s), cooling as they fall, a dot on the deck.
- **Rust:** the Old hangar's roof beams shed a flake every 1 to 4 s, fluttering down a pixel or two side to side,
  seen in the lamp's light, lying a moment on the deck.
- **Crew stir the air:** each walker on his feet kicks three or four motes of dust off the deck about twice a
  second, and parts the mist round his legs with a wake behind him (`atmos_walkers`). The Old hangar has no crew.
- A thing on the deck behind a stand (its row above the stand's feet) is hidden where the stand is.

## steam

Steam comes from a thing in the room (Jon, Dec 5: the puffs from the stands' posts made no sense), each room's own
`atmos_steam(at)` naming its sources and their rates; the kit puffs each at fixed moments of the room's clock:

- **Korvan:** the crane's coolant line, a bleed valve on the trolley's right side, hisses for 0.8 s when the hook
  checks. The film's crane only stops off the frame; on it, it brakes once a pass, over the heavy (7.2 s and 22.2 s
  of the 30 s film, its slowest moment over 7 frames), so that is where it hisses.
- **Thalpyr:** each bay's quench (`ShipRoomThalpyrCycle.QUENCH`): a burst off the mould as the plate goes in,
  thinning over 1.4 s, on top of the room's own quench steam.
- **Probate:** smoke off each torch cut while it burns (dark, `smoke`).
- **The Old hangar:** a thin thread from a crack in a wall pipe. The picture has no pipe, so the kit draws the
  smallest one (`RoomAtmosFx.Pipe`, 4 px wide) down the face of the column at the right of the lit bay, lit as the
  room is there.

A puff is three soft blobs that part as they rise, grow and thin, scaled by its source (a thread's are a third the
size), stepped with a 2x2 dither on the seams, lit a little by the beams, and held thin where it passes in front of
a stand.

## scenes

What `RoomAtmosDials.SCENES` holds for a room. A lamp: `p` its lens (x, row), `d` how far it hangs in front of the
back wall (world px), `half` its cone's half angle and `soft` its edge (degrees), `w0` its rim's half width, `tilt`
its aim toward the camera (degrees, 0 straight down), `air` its beam in the haze, `pool` its light on the deck, `hot`
its centre's boost, `fall` its falloff, `face` its glass's half width (the penumbra); `dead` a lamp that throws
nothing, `sputter` a dead one that catches now and then. Besides its lamps: `heat` boxes over a still heat source
(strongest at the bottom), `heat_cols` columns rising off a source (x middle, the source's row, width, height),
`puddles` (x, row, half width, half height) and the `drips` that feed them (x, the drop's first row, the puddle's
row; a first row above the frame is the roof's pipes), `pipe` a wall pipe the picture lacks, `rust_from` the roof's
beams that shed rust, `own_sparks` when the room draws its work's sparks itself (the kit adds only their hops),
`mist_two` for the mist in two banks.

## dec-5-picks

Jon's Dec 5 picks on the air page (`tk-scratch/wow-rooms/air_picks_dec5.md`): cut Korvan's embers and the kit's
sparks there (the film draws its own), Thalpyr's dust, the Old hangar's metal and sparks; Probate's embers become
slag off the torch and the Old hangar's become rust off the roof; steam moves from the stands' posts (a puff from a
post "makes no sense") to a real source in each room; Thalpyr's grinder's sparks follow his tool; its furnace
shimmer becomes a soft column off the mouth; its mist becomes two banks; and seven new layers (crew stir the air,
sparks bounce, hot welds cool, light on your pick, wet deck, drips, tired lamps), each its own dial so Jon can set
its level on the levels page. Korvan keeps the metal dial at 0 (swapped for the wet deck); the floor's own grain
(`plate`) is a separate dial, on in Korvan, Thalpyr and Probate.

Jon then set Thalpyr's levels on the levels page (Dec 5): pick 50, haze 50, mist 100, stir 100, shade 100, shimmer
100, metal 100, steam 100, embers 100 (raised from 35 after), and plate, the kit's sparks, bounce, cool, crew shadows, arc flash and the
door at 0. With the kit's sparks at 0 the grinder's and the welder's own sparks still fly (`ShipRoomThalpyrFx`),
from the grinder's tool point. Probate takes the same values on every dial they share (Jon kept its shake at 50 for its
lift's dust; Thalpyr has nothing to shake), and its own sparks (`ShipRoomProbateLife.paint_sparks`) still fly. The
Old hangar: pick 0, haze 50, dust 100, mist 100, shade 100, shimmer 0, drips 50 into its puddles (wet 50), steam 0,
rust 0, tired 50, door 0; with its steam off its drawn pipe goes too. Korvan, after the crane fix was filmed: haze
50, mist 50, shade 100, shimmer 100, wet 50, stir 100, shake 50, and the door, plate, steam, bounce, cool, the tired lamp, crew
shadows, arc flash, the crane's shadow and the screens at 0. Wake is 0 in every room (only Korvan's hulls carry
running lights, and Jon left it off there too).

- **Thalpyr's grinder.** The welder strip's `tip` on frames 6 to 8 is his visor, not his torch (it is right for
  the lift welder's frames 0 to 2), so his sparks, glow and hull light came from his head. His tool point is now
  the middle of the frame's own hot pixels below his shoulders (`ShipRoomThalpyrCrew.chest_tip`), the same pixels
  `_cool_strip` cools, read per frame.
- **The shimmer.** A weld's box keeps the look Jon likes in Probate (strongest at the torch, a wave threshold).
  A furnace gets a column instead (`heat_cols`): from the crucible at the grate's foot up 72 rows, strongest just
  over the source, a share of the pixels on each crest that thins as it rises and toward every edge, so it has no
  line anywhere. Korvan's welders already had the box (its `atmos_work` names all three); where the box lies on a
  hull it is hidden, since a ship never wobbles.
- **The plate.** Each deck row is broken into streaks 6 to 30 px long, a streak a little lighter or darker than
  its neighbours, and each lamp's light is caught along the streaks under it, wide across and short in depth (light
  on brushed steel spreads along the grain), stepped in thirds and following the lamp's level. The painted floor's
  own seams stay the seams.


(filled below)

## wet-deck

Jon's "Wet Deck" look (Dec 4) was "too wet and shiny"; Dec 5 he asked for a few puddles in Korvan's depot and the
Old hangar. Each is a ragged ellipse (`puddles`), darker than the dry plate, its far edge catching a pixel of light,
and a mirror. Seen at the deck's slant (KD rows per px of depth), a puddle at row y shows a thing standing behind it
with its feet on row f at row 2f - y, so the mirror reads the nearest stand behind it from its caster (a post's
base, a belly), else a back walker from the screen, else the wall about its foot (Korvan's bar lamps land in the
puddles near row 372, the Old hangar's lamp near 397), else the dark roof. The pass runs at the end of `under`,
after the room's own life and before the stands, so a back walker standing in a puddle keeps his feet (`walkers`)
and the front crew, drawn later, show as a dark streak of legs. A drip's ring shifts the mirror a pixel. GRAPHICS LOW
halves it.

## drips

Drops from the roof's pipes above the frame (the depot and the hangar have no pipe in the picture over their deck),
each source on its own beat 1.6 to 3 s apart with every drop its own slip, so they never tick like a clock. A drop is
a pixel and its streak, seen where a lamp lights it; it lands in its puddle and a flat ring spreads (0.9 s). Probate's
puddles are its own (`atmos_drips`).

A room's `drip_spread` stretches the gap: the Old hangar's is 3 (Jon, Dec 5: "too busy for an empty room. Maybe
1/3 as much"), so its three drips fall every 6.9 s each at Jon's dial of 50 instead of 2.3 (RoomAtmosTest: 130 drops
in 300 s, was 384). Each drop drawn is kept in `landed` (x, puddle row, landing time, key): the Old hangar's drip
sound starts on it (`HangarSound.md#air`); Korvan's drips stay silent.

## tired-lamps

Korvan's dead bar lamp at x 903 catches every 11 s (11.9 s, 22.9 s, ...) for half a second to 1.7 s by its dial: a frame on, a frame off, a held flash,
then dark; its glass lights with it and its beam and pool come and go (`RoomAtmos._sputter`). The Old hangar's sodium
lamp, whose outages and flickers were already its soul, gets a brownout once a cycle (9.75 s to 11.05 s of its 30 s
cycle since Jon's Dec 5 "1/3 as much"; 3.25 s of the film's loop): it sags to 70 % and back, buzzing a frame up and
a frame down while it is low (`ShipRoomOld.dip_at`). Its sound (Jon's dip B) follows the sag (`HangarSound.md#air`).

## light-on-your-pick

The ship pointed at (or picked) gets a soft light from above: its own colours lit, strongest at its top and gone by
its belly, stepped in thirds, at the hover's own level. The others take a flat step darker. Both are drawn from the
sets' casters first in `above` (under the front crew), and the light again straight after the hover's sharp copy,
which is drawn over the blur. That sharp copy (`YardFront.Ghost`) is lit as the hull on its posts is: it takes the
hull's own per-hull light values (Korvan's berth band and rows, the other rooms' rows). Before Dec 5 it fell back to
the shader's defaults, so a pointed-at Korvan hull lost its top light and read as shaded (Jon's screenshot). Nothing moves: no stand, no hull, no click box (RoomAtmosTest).

## round-2

Jon's second round (Dec 5, "Sweet let's rip"), seven more layers, each its own dial. Nothing here moves what can
be clicked; every one comes from a thing the room already draws.

- **Your pick wakes up** (`wake`): the ship pointed at gets its own running lights (`HullGrade.draw_lights`, the
  lights a hull wears in flight, which a parked hull keeps off) after a short stutter, and a faint idle glow at
  each nozzle (`ThrusterFx` nozzles), flickering 10 times a second, with the air wavering just behind them (a weld's
  heat box). Drawn in `above` and again after the hover's sharp copy. The Old hangar's ships are under tarps: none.
- **Crew cast shadows** (`shadows`): in the light pass, each lamp's pool loses its light in a stroke from a
  walker's feet away from the lamp's spot on the deck, as long as he is tall against the lamp's height, so it swings
  round him as he passes under it. The Old hangar has no crew.
- **Arc flash** (`flash`): each burning weld is a point of blue-white light on the deck round its welder and on
  the hull pixels within 60 px, flickering a level each frame (off, low, full, bright); the crew's shadows are cut
  from it too, so they jump with it.
- **Crane shadow** (`crane`, Korvan): the crane hangs in the background, behind the ships (Jon, Dec 5: its shadow
  must never land on a hull, a stand or anything in front of it). So it is only in the light pass, which is drawn in
  `under` before every stand and hull: a band of the back wall just under its load (lit by the lamps over and in
  front of it) and of the deck by the wall, moving with it. A first try darkened the hulls' tops under it; that was
  wrong and is gone (RoomAtmosTest checks no layer over the hulls carries it).
- **Heavy things shake dust** (`shake`): Korvan's crane checking over the heavy (7.2 s and 22.2 s) and Probate's
  cutters' lift coming to rest each throw a second of dust sifting off the rafters over it.
- **Screens are live** (`screens`): Korvan's console gets a scan line rolling down it and a refresh flicker every
  few seconds; Probate's post screen scrolls its lines and flickers the same way. Thalpyr's casting bed and the Old
  hangar have no screen in their pictures: none there.
- **A door cycles** (`door`): one back door a room, from its own picture: Korvan's loading door (the film already
  opens it; the air adds its strobes and its light), Thalpyr's doorway by the last furnace (a hatch rolling up),
  Probate's double door by the cutters' corner (sliding apart), the Old hangar's right roller shutter (rolling up).
  The leaf is the room's own pixels moved, the lit room behind it warm and brightest at the sill, its jambs in shadow; two amber strobes
  turn at its jambs (a banner can hang over its head) while it moves and stands open; and a lamp at its foot throws its light out over the deck at its
  opening (`RoomAtmos.door_cycle`: strobes 0.6 s first, 1.5 s opening, 4 s open, 1.5 s shutting).

## hosts

The kit reads a room through `AtmosHost`: its `under` and `above` layers, where the passes that read the bare
room go (`atmos_early`, `atmos_early_at`), its size, its clock, where it sits on the screen (`atmos_canvas`,
`atmos_viewport`) and the hooks (`atmos_levels`, `atmos_work`, ...). A ship-select room (`ShipRoom`) fills its
960x540 from the corner and keeps its early passes in `under` straight after its picture. A station's Shipyard
(`YardAtmos`) is drawn inside the station screen, 766x482 at the yard's corner (and scaled by the cutaway), so
the passes that read the screen take the room's pixel from the canvas (`room_px`) and the screen's uv from the
room's (`screen_uv`, `room_atmos.gdshaderinc`). What stands on the deck is a `RoomAtmos.Caster`: a ship-select
stand set, or a Shipyard ship on its stands.

## shipyards

Jon, Dec 5: "Can we also add the visual settings we just added to the Korvan ship selection hangar to the 5
shipyards in the space stations?" Each station Shipyard hall (`YardScene`, one per development level) is a host
(`YardAtmos`) with its own scene and dials (`yard_<level>` in `RoomAtmosDials`), starting at Korvan's levels for
Jon to set per hall from films (`tk-scratch/wow-rooms/yards`).

- **Where it draws.** The yard draws in layers of its own: the air's early passes go straight after the hall's
  picture (before the wall's life, so only the bare hall wobbles), the light pass after the back of the floor and
  before the stands and ships (`_shipl`), what the work throws after the front of the floor, and all of it under
  `_over`: the drones and their price signs and the ships' names, which are the yard's UI and are
  never hazed, dimmed or covered. The station's own panels are outside the yard, which clips everything in it.
- **Lamps** are the hall's own, read off its light maps (`hall_<level>_vary.lmap`, a band per ceiling lamp): the
  ceiling tubes of the unclaimed, outpost, settlement and city halls wash the back wall from just in front of it
  (`d` 6, a cone of 24 to 28 degrees, tilted 6 toward the camera) and pool at its foot (rows 208 to 232), so their
  beams lie over the cones the halls already paint on the wall. The unclaimed hall's two tubes over its big door
  are lamps too. The capital has no ceiling lamps: its eight lamps stand at its columns' feet (row 182) and light
  them upward, so they are uplights (`up`, a beam from the glass to the top of the frame, no pool on the deck).
  A lamp's level is the yard's own weight for it (`YardLight.nw`): E4's flicker and the tired lamp take its beam
  and its dust with them, as the Old hangar's lamp does.
- **Work** is the welder on his lift under the ship for sale and the bench grinder (`YardLife.weld_now`,
  `GRINDLIT`): the shimmer over them while they burn. The yard draws its own sparks (`own_sparks`).
- **Walkers** are the floor's crew and the forklift (the eight nearest), their speed from tick to tick.
- **Casters** are the two ships on their stands (`YardScene.casters`): the photographed ship and its stands in
  one picture, mirrored in the puddles in front of them, moving with the ship's view as it lifts off.
- **Puddles** lie on the dark wet stains the unclaimed, outpost and settlement floors are painted with, clear of
  where the deal TV stood (until Dec 6) and the console, fed by drips from the roof above the frame.
- **Off, and why.** `pick` 0: nothing is picked in the yard (your ship has its own amber pointer). `shake` 0: no
  crane or lift lands anything heavy (the forklift sets its crates down). The city's and the capital's floors are
  clean, with no stain to hold water: `wet` and `drips` 0 there. Jon, Dec 6: `mist` 0 in the city and the capital too ("CITY: mist 0 · CAPITAL: mist 0"). And the capital's `haze` 25 ("capital haze 25"). Steam, crane, embers, sparks, door and the rest
  are 0 as in Korvan.
- **Cost**, Dec 5 on Jon's PC (`stationshot ... yardperf=1`, the station's 960x540 viewport, 300 frames, two
  renders at once): the GPU's whole frame went 0.37 to 0.94 ms (unclaimed), 0.49 to 1.03 (outpost), 0.61 to
  1.57 (settlement), 1.68 to 2.89 (city), 1.14 to 2.12 (capital); `RoomAtmos.tick` 0.1 to 0.2 ms.

## weak-room

A room owns its kit (`ShipRoom.atmos`) and the kit draws into the room, so it needs the room back. Both are
`RefCounted`, and a strong ref each way is a cycle neither side ever frees: every room built leaked its kit, its
shaders, its materials and its textures at exit, and the gate failed `savetest`, `devtest`, `yardseattest` and
`yardinfofit` on "RID allocations ... leaked at exit" (Dec 6). The kit holds the room through a `WeakRef`, as
`ShipRoomThalpyrFx` does; `room` stays a typed property so nothing that reads it changed. Probate's crew holds its
life the same way (`ShipRoomProbateCrew.life`), for the same cycle with `ShipRoomProbateLife.crew_life`.

## launched-hulls

Jon, Dec 8: "When launching a korvan ship (not the others) the shadows are CRAZY behind the ship." A set's caster
is its hull and its posts in one picture, and it followed the set as LAUNCH lifted it, so the posts' columns flew
up with the hull and both cut volumes out of every beam they crossed. Korvan's ceiling lamps hang 300 to 390 px in
front of the wall, as deep in the hall as the stands (284 to 369), so a hull rising into them cut each one's beam
below it: four or five dark hull-and-post shapes thrown down the back wall at once, moving as it climbed. Thalpyr's
lamps are in its wall (4 px), so a hull never stands in their beams. Now, once the lift has the hull 12 rows clear of its posts (`YardStandSet.lifted`), `RoomAtmos.launched` swaps
that set's caster for its posts alone, where they stand (`YardStandSet.posts_caster_image`): the posts keep their
shadows on the deck and in the beams, the hull throws none, in every room. The smoke, the jets' light and the lamps'
stutter are the launch. The station Shipyard's undock (`YardAtmos`, its ship as a `Caster` following the view) is
not changed. `ShipLiftTest` checks Korvan's launch frame by frame.
