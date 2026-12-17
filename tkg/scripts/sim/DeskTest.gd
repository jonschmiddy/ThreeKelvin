extends Harness

## The science desk's rules, headless: the page's timeline both ways, each sound once at its moment
## (and none on a jump), the quit sound's click where the screen goes dark, the bake, and DESK 1's
## power-on beats in the page's order. The look is `-- sheet=DeskRooms` against the page's frames.
## Why: docs/why/DeskScene.md#the-plan

const FPS := 60.0

var _tree: SceneTree


func run(tree: SceneTree) -> void:
	_tree = tree
	await tree.process_frame
	_timeline()
	_sounds()
	_quick()
	await _audio_node()
	_bake()
	_beats()
	_cards()
	_desk_two()
	_bunk()
	_nook()
	verdict("desktest")
	_tree.quit(1 if _fails > 0 else 0)


func _near(a: float, b: float, eps: float = 1e-6) -> bool:
	return absf(a - b) <= eps


func _timeline() -> void:
	var T := DeskTimeline
	_ok("act 1 ends at %.1f s real on scene %.1f" % [T.ZOOM_S, T.A], _near(T.forward(T.ZOOM_S), T.A) and _near(T.forward(0.0), 0.0))
	var pk := T.ZOOM_S + (T.KNEE - T.A) / T.SPEED
	_ok("the power-on runs %.2fx and idles at real speed from scene %.0f" % [T.SPEED, T.KNEE],
		_near(T.forward(pk), T.KNEE) and _near(T.forward(pk + 5.0), T.KNEE + 5.0) and _near(T.forward(4.9), T.A + 2.0 * T.SPEED))
	var up := true
	var prev := -1.0
	for k in 1800:
		var s := T.forward(k / FPS)
		up = up and s > prev
		prev = s
	_ok("forward only ever moves forward", up)
	var from := 11.8
	var ln := T.leave_length(from)
	var down := true
	prev = from + 1.0
	for k in int(ln * FPS) + 2:
		var s := T.leaving(k / FPS, from)
		down = down and s <= prev
		prev = s
	_ok("leaving from %.1f takes %.2f s and only runs back" % [from, ln], down and _near(T.leaving(ln, from), 0.0, 1e-4)
		and _near(T.leaving(0.0, from), from))
	_ok("leaving powers off %.1fx fast, then the zoom over %.1f s" % [T.OFF_SPEED, T.ZOOM_OUT_S],
		_near(T.leaving(1.0, from), from - T.OFF_SPEED) and _near(ln, (from - T.A) / T.OFF_SPEED + T.ZOOM_OUT_S))
	_ok("a leave inside act 1 only runs the zoom back", _near(T.leave_length(1.0), T.ZOOM_OUT_S / T.A))


## Every sound a run of frames fires: [name, value, ts].
func _play(from_real: float, to_real: float, leave_from: float = -1.0) -> Array:
	var out: Array = []
	var p := -1.0
	var off := false
	var k := 0
	while true:
		var e := k / FPS
		var ts := 0.0
		if leave_from >= 0.0:
			ts = DeskTimeline.leaving(e, leave_from)
		else:
			ts = DeskTimeline.forward(from_real + e)
		for ev: Array in DeskTimeline.sound_events(p, ts, leave_from >= 0.0, DeskOne.LAMP_AT, DeskOne.CRT_AT, off):
			out.append([ev[0], ev[1], ts, e])
			if ev[0] == &"power_off":
				off = true
		p = ts
		k += 1
		if (leave_from >= 0.0 and ts <= 0.0) or (leave_from < 0.0 and from_real + e > to_real):
			break
	return out


func _names(evs: Array) -> String:
	return " ".join(PackedStringArray(evs.map(func(e: Array) -> String: return String(e[0]))))


func _sounds() -> void:
	var fw := _play(0.0, 30.0)
	_ok("forward: the lamp, G, then the hum's warm-up, once each (%s)" % _names(fw), _names(fw) == "lamp poweron hum_warm")
	if fw.size() == 3:
		_ok("each on its moment (lamp %.3f, G %.3f, hum %.3f)" % [fw[0][2], fw[1][2], fw[2][2]],
			fw[0][2] >= DeskOne.LAMP_AT and fw[0][2] - DeskOne.LAMP_AT < 1.0 / FPS * DeskTimeline.SPEED + 1e-6
			and fw[1][2] >= DeskOne.CRT_AT and fw[2][2] >= DeskTimeline.hum_at(DeskOne.CRT_AT))
		var hum_real: float = fw[2][3] - fw[1][3]
		_ok("the hum starts %.2f s real after G (G's thunk decays at %.2f)" % [hum_real, DeskTimeline.HUM_AT], absf(hum_real - DeskTimeline.HUM_AT) < 2.0 / FPS)
	var late := _play(9.0, 30.0)
	_ok("entering a room past its moments fires nothing (%s)" % _names(late), late.is_empty())
	var jump := DeskTimeline.sound_events(3.0, 5.5, false, DeskOne.LAMP_AT, DeskOne.CRT_AT, false)
	_ok("a jump of the clock fires nothing", jump.is_empty())
	var lv := _play(0.0, 0.0, DeskOne.DONE_AT)
	_ok("leaving: the quit sound, then the lamp's click (%s)" % _names(lv), _names(lv) == "power_off lamp")
	if lv.size() == 2:
		# its click lands, OFF_CUT into the file, when the clock crosses the CRT's time
		var click_e: float = lv[0][3] + (DeskTimeline.OFF_CUT - float(lv[0][1]))
		var cross_e := (DeskOne.DONE_AT - DeskOne.CRT_AT) / DeskTimeline.OFF_SPEED
		_ok("the quit sound's click lands as the screen goes dark (%.3f s vs %.3f s)" % [click_e, cross_e], absf(click_e - cross_e) < 1.5 / FPS)
		_ok("from the power-on's end it starts at the top of the file (%.3f s in)" % float(lv[0][1]), float(lv[0][1]) < 1.0 / FPS)
	var short := _play(0.0, 0.0, 6.0)
	_ok("a leave close to the screen's time starts the quit sound part way in (%.2f s in)" % (float(short[0][1]) if not short.is_empty() else -1.0),
		not short.is_empty() and short[0][0] == &"power_off" and float(short[0][1]) > 0.5)
	var early := _play(0.0, 0.0, 4.0)
	_ok("a leave before the screen came on: the lamp's click alone (%s)" % _names(early), _names(early) == "lamp")


## TAKE's quick leave (Dec 16): from each room's done_at it races to its off_at in QUICK_S, then
## leaves at OFF_SPEED; the quit sound's click still lands as the clock crosses the CRT's time.
## Why: docs/why/DeskScene.md#take-leaves-at-once
func _quick() -> void:
	var T := DeskTimeline
	var lives: Array[DeskLife] = [DeskOne.new(DeskRoom.load_meta("desk_1")), DeskTwo.new(DeskRoom.load_meta("desk_2")),
		DeskBunk.new(DeskRoom.load_meta("bunk_1")), DeskNook.new(DeskRoom.load_meta("nook_1"))]
	for life in lives:
		var room := [life.get_script().get_global_name(), life.done_at, life.off_at, life.crt_at, life.lamp_at]
		var from: float = room[1]
		var at: float = room[2]
		var crt: float = room[3]
		var ln := T.taking_length(from, at)
		var down := true
		var prev := from + 1.0
		var p := from
		var off := false
		var evs: Array = []
		var k := 0
		while k <= int(ln * FPS) + 2:
			var e := k / FPS
			var s := T.taking(e, from, at)
			down = down and s <= prev
			prev = s
			for ev: Array in T.sound_events(p if k > 0 else -1.0, s, true, room[4], crt, off, T.taking_lead(e, from, at, crt)):
				evs.append([ev[0], ev[1], e])
				off = off or ev[0] == &"power_off"
			p = s
			k += 1
		_ok("%s: TAKE's leave races %.2f to %.2f in %.2f s, then runs back at %.1fx to LOCAL in %.2f s" % [room[0], from, at, T.QUICK_S, T.OFF_SPEED, ln],
			down and _near(T.taking(0.0, from, at), from) and _near(T.taking(T.QUICK_S, from, at), at, 1e-4)
			and _near(T.taking(T.QUICK_S + 0.5, from, at), at - 0.5 * T.OFF_SPEED, 1e-4) and _near(T.taking(ln, from, at), 0.0, 1e-4))
		var slope := (T.taking(T.QUICK_S, from, at) - T.taking(T.QUICK_S - 1e-4, from, at)) / 1e-4
		_ok("%s: the race slows into the collapse's own pace (%.2fx at its end)" % [room[0], -slope], absf(slope + T.OFF_SPEED) < 0.05)
		_ok("%s: the quit sound, then the lamp (%s)" % [room[0], _names(evs)], _names(evs) == "power_off lamp")
		if not evs.is_empty() and evs[0][0] == &"power_off":
			var click_e: float = evs[0][2] + T.OFF_CUT - float(evs[0][1])
			var cross_e := T.QUICK_S + (at - crt) / T.OFF_SPEED
			_ok("%s: its click lands as the screen goes dark (%.3f s vs %.3f s, %.2f s into the file)" % [room[0], click_e, cross_e, float(evs[0][1])],
				absf(click_e - cross_e) < 1.5 / FPS)
	_ok("a leave already near the collapse runs the page's leave", not T.quick(7.3, 7.1) and _near(T.taking(0.5, 7.3, 7.1), T.leaving(0.5, 7.3)))


## The glass of a leaving room holds still from done_at down to its off_at and starts to go under it.
func _goes_at(life: DeskLife, keys: Array[StringName], what: String) -> void:
	var at := func(ts: float) -> Array:
		var u := life.frame(ts, 60.0, true)
		return keys.map(func(k: StringName) -> Variant: return u[k])
	var top: Array = at.call(life.done_at)
	_ok("%s: leaving, the glass holds still down to %.2f and starts to go under it" % [what, life.off_at],
		at.call(life.off_at + 0.01) == top and at.call(life.off_at - 0.05) != top)


## The real player node, ticked frame by frame on a fixed step: the same sounds, in order.
func _audio_node() -> void:
	var a := DeskAudio.new()
	_tree.root.add_child(a)
	await _tree.process_frame
	Audio.taping = true
	Audio.tape.clear()
	var dt := 1.0 / FPS
	for k in int(14.0 * FPS):
		a.tick(DeskTimeline.forward(k * dt), dt, false)
	var from := DeskOne.DONE_AT
	for k in int(DeskTimeline.leave_length(from) * FPS) + 2:
		a.tick(DeskTimeline.leaving(k * dt, from), dt, true)
	var names := " ".join(PackedStringArray(a.fired.map(func(e: Array) -> String: return String(e[0]))))
	_ok("DeskAudio fires lamp, G, the hum, the quit sound and the lamp, once each (%s)" % names,
		names == "lamp poweron hum_warm power_off lamp")
	var taped := " ".join(PackedStringArray(Audio.tape.map(func(e: Array) -> String: return String(e[0]))))
	_ok("the clicks go through Audio: desk_lamp, desk_poweron, power_off, desk_lamp (%s)" % taped,
		taped == "desk_lamp desk_poweron power_off desk_lamp")
	Audio.taping = false
	a.stop()
	a.queue_free()


func _bake() -> void:
	var m := DeskRoom.load_meta("desk_1")
	_ok("DESK 1's bake is in the game (meta.json)", not m.is_empty())
	if m.is_empty():
		return
	_ok("its fourteen string bulbs, no pixel lit by more than four (%d, %d over)" % [int(m.smallCount), int(m.smallOver)],
		int(m.smallCount) == 14 and int(m.smallOver) == 0)
	_ok("the tube's fit scale is the page's (%.6f)" % float(m.tubeScale), float(m.tubeScale) > 1.0 and float(m.tubeScale) < 1.01)
	var role := DeskRoom.plane("desk_1", "role", DeskRoom.ART, Image.FORMAT_RF).get_image()
	var glass := 0
	for y in DeskRoom.ART.y:
		for x in DeskRoom.ART.x:
			if int(role.get_pixel(x, y).r + 0.5) == DeskRoom.ROLE_GLASS:
				glass += 1
	_ok("the glass is the page's 150 x 140 (%d px)" % glass, glass == 150 * 140)
	var a2c := DeskRoom.plane("desk_1", "a2c", DeskRoom.ART, Image.FORMAT_RGBAF).get_image()
	_ok("the art plane decodes at 384 x 216", a2c.get_size() == DeskRoom.ART and a2c.get_pixel(100, 100).r > 0.0)


## DESK 1's beats in the page's order: the lamp strikes, the strings come on in turn, the CRT's
## dot, line, raster, boot text, title and picture; leaving squeezes it back down to a dot.
func _beats() -> void:
	var life := DeskOne.new(DeskRoom.load_meta("desk_1"))
	var lit_at := -1.0
	var phases: Array[int] = []
	var strings_on: Array[int] = []
	for k in int(12.0 * 20.0):
		var ts := DeskTimeline.A + k / 20.0
		var u := life.frame(ts, DeskTimeline.forward(0.0) + ts, false)
		if lit_at < 0.0 and (u[&"w_big"] as Vector3).x > 0.0:
			lit_at = ts
		var ph: int = u[&"g_phase"]
		if phases.is_empty() or phases[phases.size() - 1] != ph:
			phases.append(ph)
		var n := 0
		for v: float in u[&"str_v"]:
			n += 1 if v > 0.0 else 0
		strings_on.append(n)
	_ok("the lamp strikes at the click (scene %.2f)" % lit_at, lit_at >= DeskOne.LAMP_AT - 0.05 and lit_at < DeskOne.LAMP_AT + 0.1)
	_ok("the CRT runs dot, line, raster, boot, title, picture (%s)" % str(phases), phases == ([0, 1, 2, 3, 4, 7, 5] as Array[int]))
	var climbs := true
	var dips := 0
	for k in range(1, strings_on.size()):
		if strings_on[k] < strings_on[k - 1]:
			dips += 1
	climbs = strings_on[strings_on.size() - 1] == 14 and dips <= 2
	_ok("the strings come on in turn, all fourteen (one catches on its second try; %d dips)" % dips, climbs)
	var off: Array[int] = []
	for k in 60:
		var ts := DeskOne.DONE_AT - k * 0.15
		var ph: int = life.frame(ts, 40.0 + k * 0.07, true)[&"g_phase"]
		if off.is_empty() or off[off.size() - 1] != ph:
			off.append(ph)
	_ok("leaving: picture, squeeze, line, dot, dark (%s)" % str(off), off == ([5, 6, 2, 1, 0] as Array[int]))
	_goes_at(life, [&"g_phase", &"g_p"] as Array[StringName], "DESK 1")
	# leaving, the lamp holds full until its click, then an afterglow of AFTER scene seconds
	life.frame(DeskOne.DONE_AT, 30.0, false)
	var held := true
	var out_at := -1.0
	for k in 200:
		var ts := DeskOne.DONE_AT - k * 0.05
		var w: float = (life.frame(ts, 50.0 + k * 0.02, true)[&"w_big"] as Vector3).x
		if ts >= DeskOne.LAMP_AT and w < 1.29:
			held = false
		if out_at < 0.0 and w <= 0.0:
			out_at = ts
	_ok("leaving, the lamp burns full down to its click", held)
	_ok("then goes out within its afterglow (dark at scene %.2f, the click at %.2f)" % [out_at, DeskOne.LAMP_AT],
		out_at < DeskOne.LAMP_AT and out_at >= DeskOne.LAMP_AT - DeskOne.AFTER - 0.05)


## The game's card and outcome, the held card, and which room a hull gets.
func _cards() -> void:
	var page := DeskCard.title("")
	var named := DeskCard.title("THE FIRST LOOK")
	var blink := 0
	for y in DeskCard.H:
		for x in DeskCard.W:
			blink += 1 if page.get_pixel(x, y).a > 0.5 else 0
	_ok("the page's card has its blinking prompt (%d px)" % blink, blink > 40)
	_ok("a site's card names it (the picture differs from the page's)", named.get_pixel(75, 64) != page.get_pixel(75, 64) or named.get_data() != page.get_data())
	var lines := DeskCard.wrap_words("Your probe sends from the plain an hour before hers lands.", 35)
	_ok("an outcome wraps to the glass, 35 to a line (%d lines)" % lines.size(), lines.size() == 2 and lines.all(func(l: String) -> bool: return l.length() <= 35))
	var life := DeskOne.new(DeskRoom.load_meta("desk_1"))
	life.hold_title()
	var held: int = life.frame(DeskTimeline.A + 30.0, 40.0, false)[&"g_phase"]
	_ok("held, the card stays up long past the page's 2.5 s (phase %d)" % held, held == 7)
	life.release(30.0)
	var wiping: Vector3 = life.frame(DeskTimeline.A + 30.2, 40.2, false)[&"g_title"]
	var after: int = life.frame(DeskTimeline.A + 31.0, 41.0, false)[&"g_phase"]
	_ok("the tap wipes it into the picture (wipe %.2f, then phase %d)" % [wiping.z, after], wiping.x > 0.5 and wiping.z > 0.0 and after == 5)
	var h := HullData.new()
	h.manufacturer = &"graevor"
	h.weight = HullData.Weight.MEDIUM
	var rooms := [DeskScene.room_for(h)]
	h.weight = HullData.Weight.HEAVY
	rooms.append(DeskScene.room_for(h))
	h.weight = HullData.Weight.LIGHT
	rooms.append(DeskScene.room_for(h))
	h.manufacturer = &""
	rooms.append(DeskScene.room_for(h))
	_ok("a medium hull gets DESK 1, a heavy one DESK 2, a light one the BUNK, a salvage frame the NOOK (%s)" % str(rooms),
		rooms == ["desk_1", "desk_2", "bunk_1", "nook_1"])
	_ok("the desk is for readings only", not DeskScene.wants({label = "Sell your place"}))


## DESK 2 (`DeskTwo`): its bake, the lamp at its click, the strings all on, the CRT's states in the
## page's order both ways, the held card, and its times for the sound and the tap.
func _desk_two() -> void:
	var m := DeskRoom.load_meta("desk_2")
	_ok("DESK 2's bake: 33 string bulbs, eight a pixel at most", not m.is_empty() and int(m.smallCount) == 33 and int(m.smallOver) == 0)
	var life := DeskTwo.new(m)
	life.set_card(DeskCard.title(""))
	life.set_screen(DeskRoom.SCREEN.get_image())
	_ok("its sound and card times are the page's (lamp %.2f, CRT %.2f, card at u %.2f)" % [life.lamp_at, life.crt_at, life.title_u],
		_near(life.lamp_at, 3.45) and _near(life.crt_at, 5.6) and _near(life.title_u, 6.9) and _near(life.done_at, 12.8))
	var lit_at := -1.0
	var phases: Array[int] = []
	var on := 0
	for k in int(12.0 * 20.0):
		var ts := DeskTimeline.A + k / 20.0
		var u := life.frame(ts, DeskTimeline.forward(0.0) + ts, false)
		if lit_at < 0.0 and (u[&"w_big"] as Vector3).x > 0.0:
			lit_at = ts
		var ph: int = u[&"g_st"]
		if phases.is_empty() or phases[phases.size() - 1] != ph:
			phases.append(ph)
		on = 0
		for v: float in u[&"str_v"]:
			on += 1 if v > 0.0 else 0
	var S := DeskTwo.St
	_ok("DESK 2's lamp strikes at its click (scene %.2f)" % lit_at, lit_at >= life.lamp_at - 0.05 and lit_at < life.lamp_at + 0.1)
	_ok("its CRT runs dot, line, raster, boot, card, picture (%s)" % str(phases), phases == ([S.OFF, S.DOT, S.LINE, S.OPEN, S.BOOT, S.TITLE, S.PIC] as Array[int]))
	_ok("all 33 strings come on (%d)" % on, on == 33)
	var off: Array[int] = []
	for k in 60:
		var ph: int = life.frame(life.done_at - k * 0.15, 40.0 + k * 0.07, true)[&"g_st"]
		if off.is_empty() or off[off.size() - 1] != ph:
			off.append(ph)
	_ok("leaving: picture, squeeze, line, dot, dark (%s)" % str(off), off == ([S.PIC, S.SHRINK, S.LINE, S.DOT, S.OFF] as Array[int]))
	_goes_at(life, [&"g_st", &"g_k", &"g_bright", &"g_boost", &"g_n"] as Array[StringName], "DESK 2")
	var held := DeskTwo.new(m)
	held.set_card(DeskCard.title(""))
	held.set_screen(DeskRoom.SCREEN.get_image())
	held.hold_title()
	var st: int = held.frame(DeskTimeline.A + 30.0, 40.0, false)[&"g_st"]
	held.release(30.0)
	var wipe: Vector3 = held.frame(DeskTimeline.A + 30.2, 40.2, false)[&"g_title"]
	_ok("held, its card waits for the tap, then wipes (state %d, wipe row %.0f)" % [st, wipe.z], st == S.TITLE and wipe.x > 0.5 and wipe.z > -99.0)


## The BUNK (`DeskBunk`): its bake, its hash (the page's integer mix in doubles), the lamp at its
## click, the CRT's phases in the page's order both ways, all 25 strings on, and the held card.
func _bunk() -> void:
	var m := DeskRoom.load_meta("bunk_1")
	_ok("the BUNK's bake: 25 string bulbs, 5 LEDs and the readout", not m.is_empty() and int(m.smallCount) == 31 and int(m.smallOver) == 0)
	var b0: Dictionary = (m.bulbs as Array)[0]
	_ok("its hash is the page's (bulb 0's phase %.6f vs %.6f)" % [DeskBunk.bh(3.0) * 6.283, float(b0.ph)], _near(DeskBunk.bh(3.0) * 6.283, float(b0.ph), 1e-9))
	var life := DeskBunk.new(m)
	life.set_card(DeskCard.title(""))
	life.set_screen(DeskRoom.SCREEN.get_image())
	_ok("its sound and card times are the page's (lamp %.2f, CRT %.2f, card at u %.3f)" % [life.lamp_at, life.crt_at, life.title_u],
		_near(life.lamp_at, 3.55) and _near(life.crt_at, 5.95) and _near(life.title_u, 6.075) and _near(life.done_at, 12.1))
	var lit_at := -1.0
	var phases: Array[int] = []
	var on := 0
	for k in int(12.0 * 20.0):
		var ts := DeskTimeline.A + k / 20.0
		var u := life.frame(ts, DeskTimeline.forward(0.0) + ts, false)
		if lit_at < 0.0 and (u[&"w_big"] as Vector3).x > 0.0:
			lit_at = ts
		var ph: int = u[&"g_ph"]
		if phases.is_empty() or phases[phases.size() - 1] != ph:
			phases.append(ph)
		on = 0
		for v: float in u[&"str_v"]:
			on += 1 if v > 0.0 else 0
	var P := DeskBunk.Ph
	_ok("the BUNK's lamp strikes at its click (scene %.2f)" % lit_at, lit_at >= life.lamp_at - 0.05 and lit_at < life.lamp_at + 0.1)
	_ok("its CRT runs dot, line, raster, boot, card, picture (%s)" % str(phases), phases == ([P.OFF, P.DOT, P.LINE, P.OPEN, P.BOOT, P.TITLE, P.PIC] as Array[int]))
	_ok("all 25 strings come on (%d)" % on, on == 25)
	var off: Array[int] = []
	for k in 60:
		var ph: int = life.frame(life.done_at - k * 0.15, 40.0 + k * 0.07, true)[&"g_ph"]
		if off.is_empty() or off[off.size() - 1] != ph:
			off.append(ph)
	_ok("leaving: picture, collapse, line, dot, dark (%s)" % str(off), off == ([P.PIC, P.COLLAPSE, P.LINE, P.DOT, P.OFF] as Array[int]))
	_goes_at(life, [&"g_ph", &"g_k", &"g_n"] as Array[StringName], "BUNK")
	var held := DeskBunk.new(m)
	held.set_card(DeskCard.title(""))
	held.set_screen(DeskRoom.SCREEN.get_image())
	held.hold_title()
	var ph1: int = held.frame(DeskTimeline.A + 30.0, 40.0, false)[&"g_ph"]
	held.release(30.0)
	var wipe: Vector3 = held.frame(DeskTimeline.A + 30.2, 40.2, false)[&"g_title"]
	_ok("held, its card waits for the tap, then wipes (phase %d, wipe row %.0f)" % [ph1, wipe.z], ph1 == P.TITLE and wipe.x > 0.5 and wipe.z > -99.0)


## The NOOK (`DeskNook`): its bake, its hash (murmur's finaliser, as the page's `hh`), the rack bulb
## at its click, the CRT's drawings in the page's order both ways, all 16 strings on, the held card.
func _nook() -> void:
	var m := DeskRoom.load_meta("nook_1")
	_ok("the NOOK's bake: 16 string bulbs and 12 LEDs", not m.is_empty() and int(m.smallCount) == 28 and int(m.smallOver) == 0)
	var s0: Dictionary = (m.strings as Array)[0]
	_ok("its hash is the page's (string 0's period %.6f vs %.6f)" % [2.4 + DeskNook.hh(2.0) * 3.6, float(s0.p)], _near(2.4 + DeskNook.hh(2.0) * 3.6, float(s0.p), 1e-9))
	var life := DeskNook.new(m)
	life.set_card(DeskCard.title(""))
	life.set_screen(DeskRoom.SCREEN.get_image())
	_ok("its sound and card times are the page's (lamp %.2f, CRT %.2f, card at u %.2f)" % [life.lamp_at, life.crt_at, life.title_u],
		_near(life.lamp_at, 4.3) and _near(life.crt_at, 4.9) and _near(life.title_u, 5.85) and _near(life.done_at, 12.3))
	var lit_at := -1.0
	var phases: Array[int] = []
	var on := 0
	for k in int(12.0 * 20.0):
		var ts := DeskTimeline.A + k / 20.0
		var u := life.frame(ts, DeskTimeline.forward(0.0) + ts, false)
		if lit_at < 0.0 and (u[&"w_big"] as Vector3).x > 0.0:
			lit_at = ts
		var ph: int = u[&"g_ph"]
		if phases.is_empty() or phases[phases.size() - 1] != ph:
			phases.append(ph)
		on = 0
		for v: float in u[&"str_v"]:
			on += 1 if v > 0.0 else 0
	var P := DeskNook.Ph
	_ok("the NOOK's rack bulb strikes at its click (scene %.2f)" % lit_at, lit_at >= life.lamp_at - 0.05 and lit_at < life.lamp_at + 0.1)
	_ok("its CRT runs dark, dot, line, raster, boot, card, picture (%s)" % str(phases), phases == ([P.FILL, P.DOT, P.LINE, P.OPEN, P.BOOT, P.TITLE, P.PIC] as Array[int]))
	_ok("all 16 strings come on (%d)" % on, on == 16)
	var off: Array[int] = []
	for k in 60:
		var ph: int = life.frame(life.done_at - k * 0.15, 40.0 + k * 0.07, true)[&"g_ph"]
		if off.is_empty() or off[off.size() - 1] != ph:
			off.append(ph)
	_ok("leaving: picture (squeezing), line, dot, dark (%s)" % str(off), off == ([P.PIC, P.LINE, P.DOT, P.FILL] as Array[int]))
	_goes_at(life, [&"g_ph", &"g_pic"] as Array[StringName], "NOOK")
	var held := DeskNook.new(m)
	held.set_card(DeskCard.title(""))
	held.set_screen(DeskRoom.SCREEN.get_image())
	held.hold_title()
	var ph1: int = held.frame(DeskTimeline.A + 30.0, 40.0, false)[&"g_ph"]
	held.release(30.0)
	var wipe: Vector3 = held.frame(DeskTimeline.A + 30.2, 40.2, false)[&"g_title"]
	_ok("held, its card waits for the tap, then wipes (drawing %d, wipe row %.0f)" % [ph1, wipe.z], ph1 == P.TITLE and wipe.x > 0.5 and wipe.z > -99.0)
