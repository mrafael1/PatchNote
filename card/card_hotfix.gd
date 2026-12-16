class_name CardHotfix
extends RefCounted
## M137 (owner go 2026-12-15, FUTURE_MODULES "Second brainstorm, 2026-12-13"): the HOTFIX legendary,
## Mutation + Path + Lucky Charm anywhere on the card. Walking into a fight room that is not cleared
## (a normal, elite or cache room; never the boss's or the tutorial; the training ground: _train_tick) stops the run
## on a PATCH NOTES card (HotfixPanel) before the enemies wake: three lines of patch notes for this
## room, one of each kind (KINDS), drawn on RunState.pick_rng from the lines the room allows. One of
## the three is LUCKY (Lucky Charm's part: a gold frame, its stronger version). The room's Mutation
## rule shows on the card and can be the REMOVED line (Mutation's part). The pick (1 / 2 / 3, a click)
## patches THIS room: everything it changes ends with the room (its enemies leave with it), and walking
## back into a room left unfinished puts the same line on it again, with no card and no draw.
## A run without HOTFIX never asks pick_rng (on() is false: nothing here runs).
## Path's part (PLAN 2.70 Still open): the card opens as you come through the door, after the route
## screen dealt the room, not on the door plate before it (two screens at one door).
## Draws per card: one per kind, then which line is lucky (four pick_rng draws, kept in CardGame.memo
## for the stage).

const NERF := "nerf"
const REMOVAL := "removal"
const TRADE := "trade"
const KINDS: Array[String] = [NERF, REMOVAL, TRADE]
## The lines of each kind, in draw order (the room's own allowed() filters them).
const LINES := {
	NERF: ["hp", "slow", "shots", "nap"],
	REMOVAL: ["one", "tough", "rule", "hit"],
	TRADE: ["bits", "glass", "heart", "bounty"],
}
const PAUSE := &"card_hotfix"
const MARK := &"card_hotfix"        ## meta: an enemy or an enemy shot this room's line already patched
const EXTRA := &"card_hotfix_extra" ## meta: the TRADE "heart" line's one more enemy
const MUT := preload("res://card/modules/mod_mutation.gd")

var game: CardGame
var view: HotfixPanel            ## the card while it is up, then the line's tag in the room (null: none)
var room := -1                   ## the room the line is on (-1: none)
var line := ""                   ## the line picked for it ("" none)
var lucky := false               ## ...its lucky version
var hits_left := 0               ## REMOVED "hit": hits still stopped in this room
var removed_rule := ""           ## REMOVED "rule": the Mutation rule it took off
var _pending := false            ## the line waits for the room's enemies to be in (the first tick after their spawn)
var _train_dealt := false        ## Polish (owner 2026-12-15): the training ground's card was dealt for the combo on now
## Tests and the captures.
var offered := 0                 ## cards opened this run
var picks := 0                   ## lines picked from a card
var removed := 0                 ## enemies a REMOVED line took out
var guarded := 0                 ## hits a REMOVED "hit" line stopped
var extras := 0                  ## enemies the TRADE "heart" line added
var paid := 0                    ## bits and hearts the TRADE lines paid on a clear or a kill


func _init(g: CardGame) -> void:
	game = g


## The combo is on the card, in a real run. Polish (owner 2026-12-15: legendaries must work in the
## DEBUG ROOM): in the training ground too, where its one room deals a card each time the combo forms
## (_train_tick): that room has no spawn list and is never walked into again, so patched() never holds.
func on() -> bool:
	return game != null and game.card != null and game.card.has_combo(CardCombos.HOTFIX) \
			and game.tutorial == null


## A room the card opens in: a fight room not cleared yet (never the boss's).
static func patched(r: StageRoom) -> bool:
	return r != null and r.kind in [StageRoom.NORMAL, StageRoom.ELITE, StageRoom.CACHE] and not r.cleared and not r.spawns.is_empty()


## The card is up (the run waits).
func is_open() -> bool:
	return is_instance_valid(view) and not view.tag


func _memo() -> Dictionary:
	if not game.memo.has("hotfix"):
		game.memo["hotfix"] = {}
	return game.memo["hotfix"]


## The entry of room `index` in this stage's memo ({} none): {lines, lucky, pick, ver}.
func entry(index: int) -> Dictionary:
	return _memo().get(str(index), {})


# --- the lines --------------------------------------------------------------------------------

static func kind_of(id: String) -> String:
	for k: String in KINDS:
		if id in (LINES[k] as Array):
			return k
	return ""


static func _pct(mult: float) -> int:
	return roundi(absf(1.0 - mult) * 100.0)


## Line `id`'s words on the card, [what it does, what it costs ("" none)]. `rule`: the title of the
## room's Mutation rule (REMOVED "rule").
static func words(id: String, luck: bool, rule := "") -> Array[String]:
	var i := 1 if luck else 0
	match id:
		"hp":
			return ["ENEMIES -%d%% HP" % _pct(Tuning.card_hotfix_hp[i]), ""]
		"slow":
			return ["ENEMIES -%d%% SPEED" % _pct(Tuning.card_hotfix_slow[i]), ""]
		"shots":
			return ["ENEMY SHOTS -%d%% SPEED" % _pct(Tuning.card_hotfix_shots[i]), ""]
		"nap":
			return ["ENEMIES WAKE %d S LATER" % roundi(Tuning.card_hotfix_nap[i]), ""]
		"one":
			var n := Tuning.card_hotfix_remove[i]
			return ["%d ENEMY" % n if n == 1 else "%d ENEMIES" % n, ""]
		"tough":
			var n := Tuning.card_hotfix_remove[i]
			return ["THE TOUGHEST ENEMY" if n == 1 else "THE %d TOUGHEST ENEMIES" % n, ""]
		"rule":
			var t := rule if rule != "" else "THE ROOM RULE"
			return [t + (", BOUNTY KEPT" if luck else " (ROOM RULE)"), ""]
		"hit":
			var n := Tuning.card_hotfix_hits[i]
			return ["THE FIRST HIT ON YOU" if n == 1 else "THE FIRST %d HITS ON YOU" % n, ""]
		"bits":
			return ["+%d BITS A KILL" % Tuning.card_hotfix_kill_bits[i], "ENEMIES +%d%% SPEED" % _pct(Tuning.card_hotfix_kill_speed)]
		"glass":
			return ["YOUR HITS X%d" % roundi(1.0 / Tuning.card_hotfix_glass_hp), "ENEMY SHOTS +%d%% SPEED" % _pct(Tuning.card_hotfix_glass_shots[i])]
		"heart":
			var n := Tuning.card_hotfix_hearts[i]
			return ["+%d HEART%s ON CLEAR" % [n, "" if n == 1 else "S"], "1 MORE ENEMY"]
		"bounty":
			return ["+%d BITS ON CLEAR" % Tuning.card_hotfix_clear_bits[i], "ENEMIES +%d%% HP" % _pct(Tuning.card_hotfix_clear_hp)]
	return [id.to_upper(), ""]


## What the card shows for room entry `e`: [{kind, text, cost, lucky}] in its order.
func rows_of(e: Dictionary) -> Array:
	var out: Array = []
	var ids: Array = e.get("lines", [])
	for i in ids.size():
		var luck := i == int(e.get("lucky", -1))
		var w := words(String(ids[i]), luck, _rule_title())
		out.append({"kind": kind_of(String(ids[i])), "text": w[0], "cost": w[1], "lucky": luck})
	return out


## The lines of kind `k` room `r` allows now (Mutation's rule on it, its commons, a common to copy).
func allowed(k: String, r: StageRoom) -> Array[String]:
	var out: Array[String] = []
	var commons := _planned_commons(r)
	for id: String in LINES[k]:
		match id:
			"one", "tough":
				if commons.size() < 2:
					continue
			"rule":
				if _rule() == "":
					continue
			"heart":
				if commons.is_empty():
					continue
		out.append(id)
	return out


## The commons of room `r` that will stand in it (its spawns and the difficulty's extras, less
## those killed on an earlier visit): [[id, col, row]]. No draw.
func _planned_commons(r: StageRoom) -> Array:
	var out: Array = []
	var extra := CardFoes.crowd(r, RunState.rules.enemy_count_mult)
	var all: Array = r.spawns + extra
	for i in all.size():
		var s: Array = all[i]
		if r.killed.has("s%d" % i) or not _common_id(String(s[0])):
			continue
		out.append(s)
	return out


static func _common_id(id: String) -> bool:
	return id != StageRoom.ELITE and id != "boss" and id != "installer" and not id in CardFoes.PAIR_ELITES


func _mutation() -> CardModule:
	return game.card.module("mutation") if game.card != null else null


func _rule() -> String:
	var m := _mutation()
	return String(m.get(&"rule")) if m != null else ""


func _rule_title() -> String:
	var r := _rule() if removed_rule == "" else removed_rule
	return "" if r == "" else String(MUT.title_of(r))


## Draws room `r`'s card: one line of each kind, then the lucky one (pick_rng, four draws).
func draw(r: StageRoom) -> Dictionary:
	var ids: Array[String] = []
	for k: String in KINDS:
		var pool := allowed(k, r)
		ids.append(pool[RunState.pick_rng.randi_range(0, 9999) % pool.size()])
	var luck := RunState.pick_rng.randi_range(0, 9999) % ids.size()
	offered += 1
	var n := int(_memo().get("count", 0)) + 1
	_memo()["count"] = n
	return {"lines": ids, "lucky": luck, "pick": -1, "ver": "V1.%d.%d" % [CardGame.shown_stage(game.stage_no), n]}


# --- the room ---------------------------------------------------------------------------------

## CardGame.enter_room, after the modules heard it (Mutation's rule is on): the last room's line
## ends; a new fight room opens its card, one left unfinished takes its line again.
func on_room_entered(r: StageRoom) -> void:
	_end()
	if not on() or not patched(r):
		return
	var key := str(r.index)
	var m := _memo()
	if m.has(key) and int((m[key] as Dictionary).get("pick", -1)) >= 0:
		_take(r, m[key])   # back in a room left unfinished: the same line, no card
		return
	if not m.has(key):
		m[key] = draw(r)
	_open(r, m[key])


func _open(r: StageRoom, e: Dictionary) -> void:
	room = r.index
	RunState.set_pause(PAUSE, true)
	view = HotfixPanel.new()
	view.name = "Hotfix"
	view.rows = rows_of(e)
	view.ver = String(e.get("ver", ""))
	view.rule = _rule_title()
	view.rule_danger = MUT.danger_of(_rule()) if _rule() != "" else 0
	view.room_size = Vector2(StageRoom.art_size())
	view.picked.connect(pick)
	game.ui_add(view, Vector2.ZERO)


## Line `i` of the open card is taken: the card becomes the line's tag, the run goes on, the line
## lands on the room's enemies on the next tick (they are in by then).
func pick(i: int) -> bool:
	if not is_open() or room < 0:
		return false
	var e := entry(room)
	var ids: Array = e.get("lines", [])
	if i < 0 or i >= ids.size():
		return false
	e["pick"] = i
	picks += 1
	RunState.set_pause(PAUSE, false)
	# M145.2: the key or click that took the line is still down on the unpaused tick that follows:
	# E opens nothing (the route screen's guard), 1-3 / the click / Space wait for a fresh press.
	game._route_frame = Engine.get_physics_frames()
	if is_instance_valid(game.player):
		var input: Variant = game.player.get(&"input")
		if input is PlayerInput:
			(input as PlayerInput).require_fresh_press()
	if game.sound != null:
		game.sound.play(&"pick_take")
	_take(game.room(), e)
	return true


func _take(r: StageRoom, e: Dictionary) -> void:
	room = r.index
	var i := int(e.get("pick", -1))
	line = String((e.get("lines", []) as Array)[i])
	lucky = i == int(e.get("lucky", -1))
	_pending = true
	if not is_instance_valid(view):
		view = HotfixPanel.new()
		view.name = "Hotfix"
		view.rows = rows_of(e)
		view.ver = String(e.get("ver", ""))
		view.room_size = Vector2(StageRoom.art_size())
		game.ui_add(view, Vector2.ZERO)
	view.to_tag(i)


## The room's line ends (left, cleared, the run over): nothing it changed outlives its room.
func _end() -> void:
	if is_instance_valid(view):
		view.queue_free()
	view = null
	if RunState.is_paused_for(PAUSE):
		RunState.set_pause(PAUSE, false)
	room = -1
	line = ""
	lucky = false
	hits_left = 0
	removed_rule = ""
	_pending = false


## Every physics tick of an unpaused run in a stage (CardGame, after the modules' tick).
func tick() -> void:
	_train_tick()
	if line == "" or room != game.current:
		return
	if _pending and Engine.get_physics_frames() > game._spawned_frame:
		_pending = false
		_apply()
	if line == "shots" or line == "glass":
		var mult: float = Tuning.card_hotfix_shots[int(lucky)] if line == "shots" else Tuning.card_hotfix_glass_shots[int(lucky)]
		for s in game.get_tree().get_nodes_in_group(&"enemy_projectile"):
			if s.has_meta(MARK) or s.is_queued_for_deletion() or s.get(&"velocity") == null:
				continue
			s.set_meta(MARK, true)
			s.set(&"velocity", (s.get(&"velocity") as Vector2) * mult)


## Polish (owner 2026-12-15): the training ground (never a run): the combo formed there deals a fresh
## card for its room at once (pick_rng, as a room's card; the training ground replays nothing), the
## pick patches its targets (and the ones that come back: on_enemy_spawned); the combo broken ends the
## line, and forming it again deals a new card.
func _train_tick() -> void:
	if game == null or game.training == null or game.stage == null:
		return
	if not on():
		if _train_dealt:
			_train_dealt = false
			_end()
		return
	if _train_dealt or is_open() or line != "":
		return
	_train_dealt = true
	var r := game.room()
	var e := draw(r)
	_memo()[str(r.index)] = e
	_open(r, e)


## The line lands on the room: what it removes goes, what it adds comes, every enemy in is patched.
func _apply() -> void:
	var n := Tuning.card_hotfix_remove[int(lucky)]
	match line:
		"one":
			var list := _commons()
			for k in mini(n, list.size() - 1):
				_remove(list[list.size() - 1 - k])
		"tough":
			var list := _commons()
			var by := list.duplicate()
			by.sort_custom(func(a: Node, b: Node) -> bool:
				var ha := _max_hp(a)
				var hb := _max_hp(b)
				return ha > hb if not is_equal_approx(ha, hb) else _order(a) < _order(b))
			for k in mini(n, by.size() - 1):
				_remove(by[k])
		"rule":
			var m := _mutation()
			if m != null and String(m.get(&"rule")) != "":
				removed_rule = String(m.get(&"rule"))
				for e in game.get_tree().get_nodes_in_group(&"enemy"):
					m.call(&"_undo", e, removed_rule)
				m.call(&"_stop")
				var banner: Variant = m.get(&"banner")
				if banner != null and is_instance_valid(banner):
					(banner as Node).queue_free()
		"hit":
			hits_left = Tuning.card_hotfix_hits[int(lucky)]
			if is_instance_valid(view):
				view.left = hits_left
				view.queue_redraw()
		"heart":
			_extra()
	for e in game.get_tree().get_nodes_in_group(&"enemy"):
		if not e.is_queued_for_deletion():
			_patch(e)
	if line == "nap":
		var until := RunState.game_time + Tuning.card_hotfix_nap[int(lucky)]
		for e in game.get_tree().get_nodes_in_group(&"enemy"):
			if e.get(&"card_boss") != true:
				e.set_meta(EnemyCommon.SLEEP_META, maxf(until, float(e.get_meta(EnemyCommon.SLEEP_META, 0.0))))


## CardGame._dress: an enemy came into the room (a split, a late spawn): the line patches it too.
func on_enemy_spawned(enemy: Node) -> void:
	if line != "" and not _pending and room == game.current:
		_patch(enemy)


## One enemy takes the line's change to its numbers (once; never a boss).
func _patch(e: Node) -> void:
	if e.has_meta(MARK) or e.get(&"card_boss") == true:
		return
	e.set_meta(MARK, true)
	var i := int(lucky)
	match line:
		"hp":
			_hp(e, Tuning.card_hotfix_hp[i])
		"slow":
			_speed(e, Tuning.card_hotfix_slow[i])
		"bits":
			_speed(e, Tuning.card_hotfix_kill_speed)
		"glass":
			_hp(e, Tuning.card_hotfix_glass_hp)
		"bounty":
			_hp(e, Tuning.card_hotfix_clear_hp)


static func _hp(e: Node, mult: float) -> void:
	var h := Component.find(e, Health) as Health
	if h != null:
		h.base_max_hp *= mult   # the ratio stays: a hurt enemy stays as hurt


static func _speed(e: Node, mult: float) -> void:
	if e.get(&"_speed_mult") != null:
		e.set(&"_speed_mult", float(e.get(&"_speed_mult")) * mult)
	elif e.get(&"card_speed_mult") != null:
		e.set(&"card_speed_mult", float(e.get(&"card_speed_mult")) * mult)


static func _max_hp(e: Node) -> float:
	var h := Component.find(e, Health) as Health
	return h.max_hp() if h != null else 0.0


## An enemy's place in its room's spawn list ("s3" -> 3; none: last).
static func _order(e: Node) -> int:
	return String(e.get_meta(CardGame.SPAWN_KEY, "s9999")).trim_prefix("s").to_int()


## The room's commons now, in spawn order: never an elite, a boss, a carrier or the line's own extra.
func _commons() -> Array[Node]:
	var out: Array[Node] = []
	for e in game.get_tree().get_nodes_in_group(&"enemy"):
		if e.is_queued_for_deletion() or e.get(&"card_elite") == true or e.get(&"card_boss") == true:
			continue
		if e.has_meta(CardGame.CARRY_META) or e.has_meta(EXTRA) or not e.has_meta(CardGame.SPAWN_KEY):
			continue
		out.append(e)
	out.sort_custom(func(a: Node, b: Node) -> bool: return _order(a) < _order(b))
	return out


## REMOVED: the enemy leaves the room (no kill, no bits; it is back if the room is walked into again
## unfinished, and the same line takes it out again).
func _remove(e: Node) -> void:
	if e is Node2D:
		KitFx.play(game.world, "fx_poof", (e as Node2D).global_position, 10.0)
	if e.get_parent() != null:
		e.get_parent().remove_child(e)
	e.queue_free()
	removed += 1


## TRADE "heart": one more enemy, a copy of the room's first common, on a free tile (no draw).
func _extra() -> void:
	var r := game.room()
	var commons := _planned_commons(r)
	if commons.is_empty():
		return
	var src: Array = commons[0]
	var taken: Array[Vector2i] = []
	for s: Array in r.spawns:
		taken.append(Vector2i(int(s[1]), int(s[2])))
	var c := CardFoes.spread_spot(r, Vector2i(int(src[1]), int(src[2])), taken)
	if c.x < 0:
		c = Vector2i(int(src[1]), int(src[2]))
	var foe := CardFoes.spawn(String(src[0]), StageRoom.tile_center(c.x, c.y), game.stage.stage_no)
	if foe != null:
		foe.set_meta(EXTRA, true)
		foe.set_meta(EnemyCommon.SLEEP_META, RunState.game_time + Tuning.card_aggro_delay)
		extras += 1


## A player's kill in the room (CardGame._on_enemy_killed).
func on_kill(enemy: Node) -> void:
	if line != "bits" or room != game.current or not (enemy is Node2D):
		return
	var n := Tuning.card_hotfix_kill_bits[int(lucky)]
	paid += n
	game.drop_bits((enemy as Node2D).global_position, n, 16.0)


## The room is cleared: the TRADE lines pay, then the line is over.
func on_room_cleared(r: StageRoom) -> void:
	if line == "" or r.index != room:
		return
	var i := int(lucky)
	match line:
		"heart":
			for k in Tuning.card_hotfix_hearts[i]:
				game.drop_heart(StageRoom.middle() + Vector2(24.0 * k, 0.0))
			paid += Tuning.card_hotfix_hearts[i]
		"bounty":
			game.drop_bits(StageRoom.middle(), Tuning.card_hotfix_clear_bits[i], 40.0)
			paid += Tuning.card_hotfix_clear_bits[i]
		"rule":
			var m := _mutation()
			if lucky and removed_rule != "" and m != null:
				m.call(&"_pay", removed_rule)   # lucky: the rule is gone, its bounty is not
	_end()


## CardGame._guard_hit: REMOVED "hit" stops the room's first hits on the player whole.
func guard_hit(info: DamageInfo) -> bool:
	if hits_left <= 0 or info == null or info.faction != &"enemy" or room != game.current:
		return false
	hits_left -= 1
	guarded += 1
	if is_instance_valid(game.player):
		var h := Component.find(game.player, Health) as Health
		if h != null:
			h.grant_invulnerability(Tuning.card_hotfix_iframes)
		KitFx.play(game.world, "fx_poof", game.player.global_position, 12.0)
	if is_instance_valid(view):
		view.left = hits_left
		view.queue_redraw()
	return true
