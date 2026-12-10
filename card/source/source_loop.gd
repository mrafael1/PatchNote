class_name SourceLoop
extends SourceFoe
## M112a INFINITE LOOP (`loop`; v21 stages_design.md 5): a cyan core that comes at the player
## slowly inside a ring of Tuning.source_loop_bugs orange bugs (SourceBug: 1 HP each, they hurt on
## touch). The ring (source_loop_ring from the core) turns source_loop_turn radians a second, one
## way or the other by its spawn tile (no draw). A dead bug is back on its place of the ring
## source_loop_back seconds later, one at a time (a red SPOT rides its place for the last
## source_loop_tell x kernel_tell), until the core dies: then every bug dies with it. The core
## itself does not hurt. Fixed cycles: no draws.

var bugs: Array = []                 ## its bugs by place on the ring (null: that one is dead)
var angle := 0.0                     ## the ring's turn (radians)
var spin := 1.0                      ## which way it turns
var made := 0                        ## bugs made, the first ones too (tests)
var back_slot := -1                  ## the place whose bug is on its way back (-1: none)
var _back := 0.0
var _started := false


func _init() -> void:
	super()
	heap_kind = "loop"
	card_look = "loopcore"


func _ready() -> void:
	super()
	spin = 1.0 if posmod(int(global_position.x / Tuning.TILE) + int(global_position.y / Tuning.TILE), 2) == 0 else -1.0
	bugs.resize(maxi(0, Tuning.source_loop_bugs))


func _shows_rim() -> bool:
	return false


func alive_bugs() -> int:
	var n := 0
	for i in bugs.size():
		var t: Variant = bugs[i]
		if not is_instance_valid(t) or (t as Node).is_queued_for_deletion():
			bugs[i] = null
		else:
			n += 1
	return n


## Where place `i` of the ring is now (world px).
func slot_at(i: int) -> Vector2:
	return global_position + Vector2.from_angle(angle + TAU * i / maxi(1, bugs.size())) * Tuning.source_loop_ring


func _make(i: int) -> void:
	var t := SourceFoes.spawn("bug", slot_at(i), {&"core": self, &"slot": i})
	if t != null:
		bugs[i] = t
		made += 1


func _before_tick(delta: float) -> bool:
	angle = wrapf(angle + spin * Tuning.source_loop_turn * delta, 0.0, TAU)
	if not _started:
		_started = true
		for i in bugs.size():
			_make(i)
	alive_bugs()
	var missing := bugs.find(null)
	if missing < 0:
		back_slot = -1
		_back = Tuning.source_loop_back
		visual.telegraph = 0.0
	else:
		if back_slot < 0 or bugs[back_slot] != null:
			back_slot = missing
		_back -= delta
		var tell := ktell(Tuning.source_loop_tell)
		visual.telegraph = clampf(1.0 - _back / maxf(tell, 0.001), 0.05, 1.0) if _back <= tell else 0.0
		if _back <= 0.0:
			_make(back_slot)
			back_slot = -1
			_back = Tuning.source_loop_back
			visual.telegraph = 0.0
	return false


## It walks at the player (the walker's own walk at Tuning.source_loop_speed; no contact damage).
func _attack_step(_delta: float, _to_player: Vector2, _distance: float) -> bool:
	return false


## The loop ends with its core: every bug is killed (no bits, no kill credit).
func _on_died(info: DamageInfo) -> void:
	for t: Variant in bugs.duplicate():
		if not is_instance_valid(t) or (t as Node).is_queued_for_deletion():
			continue
		var h := Component.find(t, Health) as Health
		if h != null and not h.dead:
			h.kill(DamageInfo.make(999.0, &"chain", &"enemy", (t as Node2D).global_position))
	bugs.clear()
	super(info)


func heap_marks() -> Array[Dictionary]:
	if back_slot >= 0 and back_slot < bugs.size() and _back <= ktell(Tuning.source_loop_tell):
		return [{"kind": "spot", "at": slot_at(back_slot)}]
	return []


func source_marks() -> Array[Dictionary]:
	return [{"kind": "ring", "at": global_position, "r": Tuning.source_loop_ring}]


func card_tells() -> Array[Dictionary]:
	var out := super()
	out.append({"kind": "zone", "at": global_position, "r": Tuning.source_loop_ring})
	return out
