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
## Presentation only: it reads the room, the doors and the bodies on the floor and changes none of
## them. No RNG (the idle pulses take the buses in turn), no Tuning, no rules.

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

## What tick() gathered, for the shader and RoomView: lights as Vector4(x, y, radius, strength)
## in art px; trace segments as Vector4(ax, ay, bx, by) with seg_i their strengths; halos as
## [art px (Vector2), radius (int), colour, alpha].
var points := PackedVector4Array()
var segs := PackedVector4Array()
var seg_i := PackedFloat32Array()
var halos: Array = []


## A room is shown: its buses (KitBoot.light_buses), asleep if it still has a fight.
func show(r: StageRoom) -> void:
	buses.clear()
	pulses.clear()
	keys.clear()
	door_flash.clear()
	_muzzles.clear()
	for b: Dictionary in KitBoot.light_buses(StageRoom.cols, StageRoom.rows, r.sides(), r.blocks, r.salt, r.kind):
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


## 0..1: how far the power has flooded the buses from the doors.
func power() -> float:
	if not wake:
		return 1.0
	var u := clampf((awake_t - WAKE_DELAY) / WAKE_S, 0.0, 1.0)
	return 1.0 - (1.0 - u) * (1.0 - u)


## The floor's light with nothing near (the shader's ambient).
func ambient() -> float:
	if not wake:
		return AMB_CLEAR
	var a := lerpf(AMB_ASLEEP, AMB_FIGHT, power())
	if clear_t >= 0.0:
		a += (AMB_CLEAR - AMB_FIGHT) * minf(1.0, clear_t / CLEAR_S)
	return a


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


## The player fired from `at` (art px): a muzzle light for a moment.
func on_shot(at: Vector2) -> void:
	_muzzles.append([at, MUZZLE_S])


## A frame: the pulses run, the room wakes, clears and idles; then the lights are gathered.
func tick(delta: float, view: RoomView) -> void:
	var r := view.room
	awake_t += delta
	if r.cleared and not _was_cleared and wake:
		clear_t = 0.0
		for i in buses.size():
			pulses.append({"bus": i, "pos": float((buses[i]["px"] as Array).size() - 1), "v": -CLEAR_V, "s": 1.2})
	_was_cleared = r.cleared
	if clear_t >= 0.0:
		clear_t += delta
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
	keys.clear()
	if view.key_wires_on:
		for side: String in view.key_wires.keys():
			keys.append(_corners(KitBoot.trace_points(side, StageRoom.cols, StageRoom.rows)))
	_gather(view)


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


## The part of a chain from its start to `u` (0..1 of its length) as segments.
func _chain_segs(chain: Array, u: float, strength: float) -> void:
	var total := 0.0
	for k in range(1, chain.size()):
		total += (chain[k] as Vector2).distance_to(chain[k - 1])
	var left := total * u
	for k in range(1, chain.size()):
		if left <= 0.0 or segs.size() >= MAX_SEGS:
			return
		var a: Vector2 = chain[k - 1]
		var b: Vector2 = chain[k]
		var l := a.distance_to(b)
		if l > left:
			b = a.lerp(b, left / l)
		segs.append(Vector4(a.x, a.y, b.x, b.y))
		seg_i.append(strength)
		left -= l


func _light(at: Vector2, radius: float, strength: float) -> void:
	if points.size() < MAX_POINTS:
		points.append(Vector4(at.x, at.y, radius, strength))


func _gather(view: RoomView) -> void:
	points.clear()
	segs.clear()
	seg_i.clear()
	halos.clear()
	var pw := power()
	var px_w := RoomView.PX
	for b: Dictionary in buses:
		_chain_segs(b["chain"], pw, SEG_I)
	for chain: Array in keys:
		_chain_segs(chain, 1.0, SEG_I)
	var tree := view.get_tree()
	if tree == null:
		return
	for pl in tree.get_nodes_in_group(&"player"):
		if pl is Node2D:
			_light((pl as Node2D).global_position / px_w + Vector2(0, -4), 30.0, 0.26)
	var mint := KitArt.c("mint", 4)
	var red := KitArt.c("red", 4)
	var gold := KitArt.c("gold", 4)
	for side: String in view.room.sides():
		var at := Vector2(RoomView.door_front(side))
		var fl := float(door_flash.get(side, 0.0)) / FLASH_S
		if view.door_shut(side):
			_light(at, 26.0, 0.32 + fl * 0.3)
			halos.append([at, 9, red, 0.8 + fl])
		elif view.room.cleared:
			_light(at, 26.0, 0.28 + fl * 0.3)
			halos.append([at, 8, mint, 0.8 + fl])
		else:
			_light(at, 16.0, 0.14 + fl * 0.3)
			halos.append([at, 5, mint, 0.4 + fl])
	for x: int in view.rack_xs():
		_light(Vector2(x + 8, 30), 20.0, 0.1 + 0.1 * pw)
	for p: Dictionary in pulses:
		var b: Dictionary = buses[int(p["bus"])]
		var px: Array[Vector2i] = b["px"]
		var at := Vector2(px[clampi(roundi(float(p["pos"])), 0, px.size() - 1)])
		_light(at, 16.0, 0.3 * float(p["s"]))
		halos.append([at, 6, KitArt.c("cyan", 4), float(p["s"])])
	for m: Array in _muzzles:
		_light(m[0], 18.0, 0.35)
		halos.append([m[0], 10, gold, 0.4 if SaveGame.reduce_flashing() else 1.0])
	for s in tree.get_nodes_in_group(&"player_projectile"):
		if s is Node2D:
			var at := (s as Node2D).global_position / px_w
			_light(at, 10.0, 0.22)
			halos.append([at, 6, gold, 0.9])
	for s in tree.get_nodes_in_group(&"enemy_projectile"):
		if s is Node2D:
			var at := (s as Node2D).global_position / px_w
			_light(at, 10.0, 0.18)
			halos.append([at, 6, red, 0.9])
	for q in tree.get_nodes_in_group(&"pickup"):
		if q is Node2D:
			var at := (q as Node2D).global_position / px_w
			_light(at, 7.0, 0.12)
			halos.append([at, 4, red if StringName(q.get(&"pickup_kind")) == &"heal" else gold, 0.5])
