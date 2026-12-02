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
  cannot carry. Scrap won in a fight counts up during it (`scrap_owed`) and
  lands when it ends.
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
```
