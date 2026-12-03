# validate.sh: what each unit's comment used to say

The reasoning behind `.github/scripts/validate.sh`'s units, moved out of its comments verbatim, by unit. The script keeps one line of why and a pointer here. Dates and names are as written then.


## unit_stowtest

Driven through the REAL screen, because the rule has been wrong three times
and the first of those was not about the rule at all — the flag lived on
`SectorScreen`, which Router rebuilds on every jump. No assertion on the
predicate can see that. This one presses the button, jumps, and checks the
rail on the screen Router built afterwards.
The two exit-time reports Godot emits when a headless run has had a Control
tree in it: the process ends holding the theme's font. A statement about
teardown, printed after the test's own verdict — and scoped to this line, so
no other step stops failing on a real leak.


## unit_dockflytest

DOCK only at the station itself (Jon, Oct 18, "dock:A"): at the system's edge
and at a world, no DOCK on LOCAL or the map, no station side, and the door
refuses; flown to the station, DOCK is offered and docks.
Docked (Jon, Oct 27): LOCAL greyed on the HUD with "Docked. Press UNDOCK to
leave."; Tab never lands on LOCAL; the map's FLY HERE, WASD and GO and the
chart's JUMP refused and reading DOCKED; STATION, the map's DOCK and PARTY's
LEAVE go straight back in, never by LOCAL. Each old way off the berth is
refused, and made after UNDOCK leaves nothing of the berth behind.


## unit_derelicttest

Jeremy, friends' alpha: a heavy pilot claimed the hull blind, got a light frame,
and had given up "Strip it for scrap" for it. On the real LOCAL at a light, a
medium and a heavy frame, in all three layouts: the claim's card names the
weight, the page passes the box test, YOU CHOSE names it, and the hull found is
that one, the same with the loot stream moved and another seat. Then the
frame's SCRAP on the rail (where LEAVE IT was) pays the strip's credits and
crate, once, after a backed-out TRANSFER and a save and load; and on the map.
A frame still on offer is paid, not lost, when a second claim or the yard's
TAKE IT replaces it, and the log says its crate is in SECTOR LOOT. SCRAP +105
fits the rail and the map; a VERSION 36 save's found hull keeps LEAVE IT.


## unit_orbitworldtest

Jon, Oct 21: "I want the planet you are orbiting to be large in the
background (you are close to it)." Four seeds through the real doors with the
ladder on: launch, every world of the start system, a jump on and a station's
system flown to for the first time (FLY HERE, GO), LOCAL by the HUD's tab, by
Tab and by GO, and CONTINUE: the sky's world on LOCAL's first frame is the one
the ship orbits, at least the look's size, under your ship and clear of the
HUD and the goal line; LOCAL pressed mid-arrival draws that world too.
600 s: its tour flies every leg on map time since ruling 20 (about 24 s a
flight, where they took 4 to 12): 310 s alone on the Mac (Oct 31), past the
300 it had (137 s on Oct 30).


## unit_content

NEITHER OF THESE WAS IN THE GATE AT ALL, which is how the export and the page
drifted apart in silence. PASSIVE_AXIS values became arrays while the exporter
still called String() on one; a gauge came out as the four characters
["hull"], the JSON stayed valid, the page kept rendering, and every gauge chip
vanished. Nothing errored at either end — it was found by looking at a table
that had gone blank.

Both ends check now and both run here. The exporter vets its own rows against
the vocabulary the GAME defines, and the page throws on a gauge it does not
recognise rather than rendering an empty cell.


## unit_ashtest

The ship's AI (Jon and Ashlee, Oct 17; docs/ash.md). Her thirty approved
lines, character for character against docs/ash_lines.json; each moment fires
its own (launch, a new hull, the hull failing, over the heat cap, a big haul,
one more wreck, doubt); the quiet after a line, one line a fight, never during
a drag or the enemy's turn; nothing after the ship is lost; hints win; her face
8 to 12 changes a second while she talks; and the box test on 65 screens, LOCAL
and fights of one to three ships in every weight, against the HUD, the goal
line, the hand, both ships and their words, plates, ovals and numbers.


## unit_twinsitetest

Ruling 20 (Oct 30), two suns on the real map: star B hit where its sun is
drawn, named, its FLY HERE flown and its close orbit ridden; the map leaves
the ship there and puts it back; a partner there drawn where it said, and on
an orbit at the orbit's drawn size. Oct 31: a ship settled round star B, both
suns or one star comes back on that orbit, by LOCAL and by the save's rows;
the map left on a flight's coast puts the ship where it was going; no words
across the other sun; a capture at star B drawn as it is flown; LEAVING while
held alongside to go; it quits with a flight plan still on a worker (that
crashed the quit, signal 11); and the map drawn again round a flight (a style
or GRAPHICS change) carries its errand on: a GO's event once, the map open
again (a GO cut short kept the map shut until it was left). Nov 1: each
star's facts as it is drawn (star B the K5 orange dwarf, masses as the
pulls), AROUND (never ROUND), no event card wider than the column, and a GO
that leaves the view open (hover, wheel, drag) and still runs its event once.
Nov 2 (ruling 23, the pair turning): about 140 s alone with its lap sweeps;
289 s on the CI runner, which killed it at 180 and nearly at 300.


## unit_hulldamagetest

James, a playtester (Oct 17): ships get big holes in them, and ships can't
have holes. Jon picked D (A+B+C mixed per hit, `HullHitFx`), the game's; A, B
and C are its parts. Each on a light, a dark and a white hull at both sheet
sizes: no near-black blob, every mark on the hull's own pixels in its own
colours (or burnt metal), every glow the heat ramp's and changing shape 8-12
times a second, the same seed the same marks, more marks as the hull goes, D
quieter than the older marks; then the real fight, D the default on every
ship but the Custodian (the older marks).


## unit_fightopentest

Jon, Oct 13: "When the enemy ship enters.... the ships pop up and the drawer
pops into view.... can we have the opposite of the fight ending screen".
Animated headless at 60 fps, through the real screens: the core's ENGAGE, an
event's THEY ARE FIRING, a pack of three started on LOCAL, and an ambush met
on arrival. Every frame: nothing (your ship, plate, bands, rails, each
contact's box, readout and intent) jumps over 10 px or pops in or out, no
frame is faded dark, nothing overlaps the rising band, no card / END TURN /
FLEE / HAIL / pile takes a click before the band settles (and they do after);
an ambush keeps its contacts and hand until your ship has arrived.


## unit_midjointest

Nov 5, the same-second mismatch and the review's holes: a ship that asked for
its own enemy and was seated in a partner's fights the partner's (hulls,
intents, what SAVE & EXIT restarts, "VELA got here first."), on the host and
as a guest of a host in this process; SAVE & EXIT and ABANDON leave the
party's crew (nothing here runs a turn with no hull), CONTINUE joins again,
grown once; a join answered on the kill goes to the win; an ambush at a
partner's fight says so; a slow host is waited for, not fought around, and
an answer that lands after SAVE & EXIT is left again.


## unit_orbitpreviewtest

Jon, Nov 22, the destination panel B: a picked system on the star chart shows a
small map of its orbits. It is read off SystemLayout.of before a visit, so it must
be what the sector map draws on arrival, and reading it must move nothing. The
reasoning is in docs/why/OrbitPreviewTest.md.

## unit_wrecksitetest

Jon, Oct 14: "each planet or POI you can visit should contain its own
wrecks/fights." A wreck lies where your ship was when it died (Jetsam.site);
LOCAL draws that place's wrecks and no other's, each with its own death and
marks; a save keeps the place, and an older save's wrecks show everywhere.
Jon, Oct 15: what is left in a wreck you have opened is under SECTOR LOOT too,
from anywhere in the system, claimed as the wreck's own.
Jon, Oct 17: "fix destroyed ships from going on top of you when you edit your
ship after a fight" -- every door off LOCAL and back (the cutaway with a part
moved in it was the one) leaves the wrecks where they lay, off your hull; and
"destroyed ships still show up in other systems" -- a real jump draws none.
Fit means nothing overlaps: no wreck's words on the world you orbit, and no
wreck's picture on it while the pile is a fight's worth.


## unit_outcometest

The reward stack over your ship on the real LOCAL with the HUD: the real outcomes OutcomeCheck finds
(Jon's lifepod, credits and a part, credits and fuel, a part alone, nothing, credits alone, the most
changes, a reading's DATA and fuel), the stats the run moved said in the bill's order, a +N ITEM when
something landed on the pile, and the stack's rows and words off each other and off the event tag.
Until Nov 28 it tested the band's outcome looks; stage 2 of the ship layout deleted the band.


## unit_soundmomenttest

The free half of the Oct 17 sound plan (`Audio.FX`, one switchable row a
moment). Audio is off headless, but while it tapes it makes every decision
(limits, suppression, the pick, the caps) and writes it down: through the real
fights, deaths, your ship's loss and the ladder, each picture's own `moment`
against what was heard -- the band, plates on and off, a hit partly taken,
vents and their sputters, deaths G, N, O, P, the Hellbender's furnace and pops,
C1c's split, power_off and no page click into RUN ENDED, the chrome sliding
and the side bar's decode.


## unit_packlayouttest

Jon, on three enemies piled on each other: no ship, wreck, name, hull bar,
chips or intent may overlap another enemy's, or yours. Every pair and triple
of the pictures a fight can bring, every triple with a wreck in it, and
LOCAL's rows of up to twelve wrecks, in the formation (B, the game's) and the
column (C): three or more blocks drawn from their half sheets, every box
apart, inside the view, your ship where it stood; each fighting ship's shield
oval clear of its words, name, bars and chips and of every other block (Jon,
"shield:A"); in B the gaps across a rank even (within 4 px at 1080p), the
gaps between ranks even, every gap at least 24 px.


## unit_chartaheadtest

A new run builds its chart's star field on a worker while the hull is
picked (`MapChart.build_ahead`): the first STARCHART or Tab used to stand
still for the build (350-420 ms on the PC, 300-560 ms on Jon's Mac).
Headless, three galaxies, the real doors: the chart stands at the size the
field is built for, opening it builds nothing, and the field is the one the
chart builds itself, list for list; built while other galaxies are written
over Run, it is still the run's. And the title's shader warm (`ShaderWarm`)
draws the shaders the map draws with.


## unit_artcheck

THE SIZE MISTAKE IS THE INVISIBLE ONE. Everything else about a sprite is
visible the moment you look at it; a module eight pixels too wide, or a card
illustration that is 92x61, is not — it draws, it reads, and it is quietly
wrong on one screen nobody opened. This check has existed since the module
batch and was never in the gate, which meant 119 assets were vouched for by a
command somebody had to remember to type.

IT PASSES WITH ART MISSING, on purpose. Enemies and sector places are still
drawn procedurally and that is the designed fallback, so what is counted is
coverage and what FAILS is a file that exists and does not fit.


## unit_fittest

THE GATE'S BLIND SPOT, CLOSED. This has existed for a long time and never ran
here, so it went eight failures deep without anybody hearing -- six of them a
real break: a module could not be picked up off the hull at all, because an
overlay had been added to a PanelContainer, which lays out every child it has
and ignores their anchors, so an invisible box the size of the panel sat in
front of the ship eating the drag. Nothing looked wrong.

It was left out for a while as "flaky, about one run in six". It was not
flaky. It picked the first EMPTY cell in the hold to drop onto without asking
whether the part fit there, and a Widowmaker is four cells wide in a five-wide
hold -- so when the mount order happened to put the big gun first, the hold
correctly refused the drop and the assertion failed. Calling that flakiness
and reaching for a timing fix is why it took two tries: a bounded wait cannot
make a fact true that was never going to be.

Six seconds, and fourteen consecutive passes.


## unit_parseall

`--check-only` DOES NOT SEE EVERY FILE. CoFightTest.gd sat un-parseable for
five days while it reported zero errors, because it only reaches scripts the
scene tree pulls in -- and the out-of-band harnesses are loaded by hand, at
the moment somebody runs them, which is never in CI. This loads every .gd in
the project and reports the ones that will not.


## unit_rngtest

Neither of these was in the gate, and both guard a rule the codebase leans on
hard. `-- rngtest` is what enforces the named-stream rule: draw from the
global generator for anything that decides something and a run stops replaying
from its seed, which in co-op means four machines quietly disagreeing about
the galaxy. `-- nettest` stands four — now eight — peers up in one process.

The cost of their absence was not hypothetical. MAX_PLAYERS went from four to
eight and NetTest went on asserting four in nine places; it had been failing
ever since and nothing said so, because nothing ran it. That is the whole
argument for these two steps being here.


## unit_sim

The repo's actual regression test. It has already caught an infinite draw
loop and a structural map flaw; a balance change that crashes a run shows up
here and nowhere else.

READ `errors`, NOT `wins`. This is a smoke test, not a measurement. The run is
unseeded and 40 runs is far too few to say anything about balance: three
consecutive runs at one unchanged commit gave 23%, 30% and 35%, and across one
day of pure UI work the same gate printed 45%, 40%, 25% and 8%. Nothing in
those numbers was a change to the game.

So a win rate here is worth roughly +/-15 points and cannot detect a real
economy shift. `ROADMAP.md` records the honest figures: 200 runs is +/-4, and
500 is what a conclusion costs. Quoting this line as a result -- which is easy
to do, because it is the number the gate prints -- says something the gate did
not measure.


## unit_pysyntax

Syntax only. Rendering needs numpy, scipy and soundfile and writes ~850 MB,
which is not what a pull request check is for.

The interpreter is found by RUNNING it, not by `command -v`. On Windows,
`python3` is a Microsoft Store alias stub that exists on PATH, satisfies
`command -v`, and then refuses to run — so the absent-and-skipped branch never
fired and this step failed on every laptop in the project for a reason that
had nothing to do with the code. Windows installs the real one as `python`.


Since then a missing interpreter fails this step like the other python steps, via `gate_no_python`; the "absent-and-skipped" branch described above is gone.


## unit_musiclab

THE LAB IS THE SOURCE OF THE MUSIC, so it gets checked like source.

`music/lab/tk_music_lab.html` is the one file every cue lives in -- the notes,
the instruments, the effects, the arrangement. The oggs under
`assets/audio/music/` are RENDERED from it and the JSON under `music/songs/`
is DUMPED from it, so neither is worth checking: they cannot be wrong on their
own, only stale.

`check_cue.mjs` fails on exactly two things, a held note grinding against its
chord and a cue playing a pitch it has sworn off, and prints everything else
as a note -- off-chord strong beats and repeated notes are usually deliberate.
`check_lab.mjs` drives the page headless: tabs, transport, scrubbing,
settings lines, and no errors on the console.

SKIPPED RATHER THAN FAILED when node or the dependencies are absent, the same
bargain the Python check above makes. The tools need `npm install` in
`music/tools` once per machine, and a fresh clone has not done it.


The "bargain the Python check above makes" no longer holds for python: a missing interpreter now fails. Missing node or its dependencies is still a skip.


## unit_versionguard

THE GUARD THE VOCABULARY PASS NEEDED AND DID NOT HAVE. That pass renamed keys
in three persistence surfaces and raised none of the numbers guarding them.
Nothing failed: a save stamped with the current version was read with keys
that were not in it and came back as a galaxy with no contracts, two co-op
builds shook hands and drew every partner unbranded, and every run ever flown
stopped unlocking its manufacturer.

The vocabulary check below could not have caught it and neither could any word
grep, because BOTH SPELLINGS ARE LEGAL. What changed was the shape.

Run against this branch's diff from main, or against the last commit when
there is none. It found all four surfaces of the August break when pointed at
it after the fact, and a fifth nobody knew about -- five save keys renamed
stoker_* to hellbender_* at a version that did not move.
FOUND BY RUNNING IT, for the reason the audio step below already gives: on
Windows `python3` is a Store alias stub that satisfies `command -v` and then
refuses to run. This step was written with `command -v` first and failed on
this machine immediately, which is the comment down there doing its job.


## unit_enclint

WHY THIS IS A GATE AND NOT A HABIT. Every fault it finds was found by hand
first, one encounter at a time, by a person reading prose -- a dominated
choice, a walk-away that spent the encounter, credits paid to an empty sky, an
encounter reaching into the hold. All of them are patterns. Only "this reads
weird" needs eyes, and eyes are wasted on the rest.

BASELINED, so it could be switched on the day it was written. The table had 35
findings the moment the linter existed; a gate that failed on all of them
could only ever be turned on after a cleanup nobody had time for, and eighty
new encounters were about to arrive. `--strict` fails on what is NOT in
`tools/encounter_lint_baseline.txt`, so old debt stays visible and stops
blocking new work.

THE SHORT STYLE (check 9, Nov 15). Jon ruled that reading is a chore: an
encounter's body is one sentence and each result is one sentence, with nobody
quoted and "leviathan" for the big creatures. Those are errors, not review
items, because the whole table was rewritten to them the same day, so there is
no old debt to baseline; a second sentence creeping back in is the long prose
returning one line at a time. The old check 9 went the other way (a review
item under 300 characters) and is gone.


## unit_prose

Two tools, one question each. `prose_grade.py` holds the encounters to the
reading level: grade 7 or under, 17 words a sentence on average, no sentence
over 22 words (re-ruled 2026-10-13 for all player-facing text; it was grade 5
from 2026-09-12). Every encounter meets it, so it needs no baseline. The rest
of the text is reported by `prose_grade.py --all`, not gated. The grade is a
ceiling, not a goal: prose_tells' "fragments" flag is the floor.
`prose_tells.py` reads EVERY player-facing string for the tells the
encounter-prose skill lists -- "It is not X. It is Y." past one an encounter,
"which is the point", a summing-up closer, a dash, "round", hands in an
encounter -- and is BASELINED like the linter above: what predates it is a
ruling for Jon, not a lint failure. Its REVIEW list never fails the gate.


## unit_vocab

A VOCABULARY RULING WITH NOTHING CHECKING IT DECAYS BACK. This project spent
months with four words for one concept -- house, maker, man, manufacturer --
spread across 42 code files, a save key, a network wire key and eleven
documents. Ruled 2026-08-24: the word is `manufacturer`. They manufacture
parts for spaceships; they are corporations, not families, and `house`
imported a dynastic register the setting does not have.

THE MATCH IS CASE-INSENSITIVE. It was not, at first, and `GROUPED BY HOUSE`,
`THE HOUSE PERK IS REROLLED` and eleven more upper-case comments walked
straight past a guard whose whole job was to catch them. A vocabulary check
that only sees one casing is a vocabulary check that lies.

Three exemptions, all deliberate, all narrow:

  1. The LAN idiom -- "friends in the house", "outside the house" -- is
     English about people under your roof, describing local-network play.
     Renaming it produces nonsense.
  2. "maker's mark" -- the stamp a craftsman leaves on the work. A real
     English term, used in an art prompt and in an insurance document.
  3. "Widowmaker" (a gun) and "gatehouse" (a building) are words that merely
     contain the string.

  4. A retired word in BACKTICKS or as a QUOTED KEY is being NAMED, not used.
     `"chassis_maker"` and `"makers"` are keys sitting in files on players'
     disks. The readers that still honour them are the fix for a rename that
     shipped without raising the numbers guarding it, and a version ladder
     saying a key moved from `makers` to `berths` is doing the same job.
     Banning the old spelling from the code that has to READ the old spelling
     would force a choice between a green gate and a working load.

     Deliberately narrow: the quotes or the backticks have to be there.
     `var maker := ...` is still caught, which is the vocabulary this rule was
     written for -- checked by dropping such a file in and watching it fail.

BRAND AND MARQUE were added after they were used to route AROUND this check:
a rename hit the guard on `maker`, and a synonym went in instead -- first as a
local called `brand`, then as `marque` in a comment. Neither was on the list,
so neither failed, and the vocabulary the list exists to protect drifted
anyway. A guard that only knows two of a word's synonyms teaches people the
third.

BRANDED AND UNBRANDED ARE DELIBERATELY NOT HERE, and this is the line: the
banned usage is the NOUN standing in for `manufacturer`. `unbranded` means
"carries no manufacturer", which is a real state a part can be in -- it is on
screen as UNBRANDED SALVAGE and there is no one-word replacement -- and
retiring `branded` while keeping its antonym would leave the pair incoherent.
`-w` treats both as their own words, so they pass by construction.

NOT `-w`, AND THAT IS THE POINT. To grep, an underscore is a word character,
so `-w house` does not match inside `delivery_houses` -- and every compound
identifier in the codebase was invisible to this check. It was found the
expensive way: `RunState.delivery_houses()` was renamed, `StarchartScreen`
was not, and opening the chart printed "Nonexistent function" while the
guard stayed green. The boundary below treats an underscore as a separator
and still ignores `widowmaker` and `gatehouse`, where the preceding letter
is alphanumeric and there is no boundary to match.

If you are adding a sixth, the bar is: would a person say this out loud?
Two passes once, while the archive's prose needed a skip for the short
word. That prose went with the ARCHIVE (Oct 22), and both passes now run
everywhere.


### unit_vocab, second note

The same check for prose. docs/archive/ is out of scope on purpose -- those
files describe a moment and are kept stale deliberately.

Two exemptions here that the code does not need: "house style", the
publishing idiom for a publication's own conventions, and the line in
docs/README.md that states the rule, which has to name the words it bans.

## unit_cometflighttest

The comet's three spots as flights (CometFlightTest): a comet forced into up to
25 systems a seed over four seeds, every world's orbit to every spot planned
and one in four flown. Found and clean in 99%, settled and held within 0.5 px,
the comet met there, never inside a sun's keep-out, and click to settled at
each spot within Jon's limits (Nov 9, "M1"): median 4.5 s, 90th 7.5 s, worst
8 s. It measured 4.30/6.92/7.42, 3.42/5.92/7.44 and 2.55/4.89/7.49 s for the
far, near and star spots when the limits were set; about 90 s.

## unit_arrivesidetest

The side and way round a flight arrives (ArriveSideTest; Jon, Nov 10, "S3", the
choice dropped Nov 11): on the real map a click on either half of the selected
world, Shift up or held, arrives on the lit side going with its spin, the tag
says nothing of sides and the line drawn is the one flown; then
the solver alone over real systems, every sided or sensed flight landing as
asked. About 60 s.

## unit_cometcatchtest

The catch on the real map (CometCatchTest): the race planned for all three
spots, the comet's page offering them, a spot flown to and waited at, the pass
down to LOCAL with the reading open, the ship back on its spot after, and TOO
LATE twice, neither flown to. About 34 s.

## unit_jumpshadertest

Every jump shader compiled by a real renderer, and every landed film's stage built and
drawn through the real Router (JumpShaderTest). Headless runs use a renderer that compiles
nothing, so at the jump films' merge (Nov 11) a shader with a `return` in `vertex()`
passed JumpSeqTest and would have shipped a film that draws nothing. The sheet draws each
`shaders/jump/*.gdshader` on a rect, then plays every film to its commit, with an engine
logger that fails on any error; a shader that does not compile prints `SHADER ERROR` and
`Shader compilation failed`, which it counts. Checked by adding two broken shaders: both
failed it.

It is the gate's one windowed unit. On Windows it opens on the hidden desktop (TK_HIDDESK,
which gate_land.sh's env.sh finds) with the real binary, never on Jon's screen; on Linux CI
under `xvfb-run` with Mesa's software OpenGL (the workflow installs both); with no display
and no xvfb-run it fails, since a check that cannot run has not passed. Nothing in it is
timed: it counts errors, so a busy machine only makes it slower. Exit-time leak reports of a
windowed run are allowed; an error while the films play fails in the sheet itself.
About 40 s on the PC.

On CI it timed out from its first run (Nov 11, 600 s killed, 6 or 7 of the 11 films played,
about 80 s a film against a few seconds on the PC): Mesa's llvmpipe draws every frame on the
CPU, the films are 529 frames each at the harness's 1920x1080 window
(`DisplaySettings.leave_launch_window`), and four Godots share a 4-core runner. Nothing hangs;
it is slow. The Linux xvfb branch now passes `--resolution 960x540`, the project's own size,
which `leave_launch_window` leaves alone: a quarter of the pixels, every shader still compiled
and every film still played to its commit. The Windows and `DISPLAY` branches keep the full
window. At 960x540 all 11 films played and the sheet printed PASS (PR #76), yet the unit was still
killed at 600 s: either the run took just under 600 s and Godot was killed in shutdown, or it
finished early and Godot or xvfb-run did not exit. The log has no clock, so the sheet now
prints `[t] ... at N s` after the shaders, each film and the verdict, and the unit counts a
kill after the verdict line as the verdict (with a note), since the verdict is what it
judges. Read the `[t]` lines: if the verdict is near 600 s the unit is plainly slow, so
set the limit to twice that and cut work; if it is early the hang is at exit.

It runs alone, after the pool (`SOLO_UNITS`). The first two CI runs at 960x540 (PR #76) showed why:
the same build finished all eleven films inside 600 s once, and on the next run had drawn six by
538 s (shaders at 91 s, the first film at 239 s, then 55 to 78 s a film). The difference is the
pool: llvmpipe rasterises on every core, and so do the other Godots. The sheet prints
`[t] ... at N s` lines so a log says where the time went; set the limit to twice the solo time once
a CI run has shown it.

Alone it was still too slow (PR #76, third run): shaders at 55 s, then 43 to 145 s a film, seven
films by 572 s. Going from 1920x1080 to 960x540 had barely moved the time per film, so the cost is
per frame, not per pixel: each film is 529 or more frames and llvmpipe draws about 8 a second. On
CI the unit therefore runs at `--fixed-fps 15`: the engine steps a quarter second of film a frame,
so each film is a quarter of the frames. Every shader still compiles and every stage still draws;
what CI no longer sees is the frames in between, which the local gate (a real GPU, 60 fps) does.
That run (43559236187) took 3:16 alone and passed, so the limit is 400 s, twice its CI time.

The same three CI runs (Nov 14) showed four other units past half their limit, against the rule
that a limit is about twice the unit's CI time: `stationdecktest` took 194 to 242 s against 240
(it was killed once at 240 s, red for no fault of the code), `flighthand` 176 to 313 s against
450, `wrecksitetest` 132 to 233 s against 420, `laddertest` 257 to 275 s against 540. Their limits
are now 480, 630, 470 and 560.

## gate_jobs

Jon, Nov 16: the PC has 16 logical CPUs (8 cores) and 32 GB, and six at once took 26:35
(the units add up to 124 minutes). The default is now twelve, still never more than one a
core (a 4-core CI runner stays at four) and never more than one per 1.2 GB of memory (a
headless Godot holds about 600 MB; MemTotal from /proc/meminfo, which Git Bash and Linux
have, or hw.memsize on a Mac, where `tools/dev/env.sh` still sets three on 8 GB or less).
`GATE_JOBS` in the environment still wins. `tools/dev/tests_for.py --run` uses the same default.
Measured the same day on the PC: twelve took 22:13 against six's 26:35 (the pool 15:47 against
20:14; import and the SOLO units are about 6:25 either way), and the units add up to 188 minutes
against 124: eight real cores, so each Godot runs about half as fast. The slowest units stayed
under two thirds of their limits (`laddertest` 302 s of 560, `wrecksitetest` 220 of 470,
`stationdecktest` 199 of 480).

The SOLO_UNITS rule is unchanged: a unit that times something on the wall clock runs alone.
Units still in the pool whose harness reads the wall clock without `--fixed-fps` were read for
this change; none was moved, but these could fail on a starved CPU and are the first to look
at if twelve proves flaky:

- `chartaheadtest`: `ShaderWarm`'s quiet window is checked to 50 ms and, on the node's own
  input, to 1 ms (`_quiet_until >= now + QUIET_MS - 1`): a descheduled thread fails it.
- `nettest`: "a shot of two billion hits returns promptly" is under 2000 ms of wall time.
- `killholdtest` (8 s and 12 s windows), `wrecksitetest`, `subjecttest` and `cutawaytest`
  (3 s for a cut to finish): deadlines on animations that advance by real frame time, so
  they hold unless a frame takes seconds.

The rest (`midjointest`, `menutest`, `bindtest`, `hinttest`, `quittest`, `boardsigntest`,
`torntest`, `scrollcheck`) only wait with a deadline for a screen to arrive, or print how long
a phase took (`twindrawtest`, `flighthand`, `mapperftest`).

## crash-retry

Jon, Nov 16, after `jumpshadertest` exited 139 in a gate and passed when run again alone. A
Godot that dies of a signal (exit 132 to 136 or 139: SIGILL, SIGTRAP, SIGABRT, SIGBUS, SIGFPE,
SIGSEGV; Git Bash turns a Windows access violation into 139) is run once more, in
`run_godot` and in `unit_jumpshadertest`, which starts its own Godot. Its output says
`note: NAME retried after crash (exit N)`, the crashed run's log is kept beside the new one as
`NAME.log.crash`, the time table tags the unit, and a "Retried after a crash" list follows it
even when the gate passes, so a flake stays visible. A run that printed a FAIL line, reported a
script error or hit its limit (124) is never retried; neither is 130 (Ctrl-C), 137 (killed) or
143 (terminated), which are someone stopping the gate. A second crash fails the unit as before.

## Pinned downloads

Above the Godot install step and on each `uses:` line of `.github/workflows/validate.yml`:

```text
The runner downloads a Godot zip from the project's release page and runs it. The
install step now checks the zip against the SHA-512 the Godot project lists for that
asset in the release's `SHA512-SUMS.txt` (read Nov 14: line 18, `Godot_v4.7.1-stable_linux.x86_64.zip`,
`4ccdab7a...a2de9`, and checked against the downloaded file's own hash) before it
unpacks anything. A different file under the same name stops the step. A new `GODOT_VERSION`
needs its own line from that list in the same commit.

The three actions (`actions/checkout`, `actions/cache`, `actions/upload-artifact`) were
named by tag `v4`. Each is now the full commit that `v4` pointed at on Nov 14, found with
`gh api repos/actions/<name>/git/ref/tags/v4` (a plain commit, no annotated tag to follow), with
the tag kept after it in a comment. The versions in use are the same; a later `v4` fix reaches
the workflow when someone raises the pin.
```


## unit_tradetest

Dec 1, co-op trading (PROTOCOL 21): `-- sheet=TradeTest`. Three ships on loopback
give credits, scrap and a part; every refusal (HOLD FULL, NOT HERE, IN A FIGHT, NOT
ENOUGH, LOST) leaves both purses as they were; the host drops repeats, strangers and a
yes from the wrong ship; and a receiver, giver or host leaving with a give in the air
never doubles it. Then the ship side on the real Run. docs/why/TradeTest.md.


## unit_partylayouttest

Dec 2, the PARTY screen's six equal panels (Jon): `-- sheet=PartyLayoutTest`. In the
game's card area and a smaller one: six panels of one size tile it with no overlap, and
the grid picked gives a 6 x 6 hold the bigger cells; then for 1 to 6 partners, here or
lost, every hold from 4 x 2 to 6 x 6 and three ship sizes: name, facts, hold, ROOM and
ship stay inside the card and apart, the hold is whole cells, and no cell is under 6 px.
docs/why/PartyCard.md#card-plan.


## unit_revivetest

Dec 2, the co-op revive (PROTOCOL 24, Jon): `-- sheet=ReviveTest`. Three ships on loopback:
a lost ship is a DISABLED wreck, a partner in the same system hitches it, it moves with its
tower, UNHITCH leaves it where it is, a station's system repairs it, a tower lost or leaving
lets go, and when every ship is a wreck the run is over for all of them. Then the real Run:
2x fuel a towed jump, a jump the tank cannot pay not offered, 1/4 hull free with the hold
kept, a wreck given up ending as a death, and solo dying as before. docs/why/ReviveTest.md.
