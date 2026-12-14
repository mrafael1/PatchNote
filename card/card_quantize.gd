class_name CardQuantize
extends RefCounted
## M138 (owner approved the playable mockup v46 2026-12-15, `.check/mockups/v46/rhythm.html`): the
## QUANTIZE legendary, Timer + Clock + Infinite ammo anywhere on the card. A fight room (normal, elite or
## cache; never the boss's, the tutorial or the training ground) SNAPS to its own floor tiles on the
## CLOCK's first tick after the fight is on, and stays snapped while enemies are left:
## - The world is held between the beats (a RunState pause, PAUSE: every enemy, shot and pickup holds)
##   while the run's clock goes on (RunState.CLOCK_HOLDS), so the beat stays the CLOCK's: a tick every
##   Tuning.card_clock_period game seconds from game time 0.
## - You step ONE tile per move key, only inside Tuning.card_quantize_window of a tick (ON THE BEAT; one
##   action per window). Off the beat it is a MISS: no step, that beat's shot skipped, the combo reset.
##   A wall or a body in the way is a bump (no step, no miss). A beat without a key keeps the combo.
## - On every tick Infinite ammo's gun fires once by itself at the pointer (its real shots, run to their
##   end at once as STRATEGY MODE's); the combo (x2 from Tuning.card_quantize_x2 on-beat actions in a
##   row, x3 from card_quantize_x3) multiplies its damage and the kill's bits. Clock's own x1.25 waits.
## - The enemies step one tile a beat on telegraphed patterns, planned one beat ahead (QuantizeView draws
##   them red): CHASE (steps toward you every other beat; a step onto your tile is a bite), SHOOT (a
##   3-beat loop: idle, aim, fire; its shot steps one tile a beat), CHARGE (walks its row; shares your row
##   or column: a beat's tell, then Tuning.card_quantize_charge tiles a beat, dizzy after). A bite, a
##   charge or a grid shot lands when the window closes (you had the whole window to leave).
## - Timer's part: the par clock counts down one period a beat (the plate shows PAR n BEATS); a par
##   beaten pays Timer's own reward, times the best combo multiplier of the fight (on_room_cleared).
## - Pickups sit where they fell (stepping on a tile takes what lies on it); on the clear the room's
##   pickups fly to you (Tuning.card_quantize_vacuum).
## No dash (the dash key does nothing in a snapped room). Boss rooms stay real time (M138: a plate says
## so). It cannot form with STRATEGY MODE (six modules), and on() is false if both were ever on the card.
## Nothing here draws from any RNG, and a run without QUANTIZE never builds a node or pauses here.

const PAUSE := &"card_quantize"
const CHASE := "chase"
const SHOOT := "shoot"
const CHARGE := "charge"
## Enemy scripts (their file names) that shoot or charge; every other common chases. The spy (the
## shooter archetype), the worm (lancer) and the trojan (tank) by their archetype; elites and champions
## charge (QuantizeView's table in PLAN 2.73).
const SHOOT_SCRIPTS: Array[String] = ["heap_pointer", "network_lagspike", "network_ping", "raster_deadpx", "raster_tear", "source_merge"]
const CHARGE_SCRIPTS: Array[String] = ["heap_racer"]
const MULT_META := &"card_quantize_mult"   ## a shot of the beat's: the combo multiplier it carries
const BEAT_META := &"card_clock_beat"      ## ClockFx tints and rings a shot with it (mod_clock.gd BEAT)
const BASE := &"card_quantize_base"        ## a body's Kit: where it rests (the glides and the stumble move it)
const DIRS := {&"move_left": Vector2i(-1, 0), &"move_right": Vector2i(1, 0), &"move_up": Vector2i(0, -1), &"move_down": Vector2i(0, 1)}
const STEP := 1.0 / 60.0
const LAND_STEPS := 240
const GLIDE_MS := 90         ## a body's step shows over this (its sprite only: the body is on its tile at once)
const SWEEP_MS := 500        ## the snap's seams light row by row over this
const FX_MS := 140
const SIGN_MS := 700

var game: CardGame
var snapped := false
var snap_beat := -1
var snap_ms := -100000       ## real msec of the snap (the sweep)
var beat_ms := -100000       ## ...of the last tick (the seams' pulse)
var miss_ms := -100000
var hurt_ms := -100000
var ticked := -1             ## the last tick run
var resolved := -1           ## the last window closed
var tile := Vector2i.ZERO    ## the player's tile
var prev_tile := Vector2i.ZERO   ## ...at the last tick (a grid shot crossing you)
var foes: Array = []         ## [{node, tile, pat, ph, st, dir, cdir, dizzy, plan, bite, sweep}]
var shots: Array = []        ## the enemies' grid shots [{at, prev, d, ms}]
var combo := 0               ## on-beat actions in a row
var best := 0                ## the fight's best combo
var used := -100             ## the beat whose window took an action
var stumble := -100          ## the beat a MISS skipped
var pointer := Vector2.INF   ## tests and tools: the pointer in world px (INF: the mouse's)
var test_t := -1.0           ## tests and tools: the game time read (-1: now)
var fx: Array = []           ## [{k: "tracer", from, to, at}]
var signs: Array = []        ## [{s, at (world px), ramp, i, ms}]
var room_mult := 1           ## the best combo multiplier of the room's snapped fight (Timer's part)
var room_index := -1         ## ...its room
## Tests and the captures.
var snaps := 0
var steps := 0
var bumps := 0
var misses := 0
var auto_shots := 0
var shot_beats: Array[int] = []
var hits := 0                ## bites, charges and grid shots that landed on your tile
var bonus := 0               ## bits Timer's part paid on top
var combo_bits := 0          ## bits the combo added to kills
var _walk := {}              ## Vector2i -> true: the room's free floor tiles
var _wait := -1              ## the tick a fight waits for to snap (-1: none yet)
var _firing := false
var _fire_mult := 1
var _big: Array = []
var _glides := {}            ## Node2D (a body's Kit) -> [offset from, base position, start msec]
var _stick := Vector2i.ZERO
var _vacuum_until := -1.0


func _init(p_game: CardGame = null) -> void:
	game = p_game


# --- when it runs ------------------------------------------------------------------------------

## QUANTIZE is on the card, in a real run (never with STRATEGY MODE: one fight mode).
func on() -> bool:
	return game != null and game.card != null and game.card.has_combo(CardCombos.QUANTIZE) \
			and game.tutorial == null and game.training == null \
			and not (game.strategy != null and game.strategy.on_card())


static func period() -> float:
	return maxf(Tuning.card_clock_period, 0.01)


static func window() -> float:
	return Tuning.card_quantize_window


## The game time read now (a test or a tool may set it).
func now() -> float:
	return test_t if test_t >= 0.0 else RunState.game_time


## A room QUANTIZE snaps: a fight room (never the boss's).
static func fight_room(r: StageRoom) -> bool:
	return r != null and r.kind in [StageRoom.NORMAL, StageRoom.ELITE, StageRoom.CACHE]


func _room_live() -> bool:
	if game == null or game.ended != &"" or game.stage == null or not is_instance_valid(game.player):
		return false
	if game.terminal != null and game.terminal.is_open:
		return false
	if not game._warp.is_empty() or is_instance_valid(game.route):
		return false
	if game.legend_show != null and game.legend_show.busy():
		return false
	if game.hotfix != null and game.hotfix.is_open():
		return false
	return not game.room().cleared and game.enemies_left() > 0


## A fight QUANTIZE would snap now.
func wanted() -> bool:
	return on() and _room_live() and fight_room(game.room())


## M138: a boss fight with QUANTIZE on the card (real time; the plate says so).
func boss_real_time() -> bool:
	return on() and _room_live() and game.room().kind == StageRoom.BOSS


## The combo multiplier of `c` actions in a row.
static func mult_of(c: int) -> int:
	if c >= Tuning.card_quantize_x3:
		return 3
	if c >= Tuning.card_quantize_x2:
		return 2
	return 1


func mult() -> int:
	return mult_of(combo)


## Game time `t` is inside a tick's window (either side).
static func on_beat_at(t: float) -> bool:
	var p := period()
	return absf(t - float(roundi(t / p)) * p) <= window() + 0.00001


## The window is open now (the pointer's violet ticks, the bar's blocks).
func in_window() -> bool:
	return snapped and on_beat_at(now())


## Timer's par in beats: the beats left (-1: no par clock running).
func par_beats() -> int:
	var t := _timer()
	if t == null or not bool(t.get(&"running")):
		return -1
	return ceili(float(t.get(&"left")) / period() - 0.001)


func _timer() -> CardModule:
	return game.card.module("timer") if game != null and game.card != null else null


# --- the tick ----------------------------------------------------------------------------------

## Every physics tick of the run (CardGame, before the pause test: the snap holds the tree).
func tick(delta: float) -> void:
	if snapped:
		if not on() or not _room_live() or not fight_room(game.room()):
			unsnap(game != null and game.stage != null and game.ended == &"" and game.enemies_left() == 0)
			return
		if RunState.is_paused_except(PAUSE):
			return   # the pause menu, a panel: the beat waits with the clock
		_land_all()
		_poll_stick()
		advance_to(now())
		_land_all()
		if snapped and game.enemies_left() == 0:
			unsnap(true)
		return
	_vacuum(delta)
	if not wanted() or game.get_tree().paused or Engine.get_physics_frames() <= game._spawned_frame + 1:
		if not wanted():
			_wait = -1
		return
	var p := period()
	if _wait < 0:
		_wait = floori(now() / p + 0.00001) + 1
	if now() >= _wait * p - 0.00001:
		snap(_wait)


## M138.1 (owner review of M138: a MISS still floated at x3): a MISS sign lives one beat (a period, real
## msec) at most, and the next on-beat action takes it off (_clear_signs).
func miss_life_ms() -> int:
	return mini(SIGN_MS, roundi(period() * 1000.0))


## Takes every sign reading `s` off.
func _clear_signs(s: String) -> void:
	signs = signs.filter(func(e: Dictionary) -> bool: return String(e["s"]) != s)


## Every frame (CardGame._process): the bodies' glides, the stumble, the effects keep moving.
func frame() -> void:
	if not snapped and _glides.is_empty():
		return
	var ms := Time.get_ticks_msec()
	var calm := SaveGame.reduce_flashing()
	for kit: Variant in _glides.keys():
		if not is_instance_valid(kit):
			_glides.erase(kit)
			continue
		var g: Array = _glides[kit]
		var u := clampf(float(ms - int(g[2])) / GLIDE_MS, 0.0, 1.0)
		var off: Vector2 = Vector2(g[0]) * (1.0 - u)
		if not calm and u < 1.0:
			off.y -= sin(u * PI) * 3.0 * CardGame.WORLD_PX
		(kit as Node2D).position = Vector2(g[1]) + off
		if u >= 1.0:
			_glides.erase(kit)
	if snapped:
		var me := _kit(game.player)
		if me != null and not _glides.has(me) and not calm:
			var shake := ms - miss_ms < 250
			me.position = _base(me) + (Vector2((1.0 if (ms / 25) % 2 == 0 else -1.0) * CardGame.WORLD_PX, 0) if shake else Vector2.ZERO)
		for c in game.world.get_children():
			if c is KitFx and c.process_mode != Node.PROCESS_MODE_ALWAYS:
				c.process_mode = Node.PROCESS_MODE_ALWAYS   # a poof or a spark plays on in the held world


## Runs every tick and every closing window up to game time `t` (in order).
func advance_to(t: float) -> void:
	var p := period()
	var w := window()
	while snapped:
		var next_tick := float(ticked + 1) * p
		var next_res := float(resolved + 1) * p + w
		if next_tick <= t + 0.00001 and next_tick <= next_res:
			ticked += 1
			_on_tick(ticked)
		elif next_res <= t + 0.00001:
			resolved += 1
			_on_resolve(resolved)
		else:
			break


# --- the snap ----------------------------------------------------------------------------------

## The room snaps on tick `beat`: the world held, every body on its nearest free tile, the enemy shots
## on the grid, the next beat planned.
func snap(beat: int) -> void:
	snapped = true
	snaps += 1
	snap_beat = beat
	ticked = beat
	resolved = beat
	used = -100
	stumble = -100
	combo = 0
	best = 0
	room_mult = 1
	room_index = game.current
	snap_ms = Time.get_ticks_msec()
	beat_ms = snap_ms
	foes = []
	shots = []
	_walk_map()
	RunState.set_pause(PAUSE, true)
	HumanInput.turn_hold = true
	if game.player is CharacterBody2D:
		(game.player as CharacterBody2D).velocity = Vector2.ZERO
	var mv := Component.find(game.player, Mover) as Mover
	if mv != null:
		mv.stop()
	tile = _free_near(tile_of(game.player.global_position), {})
	_place(game.player, tile)
	prev_tile = tile
	_adopt()
	for b in game.get_tree().get_nodes_in_group(&"enemy_projectile"):
		var q := b as Node2D
		if q == null or q.is_queued_for_deletion():
			continue
		var at := tile_of(q.global_position)
		var v: Variant = q.get(&"velocity")
		var d := _axis(v as Vector2 if v is Vector2 else Vector2.ZERO)
		if walkable(at) and d != Vector2i.ZERO:
			shots.append({"at": at, "prev": at, "d": d, "ms": snap_ms})
		if q.get_parent() != null:
			q.get_parent().remove_child(q)
		q.queue_free()
	_scale_big()
	_plan_all(beat + 1)
	game._quantize_views()


## Real time again (the room cleared, left, the run over, the combo gone). `cleared`: the fight was won
## here (the pickups fly to you; Timer's part reads the best multiplier).
func unsnap(cleared := false) -> void:
	if not snapped:
		return
	snapped = false
	_wait = -1
	room_mult = mult_of(best)
	RunState.set_pause(PAUSE, false)
	HumanInput.turn_hold = false
	_unscale_big()
	_glides.clear()
	_rest(game.player)
	for f: Dictionary in foes:
		_rest(f.get("node"))
	foes = []
	shots = []
	if cleared:
		_vacuum_until = RunState.real_time() + Tuning.card_quantize_vacuum


## CardGame.enter_room (before the modules hear it): a snapped fight left behind ends.
func on_room_entered(_r: StageRoom) -> void:
	unsnap(false)
	_wait = -1
	room_index = -1
	room_mult = 1


## CardGame: the room was cleared (after the modules: Timer has paid). Timer's part: a par beaten pays
## its reward again times (the fight's best multiplier - 1), on top.
func on_room_cleared(r: StageRoom) -> void:
	if not on() or r == null or r.index != room_index:
		return
	var t := _timer()
	var m := room_mult
	room_index = -1
	room_mult = 1
	if t == null or String(t.get(&"clock")) != "won" or m <= 1:
		return
	var extra := int(t.get(&"last_pay")) * (m - 1)
	if extra <= 0:
		return
	bonus += extra
	game.bits += extra
	game.bits_found += extra
	if is_instance_valid(game.player):
		_sign("PAR x%d +%d" % [m, extra], game.player.global_position + Vector2(0, -90), "gold", 4)


# --- tiles -------------------------------------------------------------------------------------

static func tile_of(p: Vector2) -> Vector2i:
	return Vector2i(floori(p.x / Tuning.TILE), floori(p.y / Tuning.TILE))


static func center(c: Vector2i) -> Vector2:
	return StageRoom.tile_center(c.x, c.y)


## The room's free floor tiles: inside the walls, off the blocks, the props and the station.
func _walk_map() -> void:
	_walk = {}
	var r := game.room()
	var walls := r.wall_rects()
	for y in range(2, StageRoom.rows - 1):
		for x in range(1, StageRoom.cols - 1):
			var box := Rect2(Vector2(x, y) * Tuning.TILE, Vector2(Tuning.TILE, Tuning.TILE)).grow(-8.0)
			var free := true
			for w: Rect2 in walls:
				if w.intersects(box):
					free = false
					break
			if free:
				_walk[Vector2i(x, y)] = true


func walkable(c: Vector2i) -> bool:
	return _walk.has(c)


## The free floor tiles (QuantizeView's seams).
func floor_tiles() -> Array:
	return _walk.keys()


func foe_at(c: Vector2i) -> Dictionary:
	for f: Dictionary in foes:
		if _alive(f) and Vector2i(f["tile"]) == c:
			return f
	return {}


## The walkable tile nearest `c` that no body (and nothing in `taken`) holds, rings outward in reading
## order (no draw).
func _free_near(c: Vector2i, taken: Dictionary) -> Vector2i:
	for d in range(0, maxi(StageRoom.cols, StageRoom.rows)):
		for y in range(c.y - d, c.y + d + 1):
			for x in range(c.x - d, c.x + d + 1):
				if maxi(absi(x - c.x), absi(y - c.y)) != d:
					continue
				var q := Vector2i(x, y)
				if walkable(q) and not taken.has(q) and foe_at(q).is_empty():
					return q
	return c


static func _axis(v: Vector2) -> Vector2i:
	if v.length() < 0.001:
		return Vector2i.ZERO
	if absf(v.x) >= absf(v.y):
		return Vector2i(1 if v.x > 0.0 else -1, 0)
	return Vector2i(0, 1 if v.y > 0.0 else -1)


static func _kit(n: Node) -> Node2D:
	return n.get_node_or_null(^"Kit") as Node2D if is_instance_valid(n) else null


## Body `n` stands on tile `c` (its sprite glides there from where it stood).
func _place(n: Node, c: Vector2i) -> void:
	var body := n as Node2D
	if body == null:
		return
	var to := center(c)
	var kit := _kit(body)
	if kit != null and to != body.global_position:
		var base := _base(kit)
		var off := (body.global_position - to) + (kit.position - base)
		_glides[kit] = [off, base, Time.get_ticks_msec()]
		kit.position = base + off
	body.global_position = to
	_sync_body(body)


## The physics server takes a moved kinematic body's place only on its next step, and a held tree does not
## step it: the beat's shots (rays) would hit the enemy where it stood when the room snapped. Flipping the
## body to static and back makes the server take the new place at once (a kinematic body's first place).
static func _sync_body(body: Node2D) -> void:
	var b := body as CharacterBody2D
	if b == null or not b.is_inside_tree() or not b.get_tree().paused:
		return
	var rid := b.get_rid()
	PhysicsServer2D.body_set_mode(rid, PhysicsServer2D.BODY_MODE_STATIC)
	PhysicsServer2D.body_set_mode(rid, PhysicsServer2D.BODY_MODE_KINEMATIC)
	PhysicsServer2D.body_set_state(rid, PhysicsServer2D.BODY_STATE_TRANSFORM, b.global_transform)


## A body's Kit (its sprite) where it rests on its body (kept while the room is snapped: the glides and
## the stumble move it from there).
static func _base(kit: Node2D) -> Vector2:
	if not kit.has_meta(BASE):
		kit.set_meta(BASE, kit.position)
	return kit.get_meta(BASE)


static func _rest(n: Variant) -> void:
	var kit := _kit(n as Node) if is_instance_valid(n) else null
	if kit != null and kit.has_meta(BASE):
		kit.position = kit.get_meta(BASE)
		kit.remove_meta(BASE)


# --- the enemies -------------------------------------------------------------------------------

static func _alive(f: Dictionary) -> bool:
	var n: Variant = f.get("node")
	if not is_instance_valid(n) or (n as Node).is_queued_for_deletion():
		return false
	var h := Component.find(n as Node, Health) as Health
	return h == null or not h.dead


## The enemy's beat pattern (CHASE, SHOOT or CHARGE).
static func pattern_of(e: Node) -> String:
	if e.get(&"card_elite") == true or e.has_meta(&"card_champion"):
		return CHARGE
	var arch: Variant = e.get(&"archetype")
	if arch != null:
		match StringName(arch):
			&"shooter":
				return SHOOT
			&"lancer", &"tank":
				return CHARGE
	var s := e.get_script() as Script
	var file := s.resource_path.get_file().get_basename() if s != null else ""
	if file in SHOOT_SCRIPTS:
		return SHOOT
	if file in CHARGE_SCRIPTS:
		return CHARGE
	if arch == null and CardFoes.look_of(e) == "spy":
		return SHOOT   # the stage 1 spy (enemy_shooter.gd has no archetype)
	return CHASE


## The enemies in the room join the grid (new ones: a split, a late spawn), in spawn order, then by
## where they stand; the dead leave it.
func _adopt() -> void:
	foes = foes.filter(func(f: Dictionary) -> bool: return _alive(f))
	var known := {}
	for f: Dictionary in foes:
		known[f["node"]] = true
	var fresh: Array[Node2D] = []
	for e in game.get_tree().get_nodes_in_group(&"enemy"):
		if e is Node2D and not e.is_queued_for_deletion() and not known.has(e) and e.get(&"card_boss") != true:
			fresh.append(e as Node2D)
	fresh.sort_custom(func(a: Node2D, b: Node2D) -> bool:
		var ka := CardHotfix._order(a)
		var kb := CardHotfix._order(b)
		if ka != kb:
			return ka < kb
		var ta := tile_of(a.global_position)
		var tb := tile_of(b.global_position)
		return ta.y < tb.y or (ta.y == tb.y and ta.x < tb.x))
	for e: Node2D in fresh:
		var at := _free_near(tile_of(e.global_position), {tile: true})
		var f := {"node": e, "tile": at, "pat": pattern_of(e), "ph": foes.size() % 2, "st": "walk",
			"dir": 1 if foes.size() % 2 == 0 else -1, "cdir": Vector2i.ZERO, "dizzy": 0, "plan": {}, "bite": null, "sweep": []}
		foes.append(f)
		_place(e, at)
		if e is CharacterBody2D:
			(e as CharacterBody2D).velocity = Vector2.ZERO


func _toward(f: Dictionary) -> Vector2i:
	var d := tile - Vector2i(f["tile"])
	if absi(d.x) >= absi(d.y):
		return Vector2i(signi(d.x), 0)
	return Vector2i(0, signi(d.y))


## The tiles from `f` along `d`, `n` at most, up to a wall.
func lane(f: Dictionary, d: Vector2i, n: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var c := Vector2i(f["tile"])
	for i in n:
		c += d
		if not walkable(c):
			break
		out.append(c)
	return out


func _plan_all(n: int) -> void:
	for f: Dictionary in foes:
		if _alive(f):
			f["plan"] = plan(f, n)


## What enemy `f` does on beat `n` (drawn red until then): {k: idle / step / aim / fire / tell /
## charge / dizzy, at, d, lane}.
func plan(f: Dictionary, n: int) -> Dictionary:
	var at := Vector2i(f["tile"])
	match String(f["pat"]):
		CHASE:
			if (n + int(f["ph"])) % 2 != 0:
				return {"k": "idle"}
			var d := _toward(f)
			if d == Vector2i.ZERO:
				return {"k": "idle"}
			var to := at + d
			if not walkable(to) or (to != tile and not foe_at(to).is_empty()):
				# The other axis when the straight way is shut (a block, a body).
				var dd := tile - at
				var alt := Vector2i(0, signi(dd.y)) if d.x != 0 else Vector2i(signi(dd.x), 0)
				if alt != Vector2i.ZERO and walkable(at + alt) and (at + alt == tile or foe_at(at + alt).is_empty()):
					to = at + alt
			return {"k": "step", "at": to}
		SHOOT:
			var p := (n + int(f["ph"])) % 3
			if p == 1:
				f["cdir"] = _toward(f)
				return {"k": "aim", "d": f["cdir"]}
			if p == 2 and Vector2i(f["cdir"]) != Vector2i.ZERO:
				return {"k": "fire", "d": f["cdir"]}
			return {"k": "idle"}
	# CHARGE
	if int(f["dizzy"]) > 0:
		return {"k": "dizzy"}
	if String(f["st"]) in ["tell", "charge"]:
		f["st"] = "charge"
		return {"k": "charge", "d": f["cdir"], "lane": lane(f, Vector2i(f["cdir"]), Tuning.card_quantize_charge)}
	var dx := tile.x - at.x
	var dy := tile.y - at.y
	var lined := (dx == 0 and dy != 0 and absi(dy) <= Tuning.card_quantize_lane) or (dy == 0 and dx != 0 and absi(dx) <= Tuning.card_quantize_lane)
	if lined:
		var cd := Vector2i(signi(dx), signi(dy))
		var l := lane(f, cd, maxi(absi(dx), absi(dy)))
		if l.size() == maxi(absi(dx), absi(dy)):   # nothing but floor between
			f["st"] = "tell"
			f["cdir"] = cd
			return {"k": "tell", "d": cd, "lane": lane(f, cd, 40)}
	var step := Vector2i(int(f["dir"]), 0)
	if not walkable(at + step) or not foe_at(at + step).is_empty() or at + step == tile:
		f["dir"] = -int(f["dir"])
		step = Vector2i(int(f["dir"]), 0)
	return {"k": "step", "at": at + step}


func _move(f: Dictionary, c: Vector2i) -> void:
	f["tile"] = c
	_place(f["node"], c)


## Tick `n`: the enemy shots step, the enemies act on their plans, the gun fires (not after a MISS).
func _on_tick(n: int) -> void:
	beat_ms = Time.get_ticks_msec()
	var clock := game.card.module("clock")
	if clock != null:
		clock.set(&"ticks", int(clock.get(&"ticks")) + 1)   # CardSound's tick
	var t := _timer()
	if t != null:
		t.call(&"tick", period())   # Timer's par counts down a beat at a time
	prev_tile = tile
	_adopt()
	for b: Dictionary in shots:
		b["prev"] = b["at"]
		b["at"] = Vector2i(b["at"]) + Vector2i(b["d"])
		b["ms"] = beat_ms
	shots = shots.filter(func(b: Dictionary) -> bool: return walkable(Vector2i(b["at"])))
	for f: Dictionary in foes:
		if not _alive(f):
			continue
		var p: Dictionary = f["plan"]
		f["bite"] = null
		f["sweep"] = []
		match String(p.get("k", "idle")):
			"step":
				var to := Vector2i(p["at"])
				if to == tile and String(f["pat"]) == CHASE:
					f["bite"] = to
				elif walkable(to) and foe_at(to).is_empty() and to != tile:
					_move(f, to)
			"fire":
				var at := Vector2i(f["tile"]) + Vector2i(p["d"])
				if walkable(at):
					shots.append({"at": at, "prev": Vector2i(f["tile"]), "d": p["d"], "ms": beat_ms})
			"charge":
				var cur := Vector2i(f["tile"])
				var d := Vector2i(p["d"])
				var sweep: Array[Vector2i] = []
				var stop := false
				for i in Tuning.card_quantize_charge:
					var nx := cur + d
					if not walkable(nx) or not foe_at(nx).is_empty():
						stop = true
						break
					sweep.append(nx)
					if nx == tile:
						stop = true
						break
					cur = nx
				f["sweep"] = sweep
				_move(f, cur)
				if stop:
					f["st"] = "walk"
					f["dizzy"] = Tuning.card_quantize_dizzy
					f["cdir"] = Vector2i.ZERO
			"dizzy":
				f["dizzy"] = int(f["dizzy"]) - 1
	if stumble != n:
		_auto_fire(n)


## The window of beat `n` closes: what landed on your tile hurts, then beat n + 1 is planned.
func _on_resolve(n: int) -> void:
	for f: Dictionary in foes:
		if not _alive(f):
			continue
		if f["bite"] != null and Vector2i(f["bite"]) == tile:
			_hurt(Vector2i(f["tile"]))
		elif tile in (f["sweep"] as Array):
			_hurt(Vector2i(f["tile"]))
		f["bite"] = null
		f["sweep"] = []
	var keep: Array = []
	for b: Dictionary in shots:
		var cross := Vector2i(b["prev"]) == tile and Vector2i(b["at"]) == prev_tile and prev_tile != tile
		if Vector2i(b["at"]) == tile or cross:
			_hurt(Vector2i(b["at"]))
		else:
			keep.append(b)
	shots = keep
	_plan_all(n + 1)


func _hurt(from: Vector2i) -> void:
	hits += 1
	combo = 0
	hurt_ms = Time.get_ticks_msec()
	if not is_instance_valid(game.player):
		return
	var h := Component.find(game.player, Health) as Health
	if h != null and h.take(DamageInfo.make(Tuning.card_quantize_hurt, &"contact", &"enemy", center(from))):
		_sign("-1", game.player.global_position + Vector2(0, -66), "red", 3)


# --- your step ---------------------------------------------------------------------------------

## A move key `d` at game time `t` (-1: now). "step", "bump" (on the beat, blocked), "miss" (off the
## beat), "used" (the window already took an action), "" (not snapped).
func step(d: Vector2i, t := -1.0) -> String:
	if not snapped or d == Vector2i.ZERO:
		return ""
	if t < 0.0:
		t = now()
	var n := roundi(t / period())
	if not on_beat_at(t):
		_miss(n)
		return "miss"
	if used == n or stumble == n:
		return "used"
	used = n
	var to := tile + d
	var out := "bump"
	if walkable(to) and foe_at(to).is_empty():
		tile = to
		_place(game.player, to)
		_take_pickups(to)
		steps += 1
		out = "step"
	else:
		bumps += 1
	combo += 1
	best = maxi(best, combo)
	_clear_signs("MISS")   # M138.1: a good beat takes the last MISS off at once
	return out


func _miss(n: int) -> void:
	stumble = n
	misses += 1
	combo = 0
	miss_ms = Time.get_ticks_msec()
	if is_instance_valid(game.player):
		_sign("MISS", game.player.global_position + Vector2(0, -72), "red", 3, miss_life_ms())
	if game.sound != null:
		game.sound.play(&"pick_take", 0.0, 0.5)


## What lies on tile `c` is taken (bits, hearts: they wait where they fell while the room is held).
func _take_pickups(c: Vector2i) -> void:
	var at := center(c)
	for p in game.get_tree().get_nodes_in_group(&"pickup"):
		var q := p as Node2D
		if q == null or q.is_queued_for_deletion() or not q.has_method(&"take"):
			continue
		if absf(q.global_position.x - at.x) <= Tuning.TILE * 0.75 and absf(q.global_position.y - at.y) <= Tuning.TILE * 0.75:
			q.call(&"take")


## After a won fight the room's pickups fly to you a moment (their own pull takes them).
func _vacuum(delta: float) -> void:
	if _vacuum_until < 0.0:
		return
	if RunState.real_time() > _vacuum_until or not is_instance_valid(game.player):
		_vacuum_until = -1.0
		return
	var to := game.player.global_position
	for p in game.get_tree().get_nodes_in_group(&"pickup"):
		var q := p as Node2D
		if q != null and not q.is_queued_for_deletion():
			q.global_position = q.global_position.move_toward(to, Tuning.pickup_fly_speed * 2.0 * delta)


func _poll_stick() -> void:
	if Input.get_connected_joypads().is_empty():
		return
	var v := Vector2(Input.get_joy_axis(0, JOY_AXIS_LEFT_X), Input.get_joy_axis(0, JOY_AXIS_LEFT_Y))
	var d := _axis(v) if v.length() > 0.5 else Vector2i.ZERO
	if d != _stick and d != Vector2i.ZERO:
		step(d)
	_stick = d


## CardGame._unhandled_input while snapped: a move key steps (keys and pad buttons; the stick is
## polled), the dash key does nothing. True when it was taken.
func handle(event: InputEvent) -> bool:
	if not snapped or not (event is InputEventKey or event is InputEventJoypadButton):
		return false
	if not event.is_pressed() or event.is_echo():
		return false
	for a: StringName in DIRS:
		if event.is_action_pressed(a):
			step(DIRS[a])
			return true
	return event.is_action_pressed(&"dash")


# --- the gun ------------------------------------------------------------------------------------

## The pointer in world px (the mouse over the room, or `pointer` when a test sets it).
func pointer_world() -> Vector2:
	if pointer != Vector2.INF:
		return pointer
	if game._mouse_ui == Vector2.INF:
		return game.player.global_position + Vector2.RIGHT * 100.0 if is_instance_valid(game.player) else Vector2.ZERO
	return (game._mouse_ui - Vector2(game.room_at)) * CardGame.WORLD_PX


## Tick `n`'s shot: the held gun fires once at the pointer (its real shots; they land at once).
func _auto_fire(n: int) -> void:
	if not is_instance_valid(game.player):
		return
	var lo := game.loadout()
	var w := lo.current() if lo != null else null
	var blade := game.card.module("katana")
	if w == null or (blade != null and bool(blade.call(&"in_hand"))):
		return
	var dir := pointer_world() - game.player.global_position
	if dir.length() < 1.0:
		dir = Vector2.RIGHT
	w.ready_in = 0.0
	if w.card_hold:
		w.card_charge = 1.0   # the railgun: a full charge, fired now
		w.card_release = true
	_firing = true
	_fire_mult = mult()
	var ok := lo.try_fire(dir.normalized())
	_firing = false
	if w.card_hold:
		w.card_release = false
	if ok:
		auto_shots += 1
		shot_beats.append(n)


## CardGame._on_shot: a shot of the beat's carries the combo (damage) and the beat's look.
func on_shot(p: Node2D) -> void:
	if not _firing:
		return
	p.set(&"damage", float(p.get(&"damage")) * _fire_mult)
	p.set_meta(MULT_META, _fire_mult)
	p.set_meta(BEAT_META, true)


## CardGame._on_enemy_killed: a kill of the beat's drops its bits times the combo (the extra bits).
func on_kill(enemy: Node) -> void:
	if not snapped or _fire_mult <= 1 or not (enemy is Node2D) or enemy.get(&"card_no_bits") == true:
		return
	var n := Tuning.card_bits_per_kill * (_fire_mult - 1)
	combo_bits += n
	game.drop_bits((enemy as Node2D).global_position, n, 16.0)


## The beat's shots in the room run to their end now (the ones still entering the tree go next tick).
func _land_all() -> void:
	for p in game.get_tree().get_nodes_in_group(&"player_projectile"):
		var q := p as Node2D
		if q == null or q.is_queued_for_deletion() or bool(q.get(&"_dead")) or q.process_mode == Node.PROCESS_MODE_DISABLED:
			continue
		if q.has_method(&"is_held") and bool(q.call(&"is_held")):
			continue
		var from := q.global_position
		var to := from
		for i in LAND_STEPS:
			if not is_instance_valid(q) or q.is_queued_for_deletion() or bool(q.get(&"_dead")):
				break
			q.call(&"_physics_process", STEP)
			if is_instance_valid(q):
				to = q.global_position
		fx.append({"k": "tracer", "from": from, "to": to, "at": Time.get_ticks_msec()})
		var m := int(q.get_meta(MULT_META, 1)) if is_instance_valid(q) else _fire_mult
		if m > 1:
			_sign("x%d" % m, to + Vector2(18, -40), "violet", 4)


# --- big ones -----------------------------------------------------------------------------------

func _scale_big() -> void:
	for e in game.get_tree().get_nodes_in_group(&"enemy"):
		if not CardStrategy.big(e):
			continue
		var h := Component.find(e, Health) as Health
		if h != null and h.taken_mult != Tuning.card_quantize_big_dmg:
			h.taken_mult = Tuning.card_quantize_big_dmg
			_big.append(h)


func _unscale_big() -> void:
	for h: Variant in _big:
		if is_instance_valid(h):
			(h as Health).taken_mult = 1.0
	_big.clear()


## A rising sign (QuantizeView draws it) for `life` real msec (M138.1; SIGN_MS by default).
func _sign(s: String, at: Vector2, ramp: String, i: int, life := SIGN_MS) -> void:
	signs.append({"s": s, "at": at, "ramp": ramp, "i": i, "ms": Time.get_ticks_msec(), "life": life})
	while signs.size() > 12:
		signs.pop_front()
