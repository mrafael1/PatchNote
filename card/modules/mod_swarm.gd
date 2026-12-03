extends CardModule
## SWARM (RISK): a fight room holds more enemies (its common enemies times
## Tuning.card_swarm_count: each extra one is a copy of one of the room's, on a tile beside it:
## no draw), each weaker (HP times Tuning.card_swarm_hp, to a whole point). More kills, so more
## bits and more of whatever kills feed.
## Ejected: rooms come in at their own count again; what the kills gave stays.
## M74 states: PROTOTYPE as above; 1.0 the extra enemies pay double bits; OVERCLOCKED an extra
## enemy pops in a small blast when it dies (Tuning.card_swarm_blast_*: it hurts enemies only).
## M74f: each extra arrives through a short beat from this widget (CardGame.transform_fx): a
## ghost until the spark lands, inactive for that half second.

const META := &"card_swarm"
const EXTRA := &"card_swarm_extra"   ## an enemy this module added
const NEAR: Array[Vector2i] = [Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1), Vector2i(1, 1), Vector2i(-1, 1),
	Vector2i(1, -1), Vector2i(-1, -1), Vector2i(2, 0), Vector2i(0, 2), Vector2i(-2, 0), Vector2i(0, -2)]

var extra := 0               ## enemies it added to the room shown now
var added := 0               ## ...and in all
var bonus_bits := 0          ## bits the extras paid on top (1.0)
var pops := 0                ## extras that popped (overclocked)


func on_slot() -> void:
	for e in game.get_tree().get_nodes_in_group(&"enemy"):
		on_enemy_spawned(e)


## How many enemies come on top of `n`.
static func extra_for(n: int) -> int:
	return maxi(0, roundi(n * (Tuning.card_swarm_count - 1.0)))


func on_room_entered(room: StageRoom) -> void:
	extra = 0
	if room.cleared or room.kind == StageRoom.BOSS:
		return
	var commons: Array = []
	var taken := {}
	for s: Array in room.spawns:
		taken[Vector2i(int(s[1]), int(s[2]))] = true
		if String(s[0]) in CardFoes.IDS:
			commons.append(s)
	if commons.is_empty():
		return
	for i in extra_for(commons.size()):
		var src: Array = commons[i % commons.size()]
		var at := Vector2i(int(src[1]), int(src[2]))
		for off in NEAR:
			var c := at + off
			if taken.has(c) or not _floor(room, c):
				continue
			taken[c] = true
			var foe := CardFoes.spawn(String(src[0]), StageRoom.tile_center(c.x, c.y))
			if foe != null:
				foe.set_meta(EXTRA, true)
				extra += 1
				added += 1
			break


func on_enemy_died(enemy: Node) -> void:
	if not enemy.has_meta(EXTRA) or not (enemy is Node2D):
		return
	var at := (enemy as Node2D).global_position
	enemy.remove_meta(EXTRA)
	if state >= ONE:
		bonus_bits += Tuning.card_bits_per_kill
		game.drop_bits(at, Tuning.card_bits_per_kill, 18.0)
	if state >= OVERCLOCKED:
		pops += 1
		Explosion.blast(at, Tuning.card_swarm_blast_radius, Tuning.card_swarm_blast_damage, Tuning.card_swarm_blast_knockback,
				&"blast", &"", false)


static func _floor(room: StageRoom, c: Vector2i) -> bool:
	if c.x < 2 or c.x > StageRoom.cols - 3 or c.y < 3 or c.y > StageRoom.rows - 3:
		return false
	for b: Array in room.blocks:
		if Rect2i(b[0], b[1], b[2], b[3]).has_point(c):
			return false
	return true


func on_enemy_spawned(enemy: Node) -> void:
	if enemy.has_meta(META) or enemy.get(&"card_plain") == true:
		return
	enemy.set_meta(META, true)
	var h := Component.find(enemy, Health) as Health
	if h != null:
		h.base_max_hp = maxf(1.0, roundf(h.base_max_hp * Tuning.card_swarm_hp))
	if enemy.has_meta(EXTRA):
		# M74f: an extra comes in as a ghost; a spark from the widget makes it real (it is
		# inactive for that half second).
		game.transform_fx(self, enemy, true)


func widget_state() -> Dictionary:
	return {"n": mini(20, game.enemies_left()), "extra": mini(9, extra)}
