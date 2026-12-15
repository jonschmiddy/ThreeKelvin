The reasoning behind `tkg/scripts/sim/LootDoorTest.gd`; each heading is referenced from the code by a `Why:` line.

## Test purpose

Jon, Dec 8, picked C for where SECTOR LOOT goes on LOCAL: "one fixed spot: always at the bottom middle
of the screen whenever there's loot", and "Make it bigger, so it's hard to miss." The rule is
`LootDoor` (docs/why/ShipChoices.md#sector-loot-door).

On a Graevor medium: no door with nothing loose; a part jettisoned from the hold puts it up, counting one,
at the bottom middle (its centre on LOCAL's, its foot `LootDoor.FOOT` above LOCAL's bottom), twice a loot
word's size and on whole pixels; nothing of your ship's (its tags, the event tag, the reward stack) or
LOCAL's own tag on it, and A.S.H.'s keep-out list holding it. Its press opens the system's pile, which
hides it, and DONE brings it back. An opened wreck with three things left counts four with the part.
An open event, your ship open and a fight each hide it; everything taken, it goes.

On a Orvaken heavy with both danger tags up (fuel and hull low), the door again stands clear of them.
Then the stall cue on the real clock: with a part in the hold to fit, STORAGE: FIT THE NEW PART lights and
the door stays dark; the part fitted, six seconds idle lights the door, and its press puts the cue out. `HintTest` steps the cue's rule itself (its rank, retiring, danger).

`shots=<dir>` saves a still at each case for a window run: the jettisoned part, the wreck's leftovers,
the heavy with its danger tags, and the door lit.
