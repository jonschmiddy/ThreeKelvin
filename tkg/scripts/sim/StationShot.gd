extends RefCounted

## Not headless: the dummy display never emits `frame_post_draw`, so a run hangs like a crash.
## Why: docs/why/StationShot.md#station-shot
func run(tree: SceneTree) -> void:
	await tree.process_frame

	# `manufacturer=none` shows an unheld station; a comma list covers contested berths.
	# Why: docs/why/StationShot.md#berth-flags
	var berths: Array[StringName] = [&"pyrath"]
	for a in OS.get_cmdline_user_args():
		if not (a as String).begins_with("manufacturer="):
			continue
		var arg := (a as String).substr(13)
		if arg == "none":
			berths = []
			continue
		var want: Array[StringName] = []
		for piece in arg.split(",", false):
			var id := StringName(piece.strip_edges())
			if DB.manufacturers.has(id):
				want.append(id)
			else:
				print("  no manufacturer '%s' -- skipped" % id)
		if not want.is_empty():
			berths = want
	var berth: StringName = berths[0] if not berths.is_empty() else &"none"
	# `view` and `door` force what the shop shows, as a view is judged in its own window.
	for a3 in OS.get_cmdline_user_args():
		var s3 := a3 as String
		if s3.begins_with("view="):
			StationRoom.forced_views[&"window"] = StringName(s3.substr(5))
		elif s3.begins_with("door="):
			StationRoom.forced_views[&"door"] = StringName(s3.substr(5))
		elif s3.begins_with("room="):
			# One of the fifteen by slug (`capital_stone`), whatever the level
			# and seed would pick. `dev=` still sets the station's level.
			ShopScene.forced_room = s3.substr(5)
		elif s3 == "lights=off":
			ShopScene.fullbright = true
		elif s3 == "people=0":
			ShopScene.no_people = true
		elif s3 == "motes=0":
			ShopScene.no_motes = true
		elif s3 == "steady":
			ShopScene.steady = true
		elif s3 == "marks=bench":
			ShopScene.lit_marks = false
		elif s3.begins_with("clock="):
			ShopScene.pin_clock_ms = float(s3.substr(6))
		elif s3.begins_with("labshots="):
			# The lab's now-and-then sounds this far apart, for a test: `labshots=4,6`.
			var ab := s3.substr(9).split(",")
			LabScene.shot_every = Vector2(float(ab[0]), float(ab[1]))
		elif s3.begins_with("labclock="):
			# The Laboratory held this many seconds after it powered on: `6`
			# is settled, under three is the power-on itself.
			LabScene.pin_clock = float(s3.substr(9))
		elif s3 == "roomview":
			# The room's backdrop and its walkers alone, no room round them.
			StationRoom.view_only = true
		elif s3.begins_with("backdrop="):
			StationRoom.forced_views[&"backdrop"] = StringName(s3.substr(9))
		elif s3.begins_with("yardclock="):
			# The Shipyard held this many seconds after its TV powered on: under
			# four is the power-on and the drones flying in, six is settled.
			YardScene.pin_clock = float(s3.substr(10))
		elif s3.begins_with("yardev="):
			# Rare events fired at seconds after power-on: `yardev=E11:1,E14:3.5`.
			for ev in s3.substr(7).split(","):
				var kv := ev.split(":")
				YardScene.fire_at.append([kv[0], float(kv[1]) if kv.size() > 1 else 0.0])
		elif s3 == "yard=bare":
			# The hall and the ships alone, lit: set against the page's own.
			YardScene.bare = true
		elif s3 == "yard=painted":
			# The yard as painted, no light: set against Jon's pictures.
			YardScene.fullbright = true

	# `runseed=N`: the run's seed fixed, so two runs photograph the same galaxy
	# and the same station (the Lab's savers come in an order dealt from it)
	for a4 in OS.get_cmdline_user_args():
		if (a4 as String).begins_with("runseed="):
			Rng.forced = int((a4 as String).substr(8))
		# `globalseed=N`: the cosmetic generator too (the yard's visitors and forklift), so a before and an after
		# film show the same yard
		elif (a4 as String).begins_with("globalseed="):
			seed(int((a4 as String).substr(11)))
	Run.start_new_run(&"graevor" if berths.is_empty() else berths[0], 1)
	# `hold=CxR` (`chassis=` `weight=`): before `full` packs it, so a bigger hold is packed too.
	DevFlags.apply_hold()
	# `at=N`: docked at system N, not the start, so the Exchange's sky (keyed on the index) is N's.
	if Harness.arg("at") != "":
		Run.at = clampi(int(Harness.arg("at")), 0, Run.map.size() - 1)

	# Builds the same state as `-- station`, so the two flags photograph one screen.
	var here: MapGen.MapNode = Run.node_at()
	here.type = MapGen.NodeType.STATION
	here.development = MapGen.Development.CITY
	# `dev=<level>` (unclaimed, outpost, settlement, city, capital): photograph a
	# station at that level -- the backdrop is drawn from its level's pool.
	for a5 in OS.get_cmdline_user_args():
		if (a5 as String).begins_with("dev="):
			var lv := (a5 as String).substr(4).to_upper()
			if MapGen.Development.has(lv):
				here.development = MapGen.Development[lv]
			else:
				print("  no development level '%s' -- CITY" % lv)
	here.security = 4
	# (docked is at the station: alongside it, as `-- station` leaves you -- dock:A)
	Router.park_at_station(here)
	# Two statements rather than a ternary: `berths` is typed, and an untyped
	# empty array will not assign to it.
	here.berths.clear()
	here.manufacturer = &""
	for id in berths:
		here.berths.append(id)
	if not berths.is_empty():
		here.manufacturer = berths[0]
	here.danger = 5
	for i in 3:
		Run.stow(LootGen.roll_module(4 + i, &"", true))
	for seeded in [&"exotic", &"exotic", &"relic"]:
		Run.stow(MaterialData.of(MaterialTable.by_id(seeded)))
	# Four of the berth's own parts (`sets=N` for another count), so the shelf is judged beside a used ship.
	var want := 4
	for a2 in OS.get_cmdline_user_args():
		if (a2 as String).begins_with("sets="):
			want = int((a2 as String).substr(5))
	if berth != &"none":
		var fitted := 0
		for mid in DB.modules:
			if fitted >= want:
				break
			var md: ModuleData = DB.modules[mid]
			if md.manufacturer != berth:
				continue
			if Run.slots_used(md.slot) >= Run.slots_for(md.slot) or not Run.can_power(md):
				continue
			Run.install_module(md.duplicate(true) as ModuleData)
			fitted += 1
		print("  %d %s parts fitted · %d of the ship" % [fitted,
			DB.short_name(DB.manufacturer_name(berth)), Run.manufacturer_count(berth)])

	# Refits to a frame with its own starter kit, as a run starts it.
	for a10 in OS.get_cmdline_user_args():
		if (a10 as String).begins_with("yardmine="):
			var ym := (a10 as String).substr(9).split(":")
			var weights10 := {"light": HullData.Weight.LIGHT, "medium": HullData.Weight.MEDIUM, "heavy": HullData.Weight.HEAVY}
			Run.fit_chassis(StringName(ym[2]) if ym.size() > 2 else &"graevor", weights10.get(ym[0], HullData.Weight.MEDIUM),
				int(ym[1]) if ym.size() > 1 else 0)
			print("  yardmine: %s, %d parts" % [Run.hull.name, Run.installed.size()])
			break

	# `fit=full` fills every hardpoint with a flyable kit: couplings first, then smallest draw.
	# Why: docs/why/StationShot.md#fit-flag
	for a8 in OS.get_cmdline_user_args():
		if not (a8 as String).begins_with("fit=full"):
			continue
		var fw := (a8 as String).split(":")
		if fw.size() > 1:
			var weights8 := {"light": HullData.Weight.LIGHT, "medium": HullData.Weight.MEDIUM, "heavy": HullData.Weight.HEAVY}
			Run.fit_chassis(Run.hull.manufacturer, weights8.get(fw[1], HullData.Weight.MEDIUM),
				int(fw[2]) if fw.size() > 2 else 0)
		var own: Array[ModuleData] = []
		for mid8 in DB.modules:
			var m8: ModuleData = DB.modules[mid8]
			if m8.manufacturer == Run.hull.manufacturer:
				own.append(m8)
		own.sort_custom(func(x: ModuleData, y: ModuleData) -> bool:
			if x.reactor != y.reactor:
				return x.reactor > y.reactor
			return x.cells() < y.cells())
		for pass8 in 2:
			for m9: ModuleData in own:
				if pass8 == 0 and Run.installed.any(func(on: ModuleData) -> bool: return on.id == m9.id):
					continue
				if Run.slots_used(m9.slot) < Run.slots_for(m9.slot) and Run.can_power(m9):
					Run.install_module(m9.duplicate(true) as ModuleData)
		var mounts8 := 0
		for s8: ModuleData.Slot in [ModuleData.Slot.WEAPON, ModuleData.Slot.SYSTEM, ModuleData.Slot.UTILITY]:
			mounts8 += Run.slots_for(s8)
		print("  fit=full: %s, %d of %d mounts fitted, drawing %d" % [Run.hull.name, Run.installed.size(), mounts8, Run.power_draw()])
		break

	Run.hp = maxi(1, Run.max_hp() - 12)
	Run.add_dross(3)

	# `full` forces the busy case; otherwise the yard hull is a 75% roll and the shelf is luck.
	# Why: docs/why/StationShot.md#full-flag
	if "full" in OS.get_cmdline_user_args():
		while not Run.hold_full() and Run.cargo.size() < 40:
			Run.stow(LootGen.roll_module(5, &"", true))
		Run.add_credits(900)
		here.stocked = true
		# Shelf at its ceiling by `StationScreen._stock_up`'s rule; five parts was no real shelf.
		var cells := StationScreen.SHOP_CELLS
		var cols := StationScreen.SHOP_COLS
		var spins := 0
		while cells > 0 and cols > 0 and spins < 16:
			spins += 1
			var part := LootGen.roll_module(5 + spins, &"", true)
			var took := maxi(1, part.size.x) * maxi(1, part.size.y)
			if took > cells or maxi(1, part.size.x) > cols:
				continue
			cells -= took
			cols -= maxi(1, part.size.x)
			here.shop.append(part)
		here.shop_hull = LootGen.roll_hull(7)
		# `yardhull=medium:2`: a Graevor frame of that weight at that grade on the
		# blocks -- the Yard Drones page stood a grade-A medium there.
		for ah in OS.get_cmdline_user_args():
			if (ah as String).begins_with("yardhull="):
				var wt := (ah as String).substr(9).split(":")
				var weights := {"light": HullData.Weight.LIGHT, "medium": HullData.Weight.MEDIUM, "heavy": HullData.Weight.HEAVY}
				# (`yardhull=medium:2:pyrath`: another manufacturer's frame)
				here.shop_hull = DB.at_tier(DB.hull_for(StringName(wt[2]) if wt.size() > 2 else &"graevor",
					weights.get(wt[0], HullData.Weight.MEDIUM)), int(wt[1]) if wt.size() > 1 else 2)
		print("  full: hold %d · shelf %d · hull on the blocks"
			% [Run.cargo.size(), here.shop.size()])
	# `full` fills the shelf to its ceiling; `stock=N` trims it.
	for a4 in OS.get_cmdline_user_args():
		if (a4 as String).begins_with("stock="):
			var keep := maxi(0, int((a4 as String).substr(6)))
			while here.shop.size() > keep:
				here.shop.pop_back()
	# `holdparts=` / `shelfparts=` (module ids): those parts and nothing else, a manufacturer's parts in place
	_review_parts(here)

	# `ship=` flies a named ship, catching `hull.name` printed for `Run.display_name()`.
	# Parsed before the screen is built, or the deck draws off the old value.
	# Why: docs/why/StationShot.md#moving-day
	for a in OS.get_cmdline_user_args():
		if not (a as String).begins_with("ship="):
			continue
		Run.ship_name = (a as String).substr(5).strip_edges()
		print("  flying the %s (a %s)" % [Run.display_name(), Run.hull.name])
		break

	# `nofaults` reaches the NO FAULTS label, which `full` always rolls past.
	if "nofaults" in OS.get_cmdline_user_args():
		Run.dross = []
		print("  nofaults: %d faults aboard" % Run.dross_count())
	# `hullfull` docks with the hull whole, so PATCH and REPAIR have nothing to
	# sell and their drones stay away (`YardDrones._stay_away`).
	if "hullfull" in OS.get_cmdline_user_args():
		Run.hp = Run.max_hp()
		print("  hullfull: hull %d of %d" % [Run.hp, Run.max_hp()])

	# `noyard` reaches the empty-berth path, which `full` never reaches.
	if "noyard" in OS.get_cmdline_user_args():
		here.shop_hull = null
		print("  noyard: nothing on the blocks")
	# `yardsold`: the ship on the blocks already bought, as a sold bay stands.
	if "yardsold" in OS.get_cmdline_user_args() and here.shop_hull != null:
		here.taken.append(MapGen.OPTION_SHOP_HULL)
		print("  yardsold: the %s sold" % here.shop_hull.name)

	if "moving" in OS.get_cmdline_user_args():
		var offer: HullData = here.shop_hull
		if offer == null:
			offer = LootGen.roll_hull(7)
		Run.transfer_to_hull(offer)
		# `hold=CxR`: the new ship's hold the same size as the old, for the fit renders
		if Harness.arg("hold") != "":
			Run.hull.hold_grid = Run.old_hull.hold_grid
			Run.repack_hold()
		print("  moving: %d stowed, %d still aboard the %s" % [Run.cargo.size(),
			Run.pad.size(), Run.old_hull.name if Run.old_hull != null else "?"])
		# the dock opens over the station, as it does in play
		Router.show_station()
		Router.show_transfer()
	else:
		Router.show_station()

	# `deck=` shoots other decks: the rail is a lift, so every shot was SERVICES.
	# Why: docs/why/StationShot.md#deck-flag
	for a in OS.get_cmdline_user_args():
		if not (a as String).begins_with("deck="):
			continue
		var deck := StringName((a as String).substr(5).strip_edges())
		var scr0 := Router.current as StationScreen
		if scr0 == null:
			break
		# NAMED, not indexed. `TABS` is ordered for reading and the rail draws it
		# in a DIFFERENT order again, so a number here would mean neither.
		var known := false
		for row in StationScreen.TABS:
			if row[0] == deck:
				known = true
				break
		if not known:
			print("[station] no deck '%s' -- staying on the one it opened" % deck)
			break
		# Every station has its lab (Jon, Nov 3), so this never fires; kept for any shut deck.
		# Why: docs/why/StationShot.md#lab-deck
		if deck == &"bench" and not scr0._tabs_on.get(&"bench", true):
			scr0._enable_tab(&"bench", true)
			print("  deck: bench is shut at this station -- opened for the shot")
		scr0._show_tab(deck)
		print("  deck: %s" % deck)
		break

	# `revisit` checks a deck powers on once per docking, and afresh after undock and dock.
	var cmd := OS.get_cmdline_user_args()
	if cmd.has("revisit") or cmd.has("revisit=chart"):
		var scr1 := Router.current as StationScreen
		var deck1: StringName = scr1._tab if scr1 != null else &""
		await tree.create_timer(1.5).timeout
		var legs := ["chart and back"] if cmd.has("revisit=chart") else ["chart and back", "undock and dock"]
		for leg: String in legs:
			if leg == "chart and back":
				Router.show_starchart()
			else:
				Router.show_sector()
			await tree.create_timer(0.5).timeout
			Router.show_station()
			await tree.process_frame
			var scr2 := Router.current as StationScreen
			if scr2 == null:
				print("  revisit: no station after %s" % leg)
				break
			if deck1 == &"bench" and not scr2._tabs_on.get(&"bench", true):
				scr2._enable_tab(&"bench", true)
			scr2._show_tab(deck1)
			await tree.create_timer(0.5).timeout
			var settled := false
			if deck1 == &"bench" and scr2._lab != null:
				settled = scr2._lab._boot_heard
			elif deck1 == &"services" and scr2._scene != null:
				settled = scr2._scene._clock - scr2._scene._tp >= YardScene.SETTLED
			elif deck1 == &"work" and scr2._board_lamp != null:
				settled = scr2._board_lamp._settled and scr2._board_lamp._now() - scr2._board_lamp._boot_at > 5.0
			print("  revisit: %s after %s -- %s" % [deck1, leg, "settled, not powered on again" if settled else "powered on again"])

	# `labtape=` records every sound the lab's power-on plays; it needs a window, or Audio is off.
	# Why: docs/why/StationShot.md#tape-flags
	for a12 in OS.get_cmdline_user_args():
		if not (a12 as String).begins_with("labtape="):
			continue
		var scr12 := Router.current as StationScreen
		if scr12 == null or scr12._lab == null or not scr12._lab.is_visible_in_tree():
			print("  labtape: no lab on screen")
			break
		var lab12 := scr12._lab
		Audio.tape.clear()
		Audio.taping = true
		# `labtapes=S` records S seconds, for the ambience after the power-on.
		var secs12 := 4.5
		for b12 in OS.get_cmdline_user_args():
			if (b12 as String).begins_with("labtapes="):
				secs12 = float((b12 as String).substr(9))
		await tree.create_timer(secs12).timeout
		Audio.taping = false
		# When the lab powered on, in the tape's milliseconds: its clock has run
		# in real time since, so that far back from now.
		var boot12 := float(Time.get_ticks_msec()) - (lab12._lab_clock - lab12._boot_at) * 1000.0
		var heard12 := []
		for e12 in Audio.tape:
			heard12.append([String(e12[0]), snappedf((float(e12[1]) - boot12) / 1000.0, 0.001), float(e12[2]), float(e12[3])])
		var f12 := FileAccess.open((a12 as String).substr(8), FileAccess.WRITE)
		f12.store_string(JSON.stringify({"lab": lab12._level, "heard": heard12}))
		f12.close()
		print("  labtape %s: lab %s, %d sounds" % [(a12 as String).substr(8), lab12._level, heard12.size()])
		break

	# `boardav=` captures the board seen and heard as a player gets it; it needs a window.
	# Why: docs/why/StationShot.md#tape-flags
	for a23 in OS.get_cmdline_user_args():
		if not (a23 as String).begins_with("boardav="):
			continue
		var scr23 := Router.current as StationScreen
		if scr23 == null or scr23._board_lamp == null or not scr23._board_lamp.is_visible_in_tree():
			print("  boardav: no board on screen")
			break
		var bd23 := scr23._board
		var lamp23 := scr23._board_lamp
		var dir23 := (a23 as String).substr(8)
		DirAccess.make_dir_recursive_absolute(dir23)
		var secs23 := 24.0
		for b23 in OS.get_cmdline_user_args():
			if (b23 as String).begins_with("avsecs="):
				secs23 = float((b23 as String).substr(7))
			elif (b23 as String).begins_with("avseed="):
				bd23.station_seed = int((b23 as String).substr(7))
		await tree.process_frame
		# A capture, not a record: `AudioEffectRecord` returns silence here (4.7, WASAPI).
		# Why: docs/why/StationShot.md#audio-capture
		var cap23 := AudioEffectCapture.new()
		cap23.buffer_length = 2.0
		AudioServer.add_bus_effect(0, cap23)
		await tree.create_timer(0.3).timeout
		cap23.clear_buffer()
		var pcm23 := PackedVector2Array()
		var t23 := Time.get_ticks_msec()
		lamp23.power_on(false)
		bd23._pop_at = -1.0
		bd23._pop_next = PostingBoard._t() + PostingBoard.POP_FIRST
		var times23 := []
		var clicked23 := false
		var i23 := 0
		while float(Time.get_ticks_msec() - t23) / 1000.0 < secs23:
			await RenderingServer.frame_post_draw
			var box23 := Rect2i(lamp23.get_global_rect())
			lamp23.get_viewport().get_texture().get_image().get_region(box23).save_png("%s/frame_%04d.png" % [dir23, i23])
			times23.append(float(Time.get_ticks_msec() - t23) / 1000.0)
			pcm23.append_array(cap23.get_buffer(cap23.get_frames_available()))
			if i23 % 20 == 0 and "avmeter" in OS.get_cmdline_user_args():
				var playing23 := 0
				for p23 in Audio._sfx:
					if (p23 as AudioStreamPlayer).playing:
						playing23 += 1
				print("  boardav meter %.2fs: master %.1f dB, %d sfx playing" % [times23[-1], AudioServer.get_bus_peak_volume_left_db(0, 0), playing23])
			i23 += 1
			if not clicked23 and bd23._pop_at >= 0.0 and PostingBoard._t() - bd23._pop_at > 2.5 and bd23.pop_x.has_area():
				clicked23 = true
				var at23 := bd23.get_global_transform() * bd23.pop_x.get_center()
				var target23 := GameShell.input_target(tree)
				for pressed in [true, false]:
					var mb23 := InputEventMouseButton.new()
					mb23.button_index = MOUSE_BUTTON_LEFT
					mb23.pressed = pressed
					mb23.position = at23
					mb23.global_position = at23
					target23.push_input(mb23)
		pcm23.append_array(cap23.get_buffer(cap23.get_frames_available()))
		AudioServer.remove_bus_effect(0, AudioServer.get_bus_effect_count(0) - 1)
		# On 7.1 keep only the front speaker pair, or the sound runs four times too long.
		# Why: docs/why/StationShot.md#audio-capture
		var pairs23 := int(AudioServer.get_speaker_mode()) + 1
		if pairs23 > 1:
			var front23 := PackedVector2Array()
			var blk23 := 512
			var at23b := 0
			while at23b < pcm23.size():
				front23.append_array(pcm23.slice(at23b, mini(at23b + blk23, pcm23.size())))
				at23b += blk23 * pairs23
			pcm23 = front23
		# 16-bit stereo PCM at the mix rate, as a plain RIFF wav
		var rate23 := int(AudioServer.get_mix_rate())
		var data23 := PackedByteArray()
		data23.resize(pcm23.size() * 4)
		for k23 in pcm23.size():
			data23.encode_s16(k23 * 4, int(clampf(pcm23[k23].x, -1.0, 1.0) * 32767.0))
			data23.encode_s16(k23 * 4 + 2, int(clampf(pcm23[k23].y, -1.0, 1.0) * 32767.0))
		var w23 := FileAccess.open("%s/audio.wav" % dir23, FileAccess.WRITE)
		w23.store_buffer("RIFF".to_ascii_buffer())
		w23.store_32(36 + data23.size())
		w23.store_buffer("WAVEfmt ".to_ascii_buffer())
		w23.store_32(16)
		w23.store_16(1)
		w23.store_16(2)
		w23.store_32(rate23)
		w23.store_32(rate23 * 4)
		w23.store_16(4)
		w23.store_16(16)
		w23.store_buffer("data".to_ascii_buffer())
		w23.store_32(data23.size())
		w23.store_buffer(data23)
		w23.close()
		var f23 := FileAccess.open("%s/frames.json" % dir23, FileAccess.WRITE)
		f23.store_string(JSON.stringify(times23))
		f23.close()
		print("  boardav: dev %d seed %d, %d frames over %.1f s, %.1f s of sound at %d Hz" % [lamp23.dev, bd23.station_seed, i23,
			times23[-1] if not times23.is_empty() else 0.0, float(pcm23.size()) / float(rate23), rate23])
		break

	# `boardpieces=` draws each piece of the board's art alone, unlit, for the review page.
	for a24 in OS.get_cmdline_user_args():
		if not (a24 as String).begins_with("boardpieces="):
			continue
		var scr24 := Router.current as StationScreen
		if scr24 == null or scr24._board == null:
			print("  boardpieces: no board on screen")
			break
		var bd24 := scr24._board
		var dir24 := (a24 as String).substr(12)
		DirAccess.make_dir_recursive_absolute(dir24)
		for c24 in scr24._work.get_children():
			(c24 as CanvasItem).visible = false
		var list24 := []
		var kind24 := String(PostingBoard.KINDS[bd24.dev]["kind"])
		if kind24 == "cork":
			for j in BoardCork.count():
				list24.append(["cork_%03d" % j, BoardCork.size_of(j), func(o: Vector2) -> void:
					bd24.draw_set_transform(o, 0.0, Vector2.ONE)
					BoardCork.draw(bd24, j)
					bd24.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)])
		if kind24 == "white":
			for j in BoardWhite.count():
				list24.append(["white_%03d" % j, BoardWhite.size_of(j), func(o: Vector2) -> void:
					bd24.draw_set_transform(o, 0.0, Vector2.ONE)
					BoardWhite.draw(bd24, j)
					bd24.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)])
		if kind24 == "cork" or kind24 == "white":
			list24.append(["town_wanted", Vector2(136, 170), func(o: Vector2) -> void: bd24._sheet(o, Vector2(136, 170), 0.0, bd24._wanted, 0.5)])
			list24.append(["town_news", Vector2(122, 106), func(o: Vector2) -> void: bd24._sheet(o, Vector2(122, 106), 0.0, bd24._news, 0.88)])
			list24.append(["town_flyer", Vector2(110, 96), func(o: Vector2) -> void: bd24._sheet(o, Vector2(110, 96), 0.0, bd24._flyer, 0.88)])
			list24.append(["town_rota", Vector2(100, 58), func(o: Vector2) -> void: bd24._sheet(o, Vector2(100, 58), 0.0, bd24._card, 0.88)])
			for mid in PostingBoard.POSTS.keys():
				if DB.manufacturers.has(mid):
					list24.append(["post_%s" % mid, Vector2(118, 96), func(o: Vector2) -> void: bd24._sheet(o, Vector2(118, 96), 0.0, bd24._post.bind(mid), 0.86)])
		if kind24 == "lcd":
			for j in BoardScreen.ADS.size():
				list24.append(["ad_%03d" % j, Vector2(104, 170), func(o: Vector2) -> void: bd24._sheet(o, Vector2(104, 170), 0.0, bd24._ad.bind(j), 0.5)])
			for j in BoardScreen.STRIPS.size():
				list24.append(["strip_%03d" % j, Vector2(248, 30), func(o: Vector2) -> void:
					var S: Dictionary = BoardScreen.STRIPS[j]
					var strip := Rect2(o, Vector2(248, 30))
					bd24.draw_rect(strip, S["bg"])
					bd24.centre_text_at(String(S["t"]), strip.position.x, strip.position.y + 13.0, strip.size.x, UITheme.FS_SMALL, S["ink"])
					bd24.centre_text_at(String(S["s"]), strip.position.x, strip.position.y + 25.0, strip.size.x, UITheme.FS_SMALL, Color(S["ink"]).darkened(0.25))
					bd24.draw_rect(Rect2(strip.end.x - 16.0, strip.position.y + 2.0, 14.0, 9.0), Color(0, 0, 0, 0.35))
					bd24.text_at("AD", strip.end.x - 14.0, strip.position.y + 9.0, UITheme.FS_SMALL, Color(1, 1, 1, 0.85))])
			for j in BoardScreen.POPUPS.size():
				list24.append(["popup_%03d" % j, Vector2(176, 88), func(o: Vector2) -> void: bd24._popup(BoardScreen.POPUPS[j], Rect2(o, Vector2(176, 88)), 1.0)])
			list24.append(["screen_featured", Vector2(136, 170), func(o: Vector2) -> void: bd24._sheet(o, Vector2(136, 170), 0.0, bd24._featured, 0.5)])
			for mid in PostingBoard.POSTS.keys():
				if DB.manufacturers.has(mid):
					list24.append(["sponsored_%s" % mid, Vector2(118, 96), func(o: Vector2) -> void: bd24._sheet(o, Vector2(118, 96), 0.0, bd24._sponsored.bind(mid), 0.86)])
		# the bare board, lit as the game lights it
		scr24._board_lamp.power_on(true)
		bd24.piece = func() -> void: pass
		bd24.queue_redraw()
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		var box24 := Rect2i(scr24._board_lamp.get_global_rect())
		scr24._board_lamp.get_viewport().get_texture().get_image().get_region(box24).save_png("%s/board.png" % dir24)
		# the pieces, unlit, so each is seen as drawn
		scr24._board_lamp.visible = false
		var out24 := []
		for e in list24:
			var sz24: Vector2 = e[1]
			var o24 := ((bd24.size - sz24) * 0.5).floor()
			var paint24: Callable = e[2]
			bd24.piece = func() -> void: paint24.call(o24)
			bd24.queue_redraw()
			await RenderingServer.frame_post_draw
			await RenderingServer.frame_post_draw
			var g24 := bd24.get_global_transform() * (o24 - Vector2(8, 8))
			var r24 := Rect2i(Vector2i(g24), Vector2i(sz24 + Vector2(18, 20)))
			bd24.get_viewport().get_texture().get_image().get_region(r24).save_png("%s/%s.png" % [dir24, e[0]])
			out24.append({"id": e[0], "w": r24.size.x, "h": r24.size.y})
		bd24.piece = Callable()
		scr24._board_lamp.visible = true
		var f24 := FileAccess.open("%s/pieces.json" % dir24, FileAccess.WRITE)
		f24.store_string(JSON.stringify(out24))
		f24.close()
		print("  boardpieces: %d pieces of %s to %s" % [out24.size(), kind24, dir24])
		break

	# `boardtape=` records the sounds the board plays after power-on; it needs a window.
	for a22 in OS.get_cmdline_user_args():
		if not (a22 as String).begins_with("boardtape="):
			continue
		var scr22 := Router.current as StationScreen
		if scr22 == null or scr22._board_lamp == null or not scr22._board_lamp.is_visible_in_tree():
			print("  boardtape: no board on screen")
			break
		var lamp22 := scr22._board_lamp
		Audio.tape.clear()
		Audio.taping = true
		var secs22 := 12.0
		for b22 in OS.get_cmdline_user_args():
			if (b22 as String).begins_with("boardtapes="):
				secs22 = float((b22 as String).substr(11))
		await tree.create_timer(secs22).timeout
		Audio.taping = false
		var boot22 := lamp22._boot_at * 1000.0
		var heard22 := []
		for e22 in Audio.tape:
			heard22.append([String(e22[0]), snappedf((float(e22[1]) - boot22) / 1000.0, 0.001)])
		var f22 := FileAccess.open((a22 as String).substr(10), FileAccess.WRITE)
		f22.store_string(JSON.stringify({"dev": lamp22.dev, "heard": heard22}))
		f22.close()
		print("  boardtape: dev %d, %s" % [lamp22.dev, heard22])
		break

	# `yardtape=` records the Shipyard's sounds on its own clock; it needs a window.
	# Why: docs/why/StationShot.md#tape-flags
	for a14 in OS.get_cmdline_user_args():
		if not (a14 as String).begins_with("yardtape="):
			continue
		var scr14 := Router.current as StationScreen
		if scr14 == null or scr14._scene == null or not scr14._scene.is_visible_in_tree():
			print("  yardtape: no yard on screen")
			break
		var yard14 := scr14._scene
		var secs14 := 12.0
		var buys14: Array = []
		for b14 in OS.get_cmdline_user_args():
			if (b14 as String).begins_with("yardtapes="):
				secs14 = float((b14 as String).substr(10))
			elif (b14 as String).begins_with("yardbuy="):
				for pair in (b14 as String).substr(8).split(","):
					var kv14 := pair.split(":")
					buys14.append([int(kv14[0]), float(kv14[1]), false])
		Audio.tape.clear()
		Audio.taping = true
		var boot14 := float(Time.get_ticks_msec()) - (yard14._clock - yard14._tp) * 1000.0
		while (float(Time.get_ticks_msec()) - boot14) / 1000.0 < secs14:
			var now14 := (float(Time.get_ticks_msec()) - boot14) / 1000.0
			for bb14: Array in buys14:
				if not bb14[2] and now14 >= float(bb14[1]):
					bb14[2] = true
					scr14._on_yard_service(int(bb14[0]))
			await RenderingServer.frame_post_draw
		Audio.taping = false
		var heard14 := []
		for e14 in Audio.tape:
			heard14.append([String(e14[0]), snappedf((float(e14[1]) - boot14) / 1000.0, 0.001)])
		var f14 := FileAccess.open((a14 as String).substr(9), FileAccess.WRITE)
		f14.store_string(JSON.stringify({"yard": yard14.level, "heard": heard14}))
		f14.close()
		print("  yardtape %s: yard %s, %d sounds" % [(a14 as String).substr(9), yard14.level, heard14.size()])
		break

	# `-- stationshot full hovermine` shows YOUR ship's slab in the Shipyard,
	# which a pushed event cannot reach any more than it can the other one.
	if "hovermine" in OS.get_cmdline_user_args():
		var yard2 := Router.current as StationScreen
		if yard2 != null:
			yard2._on_mine_hover(true)
			# Width is measured too: with no blocks this slab is narrowest and shows slack first.
			await RenderingServer.frame_post_draw
			await RenderingServer.frame_post_draw
			if yard2._mine_slab != null:
				var mn: Vector2 = yard2._mine_slab.get_combined_minimum_size()
				print("  mine slab %.0fx%.0f (min %.0fx%.0f)" % [
					yard2._mine_slab.size.x, yard2._mine_slab.size.y,
					mn.x, mn.y])

	# `-- stationshot full purge` opens the fault picker, which is a modal and so
	# unreachable by any flag that only chooses a deck.
	if "purge" in OS.get_cmdline_user_args():
		var scr := Router.current as StationScreen
		if scr != null:
			scr._open_purge()

	# `flyby` holds the clock at a ship crossing the window, so a pass is shot on purpose.
	for a10 in OS.get_cmdline_user_args():
		if not ((a10 as String) == "flyby" or (a10 as String).begins_with("flyby=")):
			continue
		var want10 := int((a10 as String).substr(6)) if (a10 as String).begins_with("flyby=") else 1
		var scr10 := Router.current as StationScreen
		if scr10 == null or scr10._exchange == null:
			print("  flyby: no Exchange on screen")
			break
		var ex10: ExchangeScene = scr10._exchange
		var fr10: Variant = ex10.room.get("sky_frame", null)
		if not (fr10 is Array):
			print("  flyby: this room frames no window")
			break
		var win10 := Rect2(float(fr10[0]), float(fr10[1]), float(fr10[2]), float(fr10[3]))
		var seen10 := 0
		var was_in := false
		for step10 in 2400:
			ex10._clock = float(step10) * 0.25
			ex10._pose_cast()
			var now_in := false
			for p10 in ex10._posed:
				var r10 := Rect2(p10[1], Vector2((p10[0] as Texture2D).get_size()))
				if win10.encloses(r10):
					now_in = true
			if now_in and not was_in:
				seen10 += 1
				if seen10 == want10:
					ShopScene.pin_clock_ms = ex10._clock * 1000.0
					print("  flyby: pass %d in the window at %.2fs" % [seen10, ex10._clock])
					break
			was_in = now_in
		if seen10 < want10:
			print("  flyby: only %d passes through the window in ten minutes" % seen10)
		break

	# A room shot is of the room: a real pointer over a part would open a tooltip across it.
	for a7 in OS.get_cmdline_user_args():
		if (a7 as String).begins_with("roomshot=") and Router.current != null:
			Router.current.get_viewport().gui_disable_input = true

	# Thirty frames: the screen builds four panels, and one frame catches half of them unsized.
	for i in 30:
		await RenderingServer.frame_post_draw

	# THE LAB'S SCREEN, ZOOMED (science S9): `labmode=room|board|augment|strip|upgrade` with
	# `deck=bench`, so each page can be photographed at every level.
	# Why: docs/why/StationShot.md#the-labs-screen
	await _lab_mode(tree)
	if OS.get_cmdline_user_args().has("saverfilm"):
		await _saver_film(tree)
		tree.quit()
		return
	for a_sv in OS.get_cmdline_user_args():
		if (a_sv as String).begins_with("saverstills="):
			await _saver_stills(tree, (a_sv as String).substr(12))
			tree.quit()
			return
	if OS.get_cmdline_user_args().has("saverturn"):
		await _saver_turn(tree)
		tree.quit()
		return

	# Prints the bar's width: it was 983px in a 960 window, so additions spend a tiny margin.
	# Why: docs/why/StationShot.md#bar-width
	if Router.hud != null and Router.hud._row != null:
		var need: float = Router.hud._row.get_combined_minimum_size().x
		# against the row's clip (932 at a 960 window), not the panel's 944:
		# past the clip the row's end is cut off, padding or no
		var have: float = (Router.hud._row.get_parent() as Control).size.x
		print("  hud row wants %.0f of %.0f%s" % [need, have,
			"  <-- CLIPPED by %.0f" % (need - have) if need > have else ""])

	# Buys as a player does; the drop goes straight to the counter, not a warped mouse.
	# Why: docs/why/StationShot.md#buy-and-sell
	if "buy" in OS.get_cmdline_user_args():
		# Dumps something first, as `full` fills the hold and the counter rightly says NO ROOM.
		var scr7 := Router.current as StationScreen
		var icon: ModuleIcon = null
		var pick7: HoldItem = null
		if scr7 != null and scr7._shelf != null:
			for c7 in scr7._shelf.find_children("*", "ModuleIcon", true, false):
				pick7 = (c7 as ModuleIcon).held_item()
				break
		# Room for THIS part: a wide one needs more than a single free cell.
		while pick7 != null and not Run.has_room_for(pick7) and not Run.cargo.is_empty():
			Run.cargo.pop_back()
		Sig.ship_changed.emit()
		for i8 in 6:
			await tree.process_frame
		if scr7 != null and scr7._shelf != null:
			for c8 in scr7._shelf.find_children("*", "ModuleIcon", true, false):
				if (c8 as ModuleIcon).held_item() == pick7:
					icon = c8 as ModuleIcon
					break
		if icon == null or scr7._till == null:
			print("buy: FAIL -- no part on the rack, or no counter")
		else:
			# `Run.stow` puts a part in the hold, or on the pad beside it when no
			# gap in the hold is its shape; either is bought.
			var had := Run.cargo.size() + Run.pad.size()
			var cash := Run.credits
			var part: HoldItem = icon.held_item()
			var target := GameShell.input_target(tree)
			var at := icon.get_global_rect().get_center()
			var mv := InputEventMouseMotion.new()
			mv.position = at
			mv.global_position = at
			target.push_input(mv)
			await tree.process_frame
			var dn := InputEventMouseButton.new()
			dn.button_index = MOUSE_BUTTON_LEFT
			dn.pressed = true
			dn.position = at
			dn.global_position = at
			dn.button_mask = MOUSE_BUTTON_MASK_LEFT
			target.push_input(dn)
			await tree.process_frame
			var mv2 := InputEventMouseMotion.new()
			mv2.position = at + Vector2(10.0, -10.0)
			mv2.global_position = mv2.position
			mv2.relative = Vector2(10.0, -10.0)
			mv2.button_mask = MOUSE_BUTTON_MASK_LEFT
			target.push_input(mv2)
			await tree.process_frame
			var data: Variant = target.gui_get_drag_data()
			var live := target.gui_is_dragging() and typeof(data) == TYPE_DICTIONARY
			var took := false
			if live:
				var local := scr7._till.size * 0.5
				if scr7._till._can_drop_data(local, data):
					scr7._till._drop_data(local, data)
					took = true
			var up := InputEventMouseButton.new()
			up.button_index = MOUSE_BUTTON_LEFT
			up.pressed = false
			up.position = mv2.position
			up.global_position = mv2.position
			target.push_input(up)
			for i7 in 12:
				await tree.process_frame
			var now_have := Run.cargo.size() + Run.pad.size()
			var ok := live and took and now_have == had + 1 and Run.credits < cash \
				and (Run.cargo.has(part) or Run.pad.has(part))
			print("buy: %s -- drag %s, counter %s, carried %d -> %d, credits %d -> %d" % [
				"PASS" if ok else "FAIL", "live" if live else "never started",
				"took it" if took else "refused (%s)" % scr7._till._why, had,
				now_have, cash, Run.credits])

	# Sells as a player does: the same drag as the buy test, the other way across the room.
	if "sell" in OS.get_cmdline_user_args():
		var scr8 := Router.current as StationScreen
		var icon8: Control = null
		var part8: HoldItem = null
		# `sellwhat=scrap`: a scrap tote, which the Exchange buys too (Jon, Dec 3: 3B).
		var tote8 := Harness.arg("sellwhat") == "scrap"
		if scr8 != null and scr8._hold_grid != null:
			for c9 in scr8._hold_grid.get_children():
				if not c9.has_method("held_item"):
					continue
				var m9: HoldItem = c9.held_item()
				if tote8 and not (m9 is ScrapPile):
					continue
				if m9 != null and TradeCounter.refusal(TradeCounter.Side.PAYS, m9) == "":
					icon8 = c9 as Control
					part8 = m9
					break
		if icon8 == null or scr8._sell_desk == null:
			print("sell: FAIL -- nothing in the hold the counter will take, or no counter")
		else:
			var had8 := Run.cargo.size()
			var cash8 := Run.credits
			var target8 := GameShell.input_target(tree)
			var at8 := icon8.get_global_rect().get_center()
			var mv8 := InputEventMouseMotion.new()
			mv8.position = at8
			mv8.global_position = at8
			target8.push_input(mv8)
			await tree.process_frame
			var dn8 := InputEventMouseButton.new()
			dn8.button_index = MOUSE_BUTTON_LEFT
			dn8.pressed = true
			dn8.position = at8
			dn8.global_position = at8
			dn8.button_mask = MOUSE_BUTTON_MASK_LEFT
			target8.push_input(dn8)
			await tree.process_frame
			var mv9 := InputEventMouseMotion.new()
			mv9.position = at8 + Vector2(10.0, -10.0)
			mv9.global_position = mv9.position
			mv9.relative = Vector2(10.0, -10.0)
			mv9.button_mask = MOUSE_BUTTON_MASK_LEFT
			target8.push_input(mv9)
			await tree.process_frame
			var data8: Variant = target8.gui_get_drag_data()
			var live8 := target8.gui_is_dragging() and typeof(data8) == TYPE_DICTIONARY
			var took8 := false
			# `sellshot=<png>`: held over the counter with its quote up, before it is let go.
			var shot8 := Harness.arg("sellshot")
			if live8 and shot8 != "":
				# held above the quote, which stands at 55% of the counter: at its middle the tote hid it
				var desk8 := scr8._sell_desk.get_global_rect()
				var over8 := (desk8.position + desk8.size * Vector2(0.5, 0.3)).round()
				var mv10 := InputEventMouseMotion.new()
				mv10.position = over8
				mv10.global_position = over8
				mv10.relative = over8 - mv9.position
				mv10.button_mask = MOUSE_BUTTON_MASK_LEFT
				target8.push_input(mv10)
				for i10 in 10:
					await RenderingServer.frame_post_draw
				# The ghost follows the OS pointer (`ItemIcon.Ghost`) and that pointer's absence cleared the
				# quote: the first still had neither. Both are put where the pushed pointer is.
				var plate8 := ItemIcon.carried
				if plate8 != null and plate8.get_parent() != null:
					plate8.get_parent().set_process(false)
					plate8.global_position = (over8 - plate8.size * 0.5).round()
				var lit8 := scr8._sell_desk._can_drop_data(scr8._sell_desk.size * 0.5, data8)
				for i11 in 3:
					await RenderingServer.frame_post_draw
				DirAccess.make_dir_recursive_absolute(shot8.get_base_dir())
				tree.root.get_texture().get_image().save_png(shot8)
				print("sell: held over the counter, quoting %d CR (%s) -> %s" % [TradeCounter.offer(part8),
					"lit" if lit8 else "refused", shot8])
			if live8:
				var local8 := scr8._sell_desk.size * 0.5
				if scr8._sell_desk._can_drop_data(local8, data8):
					scr8._sell_desk._drop_data(local8, data8)
					took8 = true
			var up8 := InputEventMouseButton.new()
			up8.button_index = MOUSE_BUTTON_LEFT
			up8.pressed = false
			up8.position = mv9.position
			up8.global_position = mv9.position
			target8.push_input(up8)
			for i9 in 12:
				await tree.process_frame
			var ok8 := live8 and took8 and Run.cargo.size() == had8 - 1 \
				and not Run.cargo.has(part8) and Run.credits > cash8
			print("sell: %s -- drag %s, counter %s, hold %d -> %d, credits %d -> %d" % [
				"PASS" if ok8 else "FAIL", "live" if live8 else "never started",
				"took it" if took8 else "refused (%s)" % scr8._sell_desk._why, had8,
				Run.cargo.size(), cash8, Run.credits])

	# `skyview=` draws the station's sky at backdrop size; seed, size and frame flags tune it.
	# Why: docs/why/StationShot.md#sky-flags
	for a9 in OS.get_cmdline_user_args():
		if not (a9 as String).begins_with("skyview="):
			continue
		var node9: MapGen.MapNode = Run.node_at()
		var was_index := node9.index
		var seeds9: Array = [was_index]
		var size9 := Vector2i(800, 400)
		var frame9 := Rect2()
		for a10 in OS.get_cmdline_user_args():
			if (a10 as String).begins_with("skyseed="):
				seeds9 = Array((a10 as String).substr(8).split(",")).map(func(v): return int(v))
			if (a10 as String).begins_with("skysize="):
				var wh9 := (a10 as String).substr(8).split("x")
				size9 = Vector2i(int(wh9[0]), int(wh9[1]))
			if (a10 as String).begins_with("skyframe="):
				var fr9 := (a10 as String).substr(9).split(",")
				frame9 = Rect2(float(fr9[0]), float(fr9[1]), float(fr9[2]), float(fr9[3]))
		for seed9 in seeds9:
			node9.index = seed9
			var vp := SubViewport.new()
			vp.size = size9
			vp.transparent_bg = false
			vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
			var sky := SpaceBackdrop.new()
			sky.size = Vector2(size9)
			sky.frame_in = frame9
			vp.add_child(sky)
			tree.root.add_child(vp)
			sky.setup(node9)
			for i9 in 6:
				await RenderingServer.frame_post_draw
			var path9 := (a9 as String).substr(8).replace("{seed}", str(seed9))
			vp.get_texture().get_image().save_png(path9)
			print("  skyview %s (index %d)" % [path9, seed9])
			if "skyparts" in OS.get_cmdline_user_args() and sky._body != null:
				var body9: Image = sky._body.get_image()
				body9.resize(body9.get_width() * sky._body_px, body9.get_height() * sky._body_px,
					Image.INTERPOLATE_NEAREST)
				body9.save_png(path9.replace(".png", "_body.png"))
				sky._body = null
				sky.queue_redraw()
				vp.render_target_update_mode = SubViewport.UPDATE_ONCE
				for i10 in 4:
					await RenderingServer.frame_post_draw
				vp.get_texture().get_image().save_png(path9.replace(".png", "_stars.png"))
				print("  skyparts: body %dx%d at %.4f,%.4f of the view, disc top %d, radius %d" % [
					body9.get_width(), body9.get_height(), sky._body_at.x, sky._body_at.y,
					int(sky._disc_top), int(sky._disc_r)])
			vp.queue_free()
		node9.index = was_index
		break

	# `roomshot` is the room at 1:1; the window shot is scaled through the tube, useless for diffs.
	for a6 in OS.get_cmdline_user_args():
		if not (a6 as String).begins_with("roomshot="):
			continue
		var scr6 := Router.current as StationScreen
		# THE SHIPYARD is a picture too: its 766x482 from its top-left.
		if scr6 != null and scr6._scene != null and scr6._scene.is_visible_in_tree():
			var yb := Rect2i(Vector2i(scr6._scene.get_global_rect().position), Vector2i(YardScene.W, YardScene.H))
			var yframe := scr6._scene.get_viewport().get_texture().get_image()
			yframe.get_region(yb).save_png((a6 as String).substr(9))
			# and where each stand stands, its picture's left edge, to crop by
			var xs6: Array = []
			for P6: Dictionary in scr6._scene.placed:
				for s6: Dictionary in P6.get("supports", []):
					xs6.append(int(s6["x"]))
			print("  roomshot %s: yard %s at %s, stands at %s" % [(a6 as String).substr(9), scr6._scene.level, yb, xs6])
			break
		# THE LABORATORY is a picture, not a room: its 740x431 from its top-left.
		if scr6 != null and scr6._lab != null and scr6._lab.is_visible_in_tree():
			var lb := Rect2i(Vector2i(scr6._lab.get_global_rect().position), Vector2i(LabScene.PANEL))
			var lframe := scr6._lab.get_viewport().get_texture().get_image()
			lframe.get_region(lb).save_png((a6 as String).substr(9))
			print("  roomshot %s: lab %s at %s" % [(a6 as String).substr(9), scr6._lab._level, lb])
			break
		# THE ROOM ON SCREEN: the Exchange's when that deck is up, else the shop's.
		var room6: ShopScene = null
		if scr6 != null:
			room6 = scr6._shop
			if scr6._exchange != null and scr6._exchange.is_visible_in_tree():
				room6 = scr6._exchange
		if room6 == null:
			print("  roomshot: no room on screen")
			break
		var box := Rect2i(room6.get_global_rect())
		var frame := room6.get_viewport().get_texture().get_image()
		var out := frame.get_region(box)
		out.save_png((a6 as String).substr(9))
		print("  roomshot %s: room %s at %s, backdrop %s" % [(a6 as String).substr(9),
			room6.room.get("slug", "?"), box, room6._bd_id])
	# `roomclip` records frames, since speed can only be judged in motion.
	for a11 in OS.get_cmdline_user_args():
		if not (a11 as String).begins_with("roomclip="):
			continue
		var scr11 := Router.current as StationScreen
		var room11: ShopScene = null
		if scr11 != null:
			room11 = scr11._shop
			if scr11._exchange != null and scr11._exchange.is_visible_in_tree():
				room11 = scr11._exchange
		if room11 == null:
			print("  roomclip: no room on screen")
			break
		var frames11 := 90
		var step11 := 66.0
		var back11 := 2000.0
		for b11 in OS.get_cmdline_user_args():
			if (b11 as String).begins_with("clipframes="):
				frames11 = int((b11 as String).substr(11))
			elif (b11 as String).begins_with("clipms="):
				step11 = float((b11 as String).substr(7))
			elif (b11 as String).begins_with("clipfrom="):
				back11 = float((b11 as String).substr(9))
		var t11 := maxf(0.0, ShopScene.pin_clock_ms - back11) if ShopScene.pin_clock_ms >= 0.0 else 0.0
		var dir11 := (a11 as String).substr(9)
		DirAccess.make_dir_recursive_absolute(dir11)
		if StationRoom.view_only:
			# `roomview`: nothing of the room over its backdrop, so what is
			# filmed is the place outside and the people walking it.
			for c11 in room11.get_children() + room11.get_parent().get_children():
				if c11 is CanvasItem and c11 != room11:
					(c11 as CanvasItem).visible = false
		var box11 := Rect2i(room11.get_global_rect())
		for i11 in frames11:
			ShopScene.pin_clock_ms = t11 + float(i11) * step11
			room11.queue_redraw()
			await RenderingServer.frame_post_draw
			await RenderingServer.frame_post_draw
			var img11 := room11.get_viewport().get_texture().get_image().get_region(box11)
			img11.save_png("%s/frame_%03d.png" % [dir11, i11])
		print("  roomclip: %d frames from %.2fs to %s" % [frames11, t11 / 1000.0, dir11])
		break

	# `boardpop` clicks the popup's X as a player does and prints whether it shut.
	var btn17 := "boardpopbtn" in OS.get_cmdline_user_args()
	if "boardpop" in OS.get_cmdline_user_args() or btn17:
		var scr17 := Router.current as StationScreen
		var bd17: PostingBoard = scr17._board if scr17 != null else null
		if bd17 == null or not bd17.screen():
			print("  boardpop: no screen on this board")
		else:
			var waited := 0.0
			while not bd17.pop_x.has_area() and waited < 25.0:
				await tree.create_timer(0.1).timeout
				waited += 0.1
			if not bd17.pop_x.has_area():
				print("  boardpop: no popup came")
			else:
				# it stays up until it is shut: wait a while, then look
				await tree.create_timer(6.0).timeout
				print("  boardpop: after 6s untouched it is %s" % ["still up" if bd17.pop_x.has_area() else "GONE"])
				var at17 := bd17.get_global_transform() * (bd17.pop_btn if btn17 else bd17.pop_x).get_center()
				var target17 := GameShell.input_target(tree)
				for pressed in [true, false]:
					var mb17 := InputEventMouseButton.new()
					mb17.button_index = MOUSE_BUTTON_LEFT
					mb17.pressed = pressed
					mb17.position = at17
					mb17.global_position = at17
					target17.push_input(mb17)
					await tree.process_frame
				await tree.process_frame
				print("  boardpop: popup opened after %.1fs; after a click on its %s it is %s" % [waited, "button" if btn17 else "X",
					"shut" if not bd17.pop_x.has_area() else "STILL OPEN"])

	# `boardclip=` records the board on its lamp's real clock, so the power-on is in it.
	for a16 in OS.get_cmdline_user_args():
		if not (a16 as String).begins_with("boardclip="):
			continue
		var scr16 := Router.current as StationScreen
		if scr16 == null or scr16._board_lamp == null or not scr16._board_lamp.is_visible_in_tree():
			print("  boardclip: no board on screen")
			break
		var frames16 := 90
		var step16 := 33.0
		for b16 in OS.get_cmdline_user_args():
			if (b16 as String).begins_with("clipframes="):
				frames16 = int((b16 as String).substr(11))
			elif (b16 as String).begins_with("clipms="):
				step16 = float((b16 as String).substr(7))
		var dir16 := (a16 as String).substr(10)
		DirAccess.make_dir_recursive_absolute(dir16)
		var lamp16 := scr16._board_lamp
		var box16 := Rect2i(lamp16.get_global_rect())
		for i16 in frames16:
			await tree.create_timer(step16 / 1000.0).timeout
			await RenderingServer.frame_post_draw
			var img16 := lamp16.get_viewport().get_texture().get_image().get_region(box16)
			img16.save_png("%s/frame_%03d.png" % [dir16, i16])
		print("  boardclip: %d frames of %s to %s" % [frames16, box16, dir16])
		break

	# `boardtab=<i>`: on a screen, click tab i (0 ALL, 1 HAULAGE, 2 BOUNTY, 3 HEAT)
	# as a player does, and print each tab's count and how many notices show.
	for a20 in OS.get_cmdline_user_args():
		if not (a20 as String).begins_with("boardtab="):
			continue
		var scr20 := Router.current as StationScreen
		var bd20: PostingBoard = scr20._board if scr20 != null else null
		if bd20 == null or not bd20.screen():
			print("  boardtab: no screen on this board")
			break
		await tree.process_frame
		await RenderingServer.frame_post_draw
		var i20 := int((a20 as String).substr(9))
		print("  boardtab: counts %s, %d notices before" % [bd20.tab_counts, scr20._work.get_child_count()])
		var at20 := bd20.get_global_transform() * bd20._tab_rects[i20].get_center()
		var target20 := GameShell.input_target(tree)
		for pressed in [true, false]:
			var mb20 := InputEventMouseButton.new()
			mb20.button_index = MOUSE_BUTTON_LEFT
			mb20.pressed = pressed
			mb20.position = at20
			mb20.global_position = at20
			target20.push_input(mb20)
			await tree.process_frame
		await tree.process_frame
		print("  boardtab: picked %s, tab is %d, %d notices after" % [PostingBoard.TABS[i20], bd20.tab, scr20._work.get_child_count()])
		# `tabshot=<png>`: and photograph the board after
		for b20 in OS.get_cmdline_user_args():
			if (b20 as String).begins_with("tabshot="):
				scr20._board_lamp.power_on(true)
				await RenderingServer.frame_post_draw
				await RenderingServer.frame_post_draw
				var box20 := Rect2i(scr20._board_lamp.get_global_rect())
				scr20._board_lamp.get_viewport().get_texture().get_image().get_region(box20).save_png((b20 as String).substr(8))
		break

	# `boardsign=` shoots before and after SIGN (Jon, Oct 22: the whole hiring board resets).
	for a25 in OS.get_cmdline_user_args():
		if not (a25 as String).begins_with("boardsign="):
			continue
		var dir25 := (a25 as String).substr(10)
		DirAccess.make_dir_recursive_absolute(dir25)
		var scr25 := Router.current as StationScreen
		if scr25 == null or scr25._work == null:
			print("  boardsign: no Hiring Board")
			break
		var t25 := Time.get_ticks_msec()
		while Time.get_ticks_msec() - t25 < 20000 and not scr25.deck_subject(&"work").has_area():
			await tree.process_frame
		await tree.create_timer(1.0).timeout
		var sign25: Button = null
		for note25 in scr25._work.get_children():
			for b25 in (note25 as Node).find_children("*", "Button", true, false):
				if (b25 as Button).text == "SIGN":
					sign25 = b25
					break
			if sign25 != null:
				break
		if sign25 == null:
			print("  boardsign: no job to sign on this board")
			break
		var rects25: Array[Rect2] = []
		for n25 in scr25._work.get_children():
			rects25.append((n25 as Control).get_global_rect())
		await RenderingServer.frame_post_draw
		tree.root.get_texture().get_image().save_png("%s/before.png" % dir25)
		var at25 := sign25.get_global_rect().get_center()
		var target25 := GameShell.input_target(tree)
		var mv25 := InputEventMouseMotion.new()
		mv25.position = at25
		mv25.global_position = at25
		target25.push_input(mv25)
		await tree.process_frame
		# (on the hidden desktop the window may never have the pointer in it, and
		# a button takes a press only while hovered)
		sign25.notification(Control.NOTIFICATION_MOUSE_ENTER)
		var had25 := Run.contracts.size()
		for pressed25 in [true, false]:
			var mb25 := InputEventMouseButton.new()
			mb25.button_index = MOUSE_BUTTON_LEFT
			mb25.pressed = pressed25
			mb25.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed25 else 0
			mb25.position = at25
			mb25.global_position = at25
			target25.push_input(mb25)
			await tree.process_frame
		for i25 in 10:
			await tree.process_frame
		await RenderingServer.frame_post_draw
		tree.root.get_texture().get_image().save_png("%s/after.png" % dir25)
		var moved25 := 0
		var kids25 := scr25._work.get_children()
		for j25 in mini(kids25.size(), rects25.size()):
			if (kids25[j25] as Control).get_global_rect() != rects25[j25]:
				moved25 += 1
		print("  boardsign: %s -- %d jobs in the ledger (%d before), %d notes (%d before), %d moved" % [
			"signed" if Run.contracts.size() == had25 + 1 else "NOT signed", Run.contracts.size(), had25,
			kids25.size(), rects25.size(), moved25])
		tree.quit()
		return

	# `reelclip=<dir>`: each of the screen's commercials alone, from its first
	# moment to its last, a frame every 33 ms, in `<dir>/<i>/`, cropped to it.
	for a21 in OS.get_cmdline_user_args():
		if not (a21 as String).begins_with("reelclip="):
			continue
		var scr21 := Router.current as StationScreen
		if scr21 == null or scr21._board == null or not scr21._board.screen():
			print("  reelclip: no screen on this board")
			break
		for c21 in scr21._work.get_children():
			(c21 as CanvasItem).visible = false
		scr21._board_lamp.power_on(true)
		var bd21 := scr21._board
		var dir21 := (a21 as String).substr(9)
		for ci in BoardCommercial.count():
			DirAccess.make_dir_recursive_absolute("%s/%d" % [dir21, ci])
			bd21.reel = ci
			bd21.reel_from = PostingBoard._t()
			var f21 := 0
			while PostingBoard._t() - bd21.reel_from < BoardCommercial.LENGTH:
				await RenderingServer.frame_post_draw
				var o := bd21.get_global_transform() * Vector2(PostingBoard.FRAME_W + 8.0, PostingBoard.FRAME_W + 8.0)
				bd21.get_viewport().get_texture().get_image().get_region(Rect2i(Vector2i(o), Vector2i(107, 170))).save_png(
					"%s/%d/frame_%03d.png" % [dir21, ci, f21])
				f21 += 1
				await tree.create_timer(0.033).timeout
			print("  reelclip: %s, %d frames" % [BoardCommercial.NAMES[ci], f21])
		bd21.reel = -1
		break

	# `boardpool=` lays out every piece in the level's pool with its number, for checking new ones.
	for a19 in OS.get_cmdline_user_args():
		if not (a19 as String).begins_with("boardpool="):
			continue
		var scr19 := Router.current as StationScreen
		if scr19 == null or scr19._board == null or scr19._board_lamp == null:
			print("  boardpool: no board on screen")
			break
		var dir19 := (a19 as String).substr(10)
		DirAccess.make_dir_recursive_absolute(dir19)
		for c19 in scr19._work.get_children():
			(c19 as CanvasItem).visible = false
		scr19._board_lamp.power_on(true)
		var bd19 := scr19._board
		bd19.gallery_from = 0
		var page19 := 0
		while bd19.gallery_from < bd19.gallery_count():
			bd19.queue_redraw()
			await tree.process_frame
			await RenderingServer.frame_post_draw
			await RenderingServer.frame_post_draw
			page19 += 1
			var box19 := Rect2i(scr19._board_lamp.get_global_rect())
			scr19._board_lamp.get_viewport().get_texture().get_image().get_region(box19).save_png(
				"%s/pool_%02d.png" % [dir19, page19])
			if bd19.gallery_shown <= 0:
				print("  boardpool: piece %d does not fit on a page" % bd19.gallery_from)
				break
			bd19.gallery_from += bd19.gallery_shown
		print("  boardpool: %d pieces on %d pages to %s" % [bd19.gallery_count(), page19, dir19])
		break

	# `boardseeds=` shows the board at different stations, as its pieces are keyed to the station.
	for a18 in OS.get_cmdline_user_args():
		if not (a18 as String).begins_with("boardseeds="):
			continue
		var scr18 := Router.current as StationScreen
		if scr18 == null or scr18._board == null or scr18._board_lamp == null:
			print("  boardseeds: no board on screen")
			break
		var count18 := 12
		for b18 in OS.get_cmdline_user_args():
			if (b18 as String).begins_with("seedcount="):
				count18 = int((b18 as String).substr(10))
		var dir18 := (a18 as String).substr(11)
		DirAccess.make_dir_recursive_absolute(dir18)
		scr18._board_lamp.power_on(true)
		for s18 in range(1, count18 + 1):
			scr18._board.station_seed = s18
			await tree.process_frame
			await RenderingServer.frame_post_draw
			await RenderingServer.frame_post_draw
			var box18 := Rect2i(scr18._board_lamp.get_global_rect())
			scr18._board_lamp.get_viewport().get_texture().get_image().get_region(box18).save_png(
				"%s/seed_%03d.png" % [dir18, s18])
		print("  boardseeds: %d boards to %s" % [count18, dir18])
		break

	# `railclip=` records the elevator on its real clock, to set against `tools/room_stage/rail/`.
	for a15 in OS.get_cmdline_user_args():
		if not (a15 as String).begins_with("railclip="):
			continue
		var scr15 := Router.current as StationScreen
		if scr15 == null or scr15._spine == null:
			print("  railclip: no elevator on screen")
			break
		var frames15 := 90
		var step15 := 33.0
		for b15 in OS.get_cmdline_user_args():
			if (b15 as String).begins_with("clipframes="):
				frames15 = int((b15 as String).substr(11))
			elif (b15 as String).begins_with("clipms="):
				step15 = float((b15 as String).substr(7))
		var dir15 := (a15 as String).substr(9)
		DirAccess.make_dir_recursive_absolute(dir15)
		var sp15 := scr15._spine
		var box15 := Rect2i(sp15.get_global_rect())
		for i15 in frames15:
			await tree.create_timer(step15 / 1000.0).timeout
			await RenderingServer.frame_post_draw
			var img15 := sp15.get_viewport().get_texture().get_image().get_region(box15)
			img15.save_png("%s/frame_%03d_%d.png" % [dir15, i15, Time.get_ticks_msec()])
		print("  railclip: %d frames of %s to %s" % [frames15, box15, dir15])
		break

	# `labclip=` records the lab on its own clock from a settled power-on, at 740x431.
	for a14 in OS.get_cmdline_user_args():
		if not (a14 as String).begins_with("labclip="):
			continue
		var scr14 := Router.current as StationScreen
		if scr14 == null or scr14._lab == null or not scr14._lab.is_visible_in_tree():
			print("  labclip: no lab on screen")
			break
		var frames14 := 90
		var step14 := 66.0
		var from14 := 6.0
		for b14 in OS.get_cmdline_user_args():
			if (b14 as String).begins_with("clipframes="):
				frames14 = int((b14 as String).substr(11))
			elif (b14 as String).begins_with("clipms="):
				step14 = float((b14 as String).substr(7))
			elif (b14 as String).begins_with("clipfrom="):
				from14 = float((b14 as String).substr(9))
		var dir14 := (a14 as String).substr(8)
		DirAccess.make_dir_recursive_absolute(dir14)
		var lab14 := scr14._lab
		var box14 := Rect2i(Vector2i(lab14.get_global_rect().position), Vector2i(LabScene.PANEL))
		for i14 in frames14:
			LabScene.pin_clock = from14 + float(i14) * step14 / 1000.0
			await RenderingServer.frame_post_draw
			await RenderingServer.frame_post_draw
			var img14 := lab14.get_viewport().get_texture().get_image().get_region(box14)
			img14.save_png("%s/frame_%03d.png" % [dir14, i14])
		print("  labclip: %d frames from %.2fs to %s" % [frames14, from14, dir14])
		break

	# `yardclip=` records the Shipyard on its own clock; `yardbuy=` buys, takes or backs out.
	# Why: docs/why/StationShot.md#clip-flags
	for a13 in OS.get_cmdline_user_args():
		if not (a13 as String).begins_with("yardclip="):
			continue
		var scr13 := Router.current as StationScreen
		if scr13 == null or scr13._scene == null or not scr13._scene.is_visible_in_tree():
			print("  yardclip: no yard on screen")
			break
		var frames13 := 90
		var step13 := 66.0
		var from13 := 0.0
		var buys13: Array = []
		for b13 in OS.get_cmdline_user_args():
			if (b13 as String).begins_with("clipframes="):
				frames13 = int((b13 as String).substr(11))
			elif (b13 as String).begins_with("clipms="):
				step13 = float((b13 as String).substr(7))
			elif (b13 as String).begins_with("clipfrom="):
				from13 = float((b13 as String).substr(9))
			elif (b13 as String).begins_with("yardbuy="):
				for pair in (b13 as String).substr(8).split(","):
					var kv13 := pair.split(":")
					var key13 := {"take": -1, "backout": -2}
					buys13.append([int(key13.get(kv13[0], int(kv13[0]) if kv13[0].is_valid_int() else -9)), float(kv13[1]), false])
		var dir13 := (a13 as String).substr(9)
		DirAccess.make_dir_recursive_absolute(dir13)
		var yard13 := scr13._scene
		var box13 := Rect2i(Vector2i(yard13.get_global_rect().position), Vector2i(YardScene.W, YardScene.H))
		for i13 in frames13:
			var s13 := from13 + float(i13) * step13 / 1000.0
			for bb: Array in buys13:
				if not bb[2] and s13 >= float(bb[1]):
					bb[2] = true
					var hp13 := Run.hp
					var cr13 := Run.credits
					if int(bb[0]) == -2:
						var ts13: TransferScreen = null
						if Router.dock != null:
							for c13 in Router.dock.get_children():
								if c13 is TransferScreen:
									ts13 = c13
						if ts13 != null:
							ts13._back_out()
						print("  yardbuy backout at %.2fs: %s, hull %s, credits %d -> %d" % [s13,
							"backed out" if ts13 != null else "no dock open", Run.hull.name, cr13, Run.credits])
						continue
					if int(bb[0]) < 0:
						# the ship clicked, its panel up, TAKE IT pressed: as a player buys it
						var was13 := Run.hull.name
						var u13 := Time.get_ticks_usec()
						var took13 := await sale_take(tree, scr13)
						print("  yardbuy take at %.2fs: %s, hull %s -> %s, credits %d -> %d, %.1f ms" % [s13, took13, was13, Run.hull.name, cr13, Run.credits, (Time.get_ticks_usec() - u13) / 1000.0])
						continue
					scr13._on_yard_service(int(bb[0]))
					print("  yardbuy %d at %.2fs: hull %d -> %d of %d, credits %d -> %d" % [int(bb[0]), s13, hp13, Run.hp, Run.max_hp(), cr13, Run.credits])
			if is_instance_valid(yard13):
				yard13.step_to(s13)
			await RenderingServer.frame_post_draw
			await RenderingServer.frame_post_draw
			if not is_instance_valid(yard13):
				# the station went, and the yard with it
				print("  yardclip: the yard closed at %.2fs" % s13)
				frames13 = i13
				break
			var img13 := yard13.get_viewport().get_texture().get_image().get_region(box13)
			img13.save_png("%s/frame_%03d.png" % [dir13, i13])
		print("  yardclip: %d frames from %.2fs to %s" % [frames13, from13, dir13])
		break
	await _yard_sale(tree)
	await _deck_film(tree)
	await _yard_perf(tree)
	await _air_batch(tree)

	print("  %s · %s" % ["no berth" if berth == &"none"
		else DB.manufacturer_name(berth) + " berth",
		MapGen.development_name(here.development)])
	_sky_note()
	var path := "user://station_%s.png" % berth
	tree.root.get_texture().get_image().save_png(path)
	print("wrote ", ProjectSettings.globalize_path(path))
	for a_s in OS.get_cmdline_user_args():
		if (a_s as String).begins_with("stillto="):
			var to := (a_s as String).substr(8)
			DirAccess.make_dir_recursive_absolute(to.get_base_dir())
			# the game's own 960x540, not the window's bent glass (`GameShell`)
			var vp_s: Viewport = Router.current.get_viewport() if Router.current != null else tree.root
			vp_s.get_texture().get_image().save_png(to)
			print("wrote ", to)
		# `windowto=<png>`: the window as the player sees it, glass and all, out of the throwaway profile
		elif (a_s as String).begins_with("windowto="):
			var wto := (a_s as String).substr(9)
			DirAccess.make_dir_recursive_absolute(wto.get_base_dir())
			tree.root.get_texture().get_image().save_png(wto)
			print("wrote ", wto)

	# `layerhz` times redraws: captures a twelfth of a second apart miss uneven 30 Hz layers.
	for a in OS.get_cmdline_user_args():
		if a.begins_with("layerhz="):
			var secs := float(a.trim_prefix("layerhz="))
			var stamps: Array[int] = []
			var rooms: Array[Node] = tree.root.find_children("*", "StationRoom", true, false)
			var cast_n := 0
			var figures := 0
			for r in rooms:
				print("  room %s: visible %s, views %d, strips %d, walk lines %d, backdrop %s" % [
					r.get_class() if r.get_script() == null else r.name, r.is_visible_in_tree(),
					r._views.size(), r._strips.size(), r._walk_lines.size(), r._backdrop])
				(r as CanvasItem).draw.connect(func(): stamps.append(Time.get_ticks_usec()))
				for w in r._cast:
					cast_n += 1
					if bool(w.get("figure", false)):
						figures += 1
			var until := Time.get_ticks_msec() + int(secs * 1000.0)
			var fps_sum := 0.0
			var fps_n := 0
			while Time.get_ticks_msec() < until:
				await RenderingServer.frame_post_draw
				fps_sum += Engine.get_frames_per_second()
				fps_n += 1
			var gaps := {}
			for i in range(1, stamps.size()):
				var g := roundi(float(stamps[i] - stamps[i - 1]) / 1000.0)
				if g > 0:
					gaps[g] = int(gaps.get(g, 0)) + 1
			var keys := gaps.keys()
			keys.sort()
			var hist := PackedStringArray()
			for k in keys:
				hist.append("%dms x%d" % [k, gaps[k]])
			print("  layer: %d room(s), %d in the cast (%d drawn figures), %.1f redraws/s, %.0f fps" % [
				rooms.size(), cast_n, figures, float(stamps.size()) / secs,
				fps_sum / maxf(1.0, float(fps_n))])
			print("  layer gaps: ", ", ".join(hist))

	# `frames=N` takes extra shots, as a still cannot show that a walker walks.
	for a in OS.get_cmdline_user_args():
		if a.begins_with("frames="):
			var n := int(a.trim_prefix("frames="))
			for f in n:
				var until := Time.get_ticks_msec() + 83
				while Time.get_ticks_msec() < until:
					await RenderingServer.frame_post_draw
				var fp := "user://station_%s_f%02d.png" % [berth, f]
				tree.root.get_texture().get_image().save_png(fp)
			print("wrote %d frames" % n)
	# `filmhold=S` holds the deck S seconds of game time before quitting, for a film with its sound
	# (`render.sh --fixed-fps 30 --write-movie`); then how long each deck's sound took to open.
	for a in OS.get_cmdline_user_args():
		if a.begins_with("filmhold="):
			var until := GameClock.now() + float(a.trim_prefix("filmhold="))
			while GameClock.now() < until:
				await tree.process_frame
			for dk: StringName in StationSound.open_ms:
				print("  station sound: %s opened in %.2f ms" % [dk, StationSound.open_ms[dk]])
	tree.quit()


## `airbatch=<json>` (the Shipyard halls' levels page): a list of clips, each `{atmos, from, frames, out}`: the
## hall's air built again with those dials over its own (`YardScene.rebuild_air`), then a still of the yard every
## frame of its clock held from `from` s after power-on, so every level of a dial shows the same moments.
## Why: docs/why/StationShot.md#clip-flags
func _air_batch(_tree: SceneTree) -> void:
	var path := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("airbatch="):
			path = a.substr(9)
	if path == "":
		return
	var scr := Router.current as StationScreen
	if scr == null or scr._scene == null:
		print("  airbatch: no yard on screen")
		return
	var y := scr._scene
	var jobs: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not jobs is Array:
		print("  airbatch: no jobs in ", path)
		return
	var box := Rect2i(Vector2i(y.get_global_rect().position), Vector2i(YardScene.W, YardScene.H))
	for j: Dictionary in jobs:
		RoomAtmosDials.set_override(PackedStringArray(["atmos=" + String(j["atmos"])]))
		y.rebuild_air()
		var dir := String(j["out"])
		DirAccess.make_dir_recursive_absolute(dir)
		for i in int(j["frames"]):
			y.step_to(float(j["from"]) + float(i) / 30.0)
			await RenderingServer.frame_post_draw
			await RenderingServer.frame_post_draw
			y.get_viewport().get_texture().get_image().get_region(box).save_png("%s/f%05d.png" % [dir, i])
		print("  airbatch: %s %s, %d frames" % [y.level, j["atmos"], int(j["frames"])])
	RoomAtmosDials.set_override(PackedStringArray())

## THE LAB'S SCREEN, ZOOMED, in the state the arguments ask for (see the list
## where it is called). Nothing without `labmode=`.
## `deckfilm=<dir>`: the deck as a player sees it (the game's whole 960x540), a still on every frame of the
## running clock, for a film with the game's own sound (`--write-movie` in the same run); `filmwait=N` frames
## first (the yard settled), then `filmframes=N`. Why: docs/why/StationShot.md#clip-flags
func _deck_film(tree: SceneTree) -> void:
	var dir := ""
	var n := 600
	var wait := 180
	for a in OS.get_cmdline_user_args():
		if a.begins_with("deckfilm="):
			dir = a.substr(9)
		elif a.begins_with("filmframes="):
			n = int(a.substr(11))
		elif a.begins_with("filmwait="):
			wait = int(a.substr(9))
	if dir == "":
		return
	DirAccess.make_dir_recursive_absolute(dir)
	var vp: Viewport = Router.current.get_viewport() if Router.current != null else tree.root
	for i in wait:
		await tree.process_frame
	# Each still's yard clock, its lamps' levels and the drops the air drew since the last still (`clock.jsonl`),
	# so sound made for the film starts on what the picture shows. Why: docs/why/StationShot.md#clip-flags
	var scr := Router.current as StationScreen
	var y: YardScene = scr._scene if scr != null else null
	var log := FileAccess.open("%s/clock.jsonl" % dir, FileAccess.WRITE) if y != null else null
	var seen := -1
	for i in n:
		await RenderingServer.frame_post_draw
		vp.get_texture().get_image().save_png("%s/f%05d.png" % [dir, i])
		if log != null:
			var row := {"i": i, "t": y._t, "tb": y._t - y._tp, "flk": y.light.flk_lamp, "pop": y.light.pop_t0}
			var a: RoomAtmos = y.air.atmos if y.air != null else null
			if a != null:
				row["lamps"] = Array(y.air.atmos_levels())
				var fresh := a.landed_n - seen if seen >= 0 else a.landed.size()
				seen = a.landed_n
				row["drops"] = a.landed.slice(maxi(0, a.landed.size() - fresh)).map(
					func(v: Vector4) -> Array: return [v.x, v.y, v.z, v.w])
			log.store_line(JSON.stringify(row))
	print("  deckfilm: %d frames to %s" % [n, dir])


## `yardperf=1`: the Shipyard's whole frame over 300 frames (the station's viewport, GPU and CPU) and the hall's
## air's tick (`RoomAtmos.last_us`), as `ShipRoomShot perf=1` measures the ship-select rooms.
func _yard_perf(tree: SceneTree) -> void:
	if not OS.get_cmdline_user_args().has("yardperf=1"):
		return
	var scr := Router.current as StationScreen
	if scr == null or scr._scene == null:
		print("  yardperf: no yard on screen")
		return
	var y := scr._scene
	var vp := y.get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp, true)
	for i in 60:
		await tree.process_frame
	var frames := 300
	var all := PackedFloat64Array([0.0, 0.0, 0.0])
	for f in frames:
		await RenderingServer.frame_post_draw
		all[0] += RenderingServer.viewport_get_measured_render_time_cpu(vp)
		all[1] += RenderingServer.viewport_get_measured_render_time_gpu(vp)
		all[2] += y.air.atmos.last_us if y.air != null else 0
	print("  yardperf %s air %s: whole frame render cpu %.3f ms gpu %.3f ms, RoomAtmos.tick %.3f ms" % [y.level,
		"on" if y.air != null else "off", all[0] / frames, all[1] / frames, all[2] / frames / 1000.0])


func _lab_mode(tree: SceneTree) -> void:
	var mode := ""
	for a in OS.get_cmdline_user_args():
		if (a as String).begins_with("labmode="):
			mode = (a as String).substr(8)
	if mode == "":
		return
	var scr := Router.current as StationScreen
	if scr == null or scr.lab_zoom() == null:
		print("  labmode: no station on screen")
		return
	var zoom := scr.lab_zoom()
	var pick := Vector2i(-1, -1)
	var buy := -1
	var hold := -1.0
	for a in OS.get_cmdline_user_args():
		var s := a as String
		if s.begins_with("points="):
			fill_hold(int(s.substr(7)))
		elif s.begins_with("credits="):
			Run.credits = int(s.substr(8))
		elif s.begins_with("labgrade="):
			var fr := DB.hull_for(Run.hull.manufacturer, Run.hull.weight)
			if fr != null:
				Run.hull = DB.at_tier(fr, clampi(int(s.substr(9)), 0, 3))
		elif s.begins_with("owned="):
			var o := s.substr(6).split(",")
			for b in mini(3, o.size()):
				Run.board_owned[b] = clampi(int(o[b]), 0, 3)
		elif s.begins_with("board="):
			var ids: Array[StringName] = []
			for id in s.substr(6).split(","):
				ids.append(StringName(id.strip_edges()))
			if ids.size() == 9:
				Run.board = ids
		elif s.begins_with("labpick="):
			var pk := s.substr(8).split(",")
			pick = Vector2i(int(pk[0]), int(pk[1]))
		elif s.begins_with("labbuy="):
			buy = int(s.substr(7))
		elif s.begins_with("labphase="):
			zoom.board.hold_phase(float(s.substr(9)))
		elif s.begins_with("labzoom="):
			hold = clampf(float(s.substr(8)), 0.0, 1.0)
	# (the pointer stays out of it: a shot is of the page, not of the desk's mouse)
	scr.get_viewport().gui_disable_input = true
	Sig.resources_changed.emit()
	if mode == "room":
		for i in 6:
			await RenderingServer.frame_post_draw
		print("  labmode: room, the sign-on on the glass: %s, %s" % [scr._login.state, scr._login.owner_name()])
		return
	var want_part := &""
	var want_affix := -1
	var press := false
	for a2 in OS.get_cmdline_user_args():
		var s2 := a2 as String
		if s2.begins_with("labparts="):
			var halves := s2.substr(9).split("/")
			# (straight off the ship: a full hold would refuse an uninstall)
			Run.installed.clear()
			for h0 in Run.cargo.duplicate():
				if h0 is ModuleData:
					Run.cargo.erase(h0)
			for id0 in halves[0].split(",", false):
				if DB.modules.has(StringName(id0)):
					Run.install_module((DB.modules[StringName(id0)] as ModuleData).duplicate(true) as ModuleData)
			# (what the strip of a hull put in the hold goes too)
			for h1 in Run.cargo.duplicate():
				if h1 is ModuleData:
					Run.cargo.erase(h1)
			if halves.size() > 1:
				for id1 in halves[1].split(",", false):
					if DB.modules.has(StringName(id1)):
						Run.stow((DB.modules[StringName(id1)] as ModuleData).duplicate(true) as ModuleData)
		elif s2.begins_with("labaug="):
			for pair in s2.substr(7).split(","):
				var kv := pair.split(":")
				for m1: ModuleData in Run.installed + _held_parts():
					if String(m1.id) == kv[0]:
						var list: Array[AffixData] = m1.affixes.duplicate()
						list.append(Science._affix(StringName(kv[1])))
						m1.affixes = list
						m1.augmented = true
		elif s2.begins_with("laboffer="):
			LabAugment.forced_offer.clear()
			for nm in s2.substr(9).split(","):
				LabAugment.forced_offer.append(StringName(nm))
		elif s2.begins_with("labpart="):
			want_part = StringName(s2.substr(8))
		elif s2.begins_with("labaffix="):
			want_affix = int(s2.substr(9))
		elif s2 == "labdo":
			press = true
		elif s2.begins_with("labfilm=") or s2.begins_with("labrelic="):
			var mat := &"survey_film" if s2.begins_with("labfilm=") else &"relic"
			# (exactly that many: the run's own seeded relic goes too)
			Run.spend_material(mat, Run.material(mat))
			for i0 in int(s2.split("=")[1]):
				# (a part out of a full hold to make room, the shot's own stock)
				var crate := MaterialData.of(MaterialTable.by_id(mat))
				while not Run.place_in_hold(crate) and not _held_parts().is_empty():
					Run.cargo.erase(_held_parts()[-1])
	Run.hp = Run.max_hp()
	Sig.ship_changed.emit()
	var tab := &"research" if mode == "board" else (&"augment" if mode == "strip" else StringName(mode))
	if hold >= 0.0:
		LabZoom.hold_at = hold
	zoom.open(tab)
	zoom.finish()
	if pick.x >= 0:
		zoom.board.pick = pick
		zoom.board.refresh()
	if buy >= 0:
		zoom._on_buy(buy)
	if tab == &"augment":
		var aug := zoom.augment
		for m2: ModuleData in Run.installed + _held_parts():
			if want_part != &"" and m2.id == want_part:
				aug.pick_part(m2, &"strip" if mode == "strip" else &"augment")
		if mode == "strip" and want_part == &"":
			for m3: ModuleData in Run.installed + _held_parts():
				if not m3.affixes.is_empty():
					aug.pick_part(m3, &"strip")
					break
		if want_affix >= 0:
			aug.pick_affix(want_affix)
		if press:
			aug._commit()
		aug.hold_phase(0.35)
	if tab == &"upgrade":
		# `labdo` presses UPGRADE: the hold opens to pay
		if press:
			zoom._on_upgrade()
		zoom.upgrade.hold_phase(0.35)
	# PAYING: `labdrop=N` drops the cheapest row in N times, `labhover=i` points at row i
	for a5 in OS.get_cmdline_user_args():
		var s5 := a5 as String
		if s5.begins_with("labdrop=") and zoom.pay.is_open():
			for k in int(s5.substr(8)):
				zoom.pay.drop(0)
	for a6 in OS.get_cmdline_user_args():
		var s6 := a6 as String
		if s6.begins_with("labhover=") and zoom.pay.is_open():
			zoom.pay.hover = int(s6.substr(9))
			zoom.pay.queue_redraw()
			zoom.pay.lit_changed.emit()
	zoom.pay._age = 10.0
	for i in 6:
		await RenderingServer.frame_post_draw
	var bad := zoom.check()
	print("  labmode: %s on %s, %d points in the hold, owned %s, paying %s, box test %s" % [mode, zoom._level,
		Science.hold_points(), str(Run.board_owned), "%d of %d" % [zoom.pay.filled(), zoom.pay.need] if zoom.pay.is_open() else "no",
		"clean" if bad.is_empty() else "; ".join(bad)])


## The hold's materials set to about `points` of Lab points: a spread of sources and grades, so the
## hologram has rows to show, then commons for the rest (`points=N`).
static func fill_hold(points: int) -> void:
	for m in Science.hold_materials():
		Run.take_from_hold(m)
	var left := points
	for tier: StringName in [&"rare", &"uncommon", &"epic", &"common"]:
		for src in MaterialTable.SOURCES:
			var rows := MaterialTable.rows_of(src, tier)
			if rows.is_empty():
				continue
			var m := MaterialData.of(rows[0])
			if Science.points_of(m) > left or not Run.has_room_for(m):
				continue
			if Run.stow(m):
				left -= Science.points_of(m)
	while left > 0:
		var c := MaterialData.of(MaterialTable.by_id(&"coil_stock"))
		if not Run.stow(c):
			break
		left -= 1


## `holdparts=a,b` empties the hold but its scrap totes and stows those parts in order; `shelfparts=a,b`
## stocks the shelf with them, each that fits its 16 cells and stands on its two boards (`_stock_up`'s
## rule). What did not fit is printed, so a manufacturer's parts can be shot in batches (Orvaken's 25, Dec 4).
func _review_parts(here: MapGen.MapNode) -> void:
	var hold := Harness.arg("holdparts")
	if hold != "":
		for c: HoldItem in Run.cargo.duplicate():
			if not c is ScrapPile:
				Run.take_from_hold(c)
		var left: Array[String] = []
		for id in hold.split(",", false):
			var m := DB.modules.get(StringName(id)) as ModuleData
			if m == null or not Run.place_in_hold(m.duplicate(true) as ModuleData):
				left.append(id)
		print("  holdparts: %d in the hold, left out: %s" % [Run.cargo.size(), ", ".join(left)])
	var shelf := Harness.arg("shelfparts")
	if shelf == "":
		return
	here.shop.clear()
	here.stocked = true
	var cells := StationScreen.SHOP_CELLS
	var out: Array[String] = []
	for id in shelf.split(",", false):
		var m := DB.modules.get(StringName(id)) as ModuleData
		var trial: Array = here.shop.duplicate()
		if m != null:
			trial.append(m.duplicate(true))
		if m == null or m.cells() > cells or not ShelfDisplay.stands_on(trial, 2):
			out.append(id)
			continue
		cells -= m.cells()
		here.shop.append(trial.back())
	print("  shelfparts: %d on the shelf, left out: %s" % [here.shop.size(), ", ".join(out)])


## The modules in the hold (not its crates).
func _held_parts() -> Array[ModuleData]:
	var out: Array[ModuleData] = []
	for h in Run.cargo:
		if h is ModuleData:
			out.append(h)
	return out


func _film_still(tree: SceneTree, scr: StationScreen, base: String) -> void:
	await RenderingServer.frame_post_draw
	var img := tree.root.get_texture().get_image()
	img.save_png(base + ".png")
	# the glass, 16 room px round it, at the window's own 2x
	var k := float(img.get_width()) / 960.0
	var g := scr._lab.glass_rect().grow(16.0)
	var xf := scr._lab.get_global_transform()
	var r := Rect2i(Rect2(xf * g.position * k, g.size * xf.get_scale().x * k))
	img.get_region(r.intersection(Rect2i(Vector2i.ZERO, img.get_size()))).save_png(base + "_glass.png")
	print("FILM still %s" % base)
	print("FILM boxes %s %s" % [base, str(scr._login.check())])


func _film_move(target: Viewport, at: Vector2) -> void:
	var mv := InputEventMouseMotion.new()
	mv.position = at
	mv.global_position = at
	target.push_input(mv)


func _film_click(tree: SceneTree, target: Viewport, at: Vector2) -> void:
	_film_move(target, at)
	await tree.process_frame
	for pressed in [true, false]:
		var mb := InputEventMouseButton.new()
		mb.button_index = MOUSE_BUTTON_LEFT
		mb.pressed = pressed
		mb.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
		mb.position = at
		mb.global_position = at
		target.push_input(mb)
		if pressed:
			await tree.process_frame


## A USED RUN FOR THE SAVERS (the hold's points, steps owned, a route flown, parts
## augmented), from `points=N owned=a,b,c savertrail=N aug=N`.
func _saver_run() -> void:
	var trail_n := 0
	for a in OS.get_cmdline_user_args():
		var s := a as String
		if s.begins_with("points="):
			fill_hold(int(s.substr(7)))
		elif s.begins_with("owned="):
			var o := s.substr(6).split(",")
			for b in mini(3, o.size()):
				Run.board_owned[b] = clampi(int(o[b]), 0, 3)
		elif s.begins_with("savertrail="):
			trail_n = int(s.substr(11))
		elif s.begins_with("aug="):
			var n_aug := int(s.substr(4))
			for i in mini(n_aug, Run.installed.size()):
				Run.installed[i].augmented = true
	# A ROUTE FLOWN: back from here along the links, so the galaxy saver has one
	if trail_n > 1 and Run.trail.size() < trail_n and not Run.map.is_empty():
		var path: Array[int] = [Run.at]
		var rng := RandomNumberGenerator.new()
		rng.seed = 5
		while path.size() < trail_n:
			var nd: MapGen.MapNode = Run.map[path[-1]]
			var opts: Array[int] = []
			for l in nd.links:
				if not path.has(l):
					opts.append(l)
			if opts.is_empty():
				break
			path.append(opts[rng.randi() % opts.size()])
		path.reverse()
		Run.trail = PackedInt32Array(path)
		Run.jumps = path.size() - 1
	Sig.resources_changed.emit()


## SAVER FILM: a used run, the room powered on, the saver at rest (`restn`
## frames), the pointer onto the glass (`hovern`), a click, the camera in,
## landed. Every wait counts frames: the movie writer's frames are game time.
## `filmstills=DIR` writes the rest and the hover there, the window and the glass.
func _saver_film(tree: SceneTree) -> void:
	var scr := Router.current as StationScreen
	if scr == null or scr.lab_zoom() == null:
		print("FILM no lab")
		return
	var zoom := scr.lab_zoom()
	var lab := scr._lab
	Router.animate_in_harness = true
	var stills := ""
	var rest_n := 200
	var hover_n := 110
	for a in OS.get_cmdline_user_args():
		var s := a as String
		if s.begins_with("filmstills="):
			stills = s.substr(11)
		elif s.begins_with("restn="):
			rest_n = int(s.substr(6))
		elif s.begins_with("hovern="):
			hover_n = int(s.substr(7))
	_saver_run()
	print("FILM saver %s level %s points %d owned %s trail %d installed %d hull %s" % [scr._login.code(), lab._level, Science.hold_points(), str(Run.board_owned), Run.trail.size(), Run.installed.size(), Run.hull.name if Run.hull != null else "-"])
	var target := GameShell.input_target(tree)
	_film_move(target, Vector2(40, 520))
	var n0 := 0
	while scr._login.since_on() < 0.8 and n0 < 900:
		await tree.process_frame
		n0 += 1
	print("FILM mark rest %d" % Engine.get_frames_drawn())
	for i in rest_n:
		await tree.process_frame
		if i == rest_n * 2 / 3 and stills != "":
			await _film_still(tree, scr, "%s/%s_rest" % [stills, lab._level])
	var at := scr._glass_press.get_global_rect().get_center()
	_film_move(target, at)
	scr._glass_press.notification(Control.NOTIFICATION_MOUSE_ENTER)
	print("FILM mark hover %d" % Engine.get_frames_drawn())
	for i in hover_n:
		await tree.process_frame
		if i == hover_n * 3 / 4 and stills != "":
			await _film_still(tree, scr, "%s/%s_hover" % [stills, lab._level])
	print("FILM hover state %s" % scr._login.state)
	await _film_click(tree, target, at)
	print("FILM mark press %d state %s" % [Engine.get_frames_drawn(), scr._login.state])
	var n := 0
	var shot_mid := false
	while not (zoom.landed() and zoom.view.modulate.a >= 1.0) and n < 600:
		await tree.process_frame
		n += 1
		if not shot_mid and zoom._at >= ZoomLadder.UI_OUT_S + ZoomLadder.LAB_ZOOM_S + ZoomLadder.UI_IN_S * 0.45 and stills != "":
			shot_mid = true
			await _film_still(tree, scr, "%s/%s_landing" % [stills, lab._level])
	print("FILM mark landed %d" % Engine.get_frames_drawn())
	for i in 30:
		await tree.process_frame
	print("FILM mark end %d" % Engine.get_frames_drawn())


## SAVER STILLS: each of this lab's ten savers pinned in turn (`LabLogin.forced`),
## `restn` frames at rest (default 3 s) and a still, then the pointer on the
## glass for `hovern` frames and a still. Prints each saver's box test.
func _saver_stills(tree: SceneTree, dir: String) -> void:
	var scr := Router.current as StationScreen
	if scr == null or scr.lab_zoom() == null:
		print("FILM no lab")
		return
	var lab := scr._lab
	Router.animate_in_harness = true
	var rest_n := 180
	var hover_n := 50
	var codes: Array[String] = []
	for a in OS.get_cmdline_user_args():
		var s := a as String
		if s.begins_with("restn="):
			rest_n = int(s.substr(6))
		elif s.begins_with("hovern="):
			hover_n = int(s.substr(7))
		elif s.begins_with("savercodes="):
			for c in s.substr(11).split(","):
				codes.append(c.strip_edges().to_upper())
	_saver_run()
	if codes.is_empty():
		codes = scr._login.savers()
	print("FILM stills %s owner %s savers %s" % [lab._level, scr._login.owner_name(), ",".join(codes)])
	var target := GameShell.input_target(tree)
	_film_move(target, Vector2(40, 520))
	var n0 := 0
	while scr._login.since_on() < 0.8 and n0 < 900:
		await tree.process_frame
		n0 += 1
	for code in codes:
		LabLogin.forced = code
		for i in rest_n:
			await tree.process_frame
		await _film_still(tree, scr, "%s/%s_%s_rest" % [dir, lab._level, code])
		scr._glass_press.notification(Control.NOTIFICATION_MOUSE_ENTER)
		for i in hover_n:
			await tree.process_frame
		await _film_still(tree, scr, "%s/%s_%s_hover" % [dir, lab._level, code])
		scr._glass_press.notification(Control.NOTIFICATION_MOUSE_EXIT)
		for i in 12:
			await tree.process_frame
	LabLogin.forced = ""


## SAVER TURN: the lab's savers turning as they do in play, each up `turnhold`
## seconds (the game's `LabLogin.HOLD_S` is 40) for `turns` savers, the pointer
## off the glass. Prints the glass in the window's px and a mark at each turn.
func _saver_turn(tree: SceneTree) -> void:
	var scr := Router.current as StationScreen
	if scr == null or scr.lab_zoom() == null:
		print("FILM no lab")
		return
	var lab := scr._lab
	Router.animate_in_harness = true
	var turns := 10
	for a in OS.get_cmdline_user_args():
		var s := a as String
		if s.begins_with("turnhold="):
			LabLogin.hold_s = float(s.substr(9))
		elif s.begins_with("turns="):
			turns = int(s.substr(6))
	_saver_run()
	var target := GameShell.input_target(tree)
	_film_move(target, Vector2(40, 520))
	var k := float(tree.root.get_texture().get_size().x) / 960.0
	var g := lab.glass_rect().grow(16.0)
	var xf := lab.get_global_transform()
	var r := Rect2(xf * g.position * k, g.size * xf.get_scale().x * k)
	print("FILM turn %s owner %s hold %.2f order %s" % [lab._level, scr._login.owner_name(), LabLogin.hold_s, ",".join(scr._login.savers())])
	print("FILM glass %d %d %d %d" % [int(r.position.x), int(r.position.y), int(r.size.x), int(r.size.y)])
	print("FILM mark start %d" % Engine.get_frames_drawn())
	var last := ""
	var seen := 0
	var n := 0
	while n < 60 * 600:
		await tree.process_frame
		n += 1
		var c := scr._login.code()
		if c != last:
			last = c
			seen += 1
			print("FILM mark saver %s %d at %.2f" % [c, Engine.get_frames_drawn(), scr._login.turn_t])
			if seen > turns:
				break
	print("FILM mark end %d" % Engine.get_frames_drawn())


# ------------------------------------------------------------------ the ship for sale

## A pointer pushed into the game's view, as a hand moves it (`push_input`), and drawn: a window capture has no
## cursor, so the game's reticle is laid over the frame, shut over a thing that can be clicked as the game's is.
class SalePointer extends Control:
	var at := Vector2(480, 470)
	var tex: Array[Texture2D] = []

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		for i in 4:
			tex.append(load("res://art/cursors/reticle_%d.png" % i) as Texture2D)

	func _process(_d: float) -> void:
		queue_redraw()

	func _draw() -> void:
		var h := get_viewport().gui_get_hovered_control()
		var shut := h != null and h.mouse_default_cursor_shape == Control.CURSOR_POINTING_HAND
		var t: Texture2D = tex[3 if shut else 0]
		if t != null:
			draw_texture(t, (at - t.get_size() * 0.5).round())

	func move(tree: SceneTree, to: Vector2, frames: int) -> void:
		# (the pointer in the window, as a hand's is: pushed motion alone is not hover to a hidden window)
		GameShell.input_target(tree).notification(Node.NOTIFICATION_VP_MOUSE_ENTER)
		var from := at
		for i in maxi(1, frames):
			var u := float(i + 1) / float(maxi(1, frames))
			push(tree, from.lerp(to, u * u * (3.0 - 2.0 * u)).round(), -1)
			await tree.process_frame

	## A motion (`down` -1), or the left button down (1) or up (0), at `p`.
	func push(tree: SceneTree, p: Vector2, down: int) -> void:
		var vp := GameShell.input_target(tree)
		var e: InputEventMouse
		if down < 0:
			var mm := InputEventMouseMotion.new()
			mm.relative = p - at
			e = mm
		else:
			var mb := InputEventMouseButton.new()
			mb.button_index = MOUSE_BUTTON_LEFT
			mb.pressed = down == 1
			mb.button_mask = MOUSE_BUTTON_MASK_LEFT if down == 1 else 0
			e = mb
		e.position = p
		e.global_position = p
		at = p
		vp.push_input(e)

	func click(tree: SceneTree, p: Vector2) -> void:
		push(tree, p, 1)
		await tree.process_frame
		push(tree, p, 0)
		await tree.process_frame


static var _ptr: SalePointer = null


static func sale_pointer(tree: SceneTree) -> SalePointer:
	if _ptr == null or not is_instance_valid(_ptr):
		var layer := CanvasLayer.new()
		layer.layer = 127
		GameShell.input_target(tree).add_child(layer)
		_ptr = SalePointer.new()
		_ptr.size = Vector2(960, 540)
		layer.add_child(_ptr)
	return _ptr


## The ship for sale's hull, its middle, on the screen.
static func sale_hull_at(st: StationScreen) -> Vector2:
	var v := st._scene_ship
	return (v.get_global_transform() * v.ship_rect().get_center()).round()


## Click the ship for sale and wait for its panel; "" or why not.
static func sale_open(tree: SceneTree, st: StationScreen, glide: int = 1) -> String:
	if st == null or st._scene_ship == null or not is_instance_valid(st._scene_ship):
		return "no ship for sale on screen"
	var p := sale_pointer(tree)
	await p.move(tree, sale_hull_at(st), glide)
	await p.click(tree, sale_hull_at(st))
	for i in 120:
		if st._sale != null and is_instance_valid(st._sale) and st._sale.t >= 1.0:
			return ""
		await tree.process_frame
	return "the ship did not open"


## The ship clicked, its panel up, TAKE IT clicked: `yardbuy=take:S`. What happened, in words.
static func sale_take(tree: SceneTree, st: StationScreen) -> String:
	var why := await sale_open(tree, st)
	if why != "":
		return why
	var k := st._sale.key
	await sale_pointer(tree).move(tree, k.get_global_rect().get_center().round(), 1)
	k.notification(Control.NOTIFICATION_MOUSE_ENTER)
	await sale_pointer(tree).click(tree, k.get_global_rect().get_center().round())
	for i in 30:
		await tree.process_frame
	return "clicked the ship and TAKE IT (%s)" % ("the move open" if Router.dock != null else "no move")


## `yardsale=hover|open|short|film|mine` (with `deck=services`): the ship for sale pointed at; opened with TAKE IT
## pointed at; the same with the credits 119 short of the net; or all of it played for a film -- point, click,
## the push-in, TAKE IT pointed at, Esc and the camera back out. Why: docs/why/StationShot.md#yard-sale
func _yard_sale(tree: SceneTree) -> void:
	var mode := Harness.arg("yardsale")
	var st := Router.current as StationScreen
	if mode == "" or st == null:
		return
	if mode == "mine":
		# your own ship opened beside it, to set the two panels side by side
		var mv := st._mine_view
		var at := (mv.get_global_transform() * mv.ship_rect().get_center()).round()
		await sale_pointer(tree).move(tree, at, 1)
		await sale_pointer(tree).click(tree, at)
		for i in 120:
			if st._cutaway != null and st._cutaway.t >= 1.0:
				break
			await tree.process_frame
		await Harness.frames(tree, 12)
		print("  yardsale mine: cutaway %s" % (st._cutaway != null))
		return
	if st._scene_ship == null or st._scene == null:
		print("  yardsale: no ship for sale on screen")
		return
	if mode == "film":
		# (the push-in and the back-out eased as in play: a `...shot` run is otherwise calm, `Router.animating`)
		Router.animate_in_harness = true
		# the deck settled first: the drones home, the lamps through their power-on
		while st._scene.powered_for() < 6.0:
			await tree.process_frame
		print("  yardsale: film starts at frame %d (%.3f s)" % [Engine.get_process_frames(), Engine.get_process_frames() / 30.0])
	var p := sale_pointer(tree)
	if mode == "short":
		var n := Run.node_at()
		var net := maxi(0, Market.hull_price(n, st._yard_hull) - Market.hull_bid(n, Run.hull))
		Run.add_credits(net - 119 - Run.credits)
	await p.move(tree, sale_hull_at(st), 24 if mode == "film" else 1)
	await Harness.frames(tree, 18 if mode == "film" else 4)
	print("  yardsale: pointing at the hull, corners %s, cursor %s" % [st._sale_outline.visible,
		"hand" if st._scene_hit.mouse_default_cursor_shape == Control.CURSOR_POINTING_HAND else "arrow"])
	if mode == "hover":
		return
	await p.click(tree, sale_hull_at(st))
	for i in 120:
		if st._sale != null and st._sale.t >= 1.0:
			break
		await tree.process_frame
	if st._sale == null:
		print("  yardsale: the ship did not open")
		return
	await Harness.frames(tree, 12)
	await p.move(tree, st._sale.key.get_global_rect().get_center().round(), 24 if mode == "film" else 1)
	st._sale.key.notification(Control.NOTIFICATION_MOUSE_ENTER)
	await Harness.frames(tree, 30 if mode == "film" else 4)
	var d: Dictionary = st._sale.deal
	print("  yardsale %s: zoom %dx, panel %s, ask %d, trade %d, net %d, credits %d, TAKE IT %s, short '%s', foot '%s'" % [
		mode, st._sale.k, st._sale._hold_panel.get_global_rect(), int(d.ask), int(d.trade), int(d.price), Run.credits,
		"lit" if st._sale.key.on else "dark", st._sale._short.text, st._sale._foot.text])
	if mode != "film":
		return
	var esc := InputEventKey.new()
	esc.keycode = KEY_ESCAPE
	esc.pressed = true
	GameShell.input_target(tree).push_input(esc)
	while st._sale != null:
		await tree.process_frame
	await p.move(tree, Vector2(600, 470), 20)
	await Harness.frames(tree, 30)
	print("  yardsale: film ends at frame %d" % Engine.get_process_frames())


## The Exchange's sky as it hangs, when that deck is up: its world, and how many room pixels
## one of the world's own pixels covers (a passing ship's are one).
func _sky_note() -> void:
	var st := Router.current as StationScreen
	if st == null or st._exchange == null or not st._exchange.is_visible_in_tree():
		return
	var sky: SpaceBackdrop = st._exchange._sky
	if sky == null:
		print("  exchange sky: none")
		return
	var body := Vector2i.ZERO if sky._body == null else Vector2i(sky._body.get_size())
	print("  exchange sky: system %d, kind %s, world %s at %d room px a pixel (baked in %s), radius %d, room %s" % [
		st._exchange.sky_node.index if st._exchange.sky_node != null else -1,
		SpaceBackdrop.Kind.keys()[sky._kind], body, sky._body_k, sky.bake_in, int(sky._disc_r),
		st._exchange.get_global_rect()])
