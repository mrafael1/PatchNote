class_name CardGunFloor
extends RefCounted
## M77: guns lying on the stage's floor (the elite's epic, the boss's epic), each in its room until
## it is taken. Shown as a GunDrop (its rarity's frame) in the room on screen. Forgotten at the
## next stage. The Locked room's cache keeps its own gun.
## M77c (owner 2026-12-04): a gun works like a module chip. E beside one takes it: into the free
## slot, else it swaps with the EQUIPPED gun (the one in hand), which drops to the floor where the
## taken one lay (CardGame.hand_gun). A gun on the floor is kept as it was: `weapon` holds the
## Weapon itself (its rank, bullet mods, rarity and evolution); null is a new rank-1 gun. Guns
## the armory sells land on its floor (room CardGame.TERMINAL_ROOM), as its modules do.

var game: CardGame
var guns: Array[Dictionary] = []     ## {gun (id), weapon (Weapon or null), room, spot (world px), lock (msec)}
var taken := 0                       ## guns taken (tests)
var _views: Array[GunDrop] = []


func _init(p_game: CardGame = null) -> void:
	game = p_game


func clear() -> void:
	guns.clear()
	_free_views()


## Gun `id` lands at `spot` (world px) in room `room`; it pops out of `from` (world px; INF: it
## is just there) when that room is on screen. `w`: the gun as it was (null: a new rank-1 gun).
## `lock`: not takeable for that many msec (the E that dropped it must not take it back).
func place(id: String, room: int, spot: Vector2, from := Vector2.INF, w: Weapon = null, lock := 0) -> void:
	if id == "":
		return
	guns.append({"gun": id, "weapon": w, "room": room, "spot": spot, "lock": Time.get_ticks_msec() + lock})
	if room == game.here():
		_view(guns.size() - 1, from)


## The guns lying in room `room`.
func count_in(room: int) -> int:
	var n := 0
	for d in guns:
		if int(d["room"]) == room:
			n += 1
	return n


## The room on screen changed (or the armory opened): its guns are shown, the others' views go.
func show_room() -> void:
	_free_views()
	for i in guns.size():
		if int(guns[i]["room"]) == game.here():
			_view(i, Vector2.INF)


func _view(i: int, from: Vector2) -> void:
	var d := guns[i]
	var v := GunDrop.new()
	v.name = "FloorGun"
	v.game = game
	v.gun = String(d["gun"])
	v.look = CardGuns.look_of(d["weapon"]) if d["weapon"] is Weapon else v.gun
	v.armory = int(d["room"]) == CardGame.TERMINAL_ROOM
	v.position = Vector2(game.room_at) + (Vector2(d["spot"]) / CardGame.WORLD_PX).round()
	if from != Vector2.INF and not SaveGame.reduce_flashing():
		v.from = Vector2(game.room_at) + (from / CardGame.WORLD_PX).round() - v.position
	game.ui_add(v, v.position - Vector2(game.room_at))
	_views.append(v)


## The views go (the guns stay in their rooms, forgotten at the next stage).
func hide() -> void:
	_free_views()


func _free_views() -> void:
	for v in _views:
		if is_instance_valid(v):
			v.queue_free()
	_views.clear()


## M126: the GUN LOCKER's other guns go once one is taken (their views pop away).
func _scrap_starters() -> void:
	var gone := guns.filter(func(g: Dictionary) -> bool: return bool(g.get("starter", false)))
	guns = guns.filter(func(g: Dictionary) -> bool: return not bool(g.get("starter", false)))
	for g: Dictionary in gone:
		var at := Vector2(game.room_at) + (Vector2(g["spot"]) / CardGame.WORLD_PX).round()
		for v in _views.duplicate():
			if is_instance_valid(v) and not v.taken and v.position.is_equal_approx(at) and v.gun == String(g["gun"]):
				if is_instance_valid(game.world) and not SaveGame.reduce_flashing():
					KitFx.play(game.world, "fx_poof", Vector2(g["spot"]), 10.0)
				v.queue_free()
				_views.erase(v)


## The gun of this room the player stands by (-1 none).
func near() -> int:
	if not is_instance_valid(game.player):
		return -1
	var best := -1
	var best_d := Tuning.card_gun_floor_reach
	var now := Time.get_ticks_msec()
	for i in guns.size():
		if int(guns[i]["room"]) != game.here() or now < int(guns[i].get("lock", 0)):
			continue
		var d := game.player.global_position.distance_to(Vector2(guns[i]["spot"]))
		if d <= best_d:
			best_d = d
			best = i
	return best


## Each frame: the E cap shows over the gun in reach.
func update() -> void:
	var n := near()
	var spot: Vector2 = guns[n]["spot"] if n >= 0 else Vector2.INF
	for v in _views:
		if is_instance_valid(v):
			v.near = n >= 0 and not v.taken and v.position.is_equal_approx(Vector2(game.room_at) + (spot / CardGame.WORLD_PX).round())


## E beside gun `i`: into the free slot, else it swaps with the gun in hand (that one drops here).
## True when it was taken.
func take(i: int) -> bool:
	if i < 0 or i >= guns.size() or game.panels.mode != &"":
		return false
	var d := guns[i]
	var spot := Vector2(d["spot"])
	var at := Vector2(game.room_at) + (spot / CardGame.WORLD_PX).round()
	guns.remove_at(i)
	if bool(d.get("starter", false)):
		# M126: a GUN LOCKER gun: into the hand by the locker's rule; the other starters go.
		if not game.take_starter_gun(String(d["gun"]), spot):   # M145.2: a gun it replaces drops here
			guns.insert(i, d)
			return false
		_scrap_starters()
	elif game.hand_gun(String(d["gun"]), d["weapon"] if d["weapon"] is Weapon else null, spot) == null:
		guns.insert(i, d)
		return false
	taken += 1
	for v in _views:
		if is_instance_valid(v) and not v.taken and v.position.is_equal_approx(at) and v.gun == String(d["gun"]):
			v.take()
			_views.erase(v)
			break
	game.sound.play(&"pick_take")
	if not SaveGame.reduce_flashing() and is_instance_valid(game.player):
		KitFx.play(game.world, "fx_glint", game.player.global_position + Vector2(0, -40), 12.0)
	return true
