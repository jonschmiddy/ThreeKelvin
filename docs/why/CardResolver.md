The reasoning behind `tkg/scripts/systems/CardResolver.gd`, moved out of the code verbatim; each heading is referenced from the code by a `Why:` line.

## Vent dissipation

Inside `resolve()`, above `var v := mini(Run.heat, c.vent + Run.dissipation())`:

```text
PLUS THE SHIP'S DISSIPATION, which no longer sheds on its own. The
stat's prominence is finally earned: it was half of attr_thermal and
worth one point a turn, and it is now a multiplier on a decision the
player makes rather than a drip that happens to them. Fifteen vent
cards get better and stop competing against free automatic cooling.

`vent_all` is untouched -- it already zeroes heat and there is nothing
for a multiplier to add to.
```

## Scrap first

Inside `resolve()`, above `var spent := _pay_scrap(c, cb)`:

```text
A SPEND IS PAID BEFORE ANYTHING ELSE RESOLVES, and refused whole (Dec 3).
The credit cost this replaced was checked AFTER `energy_gain` was paid and
then returned early: a card the player could not pay for still gave its
+energy, and skipped `Sig.resources_changed` on the way out. `Combat.can_play`
refuses such a card first, so this is the second line, for a play that
reaches here anyway (a charge that fires turns later, a pilot that skips the
check): it resolves nothing, pays no energy, and says so.

Spend up to N then takes what there is, up to N, after any fixed Spend, and
its count is what the card's damage or brace is bought with (`spent`).
```
