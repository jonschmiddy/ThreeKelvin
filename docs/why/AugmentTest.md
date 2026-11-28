The reasoning behind `tkg/scripts/sim/AugmentTest.gd`, moved out of the code verbatim; each heading is referenced from the code by a `Why:` line.

## The labs services

Nov 28 (DATA gone): every service is paid in materials from the hold, never credits, so the
test's purse is the hold (`_purse` fills it with COIL STOCK at 1 point and WRONG MASS at 7) and
every "nothing moved" reads the hold's points and the credits both. The board keeps 4 / 10 / 15,
AUGMENT is 6 points and STRIP 3 at every Lab, an overpay is allowed, and the grade step (C to B
12 points, a PRECURSOR RELIC pays it whole, damage carried over, nothing above S) replaces the
bench's DEVELOP FILM and READ FOR DATA, which are gone. The note below is from before.

Above `var _fails := 0`:

```text
THE LAB'S SERVICES (science, plan S5), with no screen in the way:
  godot --headless --path . -- sheet=AugmentTest

AUGMENT (pick 3A): the offer is three of the Lab's eight, never Cryo-Lined,
Deregulated or one the part has, the same three each time you look, and
drawn from no stream a run plays on; STRIP cannot buy a fresh three, and no
place but a station has a Lab. One affix goes on; the part's price,
its quote at the counter and its cards do not move. Once per part, ever: a
second augment is refused, and so is one after STRIP. A Reinforced fitted on
a full ship takes it 7 up on both sides (40/40 to 47/47); in the hold it
moves nothing. STRIP takes Deregulated off and the part is clean; Reinforced
off a fitted part lands back where it was, with the mark kept.

THE BOARD (pick 2B): steps in order at 4, 10, 15, refused when short, and
DATA never below 0. THE BENCH: DEVELOP FILM and READ FOR DATA cost no credits
and pay 6 and 15. THE CONTROL CELL: with `Run.science_off` every service
refuses and the bench has no DATA recipe.
```
