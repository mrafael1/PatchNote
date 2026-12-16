extends CardModule
## GRAPPLE (MOVE, M75): takes the dash's place (M78a: the dash module highest on the tower owns the dash key). The
## dash key throws a hook toward the aim (GrappleHook): it hurts the first enemy it meets and
## pulls a normal one to the player; an elite, a champion or the boss is only hurt. M75b (owner):
## a hook that hits a wall pulls the player to it instead (GrappleHook, "zip"). A cooldown, shown on the ring under the player and on the widget.
## M78a FISHING BOT (Auto-fire in a touching bay): the hook throws itself at the nearest enemy in
## reach every Tuning.card_hook_auto_s (the spark runs from Auto-fire to this module).
## M80 (owner picks 2026-12-04): IDENTITY THEFT (Champion in a touching bay): the hook that bites a
## champion pulls its crown off (Champion.steal: it becomes a common enemy the hook then pulls, the
## crown sits on the player's head). YEET (Crates in a touching bay): a hook that meets a crate
## throws it along the pull (Crates.yeet), back the way the hook came; it breaks on the first enemy
## it meets. Grapple has two neighbours at most, so it is in two of its three combos at once
## (FISHING BOT, IDENTITY THEFT, YEET); they never compete: the auto-throw is just a throw, and
## every hook (thrown by the key or by Auto-fire, a chain leg too) steals and throws the same way.
## The spark runs from this module to the partner.
## M117.6 (owner 2026-12-13): the hook also reels in the first thing lying on the floor it passes
## (a heart, bits, a chip, the core, a floor gun: GrappleHook "reel"). YEET changed: the hooked
## crate is reeled to the player, who holds it over the head until the next click throws it at the
## cursor (Crates.hold / throw_held; Tuning.card_yeet_damage 3 -> 5).
## M129 SPIN CYCLE (with Katana, card-wide): a hook (thrown by the key) that bites an enemy while
## the blade is in hand swings the player round it and the blade cuts all round (mod_katana.gd
## spin_cycle) instead of the pull; the spark runs from this module to the Katana.
## M129 STAMPEDE (legendary, with Trainer and Swarm, card-wide): with a monster of the team awake, the
## key sends the whole team charging down the hook's line instead of a throw (mod_trainer.gd
## stampede: they trample what is in the way); no team awake: the hook as usual. Same cooldown.
## M130 POLARITY (with Magnet, card-wide): the pickups and enemy shots near the flying hook's line ride
## it back (mod_magnet.gd: the pickups are taken at its end, the shots are gone).
## M137.2 CLICK TO HOOK (with Cursor, card-wide): a key-thrown hook (never FISHING BOT's, never a chain
## leg) flies to the pointer's point instead of along the aim (while the Cursor's pointer is a body:
## on the floor, not over the HUD, not in a turn fight), at most the hook's range. It passes over the
## enemies and the floor things on its way (a wall still stops it) and, where it ends, takes the enemy
## nearest the point within Tuning.card_clickhook_reach, else the floor thing nearest it; nothing
## there: it winds back. A precise grab.
## Ejected: the dash is back; a hook in flight finishes.
## States: PROTOTYPE hurt and pull; 1.0 the pulled enemy is also stunned Tuning.card_hook_stun_s;
## OVERCLOCKED the hook then jumps to a second enemy within Tuning.card_hook_chain.
## M77d EVOLVED (Evolve overclocked): the pulled enemy explodes as it arrives (GrappleHook calls
## arrived): a blast round it (Tuning.card_evo_hook_blast_*) that hurts enemies only (the pulled
## one too), never the player and never pushes them; the bomb's ring and a small lime sign.

var cooldown := 0.0          ## seconds until the next throw
var throws := 0
var hits := 0                ## enemies it bit (the hook writes it)
var pulls := 0               ## enemies it pulled
var chains := 0              ## overclocked: jumps
var zips := 0                ## M75b: the player pulled to a wall
var stuns := 0
var auto_throws := 0
var blasts := 0              ## M77d: pulled enemies that exploded (evolved)
var thefts := 0               ## M80 IDENTITY THEFT: crowns the hook pulled off
var yeets := 0                ## M80 YEET: crates the hook grabbed (M117.6: reeled in to be held)
var reels := 0                ## M117.6: things the hook reeled in (pickups, chips, cores, guns, crates)
var spins := 0                ## M129 SPIN CYCLE: hooks that swung the player round their catch
var stampedes := 0            ## M129 STAMPEDE: charges the key sent
var clicks := 0               ## M137.2 CLICK TO HOOK: hooks thrown at the pointer
var pressed := false         ## a test or a tool presses it; play reads the dash action
var hook: GrappleHook
var last_head := Vector2.ZERO   ## M134.1: where the last turn throw's hook went furthest (world px; the turn's look)
var _auto_left := 0.0
var _stunned := {}           ## enemy -> game seconds its stun ends


func replaces_dash() -> bool:
	return true


func owns_key() -> bool:
	return game.card.dash_owner() == self


## 0..1: how far it has cooled (1: a throw is ready).
func ready() -> float:
	return clampf(1.0 - cooldown / maxf(Tuning.card_hook_cooldown, 0.001), 0.0, 1.0)


func on_eject() -> void:
	_unstun_all()


func on_room_entered(_room: StageRoom) -> void:
	_stunned = {}
	_auto_left = Tuning.card_hook_auto_s * 0.5


func tick(delta: float) -> void:
	cooldown = maxf(0.0, cooldown - delta / game.dash_recovery() / maxf(0.05, 1.0 - game.card.boost("dash_cooldown")))   # M77c: Evolve 1.0; M89 REEL-IN
	var want := (pressed or Input.is_action_just_pressed(&"dash")) and not game.turn_fight()   # M128: STRATEGY MODE's DASH is the bar's
	if dash_eaten():
		want = false   # M145.2: the beast's leap took the press
	pressed = false
	if want and owns_key():
		throw()
	_tick_stuns()
	if game.card.has_combo(CardCombos.FISHING_BOT) and owns_key() and not game.terminal.is_open:
		_auto_left -= delta
		if _auto_left <= 0.0:
			_auto_left = Tuning.card_hook_auto_s
			var target := _nearest()
			if target != null and throw((target.global_position - game.player.global_position).normalized(), true):
				auto_throws += 1
				game.combo_fired(CardCombos.FISHING_BOT, "auto_fire")


## One throw (`dir` ZERO: the aim). False while it cools, a hook flies, or in the armory.
func throw(dir := Vector2.ZERO, auto := false) -> bool:
	if cooldown > 0.0 or is_instance_valid(hook) or not is_instance_valid(game.player) or game.terminal.is_open:
		return false
	var from := game.player.global_position + Vector2(0, -6)
	var point := click_point(from) if not auto and dir == Vector2.ZERO else Vector2.INF
	if point != Vector2.INF:
		dir = point - from   # M137.2 CLICK TO HOOK: straight at the pointer
	if dir == Vector2.ZERO:
		var input := game.player.get(&"input") as PlayerInput
		if input != null:
			dir = input.aim_dir
	if dir == Vector2.ZERO:
		return false
	if not auto and stampede(dir.normalized()):
		return true
	hook = GrappleHook.new()
	hook.name = "Hook"
	hook.game = game
	hook.module = self
	hook.dir = dir.normalized()
	hook.from = from
	if point != Vector2.INF:
		hook.target = point
		clicks += 1
		game.combo_fired(CardCombos.CLICK_TO_HOOK, "cursor")
	hook.chain_left = 1 if state >= OVERCLOCKED else 0
	hook.auto = auto
	game.world.add_child(hook)
	cooldown = Tuning.card_hook_cooldown
	throws += 1
	return true


## M134.1 STRATEGY MODE's HOOK (an action on your turn, the world held): a throw along `dir`, the
## hook then run to its end at once, tick by tick (its own _physics_process, at most 4 s of it, as a
## shot is landed): the bite, the pull (1.0's stun waits for the enemies' turn), the zip to a wall,
## the reel. False when it cannot throw (cooling, a hook out). STAMPEDE's charge and SPIN CYCLE's swing
## start here and play on the enemies' turn (they run on the module's tick).
func turn_throw(dir: Vector2) -> bool:
	if not throw(dir):
		return false
	var h := hook
	last_head = game.player.global_position
	var n := 0
	while is_instance_valid(h) and not h.is_queued_for_deletion() and n < 240:
		if h.phase == "out" or h.phase == "pull" or h.phase == "reel":
			if h.head.distance_to(game.player.global_position) > last_head.distance_to(game.player.global_position):
				last_head = h.head
		h.call(&"_physics_process", 1.0 / 60.0)
		n += 1
	return true


## M137.2 CLICK TO HOOK: the pointer's world point a key throw from `from` flies to (INF: a plain
## throw: no pair, no Cursor, the pointer off the floor or under the HUD, a turn fight, or the pointer
## on the hook's own start).
func click_point(from: Vector2) -> Vector2:
	if not game.card.has_combo(CardCombos.CLICK_TO_HOOK) or game.turn_fight():
		return Vector2.INF
	var cur := game.card.module("cursor")
	if cur == null:
		return Vector2.INF
	var p: Vector2 = cur.call(&"pointer_now")
	if not bool(cur.call(&"acts_at", p)) or p.distance_to(from) < Tuning.card_hook_stop:
		return Vector2.INF
	return p


## M129 STAMPEDE: the throw along `dir` sends the team charging instead (Trainer.stampede). False:
## not formed, no Trainer, nobody awake to charge.
func stampede(dir: Vector2) -> bool:
	if not game.card.has_combo(CardCombos.STAMPEDE):
		return false
	var trainer := game.card.module("trainer")
	if trainer == null or not bool(trainer.call(&"stampede", game.player.global_position, dir)):
		return false
	cooldown = Tuning.card_hook_cooldown
	throws += 1
	stampedes += 1
	game.combo_fired(CardCombos.STAMPEDE, id)
	return true


## M129 SPIN CYCLE: the hook bit `foe` (alive): with the pair on the card and the blade in hand,
## the Katana swings the player round it. True: no pull (the hook winds back).
func spin(foe: Node2D) -> bool:
	if not game.card.has_combo(CardCombos.SPIN_CYCLE):
		return false
	var katana := game.card.module("katana")
	if katana == null or not bool(katana.call(&"spin_cycle", foe)):
		return false
	spins += 1
	return true


## The nearest enemy within the hook's reach (null: none).
func _nearest() -> Node2D:
	var best: Node2D = null
	var best_d := Tuning.card_hook_range
	for e in game.get_tree().get_nodes_in_group(&"enemy"):
		var foe := e as Node2D
		if not EnemyCommon.targetable(foe):
			continue
		var d := foe.global_position.distance_to(game.player.global_position)
		if d < best_d:
			best_d = d
			best = foe
	return best


## M80: the hook bit `foe` (before its damage). IDENTITY THEFT: a champion's crown comes off.
func caught(foe: Node) -> void:
	if not game.card.has_combo(CardCombos.IDENTITY_THEFT):
		return
	var champ := game.card.module("champion")
	if champ != null and bool(champ.call(&"steal", foe)):
		thefts += 1
		game.combo_fired(CardCombos.IDENTITY_THEFT, id)


## M80 YEET: the hook flying along `dir` met crate `crate`. M117.6: it leaves its tile and the
## hook reels it in (the CrateThrow returned; the player holds it when it arrives: crate_arrived).
## Null (the hook treats it as a wall) when YEET is not formed or a crate is held already.
func grab_crate(crate: Node, _dir: Vector2) -> Node:
	var crates := game.card.module("crates")
	if crates == null or not game.card.has_combo(CardCombos.YEET):
		return null
	var t: Variant = crates.call(&"grab", crate)
	if not (t is Node):
		return null
	yeets += 1
	game.combo_fired(CardCombos.YEET, id)
	return t


## M117.6 YEET: the reeled crate `t` reached the player: held (Crates.hold).
func crate_arrived(t: Node) -> void:
	var crates := game.card.module("crates")
	if crates != null:
		crates.call(&"hold", t)
	elif is_instance_valid(t):
		t.queue_free()


## M77d: the hook brought `foe` to the player: evolved, it explodes (enemies only).
func arrived(foe: Node) -> void:
	if not evolved() or not is_instance_valid(foe) or not (foe is Node2D):
		return
	var at := (foe as Node2D).global_position
	blasts += 1
	Explosion.blast(at, Tuning.card_evo_hook_blast_radius, Tuning.card_evo_hook_blast_damage, Tuning.card_evo_hook_blast_knockback,
			&"blast", &"card_grapple", false)
	evo_sign(at + Vector2(0, -30))


## 1.0 and up: `foe` (just pulled) stands still Tuning.card_hook_stun_s.
func stun(foe: Node) -> void:
	stuns += 1
	foe.process_mode = Node.PROCESS_MODE_DISABLED
	_stunned[foe] = RunState.game_time + Tuning.card_hook_stun_s
	var kit := foe.get_node_or_null(^"Kit") as KitActor
	if kit != null:
		kit.set(&"stunned", true)
		kit.queue_redraw()


## The enemy `foe` is stunned now.
func stunned(foe: Node) -> bool:
	return _stunned.has(foe)


func _tick_stuns() -> void:
	for foe: Variant in _stunned.keys():   # untyped: a stunned enemy can be freed (killed) meanwhile
		if not is_instance_valid(foe):
			_stunned.erase(foe)
		elif RunState.game_time >= float(_stunned[foe]):
			_unstun(foe)


func _unstun(foe: Variant) -> void:
	_stunned.erase(foe)
	if is_instance_valid(foe):
		if foe.process_mode == Node.PROCESS_MODE_DISABLED and not foe.has_meta(&"card_transforming"):
			foe.process_mode = Node.PROCESS_MODE_INHERIT
		var kit := foe.get_node_or_null(^"Kit") as KitActor
		if kit != null:
			kit.set(&"stunned", false)


func _unstun_all() -> void:
	for foe: Variant in _stunned.keys():
		_unstun(foe)
	_stunned = {}


func widget_state() -> Dictionary:
	return {"ready": ready(), "out": is_instance_valid(hook), "asleep": not owns_key(), "caught": is_instance_valid(hook) and hook.phase in ["pull", "reel"],
		"chain": state >= OVERCLOCKED}
