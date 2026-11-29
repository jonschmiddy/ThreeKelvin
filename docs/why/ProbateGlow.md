The reasoning behind `tkg/scripts/ui/ProbateGlow.gd` and `tkg/shaders/probate_glow.gdshader`; each heading is referenced from the code by a `Why:` line.

## Weld light

Probate's Nov 29 hulls are wrecks welded together, and the weld beads glowing orange-hot are
the only light the artist drew (the README beside the Probate finals in tk-scratch). Jon's order for
the set after its wear was its lights: the weld collars, the heavy's magnet seam and cab, the
engine nozzles, done the way Solari's painted light was (`SolariFurnace`).

So it is built the same way. `art/tools/probate_hulls.py` reads the light off each final into
the hull's `lit` in art/hull_grade.json, as row runs by part: `welds` (every hot pixel joined
to a bead's own orange), `seams` (the heavy magnet's rim, the beads right of column 360),
`glass` (the medium's teal windshield, the heavy cab's dark panes, the light's grey canopy),
`strips` (the light's two lit bands on its nozzle) and `lips` (the three columns behind each
nozzle mouth on the medium and heavy). All but the lips are the `boxes` HullGrade puts back as
drawn after its passes, so wear never dims them and no scar lands on them.

`ProbateGlow` turns those runs once into a light map the size of the hull (each pixel's part,
its row along the seam, the art's own lightness), and the shader sets each lit pixel to a
colour off its part's ramp of the art's own colours at a level times that lightness, with a
4x4 Bayer step, as Solari's furnace does: nothing is added but a white-hot top, and a pixel
at its rest level is left as the bake drew it.

What moves, on the game clock: each 2 px cell of a weld shimmers six times a second, the
welds breathe together over 2.6 s, and a hot bead crawls along each seam. `chaos` (as
Solari's, 0.65 at C to 0 at S) lets a C's beads cool in patches for half a second at a time,
dims every bead for a quarter second now and then (a sputter) and makes the magnet's hum
skip; an S burns even. The magnet rim carries a pulse up its seam. The glass is steady but
for a rare short shallow dip at C and B (Solari's cab rule). The light's strips breathe with
the drive. Additive, with the hull lights: one ring of warm light round every weld bead,
breathing with them, and the flame's light on the nozzle lips at ten changes a second.
None of it was judged by Jon yet; the film is for that.
