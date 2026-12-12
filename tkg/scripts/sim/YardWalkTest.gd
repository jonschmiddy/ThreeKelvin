extends Node

## Every walker in the three ship-select rooms as it is drawn (`ShipRoom.walk_trace`), sixty frames a second:
## how often each moves, by how much, and the frames it stalls or jumps (Jon, Dec 10: "Probate is HELLA smooth,
## while Solari and Korvan is kinda jittery"). `-- sheet=YardWalkTest [secs=30] [rooms=korvan,thalpyr,probate]
## [out=<csv>] [report]` headless, `--fixed-fps 60`. Why: docs/why/ShipRoom.md#walkers-glide

const ROOMS := "korvan,thalpyr,probate"
## A walker that has not moved for this many frames (half a second) has stopped.
const STOP := 30

var h := Harness.new()
var _csv := PackedStringArray(["room,frame,track,look,feet,x"])


## One walker followed frame by frame: its left column on each frame it was drawn.
class Track:
	var id := 0
	var look := ""
	var feet := 0
	var f0 := 0
	var xs := PackedInt32Array()
	var open := true

	func last_x() -> int:
		return xs[xs.size() - 1]


## A track's motion while it walks: frames walking, pixels walked, moves, the biggest move, jumps, stalls.
class Motion:
	var frames := 0
	var px := 0
	var moves := 0
	var most := 0
	var jumps := 0
	var stalls := 0

	func add(o: Motion) -> void:
		frames += o.frames
		px += o.px
		moves += o.moves
		most = maxi(most, o.most)
		jumps += o.jumps
		stalls += o.stalls


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	var tree := get_tree()
	await Harness.frames(tree, 2)
	var dev_was := DevMode.enabled
	# every banner open where the binary allows it, so each room stands its own hulls (its crew works round them)
	DevMode.enabled = DevMode.available
	Router.new_run(4242)
	await Harness.frames(tree, 4)
	var cs := Router.current as ChassisSelect
	if not h._ok("NEW RUN opens the hull pick on the hall", cs != null and cs._yard.ready_hall):
		DevMode.enabled = dev_was
		h.verdict("yardwalktest")
		tree.quit(h.code())
		return
	var secs := float(Harness.arg("secs", "30"))
	for rid in Harness.arg("rooms", ROOMS).split(",", false):
		var tracks := await _trace(cs, StringName(rid), int(secs * 60.0))
		var all := Motion.new()
		for t in tracks:
			var m := motion(t.xs)
			if m.moves < 3:
				continue
			all.add(m)
			if OS.get_cmdline_user_args().has("report"):
				print("    %s %-12s feet %3d from frame %4d: %5.1f s walking, %5.1f px/s, %4.1f moves/s, most %d px, %d jumps, %d stalled frames" % [
					rid, t.look, t.feet, t.f0, m.frames / 60.0, m.px * 60.0 / maxf(1.0, m.frames),
					m.moves * 60.0 / maxf(1.0, m.frames), m.most, m.jumps, m.stalls])
		var ws := all.frames / 60.0
		print("  yardwalk %-8s %6.1f walker-seconds, %5.1f moves/s, %4.2f px a move, most %d px | %4d jumps (%.2f/s), %5d stalled frames (%.2f/s)" % [
			rid, ws, all.moves / maxf(0.01, ws), float(all.px) / maxf(1.0, all.moves), all.most, all.jumps,
			all.jumps / maxf(0.01, ws), all.stalls, all.stalls / maxf(0.01, ws)])
		h._ok("%s: someone walks (%.1f walker-seconds)" % [rid, ws], ws > 5.0)
		h._ok("%s: no walker moves more than a pixel a frame (%d jumps)" % [rid, all.jumps], all.jumps == 0)
		h._ok("%s: no walker stalls past its pace (%d stalled frames)" % [rid, all.stalls], all.stalls == 0)
	var outp := Harness.arg("out")
	if outp != "":
		var f := FileAccess.open(outp, FileAccess.WRITE)
		if f != null:
			f.store_string("\n".join(_csv) + "\n")
			print("wrote ", outp)
	DevMode.enabled = dev_was
	h.verdict("yardwalktest")
	tree.quit(h.code())


## The first banner showing room `rid` clicked, its hulls on their stands, then `n` frames as the hall ticks
## it (1/60 s each under `--fixed-fps 60`): every walker it draws followed by its look, feet and x.
func _trace(cs: ChassisSelect, rid: StringName, n: int) -> Array[Track]:
	var tracks: Array[Track] = []
	for k in DB.STARTABLE.size():
		if ShipRoom.id_for(DB.STARTABLE[k], Unlocks.flyable(DB.STARTABLE[k])) == rid:
			cs._select(k)
			break
	await Harness.frames(get_tree(), 2)
	if not h._ok("the hall shows %s's room" % rid, cs._yard.room != null and cs._yard.room.id == rid):
		return tracks
	var drawn: Array[Array] = []
	ShipRoom.tracing = true
	for f in n:
		ShipRoom.walk_trace.clear()
		await get_tree().process_frame
		# (a room that drew nothing new this frame shows what it drew last)
		if not ShipRoom.walk_trace.is_empty():
			drawn = ShipRoom.walk_trace.duplicate()
		_link(tracks, drawn, f)
		for t in tracks:
			if t.open and t.f0 + t.xs.size() - 1 == f:
				_csv.append("%s,%d,%d,%s,%d,%d" % [rid, f, t.id, t.look, t.feet, t.last_x()])
	ShipRoom.tracing = false
	ShipRoom.walk_trace.clear()
	return tracks


## This frame's drawn walkers onto the open tracks: the same look on the same feet row within 8 px, the nearest
## pairs first (so one walking in beside another never takes his track); a track no walker continues is closed, a
## walker no track takes opens one.
static func _link(tracks: Array[Track], drawn: Array[Array], f: int) -> void:
	var pairs: Array[Vector3i] = []
	for i in drawn.size():
		var d: Array = drawn[i]
		for j in tracks.size():
			var t := tracks[j]
			if t.open and t.look == String(d[0]) and absi(t.feet - int(d[2])) <= 2 and absi(t.last_x() - int(d[1])) <= 8:
				pairs.append(Vector3i(absi(t.last_x() - int(d[1])), i, j))
	pairs.sort()
	var took: Dictionary[int, bool] = {}
	var got: Dictionary[int, int] = {}
	for p in pairs:
		if not took.has(p.z) and not got.has(p.y):
			took[p.z] = true
			got[p.y] = p.z
	for t in tracks:
		if t.open and not took.has(t.id):
			t.open = false
	for i in drawn.size():
		var d: Array = drawn[i]
		var t: Track
		if got.has(i):
			t = tracks[got[i]]
		else:
			t = Track.new()
			t.id = tracks.size()
			t.look = String(d[0])
			t.feet = int(d[2])
			t.f0 = f
			tracks.append(t)
		t.xs.append(int(d[1]))


## A walker's x frame by frame, read for how it moves. A move that comes within STOP frames of the one before is
## walking (one after a longer stand starts a walk, and a pose's own shift is not counted). A move of k px after a
## gap of g frames is a jump when k > 1 and g >= k (it could have gone a pixel at a time); each frame between them
## on which steady motion from the one to the other would already have moved it a pixel is a stall.
static func motion(xs: PackedInt32Array) -> Motion:
	var out := Motion.new()
	var last := -1
	for i in range(1, xs.size()):
		if xs[i] == xs[i - 1]:
			continue
		var gap := i - last
		var k := absi(xs[i] - xs[i - 1])
		var walking := last >= 0 and gap <= STOP
		last = i
		if not walking:
			continue
		out.frames += gap
		out.px += k
		out.moves += 1
		out.most = maxi(out.most, k)
		if k > 1 and gap >= k:
			out.jumps += 1
		out.stalls += maxi(0, gap - ceili(float(gap) / float(k)))
	return out
