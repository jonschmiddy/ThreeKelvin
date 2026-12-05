# RoomAtmos

## one-kit

Jon, Dec 3 to 4: the four ship-select rooms (Korvan's depot, Solari's casting bed, Probate's Hook line and the Old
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
- **GRAPHICS LOW** drops what reads the screen a second time (the shimmer and the brushed deck), halves the dust
  and marches 3 steps instead of 8 for the shadow volumes.
- **Tuning.** There is no natural place for live sliders in developer mode (it opens manufacturers and tabs, and
  has no tuning panel anywhere), so the dials are tuned by `atmos=haze:50,metal:0,...` on any run (`ShipRoomShot`,
  or the game itself) and set in `DIALS`. `atmos=off` builds none of it, for a before.
- **Cost**, measured Dec 5 on Jon's PC (`ShipRoomShot perf=1`, the yard's 960x540 view, 300 frames): the GPU's
  whole frame went 1.53 to 2.02 ms in Korvan's depot (eight lamps), 1.32 to 1.69 ms on Solari's bed, 0.39 to
  0.47 ms in the Old hangar (a busy machine later read 2 to 4 times those, with and without it). `RoomAtmos.tick` is
  about 0.1 ms of GDScript a frame in Korvan's depot.

## lamps

A lamp has a place in the hall, not only on the screen (the Cathedral look's model): it hangs `d` world px in front
of the back wall, and the deck is seen at `KD` = 0.45 screen rows per px of depth, so a deck pixel's row says how
deep it is and a lamp's height over the deck is its row against the deck's row under it. Its pool on the deck is
worked out in the hall (the angle from the cone's axis, the falloff along it), and its beam in the air is the
cone between the glass and where its axis meets the deck. The lamps are each room's own: Korvan's eight bar lamps
over the berths and lanes (the Cathedral's fixtures, drawn in code on their cables between the banners, the far
right one dead), Solari's six furnace portholes (fans tilted 58 degrees into the hall), Probate's three dome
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
| `under`, last | the light pass (shade, pools and their shadows, beams, mist), then the dust and the room's loose embers | over the room and its back life, under every stand and hull: none of it ever lies on a ship |
| `above`, last | the work's sparks and embers, the stands' steam | in front of the hulls (the work is), under the banners and the fade into the band |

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
tarp, and its posts), one texture a set, placed where the set stands each frame (a launched hull takes its caster
with it). The crew and the forklift cast nothing in the air: they are drawn over it, and their own approved
contact and wall shadows are theirs.

## the-early-pass

Drawn before any life or stand, so its screen copy is the bare room:

- **Shimmer:** over each heat source (Solari's furnace grates, the Old hangar's hot lamp housing, a weld or a grind
  while it burns) a pixel takes its neighbour a whole pixel across where a rising wave clears the dial; the field
  changes 12 times a second. Ships and crew are drawn after it and never move.
- **The wall's band in the brushed deck:** under the wall's foot, the wall mirrored, a row's grain slipping it a
  pixel and dimming it, stepped, gone in 16 rows.

## the-brushed-deck

Jon's metal: "a dim, rough reflection of what stands on it, aligned to each contact line and fading fast;
metallic, not wet". Each post's own pieces (its column, sunk or not, and its base: `YardStandSet.post_pieces`) are
drawn again flipped about their set's feet row, tinted by the room, rough (each row slips a pixel or not and takes
its own sheen), stepped, and gone in 30 rows. A hull's reflection would start 60 to 80 rows below its feet and is
gone long before, so it is not drawn. The wall's band is in the early pass.

## motes

Dust (and past 100 its 2 to 3 px flecks), Probate's falling grit and the Old hangar's paint flakes are seen only
where a lamp's beam falls on them, in the beam's colour; Solari's embers rise off its furnace grates and burn by
themselves. Each is placed by its shader from its own instance number: it drifts in a straight line in whole pixels
(never a step back), fades in and out in thirds, and is born again somewhere new, so nothing is stored or stepped
on the CPU.

## work

Sparks and Korvan's weld embers are born on the CPU on each 30 fps frame of the room's clock that its work burns
(`atmos_work`, the same rule the room's own picture, light and sound read), a burst on four frames in ten, each
frame's throws from its own seed so a film shows the same ones every time; the GPU flies them from their birth
(a 1 px head and a stepped tail under gravity, gone at the deck under the work; an ember drifting and cooling).

## steam

A calm puff now and then from each post's base (the hydraulics bleeding off pressure), on the outer side: each vent
on its own 8 to 13 s beat at fixed moments of the room's clock. A puff is three soft blobs that part as they rise,
grow and thin over four seconds, stepped with a 2x2 dither on the seams, lit a little by the beams, and held thin
where it passes in front of a stand.
