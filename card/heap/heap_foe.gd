class_name HeapFoe
extends EnemyWalker
## M79a (v15 stages_design.md 3.2): what stage 2's enemies share. A walker (EnemyWalker's walk,
## contact and rim) whose numbers are Tuning.heap_<kind>_* (speed, hp; the rest falls back to
## the chaser's), whose tells last Tuning.heap_tell times their base (never under
## Tuning.heap_tell_min), and whose shots are square packets (the stage's shot shape). Every
## behaviour is a fixed cycle on spawn-time parameters: nothing here draws from a stream beyond
## the walker's own spawn draw. HeapMarks draws what `heap_marks()` states for everybody;
## Anticipation reads `card_tells()`.

var heap_kind := "leak"
var card_look := "leak0"             ## the kit sprite it wears (CardFoes.look_of)
var kit_badge := ""                  ## drawn over its head: "lock" (deadlocked), "n:12" (a count)
var heap_bits := 0                   ## bits it bursts into when killed (on top of a kill's)
var card_no_bits := false            ## a thread: its kill drops nothing
var card_plain := false              ## a thread: the Gold and Champion modules leave it as it is
var damage_mult := 1.0               ## a hit lands this many times (a deadlocked racer: 2)
var tuned_as := ""                   ## the Tuning prefix ("": heap_kind)
var tune_root := "heap"              ## M81a: stage 3's kinds read Tuning.kernel_<kind>_*


func _ready() -> void:
	super()
	health.guard = _heap_guard


## M102.1: the stage 2 and 3 kinds have their own attacks, never the beetle's lunge.
func _lunges() -> bool:
	return false


func _tuned(suffix: String) -> float:
	var v: Variant = Tuning.get("%s_%s_%s" % [tune_root, tuned_as if tuned_as != "" else heap_kind, suffix])
	if v == null:
		v = Tuning.get("chaser_%s" % suffix)
	return float(v)


## A tell's length: `base` seconds times Tuning.heap_tell, never under Tuning.heap_tell_min.
static func tell_s(base: float) -> float:
	return maxf(Tuning.heap_tell_min, base * Tuning.heap_tell * RunState.rules.enemy_pause_mult)   # M102.1: Normal (1.0 on Easy)


## Health.guard: nothing is stopped; a hit on a body with a damage_mult lands that many times
## (the extra is taken off first, never down to 0: the hit itself does the kill and its signals).
func _heap_guard(info: DamageInfo) -> bool:
	if damage_mult != 1.0 and info.faction == &"player" and health.max_hp() > 0.0:
		var extra := info.amount * (damage_mult - 1.0)
		health.hp_ratio = clampf((health.hp() - extra) / health.max_hp(), 0.0001, 1.5)
	return false


## A square packet from here along `dir` (Tuning.heap_packet_speed unless given).
func packet(dir: Vector2, speed := -1.0, out := 20.0) -> Node:
	var shot := CardFoes.shoot(global_position, dir, speed if speed > 0.0 else Tuning.heap_packet_speed, out)
	if shot != null:
		shot.set_meta(&"card_packet", true)
	return shot


## What HeapMarks draws for it now: [{kind: "lane" (from, to, u), "spot" (at), "cone" (at, dir,
## reach, arc, u), "cross" (at, u)}].
func heap_marks() -> Array[Dictionary]:
	return []


## What Anticipation marks (TellMarks): the same lanes and spots.
func card_tells() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for m in heap_marks():
		match String(m["kind"]):
			"lane":
				out.append({"kind": "lane", "from": m["from"], "to": m["to"]})
			"spot", "cross":
				out.append({"kind": "spot", "at": m["at"]})
			"cone":
				out.append({"kind": "zone", "at": (m["at"] as Vector2) + (m["dir"] as Vector2) * float(m["reach"]) * 0.5,
					"r": float(m["reach"]) * 0.5})
	return out


## The player's body (hits are the real player's: Teleport's decoy only draws the aim).
func body() -> Node2D:
	return EnemyCommon.find_player(self)


## One hit on the player if `p` is within `reach` of it; true when it landed.
func hit_player(at: Vector2, reach: float, kind: StringName = &"contact") -> bool:
	var p := body()
	if p == null or p.global_position.distance_to(at) > reach:
		return false
	var pm := Component.find(p, Mover) as Mover
	if pm != null and pm.is_airborne():
		return false
	var hp := Component.find(p, Health) as Health
	if hp != null and hp.take(DamageInfo.make(1.0, kind, &"enemy", global_position)):
		if pm != null:
			pm.knockback((p.global_position - at).normalized() * Tuning.player_hit_knockback)
		return true
	return false


## A point kept inside the room's floor (`pad` world px from the walls).
static func inside(p: Vector2, pad := 40.0) -> Vector2:
	var r := StageRoom.floor_rect().grow(-pad)
	return Vector2(clampf(p.x, r.position.x, r.end.x), clampf(p.y, r.position.y, r.end.y))
