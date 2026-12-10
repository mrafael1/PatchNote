class_name SourceTodo
extends SourceFoe
## M112a TODO (`todo`; v21 stages_design.md 5 and the owner's review 2026-12-10: the stage's
## hunter). It spawns as a wireframe: Tuning.source_todo_hp HP exactly (no stage ramp), it stands
## still and hurts nobody while it compiles (source_todo_compile seconds; the dashed outline
## fills bottom up, a bar under it). Compiled, it is a lime brute with source_todo_brute_hp times
## that HP (x the stage's ramp): a real chaser. It runs at the player at source_todo_speed (the
## walker's own steering and contact) and, in sight within source_todo_range, shows a LANE
## (source_todo_tell x kernel_tell) and lunges along it; it rests source_todo_rest and hunts
## again. Kill it before it compiles. Fixed cycles: no draws.

enum Hunt { WIRE, HUNT, TELL, DASH, REST }

var hunt: Hunt = Hunt.WIRE
var built := 0.0                     ## seconds compiled so far
var compiled := false
var lunges := 0                      ## lunges made (tests)
var _left := 0.0
var _dir := Vector2.RIGHT
var _hit := false


func _init() -> void:
	super()
	heap_kind = "todo"
	card_look = "todo_wire0"


func _ready() -> void:
	super()
	health.base_max_hp = Tuning.source_todo_hp   # the wireframe: exactly this, whatever the stage


func _shows_rim() -> bool:
	return compiled


## 0..1: how far it has compiled.
func progress() -> float:
	return clampf(built / maxf(Tuning.source_todo_compile, 0.001), 0.0, 1.0)


## The wireframe becomes the brute, whole.
func compile() -> void:
	if compiled:
		return
	compiled = true
	built = Tuning.source_todo_compile
	health.base_max_hp = Tuning.source_todo_hp * Tuning.source_todo_brute_hp * hp_mult
	health.hp_ratio = 1.0
	_contact_damage = Tuning.chaser_contact_damage
	card_look = "todo"
	hunt = Hunt.HUNT


func lane() -> Array:
	return [global_position, inside(global_position + _dir * Tuning.source_todo_reach, 20.0)]


func _attack_step(delta: float, to_player: Vector2, distance: float) -> bool:
	var p := EnemyCommon.find_target(self)
	match hunt:
		Hunt.WIRE:
			built += delta
			var u := progress()
			card_look = "todo_wire%d" % (0 if u < 0.4 else (1 if u < 0.8 else 2))
			if u >= 1.0:
				compile()
		Hunt.HUNT:
			if distance <= Tuning.source_todo_range and distance > contact_reach() and p != null \
					and in_sight(global_position, p.global_position):
				hunt = Hunt.TELL
				_left = ktell(Tuning.source_todo_tell)
				_dir = to_player / maxf(distance, 0.001)
			else:
				return false   # the walker's run at the player, and its contact
		Hunt.TELL:
			_left -= delta
			visual.telegraph = clampf(1.0 - _left / maxf(ktell(Tuning.source_todo_tell), 0.001), 0.05, 1.0)
			if _left <= 0.0:
				visual.telegraph = 0.0
				hunt = Hunt.DASH
				lunges += 1
				_hit = false
				mover.dash(_dir * Tuning.source_todo_lunge, Tuning.source_todo_reach / Tuning.source_todo_lunge)
		Hunt.DASH:
			if not _hit and hit_player(global_position, contact_reach() + 8.0, &"charge"):
				_hit = true
			if not mover.is_dashing() or is_on_wall():
				mover.stop()
				hunt = Hunt.REST
				_left = Tuning.source_todo_rest * RunState.rules.enemy_cooldown_mult
		Hunt.REST:
			_left -= delta
			if _left <= 0.0:
				hunt = Hunt.HUNT
	if hunt != Hunt.DASH:
		mover.wish = Vector2.ZERO
	visual.rim = 0.0
	return true


func heap_marks() -> Array[Dictionary]:
	if hunt == Hunt.TELL or hunt == Hunt.DASH:
		var l := lane()
		return [{"kind": "lane", "from": l[0], "to": l[1], "u": 1.0 if hunt == Hunt.DASH else visual.telegraph}]
	return []


func source_marks() -> Array[Dictionary]:
	if compiled:
		return []
	return [{"kind": "bar", "at": global_position + Vector2(0, half_width + 12.0), "u": progress()}]
