The reasoning behind `tkg/scripts/ui/LocalEventDrawer.gd`, moved out of the code verbatim; each heading is referenced from the code by a `Why:` line.

## Event drawer

Events resolve on LOCAL through `OptionResolve`, the one rule, and the map's panel no longer
resolves them. From Oct 14 to Nov 27 they came up in a low band along the screen's foot (Jon's
drawer A, the column layout), with LOCAL's quiet strip under the view. Jon ruled on Nov 15 that
events are on your own ship (`ShipChoices`, docs/why/ShipChoices.md#on-your-ship); stage 2
(Nov 28) made that the only layout in every build and deleted the band, the strip, its outcome
table (`OutcomeRow`) and their tests. Git has them.

The text arrives like a signal (`SignalText`), a word at a time; any click or key finishes it
(and is spent doing so). The place's half lives here too (`bar_line`, `can_reopen`), so
`LocalTag` only asks what to print and whether to offer OPEN IT.

## Attach and auto open

Above `static func attach(on: Control, fighting: bool, auto: bool = false, held: bool = false) -> LocalEventDrawer:`:

```text
Put a drawer on LOCAL's screen, and open the event the map asked for. Not
during a fight (the hand has the band), and not for another system.

LOCAL IS GO (Jon, Oct 21: "I want to see the actual event of that
planet/POI... Clicking GO or clicking LOCAL should have the same result"):
with nothing asked for, `auto` (LOCAL's own doors: the HUD's tab, Tab, the
fly-in's landing) opens the event at the place the ship is as GO would
(`auto_open`). `held`: LOCAL's own arrival is under way, and the band waits
for it to settle (`open_held`), as GO's waits for the move down to land.
```
