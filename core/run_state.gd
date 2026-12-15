extends Node
## Autoload "RunState" (PLAN 2.5): the run's clocks, RNG streams, pauses, time scale and entity
## registry. M100 (cleanup): the old game's patch stack, big slot, AI layer, sessions, paths and
## genres are gone (git tag pre-cleanup); `rules` is base_rules with the difficulty folded in.
## This node is the single owner of pausing, of Engine.time_scale, and of the one path by which
## entities enter the world.

const BASE_RULES_PATH := "res://core/base_rules.tres"
const MIN_TIME_SCALE := 0.05
const HIT_STOP := &"hit_stop"   ## the look's time factor (PLAN v5 1.7); not a slow-motion cue
const MENU := &"menu"           ## the pause menu's pause reason (M47.3)
## M138: pause reasons under which the run's clock (game_time) still runs: QUANTIZE holds the world
## between its beats, and its beat is the CLOCK's, read from game time. Any other reason with them
## (the pause menu, a panel) stops the clock as before.
const CLOCK_HOLDS: Array[StringName] = [&"card_quantize"]

var base_rules: WorldRules
var rules: WorldRules
## M84 (PLAN 0.18): the card run's difficulty (Difficulty.EASY / NORMAL), folded into `rules` after
## the base. reset() keeps it (the card run sets it before a run is built).
var difficulty := 0
## PLAN v9 1.15 (M45b): shots RunState.spawn refused at their cap this run (telemetry).
var enemy_shots_refused := 0
var player_shots_refused := 0
## M47.6c1 (design 2.6, sim): a clear session's set is all out (RunLoop sets it each tick; the
## bot hunts on it), and the last few survivors chase the player (latched; shooters read it).
## Never set outside a clear session with a budget, so every other run plays as before.
var wave_closed := false
var survivors_chase := false
## M50.3c: shots a shielder's shield stopped this run (a counter: it changes no play).
var shield_blocks := 0
var run_seed := 0
var director_rng := RandomNumberGenerator.new()
var gameplay_rng := RandomNumberGenerator.new()
## PLAN v9 1.4 (M44): drops (M47) and pick offers (M45a) draw here, never from the two
## above. Nothing draws from them yet.
var loot_rng := RandomNumberGenerator.new()
var pick_rng := RandomNumberGenerator.new()
## M50.1a (Arsenal depth): booster packs draw here, exactly 6 numbers a pack (BoosterPack).
var pack_rng := RandomNumberGenerator.new()

var game_time := 0.0          ## unpaused, time-scaled seconds since the run started
var real_frames := 0          ## physics frames since the run started, pauses included (telemetry)
## M47.3 (PLAN 1.16): the frames the pause menu was open (real_time() leaves them out).
var menu_frames := 0
var build_number := 1         ## monotonic: every apply or revert is a new build
var run_log: Array[Dictionary] = []
var kills := 0
var kills_by_source := {}
var damage_by_source := {}

var world: Node               ## container that spawned entities are added to
var invincible := false       ## debug (F3): the player takes no damage

var _grace_until := -1.0       ## game time until which enemies deal no damage
var _pause_reasons := {}
var _pending := {}            ## kind -> spawns requested but not yet in the tree
var _time_factors := {}       ## owner -> time scale factor (PLAN v5 1.4): B1, hit stop
## M78c: owner -> the player's own speed (real time) while that owner runs: classic bullet time
## (the world at the owner's time factor, the player at this). Empty: the player is the world.
var _player_factors := {}
## M117.6 (owner: "in slow motion OC the player is teleported"): a time scale written now only
## reaches the next tick's delta, so player_rate() reads the factors the time scale in use was
## written from (one physics tick behind the requests). Without it the tick a slow starts moved
## the player player_factor / time_factor times a full-speed step (6x overclocked: a jump).
var _live_time_factors := {}
var _live_player_factors := {}
var _next_time_factors := {}
var _next_player_factors := {}



func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	base_rules = load(BASE_RULES_PATH)
	EventBus.entity_damaged.connect(_on_entity_damaged)
	EventBus.enemy_killed.connect(_on_enemy_killed)
	reset(0)


func _physics_process(delta: float) -> void:
	real_frames += 1
	if _pause_reasons.has(MENU):
		menu_frames += 1
	if not get_tree().paused or _clock_runs():
		game_time += delta
	_live_time_factors = _next_time_factors
	_live_player_factors = _next_player_factors
	_update_time_scale()
	_next_time_factors = _time_factors.duplicate()
	_next_player_factors = _player_factors.duplicate()


## M138: the tree is paused only by CLOCK_HOLDS reasons (the clock goes on).
func _clock_runs() -> bool:
	if _pause_reasons.is_empty():
		return false
	for r: StringName in _pause_reasons:
		if not r in CLOCK_HOLDS:
			return false
	return true


## rules = base_rules with the difficulty folded in (M84: EASY is the identity).
func recompute() -> void:
	var r := base_rules.duplicate() as WorldRules
	Difficulty.apply(r, difficulty)
	rules = r
	_update_time_scale()
	EventBus.rules_changed.emit(rules)


# --- Time ------------------------------------------------------------------


## The product of every live time factor (B1's motion, hit stop): 1 when none is set.
## RunState multiplies it into the time scale. The slow-motion cues read
## felt_time_scale() instead, which leaves hit stop out.
func motion_factor() -> float:
	var f := 1.0
	for v: float in _time_factors.values():
		f *= v
	return f


## A patch or a presentation effect scales time by f until it clears it (PLAN v5 1.4).
## RunState stays the only writer of Engine.time_scale; it applies the product next tick.
func set_time_factor(owner_id: StringName, f: float) -> void:
	if is_equal_approx(f, 1.0):
		_time_factors.erase(owner_id)
	else:
		_time_factors[owner_id] = f


func clear_time_factor(owner_id: StringName) -> void:
	_time_factors.erase(owner_id)


## M78c: while `owner_id` runs, the player moves, fires and his shots fly at `f` of real speed,
## whatever that owner's time factor does to the world. Writes no time scale: the player's
## Mover, Loadout and shots multiply their game delta by player_rate().
func set_player_factor(owner_id: StringName, f: float) -> void:
	_player_factors[owner_id] = f


func clear_player_factor(owner_id: StringName) -> void:
	_player_factors.erase(owner_id)


## M78c: the player's game-time multiplier: for each owner with a player factor, that factor
## over the owner's time factor (slow motion: 0.7 / 0.4 = 1.75 in a world at 0.4; 0.7 when the
## owner freezes the world instead of slowing it). 1.0 (exactly) with none.
## M117.6: from the factors the time scale in use was written from (they reach this tick's delta),
## not the ones asked for this tick (they reach the next one).
func player_rate() -> float:
	var r := 1.0
	for id: StringName in _live_player_factors:
		r *= float(_live_player_factors[id]) / maxf(float(_live_time_factors.get(id, 1.0)), MIN_TIME_SCALE)
	return r


func _forget_live_factors() -> void:
	_live_time_factors = {}
	_live_player_factors = {}
	_next_time_factors = {}
	_next_player_factors = {}


func has_time_factor(owner_id: StringName) -> bool:
	return _time_factors.has(owner_id)


## The time scale the rules and patches set, without hit stop: what the slow-motion
## cues (TimeTint, Sound's pitch) read, so a hit stop never looks or sounds like B1.
func felt_time_scale() -> float:
	var f := rules.time_scale
	for id: StringName in _time_factors:
		if id != HIT_STOP:
			f *= float(_time_factors[id])
	return maxf(f, MIN_TIME_SCALE)


## RunState is the only writer of Engine.time_scale: rules x time factors, every tick.
func _update_time_scale() -> void:
	var scale := maxf(rules.time_scale * motion_factor(), MIN_TIME_SCALE)
	if not is_equal_approx(Engine.time_scale, scale):
		Engine.time_scale = scale



func start_grace(seconds: float) -> void:
	_grace_until = maxf(_grace_until, game_time + seconds)


func in_grace() -> bool:
	return game_time < _grace_until



## Back to a clean run. Every run and every test start here.
func reset(new_seed: int) -> void:
	run_log.clear()
	kills = 0
	kills_by_source.clear()
	damage_by_source.clear()
	build_number = 1
	game_time = 0.0
	real_frames = 0
	menu_frames = 0
	invincible = false
	run_seed = new_seed
	enemy_shots_refused = 0
	player_shots_refused = 0
	wave_closed = false
	survivors_chase = false
	shield_blocks = 0
	director_rng.seed = hash([new_seed, "director"])
	gameplay_rng.seed = hash([new_seed, "gameplay"])
	loot_rng.seed = hash([new_seed, "loot"])
	pick_rng.seed = hash([new_seed, "pick"])
	pack_rng.seed = hash([new_seed, "pack"])
	_pending.clear()
	_grace_until = -1.0
	_time_factors.clear()
	_player_factors.clear()
	_forget_live_factors()
	_pause_reasons.clear()
	get_tree().paused = false
	recompute()


## Seconds of play the player sat through, pauses included: physics frames at the
## project tick rate. Under B1 and B2 this runs ahead of game_time. M47.3: the pause
## menu's frames are left out (telemetry's real_duration, and the presentation clocks
## stop under the menu).
func real_time() -> float:
	return (real_frames - menu_frames) / float(Engine.physics_ticks_per_second)


## Adds an entry to the run log. Game time and build are filled in.
func log_event(event: StringName, data := {}) -> void:
	var entry := {"event": event, "time": game_time, "build": build_number}
	entry.merge(data)
	run_log.append(entry)


func _log(event: StringName, id: StringName) -> void:
	run_log.append({"event": event, "id": id, "time": game_time, "build": build_number})


# --- Entities --------------------------------------------------------------

func live_entities() -> Array[Node]:
	var out: Array[Node] = []
	for e in get_tree().get_nodes_in_group(&"entities"):
		if is_instance_valid(e) and not e.is_queued_for_deletion():
			out.append(e)
	return out


func count(kind: StringName) -> int:
	var n := 0
	for e in get_tree().get_nodes_in_group(kind):
		if is_instance_valid(e) and not e.is_queued_for_deletion():
			n += 1
	return n


## Every entity calls this from _ready. Kinds: player, enemy, player_projectile,
## enemy_projectile, pickup (PLAN v9 1.6, M45a).
func register_entity(entity: Node, kind: StringName) -> void:
	entity.add_to_group(&"entities")
	entity.add_to_group(kind)
	if entity.has_meta(&"via_spawn"):
		_pending[kind] = maxi(0, int(_pending.get(kind, 0)) - 1)
	EventBus.entity_spawned.emit(entity)


## The one way to add an entity at runtime. Returns null when a hard cap is reached.
## The node enters the tree deferred, so this is safe to call from physics callbacks.
func spawn(scene: PackedScene, pos: Vector2, params := {}) -> Node:
	if not is_instance_valid(world):
		return null
	var node := scene.instantiate()
	# params may set the kind (an enemy shot is projectile.tscn with kind enemy_projectile):
	# count it under the kind it will register with, or the pending count leaks.
	var kind_value: Variant = params.get(&"kind", node.get(&"kind"))
	var kind: StringName = kind_value if kind_value != null else &""
	if not _under_cap(kind):
		# M45b (PLAN v9 1.15): counted in every mode; a counter changes no play.
		if kind == &"enemy_projectile":
			enemy_shots_refused += 1
		elif kind == &"player_projectile":
			player_shots_refused += 1
		node.free()
		return null
	for key: StringName in params:
		node.set(key, params[key])
	if node is Node2D:
		(node as Node2D).position = pos
	node.set_meta(&"via_spawn", true)
	_pending[kind] = int(_pending.get(kind, 0)) + 1
	world.add_child.call_deferred(node)
	return node


func _under_cap(kind: StringName) -> bool:
	if kind == &"enemy":
		return count(&"enemy") + int(_pending.get(&"enemy", 0)) < Tuning.hard_max_enemies
	if kind == &"player_projectile" or kind == &"enemy_projectile":
		var n := count(&"player_projectile") + count(&"enemy_projectile")
		n += int(_pending.get(&"player_projectile", 0)) + int(_pending.get(&"enemy_projectile", 0))
		return n < Tuning.hard_max_projectiles
	if kind == &"pickup":
		# PLAN v9 1.6: pickups have their own cap (Auto's gems merge before they reach it).
		return count(&"pickup") + pending_count(&"pickup") < Tuning.hard_max_pickups
	return true


## Spawns of `kind` requested and not in the tree yet.
func pending_count(kind: StringName) -> int:
	return int(_pending.get(kind, 0))


# --- Pause -----------------------------------------------------------------

## Reasons: &"prompt", &"history", &"transition", &"report", &"stage_card" (PLAN v9 2),
## &"pick" (PickPanel, M45a), &"menu" (PauseMenu, M47.3),
## and &"turn" (B2: the
## world waits for the player's next action). The tree is paused
## while any reason is active.
func set_pause(reason: StringName, on: bool) -> void:
	if on:
		_pause_reasons[reason] = true
	else:
		_pause_reasons.erase(reason)
	get_tree().paused = not _pause_reasons.is_empty()


func is_paused_for(reason: StringName) -> bool:
	return _pause_reasons.has(reason)


## M141: the tree is paused for `reason` and nothing else (QUANTIZE's hold between beats is no menu).
func paused_only_for(reason: StringName) -> bool:
	return _pause_reasons.size() == 1 and _pause_reasons.has(reason)


## M47.3 (PLAN 1.16): leaving a session from the pause menu. Every pause reason and every
## time factor goes (a hit stop held by the menu must not leave the title at 0.05), the
## tree runs again and the time scale is rewritten now.
func clear_pauses() -> void:
	_pause_reasons.clear()
	_time_factors.clear()
	_player_factors.clear()
	_forget_live_factors()
	get_tree().paused = false
	_update_time_scale()


## True if anything other than `reason` pauses the tree (a panel, a transition...).
func is_paused_except(reason: StringName) -> bool:
	for r: StringName in _pause_reasons:
		if r != reason:
			return true
	return false


# --- Run log ---------------------------------------------------------------

func _source_key(info: DamageInfo) -> StringName:
	return info.source_patch if info.source_patch != &"" else &"base"


## Only the player's damage counts (a bomber's blast hurts enemies too, PLAN v5 3).
func _on_entity_damaged(target: Node, info: RefCounted) -> void:
	if target.is_in_group(&"enemy") and (info as DamageInfo).faction == &"player":
		var key := _source_key(info as DamageInfo)
		damage_by_source[key] = float(damage_by_source.get(key, 0.0)) + (info as DamageInfo).amount


func _on_enemy_killed(_enemy: Node, info: RefCounted) -> void:
	if (info as DamageInfo).faction != &"player":
		return
	kills += 1
	var key := _source_key(info as DamageInfo)
	kills_by_source[key] = int(kills_by_source.get(key, 0)) + 1


