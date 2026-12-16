# ShipRoom

## rooms

The ship-select screen stands each manufacturer's three hulls in a room of its own (Jon, Nov 22 to 24, the
approved films in `tk-scratch/shipselect/life2/`): Graevor's Parts depot (`mix18.mp4`), Pyrath's Casting bed
(`show18.mp4`) and the Old hangar (`A16.mp4`), where a locked manufacturer's tarps wait. The rooms replaced the
Shipyard deck's city hall, which the front door had borrowed since Nov 12.

A room is two layers, not one node, because the hulls sit between them: `under` holds the room's picture
and everything behind the stands (the wall's crew, the crane, the furnaces), and `above` holds what passes in
front of the hulls (the front lane, the forklift, the dust) and the room's air (haze, sheen). `YardFront`
puts `under` first, the three stand sets after it, then `above`, the floor's fade, the banners and the blur.
Nothing that can be clicked moves; life only passes behind or in front of it.

The base class draws the port package's static light (`tk-scratch/shipselect/final/PORT.md`, "Lighting"):
`lit = albedo x 2 light x gain`, the emissive over it unlit, sprites and posts lit at their own pixels, hulls
`rgb x (amb + 0.5 L) x rows`. Each room's class (`ShipRoomGraevor`, `ShipRoomPyrath`, `ShipRoomOld`) carries
its film's own light model and life on top.

Over every room's own light sits the rooms' air (Jon's dial page, Dec 4): the lamps' beams in haze, a brushed deck,
dust, steam, embers, sparks, shimmer, shade and mist, one kit for all of them with a room's own numbers
(`RoomAtmos`, `docs/why/RoomAtmos.md`).

A locked manufacturer shows the Old hangar; Pyrath open shows the Casting bed; every other open manufacturer (Graevor, and the
five whose rooms are not drawn yet, which only developer mode opens) shows Graevor's depot.

## contact-shadows

PORT.md's contact shadow, one per post: an ellipse round the feet `rx = half the post + 2 + 3`, `ry = 6`, solid
where `k > 0.35` and ordered-dithered (4x4 Bayer on the frame's grid) in its rim, multiplying what is there by
`1 - 0.5 clip(0.45 + k)`. It only multiplies, so floor lines show through it darkened and are never cut. This
fixed Jon's "weird shadow under stand", a near-rectangular block. It is baked once when the posts are placed and
drawn as a multiply over the room, under the stands.

## posts-sink-into-their-bases

Jon, Nov 24: "Launching from the ship picker makes the stands go through the floor." LAUNCH sank the picked
berth's posts 52 rows (`ShipLift.SINK_PX`, from 0.7 s over 0.8 s). Each post was one `TextureRect` meant to be
cut at its feet by shrinking its height under `clip_contents`, but a `TextureRect`'s minimum size is its
texture's (`EXPAND_KEEP_SIZE`), so the height never shrank: the whole post, bolted base and all, slid down past
the floor row, over the floor's fade and the band.

A first fix cut each post at its feet and sank it its whole height into a slot that opened in the floor. Jon then
asked for less: "sink only a little", and "the bases must not move". Each room's post picture (Graevor's, Pyrath's,
the Old hangar's) ends in the same 18 rows: the bolted plate and the housing the column stands in (`POST_BASE`).
So a post is two pieces now, each an `AtlasTexture` of its own rows drawn at their size (`EXPAND_IGNORE_SIZE`):

- **The base** stays on its feet, never moving, drawn over the column.
- **The saddle and column** sink `ShipLift.SINK_ROWS` (12) on the lift's beat (`YardStands.sunk_post`, shared with the deck), drawing only their
  rows above the base's top, like a ram going down into its housing. Nothing of them is drawn inside the base or
  below the floor, clip or not.

The contact shadows stay as they were. Every room's launch goes through `YardFront.lift_off`, so Graevor's and
Pyrath's are the same; the Old hangar has no launch but builds its posts the same way. `ShipLiftTest` checks every
frame of a launch: the columns sink 12 rows, never draw a row into a base, and the bases never move.

## posts-clear-the-guns

PORT.md's stand rule (Jon, Nov 22: "The stands go through the guns?" and "Why are the clamps over the ship?").
The old fixed `CENTRE +- APART/2` posts ran straight through the belly guns (the mining laser under the Graevor
light, medium and heavy). Now:

1. The belly guns are the launch kit's gun pixels that hang below the body's median underside less 6 rows, each
   run of four columns or more, plus 3 px each side.
2. A post (39 px, centred) may stand at a column only when its whole width clears every span, the hull alone has
   an underside over all 17 columns of its +-8 (their median is its seat), and it is 12 px inside the hull's ends.
3. Of the clear pairs at least 80 % of the berth's old spread apart (and not touching), the one that moves least
   from the old posts wins. Both posts are level: their top is the higher of the two seats less the tuck (3; the
   Old hangar's 4), so the top rows hide behind the belly and the hull rests on them.
4. A post is rebuilt to its height from the room's tallest: its top 41 rows (saddle, cradle) kept, the shaft cut
   or row 47 repeated.
5. The posts draw behind the hull, never over it, with a 1 px dark line (x0.45) on the post's pixels in the first
   row under the hull with its kit, so the cradle reads as holding it. Saddle rows over the hull read as grey clamps
   pasted on its side at game scale.

Where no level pair clears the guns, a post may stand behind a belly gun (Jon, Dec 1, on Orvaken's light and
medium with his mounts: "Can we have it so the guns go over the stands? Like the ship sits on a stand on a solid
hull and the guns hang down"). The clear search runs first, so every hull with a clear level pair keeps its posts;
only then are columns under a gun allowed, still seated on the hull's own underside (the hull's pixels, never the
gun's), level within 15 rows, 80 % of the spread, 12 px in. The gun is the view's child and the view draws after
the posts, so the gun hangs in front of the post; no contact line is drawn where a gun hangs below the hull.
No pair at all is an error that names the hull and the span (the posts stand at the old spots only so the screen
still draws). A tarp is measured the same way with no guns, on the tarps' shared underside
(`tarps-share-their-posts`).
Graevor's launch kit gives heavy 377/521 top 258, light 128/266 top 278, medium 696/783 top 284 (PORT.md's table).

## posts-by-hand

Jon, Dec 15, on the Orvaken room after the Breaker was cut to 302 px: "the stands need to be better placed on the
heavy ship. The medium ship stands can also be more evenly distributed. The right one is too far to the right."
The rule's flat-hull preference had stood the heavy at its very ends (382 under the engine block, 613 under the
nose ring) and the medium's right post under its nose (880), 22 in from the end against the left post's 70.
`YardStandSet.BY_HAND` sets each post's middle in columns from the hull's left end, for Orvaken's heavy
(62 and 240: 392 and 570 in the room, 62 and 61 in from the ends, both clear of the belly gun) and medium (70
and 178: 722 and 830, 70 in from each end; the right post stands behind the belly gun, as the Dec 1 ruling
allows). The left post is where the rule had it, beside the welder's lift. Everything else is the rule's: the
top is the higher seat less the tuck, the posts draw behind the hull and its guns, and a column where a post
would not seat on the hull falls back to the rule. Every other hull, and both of Orvaken's in a tarp, stand
by the rule as before; the light kept its posts. YardSeatTest holds the hand posts to the same checks as the
rule's (seated, level within 15 rows, the lit lip on the hull, 80 % of the spread, behind a gun drawn behind it).

## tarps-share-their-posts

Jon, Dec 10: "The ships under the tarps are exactly the same, so the stands should be exactly the same." Every
locked or unmade manufacturer's tarps hang in the Old hangar, each placed the same way (its art's middle on the
berth, its hem over the stand tops), but each manufacturer's drape is its own picture, so the posts, measured off
each tarp's own underside, stood somewhere else for every manufacturer. Now the posts of a weight are placed by the
same rule on one underside shared by every manufacturer's tarp of that weight (`YardStandSet.tarps_under`): a
column counts only where every tarp has cloth, and its row is the highest hem there. The rule then picks one pair
for all of them, and since a post's top is that highest hem less the tuck, every tarp's cloth reaches it: a drape
that hangs lower covers more of the post, and none leaves air over it. The tarps themselves do not move. The open
rooms (Graevor, Pyrath, Orvaken) keep their own posts, measured off each hull (Jon: "I like the default stands for
the unlocked manufacturers as they are").

## fade-into-the-band

Jon, Nov 24: "I like how the scene fades into the bottom panel gradually like in the solari", then "the light
to dark transition can be smoother". The floor runs on under the band (there is no panel) and blends toward the
band's colour from row 372 to the frame's foot in 12 flat steps, each a twelfth more, with the first two rows of
each step a checkerboard of it and the one above, so no boundary reads as a line. It only ever grows down the
frame, and the last step is the band's colour. Each room has its own near-black (Graevor 14,16,22; Pyrath 12,8,6;
the Old hangar 9,8,7). This replaced the old 40-row fall to 8 % black, which sat the band on a slab with a hard
top. Life and light dim under it with the floor, so a lamp that goes out leaves no edge at the fade
(the Old hangar's A16 and A17).

## banners

Jon, Nov 24, on the rooms' films: "what's up with the flags? why do they have a weird thing behind them?",
"The banners still have weird artifacts on them", "The animation for the banners can be smoother", "The
Thalpyr banner could be a brighter colour" and, of Graevor's, "like the gray and orange".

The cloth is drawn in code (`life2/bandfix.py`): three flat field bands (head rows 0-21, mid 22-85, the shaded
foot 86-99), the emblem, and a 1 px ink outline round the silhouette, the forked foot included, never a lit
fold pattern or anything behind it. Graevor's is a mid steel-grey (#7e848e, #6a707a, #565a62) with its name and
emblem in its hull-stripe orange #e0882e, a thin orange trim just inside the forked foot, outline #14161a.
Pyrath's is a rich amber (#eca034, #d68c2a, #b27020) with dark ink #2c1a0c, outline #28160a: the brightest cloth
in every room. The ??? cloths keep the films' dark tones. The five manufacturers not redrawn yet (developer mode only)
take their own field in the same three bands.

The cloth now hangs and moves as Jon's banner page's cloth simulation (Nov 24: "The movement is PERFECT"), on the
GPU, lit by each room's own lamps and throwing its shadow on the wall: `docs/why/YardBanner.md`. The travelling
wave and its fixed rod are gone.

## berths-make-room

Jon, Nov 29, on Orvaken's set: "I think the heavy might be too big for the ship selection room? They
also not on the stands correctly." The berths (`CENTRE`, PORT.md) were laid out for Graevor's and
Pyrath's heavies, about 300 px of pixels; Orvaken's heavy ran 362 with its magnet out front (302 since Dec 15), so
centred on its berth it reached 3 px into the light's and 10 into the medium's, and its front post
stood at the medium's back. No hull is scaled in a room (a fraction of a pixel-art hull is a blur),
so the room makes room instead: `ShipRoom.berths` keeps every hull's pixels GAP (14 px) from its
neighbours' and EDGE (10) from the picture's edge by stepping the light left and the medium right,
and the heavy only when an edge stops them. Graevor's and Pyrath's sets already clear it and stand
where they did. The posts' old spread moves with the berth. `YardSeatTest` box-tests every
startable manufacturer's set: no two hulls, no hull and another set's posts, nothing past an edge.

## seated-on-solid-hull

Jon, Nov 29: "The ships aren't on the stands correctly." Orvaken's heavy stood 20 px above its
posts: a post seats on the hull's underside over its column, and that was the lowest opaque pixel,
which under the heavy's back end is a loop of cable hanging well below the hull. A hull's underside
for its posts is now its solid hull's (`YardStandSet.SOLID`): the lowest row of a run at least six
rows tall, so a cable or a thin loop never holds a hull up off its cradle. Where the pair can be
found there, posts stand under flat hull, the undersides over a post's 17 columns within ten rows
(`FLAT`). Graevor's and Pyrath's posts are where they were (PORT.md's measured posts still hold).
`YardSeatTest` measures every manufacturer's hulls off the pixels: over each post's middle, no air
between its cradle's top and the solid hull. A pick does not move a hull, so picked and unpicked
stand the same.

## the-lit-lip-meets-the-hull

Then, measured (Jon, Nov 29, again: "The ships aren't on the stands correctly"): every post's
cradle did touch its hull, on every manufacturer, Graevor's and Pyrath's included. But a post's top
17 rows are a dark steel pad, and with PORT.md's tuck of 3 rows (Old's 4) up to 14 of them showed
under a hull's belly: at game scale, against the dark floor, the pad read as air, and the hull as
floating over the post's lit collar. So the tuck is now the pad down to its lit lip, read off each
room's own post art by `art/tools/room_stands.py` into the room's `stands.json` (`post_lip`: the pad
is the top rows down to the post's narrow neck, the lip its brightest rows; baked, because an exported
build reads its pictures through the importer and a headless run gets no pixels at all, and
`unit_rooms` checks the data against the art), 11 rows in all three rooms: the dark pad sits behind the hull and the lit lip is
the first thing under it. The posts stand where they did, 8 rows taller. `YardSeatTest` measures
from the lit lip: over each post's middle, no air between it and the hull's solid underside.
PORT.md's measured stand tops (Graevor heavy 255, light 285, medium 288) are 8 rows higher now.

## posts-about-level

Jon, Nov 29, on Orvaken's light: "I don't like how uneven the stands are... it just feels weird."
The pair nearest the berth's old posts stood one post under the light's engine block and one under
its spike, 52 rows higher: one short stand, one tall. A pair's two seats are now kept within LEVEL
(15) rows of each other where any clear pair allows it, the widest any approved Graevor or Pyrath set
has (Graevor's light, 296 and 281); only where none does is any clear pair taken. Every approved set
already stood within it, so none moved. `YardSeatTest` holds every hull to the bound.

## kept-for-the-session

Jon, Dec 9: "lags a TON when loading a new manufacturer the first time". Each time a banner's click
changed rooms, the room was built again: 30 to 200 ms of loading its pictures, reading its JSON and
building its life and air (Orvaken's hook line alone about 90 ms), on the click. Now each room is built
once a session (`ShipRoom.kept`, keyed by GRAPHICS LOW and the air's switch, which its build reads) and
parked when another room shows, its nodes out of the tree, so a parked room neither ticks nor draws.
Shown again, it goes on from its own clock where it was left instead of from its first frame; its
pick light is let go when it is parked. `YardAhead` builds each room the hull pick can show behind
the title, so a first click builds none either. Kept, the three rooms off the screen hold about
18 MB of memory and 62 MB of video memory (`YardLagBench`, Dec 9), about 6 and 21 MB a room.

## the-grade-rises-with-the-hull

Jon, Dec 10, on LAUNCH from the hull pick: "There is a weird horizontal line (shadow?) on the ship as it is
taking off from the ship selection screen? Weird." Every room grades a hull's light from its top row to its foot
(`rows`, and Graevor's `li`), and those rows were set once, in the frame, when the hulls were placed. Graevor's grade
is the film's hull light: full to 42 % of the way down, a half step, then the belly's shade at 0.3, stepped hard.
Lifting, the hull moved and its rows did not, so the step stayed in the room and the hull rose through it: a dark
band across the whole hull that slid down it as it climbed. Measured on LAUNCH stills of all nine sets (Graevor,
Pyrath, Orvaken, each weight): Graevor's three showed the line; Pyrath's and Orvaken's grades are smooth, so their
hulls only brightened toward the belly as they rose, with no line.

The fix keeps every grade as it was at rest and moves its rows with the hull: `YardFront.lift_off` tells the room
where the hull is each frame, its lift and the screen's shake (`ShipRoom.hull_moved`), and the room shifts the rows
it read off the hull when it was placed (`rows`; Graevor's `li` on the view and its guns; Pyrath's `hull_box`) by
that offset. Graevor's finish (`ship_room_graevor_post.gdshader`) had the same fault in its haze and deck sheen: their
map (`air1`) was baked with the hulls at rest cut out of the haze, so a rising hull's top went into the far wall's
thick haze at the wall's foot and greyed above a line. The launched hull's pixels (a mask of the hull and its guns,
built on its first frame off the posts) now read that map where they stood. Room light that belongs to the room
(the lamps' cones, the berth lamps' light map, the moving lights) stays in the room, as before, and the hull
passes through it. `ShipLiftTest` checks every frame of a launch that the rows the hull is lit over, and Graevor's
finish's offset, are where the hull is.

At rest nothing changed: every offset is 0 until the lift moves the hull. The grade's own step (Graevor's hard half
step 42 % of the way down) is the film's look at rest and now rides on the hull as it leaves.

## walkers-glide

Jon, Dec 10: "The framerate of people walking between Korvan, Solari, and Probate ship selection screens...
doesn't seem the same? Probate is HELLA smooth, while Solari and Korvan is kinda jittery."

All three rooms draw their people on a 30 fps clock (Graevor's film frame, Orvaken's mock frame; Pyrath every
frame), so the clock was not it. The walk was. Graevor's and Pyrath's walkers (`ShipRoomGraevorLife.Walker`,
`ShipRoomPyrathCrew.walker_at` and its plate handlers' `_walk`, Graevor's courier) kept their films' "feet
planted" rule: the body moved only when the pose changed, a whole `advance` (1.5 to 3.75 px) at a time, about
five times a second, and stood still in between. Orvaken's carrier and lamp tech glide: the body goes a pixel at
a time at its pace, and only the pose steps by distance. Now every walker glides; the pose still changes once per
`advance`, so the stride's rate is the films' own.

`YardWalkTest` follows every walker as it is drawn (`ShipRoom.walk_trace`), 30 s a room at 60 fps. Before:
Graevor 5.8 moves a second of 1.9 px, 406 jumps and 2,079 stalled frames over 99 walker-seconds; Pyrath 5.2 moves
a second of 1.8 px, 686 jumps and 4,234 stalled frames over 221; Orvaken 24.9 moves a second of 1 px, none. After:
every room moves a pixel at a time (Graevor 11.2, Pyrath 9.4 moves a second), no jumps, no stalls. A jump is a move
of more than a pixel that could have been made a pixel at a time; a stalled frame is one on which steady motion
between two moves would already have moved the walker a pixel.

Pyrath's lamp tech shines only standing at his three spots: gliding, he passes within half a pixel of one
mid-walk, so `Pose.walk` says he is walking and the beam waits.

## stood-once

Jon, Dec 10: "Swapping between C B A S hulls in the ship selection screen causes a LOT of lag for a
second." Developer mode's grade chips stand the banner's three hulls again at the new grade
(`ChassisSelect._pick_tier`, `YardFront.show_set`). Timed windowed on the PC (`YardLagBench grades
parts`), a grade's first click on a banner baked its three pictures on the main thread, as only the
grade shown first was baked ahead: Graevor's B 1.4 to 2.0 s, Pyrath's B 4.0 to 4.6 s, Orvaken's B 1.9
to 2.2 s. A grade seen before still cost 45 to 110 ms on one frame: each hull's launch kit fitted on
`Run` again with every listener of `Sig` hearing it (about 20 ms), each set's posts searched for
again (13 to 20 ms for the three), the posts' contact shadows and the room's own placing baked again
(4 to 16 ms, Orvaken's hull mask the most), then the picked ship refitted (10 to 15 ms, most of it
the HUD bar redrawing twice) and the band rebuilt (about 10 ms).

Now every grade's hulls bake on workers behind the hall (docs/why/ChassisSelect.md#hulls-baked-ahead).
A hall keeps its kits (`YardFront._kit`), fitted with `Sig` quiet: the ship it was is the ship it is
once the fit is put back, so nothing needs to hear it. A set keeps what standing a hull works out
(`YardStandSet.stood`: belly guns, posts and their pictures, the caster for the air) by what that
work reads (the room, the berth, the hull's pixels and its guns'), and a room keeps its contact
shadows and Orvaken its placing by the three sets' keys (`ShipRoom.sets_key`); the keys are what the
work reads, not the grade, and they live for the session, so nothing kept can go stale. Once a
banner's grades are baked, the hall stands each one off the screen while it idles (`YardFront.warm_step`):
from half a second after the last click, a hull every fourth frame, so the frames it costs are spread
thin and never a click's, and even a chip's first click finds its grade kept. The picked ship's refit and the
band follow on the next two frames, not the click's.

`YardLagBench grades`, windowed on the PC, median of three runs each: a grade's first click went from
1.3 to 4.6 s to 6 to 12 ms of work, and its worst frame from 1.3 to 4.6 s to 12 to 38 ms; a switch
with a hull picked from 77 to 130 ms to 22 to 44 ms. What is left is the refit's HUD bar (about 7 ms)
and the band (about 5 ms), each on its own frame, over the room's own frame (Pyrath's is 12 ms and
more). The kept work costs Graevor's and Orvaken's halls nothing after the click; the warming adds 5 to
10 ms (a hull's posts worked out) to one frame in four for a second or two after a banner shows, in
developer mode only.
