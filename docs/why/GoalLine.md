The reasoning behind `tkg/scripts/ui/GoalLine.gd`, moved out of the code verbatim; each heading is referenced from the code by a `Why:` line.

## Goal line

Above `const GOAL := "GOAL: REACH THE CORE"`:

```text
THE GOAL, ALWAYS (tutorial direction B, "learn by doing", Jon Oct 17). One
quiet line under the HUD:

  GOAL: REACH THE CORE

The tour that used to say the goal once, for three seconds, is gone; this
says it for as long as a run lasts. Nothing stands under it now: the steps
that did (Oct 17) gave way to the shakedown slip (Dec 8), and Jon removed the
slip the same day ("Remove the shakedown list"). The ship's stall cues
(`Hints`) do that job.

HOSTED BY THE HUD (`HudBar`) and drawn beside it, in the HUD's own column
after the screens, so it is over the picture and under the escape menu. It
is `top_level`, so the column does not lay it out; it places itself.

ITS PLACE (`fixed_at`). Jon, Oct 18: "Can we have the goal: xxx always be in
this location?". Oct 20: not in the map's and the chart's top plate left of
their DANGER / LAYER, but just below it, at the top left of their picture.
Oct 20, "snug:B": on LOCAL, where there is no plate, snug under the HUD at
the same left, not low with an empty gap over it. Between the two it moves
only with the top plate ("Can we make it smooth animation as it drops down
or up"): on a move between LOCAL and the map or the chart it slides down or
up as the plate slides on or off, on the plate's own curve (`drop`, read off
its `PanelSlide`), in whole pixels; between the map and the chart it stays.
A.S.H.'s box under it, the two as one group. It has a dim backing: it
stands over the picture. Its room (`stack_rect`) is the line with the badge
at its widest, so A.S.H., who keeps off it, never moves as the jumps go by.
`-- sheet=GoalTest` holds it clear of everything on every screen it shows on
(`avoid_rects` lists what that is).

IT IS NOT A CONTROL, and does not look like one: no plate, no edge, no hover,
no hand; it ignores the mouse, so a click goes through it. It stays up
through a move between LOCAL, the map and the chart (a piece of the HUD);
hidden over any other move, a jump's departure and an arrival (it comes up
when the ship stops), the cutaway, a wreck's window and the escape menu, and
off the three flight screens.

THE CUSTODIAN'S BADGE (`CustodianBadge`, badge 9b, Jon Nov 4) stands on the
goal's line, 6 blank px after its last letter, its middle row on the
capitals' middle (`badge_at`): the eye that wakes as the boss at the core
grows. It is part of the line: it shows when the line shows, fades and slides
with it, and its room is the line's (`size`, `stack_rect`), so what keeps off
the goal keeps off the badge. It is 15 px tall to the goal's 13, so the
line's room is 15 px (`_line_h`). Its arrival plays
here, once a rise in its count: on the first frame the line is fully up
after it (`RunState.custodian_seen`), and until then it holds the count last
shown.
```

## Custodian badge

Inside `refresh()`, above `var seen := Run.custodian_seen`:

```text
THE BADGE'S ARRIVAL, once a rise in the count, when the line is fully up
after it (not half way through its fade, which would eat half a 0.4 s
tick). Until then it holds the count last shown, the line fading out too:
a departure skipped on its first frame commits the jump while the old line
is still going. The count is the lead ship's in co-op
(`CustodianBadge.count`), so it can rise by more than one, or while you
sit still: it plays from the count last shown to the count now.
```
