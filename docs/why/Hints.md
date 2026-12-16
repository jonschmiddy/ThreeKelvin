The reasoning behind `tkg/scripts/ui/Hints.gd`; each heading is referenced from the code by a `Why:` line.
The 49-lesson tutorial it replaced (Oct 17 to Dec 7: lessons, hint cards, goal steps, pacing, the soft
lock) is in git history before the Dec 8 change, with its reasoning in this file's history.

## The ship shows you

Jon, Dec 8, after the filmed walkthrough ("the tutorial is beautiful"): idea 1 of
`tk-scratch/tutorial-design/DESIGN.md`, "the ship shows you", with his picks. A.S.H. teaches nothing
now. Idea 2's shakedown slip went on top the same day (scope C) and came off after he watched it
("Remove the shakedown list").

- **The cue rule.** One cue at a time; the highest true row wins (`CUES`, highest first, after the two
  danger rows: the tank under a third or the hull under a quarter on LOCAL, and heat past the cap in a
  fight, which light nothing after a stall but outrank everything below them on their screens).
- **The stall.** 6 seconds with no progress (Jon, Dec 16; see The stall below for the list). Clicks, keys,
  the wheel and the pointer do not count. Counted from the process delta `poll` is
  given, never the wall clock (films run the movie writer, and a wall-clock timer races it). A new row
  restarts it. In the first fight the clock is the hand's own: 6 seconds with the hand settled and no card
  picked up, pointing at cards or not (Jon: "have the cue start after 6 seconds").
- **The look.** Each subject wears the game's own pointing look, breathing (Jon's look A and ignored-cue A:
  it breathes until it is used and never rests or stops by itself): mint round a row or a card
  (`CueMark`), ember corners round a wreck (`EnemySlot.set_cue`), the bay lit with its DOCK
  (`DockMouth.cue`, `StationFace.hover_k`), the hover look on a tag on your ship (`ShipChoices.set_cue`).
  The first fight's card and the hold's new part are lit steady and hop (`CueHop`: see Lit and bounce).
- **Retirement.** A cue retires once the player has done its thing twice before it lit (`RETIRE_AT`),
  kept in the profile's hints file (`cue_<id>_n`), so the next run keeps it. REPLAY TUTORIAL clears it.
  Only while its row was the one: a jump's arrival opens the map, which is not a scan, and a card picked
  up after the first fight's is not the card cue's. A lit cue that blinks out for a frame as it is
  clicked (its screen leaving first) still counts as used (`_was_lit`), and a row that blinks out and back
  keeps its stall clock (`_last_cand`). The hold tag's thing is your ship opened; the part's, the fit.
- **TUTORIAL OFF** turns off the stall cues and her remarks. The tags on your ship,
  the danger tags, END TURN's hull cost, the energy blink, the chart's heads and PICK A STAR, the map's
  events first and the cutaway's hull number stay: they are the interface, not a lesson.
- **Co-op.** Everything here is drawn on your own screen from your own input; nothing crosses the wire.

## The stall

Above `func note_progress() -> void:`:

```text
FROM THE LAST PROGRESS, NOT THE LAST CLICK (Jon, Dec 16, from the checked list
of new-player ideas). Until then a click, a key press, a wheel step or a
trackpad gesture started the 6 seconds again, anywhere, so a lost player who
kept clicking round the screen, the player the cue is for, never saw one.
Now nothing the hand does counts by itself; only what moved the game on:
  - a cue advancing (a new top row) or its thing done, used or counted
    toward retiring it (`_did`);
  - a card played (`Sig.card_played`);
  - a part fitted, picked up, moved, removed, bought or stowed, or the hold
    changed (`Sig.ship_changed`);
  - a jump (`Sig.jumped`), or the ship's system changing (`Run.at`);
  - a fight begun or ended, and each new turn after END TURN
    (`Sig.combat_started`, `Sig.combat_ended`, `Sig.turn_started`);
  - a contract signed, delivered or dropped (`Sig.contracts_changed`);
  - a screen swapped (`Sig.screen_changed`, or `Router.current` another);
  - a panel opened or shut: your ship's (the cutaway), a wreck's or the
    pile's window, an event's page on LOCAL, the map's panel between its
    list and an event, a star picked on the chart, the escape menu, docked;
  - an option picked (the system's `taken` grows).
The screen and panel rows are read each poll (`_progress_mark`): a change
from the last poll is progress. A click that opens nothing, a key that does
nothing, the wheel and the pointer leave all of them where they were.
`InputWatch`, which fed the clicks in, is gone.
The first fight's card cue keeps its own clock (`_fight_t`). Nothing else
reads this clock: A.S.H.'s remarks are said after a first, not after a stall,
and `ShaderWarm.note_input` is its own thing. `-- hinttest`'s `_pointer_moving`
and `_clicking_nothing` hold it.

Before it (Jon, Dec 15: "Yeah to the hint clock"), any pointer movement
started the 6 seconds again, and the Dec 15 rule cut that to a click, a key or
a wheel step ("Inactivity and confusion are different player behaviors").
Dec 16 carries the same thought on to clicks.
```

## Lock On first

Above the Lock On loop in `func _card_cue(sc: SectorScreen) -> Cue:`:

```text
THE CUE TEACHES THE BETTER MOVE (Jon, Dec 15). The first fight's card cue lit
the first attack in the hand. On seed 4242's tutorial walk the opening hand
held Range (0 energy, Lock On +2: the next attack does +2 a hit) and two
Slugs, and the cue lit a Slug: playing Range first is free and strictly
better, so the hint taught the weaker move. Now, while no lock-on is waiting
(`Combat.lock_on` 0), a card that adds Lock On, deals no damage itself and is
playable with energy left for an attack the cue would light, lights first.
Picking it up or playing it does not use the cue (`_lock_card`); once it is
played the attack lights, at once if the Lock On had lit (`_lock_led` keeps
the fight clock run), else after the usual 6 s. The cue is used when an
attack (or any other card) is picked up. With no such card in hand nothing
changed. Same look, same clock (`_fight_t`), one cue at a time. A.S.H. says
nothing about which card to play in a fight (her moments are hurt, hull, hot,
haul, greed, launch and doubt, and she waits while a cue is up), so nothing
she says contradicts it. `-- hinttest`'s `_lock_first` holds it.
```

## Lit and bounce

Jon, Dec 8, on the first fight: "have the cue start after 6 seconds, highlight the first attack card,
have it bounce and be lit till selected. Don't show the aimer until the player clicks and drags it
themself." Then on the hold's new part: "YES!! Beautiful." to giving it the same treatment, with the
walkthrough's glide (a ghost of the part sliding to the mount) dropped.

One look, `CueHop`, for both: a child over the card or the part's plate that draws the mint hover
outline and lifts its host on a short arc every 0.9 s. It stays until the thing is picked up: any card
(`SectorScreen`'s grab or aim) for the card, any drag in your ship's hold for the part. The hop rides the
host's rest height and stands still while the host is held, pointed at or slid by the hand, so it never
fights the hand's own motion. The game never aims, plays or moves anything by itself.

The part's cue, once picked up, stays out until your ship is shut and opened again; the card's, for the
rest of the profile's first fight.

## SECTOR LOOT

Jon, Dec 8, on the new SECTOR LOOT door at LOCAL's bottom middle: "and the tutorial could have it glow
or something." So it is a stall row like the others: after 6 seconds idle on LOCAL with anything loose
in the system's pile, the door lights in the cue look (`CueMark` round its box, mint, breathing). One
cue at a time; the pile's view opening is done (lit, it goes out; unlit, it counts toward retiring it,
twice); TUTORIAL OFF and a danger tag keep it dark.

Its rank is under STORAGE: FIT THE NEW PART (the coordinator's call, Dec 8): the parts taken from a wreck
land in the hold, so fitting them comes before going back for what is left. The order for LOCAL is a
wreck with parts left, the hold, SECTOR LOOT, the bay, then the bridge's two. The LOCAL tab reads the
same order from the sector map (`local_next`).

## The LOCAL tab

Jon, Dec 8, yes to the gap the first-run film showed at 3:44: you arrive in a system with a station,
the sector map comes up with no event on it, and nothing lights while the bay waits on LOCAL.

So when the sector map has nothing of its own to light (no open event: `_event_cue` is none and
`ShipChoices.open_event_here` is false) and LOCAL holds its next thing, the HUD's LOCAL tab lights in
the cue look (`CueMark`, mint, breathing) after the same 6-second stall. LOCAL's next thing is read
from what is so, as its screen is not up (`local_next`): a wreck here with parts left, a part in the
hold a free mount takes (STORAGE: FIT THE NEW PART), or the bay of the station you are parked at, in
LOCAL's own order, a retired row stepping aside. Clicking the tab (LOCAL coming up while it was the
row) uses it, and LOCAL's own row then lights after its own stall. It retires as the others do (done
twice before it lit), stays dark with TUTORIAL OFF and while a danger tag is up.

LOCAL's two bridge rows do not light the tab: SCAN SECTOR leads back to this map, and PLOT A JUMP's
chart is the CHART tab, one click from here, not two.
