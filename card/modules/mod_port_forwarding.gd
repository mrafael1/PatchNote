extends CardModule
## PORT FORWARDING (CONTROL, M135; owner go 2026-12-15, FUTURE_MODULES "Second brainstorm, 2026-12-13").
## Redirect: two linked ports on the floor; a shot that enters one leaves the other. Its module key
## (CardGame.KEYED: SPACE alone on the card) places port A at the pointer (CardGame.screen_to_world of
## the mouse, the aim's own mapping; with no mouse seen yet, at the player's feet), the next press port
## B, a third press replaces the older one (A, then B, ...). A port stands only on free floor: the
## room's floor, its whole mouth clear of walls and blocks (a circle query on the world layer), never
## under the HUD; elsewhere the press is refused (nothing placed, the widget's key red a moment).
## A shot crossing a port's mouth (Tuning.card_port_radius) while both ports stand leaves the other
## port just outside its mouth, at the same heading and speed. A shot is forwarded at most
## Tuning.card_port_hops times (two ports in line cannot loop it for ever). Shots only: the
## Projectile nodes (the guns' shots, the laser's and the rail's included, the blade's wave, the
## piggy's, the echo's); a shot a mod holds (sticky) waits; the Katana's cut, the hook and the
## beams' looks are not shots and are never forwarded.
## States (M137.1 re-split, owner 2026-12-15): PROTOTYPE: your shots; both ports go
## Tuning.card_port_life game seconds after a pair stands (each placement that leaves two standing
## restarts it). 1.0: the ports last for ever (until replaced); no damage boost.
## OVERCLOCKED: the enemies' shots are forwarded too (at their own damage), and walking into a port
## carries the player to the other (Tuning.card_port_iframes of i-frames, then
## Tuning.card_port_carry_gap before the next); standing in the port you arrived at does nothing
## until you leave it.
## EVOLVED (Evolve overclocked right above it): a shot of yours that comes out of a port is
## OVERCHARGED: x Tuning.card_port_evo_mult damage and Tuning.card_port_evo_pierce more enemies
## pierced (once a shot; PortFx tints it lime). The ports become a weapon of their own: line one up
## behind a crowd.
## Overheat: no cooldown to clear; each placement heats (mod_overheat.gd's uses) and its cooling delay
## refuses a placement (CardGame.heat_locked). STRATEGY MODE: the key does nothing in a turn fight; the
## panel's PORT action (1) places one at a click (CardStrategy.MOD_ACTIONS); shots are forwarded on
## both turns (CardStrategy.land runs each step through step_shot). The armory clears the ports (a
## test range of its own). A new room or an eject clears them. Draws no RNG; reads the tree's order only.
## M138.2 CABLE MANAGEMENT (owner 2026-12-15; plain behaviour, no pair: whenever the Grapple is on the
## card too, any state): the hook passes through the ports as a shot does: thrown into one, it comes
## out of the other and flies on (GrappleHook asks hook_through; once a throw), and pulls, reels or zips
## from there through the same two ports.

const SOURCE := &"card:port"
const HOPS := &"card_port_hops"      ## a shot's meta: times it was forwarded
const HOT := &"card_port_hot"        ## ...evolved (M137.1; 1.0's x1.25 before): it is overcharged (PortFx tints it)

var ports: Array[Vector2] = [Vector2.INF, Vector2.INF]   ## A, B (world px; INF: not placed)
var pointer := Vector2.INF   ## a test or a tool places the pointer (world px; INF: the real mouse)
var pressed := false         ## a test or a tool presses the key; play reads the module key
var life := 0.0              ## PROTOTYPE: game seconds the standing pair has left
var placed := 0              ## ports placed (Overheat counts these)
var refused := 0             ## presses that placed nothing
var forwarded := 0           ## shots forwarded (a shot forwarded twice counts twice)
var foe_forwarded := 0       ## OVERCLOCKED: enemy shots among them
var boosted := 0             ## evolved (M137.1): shots overcharged (x1.5, +1 pierce)
var carries := 0             ## OVERCLOCKED (M137.1; evolved before): times the player was carried
var hooks := 0               ## M138.2 CABLE MANAGEMENT: hooks that went through
var flashes: Array = []      ## [from port, to port, real seconds, enemy?] of recent forwards (PortFx)
var last_carry := []         ## OVERCLOCKED: [from, to, real seconds] of the last carry (PortFx)
var fx: Node2D
var _next := 0               ## the slot the next press fills (0: A, 1: B)
var _last := {}              ## shot -> its position at the last look
var _in := -1                ## OVERCLOCKED: the port the player stands in (-1: none)
var _carry_cool := 0.0
var _armory := false
var _placed_at := -100000    ## msec (the widget's flash)
var _refused_at := -100000
var _fwd_at := -100000
var _foe_at := -100000
var _carry_at := -100000
var _evo_at := -100000       ## M137.1: the last overcharged shot (the widget's evolved lamp)


func on_slot() -> void:
	clear()
	_show_fx()


func on_eject() -> void:
	clear()
	if is_instance_valid(fx):
		fx.queue_free()
	fx = null


func on_room_entered(_room: StageRoom) -> void:
	clear()
	_show_fx()


func on_state_changed() -> void:
	if state >= ONE:
		life = 0.0   # the ports stay from 1.0


## Both ports go.
func clear() -> void:
	ports = [Vector2.INF, Vector2.INF]
	_next = 0
	life = 0.0
	_last = {}
	_in = -1


## Both ports stand: shots are forwarded.
func linked() -> bool:
	return ports[0] != Vector2.INF and ports[1] != Vector2.INF


func _show_fx() -> void:
	if is_instance_valid(fx) or game == null or not is_instance_valid(game.world):
		return
	fx = PortFx.new()
	fx.name = "PortFx"
	fx.set(&"port", self)
	game.world.add_child(fx)


# --- placing -----------------------------------------------------------------------------------

## The pointer's world point now (the player's feet when no mouse was seen yet).
func pointer_now() -> Vector2:
	if pointer != Vector2.INF:
		return pointer
	if game != null and game.touch != null:
		return game.touch.reticle_world()   # Mobile Port Phase 2: a phone has no pointer: the aim's reticle
	if game == null or game.get_viewport() == null or game._mouse_ui == Vector2.INF:
		return game.player.global_position if game != null and is_instance_valid(game.player) else Vector2.INF
	return game.screen_to_world(game.get_viewport().get_mouse_position())


## A port may stand at `p`: the room's floor, its mouth clear of walls and blocks, not under the HUD.
func free_at(p: Vector2) -> bool:
	if p == Vector2.INF or game == null:
		return false
	var r := Tuning.card_port_radius + 4.0
	if not StageRoom.floor_rect().grow(-r).has_point(p) or game._on_block(p, r):
		return false
	if game.hud_at(Vector2(game.room_at) + p / CardGame.WORLD_PX):
		return false
	if not is_instance_valid(game.world):
		return true
	var q := PhysicsShapeQueryParameters2D.new()
	var c := CircleShape2D.new()
	c.radius = r
	q.shape = c
	q.transform = Transform2D(0.0, p)
	q.collision_mask = Tuning.LAYER_WORLD
	return game.world.get_world_2d().direct_space_state.intersect_shape(q, 1).is_empty()


## A port at `p` (the next slot: A, B, then the older one). False (nothing placed, a small cue) off
## free floor, in the armory, during Overheat's cooling delay or after the run ended.
func place(p: Vector2) -> bool:
	if game == null or game.terminal.is_open or game.ended != &"" or game.heat_locked() or not free_at(p):
		refused += 1
		_refused_at = Time.get_ticks_msec()
		return false
	var i := _next
	ports[i] = p.round()
	_next = 1 - i
	placed += 1
	_placed_at = Time.get_ticks_msec()
	if linked():
		life = Tuning.card_port_life
	if is_instance_valid(game.player) and game.player.global_position.distance_to(ports[i]) <= Tuning.card_port_radius:
		_in = i   # placed under the player: no carry until they leave it
	return true


# --- the tick ----------------------------------------------------------------------------------

func tick(delta: float) -> void:
	var armory: bool = game.terminal.is_open
	if armory != _armory:
		_armory = armory
		clear()   # the armory is another place: its own test range
	if _carry_cool > 0.0:
		_carry_cool = maxf(0.0, _carry_cool - delta)
	if state < ONE and linked():
		life = maxf(0.0, life - delta)
		if life <= 0.0:
			clear()
	var want := pressed or game.module_key_pressed(id)
	pressed = false
	if want:
		place(pointer_now())
	_forward_all()
	_carry()


## Every shot in the room through the ports (the enemies' from OVERCLOCKED).
func _forward_all() -> void:
	var seen := {}
	if linked():
		var groups: Array[StringName] = [&"player_projectile"]
		if state >= OVERCLOCKED:
			groups.append(&"enemy_projectile")
		for g in groups:
			for n in game.get_tree().get_nodes_in_group(g):
				var shot := n as Node2D
				if shot == null or shot.is_queued_for_deletion() or bool(shot.get(&"_dead")):
					continue
				step_shot(shot)
				seen[shot] = _last.get(shot, shot.global_position)
	_last = seen
	while flashes.size() > 8:
		flashes.pop_front()


## One shot's move since the last look through the ports: entering one, it leaves the other (at most
## Tuning.card_port_hops times). True when it was forwarded now. CardStrategy.land calls it after each
## step of a shot it runs at once.
func step_shot(shot: Node2D) -> bool:
	var now := shot.global_position
	var from: Vector2 = _last.get(shot, now)
	_last[shot] = now
	if not linked() or shot.process_mode == Node.PROCESS_MODE_DISABLED:
		return false
	var enemy := StringName(shot.get(&"faction")) != &"player"
	if enemy and state < OVERCLOCKED:
		return false
	if TurnClock.on_grid(shot):
		return false
	if shot.has_method(&"is_held") and bool(shot.call(&"is_held")):
		return false
	var hops := int(shot.get_meta(HOPS, 0))
	if hops >= Tuning.card_port_hops:
		return false
	var v: Variant = shot.get(&"velocity")
	if not (v is Vector2) or (v as Vector2) == Vector2.ZERO:
		return false
	var best := -1
	var best_t := INF
	for i in 2:
		var t := enter_t(from, now, ports[i], Tuning.card_port_radius)
		if t >= 0.0 and t < best_t:
			best_t = t
			best = i
	if best < 0:
		return false
	var out := ports[1 - best]
	var dir := (v as Vector2).normalized()
	shot.global_position = out + dir * (Tuning.card_port_radius + 1.0)
	_last[shot] = shot.global_position
	shot.set_meta(HOPS, hops + 1)
	forwarded += 1
	_fwd_at = Time.get_ticks_msec()
	if enemy:
		foe_forwarded += 1
		_foe_at = _fwd_at
	elif evolved() and not shot.has_meta(HOT):
		# M137.1 evolved: overcharged, once a shot (x1.5, one more enemy pierced).
		shot.set(&"damage", float(shot.get(&"damage")) * Tuning.card_port_evo_mult)
		if shot.get(&"pierce_left") != null:
			shot.set(&"pierce_left", int(shot.get(&"pierce_left")) + Tuning.card_port_evo_pierce)
		shot.set_meta(HOT, true)
		boosted += 1
		_evo_at = _fwd_at
		evo_sign(out)
	flashes.append([ports[best], out, RunState.real_time(), enemy])
	return true


## How far (0..1) along the move from `a` to `b` it first comes within `r` of `c` (-1: never).
static func enter_t(a: Vector2, b: Vector2, c: Vector2, r: float) -> float:
	if c == Vector2.INF:
		return -1.0
	if a.distance_to(c) <= r:
		return 0.0
	var d := b - a
	var len2 := d.length_squared()
	if len2 < 0.0001:
		return -1.0
	# |a + d t - c| = r, the first root in 0..1.
	var f := a - c
	var bq := 2.0 * f.dot(d)
	var cq := f.length_squared() - r * r
	var disc := bq * bq - 4.0 * len2 * cq
	if disc < 0.0:
		return -1.0
	var t := (-bq - sqrt(disc)) / (2.0 * len2)
	return t if t >= 0.0 and t <= 1.0 else -1.0


## M138.2 CABLE MANAGEMENT: the Grapple's hook moving from `a` to `b` along `dir`: {} when it enters no
## port (or they are not both standing), else {"t": how far along, "in": where it enters, "out": where
## it leaves the other port (just outside its mouth, the same way), "from": the port it entered, "to":
## the one it leaves (their indexes)}.
func hook_through(a: Vector2, b: Vector2, dir: Vector2) -> Dictionary:
	if not linked() or dir == Vector2.ZERO:
		return {}
	var best := -1
	var best_t := INF
	for i in 2:
		var t := enter_t(a, b, ports[i], Tuning.card_port_radius)
		if t >= 0.0 and t < best_t:
			best_t = t
			best = i
	if best < 0:
		return {}
	return {"t": best_t, "in": a.lerp(b, best_t), "out": ports[1 - best] + dir.normalized() * (Tuning.card_port_radius + 1.0),
		"from": best, "to": 1 - best}


## M138.2: the hook went through from port `from` to port `to` (PortFx's flash, the widget's lamp).
func hook_passed(from: int, to: int) -> void:
	hooks += 1
	_fwd_at = Time.get_ticks_msec()
	flashes.append([ports[from], ports[to], RunState.real_time(), false])


## M138.2: the hook's zip carried the player out of port `i`: standing in it does nothing until they leave.
func carried_out(i: int) -> void:
	_in = i
	_carry_cool = maxf(_carry_cool, Tuning.card_port_carry_gap)


## OVERCLOCKED (M137.1; evolved before): walking into a port carries the player to the other.
func _carry() -> void:
	if state < OVERCLOCKED or not linked() or not is_instance_valid(game.player):
		_in = -1
		return
	var me := game.player.global_position
	var inside := -1
	for i in 2:
		if me.distance_to(ports[i]) <= Tuning.card_port_radius:
			inside = i
			break
	if inside < 0:
		_in = -1
		return
	if inside == _in:
		return   # still in the port they stand in: leave it first
	var to := ports[1 - inside]
	if _carry_cool > 0.0 or game.turn_fight() or not _fits(to):
		_in = inside   # stepped in while it cools (or the other is blocked): leave and walk in again
		return
	game.player.global_position = to
	var h := Component.find(game.player, Health) as Health
	if h != null:
		h.grant_invulnerability(Tuning.card_port_iframes)
	_in = 1 - inside
	_carry_cool = Tuning.card_port_carry_gap
	carries += 1
	_carry_at = Time.get_ticks_msec()
	last_carry = [me, to, RunState.real_time()]


## The player's body fits on `at` now (no wall, no enemy body).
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


func widget_state() -> Dictionary:
	var now := Time.get_ticks_msec()
	return {"level": state, "a": ports[0] != Vector2.INF, "b": ports[1] != Vector2.INF, "next": _next,
		"life": clampf(life / maxf(0.01, Tuning.card_port_life), 0.0, 1.0) if state < ONE else 1.0,
		"secs": roundi(Tuning.card_port_life), "evo": evolved(), "fwd": now - _fwd_at < 300,
		"foe": now - _foe_at < 500, "carry": now - _carry_at < 500, "hot": now - _evo_at < 500,
		"flash": now - _placed_at < 300,
		"no": now - _refused_at < 400}
