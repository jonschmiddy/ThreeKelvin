The reasoning behind `tkg/scripts/ui/OrvakenGlow.gd` and `tkg/shaders/orvaken_glow.gdshader`; each heading is referenced from the code by a `Why:` line.

## Hull lights

Jon, Nov 29, on the first Orvaken lights (glowing welds, a crawling hot bead, a ring of warm
light round every weld, the cockpits dipping, the magnet rim humming): "Lights aren't working.
I don't think the cockpits should glow. Just lights around. The welds should not glow. The
computery LED parts can glow (e.g., the panel on the magnet of the heavy)." So the welds, the
glass, the magnet seam and the light's nozzle strips stay exactly as drawn (they are still in
`lit.boxes`, which HullGrade restores after its passes), and what glows is the small lights,
read off the art by `art/tools/orvaken_hulls.py` into `lit.lights`: the heavy's LED panel on
the junction box (one light per LED) and its two amber lamps beside it; the light's two amber
indicator windows on its engine block and its two lamps (the bar under them, the front edge);
the medium's two amber lenses on its top block, which are drawn unlit and so are lit in the
game. No hull has a lit screen; the light's dark screen stays dark.

Each light is drawn the way Pyrath's furnace is: a light map of its pixels and the art's own
lightness, set to a colour off a ramp of the hull's own warm colours (its lamps and welds, and a
white-hot top) with a 4x4 Bayer step, plus two rings of its own colour added round it, a
stepped falloff. On, a light is a fifth brighter than drawn (a lens nearly twice); off, it is
darker than drawn and throws no glow.

Electronics, not a light show (the station sound rule, one mover over a bed): every light is
steady but one, the first LED, which blinks slowly (on 1.8 s, off 0.6 s, eased). A C has one
dead light and one that stutters for half a second every few seconds; a B has the stutter,
rarer; A and S have every light working. The engine plumes are every ship's own and stay; the
nozzle lips' breathing was Orvaken's alone and is gone.

Then (Jon, Nov 29, on the lights page): "Yes, but maybe some ... flight lights?" Orvaken's three
carry the flight lights Graevor's hulls do, through HullGrade's own `nav` and `markers` in
art/hull_grade.json (placed by `art/tools/orvaken_hulls.py`): a white light on the nose (the
light's spike tip, the medium's nose, the heavy magnet's hub, Jon: "in the center of the magnet"), amber at the tail's top and bottom
corners, a beacon on the mast or the cab's roof at S, and surface markers that blink at A and S
(an antenna tip's at S only). They burn and blink by HullGrade's rules, the same as Graevor's.
