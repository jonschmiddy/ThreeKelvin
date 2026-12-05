class_name PartyTow
extends RefCounted

## One ship's end of a tow (`NetSession.hitch`, PROTOCOL 25): what the host's word does to this
## ship. The session never touches the ship; `-- sheet=ReviveTest` swaps this for a record per
## peer, as its sessions share one Run. Why: docs/why/PartyTow.md#ship-side


## The host says which wreck this ship tows (0: none).
func set_towing(wreck: int) -> void:
	if Run.towing == wreck:
		return
	Run.towing = wreck
	Sig.resources_changed.emit()


## The host moved this wreck with its tower.
func towed_to(at: int) -> void:
	Run.towed_to(at)
	Router.wreck_moved()


## The host says this wreck reached a station.
func repaired(at: int) -> void:
	if not Run.disabled:
		return
	Run.tow_repaired(at)
	Router.towed_in()


## No partner is left flying, or the session is gone: a wreck's run ends as a death's does.
func party_lost() -> void:
	if not Run.disabled:
		return
	Run.give_up()
	Router.show_game_over()


## Whether this ship is a wreck waiting for a tow.
func is_wreck() -> bool:
	return Run.disabled
