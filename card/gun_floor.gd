class_name CardGunFloor
extends RefCounted
## M77: guns lying on the stage's floor that the run dropped (the elite's epic, the boss's epic),
## each in its room until it is taken. E beside one takes it: into the empty slot, or (a full
## hand) the replace ask chooses the slot it takes. Shown as a GunDrop (its rarity's frame) in the
## room on screen. Forgotten at the next stage. The Locked room's cache keeps its own gun.

var game: CardGame
var guns: Array[Dictionary] = []     ## {gun, room, spot (world px)}
var taken := 0                       ## guns taken (tests)
var _views: Array[GunDrop] = []


func _init(p_game: CardGame = null) -> void:
	game = p_game


func clear() -> void:
	guns.clear()
	_free_views()


## Gun `id` lands at `spot` (world px) in room `room`; it pops out of `from` (world px; INF: it
## is just there) when that room is on screen.
func place(id: String, room: int, spot: Vector2, from := Vector2.INF) -> void:
	if id == "":
		return
	guns.append({"gun": id, "room": room, "spot": spot})
	if room == game.current:
		_view(guns.size() - 1, from)


## The room on screen changed: its guns are shown, the others' views go.
func show_room() -> void:
	_free_views()
	for i in guns.size():
		if int(guns[i]["room"]) == game.current:
			_view(i, Vector2.INF)


func _view(i: int, from: Vector2) -> void:
	var d := guns[i]
	var v := GunDrop.new()
	v.name = "FloorGun"
	v.game = game
	v.gun = String(d["gun"])
	v.position = Vector2(game.room_at) + (Vector2(d["spot"]) / CardGame.WORLD_PX).round()
	if from != Vector2.INF and not SaveGame.reduce_flashing():
		v.from = Vector2(game.room_at) + (from / CardGame.WORLD_PX).round() - v.position
	game.ui_add(v, v.position - Vector2(game.room_at))
	_views.append(v)


## The armory: the views go (the guns stay in their rooms, forgotten at the next stage).
func hide() -> void:
	_free_views()


func _free_views() -> void:
	for v in _views:
		if is_instance_valid(v):
			v.queue_free()
	_views.clear()


## The gun of this room the player stands by (-1 none).
func near() -> int:
	if not is_instance_valid(game.player):
		return -1
	var best := -1
	var best_d := Tuning.card_gun_floor_reach
	for i in guns.size():
		if int(guns[i]["room"]) != game.current:
			continue
		var d := game.player.global_position.distance_to(Vector2(guns[i]["spot"]))
		if d <= best_d:
			best_d = d
			best = i
	return best


## Each frame: the E cap shows over the gun in reach.
func update() -> void:
	var n := near()
	for v in _views:
		if is_instance_valid(v):
			v.near = n >= 0 and v.gun == String(guns[n]["gun"]) and not v.taken


## E beside gun `i`: into the empty slot, or the replace ask (a full hand). True when it was
## taken now (the ask takes it later, when a slot is chosen).
func take(i: int) -> bool:
	if i < 0 or i >= guns.size():
		return false
	var id := String(guns[i]["gun"])
	var lo := game.loadout()
	if lo.held(StringName(id)) != null:
		return false
	if not lo.hand_full():
		if not lo.give(StringName(id), 1):
			return false
		game.tower.stamp(lo.slots.size() - 1)
		_taken(id)
		return true
	game.ask_replace(StringName(id), func(c: Dictionary) -> void:
		var at := int(c.get("slot", -1))
		if at >= 0 and _index_of(id) >= 0 and lo.replace_slot(at, StringName(id), 1):
			game.tower.stamp(at)
			_taken(id))
	return false


func _index_of(id: String) -> int:
	for i in guns.size():
		if String(guns[i]["gun"]) == id and int(guns[i]["room"]) == game.current:
			return i
	return -1


func _taken(id: String) -> void:
	var i := _index_of(id)
	if i < 0:
		return
	guns.remove_at(i)
	taken += 1
	for v in _views:
		if is_instance_valid(v) and v.gun == id and not v.taken:
			v.take()
			break
	game.sound.play(&"pick_take")
	if not SaveGame.reduce_flashing() and is_instance_valid(game.player):
		KitFx.play(game.world, "fx_glint", game.player.global_position + Vector2(0, -40), 12.0)
