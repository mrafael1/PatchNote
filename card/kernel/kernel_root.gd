class_name RootBoss
extends CharacterBody2D
## M81b ROOT, the corrupted Game Card (stage 3's final boss; v15 stages_design.md 4.5): a giant
## copy of the player's own card, about 76 x 68 art px, 4 empty bays on its chest, a label strip
## on top with a 4-digit LCD of the run's kill count and one red eye. Fixed cycles; no draws.
##
## ENTRANCE (Tuning.kernel_root_entrance s; the fight already runs, it cannot be hit): the label
##   rolls up from 0000 to the run's kill count. Blob: "...IT COUNTED. ALL OF THEM."
## PLATES: the count sets its armour plates (Tuning.kernel_root_plates_at: under 150 kills 2,
##   150-299 3, 300-449 4, 450+ 5). A plate soaks Tuning.kernel_root_plate_hp, then breaks off;
##   the HP behind takes nothing while a plate stands. The label counts down with its HP.
## PHASE 1, THE TALLY (100-66%), in a fixed order with Tuning.kernel_root_idle between:
##   ECHOES: grey ghosts of the player's 3 most-killed kinds (CardGame.top_kills), waves of
##     Tuning.kernel_root_echo_wave on SPOTs, at most kernel_root_echo_cap alive, 1-2 HP. Each
##     echo killed chips the front plate (Tuning.kernel_root_echo_chip).
##   TALLY RING: a ring of shards with two gaps.
##   CARD SLAM: it rears up over a red rectangle ZONE (Tuning.kernel_root_slam_tell), then slams.
##   MINIMAP RIP, once at Tuning.kernel_root_rip_at: a cable rips the HUD minimap into the arena;
##     its 3 x 3 cells light red one after another on the floor seam and burn. The ripped frame
##     floats by the boss with Tuning.kernel_rip_hp; shoot it and it snaps home, the boss
##     staggers Tuning.kernel_root_stagger s and the attack is gone for the fight.
## M81c adds phases 2 (COPY) and 3 (ROOT ACCESS) and the run's end.
## Movement: it drifts to a post in the upper half, away from the player, at most
## Tuning.kernel_root_speed, through move_and_slide (the walls and the room's blocks hold it).

enum Act { ENTER, IDLE, ECHO_TELL, RING_TELL, SLAM_TELL, STAGGER, DEAD }

const ECHOES := &"echoes"
const RING := &"ring"
const SLAM := &"slam"
const RIP := &"rip"
const ORDER: Array[StringName] = [ECHOES, RING, SLAM]
## The seam's burn order: the 3 x 3 cells as a spiral from the corner (fixed).
const SEAM_ORDER: Array[int] = [0, 1, 2, 5, 8, 7, 6, 3, 4]
const HALF := Vector2(96, 78)          ## half its body box (KernelFoes.BOX "root")

var kind: StringName = &"enemy"
var generation := 0
var from_spawner := false
var card_look := "root"
var card_boss := true                  ## the run reads it
var card_plain := true
var kit_ground := 102.0
var kit_hit := Rect2(-114, -102, 228, 204)
var phase := 1
var phase_mark := 0.66                 ## the HUD's bar mark (phase 2 from here, M81c)
var act: Act = Act.ENTER
var attacks_done: Array[StringName] = []
var tells_shown: Array[StringName] = []
var count := 0                         ## the run's kill count as it came in (the label's top)
var plates := 2
var plate_left := 0.0                  ## what the front plate still soaks
var plates_broken := 0
var echo_kinds: Array[String] = []     ## the looks its echoes wear (the 3 most-killed)
var echoes: Array[Node] = []
var echoes_killed := 0
var spots: Array[Vector2] = []         ## ECHOES: the SPOTs being told
var ring_gap := 0.0                    ## TALLY RING: the first gap's angle (radians)
var slam_rect := Rect2()               ## CARD SLAM: the ZONE being told
var slam_hits := 0
var rip: Node = null                   ## MINIMAP RIP: the ripped frame (null: not ripped)
var rip_state := 0                     ## 0 not yet, 1 ripped, 2 snapped home (gone for the fight)
var seam_step := 0                     ## the seam cell lighting now (an index into SEAM_ORDER)
var seam_left := 0.0
var seam_burn := false                 ## the lit cell burns (it hurts) or is told
var seam_hits := 0
var tick_n := 0                        ## physics ticks lived (tests)
var _left := 0.0
var _cycle := 0
var _routed := false
var _post := Vector2.ZERO

@onready var health: Health = $Health
@onready var visual: RectVisual = $Visual


func _ready() -> void:
	health.base_max_hp = Tuning.kernel_root_hp
	health.guard = _guard
	health.died.connect(_on_died)
	RunState.register_entity(self, kind)
	collision_layer = 4
	collision_mask = 1
	var g := KernelFoe.game_of()
	count = g.kills if g != null else 0
	echo_kinds = g.top_kills(3) if g != null else []
	if echo_kinds.is_empty():
		echo_kinds = ["beetle"]
	plates = plates_for(count)
	plate_left = Tuning.kernel_root_plate_hp
	_left = Tuning.kernel_root_entrance
	_post = global_position
	if g != null and g.perch != null:
		g.perch.say("...IT COUNTED. ALL OF THEM.", KitArt.BLOB_SURPRISED)
	var lab := RootLabel.new()
	lab.name = "Label"
	lab.root = self
	lab.z_index = 2
	add_child(lab)


## The armour plates a kill count buys (steps, never a raw multiplier).
static func plates_for(kills: int) -> int:
	var n := 0
	for at: int in Tuning.kernel_root_plates_at:
		if kills >= at:
			n += 1
	return clampi(Tuning.kernel_root_plates_min + n, Tuning.kernel_root_plates_min, Tuning.kernel_root_plates_max)


## The LCD: 0000 up to the count over the entrance, then the count times its HP.
func label_value() -> int:
	if act == Act.ENTER:
		var u := 1.0 - _left / maxf(Tuning.kernel_root_entrance, 0.001)
		return clampi(roundi(count * clampf(u, 0.0, 1.0)), 0, 9999)
	return clampi(ceili(count * health.hp_ratio) if health.hp_ratio > 0.0 else 0, 0, 9999)


# --- damage ----------------------------------------------------------------------------------------

## Health.guard: nothing lands during the entrance; a standing plate soaks the hit.
func _guard(info: DamageInfo) -> bool:
	if _routed or info.faction != &"player":
		return false
	if act == Act.ENTER or act == Act.DEAD:
		return true
	if plates > 0:
		chip(info.amount)
		return true
	return false


## The front plate takes `amount`; at 0 it breaks off.
func chip(amount: float) -> void:
	if plates <= 0:
		return
	plate_left -= amount
	if plate_left <= 0.0:
		plates -= 1
		plates_broken += 1
		plate_left = Tuning.kernel_root_plate_hp
		var g := KernelFoe.game_of()
		if g != null:
			KitFx.play(g.world, "fx_poof", global_position + Vector2(0, 30), 14.0)


## An echo died (its kill chips the front plate, or the HP once the plates are gone).
func echo_down(e: Node) -> void:
	echoes.erase(e)
	echoes_killed += 1
	if plates > 0:
		chip(Tuning.kernel_root_echo_chip)
	else:
		_routed = true
		health.take(DamageInfo.make(Tuning.kernel_root_echo_chip, &"projectile", &"player", global_position))
		_routed = false


## The ripped frame was shot down: it snaps home, the boss staggers, the attack is gone.
func rip_down() -> void:
	rip = null
	rip_state = 2
	act = Act.STAGGER
	visual.telegraph = 0.0
	_left = Tuning.kernel_root_stagger
	var g := KernelFoe.game_of()
	if g != null:
		g.hud.map_ripped = false
		g.perch.say("GOT THE MAP BACK!", KitArt.BLOB_HAPPY)


func _on_died(_info: DamageInfo) -> void:
	act = Act.DEAD
	_unrip()
	for e in echoes:
		if is_instance_valid(e):
			e.queue_free()
	echoes.clear()


func _exit_tree() -> void:
	_unrip()


func _unrip() -> void:
	var g := KernelFoe.game_of()
	if g != null and g.hud != null:
		g.hud.map_ripped = false
	if is_instance_valid(rip):
		rip.queue_free()
	rip = null


# --- the tick --------------------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if act == Act.DEAD:
		return
	tick_n += 1
	_left -= delta
	var p := EnemyCommon.find_player(self)
	_move(delta, p)
	_tick_rip(delta, p)
	match act:
		Act.ENTER:
			if _left <= 0.0:
				act = Act.IDLE
				_left = Tuning.kernel_root_idle * 0.5
		Act.IDLE:
			visual.telegraph = 0.0
			if _left <= 0.0:
				_begin(ORDER[_cycle % ORDER.size()], p)
				_cycle += 1
		Act.ECHO_TELL:
			visual.telegraph = clampf(1.0 - _left / KernelFoe.ktell(Tuning.kernel_root_echo_tell), 0.05, 1.0)
			if _left <= 0.0:
				_spawn_echoes()
				_done(ECHOES)
		Act.RING_TELL:
			visual.telegraph = clampf(1.0 - _left / KernelFoe.ktell(Tuning.kernel_root_ring_tell), 0.05, 1.0)
			if _left <= 0.0:
				_fire_ring()
				_done(RING)
		Act.SLAM_TELL:
			visual.telegraph = clampf(1.0 - _left / Tuning.kernel_root_slam_tell, 0.05, 1.0)
			if _left <= 0.0:
				if p != null and slam_rect.has_point(p.global_position) and _hurt_player(p):
					slam_hits += 1
				var g := KernelFoe.game_of()
				if g != null:
					KitFx.play(g.world, "fx_poof", slam_rect.get_center(), 16.0)
				slam_rect = Rect2()
				_done(SLAM)
		Act.STAGGER:
			visual.telegraph = 0.0
			if _left <= 0.0:
				act = Act.IDLE
				_left = Tuning.kernel_root_idle
	# The minimap rip, once, at its HP mark (between attacks or during one: it is a side attack).
	if rip_state == 0 and act != Act.ENTER and health.hp_ratio <= Tuning.kernel_root_rip_at:
		_rip()
	_look()


func _done(what: StringName) -> void:
	attacks_done.append(what)
	visual.telegraph = 0.0
	act = Act.IDLE
	_left = Tuning.kernel_root_idle


func _begin(what: StringName, p: Node2D) -> void:
	tells_shown.append(what)
	var at := p.global_position if p != null else global_position + Vector2(0, 200)
	match what:
		ECHOES:
			act = Act.ECHO_TELL
			_left = KernelFoe.ktell(Tuning.kernel_root_echo_tell)
			spots.clear()
			var room := Tuning.kernel_root_echo_cap - _alive_echoes()
			var n := mini(Tuning.kernel_root_echo_wave, room)
			for i in n:
				var a := TAU * i / maxf(1.0, n) + 0.4 * _cycle
				spots.append(HeapFoe.inside(at + Vector2(cos(a), sin(a)) * Tuning.kernel_root_echo_r, 50.0))
			if spots.is_empty():
				_done(ECHOES)   # the cap is full: nothing comes
		RING:
			act = Act.RING_TELL
			_left = KernelFoe.ktell(Tuning.kernel_root_ring_tell)
			ring_gap = wrapf(ring_gap + Tuning.kernel_root_ring_turn, -PI, PI)
		SLAM:
			act = Act.SLAM_TELL
			_left = Tuning.kernel_root_slam_tell
			var dir := (at - global_position)
			var reach := minf(dir.length(), Tuning.kernel_root_slam_reach)
			var c := global_position + dir.normalized() * reach if dir != Vector2.ZERO else global_position + Vector2(0, reach)
			var size: Vector2 = Tuning.kernel_root_slam_size
			slam_rect = _in_floor(Rect2(c - size / 2.0, size))


func _alive_echoes() -> int:
	var n := 0
	for e in echoes:
		if is_instance_valid(e) and not e.is_queued_for_deletion():
			n += 1
	return n


func _spawn_echoes() -> void:
	for i in spots.size():
		var look := echo_kinds[i % echo_kinds.size()]
		var e := KernelFoes.spawn("ghost", spots[i], {&"echo_look": look, &"root": self})
		if e != null:
			echoes.append(e)
	spots.clear()


func _fire_ring() -> void:
	var n := Tuning.kernel_root_ring_n
	var holes := [0, n / 2]
	for i in n:
		var skip := false
		for h: int in holes:
			if absi(i - h) <= Tuning.kernel_root_ring_hole / 2 or absi(i - h - n) <= Tuning.kernel_root_ring_hole / 2:
				skip = true
		if skip:
			continue
		var a := ring_gap + TAU * i / n
		KernelFoe.shard_at(global_position, Vector2(cos(a), sin(a)), Tuning.kernel_root_ring_speed, 60.0)


func _hurt_player(p: Node2D) -> bool:
	var pm := Component.find(p, Mover) as Mover
	if pm != null and pm.is_airborne():
		return false
	var hp := Component.find(p, Health) as Health
	return hp != null and hp.take(DamageInfo.make(1.0, &"contact", &"enemy", global_position))


## A rectangle kept inside the floor.
static func _in_floor(r: Rect2) -> Rect2:
	var f := StageRoom.floor_rect().grow(-8.0)
	var pos := r.position.clamp(f.position, f.end - r.size)
	return Rect2(pos, r.size)


# --- the minimap rip -------------------------------------------------------------------------------

func _rip() -> void:
	rip_state = 1
	attacks_done.append(RIP)
	tells_shown.append(RIP)
	seam_step = 0
	seam_burn = false
	seam_left = KernelFoe.ktell(Tuning.kernel_root_seam_tell)
	rip = KernelFoes.spawn("rip", global_position + Tuning.kernel_root_rip_off, {&"root": self})
	var g := KernelFoe.game_of()
	if g != null:
		g.hud.map_ripped = true
		g.perch.say("IT TORE THE MAP OUT! SHOOT IT BACK!", KitArt.BLOB_SURPRISED)


## The seam's 3 x 3 cells (world rects), centred on the floor.
static func seam_cells() -> Array[Rect2]:
	var out: Array[Rect2] = []
	var c := StageRoom.floor_rect().get_center()
	var s := Tuning.kernel_root_seam_cell
	for i in 9:
		out.append(Rect2(c + Vector2((i % 3) - 1.5, (i / 3) - 1.5) * s, Vector2(s, s)))
	return out


func _tick_rip(delta: float, p: Node2D) -> void:
	if rip_state != 1:
		return
	if is_instance_valid(rip):
		(rip as Node2D).global_position = global_position + Tuning.kernel_root_rip_off
	seam_left -= delta
	if seam_left > 0.0:
		if seam_burn and p != null and seam_cells()[SEAM_ORDER[seam_step]].has_point(p.global_position):
			if _hurt_player(p):
				seam_hits += 1
		return
	if not seam_burn:
		seam_burn = true
		seam_left = Tuning.kernel_root_seam_burn
	else:
		seam_burn = false
		seam_step = (seam_step + 1) % SEAM_ORDER.size()
		seam_left = KernelFoe.ktell(Tuning.kernel_root_seam_tell)


# --- movement ---------------------------------------------------------------------------------------

## It drifts to a post in the upper half of the room, on the far side from the player; smooth
## (velocity eased toward the wish, at most kernel_root_speed), held in by the walls.
func _move(delta: float, p: Node2D) -> void:
	var f := StageRoom.floor_rect()
	var half := HALF
	var lo := f.position + half + Vector2(8, 8)
	var hi := f.end - half - Vector2(8, 8)
	if act == Act.IDLE or act == Act.ENTER or act == Act.STAGGER:
		var px := p.global_position.x if p != null else f.get_center().x
		var want_x := f.get_center().x - (px - f.get_center().x) * 0.5
		_post = Vector2(want_x, f.position.y + f.size.y * 0.32).clamp(lo, hi)
	var want := (_post - global_position)
	var v := want.limit_length(Tuning.kernel_root_speed) if want.length() > 4.0 else Vector2.ZERO
	if act == Act.STAGGER or act == Act.SLAM_TELL:
		v = Vector2.ZERO
	velocity = velocity.move_toward(v, Tuning.kernel_root_accel * delta)
	move_and_slide()
	global_position = global_position.clamp(lo, hi)


func _look() -> void:
	card_look = "root"


# --- sound ----------------------------------------------------------------------------------------

## CardSound: it tells now (the VIRUS's tell sounds its attacks borrow).
func telling() -> bool:
	return act == Act.ECHO_TELL or act == Act.RING_TELL or act == Act.SLAM_TELL


## The VIRUS's sounds its attacks borrow (CardSound: boss_tell_<x>, boss_fire_<x>).
func sound_of(what: StringName) -> String:
	match what:
		RING:
			return "ring"
		SLAM:
			return "charge"
	return "corrupt"


var attack: String:
	get:
		match act:
			Act.RING_TELL:
				return "ring"
			Act.SLAM_TELL:
				return "charge"
			Act.ECHO_TELL:
				return "corrupt"
		return ""


# --- marks ------------------------------------------------------------------------------------------

func heap_marks() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	match act:
		Act.ECHO_TELL:
			for s in spots:
				out.append({"kind": "spot", "at": s})
		Act.RING_TELL:
			out.append({"kind": "inbars", "at": global_position, "r": 110.0, "u": visual.telegraph})
		Act.SLAM_TELL:
			out.append({"kind": "rect", "rect": slam_rect, "u": visual.telegraph})
	if rip_state == 1:
		var cells := seam_cells()
		out.append({"kind": "seam", "cells": cells, "lit": SEAM_ORDER[seam_step], "burn": seam_burn,
			"u": 1.0 - seam_left / maxf(KernelFoe.ktell(Tuning.kernel_root_seam_tell), 0.01)})
		if is_instance_valid(rip):
			out.append({"kind": "beam", "from": global_position + Vector2(0, -60), "to": (rip as Node2D).global_position, "u": 1.0})
	return out


func card_tells() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for m in heap_marks():
		match String(m["kind"]):
			"spot":
				out.append({"kind": "spot", "at": m["at"]})
			"rect":
				var r: Rect2 = m["rect"]
				out.append({"kind": "zone", "at": r.get_center(), "r": minf(r.size.x, r.size.y) * 0.5})
	return out
