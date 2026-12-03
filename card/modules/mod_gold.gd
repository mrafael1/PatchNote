extends CardModule
## GOLD (RISK): every enemy turns gold and tougher; each gold kill spins the one reel for a
## small reward (RunState.loot_rng): a coin or a gem (bits), a heart, a 7 (the weapon in hand
## ranks up), or a skull (nothing).
## Ejected: enemies come in plain again and no reel turns; the bits, hearts and ranks stay.

const COIN := 0
const SEVEN := 1
const GEM := 2
const HEART := 3
const SKULL := 4
const META := &"card_gold"
## The reel's strip, out of 100.
const ODDS := [[COIN, 45], [GEM, 18], [HEART, 10], [SEVEN, 5], [SKULL, 22]]

var spins := 0
var paid := 0
var last := SKULL
var results: Array[int] = []
var _spin_until := -1.0


func on_slot() -> void:
	for e in game.get_tree().get_nodes_in_group(&"enemy"):
		on_enemy_spawned(e)


func on_eject() -> void:
	for e in game.get_tree().get_nodes_in_group(&"enemy"):
		_look(e, false)


func on_enemy_spawned(enemy: Node) -> void:
	if enemy.has_meta(META) or enemy.get(&"card_plain") == true:
		return   # M71c: the elite and the boss are never gilded
	enemy.set_meta(META, true)
	var h := Component.find(enemy, Health) as Health
	if h != null:
		h.base_max_hp *= Tuning.card_gold_hp
	_look(enemy, true)


func _look(enemy: Node, on: bool) -> void:
	var kit := enemy.get_node_or_null(^"Kit") as KitActor
	if kit != null:
		kit.gold = on


func on_kill(enemy: Node, _info: DamageInfo) -> void:
	if enemy.has_meta(META):
		var got := spin()
		if enemy is Node2D:
			game.reel_pop((enemy as Node2D).global_position, got, label_of(got))


## One turn of the reel: the reward is given now, the widget shows it when the reel stops.
func spin() -> int:
	var roll := RunState.loot_rng.randi_range(0, 99)
	var got := SKULL
	for o: Array in ODDS:
		if roll < int(o[1]):
			got = o[0]
			break
		roll -= int(o[1])
	spins += 1
	last = got
	results.append(got)
	_spin_until = RunState.real_time() + Tuning.card_gold_spin_s
	match got:
		COIN:
			game.bits += Tuning.card_gold_bits
		GEM:
			game.bits += Tuning.card_gold_gem_bits
		HEART:
			game.heal_heart()
		SEVEN:
			var w := game.loadout().current()
			if w != null:
				game.loadout().upgrade(w.def.id)
	if got != SKULL:
		paid += 1
	return got


## The small number a result shows in the room ("" none).
static func label_of(got: int) -> String:
	match got:
		COIN:
			return "+%d" % Tuning.card_gold_bits
		GEM:
			return "+%d" % Tuning.card_gold_gem_bits
		HEART, SEVEN:
			return "+1"
	return ""


## M71c.1: `hit`: the reel just stopped (the widget's window blinks as the room's symbol lands).
func widget_state() -> Dictionary:
	var now := RunState.real_time()
	return {"spin": now < _spin_until, "sym": last, "paid": paid, "hit": spins > 0 and now >= _spin_until and now < _spin_until + 0.35}
