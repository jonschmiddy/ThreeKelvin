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
  middle the window's and its size as on LOCAL's screen.
- RADIANT is the one light (`sky_repaint`): the core where LOCAL puts it (3000 px from the star,
  toward the galaxy's middle), the key centred on the window, the void the window's own.

The sun and the world are drawn over the pass (`SpaceBackdrop.md#layers`), so the world baked one
room pixel a pixel is the same in all three, as LOCAL's passes never repaint a world either.
Both passes were written for the 480 x 270 game screen; their grid (`blocks`) and middle (`mid`)
are now uniforms with those values as defaults, so LOCAL, the map and the chart draw as before.
A style change (`Sig.render_style_changed`) rebuilds only the pass and draws the window once more;
the world is not baked again.

What each shows, measured Dec 13 on seed 7's Exchanges (960 x 540 stills against SIMPLIFIED):
PAINTED changes 6,200 to 14,800 pixels a window, the navy void, B's star colours and, in a calm
sky, the band. RADIANT changes 6 to 23: a window holds ten to twenty one-pixel stars and no gas,
so the one light only makes those stars paler and brighter. It carries over and barely shows.
RADIANT's other half at LOCAL, `RadiantGlow`, was tried on the window too (5,737 pixels, unseen
at 4x) and left out. What would show is the world lit as RADIANT lights LOCAL's worlds, a new
look for the bake, so it waits for Jon's pick. SIMPLIFIED is pixel-equal to the sky before.

Cost (RTX 3070, timed one draw at a time): the window is drawn once per room or style change and
never again, so nothing is paid a frame. That one draw is 0.07 ms on the GPU in SIMPLIFIED,
0.29 in RADIANT and 0.55 in PAINTED (three viewports). Making PAINTED's pass is 3.6 ms on the
CPU, 8.7 the first time in a session, nearly all of it its two room-sized viewports; RADIANT's
0.4. Ahead of a ride (`load_plate_ahead`) the pass is a step of its own once the bake is in,
like the shop's plate load: one piece, so it may run past `RoomsAhead.STEP_US`, on a room no
one is looking at.

## Radiant takes

Above `static func radiant_take() -> String:` (`WindowSky`):

RADIANT's pass alone changed 6 to 23 pixels a window, so the window read as SIMPLIFIED's and did
not yet "match the renderer". Three takes for Jon to pick from, behind `-- windowradiant=A|B|C`
(none given: "off", the pass above). Each borrows one thing RADIANT already shows on LOCAL and the
window lacked; each is drawn once, as the window is.

- A, the world lit as RADIANT lights LOCAL's (`SpaceBackdrop.md#radiant-light`): light from a
  little behind, a hard terminator, a violet night with a backlit rim. In the bake, so a switch to
  or from it while docked bakes the world again (40 to 79 ms on the RTX 3070, in the click). Seen
  in every Exchange with a world: 2,500 to 3,700 pixels on seed 7's capital and settlement.
- B, LOCAL's far sky behind the glass (`local_far`, as `NavField` draws it): the run's field of
  stars at LOCAL's rest and, in a clear sky, the galaxy's band as a crowd of faint stars, a game
  pixel a room pixel, the one light over them. Its grid is the window's (`blocks`, `block_px`;
  LOCAL's 480 x 270 of 2 the defaults). Seen where the band crosses the glass (14,500 pixels on
  the capital); in a cloud LOCAL's sky has no band and the field is sparse (93 on the settlement).
- C, the cloud the system sits in, as LOCAL draws it in RADIANT (`sky_nebula`, its field baked by
  `SkyBake.field` as LOCAL bakes it, over six frames), lit from the window's star with LOCAL's rest
  values, the one light over it. Shown once its field is in (105 to 145 ms after the window). The
  strongest of the three where there is a cloud (9,900 pixels on the settlement), nothing in a
  clear sky, and seed 7's systems 0 to 39 are all clear.

LOCAL's grade and palette cut, which LOCAL runs before the one light, are not run in the window.
The one draw on the GPU: about 0.3 ms off and A, 0.9 B, 0.55 C in a cloud.
