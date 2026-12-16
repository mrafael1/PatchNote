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
## PHASE 2, COPY (66-33%, Tuning.kernel_root_phase2): SCAN (Tuning.kernel_root_scan, no lock), a red
##   scanline runs down the player's tower; then its chest bays fill with red-pinned copies of the
##   card's chips, read in bay order (PLAN 0.17: the bays are positional), one per bay of its 4; an
##   empty bay copies the gun in hand. It uses them in bay order, one attack per copy by TAG
##   (CardModules.tag_of; BY_TAG), always at 1.0 strength. A copy in use pops its icon over its head
##   and red static on the player's matching bay for Tuning.kernel_root_copy_pop s: the modules keep
##   working. Each copy is a weak point (Tuning.kernel_root_copy_hp of its HP, hits on it hurt the
##   boss too): broken, that attack is gone, the bay flashes mint, Blob "GOT THAT ONE BACK.".
##   With every copy broken it falls back on the TALLY RING and the CARD SLAM.
## PHASE 3, ROOT ACCESS (33-0%, Tuning.kernel_root_phase3): the casing cracks off (Tuning.
##   kernel_root_crack s, no attack; the copies left go with it) and leaves a smaller, faster core
##   with a scrap of the label. A GRAVITY BUG with no cap starts (CardGame.start_gravity(-1)); the
##   core floats toward the wall opposite the pull. CORRUPT every Tuning.kernel_root_corrupt_every:
##   one bay goes off (GameCard.knock_offline, one at a time, Tuning.kernel_root_corrupt_s) and a
##   corrupted pixel flies out of the tower side; shot or touched, the bay is back at once. It
##   keeps its first copied attack, its tells and rests times Tuning.kernel_root_core_fast.
## THE END: the label reads 0000, the eye closes and the card ejects like a chip (CardGame:
##   BossDeath.eject); the echoes turn to bits; Blob "PATCHED. ...SHIP IT."; no module offer: the
##   run ends as v1.0 (CardGame.shipped, the end screen).
## Movement: it drifts to a post in the upper half, away from the player, at most
## Tuning.kernel_root_speed, through move_and_slide (the walls and the room's blocks hold it).

enum Act { ENTER, IDLE, ECHO_TELL, RING_TELL, SLAM_TELL, STAGGER, DEAD, SCAN, COPY_TELL, STREAM, BLINK, CRACK }

const ECHOES := &"echoes"
const RING := &"ring"
const SLAM := &"slam"
const RIP := &"rip"
const ORDER: Array[StringName] = [ECHOES, RING, SLAM]
## M81c: phase 2 and 3's names (tells_shown / attacks_done).
const SCAN_A := &"scan"
const CRACK_A := &"crack"
const CORRUPT := &"corrupt"
## The copies, one attack per tag (v15 4.5's table); an empty bay copies the gun in hand (VOLLEY).
const PHISH := &"phish"
const RANK_UP := &"rank_up"
const STREAM_A := &"stream"
const FIELD := &"slow_field"
const BLINK_A := &"blink"
const CALL := &"call"
const REWIRE := &"rewire"
const MUTATE := &"mutate"
const VOLLEY := &"volley"
const BY_TAG := {"LOOT": PHISH, "FORGE": RANK_UP, "CONTROL": STREAM_A, "TIME": FIELD, "MOVE": BLINK_A,
	"RISK": CALL, "MAP": REWIRE, "CHAOS": MUTATE}
const ORDER2: Array[StringName] = [RING, SLAM]   ## phase 2 once every copy is broken
## Its 4 chest bays (world px from its centre; art bays of KitRoot.root, 2 x 2).
const CHEST: Array[Vector2] = [Vector2(-39, -12), Vector2(33, -12), Vector2(-39, 33), Vector2(33, 33)]
const CORE_HALF := Vector2(51, 45)     ## phase 3: the core's half box
const TILE := 48.0                     ## REWIRE: a wall steps in one tile (16 art px)
const MUTATE_DANGER := 2               ## the RUSH rule's danger (Mutation.DANGER), red bars on its rim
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
# M81c: phase 2 and 3.
var copies: Array[Dictionary] = []     ## {bay, id, tag, attack, chip, broken}, bay order
var copies_broken := 0
var copy_now := {}                     ## the copy telling or in use ({} none)
var copy_pop := 0.0                    ## its icon over the head / the bay's red static, seconds left
var first_copy := {}                   ## phase 3 keeps this one (the first in bay order)
var rank_pips := 0                     ## FORGE: +1 shot a volley each
var phish: Array[Vector2] = []         ## LOOT: the fake bits told
var phish_hits := 0
var stream_left := 0.0                 ## CONTROL: the stream running
var stream_shots := 0
var field_spots: Array[Vector2] = []   ## TIME: the bubbles (told, then on for field_left)
var field_left := 0.0
var blink_to := Vector2.ZERO           ## MOVE: the X it blinks to...
var boom_at := Vector2.INF             ## ...and the spot it left (INF: none)
var boom_left := 0.0
var boom_hits := 0
var call_at := Vector2.ZERO            ## RISK: where the champion echo comes
var champ: Node = null
var wall_state := 0                    ## MAP: 0 none, 1 the WALL BARs fill, 2 the walls stepped in
var wall_left := 0.0
var rush_left := 0.0                   ## CHAOS: the RUSH rule's time left
var core := false                      ## phase 3: the casing is off
var half := HALF
var corrupt_left := 0.0
var corrupt_bay := -1                  ## the bay CORRUPT holds off (-1 none)
var corrupts := 0
var restores := 0                      ## bays won back by the pixel
var pixel: Node = null
var _left := 0.0
var _cycle := 0
var _copy_i := 0
var _corrupt_next := 0
var _tell_full := 1.0
var _aim := 0.0
var _stream_next := 0.0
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
	# M81c: a shot that lands on a copy's bay hits the copy (its own guard passes it on to here).
	var c := _copy_at(info.pos)
	if c != null:
		(Component.find(c, Health) as Health).take(info)
		return true
	if plates > 0:
		chip(info.amount)
		return true
	return false


## The live copy whose chest bay holds `at` (null none).
func _copy_at(at: Vector2) -> Node:
	if at == Vector2.ZERO:
		return null
	for c: Dictionary in copies:
		var n: Variant = c["chip"]
		if not bool(c["broken"]) and is_instance_valid(n) and not (n as Node).is_queued_for_deletion():
			if absf(at.x - (n as Node2D).global_position.x) <= 27.0 and absf(at.y - (n as Node2D).global_position.y) <= 18.0:
				return n
	return null


## M81c: a copy was hit for `amount`: the boss takes it too (a standing plate soaks it first).
func copy_hit(amount: float) -> void:
	if act == Act.DEAD:
		return
	if plates > 0:
		chip(amount)
		return
	_routed = true
	health.take(DamageInfo.make(amount, &"projectile", &"player", global_position))
	_routed = false


## M81c: a copy broke: its attack is gone, the player's bay flashes mint, Blob says so.
func copy_down(n: Node) -> void:
	for c: Dictionary in copies:
		if is_same(c["chip"], n) and not bool(c["broken"]):
			c["broken"] = true
			copies_broken += 1
			if StringName(c["attack"]) == RANK_UP:
				rank_pips = 0   # FORGE: breaking the chip clears the pips
			var g := KernelFoe.game_of()
			if g != null:
				if g.offline_veil != null and int(c["bay"]) >= 0:
					g.offline_veil.pop(int(c["bay"]))
				KitFx.play(g.world, "fx_poof", (n as Node2D).global_position, 10.0)
				if act != Act.DEAD:
					g.perch.say("GOT THAT ONE BACK.", KitArt.BLOB_HAPPY)
			if is_same(copy_now.get("chip"), n) and act == Act.COPY_TELL:
				_drop_tell()
				_done(StringName(c["attack"]))
			return


## M81c: the corrupted pixel was shot or touched: the bay is back at once.
func pixel_back(n: Node) -> void:
	if n != pixel:
		return
	pixel = null
	var g := KernelFoe.game_of()
	if corrupt_bay >= 0 and g != null and g.card.restore(corrupt_bay):
		restores += 1
		if g.offline_veil != null:
			g.offline_veil.pop(corrupt_bay)
		g.perch.say("FIXED IT!", KitArt.BLOB_HAPPY)
	corrupt_bay = -1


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
	# M145.2: no stagger while ROOT changes phase (SCAN or CRACK): it would skip _copy_in or _shed.
	if act != Act.SCAN and act != Act.CRACK and act != Act.DEAD:
		_drop_tell()
		act = Act.STAGGER
		visual.telegraph = 0.0
		_left = Tuning.kernel_root_stagger
	var g := KernelFoe.game_of()
	if g != null:
		g.hud.map_ripped = false
		g.perch.say("GOT THE MAP BACK!", KitArt.BLOB_HAPPY)


func _on_died(_info: DamageInfo) -> void:
	act = Act.DEAD
	card_look = end_look()
	visual.telegraph = 0.0
	_unrip()
	_end_side()
	for e in echoes:
		if is_instance_valid(e):
			e.queue_free()
	echoes.clear()
	queue_free()   # M81c: the body goes (the run ejects its last frame); it lingered before


## The frame the end ejects: the eye closed (the casing, or the core in phase 3).
func end_look() -> String:
	return "core_off" if core else "root_off"


## Everything phase 2 and 3 left on: the copies, the pixel and its bay, the walls, the gravity,
## the tower's scanline and static.
func _end_side() -> void:
	for c: Dictionary in copies:
		if is_instance_valid(c["chip"]):
			(c["chip"] as Node).queue_free()
	if is_instance_valid(pixel):
		pixel.queue_free()
	pixel = null
	var g := KernelFoe.game_of()
	if g != null:
		if corrupt_bay >= 0 and g.card != null:
			g.card.restore(corrupt_bay)
		if core:
			g.call(&"_end_gravity")
		if g.offline_veil != null:
			g.offline_veil.scan_u = -1.0
			g.offline_veil.copy_bay = -1
	corrupt_bay = -1
	wall_state = 0
	field_left = 0.0


func _exit_tree() -> void:
	_unrip()
	if act != Act.DEAD:
		_end_side()


func _unrip() -> void:
	var g := KernelFoe.game_of()
	if g != null and g.hud != null:
		g.hud.map_ripped = false
	if is_instance_valid(rip):
		rip.queue_free()
	rip = null


## M79d (EnemyCommon.targetable): no target while it rolls its label in or once it is dead.
func targetable() -> bool:
	return act != Act.ENTER and act != Act.DEAD


# --- the tick --------------------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if act == Act.DEAD:
		return
	tick_n += 1
	_left -= delta
	var p := EnemyCommon.find_player(self)
	_move(delta, p)
	_tick_rip(delta, p)
	_tick_side(delta, p)
	_check_phase()
	match act:
		Act.ENTER:
			if _left <= 0.0:
				act = Act.IDLE
				_left = Tuning.kernel_root_idle * 0.5
		Act.IDLE:
			visual.telegraph = 0.0
			if _left <= 0.0:
				_next(p)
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
				_left = _rest()
		Act.SCAN:
			visual.telegraph = 0.0
			_scan_line(clampf(1.0 - _left / maxf(Tuning.kernel_root_scan, 0.01), 0.0, 1.0))
			if _left <= 0.0:
				_scan_line(-1.0)
				_copy_in()
				_done(SCAN_A)
		Act.COPY_TELL:
			visual.telegraph = clampf(1.0 - _left / maxf(_tell_full, 0.01), 0.05, 1.0)
			if _left <= 0.0:
				_use_copy(p)
		Act.STREAM:
			_tick_stream(delta)
		Act.BLINK:
			if global_position.distance_to(blink_to) < 8.0 or _left <= 0.0:
				_done(BLINK_A)
		Act.CRACK:
			visual.telegraph = 0.0
			if _left <= 0.0:
				_shed()
	# The minimap rip, once, at its HP mark (between attacks or during one: it is a side attack).
	if rip_state == 0 and act != Act.ENTER and health.hp_ratio <= Tuning.kernel_root_rip_at:
		_rip()
	_look()


func _done(what: StringName) -> void:
	attacks_done.append(what)
	visual.telegraph = 0.0
	act = Act.IDLE
	_left = _rest()


## The rest between two attacks (CHAOS's RUSH and the core cut it).
func _rest() -> float:
	var r := Tuning.kernel_root_idle
	if rush_left > 0.0:
		r *= Tuning.kernel_root_rush_mult
	if core:
		r *= Tuning.kernel_root_core_fast
	return r


## The next attack: phase 1's fixed order; phase 2's copies in bay order (the ring and the slam
## once all are broken); phase 3 its first copy, faster.
func _next(p: Node2D) -> void:
	match phase:
		1:
			_begin(ORDER[_cycle % ORDER.size()], p)
			_cycle += 1
		2:
			var c := _next_copy()
			if c.is_empty():
				_begin(ORDER2[_cycle % ORDER2.size()], p)
				_cycle += 1
			else:
				_begin_copy(c, p)
		_:
			var c3 := first_copy.duplicate()
			if StringName(c3["attack"]) == CALL and is_instance_valid(champ) and not champ.is_queued_for_deletion():
				c3["attack"] = VOLLEY   # one champion at a time
			_begin_copy(c3, p)


## Phase changes at their HP marks (never in the entrance; mid-attack the tell is dropped).
func _check_phase() -> void:
	if act == Act.ENTER or act == Act.DEAD:
		return
	if phase == 1 and health.hp_ratio <= Tuning.kernel_root_phase2:
		_enter(2)
	elif phase == 2 and health.hp_ratio <= Tuning.kernel_root_phase3:
		_enter(3)


func _enter(n: int) -> void:
	_drop_tell()
	phase = n
	visual.telegraph = 0.0
	var g := KernelFoe.game_of()
	if n == 2:
		phase_mark = Tuning.kernel_root_phase3
		act = Act.SCAN
		_left = Tuning.kernel_root_scan
		tells_shown.append(SCAN_A)
		if g != null:
			g.perch.say("IT'S READING MY CARD!", KitArt.BLOB_SURPRISED)
		return
	phase_mark = 0.0
	act = Act.CRACK
	_left = Tuning.kernel_root_crack
	tells_shown.append(CRACK_A)
	_scan_line(-1.0)
	if first_copy.is_empty():
		var plan := copy_plan()
		first_copy = plan[0]
	for c: Dictionary in copies:   # the copies left crack off with the casing
		if is_instance_valid(c["chip"]):
			(c["chip"] as Node).queue_free()
		c["chip"] = null
	if g != null:
		KitFx.play(g.world, "fx_poof", global_position, 22.0)
		g.perch.say("THE CASE CRACKED OFF! THAT'S ROOT ITSELF!", KitArt.BLOB_SURPRISED)


## Phase 3: the core is out. Smaller (its box, its sprite), the gravity bug with no cap, CORRUPT.
func _shed() -> void:
	core = true
	card_look = "root_core"
	half = CORE_HALF
	kit_ground = KitRoot.CORE_H * 1.5
	kit_hit = Rect2(-KitRoot.CORE_W * 1.5, -KitRoot.CORE_H * 1.5, KitRoot.CORE_W * 3.0, KitRoot.CORE_H * 3.0)
	var cs := get_node_or_null(^"CollisionShape2D") as CollisionShape2D
	if cs != null:
		var shape := RectangleShape2D.new()
		shape.size = CORE_HALF * 2.0
		cs.shape = shape
	var kit := get_node_or_null(^"Kit")
	if kit != null:
		kit.set(&"ground", kit_ground)
		kit.set(&"hit", kit_hit)
	corrupt_left = Tuning.kernel_root_corrupt_every * 0.5
	var g := KernelFoe.game_of()
	if g != null:
		g.start_gravity(-1)
	act = Act.IDLE
	_left = _rest() * 0.5


## Whatever was being told stops (a phase change, a copy broken while telling).
func _drop_tell() -> void:
	spots.clear()
	slam_rect = Rect2()
	phish.clear()
	stream_left = 0.0
	if wall_state == 1:
		wall_state = 0
	if field_left <= 0.0:
		field_spots.clear()
	copy_now = {}
	velocity = Vector2.ZERO if act == Act.BLINK else velocity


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


# --- phase 2: the copies ---------------------------------------------------------------------------

## What ROOT copies off the card, in bay order (PLAN 0.17: the bays are positional): one copy per
## bay of its 4 (the card's first 4 bays), the slotted module's TAG (CardModules.tag_of); an empty
## bay copies the gun in hand ("GUN", VOLLEY). Never empty.
func copy_plan() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var g := KernelFoe.game_of()
	var card: GameCard = g.card if g != null else null
	var n := mini(CHEST.size(), card.size()) if card != null else 0
	for i in n:
		var m := card.at(i)
		var id := m.id if m != null else ""
		var tag := CardModules.tag_of(id) if id != "" else "GUN"
		out.append({"bay": i, "id": id, "tag": tag, "attack": BY_TAG.get(tag, VOLLEY), "chip": null, "broken": false})
	if out.is_empty():
		out.append({"bay": -1, "id": "", "tag": "GUN", "attack": VOLLEY, "chip": null, "broken": false})
	return out


## SCAN ends: the chest bays fill with the copies (weak points ROOT carries).
func _copy_in() -> void:
	copies = copy_plan()
	_copy_i = 0
	for k in copies.size():
		var c: Dictionary = copies[k]
		c["chip"] = KernelFoes.spawn("rcopy", global_position + CHEST[k], {&"root": self, &"tag": String(c["tag"]), &"slot": k})
	var f: Dictionary = copies[0].duplicate()
	f["chip"] = null
	first_copy = f
	var g := KernelFoe.game_of()
	if g != null:
		g.perch.say("IT COPIED MY CHIPS! BREAK THEM OFF!", KitArt.BLOB_SURPRISED)


## The next live copy in bay order ({} when all are broken).
func _next_copy() -> Dictionary:
	for j in copies.size():
		var i := (_copy_i + j) % copies.size()
		if not bool(copies[i]["broken"]):
			_copy_i = i + 1
			return copies[i]
	return {}


func _begin_copy(c: Dictionary, p: Node2D) -> void:
	copy_now = c
	var what := StringName(c["attack"])
	tells_shown.append(what)
	act = Act.COPY_TELL
	var fast := Tuning.kernel_root_core_fast if core else 1.0
	_tell_full = KernelFoe.ktell(Tuning.kernel_root_copy_tell) * fast
	var at := p.global_position if p != null else global_position + Vector2(0, 200)
	_aim = (at - global_position).angle()
	match what:
		PHISH:
			_tell_full = Tuning.kernel_root_phish_s * fast
			phish.clear()
			phish.append(HeapFoe.inside(at, 40.0))
			for i in Tuning.kernel_root_phish_n - 1:
				var a := TAU * i / maxf(1.0, Tuning.kernel_root_phish_n - 1) + 0.5 * _cycle
				phish.append(HeapFoe.inside(at + Vector2(cos(a), sin(a)) * 96.0, 40.0))
		FIELD:
			field_spots.clear()
			var side := Vector2(cos(_aim), sin(_aim)).orthogonal() * 130.0
			field_spots.append(HeapFoe.inside(at, 60.0))
			field_spots.append(HeapFoe.inside(at + side, 60.0))
		BLINK_A:
			var from_p := (global_position - at)
			var dir := from_p.normalized() if from_p.length() > 1.0 else Vector2.UP
			blink_to = _in_arena(at + dir * 170.0)
		CALL:
			call_at = HeapFoe.inside(at + Vector2(cos(_aim + 2.0), sin(_aim + 2.0)) * 120.0, 50.0)
		REWIRE:
			wall_state = 1
			_tell_full = Tuning.kernel_root_wall_bar * fast
	_left = _tell_full
	_cycle += 1


## The told copy goes off: its icon over the head and the bay's red static for a moment.
func _use_copy(p: Node2D) -> void:
	var what := StringName(copy_now.get("attack", VOLLEY))
	copy_pop = Tuning.kernel_root_copy_pop
	var g := KernelFoe.game_of()
	if g != null and g.offline_veil != null:
		g.offline_veil.copy_bay = int(copy_now.get("bay", -1))
	match what:
		PHISH:
			for s2 in phish:
				if g != null:
					KitFx.play(g.world, "fx_poof", s2, 10.0)
				if p != null and p.global_position.distance_to(s2) <= Tuning.kernel_root_phish_r and _hurt_player(p):
					phish_hits += 1
			phish.clear()
		RANK_UP:
			rank_pips = mini(rank_pips + 1, Tuning.kernel_root_rank_max)
			_volley(Tuning.kernel_root_volley + rank_pips)
		VOLLEY:
			_volley(Tuning.kernel_root_volley)
		STREAM_A:
			act = Act.STREAM
			stream_left = Tuning.kernel_root_stream_s
			_stream_next = 0.0
			visual.telegraph = 0.0
			return
		FIELD:
			field_left = Tuning.kernel_root_field_s
		BLINK_A:
			boom_at = global_position
			boom_left = Tuning.kernel_root_blink_boom
			act = Act.BLINK
			_left = 1.2
			visual.telegraph = 0.0
			return
		CALL:
			var look: String = echo_kinds[0] if not echo_kinds.is_empty() else "beetle"
			champ = KernelFoes.spawn("ghost", call_at, {&"echo_look": look, &"root": self, &"champion": true})
		REWIRE:
			wall_state = 2
			wall_left = Tuning.kernel_root_wall_s
		MUTATE:
			rush_left = Tuning.kernel_root_rush_s
	_done(what)


## A volley of `n` shards aimed at the player (FORGE's, the gun copy's).
func _volley(n: int) -> void:
	for i in n:
		var a := _aim + (i - (n - 1) / 2.0) * Tuning.kernel_root_volley_spread
		KernelFoe.shard_at(global_position, Vector2(cos(a), sin(a)), Tuning.kernel_root_volley_speed, 60.0)


## CONTROL's STREAM: one line of shards sweeping across the player (never a fan at once).
func stream_angle() -> float:
	var u := clampf(1.0 - stream_left / maxf(Tuning.kernel_root_stream_s, 0.01), 0.0, 1.0)
	return _aim - Tuning.kernel_root_stream_sweep / 2.0 + Tuning.kernel_root_stream_sweep * u


func _tick_stream(delta: float) -> void:
	stream_left -= delta
	_stream_next -= delta
	if _stream_next <= 0.0:
		_stream_next += Tuning.kernel_root_stream_dt
		var a := stream_angle()
		KernelFoe.shard_at(global_position, Vector2(cos(a), sin(a)), Tuning.kernel_root_ring_speed, 60.0)
		stream_shots += 1
	if stream_left <= 0.0:
		stream_left = 0.0
		_done(STREAM_A)


## TIME's bubbles: HeapMarks slows the player inside one (Tuning.heap_leak_slow, a dash ignores it).
func in_puddle(at: Vector2) -> bool:
	if field_left <= 0.0:
		return false
	for f in field_spots:
		if at.distance_to(f) <= Tuning.kernel_root_field_r:
			return true
	return false


## MAP's REWIRE: the floor with the two side walls stepped in a tile.
func arena() -> Rect2:
	var f := StageRoom.floor_rect()
	if wall_state == 2:
		return f.grow_individual(-TILE, 0.0, -TILE, 0.0)
	return f


## The walls stepped in (world rects; empty when they are home).
func wall_rects() -> Array[Rect2]:
	var out: Array[Rect2] = []
	var f := StageRoom.floor_rect()
	if wall_state >= 1:
		out.append(Rect2(f.position, Vector2(TILE, f.size.y)))
		out.append(Rect2(Vector2(f.end.x - TILE, f.position.y), Vector2(TILE, f.size.y)))
	return out


## A point its body can stand on (inside the arena by its half box).
func _in_arena(pt: Vector2) -> Vector2:
	var f := arena()
	return pt.clamp(f.position + half + Vector2(8, 8), f.end - half - Vector2(8, 8))


## What runs beside the attacks: the copies ride its chest, the icon's moment, the bubbles, the
## blink's blast, the walls, the rush, CORRUPT.
func _tick_side(delta: float, p: Node2D) -> void:
	for k in copies.size():
		var n: Variant = copies[k]["chip"]
		if is_instance_valid(n) and not (n as Node).is_queued_for_deletion():
			(n as Node2D).global_position = global_position + CHEST[k]
	var g := KernelFoe.game_of()
	if copy_pop > 0.0:
		copy_pop -= delta
		if copy_pop <= 0.0 and g != null and g.offline_veil != null:
			g.offline_veil.copy_bay = -1
	if field_left > 0.0:
		field_left -= delta
		if field_left <= 0.0:
			field_spots.clear()
	if boom_left > 0.0:
		boom_left -= delta
		if boom_left <= 0.0:
			if g != null:
				KitFx.play(g.world, "fx_poof", boom_at, 18.0)
			if p != null and p.global_position.distance_to(boom_at) <= Tuning.kernel_root_boom_r and _hurt_player(p):
				boom_hits += 1
			boom_at = Vector2.INF
	if wall_state == 2:
		wall_left -= delta
		if p != null:
			var a := arena().grow(-18.0)
			p.global_position.x = clampf(p.global_position.x, a.position.x, a.end.x)
		if wall_left <= 0.0:
			wall_state = 0
	rush_left = maxf(0.0, rush_left - delta)
	if core:
		_tick_corrupt(delta, g)


## CORRUPT: every Tuning.kernel_root_corrupt_every one filled bay (bay order, the next one each time)
## goes off for Tuning.kernel_root_corrupt_s and a pixel flies out of the tower side. One at a time.
func _tick_corrupt(delta: float, g: CardGame) -> void:
	if g == null or g.card == null:
		return
	if corrupt_bay >= 0 and not g.card.is_offline(corrupt_bay):
		corrupt_bay = -1   # it came back by itself: the pixel goes
		if is_instance_valid(pixel):
			pixel.queue_free()
		pixel = null
	corrupt_left -= delta
	if corrupt_left > 0.0:
		return
	corrupt_left = Tuning.kernel_root_corrupt_every
	if corrupt_bay >= 0:
		return
	var n := g.card.size()
	for j in n:
		var i := (_corrupt_next + j) % maxi(n, 1)
		if g.card.at(i) != null and not g.card.is_offline(i) and g.card.knock_offline(i, Tuning.kernel_root_corrupt_s):
			corrupt_bay = i
			_corrupt_next = i + 1
			corrupts += 1
			attacks_done.append(CORRUPT)
			var f := StageRoom.floor_rect()
			var from_p := Vector2(f.position.x + 30.0, f.get_center().y)
			var to := Vector2(f.position.x + f.size.x * 0.3, f.get_center().y + [-90.0, 0.0, 90.0][corrupts % 3])
			pixel = KernelFoes.spawn("kpixel", from_p, {&"root": self, &"target": to})
			g.perch.say("IT CORRUPTED A CHIP! GET THAT PIXEL!", KitArt.BLOB_SURPRISED)
			return


## SCAN's scanline on the tower (-1: off).
func _scan_line(u: float) -> void:
	var g := KernelFoe.game_of()
	if g != null and g.offline_veil != null:
		g.offline_veil.scan_u = u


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
	var f := arena()
	var lo := f.position + half + Vector2(8, 8)   # where it aims (REWIRE's walls in: the arena)
	var hi := f.end - half - Vector2(8, 8)
	var fl := StageRoom.floor_rect()              # where it is held (the floor: never a jump)
	var hard_lo := fl.position + half + Vector2(8, 8)
	var hard_hi := fl.end - half - Vector2(8, 8)
	var speed := Tuning.kernel_root_core_speed if core else Tuning.kernel_root_speed
	if act == Act.BLINK:
		# MOVE's BLINK: a dash to the X (fast, still a glide: never a jump).
		var to := blink_to - global_position
		velocity = to.limit_length(Tuning.kernel_root_blink_speed)
		if to.length() < Tuning.kernel_root_blink_speed / 60.0:
			velocity = to * 60.0
		move_and_slide()
		global_position = global_position.clamp(hard_lo, hard_hi)
		if global_position.distance_to(blink_to) < 8.0:
			velocity = Vector2.ZERO
		return
	if core:
		# Phase 3: the core floats toward the wall opposite the gravity's (the room's middle, calm).
		var gb := _gravity()
		var c := f.get_center()
		if gb != null and gb.dir != Vector2.ZERO:
			_post = (c - gb.dir * Vector2(f.size.x * 0.36, f.size.y * 0.32)).clamp(lo, hi)
		elif act == Act.IDLE or act == Act.CRACK:
			var px0 := p.global_position.x if p != null else c.x
			_post = Vector2(c.x - (px0 - c.x) * 0.5, f.position.y + f.size.y * 0.3).clamp(lo, hi)
	elif act == Act.IDLE or act == Act.ENTER or act == Act.STAGGER or act == Act.SCAN:
		var px := p.global_position.x if p != null else f.get_center().x
		var want_x := f.get_center().x - (px - f.get_center().x) * 0.5
		_post = Vector2(want_x, f.position.y + f.size.y * 0.32).clamp(lo, hi)
	var want := (_post.clamp(lo, hi) - global_position)
	var v := want.limit_length(speed) if want.length() > 4.0 else Vector2.ZERO
	if act == Act.STAGGER or act == Act.SLAM_TELL or act == Act.CRACK:
		v = Vector2.ZERO
	velocity = velocity.move_toward(v, Tuning.kernel_root_accel * (2.0 if core else 1.0) * delta)
	move_and_slide()
	global_position = global_position.clamp(hard_lo, hard_hi)


func _gravity() -> GravityBug:
	var g := KernelFoe.game_of()
	return g.gravity_bug if g != null and is_instance_valid(g.gravity_bug) else null


func _look() -> void:
	if act != Act.DEAD:
		card_look = "root_core" if core else "root"


# --- sound ----------------------------------------------------------------------------------------

## CardSound: it tells now (the VIRUS's tell sounds its attacks borrow).
func telling() -> bool:
	return act == Act.ECHO_TELL or act == Act.RING_TELL or act == Act.SLAM_TELL or act == Act.COPY_TELL


## The VIRUS's sounds its attacks borrow (CardSound: boss_tell_<x>, boss_fire_<x>).
func sound_of(what: StringName) -> String:
	match what:
		RING, VOLLEY, RANK_UP, STREAM_A:
			return "ring"
		SLAM, BLINK_A, REWIRE:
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
			Act.COPY_TELL:
				return sound_of(StringName(copy_now.get("attack", VOLLEY)))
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
		Act.COPY_TELL:
			_copy_marks(out)
		Act.STREAM:
			var sa := stream_angle()
			out.append({"kind": "lane", "from": global_position, "to": global_position + Vector2(cos(sa), sin(sa)) * 420.0, "u": 1.0})
		Act.BLINK:
			out.append({"kind": "x", "at": blink_to})
	if field_left > 0.0:
		for f in field_spots:
			out.append({"kind": "field", "at": f, "r": Tuning.kernel_root_field_r})
	if boom_at != Vector2.INF:
		out.append({"kind": "zone", "at": boom_at, "r": Tuning.kernel_root_boom_r})
	if wall_state == 2:
		for r in wall_rects():
			out.append({"kind": "wall", "rect": r})
	if rip_state == 1:
		var cells := seam_cells()
		out.append({"kind": "seam", "cells": cells, "lit": SEAM_ORDER[seam_step], "burn": seam_burn,
			"u": 1.0 - seam_left / maxf(KernelFoe.ktell(Tuning.kernel_root_seam_tell), 0.01)})
		if is_instance_valid(rip):
			out.append({"kind": "beam", "from": global_position + Vector2(0, -60), "to": (rip as Node2D).global_position, "u": 1.0})
	return out


## The tell of the copy being told (built from LANE, ZONE, SPOT and WALL BAR).
func _copy_marks(out: Array[Dictionary]) -> void:
	var u := visual.telegraph
	match StringName(copy_now.get("attack", VOLLEY)):
		PHISH:
			for f in phish:
				out.append({"kind": "spot", "at": f})
				out.append({"kind": "fake", "at": f})
		RANK_UP, VOLLEY:
			out.append({"kind": "lane", "from": global_position, "to": global_position + Vector2(cos(_aim), sin(_aim)) * 420.0, "u": u})
		STREAM_A:
			var a0 := _aim - Tuning.kernel_root_stream_sweep / 2.0
			out.append({"kind": "lane", "from": global_position, "to": global_position + Vector2(cos(a0), sin(a0)) * 420.0, "u": u})
		FIELD:
			for f in field_spots:
				out.append({"kind": "zone", "at": f, "r": Tuning.kernel_root_field_r})
		BLINK_A:
			out.append({"kind": "x", "at": blink_to})
		CALL:
			out.append({"kind": "spot", "at": call_at})
		REWIRE:
			for r in wall_rects():
				out.append({"kind": "wallbar", "rect": r, "u": u})


func card_tells() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for m in heap_marks():
		match String(m["kind"]):
			"spot", "x":
				out.append({"kind": "spot", "at": m["at"]})
			"zone", "field":
				out.append({"kind": "zone", "at": m["at"], "r": m["r"]})
			"rect":
				var r: Rect2 = m["rect"]
				out.append({"kind": "zone", "at": r.get_center(), "r": minf(r.size.x, r.size.y) * 0.5})
	return out
