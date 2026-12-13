# Three Kelvin — handbook

*The long-form half of what used to be `tkg/CLAUDE.md`. That file grew to 1,120
lines and every one of them was loaded into every session, which is the wrong
place for reference material: an agent needs the rules and the commands in
context and needs the screen-layout arithmetic only on the day it touches a
screen.*

*So this is the reference and `CLAUDE.md` is the index. Nothing was deleted in
the split — every section below is the text that was there, moved. What changed
is that you now have to open it, which is the point.*

---

## Developer Mode, and the Graevor focus

Two switches decide how much of the game is visible. Both are deliberate and both
will mislead you about the state of the project if you do not know they are there.

**`DevMode.enabled` — a `[ ] DEVELOPER MODE` checkbox in the corner of the title
screen**, persisted to `user://settings.cfg` under `[dev]`, **defaulting ON in the
editor and absent from exported builds** (see below). It is
the god-mode switch: it unlocks every manufacturer, shows the HUD's CARDS tab, and
shows the star chart's view-mode buttons. Turn it off to see the game a player sees.

- Controls behind it are **not built** rather than hidden. A hidden node still takes
  layout, still takes focus order, and still has to be reasoned about by whoever edits
  that screen next.
- Which means anything long-lived has to be told. **The HUD is constructed once in
  `Main._ready()` and outlives every screen swap**, so it keeps whichever tabs it was
  born with — hence `Sig.dev_mode_changed`, which `HudBar` rebuilds on. A screen
  built per visit (the chart, the chassis select) just reads the flag.
- **Flipping it must not restart anything.** It used to call `Router.show_launcher()`,
  which rerolled the title screen's galaxy; the checkbox now repaints in place.
- **It exists only in the editor.** `DevMode.available` is `OS.has_feature("editor")`,
  so an exported game (debug or release template) builds no switch on the title screen,
  and `enabled` stays off whatever `settings.cfg` says; `toggle()` and `save()` do
  nothing there and never write a `[dev]` key. In the editor it is ON by default, which
  is right for the people running the editor. `godot --path . -- asrelease` plays
  without developer mode from the editor, but on your own profile (settings, suspend
  save, flight record) and with loose `res://` files an export leaves out, so it is not
  the build a friend gets: for that, launch the export from a clean profile. `-- devtest`
  (in the merge gate) checks both sides.

**`DB.ACTIVE_MANUFACTURERS = [&"graevor", &"pyrath"]` — only Graevor and Pyrath parts
DROP.** Pyrath joined on Oct 17 with its 25 parts. `STARTABLE` is still all seven, so run
start still offers seven manufacturers and their attribute signatures still differ. The
combination is intentional and has a cost worth stating plainly: a ship of one of the other
five never finds a second part of its own (their 3+/5+ set bonuses were **unreachable
while the loot was narrowed**, until the sets were removed on Dec 7). When the pool was Graevor alone it cost six points of win rate
(measured; see Current state). Adding a manufacturer back is one line.

**The whole-map reveal was deleted rather than gated.** Dev mode should not include not
playing the game, and the chart's whole subject is the map you have earned. Nothing was
ever reachable through it — jumping has always been gated on `Run.can_jump_to()`.

---

## The economy — one file, three prices

`Market.gd` owns every number anybody pays. Read its header before changing a
constant; the short version is that all three prices are fractions of one base
value, which is what makes the ordering true by construction rather than by review:

| | multiple of base value | who sets it |
|---|---|---|
| **melt** — what a part breaks down to, anywhere, with no station. **The player calls this SCRAPPING** | `MELT` 0.80, ×1.4 with `salvage_rack` | nobody. It is the floor |
| **bid** — what a station pays you | `ask × SPREAD` 0.62 × market saturation | the place, through `ask` |
| **ask** — what a station charges | `MARKUP` 1.5 × `ask_index` × `demand`, floored at `ASK_FLOOR` 1.20 | the place |

**One operation, two names, and that was the confusion.** SCRAP and MELT were never
two things: `RunState.scrap_module()` has always priced by `Market.melt()` and has
always worn a SCRAP label on screen. The refit screen briefly showed both, which made
it look like a choice; the melt cell is gone and scrapping is the survivor. `Market.gd`
keeps the name `melt()` because it is the FLOOR in the price ordering above and that
ordering is what `-- market` proves — renaming it would rename the invariant.

`ask_index` is how dear goods are HERE (development, then depth). `demand` is how
badly this place wants THAT manufacturer, and it is the whole cross-system economy in four
lines: 0.78 in the manufacturer's own space, 1.26 in a rival's, 1.25 for unbranded relic and
organic tech that nobody presses more of anywhere. It is derived from `manufacturers`, which
the chart already prints on every system — so the trade map is a map you are already
reading, and `Market.trade_line()` says it in words on the chart and at the dock.

Four things about it are load-bearing:

- **`MELT × MELT_PERK` must stay below `ASK_FLOOR`.** 1.12 against 1.20 today, a 7%
  margin. This is the whole invariant. `-- market` fails loudly if it is crossed.
- **Melting is a discount, and the discount is the design.** An average market pays
  about what melting used to pay outright; a market that wants your cargo pays half
  again more; melting is what you take when there is no market in reach. The floor
  moved down so that a ceiling could exist. Raising `MELT` back toward 1.0 does not
  make the game more generous, it makes the market pointless.
- **Selling into a market saturates it** (`_saturation`, 0.93 per sale, floored at
  0.6). Without it one good system absorbs an unlimited hold at one rate, and the
  question stops being *how far do I haul this* and becomes *carry everything to the
  best place I have seen*.
- **Buying to resell is deliberately thin** — a few percent between the cheapest ask
  and the richest bid. The real trade is loot you did not pay for: melt it in the
  yard that built it, haul it to the yard that cannot. A pure trading loop that
  out-earns playing the game is the failure mode here.

**Materials** (`DB.MATERIALS`) are the second half. Exotic comes off megafauna and
pulsars, relic off deep wrecks and precursor parts. Both come from PLACES, which is
the whole test — see the alloy row in the rulings table for the one that failed it.
They are spent at the **fabricator** (`Fabricator.gd`, recipes in `DB.RECIPES`), the
LABORATORY deck, which every station has at every level (Jon, Nov 3: all five decks at
every station). It used to gate RELIC ANALYSIS behind Development ≥ CITY; now a developed
system is worth the fuel for its price (by `Market.service_index`, 45 credits unclaimed
to 30 at a capital), and a recipe's `dev` gate waits for one that needs more. A recipe is
`{cost} -> {one effect the game already applies}`, so adding one is a dictionary
entry. If you find yourself branching in `_apply` for one recipe, add a `kind`.

One recipe ships today (RELIC ANALYSIS); there were four before alloy was retired. That is the stage crafting
stands on, not crafting: the ledger, the recipe shape, the resolver and the place it
happens. Recipes that reach into a
specific module in the hold need a target and a picker, and that is the next piece.

---

---

## Art direction

**Lush objects in a cold void.** Stardew Valley's craft density applied to space — but
lushness is *detail density, not warmth*. The emptiness stays cold and lonely;
everything in it is rendered with obsessive care.

- **Perspective: edge on.** Flat side elevation, camera level, no top surface. Lit from
  above: bright top edge, mid flank, shadowed underside. Hardpoints sit along the dorsal
  and ventral lines. Nose points right, toward whatever you are facing. **REVERSED** from
  3/4 + two-plane lighting; `docs/art/ART_CONTRACT.md` §2a records why and what it cost.
- **The void is never flat black.** Deep indigo-to-black dithered gradients with nebula
  wash coloured per region. Cheapest richness available, and it gives regions colour
  signatures (Graevor rusty amber, fauna teal bioluminescence, precursor violet).
- **Objects are lush.** Weathered plating, stencilled hull numbers, decals, lit viewports
  with interior detail, station windows with warm light and silhouettes inside, barnacles
  and scars on megafauna. Spend the pixel budget here.
- **Warm/cold is lighting logic, not a saturation cap.** Objects are richly coloured but
  coldly lit, with warm rim light from your own reactor. Heat glow reads because it is the
  only *self-emitted* warmth in frame.
- Native 960×540 in a 1920×1080 window — integer scaling, ×2. Hull art is
  drawn on 268×92, 324×112 and 392×140 canvases (light, medium, heavy).
- **Silhouette reads chassis; modules read faction.** Hull outline = weight class.
  Manufacturer identity = module shape language and palette accents.
- Melancholy comes from composition: small ship, vast frame, negative space, sparse
  animation with strong impact effects.
- Palette constants live in `UITheme`. Use them; never hardcode colours.

Hulls, modules and enemies are sprites now (`art/sprites/hulls/`, `modules/`,
`enemies/`); the procedural drawing in `scripts/ui/ShipView.gd` and `EnemyArt.gd` is the
fallback for anything without a picture (side-view — which is now **correct by ruling**
rather than a leftover; the camera moved to meet it). When real art lands, drive `shaders/heat.gdshader` with a `heat`
uniform.

---

## Art generation — read `docs/art/ART_CONTRACT.md` first

Pixel art is generated via the **PixelLab MCP server** (tool names may be bare or prefixed
`mcp__pixellab__*`). If those tools are not available, say so — do not fall back to curl or
the REST API. Full mechanics in `docs/art/PIXELLAB_WORKFLOW.md`. For engine plumes specifically —
generate, strip, erode, animate, install — `docs/art/EXHAUST_PIPELINE.md` is the worked
end-to-end recipe, and `art/tools/plume_pipe.py` is the code. To place mounts and
thrusters on a manufacturer's hulls, `art/tools/rig_bench.py <manufacturer>` builds an interactive
page for it and `art/tools/read_rig.py` reads the result back.

**Do NOT use `create_character` / `animate_character`** — that is a skeleton-rigged
humanoid/quadruped pipeline. Ships are not characters. Use instead:
`create_image_pixflux` (1 generation, has `init_image_url` img2img and `color_image_url`
forced palette — the iteration workhorse), `create_image_pro` (20–40 gen, `style_image_url`
+ `style_copy`, max 512×512 — final quality), `inpaint_image` (fix one region, leave the
rest pixel-identical), `edit_image` (same edit across several frames consistently),
`create_1_direction_object` (modules/props, `style_images`, 256px cap), `animate_image`
(vent flicker, engine flame), `create_ui_asset` (card frames, HUD), `create_font`.
Run `get_balance` before spending pro credits.

**Always pass an init image.** Live testing showed text-only prompts ignore orientation,
perspective and palette entirely — a fully specified prompt produced a left-facing oblique
ship in the wrong colours. Passing the reference as `init_image_url` at strength ~210-240
preserved silhouette, orientation, deck/wall split and mount layout. Sprite dimensions must
be divisible by 4, and `init_image` must exactly match the output size.

**Base64 truncates around 2-3 KB in practice** (2083 bytes fine, 2862 bytes corrupted,
4985 bytes rejected). Commit `art/sprites/` to GitHub and use raw.githubusercontent.com URLs
for anything full-size.

Pass `art/sprites/palette_three_kelvin.png` as `color_image_url` to force the game palette —
stronger than describing colours in text. **But not when the result has to be stripped
afterwards.** Every roll welds hardware onto a sprite, and the filters that remove it work
by colour; forcing a palette repaints the intruder to match and makes it unremovable. That
cost twelve generations on the exhaust plumes before anyone noticed the "flame" had a
rocket in it. Generate unforced, strip, then snap — `docs/art/EXHAUST_PIPELINE.md`.

Prefer image **URLs** over inline base64: MCP
clients truncate large base64 and corrupt the image. `init_image_strength` is inverted —
higher preserves more of the input (500 barely changes it, 150 is a real edit).

**Read `docs/art/PIXELLAB_WORKFLOW.md`'s "Worked pipelines" before generating anything.**
It has three end-to-end recipes — hull sprite, isolating an emitter into its own
layer, animating that layer — each followed by what went wrong. The two that cost
most: `no_background=true` is silently ignored by `create_image_pixflux` when an
init image is passed (12 of 12 results came back fully opaque), and a
`create_image_pro` call burned 25 generations because the prompt described the
surface before the object. `art/tools/pixeltools.py` does the post-processing that
every generated sprite needs — background stripping, cropping, palette snapping,
frame strips — in pure stdlib, because there is no Pillow here and Windows'
`convert` is not ImageMagick.

**Non-negotiable:** every generation passes `art/sprites/hull_medium_cold.png` as the
style/concept reference. Never generate a sprite from a bare text prompt — the result will
look fine alone and wrong beside everything else. There is exactly one canonical style
reference at a time; a newly approved hull replaces that file.

Hard rules, in short (full detail and the palette hexes are in `docs/art/ART_CONTRACT.md`):

- **Edge on**: flat side elevation, camera exactly level, no top surface, no
  foreshortening. Player ships nose **right**; enemies nose **left**.
- **Banded lighting**: bright top edge, mid-tone flank, shadowed underside. Every raised
  object still needs a light-to-dark break across it or it reads as a schematic. This
  replaces two-plane lighting and does the same job with less surface to do it on.
- An elevation has one plane, so **hardpoints sit along the dorsal and ventral lines**
  plus an aft mount and an upper spine — the vocabulary `ShipView._draw_weapon` already
  uses. Nothing occludes anything else. Plus one asymmetric detail — a perfectly regular
  ship reads dead.
- Lit from the top of the frame, cold and directional; weathering runs down the flank.
- **Warm colour only where something emits it** — reactor, thrusters, muzzle, vents, lit
  windows. Never ambient warmth. This is the game's whole visual thesis.
- Transparent background, no baked shadow, no anti-aliasing, ordered dithering only.
- Silhouette gets a 1px `#0b0f16` outline; interior detail is value contrast, not outlines.
- Stay inside the defined palette ramps.

Follow the generation order in the contract — hulls, then modules, then heat states, then
enemies, then station, then card illustrations. Each stage inherits style from the one
above, so skipping ahead produces drift.

**Card illustrations are per CARD, with sharing by exception.** This reverses the
earlier ruling — "per module, not per card; both Chatterbox cards share the
autocannon art" — which was written before the code had a slug rule and is not
what the game does.

`CardData.art_key()` derives the filename from the card's own name, and the
`art` override exists for exactly the case the old rule made universal: two
cards that should share one picture, or a card renamed whose art should not be
orphaned. So sharing is a decision made per pair, in the place the pair is
defined, rather than a blanket rule that hands every Chatterbox card the same
autocannon.

`-- artcheck` counts the same way — it keys on `art_key()` and dedupes, so the
number it reports IS the number of illustrations owed. The count grows with every manufacturer, so take it from the check rather than from here.
The old rule's "~33 instead of ~50" was an estimate against a catalogue that has
since roughly doubled; the honest figure is the one the check prints.

**Do not generate megafauna or nebulae.** Whales and leviathans are organic — commission
or hand-draw them. Nebulae stay procedural (layered translucent masses, dithered edges,
coloured per region) — the chart's `_build_nebulae` is that rule implemented, and any
nebula elsewhere in the game should be built the same way rather than drawn as an asset.

`art/pixelart.py` authors sprites programmatically and still works — useful for geometric
variants and for producing concept inputs. It is the fallback, not the enemy.

---

## Audio — read `audio/README.md` before touching sound

**This section described the old Python music and is out of date.** The music was
rewritten outside the repo and now lives in `music/`: one browser page,
`music/lab/tk_music_lab.html`, is the source of all twenty-seven cues, and the oggs under
`assets/audio/music/` are rendered from it. Read `music/CLAUDE.md` before changing anything
musical; `validate.sh` runs `check_cue.mjs` and `check_lab.mjs`. `Audio` now plays one file
per cue (`Audio.music_state`, `Audio.play_cue`); the old stem ladder (`CUES`, `STATES`,
`DEEP`) is gone, and `Audio.gd`'s music header says why.

The sound effects are in `assets/audio/sfx/`. Many of the current set are ElevenLabs takes
Jon picked by ear (Oct 17); some are still built by the Python in `audio/`. A.S.H.'s voice is
in `assets/audio/voice/ash/`. `audio/README.md` has the sound-effect rules and the history.

**Wiring.** `Widgets._btn` is the one chokepoint every button in the game passes
through, so clicks, hovers and the refusal sound on a disabled button live
there. Everything else hangs off `Sig` in `Audio._connect_signals()` — one place
to read, one place to retune. `Router` names the screen state because it is the
only thing that knows which screen you are on.

Buses are `Master` → `Music` / `SFX` in `default_bus_layout.tres`. Volumes
persist to `user://settings.cfg` alongside the display settings; anything
writing that file must `cfg.load()` first or it drops the other section.

---

## Screen layout: one grammar for everything

**FTL two-panel split for every node type.** Your ship is always on the left; the right
panel is whatever you are facing — enemy in combat, docking bay at a station, dead hull at
a derelict, illustration at an event. Below the split: a context strip (enemy intent /
dock services / event choices) and your hand. Above: persistent HUD.

This replaces separate Combat/Station/Loot/Event screens with **one frame and swappable
right-hand content**. Less UI, less art, and the ship never disappears between fights so
it reads as a companion rather than a stat block. The star chart stays a separate
full-screen view.

**Status:** largely done. `SectorScreen` is the one frame — ship left, subject right, a
context strip that carries either the enemy intent or the location's single action — and
every arrival routes to it. `LootScreen` is gone; salvage resolves in place. Events now resolve
on LOCAL's event band, the one place a choice is taken; the station is still its own screen.

### Four ships in a frame built for one

`EncounterView` now carries a **convoy column** to the left of your hull: one slot per
party member, each drawn from *their* build, with their name, their hull class and their
hull and heat gauges. It is hidden — the whole cell, not just its contents — when nobody
is flying with you, so the solo game is the screen it always was.

The thing that made this possible is that **`ShipView` takes a subject rather than
reading `Run`**. `ShipBuild` is that subject: a hull's manufacturer and weight class, the
`{slot, mount, manufacturer, id}` of every fitted part, and the two gauges the art reacts to.
Three rules hold it up:

- **It carries what is drawn, not what is played.** No cards, no affixes, no rolled
  stats. None of those move a pixel and every one of them would be on the wire.
- **Identity travels as ids.** A manufacturer and a weight class, not a `HullData`. Both
  machines hold the same catalogue or the handshake refused the join. A looted hull is a
  `duplicate()` of a catalogue frame, so manufacturer plus weight names its appearance exactly —
  which is also why tier is not sent.
- **Parts are dictionaries, not `ModuleData`.** The catalogue entry is shared. Writing a
  remote player's `mount` onto `DB.modules[id]` would move that hardpoint on every ship
  in the game.

`NetSession` carries a build in each roster slot and pushes it whenever `ship_changed` or
either gauge moves, coalesced to one send a frame and skipped when the description is
unchanged. Resolved builds are cached against a fingerprint of the wire, because a roster
replaces every slot and repainting a procedural hull is fifteen thousand pixels of
GDScript.

### One map, not four copies

A shared seed puts four ships in the same galaxy. It does **not** put them in the same
*instance*, and the difference is a real bug: every wreck holds the same two modules on
every machine — that is what `Rng.derive(tag, node.index)` buys — so without a shared
notion of what has been used up, four players each strip the same derelict and the closed
per-dive economy pays out four times.

So `NetSession` holds `claims` — `{node index: {option id: peer id}}`, host-authoritative
and pushed whole. A claim names an **option**, not a system, because a system offering
three things to do is not one resource: one ship strips the wreck and another still wants
the fight. `MapGen.OPTION_WHOLE` is the id for an encounter that eats the whole system,
which is every encounter today, so nothing reading `cleared` had to change. It records
**who** took it as well, because "Mercer stripped this" is the difference between a system
that is empty and one somebody emptied.

`RunState.take_whole()` and `take_option()` are the two doors; `adopt_party_claims()`
applies an incoming list, including one that predates this machine's map. Save version 5
carries `MapNode.taken`, which `cleared` alone cannot express.

Everybody's position rides the same presence message as their ship, and the star chart
draws the party from it — **outside** the visibility filter that hides unvisited systems.
That filter is right for a place and wrong for a person: `docs/coop-design.md` §7's leash only
works if you can see how deep somebody is. §9's sensor-range fog is not built; when it is,
it gates the position going *onto* the wire, not coming off it.

### Arriving and leaving

A ship enters and leaves the sector strip in a column of cold light —
`JumpFlare`.

**One animation for both directions.** A jump is a column of light with a hull
either side of it: what differs between arriving and leaving is only whether the
ship is there before the flash or after it. Two effects would be two things to
keep in step and would read as two events, which they are not. The hull changes
hands at `PEAK`, and the width curve is built as two segments meeting exactly
there — a single sine across the whole life put the widest frame at 0.62 while
the swap happened at 0.42, and the swap was visible beside the flash instead of
inside it.

**Cold, not ember.** Every other light in this game is heat — weapons, the hull
shader, the overheat warning — so a jump has to be the one bright thing on
screen that is not warm, or it reads as another gun going off.

**The column is diffed, not rebuilt.** `refresh_convoy()` used to clear the
strip and build it again whenever the id set changed, which gave every remaining
ship a fresh arrival for somebody else's jump and gave the ship that left no
frame to leave in — it was simply absent from the next list. A departing slot
stays a child until its light goes out, frees itself, and `tree_exited` brings
`refresh_convoy` back to close the column up.

**The label lives on the slot, not on the hull.** `ConvoySlot._draw` paints the
name and gauges OVER the ship, so it bails out while there is no hull under
them — and the `peaked` callback has to `queue_redraw()`, or the ship returns
and its label does not. Nothing else repaints a settled convoy.

### A shared fight

`SharedFight` is the party's copy of **the enemy, and only the enemy**. Your deck, hand,
energy, block, armor, heat and hull stay in `Run` and `Combat` on your own machine and
never cross, because no other player targets them, spends them or reads them. That
asymmetry is why joint combat is one field on `Combat` rather than a rewrite of it — and
why it needed no part of the `Run` instance refactor.

Every attack funnels through `Combat.damage_enemy()`. Five call sites, three in
`CardResolver`. That is the seam.

**The two directions are asymmetric on purpose.** Your card resolves locally and instantly
— you played it, you see the number, no round trip — and the **raw** amount is then sent
for the host to re-mitigate against the block it actually has, because the copy you just
spent may already have been spent by somebody else. Its push is authoritative. Death is
host-only: a client calling `_victory()` off its own optimistic view pays itself for a kill
the host has not seen. The other direction goes to **one machine**: the host names the
target and the intent, and dodge, block, armor and hull resolve where those numbers live.

`SharedFight.last_hit` carries `[who, foe, total, serial]` so a partner's shot can be
drawn. You skip your own. The serial is not decoration — every push carries the last hit,
including pushes about something else entirely, so a reader comparing the value would
redraw an old shot forever and swallow two identical ones.

**The enemy aims at heat**: `0.5 + heat_ratio`. About 4× the fire on a redlining ship, and
a cold one is never safe — a target rule with a zero in it is a party that elects a victim.
It cost nothing on the wire; `ShipBuild` has carried heat since the convoy strip needed a
gauge.

**One barrier, in one place.** Everyone plays their own turn immediately, at their own
pace. Only the enemy's turn waits, because it is one object acting on several private
ones. `docs/coop-design.md` §5 asked for face-down simultaneous lock-in and that was
**rejected** — it turns cards into deferred effects, and draw, energy-gain and
block-then-attack do not survive resolving out of order. Free-running plus one barrier buys
the same "nobody waits on a phase" for zero card changes.

**Leaving is not optional.** Dying, fleeing, winning and disconnecting all call
`leave_fight()`; a crew list holding someone who will never press END TURN again is a fight
that never takes another turn. Losing the host mid-fight drops back to local resolution
rather than hanging.

Not shared: an ambush (rolled from `Rng.foe`, a stream, precisely so four ships at one
system do not all get jumped — so two ambushes at one node are different events sharing an
address), and an event that drops you into a fight. Off rather than wrong in a shared
fight: reinforcements and pacification, both of which need the host counting something it
does not count yet.

**A gap that is now closed.** A hull with real art used to be blitted whole with no
modules drawn on it, because `hull_sprite()` had art for MEDIUM only. Every weight has hull
art now, and fitted parts are drawn at their measured mounts (`MountPoints`; `-- mounts`
checks them), for your own ship and a partner's.

### Settled: two-panel, in pixel art

The interface was designed out before implementation. Mockups and the full rule
set live in `art/ui/` — read `art/ui/README.md` before touching UI code.

Decided, do not silently reverse:

- **Pixel art UI on a 2px grid** — a 960x540 canvas drawn at 2x, with an 8px
  bitmap face used at 16px so type and chrome share one pixel density.
- **Integer scaling only.** 960x540 at 2x is exactly 1920x1080. Fractional
  scaling resamples glyphs and looks blurry. It is also why a ship has exactly
  two sizes and not a range — see HullData.sprite_half.
- **Font antialiasing off**, texture filtering `Nearest`. This reverses a change
  made while the UI used a vector font; a bitmap face at integer scale must not
  be smoothed.
- **Energy is countable boxes. Heat and hull are ten cells** — and heat keeps
  one box per point ABOVE its cap, each of which is one hull paid at end of turn.
  PARTIALLY REVERSED: the old ruling was "heat and energy are countable boxes,
  not bars", on the grounds that a bar hides the number that matters. That reason
  survives exactly where it is true, which is above the cap, where a cell is a
  bill to count. Below the cap it was buying nothing and costing something: a cap
  is 8 on the lightest frame and 26 on Pyrath's heavy and every vent module moves it, so
  the gauge changed length as you refitted, for a number the label beside it has
  always printed in full. Ten cells hold still. The divider is now where the
  gauge changes what a cell MEANS, which is why it stays a break and not a tick.
- **Map nodes are icons plus region colour**, name in the detail panel. Labels
  under every node are why the build currently truncates `STATION` to `STATIO`.
- **The HUD's tabs on every screen:** LOCAL, SECTOR and STARCHART (plus CARDS
  and MODULES in developer mode). ARCHIVE was cut on Oct 22.

Two other structures — a diegetic cockpit and a chart-primary layout — were
explored and rejected. Nothing was taken from them.

---

## Manufacturers (seven, each a playstyle)

`graevor` ballistics + charged ordnance (starter) · `pyrath` weaponised heat ·
`orvaken` scrap economy and sustain · `rasken` evasion, refits, contraband ·
`elitaris` thin perfect deck · `heskard` drones · `vitrene` regeneration and adaptation.

Graevor/Pyrath mirror each other (manage heat vs. surf it); Orvaken/Rasken mirror each
other (melt it down vs. repurpose it).

*Names, colours and taglines are defined once, in `Database.gd`'s
`_seed_manufacturers()`, and each manufacturer's hull bonus in `MANUFACTURER_HULLS` and
`_seed_perks()`. The line above carries playstyle only — if it ever
disagrees with the code, the code is right.*

**Each one builds a chassis in all three weight classes**, and you pick both at run
start — manufacturer *and* light/medium/heavy. Two genuinely different questions: the
manufacturer is who you are (which cards, which hull bonus, which attribute signature), the
weight is how much ship (hull, hardpoints, hand size, evasion). Picking Rasken does
not force a paper hull; it means a Rasken heavy is the fastest heavy in the game.

The hull sets four of the six attributes and carries its manufacturer's one bonus (Dec 7:
Graevor's Hold Fire, Pyrath's Meltdown, Orvaken's Hoard; the set bonuses are gone).
Every hull you find or buy is a manufacturer's: the plain Skiff, Medium and Bulk frames are gone
(Jon, Dec 9: "The only ships you can get should be manufacturers").

**Hulls are authored as baseline + signature**, not as 21 stat blocks — `WEIGHT_BASE`
holds what a weight class is, `MANUFACTURER_HULLS` holds one row of deltas per manufacturer. Writing
all 21 by hand would scatter each identity across three rows, so "what IS Pyrath" would
only be answerable by diffing tables, and a signature could drift between weights
unnoticed. Pyrath is `+8 heat cap, -1 dissipation, -2 stealth, +0.1 fuel factor` on every frame it welds.
Starting kits install only what fits, so a light frame launches with fewer modules than
a heavy one carrying the same kit.

---

## Rarity ladder — top tiers are *sources*, not bigger numbers

Common → Legendary are manufactured. **Exotic** is grown/harvested (megafauna).
**Artifact** is precursor relic tech, manufacturer-agnostic, rule-breaking.
**Contraband is a tag, not a tier** — above-curve power plus station-inspection risk.

---

---

## Current state

> **Dated.** The balance numbers in this section were measured in August and September,
> before the fuel rework, the second active manufacturer and the 135 encounters. They are
> kept for their method. For today's numbers run `-- sim runs=200` and read the death split
> in `tkg/CLAUDE.md`; `CHANGELOG.md` says what is in the current build.

**Compiles and runs clean on Godot 4.7.1** (migrated from the original 4.3 target; the
migration required no code changes). `--check-only` and a headless boot both exit 0.
The predicted first-run failures — typed-array assignment, inner-class type hints
(`MapGen.MapNode`), `Control` layout properties — did not materialise; the only real
blocker was the missing class cache described above.

Balance sim: **16% win rate**, 58.0 avg jumps, 7.7 avg kills, 0 errors, at 500 runs
— with the loot pool narrowed to Graevor. Off that narrowing it is **22%**, and
that six-point gap is the most useful number in this file right now, because it is
the price of the scope cut and it is paid in difficulty rather than in content:

| loot pool | wins / 500 | win rate | hull deaths |
|---|---|---|---|
| all seven manufacturers dropping | 111 | **22%** | 160 |
| `ACTIVE_MANUFACTURERS = [graevor]` | 78 | **16%** | 218 |

Same build, one constant apart, 500 runs a side — about 2.6 standard errors, so it
is outside noise. **Earlier 250- and 300-run samples of the Graevor-only config read
22% and were believed.** They were under-powered, and the standard-error warning
three paragraphs down was already in this file when they were trusted. The pool lost
roughly three quarters of its modules, so a build improves more slowly and dies to
attrition — which is what the hull-death column says out loud.

Filling Graevor's ladder is what buys it back; 22% is the number to get back to.

That is a sixfold improvement and it was measured, not estimated. The same 200-run sim
against the commit *before* manufacturer hulls (`4f7f6ec`) scores **2%**, 32.2 jumps,
3.6 kills, 76% of deaths from hull loss. Two steps got it here, each measured:

| | wins | jumps | kills | hull deaths |
|---|---|---|---|---|
| `4f7f6ec` — one Graevor frame, six manufacturers gated off | 2% | 32.2 | 3.6 | 76% |
| seven manufacturer hulls, `ACTIVE_MANUFACTURERS` reopened | 10% | 52.8 | 6.3 | 50% |
| all three weight classes per manufacturer | **13%** | 56.0 | 6.0 | 49% |
| the market, materials and the fabricator | **17%** | 82.3 | 7.4 | 41% |

The last row is measured at **600 runs a side**, not 200, and that is worth saying
because the 200-run comparison it started from was misleading. `origin/main` scored
18% on one 200-run sample and 14% over 600; four 200-run samples of the new economy
landed 13-16%. Every one of those numbers is inside the others' noise — a 200-run win
rate has a standard error of about 2.6 points, which is most of the difference anyone
would be tempted to read into it. **Two hundred runs is enough to catch a crash and
not enough to judge a three-point change.** The 600-run pair is the honest comparison,
and it says the restructuring is difficulty-neutral to slightly kinder.

Where it is NOT within noise is how far a run gets: **82.3 jumps against 56.8**, a 45%
increase, with kills up and the stranded rate down four points (25.8% from 29.7%). The
sim only sells what it was going to melt anyway — it never buys to resell, because
assuming a competent player already runs a trade route would report a win rate for a
game nobody has played yet. So that is the FLOOR of the new economy, not its ceiling.

Runs last longer and get further. Fuel deaths rose with them (12% to 16%), which is
simply what more jumps cost.

Still well *below* the 40-55% band quoted above, and two things about that band need
saying before anyone tunes against it:

1. It was measured against an economy that double-paid scrap on charge kills. That bug is
   fixed, so the band has never been re-derived and is not currently a trustworthy target.
2. The most recent drop (39% -> 15%) is one fixed bug, not drift: the danger ramp divided
   by `LAYERS - 1`, which put the top tier on the Core alone — and the Core is a hand-tuned
   boss that is never danger-scaled. Regular fights capped one tier below the maximum for
   the whole game. They no longer do.

Fuel deaths sat around 3-10% depending on the ring layout at the time (see `tkg/CLAUDE.md` for the 45-unit tank's figure); they were 83% for one iteration
when distance-based fuel landed before the economy was rescaled to match.

The map has changed shape substantially. `MapGen` now owns the galaxy's geometry
(`galaxy_pos`, `ring_radius`, `hop_distance`) because links AND fuel prices are derived
from position — the chart only scales it to the disc it draws. Two copies would mean
pricing a jump for a position nobody draws.

**Chart performance:** the star field is precomputed once per galaxy into packed arrays and
drawn on its own `CanvasItem`. Both matter. Re-deriving 40,000 stars per repaint cost
~150ms, and drawing them on the same canvas as the systems meant hovering a system
repainted the entire galaxy. Godot retains a CanvasItem's draw list until that item asks
to redraw — that is the whole optimisation.

Those packed arrays live in a **static cache shared by every `MapChart`**, keyed by galaxy
and panel size. `Router` builds a fresh `StarchartScreen` on every visit, so an
instance-level cache was thrown away each time the player looked at the chart and rebuilt
from scratch on the next look. Opening the chart went from ~290 ms to ~65 ms; a new run
clears the cache wholesale, since a run is one galaxy for its whole life.

`MapChart.SKY_FIELDS` names the derived fields the cache saves and restores, and there is
exactly one way for this to break: **a builder gains a new output and nobody adds it to that
list.** Nothing errors — the field keeps whatever the previous galaxy left in it, on the
second visit only. `-- charttest` catches it by comparing a restored sky against a freshly
built one field for field. Screenshots cannot: `SkyAnim` redraws every frame, so two
captures of an identical sky differ anyway.

**The galaxy holds more than stars.** Nebulae, dust lanes, globular clusters and supernova
remnants are built into those same packed arrays, so they cost a rect apiece and nothing to
derive. Three things about them are load-bearing:

- **`gas` in `GalaxyGen` decides how much of it there is.** Nebula count, dust lanes and
  remnants all scale off that one field, so an elliptical has none of it and a starburst is
  full of it. That absence is the point — it is what makes seventeen galaxy types read as
  seventeen different objects rather than seventeen spirals.
- **Order in `_build_stars` is the compositing order.** Nebulae go in before the arms so arm
  stars sit in front of the gas; dust lanes go in after, because a lane is made of the stars
  it hides. Moving either call breaks the depth.
- **Nebulae and lanes are never flagged `_star_dim`.** That tier is dropped mid-drag, which
  is invisible on a star and very visible on a coloured mass or a dark lane opening up.

Implemented: fifteen-shell galaxy with seventeen cosmetic galaxy types, three-axis places, jumps
and distance-priced fuel, a market that prices goods and services off the place you are
standing in, raw materials and a station fabricator, full combat (charge, salvo, brace, heat, drones, feedback, adapt,
pacify), loot with rolled affixes, install/scrap/swap, stations with all services and
inspections, 135 authored encounters (`OptionTable`), a hull bonus for each flown
manufacturer, twenty-four hulls with a chassis-select at run start, the six attributes,
hull, module and enemy sprite art, headless simulator, suspend save/resume, flight record,
launcher screen, A.S.H. and the first-run tutorial, co-op over a relay.

**The six attributes are checked.** `RunState.attr_*()` derive Hull, Thrust, Maneuver,
Thermal, Sensors and Stealth from live gauges, and the ship tab and chassis select display
them. Encounter choices gate on them through `SkillCheck` (the odds ladder 100/65/40/20/5),
stealth cuts ambush odds, and sensors set how far the chart reveals.

---

## Two engines draw what generation cannot afford

`HullWear` beats a hull up; `HullFit` kits it out. Same `Plate` and `Lcg`, same
palette guarantee, opposite directions, and they compose in that order because a
bolt-on should be able to get shot. Read `HullWear.gd`'s header before changing
either.

- **`worn_cached`, never `worn`.** `ShipView.refresh()` runs every time the idle
  bob changes offset, several times a second, and wear is a pass over every pixel.
- **Damage is BANDED into four**, not continuous. A ship rebuilds at most three
  times in a run. Measured on the medium: 0, 8, 19, 31 ms; a leviathan is 51 ms,
  because 240×120 against a hull's 188×88.
- **The band is NOT in the seed.** It was, and damage reshuffled instead of
  accumulating × 16% of marks survived a band change, which is chance. Each
  operation gets its own stream seeded independently, so a worse band draws
  further along the same sequence. Now 100%.
- **The seed is hull + pilot + run**, mixed rather than added. Every part is
  agreed between machines, so a peer's ship wears the same scars on both screens.
- **`HullFit` is written and BLOCKED**, and the block is art rather than code:
  a fitting needs bare plating, and the one hull with real art is 23% plain steel
  in pockets that fit a 3×3 in 1,226 places and a 10×6 in three. An S differs
  from a C by 116 pixels. It needs a PLAINER BASE HULL, not tuning.

**Hull art:** three Graevor pictures and three Pyrath ones, one per weight, under
`art/sprites/hulls/`; `HullGrade` bakes the four grades from each. Graevor's folder still
holds nine older per-grade files (`hull_*_{a,b,c,s}` beyond the three in `HULL_ART`)
that no game path draws. A hull without a picture still falls back to the
procedural path, and `ShipView` picks per hull. Meta-progression is now exactly one
thing: manufacturer unlocks, which grant no power. See both rulings above.

Grades are authored (`DB.TIER_DELTA`), no longer a rolled stat bump in
`LootGen.roll_hull`, and most modules have a sprite in `art/sprites/modules/`.

**Save, history and launcher.** `SaveGame` writes the run to `user://run.save` at every
safe point — `Router._swap()` is the single chokepoint, so a new screen is saved by
construction rather than by remembering to add a call. `RunHistory` appends every ended
run to `user://history.json`; `HistoryScreen` reads it from FLIGHT RECORD on the title
screen. `LauncherScreen` runs with **no run loaded**, so nothing on it may read ship
state — `Router` hides the HUD while it is up for the same reason.

**The title screen's backdrop is the real galaxy, turning.** It is `MapChart` with
`show_icons = false` — the mode the chart already had for "the galaxy alone" — not a
simplified copy, because the sky is forty-eight thousand precomputed points and nine kinds
of structure, and a second renderer would be a second answer nobody would maintain. Three
things make it work:

- **The sky needs the GALAXY, not the map.** `draw_backdrop()` and `draw_anim()` contain no
  `Run.` references at all; `_build_stars()` reads only `galaxy`, `galaxy_kind` and
  `galaxy_seed`, all of which `RunState._ready()` guarantees exist before any run. The
  `Run.map.is_empty()` guards on `Backdrop`/`SkyAnim` were borrowed from the layers that
  draw systems and are gone.
- **The sky Control is a square as wide as the screen's diagonal.** A rotating rectangle
  sweeps its corners through the frame; a square whose inscribed circle reaches every screen
  corner cannot. Star counts are fixed constants, so the extra area costs nothing but a few
  more cull tests, and rotating a Control moves its retained draw list rather than
  repainting it — the turn is free.
- **Only OUR galaxy turns.** (Since this was written, everything a MapChart draws behind
  its systems moved into `ChartSky`, so the canvas and function names here are the old
  ones; the reasoning holds.) The backdrop is four canvases, in paint order: `DeepField`
  (flat black + distant galaxies), `Backdrop` (the star field), `SkyAnim` (orbiting core and
  accretion disc), `Halo` (22 parallax star layers). `MapChart.set_sky_rotation()` turns the
  middle two only — the far galaxies are millions of light years past this one and the halo
  is the sky it is being seen *through*, so neither shares its rotation. `_repaint_galaxy()`
  must queue all of them: the deep field and halo derive from `size` and `sky_pan`, so
  leaving either out means dragging the chart slides the galaxy across a fixed background.
- **Framing therefore cannot use `chart_radius()`,** which is derived from that oversized square.
  `MapChart.frame_to(screen, fill)` takes the view as an argument instead.

One visible consequence: `_region_tint()` picks a cloud's wash from the nearest system, so
with no map the nebulae lose their regional colour and fall back to one neutral blue-grey.
Emission-versus-reflection and the per-cloud ramp jitter still vary. Generating a map for
the launcher would restore it, at the cost of writing more run state for a title screen.

One consequence worth knowing: a resumed run can land on the sector of an *unfought*
combat node, which never happens otherwise because arrival starts the fight immediately.
`SectorScreen`'s action button has always said ENGAGE there; it now does that rather than
quietly plotting a jump.

---
