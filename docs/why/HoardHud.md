The reasoning behind `tkg/scripts/ui/HoardHud.gd`; each heading is referenced from the code by a `Why:` line.

## HOARD +N

Jon, Dec 16, still lost on Hoard after the perk-show rounds: "Why not just show Hoard next to the HULL bar, to the
right of it? to the left of heat? Maybe you could make a couple versions of how that might be represented." Five
takes were mocked behind `-- hoardhud=1..5` (tk-scratch/hoard-hud): 1 a meter like HEAT ("HOARD", eight cells, "4/8");
2 steel cells on the end of the hull's cells (read as Brace, which the fight draws in the same steel past the hull on
your plate); 3 the fight's own Block chip with the number (two chips that can disagree in a fight); 4 "HOARD +3 BLOCK"
and 5 "HOARD +3", after Jon's "why not [HOARD + 3 HULL] ... or something like that?" (Hoard gives Block, not hull).
He picked 5: "This is good."

It shows the Block the next fight starts with (`Combat._hoard`: 1 per `HOARD_PER` scrap, up to `HOARD_MAX`), never
the scrap, which stays off the HUD (Dec 2, scrap is physical); only a hull with Hoard shows it. HOARD is in the bar's
label grey, the number in the Block steel (`UITheme.BRACE`, `HitText.colour(&"block")`), held at the width of "+8"
so HEAT does not move. A spend ticks it down one Block at a time (`TICK_S`), the number flashing as each goes; at 0
it stays, faint (`DIM_A`). Nothing else says Hoard: the perk mock's words for a spend ("-N BLOCK NEXT FIGHT") and
for a fight's opening ("+N BLOCK FROM SCRAP") were cut once this was in (Jon, Dec 16: "unnecessary").

It costs 58 px of the bar (word, number, the rule before it and the gaps). Measured Dec 16 with 9999 credits, a full
tank and 8 Block (`HoardHudShot what=fit`), it fits solo at any heat without the dev tabs and in a party up to 3
over the heat cap; it overflows a party at 11 over (by 12 px), and with the dev tabs a party at the cap (27 px) and
solo at 11 over (55 px), where today's bar had 3 px left. Making room there means changing another part of the bar.

## The hover

Jon on "HOARD +4": "Maybe when a player hovers there can be a tooltip describing how that number is arrived at?"
Three wordings were offered (sum first, rule first, sum and the next step); he picked rule first, "1 BLOCK PER 5
SCRAP IN YOUR HOLD, UP TO 8. YOU HAVE 23: +4 NEXT FIGHT.", which the tag wrapped into three lines with "+4" ending
one and "NEXT FIGHT." the next. Then he picked it cut to two clean lines:

    1 BLOCK PER 5 SCRAP, UP TO 8.
    YOU HOLD 23: +4 NEXT FIGHT.

The same shape under 5 scrap ("YOU HOLD 3: +0 NEXT FIGHT.") and past the cap ("YOU HOLD 47: +8 NEXT FIGHT."). The tag reads a
tooltip as one run of words (`TagLayer.plain`), so a typed line break does not hold; the break holds because the
first line is 29 letters and the wrap is 32, too short to take "YOU". The second line is 29 letters at 9999 scrap.
`HoardHudShot what=hover` checks the tag draws exactly these two lines (`how_lines`), at 0 to 9999 scrap.
