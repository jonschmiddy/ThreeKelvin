class_name OptionsPart12

## The comet's readings (Phase 13, Jon's C): taken where the ship met the comet on its path.
## The spot sets the ceiling and the cost (`ScienceHaul.spot_ceiling`, `CometPath.toll_here`). Last in the order.
## Why: docs/why/OptionsPart12.md#comet-readings
static func entries() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	_coma(out)
	_tail(out)
	_crust(out)
	return out


static func _coma(out: Array[Dictionary]) -> void:
	out.append_array([
		{
			id = &"comet_coma",
			title = "Comet ice",
			body = "Ice boils off the comet as it nears the star.",
			tags = [&"science"],
			site = &"comet",
			group = &"",
			weight = 10,
			min_danger = 1,
			max_danger = 10,
			choices = [
				{label = "Read it", burns = true, reads = 1, effect = func() -> Dictionary:
					Run.drain_fuel(OptionTable.science_fuel())
					CometPath.toll_here("Ice off a comet broke the hull.")
					return {text = ""}},
			],
		},
	])


static func _tail(out: Array[Dictionary]) -> void:
	out.append_array([
		{
			id = &"comet_dust",
			title = "Comet dust",
			body = "The comet's dust tail is crossing your spot.",
			tags = [&"science"],
			site = &"comet",
			group = &"",
			weight = 10,
			min_danger = 1,
			max_danger = 10,
			choices = [
				{label = "Read it", burns = true, reads = 1, effect = func() -> Dictionary:
					Run.drain_fuel(OptionTable.science_fuel())
					CometPath.toll_here("Rock in a comet's dust tail broke the hull.")
					return {text = ""}},
			],
		},
	])


static func _crust(out: Array[Dictionary]) -> void:
	out.append_array([
		{
			id = &"comet_crust",
			title = "Comet crust",
			body = "Gas jets throw rock off the comet's crust.",
			tags = [&"science"],
			site = &"comet",
			group = &"",
			weight = 10,
			min_danger = 1,
			max_danger = 10,
			choices = [
				{label = "Read it", burns = true, reads = 1, effect = func() -> Dictionary:
					Run.drain_fuel(OptionTable.science_fuel())
					CometPath.toll_here("A jet off a comet's crust threw rock into the hull.")
					return {text = ""}},
			],
		},
	])
