The reasoning behind `tkg/scripts/ui/jump/JumpHull.gd`; each heading is referenced from the code by a `Why:` line.

## Bake

The films move, light, invert, shrink and dissolve the hull, so the shaders need it as
textures. `ShipSlot` clips its ShipView, so a hull leaving its slot needs a stand-in anyway.

What is baked, once per look (hull, pilot, wear band, half sheet, canvas size, the guns on it;
four kept):

- The picture: a fresh ShipView with the same build, size and zoom as the live one, with
  `MountPoints` passive, rendered to a transparent SubViewport and read back, the hull's canvas
  and every gun standing off it (below, Parts off the canvas). The live view's
  CPU canvas (`ShipView.canvas()`) lacks the fitted parts, so it is only the headless fallback.
  Read at the live view's own size, the canvas has the same parity rows and the stand-in drawn
  at the canvas's screen origin differs from the live view by 0 px in the hull's box (the spike
  measured it; at 240x120 it was 11,782 px off, since this hull's canvas is 324 px wide).
- Seams (`hl < 0.78 box3(hl)` inside a 2 px erosion, as r4.py), the inner distance, the
  hole-of-light index (R12's 5-step ramp by hull luminance between its 8th and 92nd
  percentiles, Bayer-dithered by canvas pixel), up and down facing weights and the 4 px edge
  (R4's `UPF`/`DNF`), packed as two RGBA8 textures.
- A signed distance round the hull on a grid padded 48 px, two bytes a texel, by
  Felzenszwalb and Huttenlocher's two 1D passes in GDScript. The near field (the skin 7 px
  off the hull, the ink shadow round the hole) wants the true distance; the far field is
  handed to a capsule in the shader (`docs/why/JumpStage.md#shader-includes`).

The bake takes two frames to render and a fraction of a second on the CPU, during the film's
settled opening; cached, the next jump pays nothing.

## Parts off the canvas

The guns stand off the hull's canvas: a belly gun hangs under it and a top gun stands over it
(`MountPoints.parts_rect`, the same overhang `ShipLoss.picture` grows its picture for). The bake
used to crop the viewport to `hull_rect()`, the canvas alone, and every film reads the hull's
texture only inside that rect (`j_hull_px` is 0 outside it), so whatever stood past the canvas
was cut off at the swap, on every film: the Orvaken light's Breaker Cannon lost 27 of its 34
rows (Jon, Dec 12: "When doing a jump, the bottom of the ship disappears sometimes"), and the
launch loadouts lost a few px each (Graevor medium 4 rows under, Graevor light 6 over, Graevor
heavy 5 and Pyrath medium 7 columns past the nose).

The picture is now the canvas merged with every part drawn off it, a clear pixel round the
parts, and the SubViewport is that size with its canvas moved so the view draws where it would.
`off` is where the canvas's corner sits in it and `JumpPlace.canvas` is that picture on screen,
so every film's `ship` rect, its texture and the signed distance field (padded round the
picture) still agree. `JumpPlace.ink` stays the hull's own ink: the films' lines, vanishing
points and drive are placed off the hull, as they were drawn, and a gun does not move them.
With no part past the canvas the picture is the canvas, the same pixels as before.

The CPU bake grows with the picture's area, once per look: measured windowed, five runs each, on
the same viewport image cropped to the canvas and whole, the Orvaken light with the Breaker
(268x93 against 268x121, 30% more) took a median 229 ms against 290 ms, the Graevor medium
(324x113 against 324x117) 499 ms against 492 ms, inside the noise. No shader changed and the
films' passes are full-frame, so the game view's GPU time a frame stayed inside the noise
(`jumpcine whole`, two runs each, the Orvaken light with the Breaker: R5 0.43 and 0.46 ms
against 0.46 and 0.51, R9 0.37 and 0.40 against 0.34 and 0.35, R12 0.33 against 0.30). R9's light
buffers draw a thread a row, so they cost what the rows cost: the Graevor medium's 97 rows became
113 (its top turret and belly gun) and its buffers 0.90 and 0.92 ms became 0.98 and 0.95; the
Orvaken light's 88 became 118 (the Breaker) and 0.47 and 0.62 ms became 1.01 and 1.17, about
what the Graevor medium costs for its 113.

The cache key carries the guns (id and mount): a refit between two jumps of the same hull
otherwise flew the last bake's guns, or none, for a gun fitted since.

Headless, the CPU canvas (no parts) is laid at `off` in a picture of the same size, so the
shapes a harness reads are the windowed ones.
