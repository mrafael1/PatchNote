extends CardModule
## CRATES (LOOT): a fight room holds 1 to Tuning.card_crates_max loot crates on free floor
## tiles (how many, where and what is in each: RunState.loot_rng, drawn once a room, the first
## time it is entered with the module). A crate is solid; a shot or a blast breaks it. Inside:
## bits, a heart, or a buff: "feet" (move faster) or "hands" (reload quicker). M74f: a buff lasts
## Tuning.card_crate_buff_s game seconds (no longer until the room is left) and shows under the
## hearts with its time left (ViewHud.buffs, read from active_buffs()).
## Ejected: the crates still standing go and the buffs end; what was picked up stays.
## M74: what a crate holds is drawn when it BREAKS (a luck draw: CardGame.luck_roll on
## RunState.loot_rng), so its state and the Lucky 7 module count at that moment.
## States: PROTOTYPE one crate a room, bits or a heart only; 1.0 up to the max, buffs too (one
## at a time: a new buff replaces the running one); OVERCLOCKED a broken crate also blasts the
## enemies near it (Tuning.card_crate_blast_*), and (M74f) its buffs are stronger
## (Tuning.card_crate_speed_2, card_crate_reload_2) and stack: both can run at once, and the same
## buff again adds its time (up to Tuning.card_crate_buff_cap_s).
## M77d EVOLVED (Evolve overclocked): each crate holds 2 buffs: whatever it holds, it also starts
## both buffs (feet and hands, as the state runs them: overclocked they stack); both icons rise
## and a small lime sign. Lucky 7 evolved: a crate's content is drawn twice and both are given.
## M80 YEET (Grapple in a touching bay): the hook that meets a standing crate throws it (yeet: a
## CrateThrow flies along the pull); it breaks on the first enemy it meets (hurting it), a wall or
## the end of its range, and breaks as a shot crate does (break_at: the same loot_rng luck draw,
## the same state rules), so its loot spills where it broke. Leaving the room or an eject while it
## flies: it never broke (it stands again in its room).
## M117.6 (owner 2026-12-13: "grab a crate then click to throw it"): the hook no longer throws the
## crate itself. It leaves its tile (grab) and is reeled to the player, who HOLDS it over the head
## (hold; moving is free). The next fresh click (the fire button) throws it toward the cursor
## instead of shooting (throw_held: the guns stay quiet until that click is let go); it then flies
## and breaks as before, Tuning.card_yeet_damage now 5. YEET broken (Grapple ejected): the held
## crate goes back to its tile; the room left or Crates ejected: it never broke (it stands again).

## M130 SCRAPYARD (with Magnet, card-wide): a broken crate flies to the player in pieces that hit the
## enemies on their way, its loot pulled with them (mod_magnet.gd scrap).
## M137.2 COPY PASTE (with Cursor, card-wide): a crate the Cursor dragged and let go leaves a copy on
## the tile it was picked up from, once a room (paste). The copy joins the room's list as a crate of
## its own ([col, row, "", false, true]: the 5th field marks a copy, shown at every state); what it
## holds is drawn when it breaks, as any crate's (content: loot_rng). The dragged crate's tile moves
## to where it was let go, so the two never stand on one tile when the room is shown again.
## M138.2 CTRL+Z (with Undo, card-wide): a rewind stands the crates broken inside its window again on
## their tiles (unbreak), as cover: EMPTY (the list's 6th field), so one broken again gives nothing (no
## loot, no luck draw, no buff, no blast, no SCRAPYARD pieces). A body on the tile: that one stays down.

const KINDS: Array[String] = ["bits", "heart", "feet", "hands"]
const ALL := "all"           ## the jackpot: bits, a heart and a buff
const SCORE := {"bits": 0.0, "feet": 1.0, "hands": 1.0, "heart": 2.0, "all": 3.0}

var broken := 0
var blasts := 0              ## crates that blew (overclocked)
var last := ""               ## what the last broken crate held
var buffs := 0               ## buffs given so far
var buff := ""               ## the last buff still running ("" none)
var seconds := 0             ## M77d: second contents Lucky 7 evolved gave
var _nodes: Array[CardCrate] = []
var _throws: Array[CrateThrow] = []   ## M80 YEET: crates in the air
var thrown := 0              ## M80 YEET: crates thrown
var thrown_hits := 0         ## ...that broke on an enemy
var held: CrateThrow         ## M117.6: the crate the player holds over the head (null: none)
var throw_pressed := false   ## M117.6: a test or a tool clicks (play reads the fire button)
var _locking := false        ## ...the hold keeps the guns quiet (the player's fire_locked)...
var _lock_was := false       ## ...which was this before
var _fire_was := true        ## ...the fire button on the last tick (a throw needs a fresh click)
var _open_until := -1.0
var _left := {}              ## M74f: buff kind -> game seconds left
var _total := {}             ## ...and the time it had when it last started or grew (the bar's full)
var _broke: Array = []       ## M138.2 CTRL+Z: [list index, game seconds] of the crates broken in this room
var rebuilt := 0             ## ...crates a rewind stood up again
var empties := 0             ## ...rebuilt crates broken again (they gave nothing)


func _memo() -> Dictionary:
	if not game.memo.has(id):
		game.memo[id] = {}
	return game.memo[id]


func on_slot() -> void:
	EventBus.projectile_hit_wall.connect(_on_wall)
	EventBus.explosion.connect(_on_blast)
	_show(game.room())


func on_eject() -> void:
	_unlock()
	EventBus.projectile_hit_wall.disconnect(_on_wall)
	EventBus.explosion.disconnect(_on_blast)
	_clear_nodes()
	_end_buffs()
	_broke = []


func on_room_entered(room: StageRoom) -> void:
	_broke = []
	_show(room)


func _clear_nodes() -> void:
	for n in _nodes:
		if is_instance_valid(n):
			n.queue_free()
	_nodes = []
	for t in _throws:
		if is_instance_valid(t):
			t.done = true
			t.queue_free()
	_throws = []
	held = null


func _end_buffs() -> void:
	_left = {}
	_total = {}
	buff = ""
	_apply()


## The buffs running now set the player's speed and the reload time (overclocked: stronger).
func _apply() -> void:
	var oc := state >= OVERCLOCKED
	if is_instance_valid(game.player):
		game.player.set(&"speed_mult", (Tuning.card_crate_speed_2 if oc else Tuning.card_crate_speed) if has_buff("feet") else 1.0)
	game.reload_mult = (Tuning.card_crate_reload_2 if oc else Tuning.card_crate_reload) if has_buff("hands") else 1.0


func on_state_changed() -> void:
	_show(game.room())
	_apply()


## M74f: a buff starts (1.0: it replaces the one running; overclocked: they stack, the same one
## again adds its time up to the cap).
func start_buff(kind: String) -> void:
	if state >= OVERCLOCKED or evolved():   # M77d: evolved, the two buffs run together
		var t := minf(float(_left.get(kind, 0.0)) + Tuning.card_crate_buff_s, Tuning.card_crate_buff_cap_s)
		_left[kind] = t
		_total[kind] = t
	else:
		_left = {kind: Tuning.card_crate_buff_s}
		_total = {kind: Tuning.card_crate_buff_s}
	buff = kind
	buffs += 1
	_apply()


func tick(delta: float) -> void:
	_hold_tick()
	if _left.is_empty():
		return
	for kind: String in _left.keys():
		_left[kind] = float(_left[kind]) - delta
		if float(_left[kind]) <= 0.0:
			_left.erase(kind)
			_total.erase(kind)
	if not _left.has(buff):
		buff = "" if _left.is_empty() else String(_left.keys().back())
	if not has_buff("feet") or not has_buff("hands"):
		_apply()


## M74f: the buffs running now, for the HUD: [[kind, seconds left, 0..1 of its time left]], feet first.
func active_buffs() -> Array:
	var out: Array = []
	for kind: String in ["feet", "hands"]:
		if _left.has(kind):
			out.append([kind, float(_left[kind]), clampf(float(_left[kind]) / maxf(float(_total[kind]), 0.01), 0.0, 1.0)])
	return out


## The crates of `room`: [[col, row, kind, broken]], dealt the first time (fight rooms only).
## `kind` is "" until the crate breaks (a test or a tool may set it before).
func crates_of(room: StageRoom) -> Array:
	var memo := _memo()
	if memo.has(room.index):
		return memo[room.index]
	var list: Array = []
	if room.kind in [StageRoom.NORMAL, StageRoom.ELITE, StageRoom.CACHE]:   # M76: a Path CACHE room is a fight
		var tiles := _tiles(room)
		var n := RunState.loot_rng.randi_range(1, maxi(1, Tuning.card_crates_max))
		for i in n:
			var at := RunState.loot_rng.randi_range(0, 9999)
			if tiles.is_empty():
				continue
			var c: Vector2i = tiles.pop_at(at % tiles.size())
			tiles = tiles.filter(func(t: Vector2i) -> bool: return absi(t.x - c.x) + absi(t.y - c.y) >= 3)
			list.append([c.x, c.y, "", false])
	memo[room.index] = list
	return list


## Free floor tiles of a room, row by row: off the blocks, the doors' fronts, the spawns, the
## room's middle, the AI's offer spot and the player.
func _tiles(room: StageRoom) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var mid := Vector2i(StageRoom.cols / 2, (StageRoom.rows + 1) / 2)
	var keep: Array[Vector2i] = [mid, game._offer_tile()]
	if is_instance_valid(game.player):
		keep.append(Vector2i((game.player.global_position / Tuning.TILE).floor()))
	var fronts := {"n": Vector2i(StageRoom.door_col(), 2), "s": Vector2i(StageRoom.door_col(), StageRoom.rows - 2),
		"w": Vector2i(1, StageRoom.door_row()), "e": Vector2i(StageRoom.cols - 2, StageRoom.door_row())}
	for row in range(4, StageRoom.rows - 3):
		for col in range(3, StageRoom.cols - 3):
			var c := Vector2i(col, row)
			var free := true
			for b: Array in room.blocks:
				if Rect2i(b[0] - 1, b[1] - 1, b[2] + 2, b[3] + 2).has_point(c):
					free = false
			for s: Array in room.spawns:
				if absi(int(s[1]) - col) + absi(int(s[2]) - row) < 2:
					free = false
			for q in keep:
				if absi(q.x - col) + absi(q.y - row) < 4:
					free = false
			for side: String in room.sides():
				if Vector2(c - (fronts[side] as Vector2i)).length() < 5.0:
					free = false
			if free:
				out.append(c)
	return out


func _show(room: StageRoom) -> void:
	_clear_nodes()
	var list := crates_of(room)
	for i in list.size():
		var q: Array = list[i]
		if bool(q[3]) or (i >= shown_max() and not copy(q)):
			continue
		_stand(i, q)


## M137.2 COPY PASTE: entry `q` of a room's list is a pasted copy.
static func copy(q: Array) -> bool:
	return q.size() > 4 and bool(q[4])


## M137.2 COPY PASTE: standing crate `c` (dragged by the Cursor) was let go; `from` is where it was
## picked up (world px). Its copy stands on that tile: once a room, only if it moved at least
## Tuning.card_paste_min, and only on a tile no body stands on. True: pasted.
func paste(c: CardCrate, from: Vector2) -> bool:
	if c == null or not (c in standing()) or not game.card.has_combo(CardCombos.COPY_PASTE):
		return false
	var room := game.room()
	var done: Dictionary = game.memo.get("copy_paste", {})
	if done.has(room.index) or c.position.distance_to(from) < Tuning.card_paste_min:
		return false
	var list := crates_of(room)
	if c.index < 0 or c.index >= list.size() or bool(list[c.index][3]):
		return false
	var tile := Vector2i((from / Tuning.TILE).floor())
	var spot := StageRoom.tile_center(tile.x, tile.y).round()
	var bodies: Array = game.get_tree().get_nodes_in_group(&"enemy")
	if is_instance_valid(game.player):
		bodies.append(game.player)
	for b in bodies:
		if b is Node2D and (b as Node2D).global_position.distance_to(spot) < Tuning.TILE * 0.75:
			return false   # someone stands there: no copy (yet)
	var to := Vector2i((c.position / Tuning.TILE).floor())
	list[c.index][0] = to.x   # the original keeps where it was let go (the two never share a tile)
	list[c.index][1] = to.y
	var q: Array = [tile.x, tile.y, "", false, true]
	list.append(q)
	done[room.index] = true
	game.memo["copy_paste"] = done
	_stand(list.size() - 1, q)
	return true


## M138.2 CTRL+Z: entry `q` of a room's list was rebuilt by a rewind: it holds nothing.
static func empty(q: Array) -> bool:
	return q.size() > 5 and bool(q[5])


## M138.2 CTRL+Z: Undo rewound `back` game seconds: every crate of this room broken since stands again
## on its tile, empty (no draw: what it held was given when it broke). Not one whose tile a body stands
## on (it stays broken). Returns how many stood up.
func unbreak(back: float) -> int:
	if game == null or not game.card.has_combo(CardCombos.CTRL_Z) or game.terminal.is_open:
		return 0
	var since := RunState.game_time - back - 0.0001
	var list := crates_of(game.room())
	var bodies: Array = game.get_tree().get_nodes_in_group(&"enemy")
	if is_instance_valid(game.player):
		bodies.append(game.player)
	var n := 0
	for b: Array in _broke.duplicate():
		var i := int(b[0])
		if float(b[1]) < since or i < 0 or i >= list.size() or not bool(list[i][3]):
			continue
		var q: Array = list[i]
		var spot := StageRoom.tile_center(int(q[0]), int(q[1])).round()
		var blocked := false
		for body in bodies:
			if body is Node2D and (body as Node2D).global_position.distance_to(spot) < Tuning.TILE * 0.75:
				blocked = true
		if blocked:
			continue
		while q.size() < 5:
			q.append(false)   # [col, row, kind, broken, copy]
		if q.size() < 6:
			q.append(true)
		q[5] = true           # empty
		q[3] = false
		_broke.erase(b)
		_stand(i, q)
		n += 1
	if n > 0:
		rebuilt += n
		game.combo_fired(CardCombos.CTRL_Z, "undo")
	return n


func _stand(i: int, q: Array) -> void:
	var n := CardCrate.new()
	n.name = "Crate%d" % i
	n.index = i
	n.hollow = empty(q)   # M138.2 CTRL+Z
	n.position = StageRoom.tile_center(int(q[0]), int(q[1])).round()
	game.world.add_child(n)
	_nodes.append(n)


## Crates of a room's list that stand (a prototype shows the first one only).
func shown_max() -> int:
	return 1 if state == PROTOTYPE else 99


## One crate's content, a luck draw on RunState.loot_rng: "bits", "heart", or (1.0 and up) a
## buff; the jackpot is ALL. `at`: where the crate stood (Lucky 7's "7" pops there).
func content(at := Vector2.INF) -> String:
	var buffs := state >= ONE
	return String(game.luck_roll(RunState.loot_rng, func(rng: RandomNumberGenerator) -> String:
		var roll := rng.randf()
		if roll < Tuning.card_crate_heart:
			return "heart"
		if buffs and roll < Tuning.card_crate_heart + Tuning.card_crate_buff:
			return "feet" if int(roll * 1000.0) % 2 == 0 else "hands"
		return "bits", func(v: Variant) -> float: return float(SCORE.get(String(v), 0.0)), ALL, null, at))


## Crates still standing in the room shown now.
func standing() -> Array[CardCrate]:
	var out: Array[CardCrate] = []
	for n in _nodes:
		if is_instance_valid(n) and not n.is_queued_for_deletion():
			out.append(n)
	return out


func _on_wall(projectile: Node, pos: Vector2, _normal: Vector2) -> void:
	if not is_instance_valid(projectile) or projectile.get(&"faction") != &"player" or game.terminal.is_open:
		return   # M84: the armory's shots break nothing in the room behind it
	for n in standing():
		if n.rect().grow(8.0).has_point(pos):
			break_crate(n)
			return


func _on_blast(pos: Vector2, radius: float) -> void:
	if game.terminal.is_open:
		return   # M84: nor do its blasts
	for n in standing():
		if n.position.distance_to(pos) <= radius + 20.0:
			break_crate(n)


## A crate breaks and gives what it holds.
func break_crate(n: CardCrate) -> void:
	var list := crates_of(game.room())
	if n.index < 0 or n.index >= list.size() or bool(list[n.index][3]):
		return
	var at := n.position
	_nodes.erase(n)
	n.queue_free()
	break_at(n.index, at)


## M80 YEET, M117.6: the hook grabbed standing crate `n`: it leaves its tile at once (a CrateThrow
## the hook reels in; hold takes it when it arrives). Null when it is no crate of the room shown,
## broken already, or a crate is held or on its way already (one at a time).
func grab(n: Node) -> CrateThrow:
	var c := n as CardCrate
	if c == null or not (c in _nodes) or is_instance_valid(held):
		return null
	for t in _throws:
		if is_instance_valid(t) and t.phase == "reel":
			return null
	var list := crates_of(game.room())
	if c.index < 0 or c.index >= list.size() or bool(list[c.index][3]):
		return null
	_nodes.erase(c)
	if c.get_parent() != null:
		c.get_parent().remove_child(c)   # out of the physics space now: the throw's ray never meets it
	c.queue_free()
	var t := CrateThrow.new()
	t.name = "CrateThrow"
	t.game = game
	t.crates = self
	t.index = c.index
	t.phase = "reel"
	t.position = c.position
	game.world.add_child(t)
	_throws.append(t)
	return t


## M117.6: the reeled crate `t` reached the player: held over the head; the guns wait for the click.
func hold(t: Node) -> void:
	var c := t as CrateThrow
	if c == null or not is_instance_valid(c) or not (c in _throws) or c.done:
		return
	c.phase = "held"
	held = c
	c.follow()
	if is_instance_valid(game.player) and not _locking:
		_lock_was = bool(game.player.get(&"fire_locked"))
		game.player.set(&"fire_locked", true)
		_locking = true
	_fire_was = _fire_down()   # a click already held when it arrives does not throw it


## M117.6: the held crate is thrown along `dir` (the aim): it flies and breaks as a YEET crate.
## False when nothing is held.
func throw_held(dir: Vector2) -> bool:
	if not is_instance_valid(held) or held.phase != "held" or dir == Vector2.ZERO:
		return false
	var t := held
	held = null
	t.dir = dir.normalized()
	t.global_position = game.player.global_position + Vector2(0, -6) if is_instance_valid(game.player) else t.global_position
	t.travelled = 0.0
	t.phase = "fly"
	t.queue_redraw()
	thrown += 1
	return true


## M117.6: YEET broke while a crate was held: it goes back onto its tile, unbroken.
func drop_held() -> void:
	if not is_instance_valid(held):
		held = null
		return
	var t := held
	held = null
	_throws.erase(t)
	t.done = true
	t.queue_free()
	var list := crates_of(game.room())
	if t.index >= 0 and t.index < list.size() and not bool(list[t.index][3]):
		_stand(t.index, list[t.index])


func _fire_down() -> bool:
	var input := game.player.get(&"input") as PlayerInput if is_instance_valid(game.player) else null
	return input != null and input.fire


## M117.6: each tick: a fresh click throws the held crate at the aim; the guns stay quiet while it
## is held and until that click is let go.
func _hold_tick() -> void:
	var fire := _fire_down()
	if is_instance_valid(held) and held.phase == "held":
		if not game.card.has_combo(CardCombos.YEET):
			drop_held()
		elif (throw_pressed or (fire and not _fire_was)) and not game.terminal.is_open:
			var input := game.player.get(&"input") as PlayerInput if is_instance_valid(game.player) else null
			throw_held(input.aim_dir if input != null else Vector2.RIGHT)
	elif held != null:
		held = null
	throw_pressed = false
	_fire_was = fire
	if _locking and not is_instance_valid(held) and not fire:
		_unlock()


func _unlock() -> void:
	if _locking and is_instance_valid(game.player):
		# M145.2: what the card says now (Auto-fire may have come or gone during the hold), not the
		# snapshot, as Transform._end does; a beast form or the open terminal keeps the guns quiet
		# (the rule CardTerminal._lock uses on close).
		var term_open := game.terminal != null and bool(game.terminal.is_open)
		game.player.set(&"fire_locked", game.beast() or term_open or game.card.find("auto_fire") >= 0)
	_locking = false


## M80 YEET: the thrown crates in the air now (M117.6: flying, not held nor reeled).
func in_air() -> Array[CrateThrow]:
	var out: Array[CrateThrow] = []
	for t in _throws:
		if is_instance_valid(t) and not t.done and t.phase == "fly":
			out.append(t)
	return out


## Crate `index` of the room shown breaks at `at` and gives what it holds (the content drawn now,
## a luck draw on loot_rng, as for a crate shot open). M80: a thrown crate breaks here too.
func break_at(index: int, at: Vector2) -> void:
	var list := crates_of(game.room())
	if index < 0 or index >= list.size() or bool(list[index][3]):
		return
	for t in _throws.duplicate():
		if is_instance_valid(t) and t.index == index:
			_throws.erase(t)
			if t.on_foe:
				thrown_hits += 1
	list[index][3] = true
	broken += 1
	_broke.append([index, RunState.game_time])   # M138.2 CTRL+Z
	_open_until = RunState.real_time() + 0.6
	if empty(list[index]):
		# M138.2 CTRL+Z: a rebuilt crate: it breaks, it gives nothing (no draw, no buff, no blast).
		empties += 1
		last = "empty"
		if is_instance_valid(game.world):
			KitFx.play(game.world, "fx_poof", at, 10.0)
		return
	var kind := String(list[index][2])
	if kind == "":
		kind = content(at)
	if state == PROTOTYPE and (kind == "feet" or kind == "hands"):
		kind = "bits"
	list[index][2] = kind
	last = kind
	_give(kind, at)
	if game.luck_again(at):
		# M77d: Lucky 7 evolved: the content is drawn a second time, and given too.
		var again := content(at)
		if state == PROTOTYPE and (again == "feet" or again == "hands"):
			again = "bits"
		seconds += 1
		_give(again, at + Vector2(0, -10))
	if evolved():
		# M77d: two buffs in every crate, whatever else it held.
		for b: String in ["feet", "hands"]:
			start_buff(b)
			game.crate_fx(at, b)
		evo_sign(at + Vector2(0, -36))
	var magnet := game.card.module("magnet")
	if magnet != null:
		magnet.call(&"scrap", at)   # M130 SCRAPYARD: the crate flies to the player in pieces, its loot with them
	if state >= OVERCLOCKED:
		blasts += 1
		Explosion.blast(at, Tuning.card_crate_blast_radius, Tuning.card_crate_blast_damage, Tuning.card_crate_blast_knockback,
				&"blast", &"", false)


## What a broken crate gives for content `kind` at `at`.
func _give(kind: String, at: Vector2) -> void:
	if kind == ALL:
		# The jackpot: bits and a heart, and the buff a 1.0 crate can hold.
		kind = "feet" if state >= ONE else "heart"
		game.drop_bits(at, Tuning.card_crate_bits, 26.0)
		if state >= ONE:
			game.drop_heart(at + Vector2(0, 18))
	game.crate_fx(at, kind)
	match kind:
		"heart":
			game.drop_heart(at)
		"feet", "hands":
			start_buff(kind)
		_:
			game.drop_bits(at, Tuning.card_crate_bits, 26.0)


func has_buff(kind: String) -> bool:
	return float(_left.get(kind, 0.0)) > 0.0


func widget_state() -> Dictionary:
	var left := standing()
	var s := {"left": left.size(), "open": RunState.real_time() < _open_until, "buff": buff}
	if not left.is_empty() and is_instance_valid(game.player):
		var best := left[0]
		for n in left:
			if n.position.distance_squared_to(game.player.global_position) < best.position.distance_squared_to(game.player.global_position):
				best = n
		s["ang"] = (best.position - game.player.global_position).angle()
	return s
