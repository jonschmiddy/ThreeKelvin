The reasoning behind `tkg/scripts/sim/YardInfoFit.gd`; each heading is referenced from the code by a `Why:` line.

## Pitch

Above the line-spacing branch in `func _ink(l: Label) -> Rect2:`:

```text
A WRAPPED LABEL IS MEASURED AT ITS OWN PITCH. The box test drew every wrapped
label at LINE (13 px a line, measured off the renders for the band's default
spacing), but the hull's perk is set to the parts' pitch (`YardInfo.PERK_SPACING`,
Jon's note on the build: "the perk's second line at the parts' pitch"), 11 px.

Probate's perk became Hoard on Dec 3, "Start each fight with 1 Block for every
5 scrap you hold, up to 8.", the first perk to wrap to three lines. At LINE the
test put its box at 491..527 and failed it against the band's 526. Its ink,
read off a still of the picked ship (`YardStandsShot only=probate pick=light`,
the rows with lit pixels), runs 496..523: three lines 11 px apart, inside the
band. So a label with a line-spacing override is measured at its line height
plus that spacing, its last line a whole line; the others keep LINE.
```
