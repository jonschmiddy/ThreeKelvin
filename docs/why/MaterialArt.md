The reasoning behind `tkg/scripts/ui/MaterialArt.gd`; each heading is referenced from the code by a `Why:` line.

## Containers

Jon, Nov 18: not one icon per material but ONE CONTAINER PER SOURCE, tier by colour,
code-drawn: wreck a scrap plate, mining ore lumps on a pallet, cosmic a field bottle, fauna a
specimen jar, event a crate, and (Nov 19, final) fight the flight recorder, a banded black box
with a carry handle and a lit window. The full-size hold versions are the scratchpad's
`grade_up/src/containers.py` and `fight3.py`; these are the small ones the Science Revisit
mockups drew (`tk-scratch/science-revisit/make_mocks.py`, `container()`), 13 x 11 game px, for
a tag, a row or a reel, where a 40 px hold crate would not fit.

One picture per source and grade, built once and cached as an Image (the desk's glass blits
it) and a texture (a Control draws it), so every place that shows the pay shows the same thing.

The tier pips are the mockup's `ceiling()`: five, common to legendary, each lit in its own
grade's colour up to the ceiling a site can pay, dark past it. A ringed pip is the one you got.
