extends CardModule
## MUTATION (CHAOS, M75): every fight room gets one "room rule" (RULES), drawn on
## RunState.pick_rng the first time the room is entered, and kept for the stage (CardGame.memo). The rule is on while the room's fight lasts: walking in
## shows a short banner with its name and icon (RuleBanner, nothing stops) and the widget shows
## its icon; it lifts when the room is cleared. No rule touches gravity. Readable, not
## punishing: half the rules help the player.
##   rush       RUSH HOUR     walking enemies move faster; each kill drops a bit more
##   mitosis    MITOSIS       a common enemy splits in two small ones as it dies
##   bounce     RUBBER WALLS  the player's shots bounce off walls once more
##   ice        ICE FLOOR     the player slides (less grip); the floor is frosted
##   giants     GIANTS        common enemies are bigger, tougher and slower
##   big_shots  BIG SHOTS     the player's shots are bigger and hit harder
##   burst      BIT BURST     (1.0 and up) every enemy bursts into extra bits as it dies
## Ejected: the rule on now lifts; the rules drawn stay drawn (a module slotted again finds them).
## M75b (owner): each rule has a danger (DANGER, 1-3 stars, on the banner). Clearing a ruled
## room pays a bounty (Tuning.card_rule_bounty by danger) that bursts out of the room's middle;
## its size goes through CardGame.luck_roll on RunState.loot_rng (one draw: x1 / x1.25 / x1.5 / x2
## by Tuning.card_rule_bounty_odds, so Lucky 7 keeps the better of two, rolls again a plain x1
## at 1.0, and gives x2 overclocked).
## States (owner, M75 review: no door preview; M75b the bounty): PROTOTYPE a rule per room out of
## the six, the bounty; 1.0 the bounty x Tuning.card_rule_bounty_mult_1 and the bonus rule BIT
## BURST in the pool (Tuning.card_rule_burst_bits more bits a kill); OVERCLOCKED as 1.0, and
## every Tuning.card_rule_core_every-th ruled room cleared drops an upgrade core (the boss's,
## CardGame.drop_core) in the room's middle. (The M75 overclocked +1 bit a kill is gone.)
## M77d EVOLVED (Evolve overclocked): choose between 2 rules at the door, without a pause: a
## ruled room entered for the first time also draws a second rule (pick_rng, another one of the
## pool); the banner shows the rule on with the other one under it and "E: SWAP". The room starts
## under the first; E within Tuning.card_evo_rule_pick_s of walking in (with nothing else to take
## there) swaps to the second, once: the enemies already in lose the first rule's change and take
## the second's. The choice is kept for the stage. A small lime sign on the swap.
## Lucky 7 evolved: the cleared room's bounty is drawn and paid twice.
## M138.2 MUTAGEN (with Evolve, card-wide; owner pick 2026-12-15): the room's rule also works FOR YOU,
## in your own way, while it is on (MINE; it ends with the rule: the clear, a room change, an eject, the
## pair broken). A small plate under the player's feet (MutagenTag) echoes the banner: the rule's icon
## and what it does for you. Nothing here draws from any RNG; nothing ranks up.
##   rush       you move Tuning.card_mutagen_rush faster too (the player's mutagen_mult)
##   giants     the room's first hit on you is card_mutagen_skin smaller (a 1-heart hit: none)
##   ice        a shot of yours that hits an enemy chills it: x card_mutagen_chill speed, card_mutagen_chill_s
##   mitosis    a gun's shot that kills splits in two (card_mutagen_split of its damage, +-card_mutagen_split_deg)
##   big_shots  the enemies' shots fly card_mutagen_slow_shots slower
##   bounce     a shot of yours that bounced off a wall hits card_mutagen_bank harder (once a shot)
##   burst      each kill bursts: a blast of card_mutagen_burst_radius, card_mutagen_burst_damage

const RULES: Array[String] = ["big_shots", "bounce", "giants", "ice", "mitosis", "rush"]
const BONUS := "burst"
const TITLES := {"big_shots": "BIG SHOTS", "bounce": "RUBBER WALLS", "giants": "GIANTS", "ice": "ICE FLOOR", "mitosis": "MITOSIS",
	"rush": "RUSH HOUR", "burst": "BIT BURST"}
const SPLIT := &"card_split"
## M75b (owner): how dangerous a rule is, in stars.
const DANGER := {"big_shots": 1, "bounce": 1, "rush": 2, "giants": 2, "ice": 2, "mitosis": 3, "burst": 1}
## M138.2 MUTAGEN: what each rule does for you (the plate under your feet).
const MINE := {"rush": "YOU MOVE FASTER", "giants": "FIRST HIT -1", "ice": "YOUR HITS CHILL", "mitosis": "YOUR KILLS SPLIT",
	"big_shots": "THEIR SHOTS SLOW", "bounce": "BOUNCES HIT X1.5", "burst": "YOUR KILLS BURST"}
const MUTAGEN_SOURCE := &"card:mutagen"
const SLOWED := &"card_mutagen_slow"   ## an enemy shot's meta: MUTAGEN slowed it
const BANKED := &"card_mutagen_bank"   ## a shot of yours' meta: its bounce boost is spent

var rule := ""               ## the rule on now ("" none)
var rooms_ruled := 0         ## rooms entered with a rule on
var splits := 0
var bonus_bits := 0
var bursts := 0              ## kills burst into bits (the bonus rule)
var banner: RuleBanner
var bounties := 0            ## M75b: ruled rooms paid
var bounty_bits := 0         ## ...bits they paid
var last_bounty := 0
var ruled_cleared := 0       ## ruled rooms cleared (overclocked: a core every Tuning.card_rule_core_every)
var cores := 0
var core_waiting := false    ## a core was due while another still lay in the stage: the next clear drops it
var _floor: Node2D
var alt := ""                ## M77d evolved: the other rule E may still swap to ("" none)
var swaps := 0
var _pick_until := -1.0      ## game seconds: E swaps until then
var mine_uses := {}          ## M138.2 MUTAGEN: rule -> times its counterpart acted (tests)
var skin_spent := false      ## ...GIANTS: this room's first hit was taken
var mine_tag: Node2D         ## ...the plate under the player's feet (null: none)
var _chilled := {}           ## ...ICE: enemy -> game seconds its chill ends
var _mine_was := false


static func title_of(r: String) -> String:
	return String(TITLES.get(r, r.to_upper()))


static func danger_of(r: String) -> int:
	return int(DANGER.get(r, 1))


## The bounty of a rule of danger `d` in this state, before the luck roll.
func bounty_of(d: int) -> int:
	var base := Tuning.card_rule_bounty[clampi(d - 1, 0, Tuning.card_rule_bounty.size() - 1)]
	return roundi(base * (Tuning.card_rule_bounty_mult_1 if state >= ONE else 1.0))


## The luck roll's multiplier from one draw 0..9.
static func luck_mult(d: int) -> float:
	var odds := Tuning.card_rule_bounty_odds
	var tier := odds.size()
	for i in odds.size():
		if d < odds[i]:
			tier = i
			break
	return Tuning.card_rule_bounty_luck[clampi(tier, 0, Tuning.card_rule_bounty_luck.size() - 1)]


func _memo() -> Dictionary:
	if not game.memo.has(id):
		game.memo[id] = {}
	return game.memo[id]


## The rules a new room can draw now (1.0 and up: the bonus rule too).
func pool() -> Array[String]:
	var out: Array[String] = RULES.duplicate()
	if state >= ONE:
		out.append(BONUS)
	return out


## The rule of room `index` (drawn on RunState.pick_rng the first time it is asked).
func rule_of(index: int) -> String:
	var m := _memo()
	if not m.has(index):
		var p := pool()
		m[index] = p[RunState.pick_rng.randi_range(0, 9999) % p.size()]
	return String(m[index])


static func ruled(r: StageRoom) -> bool:
	return r != null and r.kind in [StageRoom.NORMAL, StageRoom.ELITE, StageRoom.CACHE] and not r.spawns.is_empty()   # M76: CACHE too


func on_slot() -> void:
	if not EventBus.projectile_hit_wall.is_connected(_on_wall):
		EventBus.projectile_hit_wall.connect(_on_wall)
	if game.stage != null and not game.terminal.is_open:
		var r := game.room()
		if ruled(r) and not r.cleared:
			_start(rule_of(r.index), false)


func on_eject() -> void:
	_stop()
	if EventBus.projectile_hit_wall.is_connected(_on_wall):
		EventBus.projectile_hit_wall.disconnect(_on_wall)


func on_room_entered(room: StageRoom) -> void:
	_stop()
	alt = ""
	if ruled(room) and not room.cleared:
		var key := "chosen_%d" % room.index
		if evolved() and not _memo().has(key):
			alt = alt_of(room.index)
			_pick_until = RunState.game_time + Tuning.card_evo_rule_pick_s
		_start(rule_of(room.index), true)


## M77d evolved: the second rule of room `index` (another rule of the pool, on pick_rng, drawn
## once and kept for the stage).
func alt_of(index: int) -> String:
	var key := "alt_%d" % index
	var m := _memo()
	if not m.has(key):
		var p := pool()
		p.erase(rule_of(index))
		m[key] = p[RunState.pick_rng.randi_range(0, 9999) % p.size()] if not p.is_empty() else ""
	return String(m[key])


## True while E would swap the room's rule for the other one.
func can_swap() -> bool:
	return alt != "" and rule != "" and RunState.game_time < _pick_until


func on_action(action: StringName) -> void:
	if action != &"interact" or not can_swap():
		return
	if game.offer_near() or game.drop_near() >= 0 or (game.floor_guns != null and game.floor_guns.near() >= 0) or game.station_near():
		return   # E takes what lies there first
	swap_rule()


## M77d evolved: the room's rule becomes the other one (once; kept for the stage).
func swap_rule() -> bool:
	if not can_swap():
		return false
	var old := rule
	var new_rule := alt
	alt = ""
	_memo()[game.current] = new_rule
	_memo()["chosen_%d" % game.current] = true
	_memo()["alt_%d" % game.current] = old
	var enemies := game.get_tree().get_nodes_in_group(&"enemy")
	for e in enemies:
		_undo(e, old)
	_stop()
	rooms_ruled -= 1   # the same room, ruled once
	_start(new_rule, true)
	for e in enemies:
		if is_instance_valid(e) and not e.is_queued_for_deletion():
			on_enemy_spawned(e)
	swaps += 1
	evo_sign()
	return true


## A rule's change on `enemy` taken back (rush and giants change enemies as they come in).
func _undo(enemy: Node, r: String) -> void:
	match r:
		"rush":
			if enemy.get(&"_speed_mult") != null:
				enemy.set(&"_speed_mult", float(enemy.get(&"_speed_mult")) / Tuning.card_rule_rush_speed)
		"giants":
			if not enemy.has_meta(&"card_giant"):
				return
			enemy.remove_meta(&"card_giant")
			var h := Component.find(enemy, Health) as Health
			if h != null:
				h.base_max_hp /= Tuning.card_rule_giant_hp
			if enemy.get(&"_speed_mult") != null:
				enemy.set(&"_speed_mult", float(enemy.get(&"_speed_mult")) / Tuning.card_rule_giant_speed)
			var kit := enemy.get_node_or_null(^"Kit") as KitActor
			if kit != null and not enemy.has_meta(&"card_champion"):
				kit.px = KitActor.PX


func on_room_cleared(room: StageRoom) -> void:
	if rule != "" and ruled(room):
		_pay(rule)
	_stop()


## M75b: the cleared room's bounty bursts out of its middle; overclocked, every
## Tuning.card_rule_core_every-th one also drops an upgrade core there.
func _pay(r: String) -> void:
	var at := StageRoom.middle()
	var mult := float(game.luck_roll(RunState.loot_rng, func(rng: RandomNumberGenerator) -> Variant: return luck_mult(rng.randi_range(0, 9)),
		func(v: Variant) -> float: return float(v), Tuning.card_rule_bounty_luck[-1], Tuning.card_rule_bounty_luck[0], at))
	var n := roundi(bounty_of(danger_of(r)) * mult)
	if game.luck_again(at):
		# M77d: Lucky 7 evolved: the bounty is drawn again and paid too.
		var mult2 := float(game.luck_roll(RunState.loot_rng, func(rng: RandomNumberGenerator) -> Variant: return luck_mult(rng.randi_range(0, 9)),
			func(v: Variant) -> float: return float(v), Tuning.card_rule_bounty_luck[-1], Tuning.card_rule_bounty_luck[0]))
		n += roundi(bounty_of(danger_of(r)) * mult2)
	last_bounty = n
	bounties += 1
	bounty_bits += n
	var ring := 0
	var left := n
	while left > 0:
		var k := mini(left, 12 + ring * 6)
		game.drop_bits(at, k, 30.0 + ring * 26.0)
		left -= k
		ring += 1
	ruled_cleared += 1
	if state >= OVERCLOCKED and (ruled_cleared % maxi(1, Tuning.card_rule_core_every) == 0 or core_waiting):
		if game.core.is_empty():
			game.drop_core(at)
			cores += 1
			core_waiting = false
		else:
			core_waiting = true


func _start(r: String, show: bool) -> void:
	rule = r
	rooms_ruled += 1
	skin_spent = false
	if r == "ice":
		game.player.set(&"traction_mult", Tuning.card_rule_ice)
		_floor = RuleFloor.new()
		_floor.name = "IceFloor"
		game.world.add_child(_floor)
	if show:
		if is_instance_valid(banner):
			banner.queue_free()
		banner = RuleBanner.new()
		banner.name = "RuleBanner"
		banner.rule = r
		banner.title = title_of(r)
		banner.danger = danger_of(r)
		if alt != "":
			# M77d evolved: the other rule under it, "E: SWAP", while the swap is open.
			banner.alt = alt
			banner.alt_title = title_of(alt)
			banner.alt_danger = danger_of(alt)
			banner.life = maxf(RuleBanner.LIFE, Tuning.card_evo_rule_pick_s)
		game.ui_add(banner, Vector2(StageRoom.art_size().x / 2.0, 30))


func _stop() -> void:
	if rule == "ice" and is_instance_valid(game.player):
		game.player.set(&"traction_mult", 1.0)
	if is_instance_valid(_floor):
		_floor.queue_free()
	_floor = null
	rule = ""
	_mine_off()


static func _common(enemy: Node) -> bool:
	return enemy.get(&"card_elite") != true and enemy.get(&"card_boss") != true and int(enemy.get(&"generation")) <= 0 \
			and enemy.get(&"archetype") != null


func on_enemy_spawned(enemy: Node) -> void:
	match rule:
		"rush":
			if enemy.get(&"_speed_mult") != null:
				enemy.set(&"_speed_mult", float(enemy.get(&"_speed_mult")) * Tuning.card_rule_rush_speed)
		"giants":
			if not _common(enemy):
				return
			var h := Component.find(enemy, Health) as Health
			if h != null:
				h.base_max_hp *= Tuning.card_rule_giant_hp
			if enemy.get(&"_speed_mult") != null:
				enemy.set(&"_speed_mult", float(enemy.get(&"_speed_mult")) * Tuning.card_rule_giant_speed)
			var kit := enemy.get_node_or_null(^"Kit") as KitActor
			if kit != null:
				kit.px = maxf(kit.px, 4.0)
			enemy.set_meta(&"card_giant", true)


func on_enemy_died(enemy: Node) -> void:
	if rule != "mitosis" or not _common(enemy) or enemy.has_meta(SPLIT) or not (enemy is Node2D):
		return
	var at := (enemy as Node2D).global_position
	for s: float in [-1.0, 1.0]:
		var kid := RunState.spawn(Spawner.SCENES[&"chaser"], at + Vector2(s * 20.0, 0), {&"from_spawner": true, &"generation": 1,
			&"hp_mult": Tuning.card_rule_split_hp, &"size_mult": 0.7})
		if kid != null:
			kid.set_meta(SPLIT, true)
			splits += 1


func on_kill(enemy: Node, info: DamageInfo) -> void:
	if rule == "" or not (enemy is Node2D):
		return
	if rule == BONUS and mine() and (info == null or info.source_patch != MUTAGEN_SOURCE):
		# M138.2 MUTAGEN, BIT BURST for you: the kill bursts (its own blasts' kills do not chain).
		_used("burst")
		Explosion.blast((enemy as Node2D).global_position, Tuning.card_mutagen_burst_radius, Tuning.card_mutagen_burst_damage,
				120.0, &"blast", MUTAGEN_SOURCE, false)
	var n := 1 if rule == "rush" else 0   # M75b: no overclocked +1 any more (the bounty pays)
	if rule == BONUS:
		n += Tuning.card_rule_burst_bits
		bursts += 1
	if n > 0:
		bonus_bits += n
		game.drop_bits((enemy as Node2D).global_position, n, 34.0 if rule == BONUS else 16.0)


func on_shot(shot: Node2D) -> void:
	match rule:
		"bounce":
			shot.set(&"bounces_left", int(shot.get(&"bounces_left")) + 1)
		"big_shots":
			game.big_shot(shot, Tuning.card_rule_big_scale, Tuning.card_rule_big_mult)


# --- M138.2 MUTAGEN: the rule works for you too -------------------------------------------------------

## The pair is on the card and a rule is on now: its counterpart works for you.
func mine() -> bool:
	return rule != "" and game != null and game.card != null and game.card.has_combo(CardCombos.MUTAGEN)


## What the rule on now does for you ("" none): the plate's line.
func mine_title() -> String:
	return String(MINE.get(rule, "")) if mine() else ""


func _used(r: String) -> void:
	mine_uses[r] = int(mine_uses.get(r, 0)) + 1


func tick(_delta: float) -> void:
	var on := mine()
	if on and not _mine_was:
		game.combo_fired(CardCombos.MUTAGEN, id)
	_mine_was = on
	if is_instance_valid(game.player):
		var fast := Tuning.card_mutagen_rush if on and rule == "rush" else 1.0
		if float(game.player.get(&"mutagen_mult")) != fast:
			game.player.set(&"mutagen_mult", fast)
			if fast != 1.0:
				_used("rush")
	if on and rule == "big_shots":
		for p in game.get_tree().get_nodes_in_group(&"enemy_projectile"):
			if p is Node2D and not p.has_meta(SLOWED) and p.get(&"velocity") is Vector2:
				p.set(&"velocity", (p.get(&"velocity") as Vector2) * Tuning.card_mutagen_slow_shots)
				p.set_meta(SLOWED, true)
				_used("big_shots")
	_thaw(not (on and rule == "ice"))
	if on and not is_instance_valid(mine_tag) and is_instance_valid(game.world):
		mine_tag = MutagenTag.new()
		mine_tag.name = "MutagenTag"
		mine_tag.set(&"mutation", self)
		game.world.add_child(mine_tag)
	elif not on and is_instance_valid(mine_tag):
		mine_tag.queue_free()
		mine_tag = null


## Every counterpart off (the rule lifted): your speed back, the chilled thawed, the plate gone.
func _mine_off() -> void:
	_mine_was = false
	if game != null and is_instance_valid(game.player):
		game.player.set(&"mutagen_mult", 1.0)
	_thaw(true)
	if is_instance_valid(mine_tag):
		mine_tag.queue_free()
	mine_tag = null


## ICE: chills that ran out (`all`: every one) end: the enemy's speed back.
func _thaw(all: bool) -> void:
	for e: Variant in _chilled.keys():
		if all or not is_instance_valid(e) or RunState.game_time >= float(_chilled[e]):
			if is_instance_valid(e):
				_speed(e as Node, 1.0 / Tuning.card_mutagen_chill)
			_chilled.erase(e)


static func _speed(e: Node, mult: float) -> void:
	if e.get(&"_speed_mult") != null:
		e.set(&"_speed_mult", float(e.get(&"_speed_mult")) * mult)
	elif e.get(&"card_speed_mult") != null:
		e.set(&"card_speed_mult", float(e.get(&"card_speed_mult")) * mult)


## The enemies chilled now (tests).
func chilled() -> Array:
	return _chilled.keys().filter(func(e: Variant) -> bool: return is_instance_valid(e))


## GIANTS: the room's first hit on you is card_mutagen_skin smaller (gone whole when that is all of it).
func guard_hit(info: DamageInfo) -> bool:
	if not mine() or rule != "giants" or skin_spent or info == null:
		return false
	skin_spent = true
	_used("giants")
	info.amount -= Tuning.card_mutagen_skin
	if is_instance_valid(game.world) and is_instance_valid(game.player):
		KitFx.rise(game.world, KitArt.tex_of("m109sign|-1|lime", func() -> KitBuf: return KitMods4.sign("-1", "lime")),
				game.player.global_position + Vector2(0, -44), 0.8)
	if info.amount > 0.0001:
		return false
	var h := Component.find(game.player, Health) as Health if is_instance_valid(game.player) else null
	if h != null:
		h.grant_invulnerability(Tuning.card_hotfix_iframes)
	return true


## ICE (chill the enemy hit) and MITOSIS (a gun's killing shot splits in two).
func on_shot_hit(shot: Node, target: Node, _pos: Vector2) -> void:
	if not mine() or shot == null or target == null or not target.is_in_group(&"enemy"):
		return
	if rule == "ice":
		if not _chilled.has(target):
			_speed(target, Tuning.card_mutagen_chill)
			_used("ice")
		_chilled[target] = RunState.game_time + Tuning.card_mutagen_chill_s
	elif rule == "mitosis" and String(shot.get(&"source_patch")).begins_with("weapon:"):
		var h := Component.find(target, Health) as Health
		var v: Variant = shot.get(&"velocity")
		if h == null or not h.dead or not (v is Vector2) or (v as Vector2) == Vector2.ZERO or not (target is Node2D):
			return
		_used("mitosis")
		var at := (target as Node2D).global_position
		var dmg := maxf(0.5, float(shot.get(&"damage")) * Tuning.card_mutagen_split)
		for s: float in [-1.0, 1.0]:
			RunState.spawn(Shooter.PROJECTILE, at + (v as Vector2).normalized() * 18.0, {&"kind": &"player_projectile",
				&"faction": &"player", &"velocity": (v as Vector2).rotated(deg_to_rad(Tuning.card_mutagen_split_deg) * s),
				&"damage": dmg, &"size": 0.7, &"source_patch": MUTAGEN_SOURCE})


## RUBBER WALLS: a shot of yours that bounced hits harder (once a shot).
func _on_wall(projectile: Node, _pos: Vector2, _normal: Vector2) -> void:
	if not mine() or rule != "bounce" or not is_instance_valid(projectile) or projectile.has_meta(BANKED):
		return
	if StringName(projectile.get(&"faction")) != &"player" or bool(projectile.get(&"_dead")):
		return
	projectile.set_meta(BANKED, true)
	projectile.set(&"damage", float(projectile.get(&"damage")) * Tuning.card_mutagen_bank)
	_used("bounce")


func widget_state() -> Dictionary:
	return {"rule": rule, "on": rule != "", "burst": state >= ONE}
