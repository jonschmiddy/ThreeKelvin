# SetBonusTest

## The promise

Every set bonus's text is checked against what the code does, from a used run,
with the set on and off. The texts sit in the test (`TEXTS`), so a changed text
fails until its check is changed too.

The Nov 14 audit found seven of fourteen texts wrong, most of them since the
first commit, and nothing that tested a single bonus. What changed, and which way:

- **Korvan 3, Standard Issue.** Said "Charge cards charge 1 turn faster". The code
  floored the wait at 1, so the 1-turn Mass Driver, Korvan's first charge card, got
  nothing, and only Korvan cards were ever counted. CODE to the text for the 1-turn
  case (it fires when played); TEXT to the code for whose cards ("Korvan charge cards").
- **Solari 3, Sunward.** Said "Plasma weapons gain +2 damage". The code gave it to
  Solari cards with heat scaling: in the first commit that was the Plasma Lance, which
  was the only plasma weapon, and the flashpoint guns and heat-damage cards that came
  later never got it. CODE to the text: every Solari card that deals damage.
  Nov 16: replaced by **Heat Blast** (Jon's pick 2A): "When you vent heat, the
  enemy takes half of it as damage." Any vent, rounded up
  (`docs/why/CardResolver.md#heat-blast`).
- **Verity 5, Provenance.** Said "Start each combat with 1 extra energy". The code
  gives 1 every turn (`RunState.reactor`, kept flat on purpose). TEXT to the code:
  a 5-set worth one energy a fight would be the weakest bonus in the game.
- **Cygnet 3, Swarm Logic.** Said "act twice on the turn they launch". Drones
  attack at the start of your next turn, so none ever attacked on its launch turn.
  TEXT to the code: twice the first time it attacks.
- **Cygnet 5, Hive Mind.** Said "Drones persist between encounters". No code did
  anything. New code (`Combat._hive_in`/`_hive_out`, `Run.hive_drones`, save 44):
  the three strongest attack drones a fight ends with are out at the next one's
  start. Capped, because uncapped drones grow every fight for sixty jumps.
- **Calyx 3, Cultivar.** Said "Heal 3 after each combat". A flee heals nothing, as
  PATCH CREW does not. TEXT to the code, in PATCH CREW's words.
- **Calyx 5, Symbiosis.** Said "1 exotic material after each fauna encounter". It is
  one more in each killed creature's wreck; a flee pays nothing (the loot ruling).
  TEXT to the code.

The other seven matched their code and kept their text.

Dec 3, Probate's scrap (Jon's reshuffle that night): Company Rates (+50%
credits from wrecks) and Reclaimed Plate (Brace cards give +2) are gone. The
3-set is **Deep Cuts**, "Cuts pay 1 more scrap.", proven by a Cut card's haul
with the set and without, and by a hit block eats paying nothing either way.
The 5-set is **Lien**, "Kills pay 1 more scrap for every 10 you hold.",
proven by the totes a won fight leaves: the kill's 5, and with the set a tote
of a tenth of the scrap aboard. **Hoard** is Probate's hull perk, not a set,
and is checked here beside them: every Probate hull, every weight and grade,
has it with no Probate part fitted (and Salvage Rack from grade A, its ladder);
its text is its constants; the first turn's block is a fifth of the scrap
aboard up to 8, the first turn only, and nothing on a Korvan hull.
