The reasoning behind `tkg/scripts/systems/HullScars.gd`; each heading is referenced from the code by a `Why:` line.

## Hull scars

Jon, Nov 17, on the Graevor zero hulls: "Can we make the difference from C to S grade a bit
more dramatic? C is not messed up enough." The grade looks in `HullGrade` (grime blotches,
drips, faded band, kit removed) stepped the ramp a shade or two, which at game scale left a
C that read as an S in a darker room. Three ideas are on trial, picked by
`HullGrade.DRAMA`:

- GRIME: age. Soot from the engines forward, grime pooled along the belly, rust bleeding
  down from under seams and rivets.
- BATTLE: violence. Scorch marks, dents lit from above, holes plated over with odd plates,
  holes punched through.
- JUNKER: a cheap build. Whole panels swapped for mismatched ones, one or two torn off
  down to the frame, lighter grime and rust, a few patch plates, the windows flickering.

Every colour is still one the hull already has (a walk along its own ramps, its darker warm
colours for rust), so `-- sheet=GradeSheet`'s palette check holds. Alpha is never touched:
the silhouette, the mounts, the stands and the dock see the same picture. Scars stay two
pixels in from the edge and off the lights and markings. Where they go is seeded by the
hull's key, not the run, so a hull keeps its scars from run to run; B carries the first
half of C's scars and A a few, so the ladder is one hull getting better, not four hulls.
Soft edges step in 2x2 clumps (`dith`), never single pixels, which shimmer as the ship bobs.

The junker's windows flicker at C (`HullGrade.level`'s `"flicker"`): every few seconds half
a second of stutter, then steady. They never go out for good, as Jon ruled on Nov 16 ("the
lights going black for C is weird"); a dead light bank was asked for in the brief and left
out for that reason.

Battle damage leans hardest on condition's register (HullWear draws what fights did, off hull
points), so a C in that idea can read as a hurt ship at full hull. Junker is build quality:
cheap, mismatched, cobbled together, which is what a grade is.

## Cables

Jon, Nov 29, on Orvaken's medium at C: "Medium C coloring doesn't make sense. The panels are
darker under the wires." The junker idea swaps whole plates, found as runs of panel between
dark seams, and the medium's cable loop is a dark band across its three grey plates, so each
plate was found as two: the half above the cable went lighter and the half under it darker.
A cable lying across a plate is not its edge. A hull's placements may carry `cables`, row runs
of a cable's pixels (Orvaken's written by `art/tools/orvaken_hulls.py` from a traced line), and
the plate finder steps through them up or down, so the plate either side is one plate. The
cable's own pixels are never part of the plate, so it keeps its colour, drawn over the plate.
A cable is crossed only up and down: a seam the cable lies over still splits the plates beside it.

## Orvaken wear

Jon, Nov 29, on Orvaken's grades: "The wear is good. We can probably make it even more
prominent?" Three strengths of Orvaken's C and B (`HullScars.ORVAKEN_WEAR`, picked by
`HullGrade.ORVAKEN_WEAR`), each more of the junker's own marks rather than a new kind: more of
the plates swapped, darker soot, more and longer rust runs, more patches, and more plates torn
off at C (and at B at the strongest). A and S are untouched, and no other manufacturer reads it.
0 is what shipped first; 1 and 2 wait on Jon's pick (`-- sheet=GradeSheet ... wear=N`).
