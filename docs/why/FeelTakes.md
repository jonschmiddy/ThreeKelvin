The reasoning behind `tkg/scripts/ui/FeelTakes.gd` and `tkg/scripts/sim/FeelTakesShot.gd`; each heading is referenced from the code by a `Why:` line.

## The switches

Jon said yes on Dec 16 to two pieces of player feedback, "mock first": the new cards going into the deck
when you fit a part in the refit view, and the three hull perks (Hold Fire, Meltdown, Hoard) shown at work
in a fight. Each has three takes that differ in idea, behind `-- deckfly=1|2|3` and `-- perkshow=1|2|3`.
With both switches off (0 or absent) nothing new is built or drawn, so the game is today's.

## The harness

`-- sheet=FeelTakesShot what=fit|fight out=<dir> [deckfly=N] [perkshow=N] [perk=holdfire|meltdown|hoard]
[seed=N] [mid=F] [film=F] [tag=T]`, windowed through `render.sh`, `--fixed-fps 30`. `what=fit` opens the
refit view on a Graevor medium (seed 4242) with one weapon taken off to the hold, fits it back through the
view's own drop handler (`_on_mount_drop`), then lifts it off to the hold (`_on_lift`, `_on_hold_drop`),
saving every frame. `what=fight` starts a fight for the perk's manufacturer (two Cutters for Meltdown, heat
put over the line; 30 scrap aboard for Hoard) and takes a still on the fight's first turn.

## Deck fly

The refit view (`CutawayView`) shows a part's cards going into the deck's stack when the part is fitted, and
coming out when it is taken off to the hold, in one of three ideas: 1, each card pops off the part and flies to
the stack, one after another, the count beside the stack ticking as each lands; 2, the cards fan up over the
part at full size for a beat, readable, then sweep into the stack together; 3, the stack opens into a row of the
whole deck, the old cards dimmed, the new ones dropping into their gaps lit, and it closes. A removed part plays
its take backwards (out of the stack, to where the part went in the hold; red where take 2 and 3 light a card).

The view compares the parts aboard each time it settles (`CutawayView._deck_moved`): never while a part is in the
hand, so lifting a part and putting it back is no change. The cards are the real `CardView`s at the size the
view's own deck spread draws them, and a card shrinking into the stack turns into the stack's own back. The
overlay ignores the pointer and a new fit finishes the last one at once, so nothing waits on it.

## Perk show

The fight shows each hull perk at work, in one of three visual languages, all over the real screen and never
clicked (`PerkShow`, an overlay `SectorScreen.setup` adds while the switch is on):

- Hold Fire: "+2 NEXT TURN" while you have not attacked this turn, gone the moment you do (a landed charge is an
  attack, as `Combat.begin_turn` counts it).
- Meltdown: once the heat END TURN will leave is over the line (`Combat.end_turn_burn`), the burn's size on every
  living enemy, as `Combat._meltdown` will hit them.
- Hoard: the Block it paid, marked on the fight's first turn while that Block lasts.
- A spend that lowers next fight's Hoard (1 Block per 5 scrap aboard, up to 8): "HOARD 8 → 6" for a moment where
  the spend happened, in a fight (Cash Out, Empty the Hopper) and in the refit view (a patch). Selling totes at
  the Exchange spends too; the overlay watches the scrap aboard, so it would show there as well once attached.
- Scrap a Cut paid that the hold could not take (`Combat.overflow`): in the fight, and after it on LOCAL, where it
  waits in SECTOR LOOT (the door at the bottom middle).

Take 1 puts a chip beside the readout each one changes (the energy box, each enemy's hull, your Block, your plate,
the loot door). Take 2 draws on the readout itself: hollow energy cells for next turn, the burn over each enemy
like its intent and its bite flashing on the hull bar, a scrap mark on the Block number, Hoard as eight cells with
the spent ones breaking off, the Cut's pop split into what fit and what was left outside, a red count on the loot
door. Take 3 puts the perk's name on a tag over your ship (heat lines from it to each enemy for Meltdown), and on
LOCAL a tag over the loot door.

Today's HOLD FULL pop already says a Cut overflowed, in grey, over the enemy, under a "+N SCRAP" that counts the
whole pay-out, fit or not; after the fight nothing says scrap waits in SECTOR LOOT beyond the door being there.
