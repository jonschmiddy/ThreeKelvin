The reasoning behind `tkg/scripts/data/ScrapPile.gd`; each heading is referenced from the code by a `Why:` line.

## Scrap piles

Above `class_name ScrapPile`:

```text
SCRAP IS A THING IN THE HOLD (Jon, Dec 2), not the purse step 1 built
(`Run.scrap`, the HUD's SCRAP, VERSION 46). A small pile is 1x1 and holds up
to 10; a big pile is 2x2 and holds up to 50. The caps are the two constants
here and the sim tunes them.

The rules, all in `RunState` (Scrap piles there):

- New scrap tops up the piles you already have first, big ones before small,
  then starts new small piles. Big first, because spending empties small piles
  first: scrap gathers into the big piles and the cells free up.
- Scrap that will not fit goes to SECTOR LOOT, as small piles, like a part you
  cannot carry. Scrap won in a fight goes in as it is won (Jon, Dec 4); what
  will not fit then waits in SECTOR LOOT when the fight ends.
- Spending takes from small piles before big ones; an empty pile is gone.
  Only piles in the hold count: a pile on the pad or in SECTOR LOOT is not
  aboard.
- Dropping a pile on a pile pours it in, up to the target's cap; what is left
  stays where it was. Two small piles that would pass 10 become one big pile
  when a 2x2 space round the target is free (the two piles' own cells count as
  free). With no such space the target is topped up to 10, and only a drop
  that would move nothing is refused. Merging is the only way to get a big
  pile, apart from an old save's purse.

Not a credit chit. A chit takes no cell and is cashed on the way in, because a
full hold must never refuse money. Scrap is the opposite on purpose: it costs
room, so carrying it is a choice against carrying parts.

Per player and never synced, as the purse was. Given and received like any
other hold item.

WHERE IT COMES FROM AND GOES (Dec 3). Cuts in a fight (into the hold as each
lands, Dec 4, `Combat`'s Cut); every kill's tote in its wreck, for any ship to take
(`Combat`'s Kill scrap); a card's +scrap. It goes to patches (Probate, in
space, to 3/4), to the cards that spend it, and to the Exchange's counter,
which buys a tote like a part at 3 scrap a credit (`Market.scrap_bid`); no
station sells scrap and no price is paid in it (Jon, Dec 3: 3B, 5A).

THE TOTE (Jon's pick C, Dec 2). A pile is drawn as a rust tote that fills by
stages: the small one shows its 5 picture up to 5 and its 10 picture above;
the big one its 20, 35 or 50 picture, the highest at or under its count (20
below 20). The art came with "12" and "50" stencilled on the front; those are
painted out with the panel's own pixels (tk-scratch/scrap-hold/clean_totes.py)
and `ScrapIcon` stencils the live count there in the art's own dark paint,
Silkscreen at 8 (small) and 16 (big), crisp at 1x. A preview's cells under 20
px show the tote alone. The tooltip is Jon's words, count and cap first:
"SCRAP 7 / 10", "A small bin of scrap.", then what it is for and the stack cap.
```
