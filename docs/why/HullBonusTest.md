# HullBonusTest

## The promise

Each manufacturer's one hull bonus is checked against what the code does, from
a used run, and through the game's own turn (`end_turn`, the foe acting, the
next `begin_turn`) where the bonus reads the turn: Hold Fire, Meltdown and
Hoard. It replaced SetBonusTest on Dec 7, when Jon removed the set bonuses
(`docs/why/Combat.md#set-bonuses-removed`); that test's Feed and shared-card
checks, which were not set bonuses, moved here.

- **The texts** are pinned to their constants (`Combat.HOLD_FIRE`,
  `HOARD_PER`, `HOARD_MAX`), both new perks are `own` (no derelict rolls them),
  and `DB.hull_bonus` names Graevor's, Pyrath's and Orvaken's and nothing for the
  unmade four. No manufacturer carries set text any more, and a banner's
  hover (`Widgets.manufacturer_readout`) reads HULLS and the bonus where the
  set lines were, with the wrapped text joined back before it is compared.
- **Every hull** of the three, at every weight and grade, carries its bonus
  with none of its manufacturer's parts fitted, and no hull lists a perk twice
  (the grade ladders did not change when the own perks did).
- **Hold Fire** pays +2 after a turn with no attack (a Feed is not one), not
  after a turn with one, and never on the first turn. A charge played is not an
  attack until it lands: the turn it lands still pays for the quiet one before
  it, and the turn after it landed does not. Other hulls get nothing.
- **Meltdown** hits each living foe for the burn and not a wreck, after your
  own burn; a hit that kills the last foe ends the fight as a win in
  `end_turn` before any swing; a burn that kills you ends it as a death with no
  foe hit; it is not an attack. A Graevor or Orvaken hull's overheat hits no foe.
- **No set bonus left**: for each manufacturer, the hull alone and the hull
  with four of its parts play the same (reactor, hand, card costs, the first
  attack negated or not, a Cut's pay, a drone's first hit, the overheat burn,
  hull after a win).
