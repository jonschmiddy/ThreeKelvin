The reasoning behind `tkg/scripts/sim/PopupAwayTest.gd`; each heading is referenced from the code by a `Why:` line.

## Test purpose

Jon, Dec 8: "Have it so clicking away from the quests and comms popup closes the popup. Right now only
clicking the buttons close it." The rule is `QuestPanel.away` (docs/why/QuestPanel.md#click-away).

Every click is a real one, pushed into the game's view as a mouse would send it, so the tables' own
`_input` sees it before any button does. On LOCAL: the QUESTS tab opens the table and shuts it, and it
stays shut (not shut by the press and opened again by the tab); a click inside leaves it open; a click
on empty space shuts it; the other tab swaps the tables; the wheel shuts nothing; a right-click shuts
it; Esc shuts it without also opening the escape menu, and a second Esc opens the menu.

In a fight, for each table: a click on END TURN where the table leaves it uncovered shuts the table
and the turn does not end; a press on a card beside the table shuts it and takes no card up. The same
press with the table shut does take the card, and END TURN with no table ends the turn, so the spots
were live. `film` draws a pointer and moves at a hand's pace for a recording.
