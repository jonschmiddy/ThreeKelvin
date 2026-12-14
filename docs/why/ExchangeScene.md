The reasoning behind `tkg/scripts/ui/ExchangeScene.gd`, moved out of the code verbatim; each heading is referenced from the code by a `Why:` line.

## Exchange room

Above `const VIEW_SIZES := ["s", "m", "l"]`:

```text
The Exchange: one of Jon's five rooms, with your hold standing in it.

THE SHOP'S ROOM, FACING THE OTHER WAY. Jon laid out one room per development
level on the Exchange's own bench (`room_bench.py --deck exchange`), and
`tools/room_install.py` installed them beside the shop's, under
`decks.exchange` in rooms.json. Everything `ShopScene` does -- the plate, the
openings, the lamps, the light, the dust, the counter's lit marks -- this does
the same way, from the same code. What differs is three things.

THE HOLD STANDS WHERE THE RACK DID. It is three frames, one per hull size,
fitted round a 4x3, 5x4 and 6x5 grid of 40px cells (`tools/cage_fit.py`). The
room was laid out round the heavy frame; a lighter hull's stands on the same
spot, centred, its feet on the same floor, as the bench previews it. The frame
is drawn here, between what stands behind the furniture and what stands in
front of it, and the hold itself -- `HoldGrid`, live, packable, draggable --
stands in its opening (`hold_opening`).

THE WALL IS THE STATION'S. An Exchange stands in its own station's shop
plate: the shop picks one of its level's three plates off the seed and so does
this, so two decks of one station are built of the same stuff. Jon laid each
Exchange out on one wall and chose this over keeping it (2026-09-27, "A"):
a station's shop and Exchange match, and each of his rooms stands on all
three of its level's walls. The wall in his layout is only the fallback.

SPACE OUTSIDE, AND IT IS THIS STATION'S. The view is `SpaceBackdrop` -- the
sky the sector shows when you are here -- drawn once into a picture the size of
the room, with its world framed in the room's biggest clear window
(`sky_frame`, worked out by the installer). A station arm was generated to
stand across it and Jon cut all five: "a disembodied space station arm
doesn't make sense" (2026-09-27). Nobody walks past; now and then a ship does.
```

## View not lit

Above `const VIEW_SIZES := ["s", "m", "l"]`:

```text
THE VIEW IS NOT THE ROOM'S TO LIGHT. The shop hands a window over to the
room across a few pixels; on black space that band came out as a grey ring
round the door's edges and round everything standing in front of it (Jon,
2026-09-27: "why is there a weird outline ?"). So the room carries its view
pixel for pixel, one channel per hold size (`room_install.view_masks`), and
the light leaves exactly those pixels alone.
```

## Plate ahead

Above `func load_plate_ahead() -> bool:`:

The Exchange's plate load is the shop's plus its sky: `SpaceBackdrop.setup`
bakes the planet pixel by pixel, 22 to 47 ms, against ~7 for the rest (system 0's world; over every station's sky, 24 to 256 ms headless since the fine bake of Dec 12, `docs/why/SpaceBackdrop.md#fine-bake`).
The sky goes first: made with its bake only begun (`_ensure_sky(true)`), then
painted `SKY_STEP_PX` pixels a frame (`SpaceBackdrop.bake_step`,
`docs/why/SpaceBackdrop.md#sliced-bake`), its viewport left on `UPDATE_DISABLED`
until the last slice, then the render style's pass made in a step of its own (`#style`) and the
viewport set to `UPDATE_ONCE`. Then the shop's steps: the
art read ahead a few pieces a frame (`warm_list` adds the hold's frames, its
hook and the view mask), then the plate. `setup` returns early for the node it
already has, so `_choose_view`'s `_ensure_sky` then costs only the redraw; an
ordinary `_ensure_sky` finishes any bake still in slices first. See
`docs/why/StationScreen.md#rooms-ahead`.

## Fleet ahead

Above `static func fleet_ahead() -> bool:`:

The ships that pass the Exchange's window are 34 rows of `flyby.json`, a far and a near picture
each: 68 textures, read the first time any Exchange poses its cast, which is inside its first
`_draw`, on the first frame of the first ride there after the game starts. That was the 76 ms
first visit to the Exchange after launch (Nov 14, windowed; later dockings 8 ms, since the list is
static and kept for the life of the game). `RoomsAhead` now reads it a ship a frame once both
rooms are in; `_fleet_list` reads whatever is left at once, so a ride that comes first is no
worse than before, and the list is in the file's order either way.

## Sky scale

Above `func _sky_seen() -> Rect2:`:

Jon, Dec 12: "The space backdrop for the exchange, looks... bad? Like it's way lower res than the
ships that pass in the background." The passing ships are drawn one room pixel to one of theirs;
the sky's world was baked at a third to a quarter of its drawn size (`SpaceBackdrop`'s rule for
the sector screen), so behind the window each of its pixels was three or four room pixels across:
six or eight screen pixels at 1920x1080 against the ships' two. The room shows the sky only
through its openings' holes, so their box (`runs` in rooms.json, the hold frame in front not
subtracted) is handed to the sky as `bake_in`, and the world is baked there at one room pixel a
pixel (`docs/why/SpaceBackdrop.md#fine-bake`): the same world in the same place, finer. A sky
for another window is a new sky, as a new station is.

## Style

Above `func _style_sky() -> void:`:

Jon, Dec 12, on the sky above: "Exchange sky is PERFECT. Just keep a note that it should match the
renderer as well (e.g., simplified, painted, radiant.)" The window takes each style's own sky pass,
the one LOCAL runs over its far sky before the sun and worlds (`WindowSky`):

- SIMPLIFIED, the default, is the window as it was: one `SpaceBackdrop` drawing everything, and
  nothing else in the window's viewport.
- PAINTED is B's band memory and paint (`SectorPainted.state_mat` / `paint_mat`) over the window's
  sky layer, one block a room pixel: the void set in B's sky, the stars in B's three families
  with their pluses and four-point stars, and on a clear sky the galaxy's band in two navies, its
  middle the window's and its size as on LOCAL's screen. In a cloud the cloud takes the band's
  place, as on LOCAL (`#painted-cloud`).
- RADIANT is the one light (`sky_repaint`): the core where LOCAL puts it (3000 px from the star,
  toward the galaxy's middle), the key centred on the window, the void the window's own. Its
  world is baked lit as RADIANT lights LOCAL's worlds (`#radiant`).

The sun and the world are drawn over the pass (`SpaceBackdrop.md#layers`), as LOCAL's passes never
repaint a world either. Both passes were written for the 480 x 270 game screen; their grid
(`blocks`) and middle (`mid`) are uniforms with those values as defaults, so LOCAL, the map and
the chart draw as before. A style change (`Sig.render_style_changed`) rebuilds only the pass and
draws the window once more. Between SIMPLIFIED and PAINTED the world is not baked again; a change
into or out of RADIANT bakes it again in its own light.

What each shows, measured Dec 13 on seed 7's Exchanges (960 x 540 stills against SIMPLIFIED):
PAINTED changes 6,200 to 14,800 pixels a window, the navy void, B's star colours and, in a calm
sky, the band; in a cloud its gas, 6,300 to 11,600. RADIANT's pass alone changes 6 to 23: a window holds ten to twenty one-pixel stars
and no gas, so it only makes those stars paler and brighter. Its lit world is what shows, 2,500 to
3,700 pixels. `RadiantGlow`, RADIANT's other half at LOCAL, was tried on the window too (5,737
pixels, unseen at 4x) and left out. SIMPLIFIED is pixel-equal to the sky before.

Cost (RTX 3070, timed one draw at a time): the window is drawn once per room or style change and
never again, so nothing is paid a frame. That one draw is 0.07 ms on the GPU in SIMPLIFIED, 0.3
in RADIANT and 0.55 in PAINTED (three viewports; a cloud's costs are under `#painted-cloud`). Making PAINTED's pass is 3.6 ms on the CPU, 8.7
the first time in a session, nearly all of it its two room-sized viewports; RADIANT's 0.4, but a
change into RADIANT bakes the world again in the click (40 to 79 ms; out of it 33 to 58). Ahead
of a ride (`load_plate_ahead`) the pass is a step of its own once the bake is in, like the shop's
plate load: one piece, so it may run past `RoomsAhead.STEP_US`, on a room no one is looking at.

## Radiant

Above `static func lit_world() -> bool:` (`WindowSky`):

RADIANT's pass alone changed 6 to 23 pixels a window, so the window read as SIMPLIFIED's. Of three
takes, each borrowing one thing RADIANT already shows on LOCAL, Jon picked A and C, Dec 13
("RADIANT gets the lit planet. I love A... but I also really like the C"), then said yes to both
together. B, LOCAL's far field of stars behind the glass, was not picked and is gone.

- A, the world lit as RADIANT lights LOCAL's (`SpaceBackdrop.md#radiant-light`): light from a
  little behind, a hard terminator, a violet night with a backlit rim. In the bake, so
  `ExchangeScene` makes a new sky when the style crosses into or out of RADIANT.
- C, behind A: the cloud the station sits in, as LOCAL draws it in RADIANT (`sky_nebula`, its
  field baked by `SkyBake.field` as LOCAL bakes it, over six frames), lit from the window's star
  with LOCAL's rest values, the one light over it. Shown once its field is in; none outside a
  cloud (a station is never a core or a pulsar). PAINTED now draws the same cloud on its own
  ramps (`#painted-cloud`); SIMPLIFIED draws none. About 7% of stations sit in one (79 of 1,135 over 30 galaxies; 28 of 30 galaxies have
  one). Of 68 over seeds 1 to 30: 26 in a remnant, 15 dark, 12 reflection, 9 emission, 6 planetary.

C's field waits a frame after the window is made (`_bake_cloud`), so a style change into RADIANT
holds only A's bake in its click. Measured Dec 13 on the RTX 3070, ten clicks each at seed 7's
settlement in an emission cloud: the click 40 to 69 ms with A alone, 40 to 53 with the cloud, the
cloud's own part 0.2 to 0.6 ms. Its field then stretches two of the next seven frames to 18 to
21 ms (once 29), and the first time in a session the frame after the click is 50 ms (its shaders
built). The cloud is in 137 to 162 ms after the click (192 the first time). LOCAL's grade and
palette cut, which LOCAL runs before the one light, are not run in the window. The one draw on
the GPU: about 0.3 ms in a clear sky, 0.55 in a cloud.

Seen against the cloud (2x stills, seed 7's emission, seed 10's reflection and seed 6's dark cloud
at settlements), the world never hides. Its shaded ground keeps 10 to 43 points of luminance (of
255) over the gas beside it, against 26 to 48 over the clear sky. The reflection cloud comes
closest, blue gas by blue-grey ground, and eats the haze dithered round the world's limb; the
emission cloud's maroon stays apart from the night's blue-grey.

## Painted cloud

Above `static func _cloud(vp: SubViewport, n: MapGen.MapNode, sun: Vector2, drawn: Callable,`:

In PAINTED a station inside a cloud showed the clear sky's window without its band: 9 pixels
changed by more than 6 against SIMPLIFIED at seed 7's emission settlement, against 6,200 to
14,800 at clear stations. B's band memory draws the galaxy's band only in a clear sky
(`sector_b_state`'s `calm`), because on LOCAL the cloud's gas takes its place; the window had no
gas. Jon picked the fix, Dec 13: PAINTED's window paints the cloud as PAINTED's LOCAL does.

So the cloud goes into the far picture the band memory reads, over the stars, as LOCAL's does:
`sky_nebula` on B's ramps for the cloud's kind (`SectorPainted.paint_cloud`), its blocks held
(`blk_flow`), and in an emission or reflection cloud its sheets of domed masses (`bake_puffs`),
after the field is baked as LOCAL bakes it, a frame later, as RADIANT's is. It is placed from the
window's star with LOCAL's rest values, as RADIANT's is. `SectorPainted.sky_of` hands
`paint_cloud` the cloud's material; it held the cloud's look, a Dictionary, which nothing read
as a material until now. LOCAL's play tone (`local_grade`), which lifts the lower screen toward
a mid-tone under the fight, is not run in the window, so a cloud's dark parts stay darker there
than on LOCAL's lower half.

Measured Dec 13 (2x stills against main): 6,300 to 11,600 pixels a window at seed 7's emission,
remnant, reflection and dark clouds and at seed 10's and seed 6's; 0 at seed 7's five clear
stations, and 0 in SIMPLIFIED and RADIANT at all eleven. Cost on the RTX 3070 at seed 7's emission
settlement: the click into PAINTED 4.9 to 5.3 ms on the CPU (4.2 without the cloud), 29 ms more
for the session's first `sky_nebula` material, which LOCAL in the same cloud has already made.
The cloud is in 9 frames (150 to 200 ms) later, one of those frames 27 to 34 ms (RADIANT's 20 to
24), and the window is drawn once more: 1.76 ms on the GPU against 1.01 without the cloud, timed
every frame, though it is drawn only then.

## Dust

Above `func _mote_hidden(at: Vector2) -> bool:`:

Jon saw star dots on the planet outside the Exchange's window (seed 10's system 110, seed 6's 107,
Dec 13), in every style and on main. They were not the window's stars: the window's own picture
had none on its world. They were the room's dust (`ShopScene._draw_glow`, the bench's
`drawMotes`): 60 to 400 one-pixel motes a room, drifting over everything, coloured and lit by the
room's light map, which is pale blue at the glass. Over the dark sky a mote reads as a star. Over
the world it read as a star in front of the planet.

So no mote is drawn where the window shows its world: a pixel the room's view mask marks as
space with this hold (`sees_view`, the mask the light leaves alone, see View not lit: the
openings' holes less the frames, the hold's frame, hook and rope, the counter, what stands in
front and the lamps) that the world covers (`SpaceBackdrop.world_at`, its sphere, rings, moon or
air). Every other mote is drawn as before, so the room and its sky are unchanged, the dust over
the sky and over the furniture in front of the world included, and nothing else moves: a mote is
left out, not moved, and the others keep their rolls. A passing ship crossing the world is in the
view, so a mote over it is left out too.
