class_name RoomLight
extends RefCounted
## M124 (owner 2026-12-12, the "Living light" mockup: "light is current"): THE BOOT SECTOR's room is
## lit by its own machine, never by lamps put there for the mood. The floor sits one step under its
## old flat blue (room_light.gdshader); what lights it is the room's: the door buses, the key traces,
## the racks, the door locks, the player, the shots and the bits. A room still to fight is asleep
## when it is shown, then wakes (power floods the buses from the doors inward); each kill sends a
## pulse along the nearest bus to its door; a clear sends power out to every door, then the room
## idles with slow pulses. RoomView draws it (the lit buses, the pulses, the halos) and feeds the
## floor shader the lights gathered here.
## M124.1: THE BOARD (biome "") too: its buses carry gold power, its wall lamps and monitors light
## the floor, and its boss's tell is a brownout: the room dims and the buses drain toward the boss
## through the tell, then the release flashes (not under reduce_flashing) and the power comes back.
## M124.2: THE HEAP: no buses; its light is its memory. The floor's allocated blocks (KitHeap.cells)
## blink on and off as they are allocated and freed (quick in a fight, slow once clear), each lit one
## brightening its block and showing a cyan LED in its corner; a kill frees the block under it (a
## flash, then dark a while); the clear defrags the room (a sweep lights every block from the
## middle out, then it settles); a boss's tell frees blocks as it drains.
## M124.3: THE KERNEL: its light runs in the privilege rings round the room's middle. In a fight a
## ripple of power runs out from Ring 0 to the outer ring, over and over; a kill flashes the ring it
## fell on; the clear powers all three, a slow ripple on top; a boss's tell drains them.
## M124.4: RASTER: its light is the screen's refresh. A beam sweeps the floor top to bottom (quick
## in a fight, slow once clear), a phosphor trail behind it; the stuck subpixel triads flare as it
## passes and fade; the hot patches glow orange; a kill redraws its row (a flash line); a boss's
## tell holds the beam (VSYNC: it waits for the sync) as the room browns out.
## M124.5: NETWORK: its light is traffic. Packets run along the cable trays (many and quick in a
## fight, a few once clear), the trays themselves glow faintly; a kill bursts packets out along the
## trays nearest it; a boss's tell floods every packet toward it (DDOS) as the room browns out.
## M124.6: SOURCE: its light is the code running. An execution pointer steps down the file a line
## at a time (now and then looping back up), lighting the line it is on, a fading trace behind it;
## the editor's current-line band follows the player; a kill sets a breakpoint on its line (a red
## gutter dot, the line flashed); the clear compiles the file (a sweep lights every line); a boss's
## tell halts execution as the room browns out.
## M136: the CLOCK module's beat: a ClockFx in the `card_clock` group gives its pulse (light_beat, 0..1;
## a slow shallow breath under reduce_flashing) and the floor's ambient rises by BEAT_AMB times it, in
## every stage, in a fight only.
## Presentation only: it reads the room, the doors and the bodies on the floor and changes none of
## them. No RNG (the idle pulses take the buses in turn), no Tuning, no rules.

## The stages lit so far: THE BOOT SECTOR, THE BOARD.
const BIOMES: Array[String] = ["boot", "", "heap", "kernel", "raster", "network", "source"]

const WAKE_DELAY := 0.15   ## s after a fight room is shown before its power comes up
const WAKE_S := 0.9        ## s the power takes to flood its buses
const AMB_ASLEEP := 0.16   ## the floor's light with no power (in the shader's 0..1 scale, 0.6 = the old floor)
const AMB_FIGHT := 0.40
const AMB_CLEAR := 0.48
const CLEAR_S := 1.5       ## s the cleared room takes to settle to AMB_CLEAR
const MAX_POINTS := 64     ## room_light.gdshader's arrays
const MAX_SEGS := 24
const SEG_I := 0.17        ## a powered trace's light, at its line
const SEG_R := 12.0
const KILL_V := 170.0      ## art px/s a kill's pulse runs to its door
const CLEAR_V := 190.0
const IDLE_V := 110.0
const IDLE_EVERY := 1.1
const IDLE_AFTER := 1.6
const MUZZLE_S := 0.07
const FLASH_S := 0.25      ## a door lit by a pulse that reached it
const BROWNOUT := 0.34     ## M124.1: how far a boss's full tell takes the ambient down
const RELEASE_S := 0.15    ## M124.1: the flash as the tell lets go (none under reduce_flashing)
const DRAIN_EVERY := 0.11  ## M124.1: s between the pulses running to the boss as it drains
const TELL_RAMP_S := 0.7   ## M124.2: a boss without tell_progress: its brownout deepens this fast while it shows tells
const MAX_RECTS := 48      ## M124.2: room_light.gdshader's lit-block array
const CELL_I := 0.14       ## a lit block's light
const CELL_FIGHT := 35     ## % of the blocks allocated at a time in a fight...
const CELL_FIGHT_S := 0.55 ## ...changing this often
const CELL_CLEAR := 40     ## ...and once the room is clear
const CELL_CLEAR_S := 1.8
const FREE_S := 1.6        ## a block freed by a kill stays dark this long...
const FREE_FLASH := 0.3    ## ...after flashing this long
const SWEEP_S := 1.0       ## the clear's defrag sweep, from the middle out
const RING_I := 0.22       ## M124.3: a fully lit ring's light, at its line
const RIPPLE_S := 1.4      ## a fight's ripple, Ring 0 out to the last ring
const RIPPLE_CLEAR_S := 3.0
const RING_FLASH_S := 0.35 ## a kill's ring flash
const BEAM_S := 1.6        ## M124.4: the refresh beam's sweep, top to bottom, in a fight...
const BEAM_CLEAR_S := 3.2  ## ...and once clear
const BEAM_I := 0.2        ## its light
const PHOSPHOR_S := 1.1    ## a triad's flare fades over this
const LINE_S := 0.35       ## a kill's redrawn row
const PACKET_EVERY := 0.16 ## M124.5: s between packets in a fight...
const PACKET_CLEAR := 0.55 ## ...and once clear
const PACKET_V := 150.0    ## art px/s (a boss's flood: twice that)
const MAX_PACKETS := 28
const STEP_S := 0.1        ## M124.6: s per executed line in a fight...
const STEP_CLEAR_S := 0.28 ## ...and once clear
const TRACE := [1.0, 0.55, 0.3, 0.12]   ## the line run now, then the ones before it
const LINE_I := 0.2        ## a run line's light
const BREAK_FLASH_S := 0.4
const MAX_BREAKS := 12
const COMPILE_S := 1.0     ## the clear's compile sweep, top to bottom
const BEAT_AMB := 0.1      ## M136: the ambient a full CLOCK tick adds (AMB_FIGHT is 0.40)

## The buses: {"side", "px" (pixels of its first line, from the door inward), "chain" (its
## corners, Vector2)}.
var buses: Array = []
## The start room's key traces lit now: [chain (Vector2 corners)].
var keys: Array = []
## Pulses on the buses: {"bus", "pos" (a pixel index, float), "v" (px/s, signed), "s" (strength)}.
var pulses: Array = []
var wake := false          ## the room was still to fight when it was shown
var awake_t := 0.0         ## s since it was shown
var clear_t := -1.0        ## s since it was cleared here (-1: not cleared while shown)
var door_flash := {}       ## side -> s left
var _was_cleared := false
var _idle_left := 0.0
var _idle_k := 0
var _muzzles: Array = []   ## [[art px, s left]]
var ramp: Array[Color] = []   ## the powered buses' [glow, body, core] (cyan in boot, gold on the board)
var boss_k := 0.0          ## M124.1: 0..1 through the boss's tell under way (0: none)
## M117: the tutorial's lesson, 0..1: the room is powered as far as its lesson is done (the buses
## flood from the doors, the floor comes up from asleep to clear). -1: not a lesson room.
var lesson := -1.0
var _boss_at := Vector2.ZERO
var _release := 0.0        ## s left of the release flash
var _drain_left := 0.0
var biome := ""
var cells: Array[Rect2i] = []   ## M124.2: THE HEAP's blocks (art px)
## M124.2: each block now: 0 free, 1 allocated, 2 flashing (just freed by a kill).
var cell_state := PackedByteArray()
var _freed := {}           ## block index -> s left dark
var _t := 0.0              ## the blink clock (s since shown)
var rects := PackedVector4Array()
var rings: Array[Vector4] = []   ## M124.3: THE KERNEL's rings (mid x, mid y, rx, ry), Ring 0 first
var ring_dots: Array[PackedVector2Array] = []
var triads: Array[Vector2] = []    ## M124.4: RASTER's subpixel triads (art px, their middle)
var triad_k := PackedFloat32Array()
var hots: Array[Vector2] = []      ## its hot patches (art px, their middle)
var beam_y := 0.0                  ## the refresh beam (art px y; on the floor or past it)
var _lines: Array = []             ## [[art px y, s left]]
var trays: Array = []              ## M124.5: NETWORK's trays: [horizontal?, the line's x or y, from, to] (art px)
var packets: Array = []            ## {tray, pos (art px along it), v (signed), s}
var _packet_left := 0.0
var _packet_n := 0
var _block_px: Array[Rect2] = []   ## the room's interior blocks, art px (packets run under them)
var code: Array[Dictionary] = []   ## M124.6: SOURCE's code lines with words (KitSource.lines)
var exec_trace: Array[int] = []    ## the lines run, the latest first (indexes into code)
var line_k := PackedFloat32Array() ## each code line's light now
var breaks: Array[int] = []        ## the lines a kill set a breakpoint on
var _break_flash := {}             ## line -> s left
var _step_left := 0.0
var _step_n := 0
var ring_k := PackedFloat32Array()   ## each ring's light now, 0..1+
var _ring_flash := PackedFloat32Array()
var rect_i := PackedFloat32Array()
var beat := 0.0            ## M136: the CLOCK module's pulse now (0..1; 0 without one)

## What tick() gathered, for the shader and RoomView: lights as Vector4(x, y, radius, strength)
## in art px; trace segments as Vector4(ax, ay, bx, by) with seg_i their strengths; halos as
## [art px (Vector2), radius (int), colour, alpha] and, M149, an optional hole radius (int, art px):
## nothing is added inside it (a shot's own halo rings it, its sprite keeps its true colours).
var points := PackedVector4Array()
var segs := PackedVector4Array()
var seg_i := PackedFloat32Array()
var halos: Array = []
## M149: a shot's halo radius and the holes over its sprite (art px): a bolt reaches 6 from its
## middle (its ink), an orb 4 (a heavy orb 5).
const SHOT_HALO := 9
const SHOT_HOLE_BOLT := 6
const SHOT_HOLE_ORB := 5


## A room is shown: its buses (KitBoot.light_buses), asleep if it still has a fight.
func show(r: StageRoom, p_biome := "boot") -> void:
	biome = p_biome
	lesson = -1.0   # M117: the tutorial sets its own after the room is shown
	ramp = KitBoot.bus_ramp() if biome == "boot" else KitProps.bus_ramp()
	cells.clear()
	_freed.clear()
	rings.clear()
	ring_dots.clear()
	triads.clear()
	hots.clear()
	trays.clear()
	packets.clear()
	_packet_left = 0.0
	_packet_n = 0
	_block_px.clear()
	for q: Array in r.blocks:
		_block_px.append(Rect2(int(q[0]) * 16, int(q[1]) * 16, int(q[2]) * 16, int(q[3]) * 16))
	code.clear()
	exec_trace.clear()
	breaks.clear()
	_break_flash.clear()
	_step_left = 0.0
	_step_n = 0
	if biome == "source":
		for l: Dictionary in KitSource.lines(StageRoom.cols, StageRoom.rows, r.salt):
			if not (l["words"] as Array).is_empty():
				code.append(l)
		line_k.resize(code.size())
		line_k.fill(0.0)
		if not code.is_empty():
			exec_trace.append(0)
	if biome == "network":
		for row: int in KitNetwork.tray_rows(StageRoom.rows):
			trays.append([true, row * 16.0 + 8.0, 16.0, (StageRoom.cols - 1) * 16.0])
		for cl: int in KitNetwork.tray_cols(StageRoom.cols):
			trays.append([false, cl * 16.0 + 8.0, 32.0, (StageRoom.rows - 1) * 16.0])
	_lines.clear()
	triad_k.resize(0)
	beam_y = 2.0 * 16.0
	if biome == "raster":
		for t: Vector2i in KitRaster.marks(StageRoom.cols, StageRoom.rows, r.salt, 0):
			if not _under_block(r, t):
				triads.append(Vector2(t * 16) + Vector2(8, 8))
		for t: Vector2i in KitRaster.marks(StageRoom.cols, StageRoom.rows, r.salt, 1):
			if not _under_block(r, t):
				hots.append(Vector2(t * 16) + Vector2(8, 8))
		triad_k.resize(triads.size())
		triad_k.fill(0.0)
	ring_k.resize(0)
	if biome == "kernel" and KitKernel.has_rings(r.kind):
		var mid := KitKernel.ring_mid(StageRoom.cols, StageRoom.rows)
		for i in 3:
			var rr := KitKernel.ring_r(i)
			rings.append(Vector4(mid.x, mid.y, rr.x, rr.y))
			ring_dots.append(KitKernel.ring_dots(StageRoom.cols, StageRoom.rows, i))
		ring_k.resize(3)
		_ring_flash.resize(3)
		_ring_flash.fill(0.0)
	_t = 0.0
	if biome == "heap":
		_heap_cells(r)
	boss_k = 0.0
	_release = 0.0
	buses.clear()
	pulses.clear()
	keys.clear()
	door_flash.clear()
	_muzzles.clear()
	var list: Array = []
	if biome == "boot":
		# M117.5: a wing room's key trace leaves its west and east doors: their buses are short stubs.
		var stubs: Array = ["w", "e"] if r.wing == "w" or r.wing == "e" else []
		list = KitBoot.light_buses(StageRoom.cols, StageRoom.rows, r.sides(), r.blocks, r.salt, r.kind, stubs)
	elif biome == "":
		list = KitProps.light_buses(StageRoom.cols, StageRoom.rows, r.sides(), r.blocks, r.salt, r.kind)
	for b: Dictionary in list:
		var pts: Array = b["pts"]
		var px: Array[Vector2i] = []
		var chain: Array[Vector2] = []
		for i in pts.size():
			chain.append(Vector2(pts[i][0], pts[i][1]))
			if i > 0:
				var seg := KitBuf.points(pts[i - 1][0], pts[i - 1][1], pts[i][0], pts[i][1])
				if not px.is_empty() and not seg.is_empty() and seg[0] == px[-1]:
					seg.remove_at(0)
				px.append_array(seg)
		if px.size() > 1:
			buses.append({"side": b["side"], "px": px, "chain": chain})
	wake = not r.cleared
	_was_cleared = r.cleared
	awake_t = 0.0
	clear_t = -1.0
	_idle_left = IDLE_AFTER if wake else 0.3
	_idle_k = 0


## M124.4: is tile `t` under one of the room's interior blocks?
static func _under_block(r: StageRoom, t: Vector2i) -> bool:
	for q: Array in r.blocks:
		if Rect2i(int(q[0]), int(q[1]), int(q[2]), int(q[3])).has_point(t):
			return true
	return false


## M124.2: the heap floor's blocks that show (not under an interior block, nor under a special
## room's own floor in the middle), art px.
func _heap_cells(r: StageRoom) -> void:
	var cols := StageRoom.cols
	var rows := StageRoom.rows
	var hidden: Array[Rect2i] = []
	for q: Array in r.blocks:
		hidden.append(Rect2i(int(q[0]), int(q[1]), int(q[2]), int(q[3])) )
	var special := r.kind == "elite" or r.kind == "fountain" or r.kind == "boss"
	var mid := Vector2i(cols * 8, (2 * 16 + rows * 16 - 16) / 2)
	var zone := Rect2i(mid.x - 124, mid.y - 90, 248, 180)
	for q: Rect2i in KitHeap.cells(cols, rows, r.salt):
		var covered := false
		for b: Rect2i in hidden:
			covered = covered or b.intersects(q)
		var px := Rect2i(q.position * 16, q.size * 16)
		if covered or (special and zone.intersects(px)):
			continue
		cells.append(px)
	cell_state.resize(cells.size())
	cell_state.fill(0)


## 0..1: how far the power has flooded the buses from the doors.
func power() -> float:
	if lesson >= 0.0:
		return lesson
	if not wake:
		return 1.0
	var u := clampf((awake_t - WAKE_DELAY) / WAKE_S, 0.0, 1.0)
	return 1.0 - (1.0 - u) * (1.0 - u)


## M124.1: 0..1: how far a boss's tell has drained the buses from the doors.
func drain() -> float:
	return boss_k


## The floor's light with nothing near (the shader's ambient).
func ambient() -> float:
	var a := AMB_CLEAR
	if lesson >= 0.0:
		a = lerpf(AMB_ASLEEP, AMB_CLEAR, lesson)
	elif wake:
		a = lerpf(AMB_ASLEEP, AMB_FIGHT, power())
		if clear_t >= 0.0:
			a += (AMB_CLEAR - AMB_FIGHT) * minf(1.0, clear_t / CLEAR_S)
	return a - BROWNOUT * boss_k + 3.0 * _release + BEAT_AMB * beat


## A foe died at `at` (art px): a pulse runs from the nearest bus pixel to its door.
func on_kill(at: Vector2) -> void:
	var best := -1
	var best_k := 0
	var best_d := INF
	for i in buses.size():
		var px: Array[Vector2i] = buses[i]["px"]
		for k in px.size():
			var d := at.distance_squared_to(Vector2(px[k]))
			if d < best_d:
				best_d = d
				best = i
				best_k = k
	if best >= 0:
		pulses.append({"bus": best, "pos": float(best_k), "v": -KILL_V, "s": 1.0})
	# M124.2: THE HEAP: the block under it is freed (or the nearest one).
	var near := -1
	var near_d := INF
	for i in cells.size():
		var d := at.distance_squared_to(Vector2(cells[i].get_center()))
		if cells[i].has_point(Vector2i(at)):
			d = 0.0
		if d < near_d:
			near_d = d
			near = i
	if near >= 0:
		_freed[near] = FREE_S
	# M124.3: THE KERNEL: the ring it fell nearest flashes.
	var ri := -1
	var rd := INF
	for i in rings.size():
		var q := Vector2((at.x - rings[i].x) / rings[i].z, (at.y - rings[i].y) / rings[i].w)
		var d := absf(q.length() - 1.0) * rings[i].z
		if d < rd:
			rd = d
			ri = i
	if ri >= 0:
		_ring_flash[ri] = RING_FLASH_S
	# M124.5: NETWORK: packets burst out both ways along the nearest tray of each kind.
	for horiz: bool in [true, false]:
		var best_t := -1
		var tray_d := INF
		for i in trays.size():
			if bool(trays[i][0]) == horiz:
				var d := absf((at.y if horiz else at.x) - float(trays[i][1]))
				if d < tray_d:
					tray_d = d
					best_t = i
		if best_t >= 0:
			var along := at.x if horiz else at.y
			for sgn: float in [-1.0, 1.0]:
				_packet(best_t, along, sgn * PACKET_V * 1.4)
	# M124.6: SOURCE: a breakpoint on its line.
	var bl := code_line_at(at.y)
	if bl >= 0:
		if not (bl in breaks):
			breaks.append(bl)
			if breaks.size() > MAX_BREAKS:
				breaks.pop_front()
		_break_flash[bl] = BREAK_FLASH_S
	# M124.4: RASTER: its row is redrawn.
	if biome == "raster":
		_lines.append([at.y, LINE_S])


## The player fired from `at` (art px): a muzzle light for a moment.
func on_shot(at: Vector2) -> void:
	_muzzles.append([at, MUZZLE_S])


## A frame: the pulses run, the room wakes, clears and idles; then the lights are gathered.
func tick(delta: float, view: RoomView) -> void:
	var r := view.room
	awake_t += delta
	_t += delta
	for i in _ring_flash.size():
		_ring_flash[i] = maxf(0.0, _ring_flash[i] - delta)
	for i: int in _freed.keys():
		_freed[i] = float(_freed[i]) - delta
		if float(_freed[i]) <= 0.0:
			_freed.erase(i)
	if r.cleared and not _was_cleared and wake:
		clear_t = 0.0
		for i in buses.size():
			pulses.append({"bus": i, "pos": float((buses[i]["px"] as Array).size() - 1), "v": -CLEAR_V, "s": 1.2})
	_was_cleared = r.cleared
	if clear_t >= 0.0:
		clear_t += delta
	# M124.4-M124.6: each stage's own light, once the clear is known.
	if biome == "raster":
		_raster_tick(delta)
	if biome == "network":
		_network_tick(delta)
	if biome == "source":
		_source_tick(delta)
	for p: Dictionary in pulses:
		p["pos"] = float(p["pos"]) + float(p["v"]) * delta
		var n: int = (buses[int(p["bus"])]["px"] as Array).size()
		if float(p["pos"]) <= 0.0:
			door_flash[buses[int(p["bus"])]["side"]] = FLASH_S
			p["done"] = true
		elif float(p["pos"]) >= n - 1:
			p["done"] = true
	pulses = pulses.filter(func(p: Dictionary) -> bool: return not p.has("done"))
	if r.cleared and not buses.is_empty() and (not wake or clear_t >= IDLE_AFTER):
		_idle_left -= delta
		if _idle_left <= 0.0:
			_idle_left = IDLE_EVERY
			var i := _idle_k % buses.size()
			_idle_k += 1
			pulses.append({"bus": i, "pos": float((buses[i]["px"] as Array).size() - 1), "v": -IDLE_V, "s": 0.55})
	for side: String in door_flash.keys():
		door_flash[side] = float(door_flash[side]) - delta
		if float(door_flash[side]) <= 0.0:
			door_flash.erase(side)
	for m: Array in _muzzles:
		m[1] = float(m[1]) - delta
	_muzzles = _muzzles.filter(func(m: Array) -> bool: return float(m[1]) > 0.0)
	_boss_tick(delta, view)
	keys.clear()
	if view.key_wires_on:
		for side: String in view.key_wires.keys():
			if view.key_paths.has(side):
				keys.append(_corners(view.key_paths[side]))
	_gather(view)


## M124.1: the boss's tell (CardBoss.tell_progress) dims the room and drains the buses toward it,
## pulses running inward from the drain's front; the release flashes once.
func _boss_tick(delta: float, view: RoomView) -> void:
	_release = maxf(0.0, _release - delta)
	var was := boss_k
	boss_k = 0.0
	var tree := view.get_tree()
	if tree == null:
		return
	for e in tree.get_nodes_in_group(&"enemy"):
		if e.get(&"card_boss") != true or not (e is Node2D):
			continue
		if e.has_method(&"tell_progress"):
			boss_k = clampf(float(e.call(&"tell_progress")), 0.0, 1.0)
		elif e.has_method(&"card_tells"):
			# M124.2: a boss that only shows its tells (DEFRAG): the brownout deepens while it does.
			boss_k = minf(1.0, was + delta / TELL_RAMP_S) if not (e.call(&"card_tells") as Array).is_empty() else 0.0
		_boss_at = (e as Node2D).global_position / RoomView.PX + Vector2(0, -10)
		break
	if was > 0.6 and boss_k <= 0.0 and not SaveGame.reduce_flashing():
		_release = RELEASE_S
	if boss_k > 0.0:
		_drain_left -= delta
		if _drain_left <= 0.0:
			_drain_left = DRAIN_EVERY
			for i in buses.size():
				var n: int = (buses[i]["px"] as Array).size()
				pulses.append({"bus": i, "pos": float(n) * boss_k, "v": 300.0, "s": 0.9})


## A pixel path's corners (where its direction turns), as Vector2.
static func _corners(px: Array[Vector2i]) -> Array[Vector2]:
	var out: Array[Vector2] = []
	if px.is_empty():
		return out
	out.append(Vector2(px[0]))
	for k in range(1, px.size() - 1):
		if px[k] - px[k - 1] != px[k + 1] - px[k]:
			out.append(Vector2(px[k]))
	out.append(Vector2(px[-1]))
	return out


## The part of a chain from `u0` to `u1` (0..1 of its length) as segments.
func _chain_segs(chain: Array, u0: float, u1: float, strength: float) -> void:
	var total := 0.0
	for k in range(1, chain.size()):
		total += (chain[k] as Vector2).distance_to(chain[k - 1])
	var from := total * u0
	var to := total * u1
	var at := 0.0
	for k in range(1, chain.size()):
		if segs.size() >= MAX_SEGS or at >= to:
			return
		var a: Vector2 = chain[k - 1]
		var b: Vector2 = chain[k]
		var l := a.distance_to(b)
		var s0 := clampf((from - at) / l, 0.0, 1.0) if l > 0.0 else 0.0
		var s1 := clampf((to - at) / l, 0.0, 1.0) if l > 0.0 else 0.0
		at += l
		if s1 <= s0:
			continue
		var p := a.lerp(b, s0)
		var q := a.lerp(b, s1)
		segs.append(Vector4(p.x, p.y, q.x, q.y))
		seg_i.append(strength)


func _light(at: Vector2, radius: float, strength: float) -> void:
	if points.size() < MAX_POINTS:
		points.append(Vector4(at.x, at.y, radius, strength))


## M124.2: which heap blocks are allocated now (cell_state), and their light (rects).
func _gather_cells() -> void:
	rects.clear()
	rect_i.clear()
	if cells.is_empty():
		return
	var pct := CELL_CLEAR
	var period := CELL_CLEAR_S
	if wake and (clear_t < 0.0 or clear_t < SWEEP_S):
		pct = roundi(CELL_FIGHT * power())
		period = CELL_FIGHT_S
	pct = roundi(pct * (1.0 - boss_k))
	var sweep := -1.0
	if wake and clear_t >= 0.0 and clear_t < SWEEP_S:
		sweep = clear_t / SWEEP_S * 300.0
	var mid := Vector2(StageRoom.cols * 8, StageRoom.rows * 8 + 8)
	var cyan := KitArt.c("cyan", 4)
	for i in cells.size():
		var q := cells[i]
		var st := 0
		if _freed.has(i):
			st = 2 if float(_freed[i]) > FREE_S - FREE_FLASH else 0
		elif sweep >= 0.0:
			st = 1 if Vector2(q.get_center()).distance_to(mid) <= sweep else 0
		else:
			var slot := floori(_t / period + float(i * 37 % 100) / 100.0)
			st = 1 if KitArt.hash3(i, slot, 91) % 100 < pct else 0
		cell_state[i] = st
		if st == 0:
			continue
		if rects.size() < MAX_RECTS:
			rects.append(Vector4(q.position.x, q.position.y, q.size.x, q.size.y))
			rect_i.append(CELL_I if st == 1 else CELL_I * 2.5)
		halos.append([Vector2(q.position + Vector2i(3, 3)), 3 if st == 1 else 7, cyan, 0.6 if st == 1 else 1.0])


## M124.4: the refresh beam moves (held by a boss's tell), the triads it passes flare, the rows a
## kill redrew fade.
func _raster_tick(delta: float) -> void:
	var top := 2.0 * 16.0
	var bottom := (StageRoom.rows - 1) * 16.0
	var span := bottom - top
	var fight := wake and clear_t < 0.0
	var v := span / (BEAM_S if fight else BEAM_CLEAR_S) * (1.0 - boss_k)
	var was := beam_y
	beam_y += v * delta
	if beam_y > bottom + span * 0.25:   # a short blank before the next frame
		beam_y = top
		was = top - 1.0
	for i in triads.size():
		var y := triads[i].y
		if y > was and y <= beam_y:
			triad_k[i] = 1.0
		else:
			triad_k[i] = maxf(0.0, triad_k[i] - delta / PHOSPHOR_S)
	for l: Array in _lines:
		l[1] = float(l[1]) - delta
	_lines = _lines.filter(func(l: Array) -> bool: return float(l[1]) > 0.0)


## M124.6: the code line nearest art px y (-1: none within 6 px).
func code_line_at(y: float) -> int:
	var best := -1
	var best_d := 6.0
	for i in code.size():
		var d := absf(float(code[i]["y"]) + 1.0 - y)
		if d < best_d:
			best_d = d
			best = i
	return best


## M124.6: the pointer steps (a boss's tell holds it); each line's light from the trace, the
## compile sweep and the breakpoint flashes.
func _source_tick(delta: float) -> void:
	if code.is_empty():
		return
	var fight := wake and clear_t < 0.0
	var step := (STEP_S / maxf(0.25, power()) if fight else STEP_CLEAR_S)
	_step_left -= delta * (1.0 - boss_k)
	while _step_left <= 0.0:
		_step_left += step
		var at := exec_trace[0]
		var nxt := at + 1
		if KitArt.hash3(_step_n, 7, 61) % 9 == 0 and at > 3:
			nxt = at - 2 - KitArt.hash3(_step_n, 8, 61) % 4   # a loop: back up a few lines
		_step_n += 1
		exec_trace.push_front(posmod(nxt, code.size()))
		if exec_trace.size() > TRACE.size():
			exec_trace.pop_back()
	for l: int in _break_flash.keys():
		_break_flash[l] = float(_break_flash[l]) - delta
		if float(_break_flash[l]) <= 0.0:
			_break_flash.erase(l)
	line_k.fill(0.0)
	for j in exec_trace.size():
		line_k[exec_trace[j]] = maxf(line_k[exec_trace[j]], float(TRACE[j]))
	if wake and clear_t >= 0.0 and clear_t < COMPILE_S + 0.5:
		var top := 2.0 * 16.0
		var front := top + clear_t / COMPILE_S * ((StageRoom.rows - 1) * 16.0 - top)
		for i in code.size():
			var y := float(code[i]["y"])
			if y <= front:
				line_k[i] = maxf(line_k[i], clampf(1.0 - (front - y) / 160.0, 0.0, 1.0))
	for l: int in _break_flash.keys():
		line_k[l] = maxf(line_k[l], float(_break_flash[l]) / BREAK_FLASH_S * 1.2)


func _gather_source(view: RoomView) -> void:
	if biome != "source":
		return
	for i in code.size():
		var k := line_k[i] * (1.0 - 0.6 * boss_k)
		if k < 0.05 or rects.size() >= MAX_RECTS:
			continue
		var l := code[i]
		rects.append(Vector4(float(l["x0"]), float(l["y"]) - 2.0, float(l["x1"]) - float(l["x0"]), 6.0))
		rect_i.append(LINE_I * k)
	var red := KitArt.c("red", 4)
	for b: int in breaks:
		halos.append([Vector2(21, float(code[b]["y"]) + 1.0), 4, red, 0.8])
	# The editor's current-line band, under the player.
	var tree := view.get_tree()
	if tree != null and rects.size() < MAX_RECTS:
		for pl in tree.get_nodes_in_group(&"player"):
			if pl is Node2D:
				var y := (pl as Node2D).global_position.y / RoomView.PX
				var band := floorf((y - 32.0) / 8.0) * 8.0 + 32.0
				rects.append(Vector4(16.0, band, (StageRoom.cols - 2) * 16.0, 8.0))
				rect_i.append(0.05)
				break


## M124.6: is art px `at` under one of the room's interior blocks?
func under_block(at: Vector2) -> bool:
	for b: Rect2 in _block_px:
		if b.has_point(at):
			return true
	return false


func _packet(tray: int, pos: float, v: float) -> void:
	if packets.size() >= MAX_PACKETS:
		packets.pop_front()
	packets.append({"tray": tray, "pos": pos, "v": v, "s": 1.0})


## M124.5: packets are sent (in turn along the trays, each way in turn), move, and leave at the
## tray's end; under a boss's tell each turns toward the boss and is gone as it gets there.
func _network_tick(delta: float) -> void:
	if trays.is_empty():
		return
	var fight := wake and clear_t < 0.0
	var every := PACKET_EVERY / maxf(0.2, power()) if fight else PACKET_CLEAR
	if boss_k > 0.0:
		every = PACKET_EVERY * 0.5
	_packet_left -= delta
	if _packet_left <= 0.0:
		_packet_left = every
		var t := KitArt.hash3(_packet_n, 3, 97) % trays.size()
		var fwd := _packet_n % 2 == 0
		_packet(t, float(trays[t][2]) if fwd else float(trays[t][3]), PACKET_V if fwd else -PACKET_V)
		_packet_n += 1
	for p: Dictionary in packets:
		var tr: Array = trays[int(p["tray"])]
		if boss_k > 0.0:
			var target := _boss_at.x if bool(tr[0]) else _boss_at.y
			var dir := signf(target - float(p["pos"]))
			p["v"] = dir * PACKET_V * (1.0 + boss_k)
			if absf(target - float(p["pos"])) < 6.0:
				p["s"] = 0.0
		p["pos"] = float(p["pos"]) + float(p["v"]) * delta
		if float(p["pos"]) < float(tr[2]) or float(p["pos"]) > float(tr[3]):
			p["s"] = 0.0
	packets = packets.filter(func(p: Dictionary) -> bool: return float(p["s"]) > 0.0)


## M124.5: a packet's place (art px), or null under a block.
func packet_at(p: Dictionary) -> Variant:
	var tr: Array = trays[int(p["tray"])]
	var at := Vector2(float(p["pos"]), float(tr[1])) if bool(tr[0]) else Vector2(float(tr[1]), float(p["pos"]))
	for b: Rect2 in _block_px:
		if b.has_point(at):
			return null
	return at


func _gather_network() -> void:
	if biome != "network":
		return
	var glow := (0.35 if clear_t >= 0.0 or not wake else 0.25 * power()) * (1.0 - boss_k)
	for tr: Array in trays:
		var a := Vector2(float(tr[2]), float(tr[1])) if bool(tr[0]) else Vector2(float(tr[1]), float(tr[2]))
		var b := Vector2(float(tr[3]), float(tr[1])) if bool(tr[0]) else Vector2(float(tr[1]), float(tr[3]))
		if segs.size() < MAX_SEGS:
			segs.append(Vector4(a.x, a.y, b.x, b.y))
			seg_i.append(SEG_I * glow)
	var cyan := KitArt.c("cyan", 4)
	var lime := KitArt.c("lime", 4)
	for p: Dictionary in packets:
		var at: Variant = packet_at(p)
		if at == null:
			continue
		_light(at, 14.0, 0.26)
		halos.append([at, 5, cyan if bool(trays[int(p["tray"])][0]) else lime, 0.9])


func _gather_raster() -> void:
	if biome != "raster":
		return
	var x0 := 16.0
	var w := (StageRoom.cols - 2) * 16.0
	var top := 2.0 * 16.0
	var bottom := (StageRoom.rows - 1) * 16.0
	var pw := power() if wake and clear_t < 0.0 else 1.0
	if beam_y <= bottom:
		var trail := [[3.0, 1.0], [8.0, 0.5], [14.0, 0.25]]
		var above := 0.0
		for t: Array in trail:
			var hgt := float(t[0])
			var y := maxf(top, beam_y - above - hgt)
			rects.append(Vector4(x0, y, w, maxf(0.0, beam_y - above - y)))
			rect_i.append(BEAM_I * float(t[1]) * pw)
			above += hgt
	for l: Array in _lines:
		var k := float(l[1]) / LINE_S
		rects.append(Vector4(x0, float(l[0]) - 1.0, w, 2.0))
		rect_i.append(0.3 * k)
	var mint := KitArt.c("mint", 4)
	for i in triads.size():
		var k := triad_k[i]
		if k > 0.05:
			_light(triads[i], 16.0, 0.28 * k)
			halos.append([triads[i], 6, mint, 0.45 * k])   # its RGB still reads through
	var orange := KitArt.c("orange", 3)
	for h: Vector2 in hots:
		_light(h, 12.0, 0.08 * (1.0 - boss_k))
		halos.append([h, 4, orange, 0.35 * (1.0 - boss_k)])


## M124.3: each ring's light now (ring_k) and its dots' halos.
func _gather_rings() -> void:
	if rings.is_empty():
		return
	var fight := wake and clear_t < 0.0
	var period := RIPPLE_S if fight else RIPPLE_CLEAR_S
	var front := fmod(_t, period) / period * 4.0 - 0.5   # past the last ring before it starts again
	var base := 0.0 if fight else 0.55
	if not wake:
		base = 0.55
	var violet := KitArt.c("violet", 4)
	for i in rings.size():
		var wave := maxf(0.0, 1.0 - absf(front - i) / 0.8)
		var k := (base + (1.0 - base) * wave) * (power() if fight else 1.0)
		k = k * (1.0 - boss_k) + _ring_flash[i] / RING_FLASH_S * 1.2
		ring_k[i] = k
		if k < 0.25:
			continue
		var dots := ring_dots[i]
		for j in range(0, dots.size(), 7):
			halos.append([dots[j], 3, violet, minf(1.0, k) * 0.7])


func _gather(view: RoomView) -> void:
	points.clear()
	segs.clear()
	seg_i.clear()
	halos.clear()
	_gather_cells()
	_gather_rings()
	_gather_raster()
	_gather_network()
	_gather_source(view)
	var pw := power()
	var px_w := RoomView.PX
	for b: Dictionary in buses:
		_chain_segs(b["chain"], boss_k, pw, SEG_I)
	for chain: Array in keys:
		_chain_segs(chain, 0.0, 1.0, SEG_I)
	var tree := view.get_tree()
	beat = 0.0
	if tree == null:
		return
	for n in tree.get_nodes_in_group(&"card_clock"):
		beat = maxf(beat, float(n.call(&"light_beat")))   # M136: the CLOCK's tick
	for pl in tree.get_nodes_in_group(&"player"):
		if pl is Node2D:
			_light((pl as Node2D).global_position / px_w + Vector2(0, -4), 30.0, 0.26)
	var mint := KitArt.c("mint", 4)
	var red := KitArt.c("red", 4)
	var gold := KitArt.c("gold", 4)
	var pale := 0.5 if biome == "kernel" else 1.0   # M124.3: the kernel's bone walls burn white under a full halo
	for side: String in view.room.sides():
		var at := Vector2(RoomView.door_front(side))
		var fl := (float(door_flash.get(side, 0.0)) / FLASH_S) * pale
		if view.door_shut(side):
			_light(at, 26.0, 0.32 + fl * 0.3)
			halos.append([at, 9, red, 0.8 * pale + fl])
		elif view.room.cleared:
			_light(at, 26.0, 0.28 + fl * 0.3)
			halos.append([at, 8, mint, 0.8 * pale + fl])
		else:
			_light(at, 16.0, 0.14 + fl * 0.3)
			halos.append([at, 5, mint, 0.4 * pale + fl])
	for x: int in view.rack_xs():
		_light(Vector2(x + 8, 30), 20.0, 0.1 + 0.1 * pw)
	for q: Array in view.lamps():
		var at := Vector2(q[0], q[1])
		_light(at + Vector2(0, 6), 22.0, (0.1 + 0.12 * pw) * (1.0 - boss_k))
		halos.append([at, 5, q[2], 0.6 * (1.0 - boss_k)])
	if boss_k > 0.0 or _release > 0.0:
		var k := maxf(boss_k, _release / RELEASE_S)
		_light(_boss_at, 40.0 + 40.0 * k, 0.2 + 0.5 * k)
		halos.append([_boss_at, 26 + roundi(26.0 * k), KitArt.c("red", 4), 0.3 + 0.5 * k])   # past the boss's own body
	for p: Dictionary in pulses:
		var b: Dictionary = buses[int(p["bus"])]
		var px: Array[Vector2i] = b["px"]
		var at := Vector2(px[clampi(roundi(float(p["pos"])), 0, px.size() - 1)])
		_light(at, 16.0, 0.3 * float(p["s"]))
		halos.append([at, 6, ramp[2], float(p["s"])])
	for m: Array in _muzzles:
		_light(m[0], 18.0, 0.35)
		halos.append([m[0], 10, gold, 0.4 if SaveGame.reduce_flashing() else 1.0])
	# M149: a shot's halo rings it (SHOT_HALO, a hole over its sprite, on its art cell as KitActor
	# draws it): the added light no longer washes the bolt's gold or the orb's red out.
	for s in tree.get_nodes_in_group(&"player_projectile"):
		if s is Node2D:
			var at := (s as Node2D).global_position / px_w
			_light(at, 10.0, 0.22)
			halos.append([at.floor(), SHOT_HALO, gold, 0.9, SHOT_HOLE_BOLT])
	for s in tree.get_nodes_in_group(&"enemy_projectile"):
		if s is Node2D:
			var at := (s as Node2D).global_position / px_w
			_light(at, 10.0, 0.18)
			halos.append([at.floor(), SHOT_HALO, red, 0.9, SHOT_HOLE_ORB])
	for n in tree.get_nodes_in_group(&"card_trace"):
		# M131: the Trace module's copper lights the floor along it (TraceFx.light_chains).
		for row: Array in n.call(&"light_chains"):
			_chain_segs(row[0], 0.0, 1.0, float(row[1]))
	for q in tree.get_nodes_in_group(&"pickup"):
		if q is Node2D:
			var at := (q as Node2D).global_position / px_w
			_light(at, 7.0, 0.12)
			halos.append([at, 4, red if StringName(q.get(&"pickup_kind")) == &"heal" else gold, 0.5])
