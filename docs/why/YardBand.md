# YardBand

## Rest band

The ship-select band with no ship picked was one grey SELECT A SHIP under a lot of
empty floor. Jon, Dec 7: "not in love with how much empty space there is at the
bottom." Of the ideas mocked that day (A to G, `tk-wt/yard-band-ideas`, a scratch
copy never committed) he picked E's layout and then G, after a Slay the Spire still
of its character select: the manufacturer's emblem large at the left with its name
stacked in two lines beside it; two short lines of lore, who they are and how they
fight; a gap; the one bonus every hull of theirs carries, its name in the
manufacturer's colour over its rule; and SELECT A SHIP in bold yellow where LAUNCH
will stand ("SELECT SHIP in yellow or something bold for people to see").

Why lore and the bonus, and not the slogan or `identity`: the band is the moment a
player chooses an allegiance before a ship, and since Dec 7 the bonus is the one
mechanical thing a manufacturer gives every hull (the set bonuses went). The lore says
who they are in a tired engineer's voice; the bonus says what flying them does. Both
are short, so the band reads at a glance.

The lore is data, `ManufacturerData.lore` set from `Database.LORE`, empty for the
unmade four. The bonus is read off the hull's own perk (`DB.hull_bonus`,
`DB.hull_perks`), never copied into the UI, so a retune of Hold Fire's words reaches
the band. A manufacturer with neither (an unmade one, only reachable in developer
mode) draws its badge alone.

Every block centres on the band's middle row (`MID_Y`), as SELECT A SHIP does on
the right. The lore and the bonus stand midway between the name and SELECT A SHIP,
the same air on either side (Jon, Dec 7: "more evenly horizontally distributed"; they
had started 16 px after the name, which left a wide hole before SELECT A SHIP).
Stacked lines are one label each with its line spacing set to the pitch,
so the box tests (`YardInfoFit`, `YardFrontTest`) see one box, not lines whose boxes
overlap by their leading.

Jon, Dec 10: "The center text between korvan solari and probate aren't aligned... the description text for
the manufacturers shifts to the right oddly." Midway was worked out per manufacturer, from its own name's width
and its own text's, so the column started at 371 for Graevor and about 327 for Solari and Orvaken (measured off
the stills). Now `YardBand.text_x` works it out once over every manufacturer: the widest stacked name (LOCKED
MANUFACTURER among them) and the widest line of lore or bonus, the same air either side of that, which puts the
column at x 340. Every manufacturer's lore and bonus start there, and so does the lock line of a locked or unmade
one, so a switch moves no words. `YardInfoFit` holds every band to the one column.

Locked: the empty ??? box and LOCKED MANUFACTURER in the badge's place and size, and
`Unlocks.lock_line` (COMING SOON for an unmade one) in the lore's column (centred in the band until Dec 10), so LAUNCH,
which shows grey when a pick is carried over, keeps its spot. In developer mode an
unmade manufacturer is named (`Unlocks.named`), so its badge stands there instead.

## Picked band

With a ship picked the band was already full: the hull's name, the manufacturer,
its `identity` one-liner, the weight, the attributes, FITTED and the deck. Jon's
pick on Dec 7 was "B, Nothing": the one-liner under the ship's name goes, since the
rest band now says who the manufacturer is and what its hulls do. The weight line
moves up under the manufacturer's name, so the column closes up rather than keeping
a hole. `identity` stays in the data for the station banners' tooltip
(`YardBanner`) and the manufacturer's tooltip block (`Widgets`).
