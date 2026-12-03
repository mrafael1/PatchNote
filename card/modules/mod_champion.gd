extends CardModule
## CHAMPION (RISK): one enemy of each fight room is a champion: the first of the room's common
## enemies, crowned, drawn bigger, with HP times Tuning.card_champion_hp and a life bar. When it
## dies the bounty is fixed: Tuning.card_champion_bits bits (M74: no weapon rank any more).
## Once a room: a room whose champion paid has none any more.
## Ejected: the champion standing loses its crown (its HP stays) and pays nothing; bits stay.
## M74 states: PROTOTYPE one champion, it pays bits; 1.0 bits and a heart; OVERCLOCKED (M75,
## owner: was two a room) EVERY common enemy of the room is a champion, each paying its bits;
## the heart drops once a room, from the last champion to fall.
## M74f: the crowning is a short beat from this widget to the enemy (CardGame.transform_fx: the
## enemy is inactive for its half second; the HP is set at once, the crown when the spark lands).

const META := &"card_champion"
const ALL := 999             ## overclocked: every common enemy

var spawned := 0
var paid := 0
var hearts := 0              ## hearts dropped (1.0 and up)
var _want := 0
var _champs: Array[Node] = []
var _said := false           ## the perch spoke this room


func _memo() -> Dictionary:
	if not game.memo.has(id):
		game.memo[id] = {}
	return game.memo[id]


## Champions a fight room gets (overclocked: all of them).
func count() -> int:
	return ALL if state >= OVERCLOCKED else 1



func on_eject() -> void:
	for c in _champs:
		if is_instance_valid(c):
			_mark(c, false)
	_champs = []
	_want = 0


func on_room_entered(room: StageRoom) -> void:
	_champs = []
	_want = 0
	_said = false
	if not room.cleared and room.kind != StageRoom.BOSS:
		_want = maxi(0, count() - int(_memo().get(room.index, 0)))


func on_enemy_spawned(enemy: Node) -> void:
	if _want <= 0 or enemy.get(&"card_plain") == true or int(enemy.get(&"generation")) > 0 or enemy.has_meta(META):
		return
	_want -= 1
	_champs.append(enemy)
	spawned += 1
	enemy.set_meta(META, true)
	var h := Component.find(enemy, Health) as Health
	if h != null:
		h.base_max_hp *= Tuning.card_champion_hp
	# M74f: a spark from the widget to the enemy, then it is crowned (it is inactive meanwhile).
	game.transform_fx(self, enemy, false, _crown)
	if not _said:
		_said = true
		game.perch.say("A CHAMPION." if count() == 1 else "THEY ARE ALL CHAMPIONS.", KitArt.BLOB_WORRIED)


## The spark landed on `enemy`: its crown (if it is still this module's champion).
func _crown(enemy: Node) -> void:
	if slot >= 0 and enemy in _champs:
		_mark(enemy, true)


func _mark(enemy: Node, on: bool) -> void:
	var kit := enemy.get_node_or_null(^"Kit") as KitActor
	if kit != null:
		kit.crown = on
		kit.bar = on
		kit.px = 4.0 if on else KitActor.PX


## The champions standing now.
func champions() -> Array[Node]:
	var out: Array[Node] = []
	for c in _champs:
		if is_instance_valid(c) and not c.is_queued_for_deletion():
			out.append(c)
	return out


## Champions still alive (a dying one may not be freed yet).
func _alive() -> int:
	var n := 0
	for c in champions():
		var h := Component.find(c, Health) as Health
		if h != null and not h.dead:
			n += 1
	return n


## The (first) champion standing now (null: none).
func champion() -> Node:
	var all := champions()
	return all[0] if not all.is_empty() else null


func on_enemy_died(enemy: Node) -> void:
	if not (enemy in _champs) or not enemy.has_meta(META):
		return
	_champs.erase(enemy)
	_memo()[game.current] = int(_memo().get(game.current, 0)) + 1
	paid += 1
	var at := (enemy as Node2D).global_position
	game.drop_bits(at, Tuning.card_champion_bits)
	if state >= ONE and (state < OVERCLOCKED or _alive() == 0):
		game.drop_heart(at + Vector2(0, 22))   # overclocked: once a room, the last one
		hearts += 1
	game.bounty_fx(at)


func widget_state() -> Dictionary:
	var c := champion()
	var h := Component.find(c, Health) as Health if c != null else null
	return {"hp": maxf(0.02, h.hp_ratio) if h != null else 0.0, "stars": mini(3, paid)}
