class_name DoorRoad
extends Node
## M68 (PLAN 0.12, Doors with rewards): the map as a road of rooms. A session with `doors`
## (SessionDef.doors: one entry per pick, the kinds on offer) plays it: the open box becomes room
## one (the room arena's walls grow in), its right wall opens on doors, each with a reward on its
## sign; walking into one is the pick, on a physics tick (logged `door`, so runs replay). Then that
## room's short fight, its prize in the middle (walk on it; several: one is the pick), the next
## doors; after the last pick's prize the road is done and the session's clear ending is released.
##
## Rules (0.12.1 decision 3): never two doors with the same reward in one pick (the kinds are
## distinct); at most one risky door (HARD is the only risky kind here; ??? is M68.1's); the pity
## heal: with PITY_HP hearts or less one door is always HEAL. A kind marked `!` in the session's
## entry is always offered (the door the AI just added). The offer is drawn from pick_rng.
## A bot walks to the safest door (SAFETY order) and to the first prize; skip() takes that door.
##
## The sim's part of the doors. It reads no Palette and no Skins: DoorGate and DoorRoute draw.

signal doors_opened(pick: int, kinds: Array)
signal door_taken(room: int, kind: StringName)
signal prize_taken(room: int, id: StringName)
signal finished

const HEAL := &"heal"
const GENRE := &"genre"
const GUARDED := &"guarded"
const HARD := &"hard"
const KINDS: Array[StringName] = [HEAL, GENRE, GUARDED, HARD]
## The safest first: the bot's rule and skip's.
const SAFETY: Array[StringName] = [HEAL, GENRE, GUARDED, HARD]
const RISK := {HEAL: 1, GENRE: 2, GUARDED: 2, HARD: 3}
const LABEL := {HEAL: "HEAL", GENRE: "", GUARDED: "GUARDED", HARD: "ELITE"}
## Each room's fight: [archetype, count, big]. GUARDED's tank sits on the prize; HARD's is one big
## enemy and two guards.
const FIGHTS := {
	HEAL: [[&"chaser", 2, false]],
	GENRE: [[&"chaser", 4, false], [&"shooter", 1, false]],
	GUARDED: [[&"tank", 1, false], [&"chaser", 3, false]],
	HARD: [[&"tank", 1, true], [&"shooter", 2, false]],
}
const BIG := Vector2(1.5, 2.5)        ## a big enemy: size and hp multipliers
const PITY_HP := 2.0
const HEAL_HEARTS := 2.0
const ROOM := "res://levels/arenas/arena_room.tres"
const BUILD_AT := 2.0                 ## game seconds into the session: the walls grow in
const OPEN_AFTER := 0.8               ## after the walls (or a prize): the doors open
## The doorways: three notches in the room's right wall (the room arena's blocks leave them open),
## their centres in tiles down from the room's top. Two doors take the first and the last.
const DOOR_ROWS: Array[float] = [3.0, 7.0, 11.0]
const DOOR_REACH := 0.7               ## tiles: you step into the notch to take a door
const CLEAR_TICKS := 20               ## a room cannot be clear before its enemies entered the tree
## Where a room's enemies stand, as fractions of the room (the right half), in spawn order.
const SPOTS: Array[Vector2] = [Vector2(0.8, 0.25), Vector2(0.8, 0.75), Vector2(0.66, 0.5), Vector2(0.9, 0.5),
		Vector2(0.72, 0.12), Vector2(0.72, 0.88)]

const WAIT := &"wait"
const GROW := &"grow"
const DOORS := &"doors"
const FIGHT := &"fight"
const PRIZE := &"prize"
const DONE := &"done"

var genre: Node                       ## the TopdownGenre
var offers: Array = []                ## per pick: {kinds: Array[StringName], forced: Array[StringName]}
var count := 2                        ## doors per pick
var lines := PackedStringArray()      ## said when pick i's doors open ("" none)
var state: StringName = WAIT
var room := 1                         ## the room the player is in (1: the first)
var kind: StringName = &""            ## this room's reward (&"": the first room)
var route: Array[StringName] = []     ## the doors taken, in order
var offer: Array[StringName] = []     ## the doors open now, top to bottom
var room_started_at := 0.0
var _clock := 0.0
var _ticks := 0
var _gates: Array[DoorGate] = []
var _strip: DoorRoute


## Parses a session's `doors` entries ("heal,genre", "heal,genre,!hard"). Returns the problems.
static func parse(entries: PackedStringArray) -> Dictionary:
	var out := {"offers": [], "problems": [] as Array[String]}
	for e in entries:
		var kinds: Array[StringName] = []
		var forced: Array[StringName] = []
		for part in e.split(",", false):
			var k := StringName(part.strip_edges().trim_prefix("!"))
			if not k in KINDS or k in kinds:
				out.problems.append("doors \"%s\": unknown or repeated kind %s" % [e, k])
				continue
			kinds.append(k)
			if part.strip_edges().begins_with("!"):
				forced.append(k)
		if kinds.size() < 2:
			out.problems.append("doors \"%s\": a pick needs two kinds or more" % e)
		out.offers.append({"kinds": kinds, "forced": forced})
	return out


func setup(p_genre: Node, session: SessionDef) -> void:
	genre = p_genre
	offers = parse(session.doors).offers
	count = clampi(session.door_count, 2, 3)
	lines = session.door_lines
	process_physics_priority = 10   # after the gates, so a door reached this tick is handled this tick


func picks_total() -> int:
	return offers.size()


func active() -> bool:
	return not offers.is_empty() and state != DONE


## Game seconds in this room.
func room_clock() -> float:
	return RunState.game_time - room_started_at


func _physics_process(delta: float) -> void:
	if genre == null or offers.is_empty() or state == DONE or genre.run_loop.is_over():
		return
	_clock += delta
	_ticks += 1
	match state:
		WAIT:
			if _clock >= BUILD_AT:
				_build_room()
		GROW:
			if not genre.arena.growing() and _clock >= OPEN_AFTER:
				_open_doors()
		FIGHT:
			if _ticks >= CLEAR_TICKS and RunLoop.enemies_left() == 0:
				_put_prize()
		PRIZE:
			if _gates.is_empty() and _clock >= OPEN_AFTER:
				_open_doors()


## The box becomes room one: the room arena's walls grow in around the player.
func _build_room() -> void:
	genre.rebuild_arena(load(ROOM) as ArenaDef)
	_strip = DoorRoute.new()
	_strip.name = "DoorRoute"
	_strip.road = self
	_strip.room = room_px()
	genre.world.add_child(_strip)
	room_started_at = RunState.game_time
	RunState.log_event(&"door_room", {"room": room, "kind": ""})
	_to(GROW)


func _to(s: StringName) -> void:
	state = s
	_clock = 0.0
	_ticks = 0


## The room in px (the room arena's `room`).
func room_px() -> Rect2:
	var r: Rect2 = genre.arena.def.room
	return Rect2(r.position * Tuning.TILE, r.size * Tuning.TILE)


func _player_hp() -> float:
	var h := Component.find(genre.player, Health) as Health
	return h.hp() if h != null else 0.0


## The reward's name on a sign: the label and the path's prize ("ELITE · RARE PACK", "PACK", "HEAL").
func sign_of(k: StringName) -> String:
	var runner: Variant = genre.shell.get(&"path_runner") if genre.shell != null else null
	var prize := String(runner.call(&"door_reward_name", k)) if runner != null and is_instance_valid(runner) and k != HEAL else ""
	var label := String(LABEL[k])
	if k == HEAL:
		return "HEAL"
	if label == "":
		return prize if prize != "" else "PRIZE"
	return "%s · %s" % [label, prize] if prize != "" else label


## Draws this pick's doors (pick_rng): the forced kinds and the pity heal first, then the rest at
## random, `count` distinct kinds. Drawn only when the doors open, so a run replays.
func roll(pick: int) -> Array[StringName]:
	var o: Dictionary = offers[pick]
	var pool: Array[StringName] = (o.kinds as Array[StringName]).duplicate()
	var out: Array[StringName] = []
	for k: StringName in o.forced:
		out.append(k)
		pool.erase(k)
	if _player_hp() <= PITY_HP and not HEAL in out:
		out.append(HEAL)   # the pity heal, whatever the pick's kinds
		pool.erase(HEAL)
	while out.size() < count and not pool.is_empty():
		var i := RunState.pick_rng.randi_range(0, pool.size() - 1)
		out.append(pool[i])
		pool.remove_at(i)
	out.resize(mini(out.size(), count))
	# Top to bottom in the kinds' own order, so the same offer always looks the same.
	out.sort_custom(func(a: StringName, b: StringName) -> bool: return KINDS.find(a) < KINDS.find(b))
	return out


## The doorways open now (indices into DOOR_ROWS), for the shut doors' plates.
func open_slots() -> Array[int]:
	var out: Array[int] = []
	if state == DOORS:
		for i in offer.size():
			out.append(_slot(i, offer.size()))
	return out


## The doorway door `i` of `n` takes: two doors take the first and the last.
static func _slot(i: int, n: int) -> int:
	return i if n >= DOOR_ROWS.size() else i * (DOOR_ROWS.size() - 1) / maxi(1, n - 1)


## The safest of the open doors (SAFETY order).
func safest() -> StringName:
	for k in SAFETY:
		if k in offer:
			return k
	return &""


func _open_doors() -> void:
	var pick := route.size()
	if pick >= offers.size():
		_finish()
		return
	offer = roll(pick)
	var r := room_px()
	var t := float(Tuning.TILE)
	var safe := safest()
	for i in offer.size():
		var g := DoorGate.new()
		g.name = "Door%d" % i
		g.index = i
		g.kind = offer[i]
		g.title = sign_of(offer[i])
		g.risk = int(RISK[offer[i]])
		g.fight = FIGHTS[offer[i]]
		g.bot_pick = offer[i] == safe
		genre.world.add_child(g)
		var slot := _slot(i, offer.size())
		var at := Vector2(r.end.x + 0.5 * t, r.position.y + DOOR_ROWS[slot] * t)
		g.reach_tiles = DOOR_REACH
		g.setup_at(genre.arena, genre.player, at, true)
		g.reached.connect(_on_door.bind(g))
		_gates.append(g)
	RunState.log_event(&"door_offer", {"room": room, "offer": offer.map(func(k: StringName) -> String: return String(k))})
	if pick < lines.size() and lines[pick] != "":
		_say(lines[pick])
	_to(DOORS)
	doors_opened.emit(pick, offer)


func _say(text: String) -> void:
	var runner: Variant = genre.shell.get(&"session_runner") if genre.shell != null else null
	if runner != null and is_instance_valid(runner):
		(runner as Node).call(&"say", Line.parse(text))


## Skip (decision 6): the safest door is taken now. False with no doors open.
func skip() -> bool:
	if state != DOORS:
		return false
	for g in _gates:
		if g.kind == safest():
			_on_door(g)
			return true
	return false


func _on_door(g: DoorGate) -> void:
	if state != DOORS or not is_instance_valid(g):
		return
	var k := g.kind
	RunState.log_event(&"door", {"room": room, "offer": offer.map(func(x: StringName) -> String: return String(x)), "pick": String(k)})
	route.append(k)
	_free_gates()
	room += 1
	kind = k
	room_started_at = RunState.game_time
	# The next room: the player at its left, a moment of grace, its fight.
	var r := room_px()
	genre.place_player(Vector2(r.position.x + 2.5 * Tuning.TILE, r.get_center().y))
	RunState.start_grace(Tuning.stage_start_grace)
	_spawn_fight(k)
	RunState.log_event(&"door_room", {"room": room, "kind": String(k)})
	_to(FIGHT)
	door_taken.emit(room, k)


func _free_gates() -> void:
	for g in _gates:
		if is_instance_valid(g):
			g.remove_from_group(ExitGate.GROUP)
			g.queue_free()
	_gates.clear()


func _spawn_fight(k: StringName) -> void:
	var r := room_px()
	var i := 0
	for group: Array in FIGHTS[k]:
		for n in int(group[1]):
			var at := r.position + SPOTS[i % SPOTS.size()] * r.size
			if k == GUARDED and group[0] == &"tank":
				at = r.get_center()   # it sits on the prize
			elif k == HARD and bool(group[2]):
				at = r.position + Vector2(0.75, 0.5) * r.size
			else:
				i += 1
			genre.spawn_at(group[0], at, BIG.x if bool(group[2]) else 1.0, BIG.y if bool(group[2]) else 1.0)


## The room is clear: its prize in the middle. Several (a path's "pick 1 of 3"): side by side down
## the middle, one to take.
func _put_prize() -> void:
	var options: Array[Dictionary] = [{"id": HEAL, "title": "HEAL", "text": "+%d hearts" % int(HEAL_HEARTS)}]
	var runner: Variant = genre.shell.get(&"path_runner") if genre.shell != null else null
	if kind != HEAL and runner != null and is_instance_valid(runner):
		var list: Array[Dictionary] = (runner as Node).call(&"door_options", kind)
		if not list.is_empty():
			options = list
	var r := room_px()
	var t := float(Tuning.TILE)
	for i in options.size():
		var o: Dictionary = options[i]
		var g := DoorGate.new()
		g.name = "Prize%d" % i
		g.prize = true
		g.index = i
		g.kind = HEAL if o.id == HEAL else kind
		g.title = String(o.title)
		g.note = String(o.get("text", ""))
		g.bot_pick = i == 0
		g.set_meta(&"prize_id", o.id)
		genre.world.add_child(g)
		var at := r.get_center() + Vector2(0, (i - (options.size() - 1) * 0.5) * 3.0 * t)
		g.reach_tiles = DoorGate.PRIZE_REACH
		g.arm_after = 0.5   # a prize under your feet is yours after a moment
		g.setup_at(genre.arena, genre.player, at, true)
		g.reached.connect(_on_prize.bind(g))
		_gates.append(g)
	_to(PRIZE)


func _on_prize(g: DoorGate) -> void:
	if state != PRIZE or not is_instance_valid(g) or _gates.is_empty():
		return
	var id: StringName = g.get_meta(&"prize_id")
	if id == HEAL:
		var h := Component.find(genre.player, Health) as Health
		if h != null:
			h.heal(HEAL_HEARTS)
	else:
		var runner: Variant = genre.shell.get(&"path_runner") if genre.shell != null else null
		if runner != null and is_instance_valid(runner):
			(runner as Node).call(&"door_reward", id)
	RunState.log_event(&"door_prize", {"room": room, "id": String(id)})
	_free_gates()
	_clock = 0.0
	prize_taken.emit(room, id)
	if route.size() >= offers.size():
		_finish()


## The road is done: the session's clear ending is released.
func _finish() -> void:
	_to(DONE)
	if lines.size() > offers.size() and lines[offers.size()] != "":
		_say(lines[offers.size()])
	genre.hold_session_goal(&"doors", false)
	RunState.log_event(&"doors_done", {"route": route.map(func(k: StringName) -> String: return String(k))})
	finished.emit()
