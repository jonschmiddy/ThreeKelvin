class_name FeelTakes
extends RefCounted

## Jon's Dec 16 perk mock behind a switch: `-- perkshow=1` (the hull perks named as they fire). 0 or absent is
## today's game, untouched.
## Why: docs/why/FeelTakes.md#the-switches

static var _read := false
static var _perkshow := 0


## Which perk take is on: 0 none, 1 say it when it fires (round 2; the chips, readouts and tags are gone).
static func perkshow() -> int:
	_load()
	return _perkshow


static func _load() -> void:
	if _read:
		return
	_read = true
	for a in OS.get_cmdline_user_args():
		if a.begins_with("perkshow="):
			_perkshow = clampi(int(a.substr(9)), 0, 1)
