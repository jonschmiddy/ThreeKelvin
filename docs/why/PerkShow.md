The reasoning behind `tkg/scripts/ui/PerkShow.gd`, the perk words in `tkg/scripts/ui/SectorScreen.gd` and
`tkg/scripts/sim/PerkWordsTest.gd`; each heading is referenced from the code by a `Why:` line.

## Perk words

Jon said yes on Dec 16 to player feedback that the hull perks (Hold Fire, Meltdown, Hoard) could not be seen at
work in a fight, "mock first". Round 1 had three takes: chips beside the readouts, marks drawn on the readouts, a
tag on your ship. Jon on all three: "too much symbology on the screen. I wish there was a more clear way to show
perk effects." He chose a new idea, "say it when it fires": when a perk acts, the game's usual pop text
(`CombatFx.pop`, the kind that already says "-6 OVERHEAT" or "+3 SCRAP", rising and gone in 1.05 s) names it. No
icons, nothing stays. On round 2: "Everything looks good except for the Hoard perk text." Then he picked "Turn them
on for everyone": the words are the game's, with no switch.

- Hold Fire: as a turn opens with its +2 (`Combat.held_fire`, set in `begin_turn`), "+2 ENERGY  HOLD FIRE" in the
  gain colour rises off the energy box once the box shows it (the fight logs a turn before the screen has played
  the enemy's).
- Meltdown: "MELTDOWN" over your ship as the wall leaves it (`MeltdownFx.began`), stacked over the burn's own
  "-N OVERHEAT" by the screen's pop stacking (`SectorScreen.perk_pop`), once a burn; the hits already show on each
  enemy.
- A Cut into a full hold: "3 SCRAP LEFT OUTSIDE" (the real number, `SectorScreen.LEFT_OUTSIDE`) in the miss colour,
  in place of the old "+3 SCRAP" with "HOLD FULL" over it, which said 3 scrap came in and then that it did not; if
  part of it fit, "+N SCRAP" for that part first. What is left outside waits in SECTOR LOOT
  (docs/why/SectorScreen.md#haul).

The energy box sits in the hand's band, under the fight's own pop layer, so `PerkShow` carries a `CombatFx` of its
own over the whole screen for it; what is said over your ship goes on the screen's own layer, so it stacks with the
game's pops there. The sector screen attaches one only in a fight.

In a party each pop is about your own ship. Hold Fire reads your own `Combat` (each machine runs its own turns for
its own ship) and pops off your energy box. Meltdown's wall is your own burn's (`Combat.melting`, set only while
your END TURN burns). A partner's card lands on your screen through `Combat._on_fight_changed` as a bare hit, with
your own `cut_landed` and `cut_over` at 0 (they are set only around your own Cut's hit), so it pops its damage and
nothing of yours.

Hoard is not said. Round 2 said "+8 BLOCK FROM SCRAP" beside the Block chip as a fight opened and "-2 BLOCK NEXT
FIGHT" where a spend's scrap went; round 3 (Jon: "I don't understand the hoard") put both in plain words. Then
HOARD +N went into the top bar (docs/why/HoardHud.md), and Jon cut both: "The +x block next fight popup is
unnecessary" and "cut the +8 BLOCK FROM SCRAP pop". The readout ticking down is a spend's feedback, and the Block
the fight opens with is the fight's.

## The test

`-- sheet=PerkWordsTest` (headless; windowed through `render.sh` with `shots=<dir>` it saves the screen 10 frames
after each word is first drawn). It plays real fights: a Graevor hull's END TURN with no attack, then turn 2's
Hold Fire; a Pyrath hull one heat under the line, a hot card and END TURN, then MELTDOWN once with the burn's
OVERHEAT; an Orvaken hull with room for 1 scrap, a Cut of 2 ("+1 SCRAP", "1 SCRAP LEFT OUTSIDE") and another into
the full hold ("2 SCRAP LEFT OUTSIDE" alone), then a partner's hit as `Combat` draws one, which says none of it.
Every pop drawn is gathered each frame from every `CombatFx` on screen, so a word said anywhere counts, and none may
name Hoard or its Block ("BLOCKED N", a hit's absorbed damage, is the fight's own). It replaced the mock's film
harness, `FeelTakesShot`, which put the same moments on screen for Jon to judge but checked nothing.
