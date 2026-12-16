class_name FeelTakes
extends RefCounted

## Jon's two Dec 16 mocks, each behind a switch: `-- deckfly=1|2|3` (the cards going into the deck when a part is
## fitted) and `-- perkshow=1` (the hull perks named as they fire). 0 or absent is today's game, untouched.
## Why: docs/why/FeelTakes.md#the-switches

static var _read := false
static var _deckfly := 0
static var _perkshow := 0


## Which deck take is on: 0 none, 1 fly one by one, 2 fan then sweep, 3 the stack opens.
static func deckfly() -> int:
	_load()
	return _deckfly


## Which perk take is on: 0 none, 1 say it when it fires (round 2; the chips, readouts and tags are gone).
static func perkshow() -> int:
	_load()
	return _perkshow


static func _load() -> void:
	if _read:
		return
	_read = true
	for a in OS.get_cmdline_user_args():
		if a.begins_with("deckfly="):
			_deckfly = clampi(int(a.substr(8)), 0, 3)
		elif a.begins_with("perkshow="):
			_perkshow = clampi(int(a.substr(9)), 0, 1)
