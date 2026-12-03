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
## States (owner, M75 review: no door preview): PROTOTYPE a rule per room out of the six; 1.0
## adds the bonus rule BIT BURST to the pool (Tuning.card_rule_burst_bits more bits a kill);
## OVERCLOCKED as 1.0, and every kill in a room with a rule drops one more bit (+50%:
## Tuning.card_bits_per_kill is 2).

const RULES: Array[String] = ["big_shots", "bounce", "giants", "ice", "mitosis", "rush"]
const BONUS := "burst"
const TITLES := {"big_shots": "BIG SHOTS", "bounce": "RUBBER WALLS", "giants": "GIANTS", "ice": "ICE FLOOR", "mitosis": "MITOSIS",
	"rush": "RUSH HOUR", "burst": "BIT BURST"}
const SPLIT := &"card_split"

var rule := ""               ## the rule on now ("" none)
var rooms_ruled := 0         ## rooms entered with a rule on
var splits := 0
var bonus_bits := 0
var bursts := 0              ## kills burst into bits (the bonus rule)
var banner: RuleBanner
var _floor: Node2D


static func title_of(r: String) -> String:
	return String(TITLES.get(r, r.to_upper()))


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
	return r != null and (r.kind == StageRoom.NORMAL or r.kind == StageRoom.ELITE) and not r.spawns.is_empty()


func on_slot() -> void:
	if game.stage != null and not game.terminal.is_open:
		var r := game.room()
		if ruled(r) and not r.cleared:
			_start(rule_of(r.index), false)


func on_eject() -> void:
	_stop()


func on_room_entered(room: StageRoom) -> void:
	_stop()
	if ruled(room) and not room.cleared:
		_start(rule_of(room.index), true)


func on_room_cleared(_room: StageRoom) -> void:
	_stop()


func _start(r: String, show: bool) -> void:
	rule = r
	rooms_ruled += 1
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
		game.ui_add(banner, Vector2(StageRoom.art_size().x / 2.0, 30))


func _stop() -> void:
	if rule == "ice" and is_instance_valid(game.player):
		game.player.set(&"traction_mult", 1.0)
	if is_instance_valid(_floor):
		_floor.queue_free()
	_floor = null
	rule = ""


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


func on_kill(enemy: Node, _info: DamageInfo) -> void:
	if rule == "" or not (enemy is Node2D):
		return
	var n := (1 if rule == "rush" else 0) + (1 if state >= OVERCLOCKED else 0)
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


func widget_state() -> Dictionary:
	return {"rule": rule, "on": rule != "", "burst": state >= ONE}
