# YardBanner

The ship-select screen's seven banners. `YardBanner` is each one's click target and its flat cloth; `YardCloth`
hangs and moves all seven; `YardClothAir` is what moves them, `YardClothLight` the rooms' light on them,
`YardClothMesh` their meshes and uniforms, `YardClothTex` the cloth's material. The source is Jon's banner page
(Nov 24, `bananim/wow_src_v1_canvas.html`, copied with its tools to `tk-scratch/shipselect/port/banner/ref/`):
"THIS IS EXACTLY WHAT I WANTED ... The movement is PERFECT".

## cloth

The flat cloth is built in code as the final banner page builds it (`bananim/make_cloths.py`, Jon Nov 24): three
flat lighting bands (head rows 0-21 lifted 15 % but at most 22 a channel, the body, the foot 86-99 at 82 %), the
emblem from `EMBLEM` in the manufacturer's colour, the name (or the ??? marks) in the pixel font, a 1 px outline
round the silhouette with its foot (`#feet`; the page's was the forked guidon). Graevor's and Pyrath's keep their own tones, outline and Graevor's trim
(`MANUFACTURER_CLOTH`); the other five take their field as the cloth, their colour as the mark and an outline at
20 % of the field, and on a light field (Elitaris's, Vitrene's: the three channels over 1.76 x 255) the name is dark
ink (34,24,14) while the emblem keeps the manufacturer's colour. The ??? cloth (Jon: dark grey main, light grey
accent) is `LOCKED_FIELD` #262830 in the same bands with an outline at 35 % and both ??? marks light grey
#a8adb8. The words are drawn into the cloth (`YardClothTex.word`, from the font's own glyph images, so it works
headless too), because the cloth bends and the marks bend with it. Every flat cloth comes out pixel for pixel the
page's (`ref/cmp_tex2.py`). Every ??? cloth of one foot is the same cloth, built once a session (`cloth_key`, `#feet`).

The click target did not change: the cloth at rest, its foot and all (`on_cloth`, `_has_point`), at the same
rect, with the tooltip and the hover ring. The moving picture never moves what can be clicked. The old travelling
wave (`_wave`, `WAVE_*`) is gone with the old drawing. The hover's 1.18 brightening went too: the cloth's light is
now the room's stepped light, and a flat multiply over it broke the steps; the ring and the cloth's own shove when
the pointer comes onto it are the hover.

## material

Tapestry (Jon, Nov 24: of canvas, felt, silk, oilcloth and tapestry). `YardClothTex.make(src, key)` turns the flat
cloth into what hangs, so another material would go in at that one function. It is the page's `prepTex` tapestry
branch line for line: each row's commonest colour is its field; a pixel is the outline within one of a hole, a
painted mark otherwise when it is not the field; the field (x0.9) carries the manufacturer's damask tone on tone
from six rows down and five in (`PATTERNS`: Graevor's stacked chevrons, Pyrath's four-point stars in half-offset
rows, the ???'s faint twill, Orvaken's stencilled claim diamond, Rasken's paired forward slashes, Elitaris's fine
lozenge with a centre stitch, Heskard's hive cells, Vitrene's its emblem shrunk to an 8 x 8 tile by the page's rule);
the rod sleeve is darker (rows 0-3 x0.8, the seam x0.66); two and three pixels in from the edge runs a two-tone
border in the manufacturer's accent (`ACCENT`: Graevor #e0882e / #96561a, Pyrath #b8401a / #76260e, Orvaken
verdigris, Rasken red, Elitaris claret, Heskard cyan, Vitrene green, the ??? light grey); the field under a mark sits
in (x0.82); the whole field is saturated x1.12; a short fringe hangs off the fork's edge every other column in the
accent's dark tone (it is texture, so it moves with the grid); the marks are embroidered (a satin stitch, a lighter
stitch along the top of each broad mark). The border and fringe are accent threads: they glint and carry their own
colour as the rim's. Bytes are stored as the page's Uint8ClampedArray stores them (half to even), and its hash is
the page's, JavaScript's 32-bit arithmetic and its one double product included. Each cloth is baked once a session
(`YardClothMesh.made`, about 25 ms a cloth), never per frame.

Tapestry also takes light its own way (the page's MATS.tapestry): folds read x1.8 deeper, every light wraps 0.15
further (at most 0.9), the cloth's stepped brightness goes through a 1.05 power (a mark's whole steps do not), and
a mark or an accent thread glints past 0.05, the thread toward warm white.

## light

Each room's lights are the page's ROOMS, placed where the room shows their sources over the whole hall rather
than the page's 304 px strip: Graevor's ceiling cone lamps at its top tubes' centres (x 22 to 919, y 13, z 22) and
the cool rim light; Pyrath's furnace rings behind every tap (`ShipRoomPyrathCycle.TAPS`, y 100-102, z -16, each
with its own flicker phase) and the floor's bounce; the Old hangar's sodium lamp at (480, 24, 16) (483 until Dec 8, `centred`). The exposure
puts the brightest of all seven banners' faces at the room's level, as the page does over its three, so each
room's look holds. Each banner throws its shadow from its nearest shadow lamp, as strong as that lamp is there
(Pyrath's, with none in front, a soft contact shadow), and its rig takes the light at its rod.

Two things follow the room where the page had none: the Old hangar's lamp fails with the room's own lamp
(`ShipRoomOld.lamp_at`), so the banners go dark when it does instead of glowing under a dead lamp, and a launch's
stutter (`ShipRoom.lamp_k`) takes every lamp.

## gpu

The page's cloth is a 13 x 25 Verlet grid (`HS` 1/120 s, damping 0.996 a step, gravity 560): the slack across
the lower cloth, the stiff head, the forked foot's two free flaps and the centre strand (each foot's own cuts since
Dec 9, `#feet`), shear and bend springs,
six Gauss-Seidel sweeps, the tethers from the rod and the wall 8 px behind. Seven of them at 120 Hz is about
1900 constraints x 6 sweeps x 7 x 120 a second: some 20 ms a step a banner in GDScript, so it runs on the GPU.
The renderer is gl_compatibility (no compute), so the state is a 78 x 175 viewport that is never cleared, one
texel a value (Px Py Pz Ox Oy Oz of each node, 24-bit fixed point in RGB, 1/32768 px; RGBA16F is too coarse for
Verlet's velocities), and each pass is a ColorRect that reads the state as the screen texture after a
BackBufferCopy and writes it back. A frame's passes: one that puts the bake in where nothing is written yet, then
per step an integration (the page's forces, uniforms from `YardClothAir`; the rod's swing from the cloth's moment
in one texel a banner) and 14 relaxation passes, the last with the tethers and the wall.

Gauss-Seidel cannot run in parallel, so the GPU relaxes every constraint at once (Jacobi): each node moves by 0.55
x the sum of its constraints' corrections. Measured on the page's own scene (`ref/tune.py`: the hang, a sweep, a
click, a slow drag, the stir): 14 passes at 0.55 hang and swing within 0.18 px RMS (worst 1.8 px in a push) of the
page's six sweeps in its calm air and 0.23 px (worst 1.7) in its breezy one, with the same frame-to-frame jitter;
above 0.6 it chatters, at 0.8 it blows up. The game's GPU
cloth against the page's code running that same solver (`ref/sheet.py`, the GPU state read back) is 0.02-0.15 px
RMS over 20 s of pointer and stir: float32 against doubles.

The page builds its springs with one quirk kept: its shear loop runs one past the grid's right edge and wraps, so
each row's left and right edges are tied across (rest length the row's width, the shear's stiffness). It is part
of how the approved cloth holds its width and its fork, so the shader keeps it, but not across a foot's cut (`#feet`).

Two bugs found on the way: the fixed point must round half to even before the offset (adding 256 first rounds the
negative values to a finer grid and then up, which drifted every cloth 0.4 px toward you in a second); and the
bake comes in by its own pass each frame, because a screen texture cannot be passed into a shader function in
Godot, so the integration cannot read "the state or the bake" through one.

The steps are whole 1/120 s steps on the cloth's own clock (process time), at most four a frame: two at 60 fps,
four in a `--fixed-fps 30` film, so films run at true speed with the page's step. The page hangs its cloths 3 s
before its first frame; the game starts from that hang, baked by the page's code with the GPU's solver
(`ref/bake.py` -> `banner/hung.png`), at the page's tSim of 3 s. Headless (the tests) there is no renderer: the
banners keep their click targets and the cloth hangs at rest. Cost, measured (`ShipRoomShot perf=1`, RTX 3070,
the window at 72 fps): `YardCloth._process` 0.03 ms; render CPU 0.19 ms (state), 0.10 (lit), 0.08 (wall); GPU
0.21, 0.06 and 0.56 ms. Nothing is built per frame.

## pointer

`YardClothAir` is the page's wind, stir and pointer on the game's seven banners. Each banner's lean and turn
period and phase and fold phase are the page's seven-banner hall's (its MAKERS7: lean 8.3 s + (1.37 i mod 2.6),
turn 6.4 s + (0.97 i mod 2.5)). The air is the page's breezy (Jon, Nov 24: lean 76, twist 12, fold 48, breeze 21,
gust 1). The gust walks the hall banner to banner, left to right, at the page's 70 px/s from the page strip's left
edge (frame x 102, 18 px left of the first banner; 108 until the row moved on Dec 8), and lets go once it is past the seventh banner, not the page's third (8 s plus 6.4 s). The pointer is the page's: a shove the way the hand was moving on coming onto a banner (1.2 +
speed/70 up to 3.8, dying over 0.35 s), a continued push while it moves (0.12 + speed/90 up to 3.1, radius 18),
a click a straight-in push (2.4); its speed is smoothed over its moves on the cloth's clock, so a film's pushed
events move the cloth as a hand does. A click pushes only inside the banner's box (the page's strip was only the
gantry, so it pushed the column). With nobody pointing for 5 s a stir sweeps across one banner over 1.8 s every 7
to 12 s, the banners in turn. Its random is a seeded MINSTD shared with the reference, so a film is the same
every run and lies beside the page's code frame for frame.

## pixels

The game draws at 1x and the shell scales it, so the cloth is drawn into its own 1x viewports and shown nearest:
the lit cloth is an orthographic 3D render (960 x 320: the lit cloth over the field colour each pixel shows),
depth-tested as the page's z-buffer is, the cloth's texture nearest; each fragment is the page's lightAt (the
room's lights summed, its brightness stepped in 0.1 steps with a narrow Bayer band at each step on the frame's
grid, whole steps on a painted mark so it never speckles, folds read deeper x2, the glint on a mark). The shown
picture (`yard_cloth_show`) adds the rims (the outermost edge pixel whole, the one inside it half and dithered,
stepped in quarters, in the row's field colour), the rig (chains leaning with the rod on fixed mounts, the rod
with its bent ends, swung up to 1.6 px, in its light) and the hover ring, where the banners always were in
`YardFront`. The shadow is a 960 x 208 mask (the wall to its foot: the page's strip cut it at row 160) of the
cloth, rod and chains thrown onto the wall, multiplied into the room with a dithered penumbra as the last thing
in the room's `under`, under everything that is not the wall.

## old-lamp-behind

Jon, Dec 5, on the Old hangar with the rooms' air: "The lamp is shown BEHIND the flag. Why is it casting a shadow
of the flag on the back wall?" (his first Cathedral note, "Old hangar lights going behind", was the same). The
banner page placed the sodium lamp 16 px in front of the banners (`SODIUM`'s z) and threw each banner's shadow
from it onto the wall, but the room draws the lamp behind the middle banner: the banner covers it. A caster only
shadows what is farther from its lamp, and with the lamp behind the banners their shadows would fall forward,
over their tops and out into the hall, onto nothing the room shows. So the Old hangar's banners throw no wall
shadow (`L.shadow` false; `fit` picks no shadow light). Their faces keep the lamp's light as before. Graevor's
ceiling tubes hang above the banners' rods and Pyrath's taps glow in the wall behind them (Pyrath has the soft
contact shadow only), so neither changes. The rooms' air (`RoomAtmos`) never casts a banner: its casters are the
stand sets, each shadowing only what lies past it from its lamp.

## centred

Jon, Dec 8, on the locked hall: "The banners are not centered...or the lamp isn't centered." The banners hung 112
px apart from x 126 (the W2 v10 mock's `BANNER_X`, made for 50 px cloths), so the row's middle was x 486, six frame
px (12 screen px at 1080p) right of the frame's 480; the Old hangar's lamp hung at 483, three px left of RASKEN's
middle. The row is now 120 + 112 i: still 112 apart, its middle (RASKEN's, x 456 to 504) on 480. The shell scales
the 960 x 540 frame by a whole number and centres it (`GameShell._fit`), so the row is centred on the screen at every
window size, up to the shell's half-pixel rounding. The lamp moved to 480 with it (`ShipRoomOld.md#centred`). What
follows the row reads it from `BANNER_X` (the cloth's meshes, the shown picture's banner per column, the gust's
start 18 px left of the first banner, the lights' fit). `YardBannerTest` checks the spacing, the centring and the
lamp over the middle banner.

## rig-light

Jon, Dec 8: "When the light goes off, the strings holding the redline banner are still lit." The cloth took each
light at its level every frame (`lv`, the Old hangar's lamp failing with the room's, a furnace's flicker, a launch's
stutter), but the rig (the chains and the rod) took the page's setRoom light once, every light steady
(`YardClothLight.fit`'s `rig`), so RASKEN's chains under the sodium lamp stayed lit through every outage. The rig's
light is now worked out each frame from the same levels (`YardCloth.levels`, `YardClothLight.rig_at`), still exposed
and stepped in tenths, and sent only when a step changes: with the lamp out every banner's rig takes the room's
ambient alone, as dark as the rest, and it follows the lamp through each flicker and stutter back on.
`YardBannerTest` checks it over the lamp's whole 30 s cycle.

## chains

Jon, Dec 8: "The strings holding up the banners do not go all the way to the ceiling." The page's strip had a
gantry at row 18 (`YardBanner.TRUSS_Y`) for the chains to hang from; no room draws it, so they ended in mid-air 16
rows over the rod. They now run up from the rod to the room's ceiling (`ShipRoom.banner_top`): the frame's top in
the Old hangar, Pyrath's casting bed and Orvaken's line (their lamps' cords run off the top of the frame too), and
the underside of Graevor's ceiling beam (row 9, `ShipRoomGraevor.BEAM_FOOT`). Each chain still leans with the rod's
swing, the whole swing at the rod and none at its top, and its shadow on the wall runs as high
(`yard_cloth_wall`'s chains are rows 0-33, the ones over the ceiling left out).

## feet

Jon, Dec 9, asked whether each manufacturer's banner could carry who they are in its shape, then: "Can we have
the tails move separately?" Each manufacturer has its own foot (`YardFeet.FOOT`), each from its world, all Jon's
picks: Graevor the page's navy guidon, its fork's two tails now free; Pyrath one ray of its star; Orvaken frayed
salvage strips, deep rips whose ends run out into threads ("I want more tattered"); Rasken a raked slant; Elitaris
a hem dipping to a shallow point, a corded tassel at each corner and at the point; Heskard a swarm of four tails;
Vitrene a bite taken out (the clause about feeding a hull). A locked ??? banner keeps its manufacturer's foot in
grey (Jon: "locked banners keep their manufacturer's shape in grey! that would be cool"). Each foot stays below
row 74, so the name and the emblem are whole on every banner (a cut through the middle would fight the emblem on
a 48 px cloth). A rip without a cut is only the mask's: the cloth's links run under it, so it moves with its cloth.

**Elitaris's tassels** are painted threads, not cloth (`YardFeet.thread`, `YardClothTex._threads`): drawn as cloth
pixels, the cords barely showed and three stiff whitish cones floated under the hem, tied to nothing. Now a cord
in Elitaris's wine accent, a knot's head and collar, then a skirt full for four rows that parts into threads, the
knots and skirts in its emblem's gold, which reads richer on the cream field than white; ???'s greys when locked.
A foot with threads gets no plain fringe under them. Each tassel hangs on its own tail (the hem's cuts), so it
lags and swings with its corner.

**The silhouette** (`YardFeet.inside`, one mask a foot, built once a session) is what every picture of the banner
reads: the flat cloth, its outline and Graevor's trim (`YardBanner`), the click area (`on_cloth`, so the moving
picture still never moves what can be clicked), the material's border and fringe (`YardClothTex`, whose fringe
starts at row 60 rather than the page's 86 so a higher foot has one; the guidon has no edge above 90, so its cloth
is the page's), and through the atlas's alpha the lit cloth, the rims and the hover ring (`yard_cloth_show`, from
what was drawn) and the wall's shadow. The atlas has one 48 px slot a banner, so seven banners always fit:
`cloth_key` is the manufacturer (or ???) and the foot, so each locked manufacturer's grey cloth is its own, made
once a session like the rest.

**The tails.** A mask alone would move a deep fork's two tails as one sheet. A foot's cuts (`YardFeet.CUTS`, at
most three) are each a node column and a first node row: from that row down, no link of any kind (structural,
shear, bend, and the page's wrapped shear that ties a row's two edges) crosses the column, and the column's own
nodes keep only their vertical links, hanging alone as the page's centre strand did (`tk_cross` in
`yard_cloth.gdshaderinc`; the page's fork was this rule hard-coded at column 6 from row 23, but for the wrapped
shear). Each tail then hangs from the cloth above its cut and swings on its own. The render's cells follow: a cell
beside a cut ends on a vertex of its own tail at the cut's column, placed by carrying the tail's edge on by one
more node (`tk_place`; a tail one node wide carries it on flat), so no triangle spans a cut, the cut's own column
is never drawn, and each tail's pixels stay whole up to it (`YardClothMesh.grid`). A cut is a column, not a pixel
line, so a foot's gap must lie on its cut's column, and start below the cut's first row: `YardBannerTest` checks
that no cloth pixel spans a cut from there down.

Two tails must not pass through each other. Across each cut, nodes within two columns of it, a row apart at most,
are held apart by a stop: never a pull, only a push apart (stiffness 1, half to each) once they come nearer than
0.8 of their rest distance (`stops` in `yard_cloth_sim`). Measured in the reference (below) with the pointer
sweeping hard through the tails for 30 s: without stops, torn strips' tails crossed; with them, no two edges of
any shipped foot crossed at one depth (a tail may swing in front of its neighbour, at another depth).

The grid stays 13 x 25. Every cut sits on a node column, and the narrowest tail (Heskard's swarm) has two columns
of its own. A finer grid would change the approved movement everywhere, not only at the foot. Tails a single node
wide (five cuts) passed through each other 43 times in 30 s of hard sweeps (a one-node tail's edges are 3 px past
its node, beyond what a stop between nodes can hold), so three cuts is the most a foot has, and more pieces come
from rips in the mask.
The cost, `ShipRoomShot perf=1` in Graevor's room at 1920 x 1080 (Dec 9, against c2fd78e3): the state's GPU time
0.24 to 0.36 ms a frame (the cut tests and stops), lit and wall unchanged, the whole frame's median unchanged
(2.7 ms). A fresh profile's first visit makes seven locked cloths rather than one, about 25 ms each, once.

**The reference.** `ref.js` (`tk-scratch/shipselect/port/banner/ref/`, the originals kept as `*.pre-shapes`) takes
a banner's `cuts` and then builds its links by this rule and adds the stops; with none it is the page's own
code, and the old bake from it is byte for byte the committed one before feet. `bake.py` reads the hall's feet
from the game (`DB.STARTABLE`, `YardFeet.FOOT`, `CUTS`), hangs them 3 s and writes `banner/hung.png` and
`banner/hung.json` (the feet it hung, which `YardBannerTest` checks against `FOOT`: re-bake after a foot
changes). The guidon under the new rule, against the page's (`tk-scratch/banner-shapes/tools/parity.py`): 0.08 px
RMS after the hang, 0.09 px RMS over `sheet.py`'s 20 s of pointer and stir, the worst node 3.4 px, at the fork's
tips, which now part. Everything else in the cloth is the page's. The pass-through numbers are
`tk-scratch/banner-shapes/tools/stress.py`.

**Films.** `ShipRoomShot dress=elitaris:cornered,vitrene:bite,...` hangs the hall's banners, left to right, as those
manufacturers with those feet (`YardBanner.dress`); `-` leaves a banner as it is.

## chosen

Jon, Dec 9: "When a manufacturer is selected... should we dim the other banners and highlight the selected one?"
Until then only the room behind said which was chosen. A flat multiply over the cloth broke its light's steps
(why the hover's brightening went, `#cloth`), so the dim is a share of the room's light, `gain`, taken inside
`yard_cloth_lit`'s `light_at` before the light is stepped: a dimmed banner's light falls a whole step at a time
with the same dither, and its glints dim with it. The same share takes its rims and its rig (`yard_cloth_show`:
the rims before their quarter steps) and its wall shadow's strength (`ss`, the lamp on it fainter). The six
others take `DIM` (0.4) and the chosen one `LIFT` (1.4), its lamp turned up, still stepped and with no bloom: of
two looks filmed (A, the chosen one at its own light; B, lifted) Jon picked B, "YES!", as it was. The light
moves at one rate, a full dim in `DIM_T` (0.3 s). Nothing dims until a banner is clicked (`YardFront.chosen`;
the hall opens on Graevor's room with none chosen), the one pointed at has its full light back, with its ring
and shove, so a dimmed banner still reads as clickable, and a locked one chosen in the Old hangar dims the rest
the same way. `YardBannerTest` checks the shares (`YardCloth.gains`).

## made-once-a-session

Jon, Dec 9 ("lags a TON"), round 3 of the hull pick's lag. Each banner's cloth was already made once a
session (`YardClothMesh.made`), but every hall built its atlas from them again (about 25 ms) and its four
meshes (about 35 ms), the same each time: they depend only on the banners' cloth keys and on `bx`, `n` and
the feet's cuts. Both are now kept by what they are made from (`YardClothMesh._kept`), and only read after:
the atlas's two textures are shader inputs and the meshes go straight onto `MeshInstance`s. With the yard
the title sets up off the screen (`YardAhead`), a session's first hall finds them made too.

## size

Jon, Dec 11, with the seven new names (Graevor, Pyrath, Orvaken, Rasken, Heskard, Elitaris, Vitrene): "Let's give
everyone a wider banner... it might need to be a bit shorter too?" At 48 px the widest names sat 2 to 3 px from the
cloth's edge (ORVAKEN is 43 px in the 8 px pixel font, GRAEVOR 42), against GRAEVOR's 5. Three takes were filmed, all
60 px wide: A at the old 100 rows, B at 88, C at 80. Jon picked B (Dec 12), so the cloth is 60 x 88
(`YardBanner.BW`, `CLOTH`), which leaves ORVAKEN 9 and 8 px each side and the rest 9 to 12. Sixty is five pixels a
node column, a whole number: a 64 px try put 5.33 px between columns and the name's letters wobbled where they
crossed one. The row keeps its middles (144 + 112 i, `YardFront.row_x`), so a 60 px row leaves 52 px between
cloths, and the gust, the lamps and the Old hangar's light stay where they were.

The shorter cloth keeps the head (the name on row 7, the emblem round row 36, the head band to row 22) and each
foot's own shape and height, and takes the rows out of the middle: the foot rides up by `DROP` (CLOTH - 100, the
feet were drawn on 100 rows) and the feet are drawn across the wider cloth (`YardFeet`: a column `x` of the 48 px
drawing at `x` x W / 48 where it is a place, the rips, tails and tassels at the same pixel widths). A cut starts at
its foot's own pixel row or the first node row below it (`YardFeet.cuts`), so no tail parts above its gap. The grid
stays 13 x 25 nodes spread over the cloth (the shaders' `cloth` uniform); the air's forces down the cloth (the
slack, the head's stiffness, the wind's reach) stay in pixels, so the cloth hangs in the same air at the same
heights as the reference that baked it.

The 3 s hang, `banner/hung.png` and its `.json` (which now says its `size`), is baked by the reference at 60 x 88
(`tk-scratch/rename/bannerref/bake_take.py <worktree> B`: `ref.js` with its CW and CH set, the hall's feet with each
cut's row as `YardFeet.cuts` moves it; it writes `hung_B.*`, which become `hung.*`). The cost, `ShipRoomShot
perf=1` in the Graevor room at 1920 x 1080 (hidden desktop, Dec 11, measured on the 100-row take, which has the same
nodes): the state's GPU time unchanged, the lit cloth unchanged, the wall shadow 0.050 -> 0.057 to 0.060 ms, the
whole frame's render GPU 1.83 to 1.85 ms either way.

## graevor-name

Jon, Dec 12, on the final hall with the seven names: "I'm just concerned that the GRAEVOR banner doesn't have
much contrast. It's easily the hardest to read of all of them." Its name was its orange ink (224,136,46) on its grey
head band (126,132,142), a contrast of about 1.4 to 1, and the cloth's weave and the hall's light took more off.
Three takes were rendered in the hall (`tk-scratch/rename/graevor_ink`): A the dark ink the light cloths' names
use (34,24,14, about 4.5 to 1), B the orange name on a dark plate, C the orange name with a dark shadow. Jon
picked A ("Land Perfect"). The emblem and the foot's trim keep the orange, so the cloth is still Graevor's grey
with orange marks; only the word changed. `MANUFACTURER_CLOTH` carries each hand-set cloth's name ink as its
seventh colour, Pyrath's the same as its marks.
