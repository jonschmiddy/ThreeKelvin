# ShipRoomProbate: Probate's Hook line

Probate's ship-select room (Jon, Dec 1, the hangar mock: artifact UFYW9E4C4sWWfyBjvawSVw, with its build
sheet, `build_sheet.md`, in the mock's folder in tk-scratch). Hall 403 with its painted floor, grimed as a
filthy shop; the Hook line of six hung rejects stripped one part a stop onto belt 532; the cutters on lift
612; three welders on the yard's scissor lifts; the shipyard's drones; the floor crew on job loops. Lit by
the hall's own wall lamps, its four roof lamps, a work lamp over the cut and the torches.

## The line

Everything moves on the mock's 30 fps frame clock: `F = round(t × 30)` (JavaScript's rounding:
halves up), and the room's `t` is GameClock time, so films run true. The rules are the mock's own,
ported line for line from `brief.js` (`lineState`, the lift's aim, the belt, the floor crew) and
`strip.js` (`stripState`, `stopPart`, `fallSim`):

- Six hooks 228 px apart; a 10 s cycle: the line moves one pitch in 5 s (smoothstep), then stands 5 s.
- Hook i stops at the cut spot (x 732) in the cycles k ≡ (3 − i) mod 6. The torch runs 0.2-1.5 s into
  the stop; the part comes free at 1.5 s (6.5 s into the cycle). Each stop takes the next part; the last
  stop of a round is bare, and a hook that has wrapped shows its hull whole again.
- A part falls, rebounds at most 2 px once, tips onto a stable side, then locks to the belt and moves
  exactly 1 px a frame (the belt runs 30 px/s).

The hull stages, the parts at 24 angles (15° apart, rotated nearest-neighbour, so Godot never rotates
pixel art), the heat glow over each cut and every part's fall were baked by running the mock's own page
code in Chrome (`tools/dev/probate_hangar/bake.py`). The game plays the baked fall back frame by frame,
so a part lands where it landed in the mock, every time; `ShipRoomProbateTest` holds it to the mock's
rules. Rebake after the mock changes; the bake follows whatever the mock's page draws now.

## Light

The mock lights the room with a CPU light map at half resolution (480 × 270): an ambient 0.40, the
roof lamps, the fills, the eight wall lamps, the work lamp (with shadows from the hulls and posts) and
additive haze, stepped 0.2 a step (haze 18) with a 2 × 2 ordered dither. The steady part is baked off
the mock's own buffers (the scene run at frame 60, crew off) into `light_hi/lo.png` (L × 10000 as 16
bits) and `haze_hi/lo.png` (haze × 100). The shader adds the moving lights before it steps (the torch,
the cooling cut edges, the lamp tech's hand lamp, a launch's plume), so a band edge sits where the mock's
did.

The tired lamp (x 79) dips on whole frames every 201 (0.45, 0.45, 0.8, then 0.6 on the sixth). The mock
scales its light before stepping; the game multiplies the stepped light by its share instead (`lamp0.png`,
baked from the mock at a dipped frame), so the band edges never creep (light-a-painted-scene).

`lamp_k` (a launch's stutter) scales the light, never the glass.

## Solid things

Jon, Dec 1: falling and riding parts are solid; no light behind them shows through. The rule (build
sheet §9): additive light (haze, the work lamp's beam) and the wall lamps' glass belong to the wall,
added only to the hall's own pixels. So the room picture takes them, and every layer over it (wrecks,
parts, the belt, the lift, crew, posts and hulls) is only lit by the stepped map. The torch's glow is
front haze, added everywhere. In the mock the glass was a full-frame overlay; here a wreck or part in
front of a lamp hides its glass, as it hides its haze.

## Crew

Jon, Dec 1: the floor crew and the cutters are the Korvan and Solari rooms' own people, as drawn there,
with no recolour, about nine as those rooms run, each on a loop of real jobs (`ShipRoomProbateCrew`, the
mock's `floorCrew`): the sorter (`t_loader`) pulls each part at the belt's end and shelves it on the rack;
the signaller (`t_rigger`) waves the line on and holds it, then steps back to the tool chest; the two
cutters ride lift 612; the carrier (`look_loader`) hauls scrap on a hand truck to the junk pile, with a
headlamp; the lamp tech (`look_rigger`) checks the light's belly with a hand lamp and logs it at the post
screen; three welders (`life_welder_strip`) work the bellies from the yard's scissor lifts in bursts, never
all three at once. Everyone has a contact shadow and the near walkers Solari's flattened walker shadow;
they are drawn nearest last by the feet. Nobody stands behind a hull or a post on its pixels or in front of
the cut, and nothing a player can click moves.

## Swappable

Jon has two open picks (db "hangar"): the floor scrap ("floorscrap") and the atmosphere ("atmos"). The
scrap is its own picture (`scrap.png`) on its own layer, and the light map is baked by `bake.py` from the
mock's settings plus `PROBATE_PICKS` (for example `,scrapv:'ground',atm:'A'`), so a pick is a rebake and,
for an atmosphere's air and fog, a shader pass on top.

## The test

`-- sheet=ShipRoomProbateTest` (headless, in the gate) holds the room to the rules the mock passed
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
- The welders: no lift (or welder) box overlaps a placed belly gun, the lifts never move, and all three
  never burn at once.
- Routing: Probate's open set goes to this room; Korvan, Solari and every locked set to the rooms they
  went to before.

## Cast shadows

Jon, Dec 1: "the hanging ships in the background should cast shadows on the back wall". The mock's
`api.shade`: for a light cell on a receiving row, the mask is sampled at O = L + (P − L)·q from five points
across the light (± soft px); the covered share of that light's own term goes into a shadow buffer that
the hall's own pixels subtract before the step, so a shadow lands in the room's dithered steps, never
darkens the thing that throws it, and goes when the light does.

- The roof lamps (q 0.72, soft 8), the work lamp (0.6, 5) and the cutting torch (0.7, 9, only while it
  burns) throw the hook line on the wall. The line is drawn each frame into a small SubViewport (960 × 208)
  in flat white (`ship_room_probate_mask.gdshader`): rail, trolleys, blocks, slings, the hull stages and the
  lugs, as the mock's `lineMask` takes everything above the floor that is not the hall's own pixel.
- The welders' torches throw the hulls and posts on the floor, faint (0.62, 2, at 0.6): the mask is built
  once per set from the hull pictures (with their guns) and the post boxes, at the game's own positions.

The wall lamps throw nothing: they sit on the wall behind everything they light.

## The lifts

Jon, Dec 1: "The scissor lift STRETCHES instead of expanding like in real life". Both lifts are the mock's
`scissor.js` mechanism: n stages of crossed arms, each a fixed length that is never scaled, pinned at the
middle, the left ends on fixed pins at the base and under the platform, the right ends on rollers that
slide along tracks. Per stage h = (base − platform) / n and span w = √(L² − h²): rising, the rollers slide
in and every stage steepens together. The arms are drawn in code each frame as 3 px bars (ink outline,
body, a lit top edge on the front arms, the back arms darker), with a pin at every joint and crossing;
the platform and base are the art's own rows, never stretched or repeated.

- Lift 612 carries the cutters: 4 stages, L 26.5, track 26; platform rows 0-23, base rows 44-48 on the
  walkway (row 205). It folds to deck 172 after its cut, slides along while down, then rises to the next
  part (`ShipRoomProbateLine.lift_at`).
- The yard's own lift (`yard/lift_unclaimed.png`, as Solari stands its welder on) holds each welder:
  4 stages, L 34, track 34; rail deck rows 0-11, wheeled base rows 25-31. Jon: "I don't really like the
  welding guys moving around on the scissor lifts... they should be stationary." So, as Korvan's lift welder,
  each lift is parked raised at one spot for the whole loop (light 252, heavy 340, medium 700), clear of the
  posts and of the launch belly guns, his torch tip a row under the belly. The beat is Korvan's `weld_pose`
  on a 15 s loop offset 0, 5 and 10 s, so all three never burn at once; in the long rest he turns to look
  away.

## The flashlight

Jon, Dec 1: "What about the flash light guy?" The lamp tech carries Korvan's approved flashlight (Nov 22;
his one note, "he doesn't look like he's aiming the flashlight", was fixed there): the arm raised along a
stepped aim (42, 57 or 72 degrees, mix18.tech_pose), the barrel and lens, a cone widening to the belly and
the lens's glow. On Probate's `look_rigger` figure it is drawn as Solari's lamp tech draws it (his hanging
hand painted out, `ShipRoomSolariCrew._cool_strip`). Two changes for this room:

- The spot is chosen on the light hull as it stands: the column nearest the mock's (x 98) whose lowest solid
  pixel the cone reaches in 50 px or less (Korvan's run 30-40), without touching a post or anything solid on
  the way. The mock's own stops (spots near 98 and 176) land on the game's posts. On the game's light hull the
  posts and the belly gun (landed Dec 1) cover the belly from x 92 to 232, and the only bare plating is the
  nose, about 130 px up, so the beam ends on the belly gun's underside: he checks the gun.
  He stands 26 px left of it with the lamp up, then logs at the post screen; the beam is off while he logs.
- Jon flagged "guys flashlight ends harsh on solari heavy": here the cone ends column by column at the
  plating and fades over its last five rows, and the spot on the belly is Korvan's stepped glow, lit only
  on the plating.
