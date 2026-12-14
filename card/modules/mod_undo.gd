extends CardModule
## UNDO (TIME, M133; owner go 2026-12-15, FUTURE_MODULES "Second brainstorm, 2026-12-13"). Take it
## back: its module key (CardGame.module_key: SPACE alone on the card; the cap on the widget)
## rewinds the PLAYER, not the world. Every tick of play it records where the player stands (and
## the gun in hand's magazine and the hearts) in a log as long as its window; the key puts the
## player back where they stood that long ago (the oldest point when the room is younger), stops a
## dash, and gives Tuning.card_undo_iframes of i-frames. The recorded spots were stood on, so it
## never goes through a wall; a spot a door or an enemy now fills is skipped for the next one (the
## same shape test as Teleport's landing). A room change (and the armory's door) clears the log.
## Then Tuning.card_undo_cooldown seconds (game time) before the key works again, at every state.
## UndoFx shows it: a ghost running back along the path, a "REWIND" sign. M137.1: while the key is
## ready a translucent ghost stands where it would take you (ghost_at), hidden while it cools.
## M138.1: what came back rises as icons over the sign (UndoFx: a heart +n, a magazine), no words.
## States: PROTOTYPE Tuning.card_undo_back seconds back, the position only (the magazine stays as
## it is). 1.0: Tuning.card_undo_back_one seconds, and the gun in hand gets its magazine (and its
## reload) back as it was. OVERCLOCKED: the hearts lost inside the window come back too, once a
## room (the widget's heart lamp goes dark when spent; a rewind with no heart lost spends nothing).
## EVOLVED (Evolve overclocked right above it): the rewind leaves an ECHO that walks the undone
## path again from where you land, firing the shots you fired on it (each at its own time, from
## its own place on the path, Tuning.card_undo_echo_mult of its damage).
## STRATEGY MODE: the key does nothing in a turn fight (as the hook's and the blink's). Overheat
## clears its cooldown and heats on each rewind (mod_overheat.gd). Ejected: the log and the echo
## go. Draws no RNG.
## M138.2 pairs (card-wide): BLOWBACK (Overheat): a rewind vents the heat bar as a blast at the spot it
## left (mod_overheat.gd blowback); CTRL+Z (Crates): the crates broken inside the window stand again on
## their tiles, empty (mod_crates.gd unbreak). Both after the move, on the key's rewind and on STRATEGY
## MODE's REWIND (which reaches the window back).

const SOURCE := &"card:undo"

var cooldown := 0.0          ## game seconds before the key works again (0: ready)
var pressed := false         ## a test or a tool presses it; play reads the module key
var used := 0                ## rewinds
var refused := 0             ## presses that did nothing (cooling, a turn fight, nothing recorded)
var rounds := 0              ## 1.0: rounds a rewind gave back
var hearts := 0.0            ## OVERCLOCKED: hearts a rewind gave back
var hearts_spent := false    ## OVERCLOCKED: this room's hearts came back already
var echoes := 0              ## evolved: echoes started
var echo_shots := 0          ## evolved: shots the echoes fired
var last_from := Vector2.ZERO
var last_to := Vector2.ZERO
var last_back := 0.0         ## seconds the last rewind went back
var echo := {}               ## evolved: the running echo ({} none): path, shots, t0, len, clock, at
var fx: Node2D
var _clock := 0.0            ## game seconds this module has ticked (the log's clock)
var _log: Array = []         ## oldest first: {t, at, gun, mag, reload, total, ticks, hp}
var _shots: Array = []       ## evolved: the player's shots in the window: {t, off, vel, dmg}
var _armory := false
var _rewound_at := -100000   ## msec (the widget's flash)
var _refused_at := -100000   ## msec (the widget's shake)


## M137.1 (owner 2026-12-15: "show where you will go"): where the key would put the player now
## (world px), UndoFx's standing GHOST; INF while it cools (the ghost hides), with nothing logged, or
## off the player's turn. In real time the logged point a rewind takes (the window back, past spots
## the body no longer fits on), so it walks the player's own path a window behind. In a STRATEGY MODE
## turn fight, on your turn while REWIND can be taken, the first turn-start mark the body fits on.
func ghost_at() -> Vector2:
	if cooldown > 0.0 or game == null or not is_instance_valid(game.player):
		return Vector2.INF
	if game.turn_fight():
		var s: CardStrategy = game.strategy
		if not s.your_turn() or s.mod_why(id) != "":
			return Vector2.INF
		for m: Dictionary in s.rewind_marks():
			if _fits(m["at"] as Vector2):
				return m["at"] as Vector2
		return Vector2.INF
	if _log.size() < 2:
		return Vector2.INF
	return _log[_clear_from(0)]["at"] as Vector2


## Seconds a rewind goes back at this state.
func window() -> float:
	return Tuning.card_undo_back_one if state >= ONE else Tuning.card_undo_back


func on_slot() -> void:
	clear()
	_show_fx()


func on_eject() -> void:
	clear()
	echo = {}
	if is_instance_valid(fx):
		fx.queue_free()
	fx = null


func on_room_entered(_room: StageRoom) -> void:
	clear()
	echo = {}
	hearts_spent = false
	_show_fx()


func on_evolved(on: bool) -> void:
	if not on:
		echo = {}
		_shots = []


## The log is empty (a new room, the armory, an eject).
func clear() -> void:
	_log = []
	_shots = []


## Seconds of path recorded now (0: none).
func recorded() -> float:
	return _clock - float(_log[0]["t"]) if _log.size() > 1 else 0.0


func _show_fx() -> void:
	if is_instance_valid(fx) or game == null or not is_instance_valid(game.world):
		return
	fx = UndoFx.new()
	fx.name = "UndoFx"
	fx.set(&"undo", self)
	game.world.add_child(fx)


func tick(delta: float) -> void:
	var armory: bool = game.terminal.is_open
	if armory != _armory:
		_armory = armory
		clear()   # the armory is another place: never rewind through its door
	if cooldown > 0.0:
		cooldown = maxf(0.0, cooldown - delta)
	_record(delta)
	_echo_tick(delta)
	var want := pressed or game.module_key_pressed(id)
	pressed = false
	if want:
		rewind()


## One tick of the log: where the player stands, the gun in hand's magazine, the hearts.
func _record(delta: float) -> void:
	_clock += delta
	if not is_instance_valid(game.player):
		return
	var h := Component.find(game.player, Health) as Health
	var w: Weapon = game.loadout().current() if game.loadout() != null else null
	_log.append({"t": _clock, "at": game.player.global_position, "gun": w,
		"mag": w.mag_left if w != null else 0, "reload": w.reload_left if w != null else 0.0,
		"total": w.reload_total if w != null else 0.0, "ticks": w.reload_ticks if w != null else -1,
		"hp": h.hp() if h != null else 0.0})
	# Keep the newest point at least `window` old (the rewind's target) and everything after it.
	var edge := _clock - window() + 0.0001
	while _log.size() > 1 and float(_log[1]["t"]) <= edge:
		_log.pop_front()
	while not _shots.is_empty() and float(_shots[0]["t"]) < float(_log[0]["t"]):
		_shots.pop_front()


## Evolved: a player's shot is remembered for the echo (never the echo's own).
func on_shot(shot: Node2D) -> void:
	if not evolved() or shot == null or not is_instance_valid(game.player):
		return
	if StringName(shot.get(&"source_patch")) == SOURCE:
		return
	var v: Variant = shot.get(&"velocity")
	if not (v is Vector2):
		return
	_shots.append({"t": _clock, "off": shot.global_position - game.player.global_position, "vel": v,
		"dmg": float(shot.get(&"damage"))})


## The rewind. False (nothing spent, a small cue) while it cools, in a turn fight, or with no path
## recorded yet.
func rewind() -> bool:
	if cooldown > 0.0 or game.turn_fight() or not is_instance_valid(game.player) or _log.size() < 2:
		refused += 1
		_refused_at = Time.get_ticks_msec()
		return false
	var body := game.player
	var from := body.global_position
	var i := _clear_from(0)
	var s: Dictionary = _log[i]
	var to: Vector2 = s["at"]
	# The path back, newest first (UndoFx runs a ghost along it).
	var path: Array[Vector2] = []
	for j in range(_log.size() - 1, i - 1, -1):
		var p: Vector2 = _log[j]["at"]
		if path.is_empty() or path[path.size() - 1].distance_to(p) >= 2.0:
			path.append(p)
	if path.is_empty() or path[0].distance_to(from) >= 2.0:
		path.insert(0, from)
	var mover := Component.find(body, Mover) as Mover
	if mover != null and mover.is_dashing():
		mover.stop()
	body.global_position = to
	body.set(&"velocity", Vector2.ZERO)
	var h := Component.find(body, Health) as Health
	if h != null:
		h.grant_invulnerability(Tuning.card_undo_iframes)
	var mag := false
	if state >= ONE:
		mag = _restore_mag(s)
	var healed := 0.0
	if state >= OVERCLOCKED and not hearts_spent and h != null and not h.dead:
		var lost := float(s["hp"]) - h.hp()
		if lost > 0.001:
			h.heal(lost)
			healed = lost
			hearts += lost
			hearts_spent = true
	last_back = _clock - float(s["t"])
	if evolved():
		_start_echo(i)
	used += 1
	last_from = from
	last_to = to
	cooldown = Tuning.card_undo_cooldown
	_rewound_at = Time.get_ticks_msec()
	_log = []
	_shots = []
	_pairs(from, last_back)
	if is_instance_valid(fx):
		fx.call(&"rewind", path, body.get_node_or_null(^"Kit"), healed, mag)
	return true


## M134.1 STRATEGY MODE's REWIND (an action on your turn; the key does nothing in a turn fight):
## the player back to the first of `marks` (CardStrategy's turn-start spots: the start of your last
## turn, then of this one) the body fits on now, as a rewind does: i-frames, 1.0 that gun's magazine,
## OVERCLOCKED the hearts lost since (once a room), the cooldown (game time: the enemies' turns run it),
## REWIND's look. No echo (a held turn logs no path). False (a small cue) while it cools or when no
## spot fits.
func turn_rewind(marks: Array) -> bool:
	var s := {}
	if cooldown <= 0.0 and is_instance_valid(game.player):
		for m: Dictionary in marks:
			if _fits(m["at"] as Vector2):
				s = m
				break
	if s.is_empty():
		refused += 1
		_refused_at = Time.get_ticks_msec()
		return false
	var body := game.player
	var from := body.global_position
	var to: Vector2 = s["at"]
	body.global_position = to
	body.set(&"velocity", Vector2.ZERO)
	var h := Component.find(body, Health) as Health
	if h != null:
		h.grant_invulnerability(Tuning.card_undo_iframes)
	var mag := false
	if state >= ONE:
		mag = _restore_mag(s)
	var healed := 0.0
	if state >= OVERCLOCKED and not hearts_spent and h != null and not h.dead:
		var lost := float(s["hp"]) - h.hp()
		if lost > 0.001:
			h.heal(lost)
			healed = lost
			hearts += lost
			hearts_spent = true
	last_back = 0.0
	used += 1
	last_from = from
	last_to = to
	cooldown = Tuning.card_undo_cooldown
	_rewound_at = Time.get_ticks_msec()
	_log = []
	_shots = []
	_pairs(from, window())
	if is_instance_valid(fx):
		var path: Array[Vector2] = [from, to]
		fx.call(&"rewind", path, body.get_node_or_null(^"Kit"), healed, mag)
	return true


## M138.2: a rewind from `from`, `back` game seconds back: BLOWBACK vents there, CTRL+Z rebuilds the
## crates broken since (each module asks its own pair).
func _pairs(from: Vector2, back: float) -> void:
	var hot := game.card.module("overheat")
	if hot != null:
		hot.call(&"blowback", from)
	var crates := game.card.module("crates")
	if crates != null:
		crates.call(&"unbreak", back)


## M134.1: the player's body fits on `at` now (no wall, no enemy body).
func _fits(at: Vector2) -> bool:
	var body := game.player
	for c in body.get_children():
		if c is CollisionShape2D and (c as CollisionShape2D).shape != null:
			var q := PhysicsShapeQueryParameters2D.new()
			q.shape = (c as CollisionShape2D).shape
			q.collision_mask = Tuning.LAYER_WORLD | Tuning.LAYER_ENEMY_BODY
			q.exclude = [body.get_rid()]
			q.transform = Transform2D(0.0, at)
			return body.get_world_2d().direct_space_state.intersect_shape(q, 1).is_empty()
	return true


## The first recorded point from `i` on that the player's body fits on now (no wall, no enemy body:
## a door shut since, a foe standing there); the newest when none does.
func _clear_from(i: int) -> int:
	var body := game.player
	var shape: Shape2D = null
	for c in body.get_children():
		if c is CollisionShape2D and (c as CollisionShape2D).shape != null:
			shape = (c as CollisionShape2D).shape
			break
	if shape == null:
		return i
	var space := body.get_world_2d().direct_space_state
	var q := PhysicsShapeQueryParameters2D.new()
	q.shape = shape
	q.collision_mask = Tuning.LAYER_WORLD | Tuning.LAYER_ENEMY_BODY
	q.exclude = [body.get_rid()]
	for j in range(i, _log.size()):
		q.transform = Transform2D(0.0, _log[j]["at"] as Vector2)
		if space.intersect_shape(q, 1).is_empty():
			return j
	return _log.size() - 1


## 1.0: the gun in hand as it was (its rounds and its reload), when it is the same gun. M138.1: true
## when that gave something back (rounds, or a reload undone: UndoFx's magazine icon).
func _restore_mag(s: Dictionary) -> bool:
	var w: Weapon = game.loadout().current() if game.loadout() != null else null
	if w == null or s["gun"] != w or not w.has_magazine():
		return false
	var back := int(s["mag"]) > w.mag_left or (w.reloading() and float(s["reload"]) <= 0.0)
	rounds += maxi(0, int(s["mag"]) - w.mag_left)
	w.mag_left = int(s["mag"])
	w.reload_left = float(s["reload"])
	w.reload_total = float(s["total"])
	w.reload_ticks = int(s["ticks"])
	return back


## Evolved: the echo walks the undone path (from point `i` on) again, firing the shots fired on it.
func _start_echo(i: int) -> void:
	var t0 := float(_log[i]["t"])
	var path: Array = []
	for j in range(i, _log.size()):
		path.append([float(_log[j]["t"]) - t0, _log[j]["at"]])
	var shots: Array = []
	for sh: Dictionary in _shots:
		if float(sh["t"]) >= t0:
			var d := sh.duplicate()
			d["t"] = float(sh["t"]) - t0
			shots.append(d)
	echo = {"path": path, "shots": shots, "len": _clock - t0, "clock": 0.0, "at": path[0][1]}
	echoes += 1
	evo_sign()


## Evolved: one tick of the running echo.
func _echo_tick(delta: float) -> void:
	if echo.is_empty():
		return
	var clock := float(echo["clock"]) + delta
	echo["clock"] = clock
	var path: Array = echo["path"]
	var at: Vector2 = path[path.size() - 1][1]
	for j in range(1, path.size()):
		if float(path[j][0]) >= clock:
			var a: Array = path[j - 1]
			var b: Array = path[j]
			var u := clampf((clock - float(a[0])) / maxf(0.0001, float(b[0]) - float(a[0])), 0.0, 1.0)
			at = (a[1] as Vector2).lerp(b[1] as Vector2, u)
			break
	echo["at"] = at
	var shots: Array = echo["shots"]
	while not shots.is_empty() and float(shots[0]["t"]) <= clock:
		var sh: Dictionary = shots.pop_front()
		RunState.spawn(Shooter.PROJECTILE, at + (sh["off"] as Vector2), {&"kind": &"player_projectile", &"faction": &"player",
			&"velocity": sh["vel"], &"damage": float(sh["dmg"]) * Tuning.card_undo_echo_mult, &"source_patch": SOURCE})
		echo_shots += 1
	if clock >= float(echo["len"]):
		echo = {}


## Where the echo stands now (INF: none).
func echo_at() -> Vector2:
	if echo.is_empty():
		return Vector2.INF
	return echo["at"] as Vector2


func widget_state() -> Dictionary:
	var now := Time.get_ticks_msec()
	return {"level": state, "ready": clampf(1.0 - cooldown / maxf(0.01, Tuning.card_undo_cooldown), 0.0, 1.0),
		"secs": roundi(window()), "heart": not hearts_spent, "echo": not echo.is_empty(), "evo": evolved(),
		"flash": now - _rewound_at < 500, "no": now - _refused_at < 400}
