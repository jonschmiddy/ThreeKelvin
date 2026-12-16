The reasoning behind `tkg/scripts/ui/FeelTakes.gd` and `tkg/scripts/sim/FeelTakesShot.gd`; each heading is referenced from the code by a `Why:` line.

## The switches

Jon said yes on Dec 16 to two pieces of player feedback, "mock first": the new cards going into the deck
when you fit a part in the refit view, and the three hull perks (Hold Fire, Meltdown, Hoard) shown at work
in a fight. Each has three takes that differ in idea, behind `-- deckfly=1|2|3` and `-- perkshow=1|2|3`.
With both switches off (0 or absent) nothing new is built or drawn, so the game is today's.

## The harness

`-- sheet=FeelTakesShot what=fit|fight|patch out=<dir> [deckfly=N] [perkshow=N] [perk=holdfire|meltdown|hoard|spend|overflow]
[seed=N] [mid=F] [film=F] [tag=T]`, windowed through `render.sh`, `--fixed-fps 30`. `what=fit` opens the
refit view on a Graevor medium (seed 4242) with one weapon taken off to the hold, fits it back through the
view's own drop handler (`_on_mount_drop`), then lifts it off to the hold (`_on_lift`, `_on_hold_drop`),
saving every frame. `what=fight` starts a fight for the perk's manufacturer (two Cutters for Meltdown; 30 scrap
aboard for Hoard and a spend; a full hold for a Cut) and plays the moment: END TURN with no attack (Hold Fire), a
hot card over the line and END TURN (Meltdown), the fight opening (Hoard), Cash Out, a Cut and the win after it.
`what=patch` patches an Orvaken hull in the refit view. Round 2 films the whole run with `--write-movie` (its
sound with it); the harness prints `clip <what> start|end <frame>` so each piece can be cut out.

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

Round 1 (Dec 16) had three takes: chips beside the readouts, marks drawn on the readouts, a tag on your ship. Jon
on all three: "too much symbology on the screen. I wish there was a more clear way to show perk effects." He chose
a new idea, "say it when it fires": when a perk acts, the game's usual pop text (`CombatFx.pop`, the kind that
already says "-6 OVERHEAT" or "+3 SCRAP", rising and gone in 1.05 s) names it. No icons, nothing stays. Round 2
is that one take, `-- perkshow=1`; absent or 0 is today's game.

- Hold Fire: as a turn opens with its +2 (`Combat.held_fire`, set in `begin_turn`), "+2 ENERGY  HOLD FIRE" in the
  gain colour rises off the energy box.
- Meltdown: "MELTDOWN" over your ship as the wall leaves it (`MeltdownFx.began`), stacked over the burn's own
  "-N OVERHEAT" by the screen's pop stacking (`SectorScreen.perk_pop`); the hits already show on each enemy.
- Hoard: "+8 BLOCK FROM SCRAP" (its real number) beside your Block chip as the fight opens, once the chip has
  stood still a few frames (said while the screen slid in, it landed on the hand's band; above the chip it covered
  your hull bar and name).
- A spend that lowers next fight's Hoard (1 Block per 5 scrap aboard, up to 8): "-2 BLOCK NEXT FIGHT" (the Block it
  costs) where the scrap went: over your ship in a fight (Cash Out), on the patch in the refit view. A spend that
  leaves the Hoard where it was says nothing, as the perk did not change.

Round 3 (Dec 16): Jon kept Hold Fire, Meltdown and the full hold, but "I don't understand the hoard": "+8 BLOCK
HOARD" and "NEXT HOARD 8 TO 6" named the perk and left the player to know what it does. The words now say what
happens, Block from scrap and Block lost next fight, without the perk's name. Both are in the Block colour: the
scrap colour on the patch was rust on Orvaken's rusty hull, the weakest of the round 2 films. Nothing is said at
the Exchange.
- A Cut into a full hold: "3 SCRAP LEFT OUTSIDE" (the real number) in place of "+3 SCRAP" over "HOLD FULL"; if part
  of it fit, "+N SCRAP" for that part first (`SectorScreen._pop_split`).

The energy box sits in the hand's band, under the fight's own pop layer, so `PerkShow` carries a `CombatFx` of its
own over the whole screen for the energy box and the Block chip; what is said over your ship goes on the screen's
own layer, so it stacks with the game's pops there. The sector screen attaches one only in a fight: one on the map
behind an open refit view said a patch's spend a second time, over the ship behind it. Selling scrap totes at the Exchange spends too; the overlay is
not attached on the station screens, so it says nothing there yet.
