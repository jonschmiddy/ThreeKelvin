# Documentation

New to the project? Start with `HANDOFF.md` at the repo root, then `tkg/CLAUDE.md`.
`CHANGELOG.md` at the root says what each alpha build holds.

Everything that is prose rather than code. It lives here, in one place, because
it used to live in seven — four files at the repo root, three beside the art
tools, five beside the audio generators, and a stray verification note in a
directory that held nothing else.

One rule decides what is here and what is not: **a README earns its place by
sitting next to the thing it explains.** So `tkg/audio/README.md` stays where it
is, because it tells you how to run the Python sound generators in that
directory and a reader who has just `cd`-ed there is exactly the reader it is
written for. Everything that describes the *game* rather than a *directory* is
here instead.

Still in place, deliberately:

| File | Why it stays |
| --- | --- |
| `tkg/CLAUDE.md` | Loaded automatically from that directory. Moving it would silently unload it. |
| `tkg/README.md` | How to run the game, next to the game. |
| `tkg/audio/README.md` | How to run the generators, next to the generators. |
| `tkg/art/ui/README.md` | What the UI assets in that folder are. |
| `relay/README.md` | How to deploy the worker, next to the worker. |
| `tkg/assets/fonts/LICENSE.md` | A licence belongs with what it licenses. |

## Design

| File | What it is |
| --- | --- |
| [design-doc.md](design-doc.md) | The game: what it is, the setting, what the run is shaped like. Start here. |
| [coop-design.md](coop-design.md) | Four ships in one galaxy — the design questions and the rulings that answered them. |
| [netcode.md](netcode.md) | How the party actually talks. Transports, the relay, and what crosses the wire. |
| [lore.md](lore.md) | Who is paying for all this, and why nobody will say what the heat is for. The rules for in-world paperwork live here (§5, written for the ARCHIVE, cut Oct 22). |
| [building-a-manufacturer.md](building-a-manufacturer.md) | **The method.** How a manufacturer's parts and cards get written, in the order it happened, with the checks at each step and the traps. Read with catalogue.md — that one is the rules, this one is the sequence. |
| [catalogue.md](catalogue.md) | Every rule that decides what a module is, what cards it grants, and what they may be called. Read before writing a part. |
| [handbook.md](handbook.md) | The long half of `tkg/CLAUDE.md`: screen layout, art direction and generation, audio, the economy's internals, the two procedural engines. Reference, not context — you open it on the day you need it. |
| [ash.md](ash.md) | A.S.H., the ship's AI: her lines, her voice, her face, the tutorial she speaks. |
| [lore-threads.md](lore-threads.md) | Companion to lore.md: the motifs in the archive entries (cut Oct 22 with the ARCHIVE) and the voice they were written in. |
| [sim-baselines.md](sim-baselines.md) | Recorded `-- sim` readings before and after each numbered roadmap phase, up to Aug 26. |
| [DEVELOPMENT_PLAN.md](DEVELOPMENT_PLAN.md) | The build order, and how much of it is done. |
| [briefs/](briefs/) | Work briefs. `briefs/ROADMAP.md` indexes them; `ENCOUNTER_COMMISSION.md` and `ENCOUNTER_PROSE.md` are the live rules for writing encounters, and `ENCOUNTER_OPTIONS_GUIDE.md` is the field-by-field guide to an `OptionTable` entry. Most of the rest are done and kept as history. |

Code comments cite these by section — `docs/coop-design.md` §5, `docs/netcode.md`
§2 — and the section numbers are load-bearing. Renumbering one means fixing the
citations, so append rather than insert.

## Art

| File | What it is |
| --- | --- |
| [art/ART_CONTRACT.md](art/ART_CONTRACT.md) | The visual rules every generated asset has to satisfy. Read before generating anything. |
| [art/ASSET_PIPELINE.md](art/ASSET_PIPELINE.md) | How an asset gets from a prompt to a file the game loads. |
| [art/PIXELLAB_WORKFLOW.md](art/PIXELLAB_WORKFLOW.md) | Working the generator itself, with the pipelines that are known to come out right. |
| [art/EXHAUST_PIPELINE.md](art/EXHAUST_PIPELINE.md) | How the engine exhaust strips are made. |

## Audio

The music now lives in `music/` (read `music/CLAUDE.md`). The notes below describe the
earlier Python score and are kept as history.

| File | What it is |
| --- | --- |
| [audio/DEVELOPMENT_NOTES.md](audio/DEVELOPMENT_NOTES.md) | How the score is built, and what was learned making it. |
| [audio/THEME_NOTES.md](audio/THEME_NOTES.md) | The themes and what they are doing. |
| [audio/DREAD_NOTES.md](audio/DREAD_NOTES.md) | The dread layer specifically. |
| [audio/CUE_NOTES.md](audio/CUE_NOTES.md) | Which cue fires when. |

## Archive

[archive/](archive/) holds session handoffs and one-off verification notes. They
are kept because they record why something is the way it is, and they are
separated because they describe a moment rather than the current state — a
handoff written three months ago is history, not documentation, and reading it
as though it were current is how a stale instruction gets followed.

---

## The rule that keeps these true

Added 2026-08-24, after a pass that found fourteen places where two files
disagreed about the same fact. Every one was the same failure: **a number or a
ruling written down twice, and one copy moved.**

**A number that exists in code does not get a second copy in prose.** Name the
constant, name the harness that prints it, and stop.

`ART_CONTRACT.md` said a card illustration was 104 × 44 for eleven weeks while
`ArtCheck.CARD_ART` said 92 × 60, and nothing could have caught it, because prose
is not checked against anything. `catalogue.md`'s header said 63 parts while its
own §17 said 77. `tkg/README.md` said Godot 4.3+ two minor versions after the
migration.

Where to point instead:

| Instead of restating | Point at |
| --- | --- |
| module or card art dimensions | `-- artcheck` |
| how much of the catalogue is built | `catalogue.md` §17, which `-- content` prints |
| win rates, or anything the economy does | `-- sim`, with the run count and the date attached |
| the seven manufacturers' names, colours, taglines | `Database.gd`'s `_seed_manufacturers()` (hull bonuses: `_seed_perks()`) |
| a design ruling, or a reversal of one | `tkg/CLAUDE.md`'s rulings table |

The last two are the ones that bite. Seven files described the seven
manufacturers and four disagreed; `design-doc.md` and `tkg/README.md` both
carried *parallel* rulings tables that were never updated when a ruling was
reversed. Both now defer to `CLAUDE.md` rather than restating it. **A doc table
should carry what a manufacturer *plays* like, and never its name, colour,
tagline or hull bonus.**

Reversals get recorded, not erased — state what was reversed, what decided it,
and what it cost. `ART_CONTRACT.md` §2a is the model to follow, and `design-doc.md`
now carries two paragraphs written that way.

`validate.sh` greps for the retired vocabulary, so the one-word rule
(`manufacturer`, never `house` or `maker`) is checked rather than remembered.
