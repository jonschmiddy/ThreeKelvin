The reasoning behind `tkg/scripts/ui/FeelTakes.gd` and `tkg/scripts/sim/FeelTakesShot.gd`; each heading is referenced from the code by a `Why:` line.

## The switches

Jon said yes on Dec 16 to two pieces of player feedback, "mock first": the new cards going into the deck
when you fit a part in the refit view, and the three hull perks (Hold Fire, Meltdown, Hoard) shown at work
in a fight (Hoard's words were cut later; HOARD +N in the top bar shows it). Each had three takes that differ in idea, behind `-- deckfly=1|2|3` and `-- perkshow=1|2|3`.
Jon picked the deck's take 2 and it was built for real on main (`DeckFly`, docs/why/DeckFly.md), so the
`deckfly` switch and its takes are gone; `-- perkshow=1` is left. With it off (0 or absent) nothing new is
built or drawn, so the game is today's.

## The harness

`-- sheet=FeelTakesShot what=fight out=<dir> [perkshow=N] [perk=holdfire|meltdown|overflow] [seed=N] [mid=F]
[film=F] [tag=T]`, windowed through `render.sh`, `--fixed-fps 30`. (Its `what=fit`, the deck takes, went with the
`deckfly` switch; `sheet=DeckFlyFilm` films the deck as built. Its `what=patch` and `perk=hoard|spend` went with
Hoard's words.) `what=fight` starts a fight for the perk's manufacturer (two Cutters for Meltdown; a full hold for
a Cut) and plays the moment: END TURN with no attack (Hold Fire), a hot card over the line and END TURN (Meltdown),
a Cut and the win after it. Round 2 films the whole run with `--write-movie` (its sound with it); the harness
prints `clip <what> start|end <frame>` so each piece can be cut out.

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

- A Cut into a full hold: "3 SCRAP LEFT OUTSIDE" (the real number) in place of "+3 SCRAP" over "HOLD FULL"; if part
  of it fit, "+N SCRAP" for that part first (`SectorScreen._pop_split`).

The energy box sits in the hand's band, under the fight's own pop layer, so `PerkShow` carries a `CombatFx` of its
own over the whole screen for the energy box and the Block chip; what is said over your ship goes on the screen's
own layer, so it stacks with the game's pops there. The sector screen attaches one only in a fight.

Hoard is not said. Round 2 said "+8 BLOCK FROM SCRAP" beside the Block chip as a fight opened and "-2 BLOCK NEXT
FIGHT" where a spend's scrap went; round 3 (Jon: "I don't understand the hoard") put both in plain words. Then
HOARD +N went into the top bar (`docs/why/HoardHud.md`), and Jon cut both: "The +x block next fight popup is
unnecessary" and "cut the +8 BLOCK FROM SCRAP pop". The readout ticking down is a spend's feedback, and the Block
the fight opens with is the fight's.
