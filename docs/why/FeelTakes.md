The reasoning behind `tkg/scripts/ui/FeelTakes.gd` and `tkg/scripts/sim/FeelTakesShot.gd`; each heading is referenced from the code by a `Why:` line.

## The switches

Jon said yes on Dec 16 to two pieces of player feedback, "mock first": the new cards going into the deck
when you fit a part in the refit view, and the three hull perks (Hold Fire, Meltdown, Hoard) shown at work
in a fight. Each had three takes that differ in idea, behind `-- deckfly=1|2|3` and `-- perkshow=1|2|3`.
Jon picked the deck's take 2 and it was built for real on main (`DeckFly`, docs/why/DeckFly.md), so the
`deckfly` switch and its takes are gone; `-- perkshow=1` is left. With it off (0 or absent) nothing new is
built or drawn, so the game is today's.

## The harness

`-- sheet=FeelTakesShot what=fight|patch out=<dir> [perkshow=N] [perk=holdfire|meltdown|hoard|spend|overflow]
[seed=N] [mid=F] [film=F] [tag=T]`, windowed through `render.sh`, `--fixed-fps 30`. (Its `what=fit`, the deck
takes, went with the `deckfly` switch; `sheet=DeckFlyFilm` films the deck as built.) `what=fight` starts a fight for the perk's manufacturer (two Cutters for Meltdown; 30 scrap
aboard for Hoard and a spend; a full hold for a Cut) and plays the moment: END TURN with no attack (Hold Fire), a
hot card over the line and END TURN (Meltdown), the fight opening (Hoard), Cash Out, a Cut and the win after it.
`what=patch` patches an Orvaken hull in the refit view. Round 2 films the whole run with `--write-movie` (its
sound with it); the harness prints `clip <what> start|end <frame>` so each piece can be cut out.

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

## Hoard HUD

Jon, Dec 16, still lost on Hoard after round 3: "Why not just show Hoard next to the HULL bar, to the right of it? to
the left of heat? Maybe you could make a couple versions of how that might be represented." Three ideas behind
`-- hoardhud=1|2|3`, and two in words after it (4, 5) (`HoardHud`, built by `HudBar._build_hoard`); absent or 0 builds nothing, so the bar is today's.
Each shows the Block the next fight starts with (`Combat._hoard`: 1 per `HOARD_PER` scrap, up to `HOARD_MAX`) and
never the scrap, which stays off the HUD (Dec 2, scrap is physical). Only a hull with Hoard shows it.

1. A meter like HEAT: "HOARD", eight cells, "4/8". Lit cells are the Block, unlit ones HEAT's empty cells.
2. On the end of the hull's cells, two pixels on, no word or figure: steel cells, one per Block, the rest only
   outlined so the hull does not read as eighteen cells. The fight already draws Brace in the same steel past the
   hull on your plate (`HullBar`), and Block's own words are that colour (`HitText.colour(&"block")`), so this one
   can be read as Brace, or as Block you have now.
3. The fight's own Block chip (`StatusChip.make(&"block", ...)` in the chip's ink), the number in it.
4. Jon, Dec 16, on 1 to 3: "why not [HOARD + 3 HULL] ... or something like that?" Hoard gives Block, not hull, so
   the words are "HOARD +3 BLOCK": the word in the bar's label style, "+3 BLOCK" in the Block steel. No cells, no box.
5. The short form, "HOARD +3", the number in steel.

A spend ticks it down one Block at a time (`TICK_S`), the cell it leaves lit and fading (the chip, or 4's and 5's words, flash instead);
at 0 it stays, faint (`DIM_A`). Its hover is one line from the perk's numbers. With `-- perkshow=1` too, a spend's
"-N BLOCK NEXT FIGHT" starts under the readout and rises to it (`HoardHud.words_at`), in a fight and in the refit
view. `-- sheet=HoardHudShot` photographs and films it.
