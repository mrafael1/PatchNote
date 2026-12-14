extends CardModule
## TRAINER (CONTROL, M109; owner 2026-12-09, the v21 mockup): the guns stay and the cage starts
## empty. A common enemy at Tuning.card_trainer_capture_hp of its HP or under (or at its last hit
## point) shows a mint dashed ring; E beside it (Tuning.card_trainer_reach) captures it. Never an
## elite, a boss or a module carrier (nor a thread, a copy, an echo: anything `card_plain`); a horde
## enemy yes; a champion joins at LV Tuning.card_trainer_champion_lv. The captured enemy leaves the
## room's enemies (no kill, no bits) and joins the team: a TeamMonster in the team's mint that
## keeps its kind's attack (melee, a shot, a lunge, a blast: ATTACK), follows the player between
## rooms and stages, has its own HP and a level 1-5 raised by its own kills
## (Tuning.card_trainer_levels). No orders: the team goes for the enemy the player last hit, else
## the nearest. A monster that falls sleeps where it fell until the room is cleared.
## States: the team's size, 1 / 2 / 3. OVERCLOCKED: a LV 5 monster grows and gains a second
## attack, a shockwave (Tuning.card_trainer_wave_*). With the team full nothing is captured (the
## ring is grey, "TEAM FULL").
## Ejected: the team leaves with the module (a chip swapped out or upgraded in the armory carries
## it: carry / restore).
## EVOLVED (Evolve overclocked right above it): the team's shots carry the bullet mods of the gun
## in the player's hand.
## ALPHA (with Transform, card-wide): while the beast form runs the team is in a frenzy (attacks
## Tuning.card_alpha_frenzy faster, cannot fall); the beast wears alpha_look().
## SWARM and TRAINER: Swarm's allies (evolved) are anonymous extras that stand still, stay in the
## enemy group (`card_ally`) and turn hostile after a few seconds; the team is a roster of bodies
## that are not enemies at all, that last and level.
## M129 HIVE MIND (with Swarm, card-wide): capturing a horde enemy also takes every horde enemy
## within Tuning.card_hive_reach of it (card_hive_max at most; any HP; never an elite, a boss, a
## carrier: as capturable, less the HP test) into ONE pack monster: one team slot, its LV the bodies
## in it (5 at most; its HP and damage are that level's), drawn big. The others leave the room as a
## captured enemy does (no kill, no bits).
## M131 SHORT CIRCUIT (a closed trace loop captured what was inside, any HP) was parked in M132.5;
## capture(enemy, true) still skips the HP test (the tests' quick captures use it).
## M129 STAMPEDE (legendary, with Swarm and Grapple; Grapple's key asks stampede()): every awake
## monster charges down the hook's line (a lane each, side by side) over Tuning.card_stampede_s and
## tramples what it passes within card_stampede_width: its damage x card_stampede_mult (its kills
## level it) and a push off the line (never a boss). A charging monster takes no hit.
## M132.3 STRATEGY SQUAD (M137.1: no longer a legendary: STRATEGY MODE with the Trainer on the card,
## CardStrategy.squad_on): in a turn fight the monsters take
## orders (CardStrategy: M132.4 in the SQUAD phase after your turn, 2 actions each: turn_move, turn_attack) and never act
## on their own (tick: they still take hits on the enemy's turn). Without it, as before.
## Draws no RNG.

const SOURCE := "card:trainer"
## What a captured kind does (by the start of its look; anything else: melee).
const ATTACK := {"spy": "shot", "pointer": "shot", "jammer": "shot", "worm": "lunge", "racer": "lunge", "bomb": "blast",
	"tear": "shot", "deadpx": "shot", "zfighter": "lunge",   # M110a: stage 4's kinds
	"ping": "lunge", "lagspike": "shot", "botmaster": "shot",   # M111a: stage 5's kinds (the rest: melee)
	"mergehalf": "shot", "todo": "lunge", "dep_spy": "shot", "dep_bomb": "blast"}   # M112a: stage 6's kinds (the rest: melee)
const MELEE_REACH := 52.0
## M132.1 (STAMPEDE readability): the charge's lanes, world px apart (a body's width and a little; a
## big one's), and how far ahead of the player each lane starts.
const LANE := 60.0
const LANE_BIG := 84.0
const LANE_AHEAD := 24.0
const BODY := 15.0

var team: Array[Dictionary] = []   ## {look, lv, kills, hp, asleep, cool, hurt, wave, lunge, node}
var focus: Node2D                  ## the enemy the player last hit
var captures := 0
var refusals := 0                  ## E with the team full
var falls := 0
var wakes := 0
var level_ups := 0
var team_kills := 0
var team_shots := 0
var waves := 0
var hits_taken := 0
var packs := 0                     ## M129 HIVE MIND: pack monsters made...
var pack_bodies := 0               ## ...horde enemies they took on top of the captured one
var charges := 0                   ## M129 STAMPEDE: monsters sent charging
var trampled := 0                  ## ...hits their charges landed
var _near := false                 ## a capturable enemy is beside the player (the widget's lamp)
var _carried := false


func cap() -> int:
	return clampi(state + 1, 1, 3)


static func attack_of(look: String) -> String:
	for k: String in ATTACK:
		if look.begins_with(k):
			return String(ATTACK[k])
	return "melee"


static func max_hp_at(lv: int) -> int:
	return int(Tuning.card_trainer_hp + floorf((lv - 1) * Tuning.card_trainer_hp_lv))


static func damage_at(lv: int) -> float:
	return Tuning.card_trainer_damage * (1.0 + (lv - 1) * Tuning.card_trainer_damage_lv)


## The kills a monster needs in all for the level after `lv` (0: none, it is at the top).
static func kills_for(lv: int) -> int:
	var steps: Array[int] = Tuning.card_trainer_levels
	return steps[lv - 1] if lv >= 1 and lv <= steps.size() else 0


# --- capture --------------------------------------------------------------------------------

## True when `enemy` may join a team: a common enemy, weak enough. (The team's size is not asked.)
## `any_hp` skips the HP test (M131's SHORT CIRCUIT, parked in M132.5; tests use it).
func capturable(enemy: Node, any_hp := false) -> bool:
	if not EnemyCommon.targetable(enemy) or not enemy.is_in_group(&"enemy") or not (enemy is Node2D):
		return false
	if enemy.get(&"card_plain") == true or enemy.get(&"card_boss") == true or enemy.get(&"card_elite") == true:
		return false
	if enemy.has_meta(CardGame.CARRY_META) or enemy.has_meta(&"card_ally") or enemy.has_meta(&"card_transforming"):
		return false
	var h := Component.find(enemy, Health) as Health
	if h == null or h.dead or h.hp() <= 0.0:
		return false
	if any_hp:
		return true
	return h.hp() <= maxf(Tuning.card_trainer_capture_min, h.max_hp() * Tuning.card_trainer_capture_hp) + 0.001


## The capturable enemy nearest the player, within reach (null: none).
func capture_target() -> Node2D:
	if not is_instance_valid(game.player):
		return null
	var me: Vector2 = game.player.global_position
	var best: Node2D = null
	var best_d := Tuning.card_trainer_reach
	for e in game.get_tree().get_nodes_in_group(&"enemy"):
		if not capturable(e):
			continue
		var d := (e as Node2D).global_position.distance_to(me)
		if d <= best_d:
			best_d = d
			best = e
	return best


## `enemy` joins the team. False when it cannot (not capturable, the team is full). `any_hp` skips
## the HP test (M131's SHORT CIRCUIT used it; parked in M132.5, the tests still do).
func capture(enemy: Node, any_hp := false) -> bool:
	if not capturable(enemy, any_hp):
		return false
	var at := (enemy as Node2D).global_position
	if team.size() >= cap():
		refusals += 1
		_sign("TEAM FULL", "grey", at + Vector2(0, -44))
		return false
	var lv := Tuning.card_trainer_champion_lv if enemy.has_meta(&"card_champion") else 1
	var pack := _hive(enemy, at)   # M129 HIVE MIND
	if pack > 1:
		lv = maxi(lv, mini(5, pack))
	var m := {"look": CardFoes.look_of(enemy), "lv": lv, "kills": kills_for(lv - 1) if lv > 1 else 0, "hp": max_hp_at(lv),
		"asleep": false, "cool": 0.5, "hurt": 0.0, "wave": Tuning.card_trainer_wave_s, "lunge": 0.0, "node": null, "pack": pack}
	team.append(m)
	captures += 1
	if focus == enemy:
		focus = null
	# It leaves the room's enemies: no kill, no bits, and it stays gone on a later visit.
	if enemy.has_meta(CardGame.SPAWN_KEY) and game.stage != null and not game.room().cleared:
		game.room().killed[String(enemy.get_meta(CardGame.SPAWN_KEY))] = true
	enemy.remove_from_group(&"enemy")
	enemy.queue_free()
	_node(team.size() - 1, at)
	game.sound.play(&"monster_capture", 0.0)
	game.reward_fx(id)
	if not SaveGame.reduce_flashing() and is_instance_valid(game.world):
		KitFx.ring(game.world, at, 10, "mint")
		KitFx.play(game.world, "fx_glint", at + Vector2(0, -18), 12.0)
	return true


## M129 HIVE MIND: `enemy` (being captured at `at`) is a horde enemy: the horde within
## Tuning.card_hive_reach joins it (the nearest first, card_hive_max at most), each leaving the room
## as a captured one does. Returns the bodies of the pack (1: no pack).
func _hive(enemy: Node, at: Vector2) -> int:
	if not game.card.has_combo(CardCombos.HIVE_MIND) or not enemy.has_meta(&"card_swarm"):
		return 1
	var near: Array = []
	for e in game.get_tree().get_nodes_in_group(&"enemy"):
		if e == enemy or not e.has_meta(&"card_swarm") or not (e is Node2D) or not EnemyCommon.targetable(e):
			continue
		if e.get(&"card_plain") == true or e.get(&"card_boss") == true or e.get(&"card_elite") == true:
			continue
		if e.has_meta(CardGame.CARRY_META) or e.has_meta(&"card_ally") or e.has_meta(&"card_transforming"):
			continue
		var d := (e as Node2D).global_position.distance_to(at)
		if d <= Tuning.card_hive_reach:
			near.append([d, e])
	near.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	var n := 0
	for row: Array in near:
		if n >= Tuning.card_hive_max:
			break
		var e: Node2D = row[1]
		n += 1
		if focus == e:
			focus = null
		if e.has_meta(CardGame.SPAWN_KEY) and game.stage != null and not game.room().cleared:
			game.room().killed[String(e.get_meta(CardGame.SPAWN_KEY))] = true
		if is_instance_valid(game.world) and not SaveGame.reduce_flashing():
			KitFx.ring(game.world, e.global_position, 8, "mint")
		e.remove_from_group(&"enemy")
		e.queue_free()
	if n > 0:
		packs += 1
		pack_bodies += n
		_sign("PACK x%d" % (n + 1), "mint", at + Vector2(0, -60))
		game.combo_fired(CardCombos.HIVE_MIND, id)
	return n + 1


func on_action(action: StringName) -> void:
	if action != &"interact" or game.offer_near() or game.drop_near() >= 0:
		return
	if game.heat_locked() or game.turn_fight():
		return   # M132.2: Overheat's cooling delay; M134.1: in a turn fight CAPTURE is the bar's action
	var e := capture_target()
	if e != null:
		capture(e)


# --- the team -------------------------------------------------------------------------------

## The team's bodies in the room (tests, the captures).
func nodes() -> Array[TeamMonster]:
	var out: Array[TeamMonster] = []
	for m in team:
		if is_instance_valid(m.get("node")):
			out.append(m["node"])
	return out


## The look of the highest-level monster ("" with an empty team): ALPHA's beast wears it.
func alpha_look() -> String:
	var best := ""
	var best_lv := 0
	for m in team:
		if int(m["lv"]) > best_lv:
			best_lv = int(m["lv"])
			best = String(m["look"])
	return best


## ALPHA: the beast form runs and the pair is on the card.
func frenzy() -> bool:
	return game.beast() and game.card.has_combo(CardCombos.ALPHA)


func _spot(i: int) -> Vector2:
	var a := PI * (0.75 + 0.5 * i)
	return Vector2(cos(a), sin(a) * 0.7) * Tuning.card_trainer_follow


## Monster `i`'s body (made when it is missing: a new room, a new stage).
func _node(i: int, at := Vector2.INF) -> TeamMonster:
	var m := team[i]
	var n: Variant = m.get("node")
	if is_instance_valid(n) and (n as Node).is_inside_tree():
		return n
	if not is_instance_valid(game.world) or not is_instance_valid(game.player):
		return null
	var node := TeamMonster.new()
	node.name = "TeamMonster%d" % i
	node.position = at if at != Vector2.INF else _clamp(game.player.global_position + _spot(i))
	game.world.add_child(node)
	m["node"] = node
	_show(i)
	return node


func _show(i: int) -> void:
	var m := team[i]
	var node: Variant = m.get("node")
	if not is_instance_valid(node):
		return
	var n := node as TeamMonster
	n.look = String(m["look"])
	n.lv = int(m["lv"])
	n.hp = int(m["hp"])
	n.max_hp = max_hp_at(int(m["lv"]))
	n.asleep = bool(m["asleep"])
	n.big = _big(m)
	n.pack = int(m.get("pack", 1))   # M129 HIVE MIND
	n.frenzy = frenzy() and not bool(m["asleep"])


func _big(m: Dictionary) -> bool:
	return state >= OVERCLOCKED and int(m["lv"]) >= 5


static func _clamp(p: Vector2) -> Vector2:
	var r := StageRoom.floor_rect().grow(-20.0)
	return Vector2(clampf(p.x, r.position.x, r.end.x), clampf(p.y, r.position.y, r.end.y))


func on_slot() -> void:
	_carried = false


func on_room_entered(room: StageRoom) -> void:
	focus = null
	for i in team.size():
		var m := team[i]
		if room.cleared and bool(m["asleep"]):
			_wake(i)
		var n := _node(i)
		if n != null and is_instance_valid(game.player):
			n.position = _clamp(game.player.global_position + _spot(i))
		m["lunge"] = 0.0


func on_room_cleared(_room: StageRoom) -> void:
	for i in team.size():
		if bool(team[i]["asleep"]):
			_wake(i)


func _wake(i: int) -> void:
	var m := team[i]
	m["asleep"] = false
	m["hp"] = max_hp_at(int(m["lv"]))
	wakes += 1
	_show(i)


func on_state_changed() -> void:
	# A lift that goes (Evolve moved away) takes the last cage with it.
	while team.size() > cap():
		_free_node(team.size() - 1, true)
		team.pop_back()
	for i in team.size():
		_show(i)


func _free_node(i: int, puff: bool) -> void:
	var n: Variant = team[i].get("node")
	if is_instance_valid(n):
		if puff and is_instance_valid(game.world):
			KitFx.play(game.world, "fx_poof", (n as Node2D).global_position, 10.0)
		(n as Node).queue_free()
	team[i]["node"] = null


func carry() -> Dictionary:
	var rows: Array = []
	for m in team:
		rows.append({"look": m["look"], "lv": m["lv"], "kills": m["kills"], "hp": m["hp"], "asleep": m["asleep"], "pack": m.get("pack", 1)})
	_carried = true
	return {"team": rows}


func restore(d: Dictionary) -> void:
	team = []
	for row: Dictionary in d.get("team", []):
		if team.size() >= cap():
			break
		team.append({"look": String(row["look"]), "lv": int(row["lv"]), "kills": int(row["kills"]), "hp": int(row["hp"]),
			"asleep": bool(row["asleep"]), "cool": 0.5, "hurt": 0.0, "wave": Tuning.card_trainer_wave_s, "lunge": 0.0, "node": null,
			"pack": int(row.get("pack", 1))})
	for i in team.size():
		_node(i)


## The team leaves with the module (a carried chip takes it along without the puff).
func on_eject() -> void:
	for i in team.size():
		_free_node(i, not _carried)
	team = []
	focus = null
	_near = false
	if game.get_tree() != null:
		for e in game.get_tree().get_nodes_in_group(&"enemy"):
			var kit := e.get_node_or_null(^"Kit") as KitActor
			if kit != null:
				kit.capture = 0
				kit.capture_key = false


## The enemy the player's shot hit is the team's target (not the team's own shots).
func on_shot_hit(shot: Node, target: Node, _pos: Vector2) -> void:
	if shot != null and String(shot.get(&"source_patch")).begins_with(SOURCE):
		return
	focus_on(target)


func focus_on(target: Node) -> void:
	if target is Node2D and target.is_in_group(&"enemy") and EnemyCommon.targetable(target):
		focus = target


## A kill by one of the team's attacks levels that monster.
func on_kill(_enemy: Node, info: DamageInfo) -> void:
	if info == null or not String(info.source_patch).begins_with(SOURCE):
		return
	var i := int(String(info.source_patch).trim_prefix(SOURCE))
	if i < 0 or i >= team.size():
		return
	team_kills += 1
	credit(i)


## One kill for monster `i`: a level when it has enough (full HP with it).
func credit(i: int) -> void:
	var m := team[i]
	m["kills"] = int(m["kills"]) + 1
	while int(m["lv"]) < 5 and int(m["kills"]) >= kills_for(int(m["lv"])):
		m["lv"] = int(m["lv"]) + 1
		m["hp"] = max_hp_at(int(m["lv"]))
		level_ups += 1
		game.sound.play(&"monster_level", 0.0)
		var n: Variant = m.get("node")
		if is_instance_valid(n):
			_sign("LV %d" % int(m["lv"]), "gold" if int(m["lv"]) >= 5 else "mint", (n as Node2D).global_position + Vector2(0, -50))
	_show(i)


func _sign(text: String, ramp: String, at: Vector2) -> void:
	if not is_instance_valid(game.world):
		return
	KitFx.rise(game.world, KitArt.tex_of("m109sign|%s|%s" % [text, ramp], func() -> KitBuf: return KitMods4.sign(text, ramp)), at, 0.8)


# --- the tick: the rings, then each monster ---------------------------------------------------

func tick(delta: float) -> void:
	_mark()
	if team.is_empty() or not is_instance_valid(game.player):
		return
	if focus != null and (not is_instance_valid(focus) or not EnemyCommon.targetable(focus) or not focus.is_in_group(&"enemy")):
		focus = null
	var fast := frenzy()
	var held := game.strategy != null and game.strategy.squad()
	for i in team.size():
		var m := team[i]
		var n := _node(i)
		if n == null:
			continue
		n.frenzy = fast and not bool(m["asleep"])
		n.big = _big(m)
		if bool(m["asleep"]):
			continue
		if m.has("charge"):
			_charge(i, n, delta)   # M129 STAMPEDE: no hit taken, no attack of its own meanwhile
			continue
		m["cool"] = float(m["cool"]) - delta * (Tuning.card_alpha_frenzy if fast else 1.0)
		m["hurt"] = float(m["hurt"]) - delta
		m["wave"] = float(m["wave"]) - delta * (Tuning.card_alpha_frenzy if fast else 1.0)
		if not fast:
			_take_hits(i, n)
			if bool(m["asleep"]):
				continue
		if held:
			continue   # M132.3 STRATEGY SQUAD: it acts on your orders only (CardStrategy)
		_act(i, n, delta)


# --- M132.3 STRATEGY SQUAD: a monster's turn ----------------------------------------------------------

## Monster `i`'s body in the room (null: none; made when missing, as the tick does).
func body(i: int) -> TeamMonster:
	if i < 0 or i >= team.size():
		return null
	return _node(i)


## What monster `i`'s ACTION does (the panel's readout): its kind's attack.
func turn_kind(i: int) -> String:
	match attack_of(String(team[i]["look"])):
		"shot":
			return "SHOOTS"
		"lunge":
			return "LUNGE X2"
		"blast":
			return "BLAST X2"
	return "BITE"


## Monster `i`'s attack reach on its turn (world px): a shooter's range, a lunger's lunge (4 tiles),
## a blaster's blast, a biter's bite and a body.
func turn_reach(i: int) -> float:
	match attack_of(String(team[i]["look"])):
		"shot":
			return Tuning.card_trainer_range
		"lunge":
			return Tuning.TILE * 4.0
		"blast":
			return Tuning.card_trainer_blast_reach
	return MELEE_REACH + BODY


## Monster `i` can attack `foe` from where it stands: awake, in reach, and (a shot, a lunge) a clear line.
func can_attack(i: int, foe: Node2D) -> bool:
	if i < 0 or i >= team.size() or bool(team[i]["asleep"]) or not is_instance_valid(foe) or not EnemyCommon.targetable(foe):
		return false
	var n := body(i)
	if n == null or n.global_position.distance_to(foe.global_position) > turn_reach(i):
		return false
	var kind := attack_of(String(team[i]["look"]))
	return not ((kind == "shot" or kind == "lunge") and EnemyCommon.ray_hits_world(n, n.global_position, foe.global_position))


## MOVE: monster `i` goes to `to` at once (CardStrategy clamped it to its ring and the floor).
func turn_move(i: int, to: Vector2) -> void:
	var n := body(i)
	if n == null:
		return
	if absf(to.x - n.global_position.x) > 4.0:
		n.flip = to.x < n.global_position.x
	n.global_position = to
	team[i]["lunge"] = 0.0
	n.queue_redraw()


## ACTION: monster `i`'s own attack on `foe`, at once (its damage and level rules; a kill levels it
## through on_kill as ever). A biter steps up to bite, a lunger lunges to the foe (x2), a shooter
## fires its shot (it lands at once: CardStrategy.land_all), a blaster pops round itself (x2).
## False when it cannot (can_attack).
func turn_attack(i: int, foe: Node2D) -> bool:
	if not can_attack(i, foe):
		return false
	var m := team[i]
	var n := body(i)
	var to := foe.global_position - n.global_position
	var dmg := damage_at(int(m["lv"]))
	if absf(to.x) > 4.0:
		n.flip = to.x < 0.0
	match attack_of(String(m["look"])):
		"shot":
			_fire(i, n, to.normalized(), dmg)
		"lunge":
			n.global_position = _clamp(foe.global_position - to.normalized() * (MELEE_REACH - 12.0))
			_hit(i, n, foe, dmg * 2.0)
			n.strike = 0.4
		"blast":
			n.strike = 0.25
			Explosion.blast(n.global_position, Tuning.card_trainer_blast_reach, dmg * 2.0, 200.0, &"explosion",
					StringName("%s%d" % [SOURCE, i]), false)
		_:
			if to.length() > MELEE_REACH:
				n.global_position = _clamp(foe.global_position - to.normalized() * (MELEE_REACH - 8.0))
			_hit(i, n, foe, dmg)
	n.queue_redraw()
	return true


# --- M129 STAMPEDE -------------------------------------------------------------------------------

## The hook's key from `from` along `dir` (Grapple asks): every awake monster charges down the line,
## a lane each. False: nobody awake (the hook throws as usual).
func stampede(from: Vector2, dir: Vector2) -> bool:
	if dir == Vector2.ZERO or not is_instance_valid(game.player):
		return false
	var who: Array[int] = []
	for i in team.size():
		if not bool(team[i]["asleep"]) and _node(i) != null:
			who.append(i)
	if who.is_empty():
		return false
	var d := dir.normalized()
	var far := Tuning.card_hook_range
	while far > Tuning.TILE and EnemyCommon.ray_hits_world(game.player, from, from + d * far):
		far -= 16.0
	var side := d.orthogonal()
	var gap := LANE
	for i in who:
		var b := _node(i)
		if b.big or b.pack > 1:
			gap = LANE_BIG
	var calm := SaveGame.reduce_flashing()
	for k in who.size():
		var i := who[k]
		var n := _node(i)
		# M132.1: each monster takes its own lane from beside the player (a body apart: they never
		# overlap), not from where it stood (the paths crossed).
		var lane := side * (k - (who.size() - 1) / 2.0) * gap
		var start := _clamp(from + lane + d * LANE_AHEAD)
		if is_instance_valid(game.world) and not calm and n.global_position.distance_to(start) > 8.0:
			KitFx.play(game.world, "fx_poof", n.global_position, 14.0)
		n.global_position = start
		team[i]["charge"] = {"from": start, "to": _clamp(from + lane + d * far), "t": 0.0, "hit": {}, "dir": d}
		team[i]["lunge"] = 0.0
		n.strike = Tuning.card_stampede_s
		n.flip = d.x < 0.0
		n.charge_dir = d
		charges += 1
	if is_instance_valid(game.world) and not SaveGame.reduce_flashing():
		KitFx.play(game.world, "fx_poof", from, 10.0)
	return true


## Monster `i` charging: along its lane, trampling what it passes.
func _charge(i: int, n: TeamMonster, delta: float) -> void:
	var m := team[i]
	var c: Dictionary = m["charge"]
	c["t"] = float(c["t"]) + delta
	var u := clampf(float(c["t"]) / maxf(Tuning.card_stampede_s, 0.02), 0.0, 1.0)
	n.global_position = (c["from"] as Vector2).lerp(c["to"] as Vector2, u)
	n.strike = maxf(n.strike, 0.1)
	var d: Vector2 = c["dir"]
	var hit: Dictionary = c["hit"]
	var dmg := damage_at(int(m["lv"])) * Tuning.card_stampede_mult
	for e in game.get_tree().get_nodes_in_group(&"enemy"):
		var foe := e as Node2D
		if foe == null or hit.has(foe) or not EnemyCommon.targetable(foe) or foe.has_meta(&"card_ally") or foe.has_meta(&"card_transforming"):
			continue
		if foe.global_position.distance_to(n.global_position) > Tuning.card_stampede_width:
			continue
		hit[foe] = true
		trampled += 1
		var h := Component.find(foe, Health) as Health
		if h != null and not h.dead:
			h.take(DamageInfo.make(dmg, &"projectile", &"player", n.global_position, StringName("%s%d" % [SOURCE, i])))
		if is_instance_valid(foe) and foe.get(&"card_boss") != true:
			var mover := Component.find(foe, Mover) as Mover
			var away := d.orthogonal() * signf(d.orthogonal().dot(foe.global_position - n.global_position) + 0.001)
			if mover != null:
				mover.knockback(away * Tuning.card_stampede_knock)
		if is_instance_valid(game.world) and is_instance_valid(foe):
			KitFx.play(game.world, "fx_spark", foe.global_position, 20.0)
			# M132.1: the trampled one shows it: a white frame and a jolt off the line (KitActor.cut_hit;
			# no white under reduce_flashing), a mint ring (none under reduce_flashing).
			var kit := foe.get_node_or_null(^"Kit") as KitActor
			if kit != null:
				kit.cut_hit(d.orthogonal() * signf(d.orthogonal().dot(foe.global_position - n.global_position) + 0.001) + d)
			if not SaveGame.reduce_flashing():
				KitFx.ring(game.world, foe.global_position, 12, "mint")
	# M132.1: dust kicked up along the line, every fourth tick a monster (still under reduce_flashing:
	# dust does not flash).
	if is_instance_valid(game.world) and (Engine.get_physics_frames() + i) % 4 == 0:
		KitFx.play(game.world, "fx_poof", n.global_position + Vector2(0, TeamMonster.GROUND - 4.0), 18.0)
	if u >= 1.0:
		m.erase("charge")
		m["hurt"] = 0.3
		n.charge_dir = Vector2.ZERO


## The monsters charging now (tests).
func charging() -> int:
	return team.filter(func(m: Dictionary) -> bool: return m.has("charge")).size()


## The capture rings: every enemy that can be captured wears one (grey with the team full); the
## one in reach shows the key.
func _mark() -> void:
	var full := team.size() >= cap()
	var near := capture_target()
	_near = near != null and not full
	for e in game.get_tree().get_nodes_in_group(&"enemy"):
		var kit := e.get_node_or_null(^"Kit") as KitActor
		if kit == null:
			continue
		kit.capture = (2 if full else 1) if capturable(e) else 0
		kit.capture_key = e == near and not full


func _target(n: TeamMonster) -> Node2D:
	if focus != null:
		return focus
	var best: Node2D = null
	var best_d := Tuning.card_trainer_sight
	for e in game.get_tree().get_nodes_in_group(&"enemy"):
		var foe := e as Node2D
		if not EnemyCommon.targetable(foe) or foe.has_meta(&"card_ally") or foe.has_meta(&"card_transforming"):
			continue
		var d := foe.global_position.distance_to(n.global_position)
		if d < best_d:
			best_d = d
			best = foe
	return best


## One step of `n` toward `goal` at `speed` (a wall ahead: it slides along it).
func _walk(n: TeamMonster, goal: Vector2, speed: float, delta: float) -> void:
	var to := goal - n.global_position
	if to.length() < 2.0:
		return
	var step := to.normalized() * minf(to.length(), speed * delta)
	var at := n.global_position
	for s: Vector2 in [step, Vector2(step.x, 0.0), Vector2(0.0, step.y)]:
		if s == Vector2.ZERO:
			continue
		if not EnemyCommon.ray_hits_world(n, at, at + s + s.normalized() * BODY):
			n.global_position = _clamp(at + s)
			break
	if absf(to.x) > 4.0:
		n.flip = to.x < 0.0
	# Two monsters never stand on each other.
	for other in nodes():
		if other != n and other.global_position.distance_to(n.global_position) < 22.0:
			var away := n.global_position - other.global_position
			n.global_position = _clamp(n.global_position + (away.normalized() if away != Vector2.ZERO else Vector2.RIGHT) * 60.0 * delta)


func _act(i: int, n: TeamMonster, delta: float) -> void:
	var m := team[i]
	var foe := _target(n)
	var speed := Tuning.card_trainer_speed
	if foe == null:
		var home: Vector2 = game.player.global_position + _spot(i)
		if n.global_position.distance_to(home) > Tuning.TILE * 0.5:
			_walk(n, home, speed, delta)
		return
	var to := foe.global_position - n.global_position
	var dist := to.length()
	var dmg := damage_at(int(m["lv"]))
	var blocked := EnemyCommon.ray_hits_world(n, n.global_position, foe.global_position)
	if absf(to.x) > 4.0:
		n.flip = to.x < 0.0
	# Overclocked: a LV 5 monster's second attack, a shockwave around it.
	if _big(m) and float(m["wave"]) <= 0.0 and dist <= Tuning.card_trainer_wave_reach:
		m["wave"] = Tuning.card_trainer_wave_s
		waves += 1
		n.strike = 0.2
		Explosion.blast(n.global_position, Tuning.card_trainer_wave_reach, Tuning.card_trainer_wave_damage, 220.0, &"explosion",
				StringName("%s%d" % [SOURCE, i]), false)
	match attack_of(String(m["look"])):
		"shot":
			if dist > Tuning.card_trainer_range or blocked:
				_walk(n, foe.global_position, speed, delta)
			elif float(m["cool"]) <= 0.0:
				m["cool"] = Tuning.card_trainer_shot_s
				_fire(i, n, to.normalized(), dmg)
		"lunge":
			if float(m["lunge"]) > 0.0:
				# The lunge runs: fast and straight; it lands its hit on arrival.
				m["lunge"] = float(m["lunge"]) - delta
				_walk(n, foe.global_position, speed * 3.0, delta)
				if dist <= MELEE_REACH:
					m["lunge"] = 0.0
					_hit(i, n, foe, dmg * 2.0)
			elif float(m["cool"]) <= 0.0 and dist <= Tuning.TILE * 4.0 and not blocked:
				m["cool"] = Tuning.card_trainer_lunge_s
				m["lunge"] = 0.4
				n.strike = 0.4
			elif dist > Tuning.TILE * 2.5 or blocked:
				_walk(n, foe.global_position, speed, delta)
		"blast":
			if dist > Tuning.card_trainer_blast_reach * 0.6 or blocked:
				_walk(n, foe.global_position, speed, delta)
			elif float(m["cool"]) <= 0.0:
				m["cool"] = Tuning.card_trainer_blast_s
				n.strike = 0.25
				Explosion.blast(n.global_position, Tuning.card_trainer_blast_reach, dmg * 2.0, 200.0, &"explosion",
						StringName("%s%d" % [SOURCE, i]), false)
		_:
			if dist > MELEE_REACH - 8.0:
				_walk(n, foe.global_position, speed, delta)
			if dist <= MELEE_REACH and float(m["cool"]) <= 0.0:
				m["cool"] = Tuning.card_trainer_hit_s
				_hit(i, n, foe, dmg)


func _hit(i: int, n: TeamMonster, foe: Node2D, dmg: float) -> void:
	var h := Component.find(foe, Health) as Health
	if h == null or h.dead:
		return
	n.strike = 0.2
	var dir := (foe.global_position - n.global_position).normalized()
	h.take(DamageInfo.make(dmg, &"projectile", &"player", n.global_position, StringName("%s%d" % [SOURCE, i])))
	if is_instance_valid(foe) and not h.dead:
		var kit := foe.get_node_or_null(^"Kit") as KitActor
		if kit != null:
			kit.cut_hit(dir)
	if is_instance_valid(game.world):
		KitFx.play(game.world, "fx_spark", foe.global_position, 20.0)


## A shooter's shot: a player's shot of the team's own (evolved: with the bullet mods of the gun in
## the player's hand).
func _fire(i: int, n: TeamMonster, dir: Vector2, dmg: float) -> void:
	if dir == Vector2.ZERO:
		return
	n.strike = 0.2
	var shot := RunState.spawn(Shooter.PROJECTILE, n.global_position + Vector2(0, -8) + dir * 18.0, {&"kind": &"player_projectile",
		&"faction": &"player", &"velocity": dir * Tuning.card_piggy_speed * 0.8, &"damage": dmg, &"size": 0.8,
		&"source_patch": StringName("%s%d" % [SOURCE, i])})
	if shot == null:
		return
	team_shots += 1
	if evolved():
		var lo := game.loadout()
		var gun := lo.current() if lo != null else null
		if gun != null and not CardGuns.is_blade(gun):
			CardBullets.apply(gun, shot as Node2D)
			evo_sign(n.global_position + Vector2(0, -40))


## What reaches monster `i` hurts it: an enemy's shot, an enemy's touch (one hit at most every
## Tuning.card_trainer_hurt_s). At 0 HP it falls asleep where it stands.
func _take_hits(i: int, n: TeamMonster) -> void:
	var m := team[i]
	if float(m["hurt"]) > 0.0:
		return
	var at := n.global_position + Vector2(0, -6)
	var dmg := 0.0
	for p in game.get_tree().get_nodes_in_group(&"enemy_projectile"):
		var shot := p as Node2D
		if shot == null or shot.is_queued_for_deletion() or not shot.has_method(&"despawn") or not shot.is_inside_tree():
			continue
		if shot.global_position.distance_to(at) <= BODY + 3.0:
			var d: Variant = shot.get(&"damage")
			dmg = maxf(1.0, float(d) if d != null else 1.0)
			shot.call(&"despawn")
			break
	if dmg <= 0.0:
		for e in game.get_tree().get_nodes_in_group(&"enemy"):
			var foe := e as Node2D
			if not EnemyCommon.targetable(foe) or foe.process_mode == Node.PROCESS_MODE_DISABLED or EnemyCommon.asleep(foe):
				continue
			if foe.has_meta(&"card_ally") or foe.has_meta(&"card_transforming"):
				continue
			if foe.global_position.distance_to(n.global_position) <= BODY * 2.0:
				dmg = 1.0
				break
	if dmg > 0.0:
		hurt(i, dmg)


## Monster `i` takes `dmg` (tests call it too). Nothing in a frenzy.
func hurt(i: int, dmg: float) -> void:
	if i < 0 or i >= team.size() or bool(team[i]["asleep"]) or frenzy():
		return
	var m := team[i]
	hits_taken += 1
	m["hurt"] = Tuning.card_trainer_hurt_s
	m["hp"] = maxi(0, int(m["hp"]) - maxi(1, roundi(dmg)))
	var n: Variant = m.get("node")
	if is_instance_valid(n):
		(n as TeamMonster).hurt()
	if int(m["hp"]) <= 0:
		m["asleep"] = true
		m["lunge"] = 0.0
		falls += 1
		game.sound.play(&"monster_down", 0.0)
	_show(i)


func widget_state() -> Dictionary:
	var rows: Array = []
	for m in team:
		rows.append({"look": m["look"], "hp": m["hp"], "max": max_hp_at(int(m["lv"])), "lv": m["lv"], "asleep": m["asleep"], "big": _big(m)})
	return {"team": rows, "cap": cap(), "near": _near, "full": team.size() >= cap()}
