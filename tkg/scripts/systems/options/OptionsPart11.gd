class_name OptionsPart11

## The science encounters (`the_first_look` to `the_broken_rock`), second to last in the order `OptionTable._authored`
## joins them (`OptionsPart12` is last): `roll_for` draws by table order, so entries never move between or within files.
static func entries() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	out.assign([
		# SCIENCE (Phase 12, Jon's picks Nov 4): readings at a dry world or a belt.
		# Why: docs/why/OptionsPart11.md#science
		{
			id = &"the_first_look",
			title = "Dry world",
			body = "Nobody has read this world yet.",
			tags = [&"science"],
			site = &"barren",
			group = &"",
			weight = 8,
			min_danger = 1,
			max_danger = 4,
			choices = [
				{label = "Read it", burns = true, reads = 1, effect = func() -> Dictionary:
					Run.drain_fuel(OptionTable.science_fuel())
					return {text = ""}},
			],
		},
		{
			id = &"the_old_lander",
			title = "Old lander",
			body = "An old lander sits on the plain with its record box.",
			tags = [&"science"],
			site = &"barren",
			group = &"",
			weight = 8,
			min_danger = 3,
			max_danger = 6,
			choices = [
				{label = "Read it", burns = true, reads = 1, effect = func() -> Dictionary:
					Run.drain_fuel(OptionTable.science_fuel())
					return {text = ""}},
			],
		},
		{
			id = &"the_fresh_slide",
			title = "Fresh slide",
			body = "A cliff came down here, and the rock under it is bare.",
			tags = [&"science"],
			site = &"barren",
			group = &"",
			weight = 8,
			min_danger = 5,
			max_danger = 8,
			choices = [
				{label = "Read it", burns = true, reads = 1, effect = func() -> Dictionary:
					Run.drain_fuel(OptionTable.science_fuel())
					return {text = ""}},
			],
		},
		{
			id = &"the_target_range",
			title = "Old range",
			body = "Old shells left this world full of craters.",
			tags = [&"science"],
			site = &"barren",
			group = &"",
			weight = 8,
			min_danger = 7,
			max_danger = 10,
			choices = [
				{label = "Read it", burns = true, reads = 1, effect = func() -> Dictionary:
					Run.drain_fuel(OptionTable.science_fuel())
					return {text = ""}},
			],
		},
		{
			id = &"the_spare_probe",
			title = "Belt rock",
			body = "Nobody has read this rock in the belt.",
			tags = [&"science"],
			site = &"belt",
			group = &"",
			weight = 8,
			min_danger = 1,
			max_danger = 4,
			choices = [
				{label = "Read it", burns = true, reads = 1, effect = func() -> Dictionary:
					Run.drain_fuel(OptionTable.science_fuel())
					return {text = ""}},
			],
		},
		{
			id = &"the_race_course",
			title = "Race course",
			body = "Racers fly a course through this belt.",
			tags = [&"science"],
			site = &"belt",
			group = &"",
			weight = 8,
			min_danger = 3,
			max_danger = 6,
			choices = [
				{label = "Read it", burns = true, reads = 1, effect = func() -> Dictionary:
					Run.drain_fuel(OptionTable.science_fuel())
					return {text = ""}},
			],
		},
		{
			id = &"the_close_pair",
			title = "Close pair",
			body = "Two rocks circle very close in this belt.",
			tags = [&"science"],
			site = &"belt",
			group = &"",
			weight = 8,
			min_danger = 5,
			max_danger = 8,
			choices = [
				{label = "Read it", burns = true, reads = 1, effect = func() -> Dictionary:
					Run.drain_fuel(OptionTable.science_fuel())
					return {text = ""}},
			],
		},
		{
			id = &"the_broken_rock",
			title = "Broken rock",
			body = "A rock broke up here, and its pieces still spread.",
			tags = [&"science"],
			site = &"belt",
			group = &"",
			weight = 8,
			min_danger = 7,
			max_danger = 10,
			choices = [
				{label = "Read it", burns = true, reads = 1, effect = func() -> Dictionary:
					Run.drain_fuel(OptionTable.science_fuel())
					return {text = ""}},
			],
		},
	])
	return out
