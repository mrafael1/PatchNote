extends CardModule
## CHAMPION (RISK): one enemy of each fight room is a champion: the first of the room's common
## enemies, crowned, drawn bigger, with HP times Tuning.card_champion_hp and a life bar. When it
## dies the bounty is fixed: +1 rank to the weapon in hand (Tuning.card_champion_bits bits when
## that weapon is at the cap). Once a room: a room whose champion paid has none any more.
## Ejected: the champion standing loses its crown (its HP stays) and pays nothing; ranks stay.

const META := &"card_champion"

var spawned := 0
var paid := 0
var _want := false
var _champ: Node


func _memo() -> Dictionary:
	if not game.memo.has(id):
		game.memo[id] = {}
	return game.memo[id]


func on_eject() -> void:
	if is_instance_valid(_champ):
		_mark(_champ, false)
	_champ = null
	_want = false


func on_room_entered(room: StageRoom) -> void:
	_champ = null
	_want = not room.cleared and room.kind != StageRoom.BOSS and not _memo().has(room.index)


func on_enemy_spawned(enemy: Node) -> void:
	if not _want or enemy.get(&"card_plain") == true or int(enemy.get(&"generation")) > 0:
		return
	_want = false
	_champ = enemy
	spawned += 1
	enemy.set_meta(META, true)
	var h := Component.find(enemy, Health) as Health
	if h != null:
		h.base_max_hp *= Tuning.card_champion_hp
	_mark(enemy, true)
	game.perch.say("A CHAMPION.", KitArt.BLOB_WORRIED)


func _mark(enemy: Node, on: bool) -> void:
	var kit := enemy.get_node_or_null(^"Kit") as KitActor
	if kit != null:
		kit.crown = on
		kit.bar = on
		kit.px = 4.0 if on else KitActor.PX


## The champion standing now (null: none).
func champion() -> Node:
	return _champ if is_instance_valid(_champ) and not _champ.is_queued_for_deletion() else null


func on_enemy_died(enemy: Node) -> void:
	if enemy != _champ or not enemy.has_meta(META):
		return
	_champ = null
	_memo()[game.current] = true
	paid += 1
	var at := (enemy as Node2D).global_position
	var lo := game.loadout()
	var w := lo.current()
	if w != null and lo.upgrade(w.def.id):
		game.tower.stamp(lo.active)
	else:
		game.drop_bits(at, Tuning.card_champion_bits)
	game.bounty_fx(at)


func widget_state() -> Dictionary:
	var c := champion()
	var h := Component.find(c, Health) as Health if c != null else null
	return {"hp": maxf(0.02, h.hp_ratio) if h != null else 0.0, "stars": mini(3, paid)}
