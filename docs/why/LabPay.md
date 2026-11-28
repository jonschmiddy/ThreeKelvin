The reasoning behind `tkg/scripts/ui/LabPay.gd`; each heading is referenced from the code by a `Why:` line.

## Paying at the lab

Jon's rulings, Nov 18 to 19 (memory: science-is-materials): every Lab tab is paid in materials
only, never credits; a material is worth plain points by its grade (`Science.POINTS`), with no
bonus for a matching source. He picked paying "straight from the hold, with no stored points and
no balance counter": click an upgrade, its cost is an empty bar, drop materials in, each fills it
by its points with a ghost preview, and when it is full the upgrade happens and the materials are
used up. An overpay is warned before the drop ("+3 OVER"), and allowed (the extra is lost).

The later v2 of the same day set the look: a yellow-ish RESEARCH / AUGMENT / UPGRADE key per tab
(the Lab's commit plate, ember and HOT), which pops the hold up as a HOLOGRAM in the HoloTag look
(`HoloTag.draw_tag`, the one tooltip's box, scanlines and arrow), and the bar is "a phosphor tube
on the glass" (his pick A).

Defaults that are mine, not his: the tube sits over the strip on the right, under the hologram,
whatever the tab; the hold groups a material by kind with a count (a hold of eight DECK PLATES
is one row, not eight); rows run cheapest first, so the click you make most often is the one
that wastes least; a dropped material is not spent until the tube is full, so shutting the
hologram (a click away, the key again, or Esc) gives every one back. The tube is lit in each
dropped material's own grade colour, so you can see what you are about to spend. An artifact on
a grade step reads ALL and "PAYS IT ALL" (Jon, Nov 18: "artifact materials pay for a whole grade
step").
