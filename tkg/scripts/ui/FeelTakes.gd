class_name FeelTakes
extends RefCounted

## Jon's Dec 16 perk mocks, each behind a switch: `-- perkshow=1` (the hull perks named as they fire) and
## `-- hoardhud=1..5` (next fight's Hoard Block in the top bar). 0 or absent is today's game, untouched.
## Why: docs/why/FeelTakes.md#the-switches

static var _read := false
static var _perkshow := 0
static var _hoardhud := 0
static var _hoardtip := 0


## Which perk take is on: 0 none, 1 say it when it fires (round 2; the chips, readouts and tags are gone).
static func perkshow() -> int:
	_load()
	return _perkshow


## Which Hoard readout is in the top bar: 0 none, 1 a meter like HEAT, 2 on the hull's cells, 3 the Block chip,
## 4 "HOARD +3 BLOCK", 5 "HOARD +3".
static func hoardhud() -> int:
	_load()
	return _hoardhud


## Which wording 5's hover uses (`HoardHud.how`): 0 the plain rule, 1 sum first, 2 rule first, 3 sum and next step.
static func hoardtip() -> int:
	_load()
	return _hoardtip


static func _load() -> void:
	if _read:
		return
	_read = true
	for a in OS.get_cmdline_user_args():
		if a.begins_with("perkshow="):
			_perkshow = clampi(int(a.substr(9)), 0, 1)
		elif a.begins_with("hoardhud="):
			_hoardhud = clampi(int(a.substr(9)), 0, 5)
		elif a.begins_with("hoardtip="):
			_hoardtip = clampi(int(a.substr(9)), 0, 3)
