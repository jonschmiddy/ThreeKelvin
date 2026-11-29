class_name NewThings
extends RefCounted

## Short per-build list for the NEW THINGS page (Jon, Nov 5), newest first, with a NEXT entry.
## `release.sh` renames NEXT on release. Grade new lines by hand: 7.0 or under.
## Why: docs/why/NewThings.md#new-things

const NEXT := "next"

const LIST := [
	{
		version = NEXT,
		date = "",
		lines = [
			"Total UI/UX overhaul.",
			"Run tiers. Win one to unlock the next.",
			"Jumps between stars are way cooler.",
			"Enemies are a lot tougher.",
			"Take too long and the Custodian grows.",
			"Jumps reach further.",
			"Added binary systems. Two suns!",
			"Stations are rarer, but each one has all five decks.",
			"Events are way simpler. Less reading.",
			"Added science to the game.",
			"We have comets now. Go chase them.",
			"New fight music.",
			"Lots of fixes, mostly in co-op.",
			"New manufacturers: Solari and Probate.",
		],
	},
	{
		version = "0.4.2-alpha.1",
		date = "2026-10-23",
		lines = [
			"COMMS lists what A.S.H. said this run.",
			"Your ship shows only its weapons on LOCAL, in fights and at stations.",
			"Lock on stacks.",
			"A win counts for the manufacturer you launched with.",
		],
	},
	{
		version = "0.4.1-alpha.1",
		date = "2026-10-22",
		lines = [
			"QUESTS lists the quests that events give you.",
			"Quests you finish stay in QUESTS, under COMPLETED.",
			"R turns a material in the hold.",
		],
	},
	{
		version = "0.4.0-alpha.1",
		date = "2026-10-22",
		lines = [
			"Initial alpha release.",
		],
	},
]

const MONTHS := ["JAN", "FEB", "MAR", "APR", "MAY", "JUN",
	"JUL", "AUG", "SEP", "OCT", "NOV", "DEC"]


## The version in project.godot: what this build is, or will be stamped as.
static func build_version() -> String:
	return str(ProjectSettings.get_setting("application/config/version", ""))


## NEXT is headed dev from source and NEXT plus commit in an export, which missed these lines.
static func heading(e: Dictionary) -> String:
	var v := str(e.get("version", ""))
	if v != NEXT:
		return v
	if not BuildInfo.stamped():
		return BuildInfo.stamp()
	return "NEXT · %s" % BuildInfo.info().get("commit", "?")


## "OCT 23" from "2026-10-23"; NOT OUT YET for an entry with no date.
static func day(e: Dictionary) -> String:
	var d := str(e.get("date", "")).split("-")
	if d.size() != 3:
		return "NOT OUT YET"
	return "%s %d" % [MONTHS[clampi(int(d[1]) - 1, 0, 11)], int(d[2])]


## The seen-mark key includes NEXT's line count, so an added line marks the button again.
static func latest_key() -> String:
	if LIST.is_empty():
		return ""
	var e: Dictionary = LIST[0]
	if str(e.get("version", "")) == NEXT:
		return "%s +%d" % [heading(e), (e.get("lines", []) as Array).size()]
	return heading(e)


# ------------------------------------------------------------------ seen mark

## Beside the welcome note's flag, in the settings file (`[news] seen`), so under
## a harness it is that process's scratch file (`DisplaySettings.hints_path`).
const SECTION := "news"
const KEY := "seen"


static func seen_key() -> String:
	var cfg := ConfigFile.new()
	if cfg.load(DisplaySettings.hints_path()) != OK:
		return ""
	return str(cfg.get_value(SECTION, KEY, ""))


static func mark_seen(key: String = "") -> void:
	var cfg := ConfigFile.new()
	cfg.load(DisplaySettings.hints_path())
	cfg.set_value(SECTION, KEY, latest_key() if key == "" else key)
	cfg.save(DisplaySettings.hints_path())


## As if never opened (the tests' fresh profile).
static func forget() -> void:
	var cfg := ConfigFile.new()
	cfg.load(DisplaySettings.hints_path())
	if cfg.has_section_key(SECTION, KEY):
		cfg.erase_section_key(SECTION, KEY)
	cfg.save(DisplaySettings.hints_path())


## The newest notes have not been opened on this profile.
static func unseen() -> bool:
	return latest_key() != "" and seen_key() != latest_key()
