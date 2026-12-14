extends CardModule
## MAGNET (LOOT, M130; owner picks 2026-12-14, FUTURE_MODULES "New modules"). Every pickup the room
## drops (bits, hearts, the keys, link chips: every Pickup) flies to the player from across the room
## at Tuning.card_magnet_speed: the module carries it (its own pull waits, as on the hook's reel) and
## it is taken by the normal pickup path when it arrives. A pickup behind a wall waits until the line
## is clear (evolved: through walls). A heart waits while the player's hearts are full (it would be
## wasted). Pickups already inside their own pull (Pickup.pull_radius) still come by themselves; one
## the magnet took from farther is "pulled from across the room" (`far`: what COLD STORAGE and the
## overclocked orbit count).
## States: PROTOTYPE the pull; 1.0 also bends enemy shots: a shot within Tuning.card_magnet_bend_reach
## coming at the player turns away by up to card_magnet_bend_rate radians a second (full at the
## player, nothing at the reach's edge): a nudge, never immunity; OVERCLOCKED a bit pulled from
## across the room circles the player (card_magnet_orbit_s at card_magnet_orbit_r) before it is
## taken, hitting each enemy it passes (card_magnet_orbit_damage, once an enemy a bit).
## EVOLVED (Evolve overclocked right above it): the pull reaches through walls, and the guns lying in
## the room (an elite's, the boss's: CardGame.floor_guns) slide to the player's feet.
## Ejected: what it carries drops where it is (each pickup's own pull wakes), the orbit lets go (the
## bits are taken: they were the player's), the bent shots fly on. What it gave stays.
## Pairs (card-wide, CardCombos):
##   POLARITY (Grapple)       the hook drags every pickup and every enemy shot within
##                            Tuning.card_polarity_reach of its line back with it; at its end the
##                            pickups are taken and the shots are gone.
##   COLD STORAGE (Bank)      a bit pulled from across the room also banks card_cold_bank bits.
##   LIGHTNING ROD (Parry)    from 1.0 the bend pulls the shots IN (toward the player, into the
##                            parry's arc); a parry sends back every shot bent in still flying.
##   SCRAPYARD (Crates)       a broken crate's loot flies at once (walls and full hearts aside) and
##                            the crate flies with it in card_scrap_pieces pieces that hit the
##                            enemies on their way (card_scrap_damage, once an enemy a piece).
## Draws no RNG; reads the tree's order only.

const SOURCE := &"card:magnet"

var pulled := 0              ## pickups it carried in
var far_bits := 0            ## bits it pulled from across the room
var bent := 0                ## enemy shots it bent (1.0 on; LIGHTNING ROD: in)
var orbited := 0             ## bits that circled (overclocked)
var orbit_hits := 0          ## enemies the circling bits hit
var guns_dragged := 0        ## evolved: floor guns it brought to the feet
var polar := 0               ## POLARITY: pickups and shots the hook dragged
var polar_shots := 0         ## ...of them shots
var cold := 0                ## COLD STORAGE: bits banked double
var rod_returns := 0         ## LIGHTNING ROD: shots a parry sent back
var scraps := 0              ## SCRAPYARD: crates that flew in pieces
var scrap_hits := 0          ## ...the enemies their pieces hit
## Carried pickups: Pickup -> {far, mode ("fly" / "orbit"), t, ang, hit {enemy: true}}.
var _carry := {}
## POLARITY: node -> [the share of the hook's line it rides at, its offset off the line, a shot].
var _drag := {}
var _hook: Node              ## the hook POLARITY rides
var _rod := {}               ## LIGHTNING ROD: enemy shots bent in (shot -> true)
var _scrap_spots: Array = [] ## SCRAPYARD: [where a crate broke, game seconds the rush ends]
var pieces: Array = []       ## SCRAPYARD: {at, i, hit {enemy: true}} (MagnetFx draws them)
var sparks: Array = []       ## where a shot was bent this tick (MagnetFx draws them)
var fx: Node2D
var _pull_until := -1.0      ## real seconds the widget shows the pull until
var _bend_until := -1.0      ## ...and the bend


func on_slot() -> void:
	_show_fx()


func on_eject() -> void:
	_let_go(true)
	_end_drag()
	_rod = {}
	pieces = []
	_scrap_spots = []
	if is_instance_valid(fx):
		fx.queue_free()
	fx = null


func on_room_entered(_room: StageRoom) -> void:
	_let_go(false)
	_drag = {}
	_hook = null
	_rod = {}
	pieces = []
	_scrap_spots = []
	_show_fx()


func _show_fx() -> void:
	if is_instance_valid(fx) or not is_instance_valid(game.world):
		return
	fx = MagnetFx.new()
	fx.name = "MagnetFx"
	fx.set(&"magnet", self)
	game.world.add_child(fx)


## What it carries is let go: a flying pickup drops where it is (its own pull wakes), a circling bit
## is taken (`take_orbit`: an eject; a room left: it stays where it was).
func _let_go(take_orbit: bool) -> void:
	for p: Variant in _carry.keys():
		if not _ok(p):
			continue
		var node := p as Pickup
		node.process_mode = Node.PROCESS_MODE_INHERIT
		if take_orbit and String((_carry[p] as Dictionary)["mode"]) == "orbit" and is_instance_valid(game.player):
			node.global_position = game.player.global_position
			node.take()
	_carry = {}


func _ok(n: Variant) -> bool:
	return n is Node and is_instance_valid(n) and not (n as Node).is_queued_for_deletion() and (n as Node).is_inside_tree()


func carrying() -> int:
	return _carry.size()


func orbiting() -> int:
	var n := 0
	for p: Variant in _carry.keys():
		if _ok(p) and String((_carry[p] as Dictionary)["mode"]) == "orbit":
			n += 1
	return n


## True while pickup `p` is the magnet's (tests).
func carries(p: Node) -> bool:
	return _carry.has(p)


func tick(delta: float) -> void:
	sparks = []
	if not is_instance_valid(game.player) or game.terminal.is_open:
		return
	_polarity(delta)
	_pull(delta)
	if state >= ONE:
		_bend(delta)
	_scrap_tick(delta)
	if evolved():
		_drag_guns(delta)
	if is_instance_valid(fx):
		fx.queue_redraw()


# --- the pull ----------------------------------------------------------------------------------

func _pull(delta: float) -> void:
	var me: Vector2 = game.player.global_position
	var full := _hearts_full()
	var now := RunState.game_time
	_scrap_spots = _scrap_spots.filter(func(s: Array) -> bool: return now < float(s[1]))
	for n in game.get_tree().get_nodes_in_group(&"pickup"):
		var p := n as Pickup
		if p == null or _carry.has(p) or _drag.has(p) or not _ok(p) or not p.visible or p.untouchable:
			continue
		if p.process_mode == Node.PROCESS_MODE_DISABLED:
			continue   # another's (the hook's reel), or kept for a room
		var d := p.global_position.distance_to(me)
		if d <= Tuning.pickup_take_radius:
			continue
		var rush := _in_scrap(p.global_position)
		if p.pickup_kind == &"heal" and full and not rush:
			continue
		if not evolved() and not rush and _blocked(p.global_position, me):
			continue
		_carry[p] = {"far": d > p.pull_radius(), "mode": "fly", "t": 0.0, "ang": 0.0, "hit": {}}
		p.process_mode = Node.PROCESS_MODE_DISABLED   # its own pull and age wait
	for p: Variant in _carry.keys():
		if not _ok(p):
			_carry.erase(p)
			continue
		_carry_step(p as Pickup, _carry[p], delta, me)


func _carry_step(p: Pickup, c: Dictionary, delta: float, me: Vector2) -> void:
	if String(c["mode"]) == "orbit":
		_orbit_step(p, c, delta, me)
		return
	if not evolved() and not _in_scrap(p.global_position) and _blocked(p.global_position, me):
		_carry.erase(p)   # a wall came between: it waits on the floor
		p.process_mode = Node.PROCESS_MODE_INHERIT
		return
	p.global_position = p.global_position.move_toward(me, Tuning.card_magnet_speed * delta)
	_pull_until = RunState.real_time() + 0.25
	if p.global_position.distance_to(me) > Tuning.pickup_take_radius:
		return
	var bit := p.pickup_kind == &"gem" and p.weapon_id == CardGame.BIT
	if bit and bool(c["far"]) and state >= OVERCLOCKED and orbiting() < Tuning.card_magnet_orbit_max:
		c["mode"] = "orbit"
		c["t"] = 0.0
		c["ang"] = (p.global_position - me).angle() if p.global_position != me else 0.0
		orbited += 1
		_orbit_step(p, c, 0.0, me)
		return
	_deliver(p, bool(c["far"]))


## A carried pickup arrives: taken by the normal path (COLD STORAGE banks a far bit double).
func _deliver(p: Pickup, far: bool) -> void:
	_carry.erase(p)
	if not _ok(p):
		return
	pulled += 1
	var bit := p.pickup_kind == &"gem" and p.weapon_id == CardGame.BIT
	if bit and far:
		far_bits += 1
		_cold_store()
	p.process_mode = Node.PROCESS_MODE_INHERIT
	if is_instance_valid(game.player):
		p.global_position = game.player.global_position
	p.take()


func _cold_store() -> void:
	if not game.card.has_combo(CardCombos.COLD_STORAGE):
		return
	var bank := game.card.module("bank")
	if bank == null or Tuning.card_cold_bank <= 0:
		return
	bank.call(&"deposit", Tuning.card_cold_bank)
	cold += 1
	game.combo_fired(CardCombos.COLD_STORAGE, id)


## Overclocked: the bit circles the player, hitting what it passes, then it is taken.
func _orbit_step(p: Pickup, c: Dictionary, delta: float, me: Vector2) -> void:
	c["t"] = float(c["t"]) + delta
	c["ang"] = float(c["ang"]) + Tuning.card_magnet_orbit_spin * delta
	var a := float(c["ang"])
	p.global_position = me + Vector2(cos(a), sin(a) * 0.8) * Tuning.card_magnet_orbit_r
	var hit: Dictionary = c["hit"]
	for e in game.get_tree().get_nodes_in_group(&"enemy"):
		var foe := e as Node2D
		if foe == null or hit.has(foe) or not EnemyCommon.targetable(foe) or foe.has_meta(&"card_ally"):
			continue
		if foe.global_position.distance_to(p.global_position) <= Tuning.card_magnet_orbit_hit:
			hit[foe] = true
			var h := Component.find(foe, Health) as Health
			if h != null and not h.dead:
				h.take(DamageInfo.make(Tuning.card_magnet_orbit_damage, &"projectile", &"player", p.global_position, SOURCE))
				orbit_hits += 1
	if float(c["t"]) >= Tuning.card_magnet_orbit_s:
		_deliver(p, true)


func _hearts_full() -> bool:
	var h := Component.find(game.player, Health) as Health
	return h != null and h.hp() >= h.max_hp() - 0.001


func _blocked(from: Vector2, to: Vector2) -> bool:
	var space := game.player.get_world_2d().direct_space_state
	return not space.intersect_ray(PhysicsRayQueryParameters2D.create(from, to, Tuning.LAYER_WORLD)).is_empty()


# --- 1.0: the bend -----------------------------------------------------------------------------

## The enemy shots near the player, coming at it, turn away (LIGHTNING ROD: turn in).
func _bend(delta: float) -> void:
	var me: Vector2 = game.player.global_position
	var rod := game.card.has_combo(CardCombos.LIGHTNING_ROD)
	var reach := Tuning.card_magnet_bend_reach
	for n in game.get_tree().get_nodes_in_group(&"enemy_projectile"):
		var shot := n as Node2D
		if shot == null or not _ok(shot) or _drag.has(shot) or shot.process_mode == Node.PROCESS_MODE_DISABLED:
			continue
		var vel: Variant = shot.get(&"velocity")
		if not vel is Vector2 or (vel as Vector2) == Vector2.ZERO:
			continue
		var v: Vector2 = vel
		var to := me - shot.global_position
		var d := to.length()
		if d > reach or d < 1.0 or v.dot(to) <= 0.0:
			continue   # out of reach, or flying away
		var side := signf(v.cross(to))   # > 0: the player is on its left (clockwise turn takes it there)
		if side == 0.0:
			side = 1.0
		var amount := Tuning.card_magnet_bend_rate * delta * (1.0 - d / reach)
		if rod:
			amount = minf(amount, absf(v.angle_to(to)))   # in, never past the player
			v = v.rotated(amount * side)
			_rod[shot] = true
		else:
			v = v.rotated(-amount * side)
		shot.set(&"velocity", v)
		shot.rotation = v.angle()
		if not shot.has_meta(&"card_bent"):
			shot.set_meta(&"card_bent", true)
			bent += 1
		sparks.append(shot.global_position)
		_bend_until = RunState.real_time() + 0.3


## LIGHTNING ROD: the shots bent in that still fly (Parry sends them back; tests).
func rod_shots() -> Array[Node2D]:
	var out: Array[Node2D] = []
	for s: Variant in _rod.keys():
		if _ok(s):
			out.append(s as Node2D)
		else:
			_rod.erase(s)
	return out


## LIGHTNING ROD: a parry landed: Parry `parry` sends back every shot bent in. Returns how many.
func rod_return(parry: CardModule) -> int:
	if state < ONE or not game.card.has_combo(CardCombos.LIGHTNING_ROD) or parry == null:
		return 0
	var n := 0
	for s in rod_shots():
		parry.call(&"send_back", s)
		_rod.erase(s)
		n += 1
	if n > 0:
		rod_returns += n
		game.combo_fired(CardCombos.LIGHTNING_ROD, id)
	return n


# --- POLARITY ----------------------------------------------------------------------------------

func _polarity(_delta: float) -> void:
	var g := game.card.module("grapple")
	var h: Variant = g.get(&"hook") if g != null and game.card.has_combo(CardCombos.POLARITY) else null
	if not is_instance_valid(h) or (h as Node).is_queued_for_deletion():
		_end_drag()
		return
	var hook := h as Node2D
	if hook != _hook:
		_end_drag()
		_hook = hook
	var a: Vector2 = game.player.global_position + Vector2(0, -6)
	var b: Vector2 = hook.get(&"head")
	var span := b - a
	var len2 := span.length_squared()
	if len2 < 1.0:
		return
	var nrm := span.normalized().orthogonal()
	var reach := Tuning.card_polarity_reach
	if String(hook.get(&"phase")) == "out":
		# What lies near the line now rides it.
		var cands: Array[Node] = []
		cands.append_array(game.get_tree().get_nodes_in_group(&"pickup"))
		cands.append_array(game.get_tree().get_nodes_in_group(&"enemy_projectile"))
		for n in cands:
			var node := n as Node2D
			if node == null or _drag.has(node) or not _ok(node) or not node.visible:
				continue
			var shot := node.is_in_group(&"enemy_projectile")
			if node.process_mode == Node.PROCESS_MODE_DISABLED and not (node is Pickup and _carry.has(node)):
				continue
			if node is Pickup and (node as Pickup).untouchable:
				continue
			var q := Geometry2D.get_closest_point_to_segment(node.global_position, a, b)
			if q.distance_to(node.global_position) > reach:
				continue
			if node is Pickup and _carry.has(node):
				_carry.erase(node)
			var u := clampf((node.global_position - a).dot(span) / len2, 0.0, 1.0)
			_drag[node] = [u, (node.global_position - q).dot(nrm), shot]
			node.process_mode = Node.PROCESS_MODE_DISABLED
			polar += 1
			if shot:
				polar_shots += 1
			game.combo_fired(CardCombos.POLARITY, id)
	for n: Variant in _drag.keys():
		if not _ok(n):
			_drag.erase(n)
			continue
		var row: Array = _drag[n]
		(n as Node2D).global_position = a + span * float(row[0]) + nrm * float(row[1]) * 0.5


## The hook is gone (or the pair broke): the pickups it dragged are taken, the shots are gone.
func _end_drag() -> void:
	for n: Variant in _drag.keys():
		if not _ok(n):
			continue
		var node := n as Node2D
		node.process_mode = Node.PROCESS_MODE_INHERIT
		if bool((_drag[n] as Array)[2]):
			node.call(&"despawn")
		elif node is Pickup and is_instance_valid(game.player):
			pulled += 1
			node.global_position = game.player.global_position
			(node as Pickup).take()
	_drag = {}
	_hook = null


# --- SCRAPYARD ---------------------------------------------------------------------------------

## SCRAPYARD: a crate broke at `at` (mod_crates.gd): its pieces fly to the player, its loot with
## them (for a moment the pull there ignores walls and full hearts).
func scrap(at: Vector2) -> void:
	if not game.card.has_combo(CardCombos.SCRAPYARD):
		return
	scraps += 1
	_scrap_spots.append([at, RunState.game_time + 1.0])
	var n := maxi(0, Tuning.card_scrap_pieces)
	for i in n:
		var a := TAU * i / maxf(1.0, n) + PI / 4.0
		pieces.append({"at": at + Vector2(cos(a), sin(a)) * 10.0, "i": i, "hit": {}})
	game.combo_fired(CardCombos.SCRAPYARD, id)


func _in_scrap(at: Vector2) -> bool:
	for s: Array in _scrap_spots:
		if Vector2(s[0]).distance_to(at) <= Tuning.TILE * 1.5:
			return true
	return false


func _scrap_tick(delta: float) -> void:
	if pieces.is_empty():
		return
	var me: Vector2 = game.player.global_position
	var left: Array = []
	for pc: Dictionary in pieces:
		var at: Vector2 = Vector2(pc["at"]).move_toward(me, Tuning.card_scrap_speed * delta)
		pc["at"] = at
		var hit: Dictionary = pc["hit"]
		for e in game.get_tree().get_nodes_in_group(&"enemy"):
			var foe := e as Node2D
			if foe == null or hit.has(foe) or not EnemyCommon.targetable(foe) or foe.has_meta(&"card_ally"):
				continue
			if foe.global_position.distance_to(at) <= Tuning.card_scrap_hit:
				hit[foe] = true
				var h := Component.find(foe, Health) as Health
				if h != null and not h.dead:
					h.take(DamageInfo.make(Tuning.card_scrap_damage, &"projectile", &"player", at, SOURCE))
					scrap_hits += 1
		if at.distance_to(me) > Tuning.pickup_take_radius:
			left.append(pc)
	pieces = left


# --- evolved: the floor guns -------------------------------------------------------------------

func _drag_guns(delta: float) -> void:
	if game.floor_guns == null:
		return
	var me: Vector2 = game.player.global_position
	var here := game.here()
	var now := Time.get_ticks_msec()
	for d: Dictionary in game.floor_guns.guns:
		if int(d["room"]) != here or now < int(d.get("lock", 0)) or int(d["room"]) == CardGame.TERMINAL_ROOM:
			continue
		var off := Tuning.card_hook_drop_at
		var spot := Vector2(d["spot"])
		if spot.x < me.x:
			off.x = -off.x
		var to := (me + off).round()
		if spot.distance_to(to) < 1.0:
			continue
		var was := Vector2(game.room_at) + (spot / CardGame.WORLD_PX).round()
		var nxt := spot.move_toward(to, Tuning.card_magnet_speed * delta)
		d["spot"] = nxt
		for v in game.floor_guns._views:
			if is_instance_valid(v) and not v.taken and v.gun == String(d["gun"]) and v.position.is_equal_approx(was):
				v.position = Vector2(game.room_at) + (nxt / CardGame.WORLD_PX).round()
		if nxt.distance_to(to) < 1.0:
			guns_dragged += 1
			evo_sign(nxt + Vector2(0, -30))


func widget_state() -> Dictionary:
	var now := RunState.real_time()
	return {"level": state, "n": far_bits, "pull": now < _pull_until, "bend": now < _bend_until,
		"orbit": orbiting(), "rod": game.card.has_combo(CardCombos.LIGHTNING_ROD)}
