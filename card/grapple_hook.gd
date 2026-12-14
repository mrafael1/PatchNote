class_name GrappleHook
extends Node2D
## M75: the Grapple module's hook in the world. It flies from the player along `dir` at
## Tuning.card_hook_speed up to Tuning.card_hook_range. M75b (owner): a hook that hits a wall pulls
## the PLAYER to that point (Tuning.card_hook_zip_speed), stopping Tuning.card_hook_wall_stop short
## of it; the body moves by move_and_collide, so it never ends inside a wall or a body.
## The first enemy its line crosses (the drawn body, like a shot) takes Tuning.card_hook_damage;
## a normal enemy is then pulled to the player (it is inactive while it flies; 1.0: stunned
## after), an elite, a champion or the boss is only hurt. Overclocked: from the enemy it caught
## the hook jumps once to the nearest other enemy within Tuning.card_hook_chain. Enemies never
## pull the player (only a wall does). Drawn as a chain of links and a lime claw; nothing stops the game.
## M80: the module hears what the hook bites first: `caught` (an enemy, before its damage:
## IDENTITY THEFT steals a champion's crown, which makes it a common enemy the hook then pulls) and
## `grab_crate` (a Crates crate in its way: YEET throws it along the pull; the hook winds back, no zip).
## M117.6 (owner: "grapple should be able to grab things"): the hook also catches the first thing
## lying on the floor its line passes within Tuning.card_hook_item_reach of (an enemy met first
## still wins): a pickup (a heart, bits, a key: the Pickup node, taken by the normal pickup path
## when it arrives), a module chip (CardGame.dropped), the boss's core or a floor gun (their data
## spot moves beside the player's feet, Tuning.card_hook_drop_at, for E; the core lands on the
## player and is taken as if walked onto). It reels it in Tuning.card_hook_reel_s ("reel"; the item's own view rides the hook).
## Something still locked (a fresh drop, the tutorial's held chips) or already at the player's
## feet is passed over. YEET: the crate is reeled the same way and the player HOLDS it (Crates.hold).
## M137.2 CLICK TO HOOK: a hook with a `target` (the pointer's point) flies to it over what lies on the
## way (a wall still stops it); at its end it takes the enemy nearest the point within
## Tuning.card_clickhook_reach, else the floor thing nearest it, else winds back.
## M138.1 (owner 2026-12-15: "the hook's visual must also go to the destination"): the M137.2 hook
## stopped at its range (8 tiles) but still took what lay at a farther pointer, so the drawn claw and
## chain ended short of what it caught. Now a targeted hook flies all the way to the pointer (it is on
## the room's floor: at most the room's width), and what it takes is found round its head (draw_head).
## M138.2 CABLE MANAGEMENT (Port forwarding on the card, any state; no pair): flying into a standing port
## the hook comes out of the other one (PortForwarding.hook_through; once a throw: `via`) and flies on
## the same way, its range counted on. What it bites beyond comes back the same way (a pull, a reel and
## the hook winding back run out-port then in-port: _along), and a zip pulls the player into the port
## it went in by, out of the other (carried_out), then on to the wall. The chain is drawn in two: from
## the player to the port it entered, and from the port it left to the claw. A targeted hook (CLICK TO
## HOOK) flies on as a plain one from there.

const LINK := 4.0            ## art px between two links of the chain
const BACK_S := 0.12         ## an empty hook winds back this fast

var game: CardGame
var module: CardModule
var dir := Vector2.RIGHT
var from := Vector2.ZERO     ## where this leg starts (world px; the player, or the first enemy)
var head := Vector2.ZERO
var phase := "out"           ## "out", "pull", "zip" (M75b: the player to a wall), "back"
var caught: Node2D           ## the enemy on the hook
var chain_left := 0          ## more legs it may jump (overclocked)
var travelled := 0.0
var age := 0.0
var _pull_from := Vector2.ZERO
var _pull_to := Vector2.ZERO
var _froze: Array[Node] = []
var _back_from := Vector2.ZERO
var _second := false         ## this leg starts at the first enemy (overclocked's jump)
var _zip_to := Vector2.ZERO  ## M75b: where the player is pulled (world px)
var zipped := false          ## the player was pulled to a wall
var auto := false            ## thrown by Auto-fire: a wall only stops it (no pull the player did not ask for)
var reel_kind := ""          ## M117.6: what it reels: "pickup", "chip", "core", "gun", "crate" ("": nothing)
var reeled: Variant = null   ## ...the Pickup / CrateThrow node, or the chip's / core's / gun's Dictionary
var _reel_from := Vector2.ZERO
var _reel_room := 0          ## the room (CardGame.here) it was caught in
var _reel_view: Node2D       ## a chip's / core's / gun's view on the frame (it rides the hook)
var _reel_done := false
var target := Vector2.INF    ## M137.2 CLICK TO HOOK: the point it flies to (INF: a plain throw)
## M138.2 CABLE MANAGEMENT: {} or the pass through the ports: "in" (where it entered), "out" (where it
## left), "from" / "to" (the two ports' indexes), "a" / "b" (the two ports' middles).
var via := {}
var _past := false           ## ...what it brings back has come out on the player's side


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	process_mode = Node.PROCESS_MODE_PAUSABLE
	z_index = 3
	head = from


func _anchor() -> Vector2:
	return game.player.global_position + Vector2(0, -6) if is_instance_valid(game.player) else from


func _physics_process(delta: float) -> void:
	age += delta
	match phase:
		"out":
			_fly(delta)
		"pull":
			_pull(delta)
		"zip":
			_zip(delta)
		"reel":
			_reel_step()
		_:
			var u := clampf(age / BACK_S, 0.0, 1.0)
			head = _along(_back_from, _anchor(), u)
			if u >= 1.0:
				_end()
				return
	queue_redraw()


## How far this leg flies: the range, or (CLICK TO HOOK) the pointer's point (M138.1: however far:
## the pointer is on the floor).
func reach() -> float:
	if target == Vector2.INF:
		return Tuning.card_hook_range
	return from.distance_to(target)


## M138.1: where the claw is drawn now (world px): the head (the chain runs from the anchor to it).
func draw_head() -> Vector2:
	return head


func _fly(delta: float) -> void:
	var step := Tuning.card_hook_speed * delta
	var a := head
	var b := head + dir * minf(step, reach() - travelled)
	var hop := _port_pass(a, b)   # M138.2 CABLE MANAGEMENT: up to the port's mouth this tick
	if not hop.is_empty():
		b = Vector2(hop["in"])
	travelled += a.distance_to(b)
	var best: Node2D = null
	var best_t := 2.0
	var precise := target != Vector2.INF
	for e in get_tree().get_nodes_in_group(&"enemy"):
		if precise:
			break   # M137.2: it flies over what is on its way
		var foe := e as Node2D
		var kit := e.get_node_or_null(^"Kit") as KitActor
		if kit == null or foe == caught or not EnemyCommon.targetable(foe):
			continue
		var box := kit.body_rect().grow(Tuning.card_shot_grace)
		box.position += foe.global_position
		var t := CardGame._segment_enters(a, b, box)
		if t >= 0.0 and t < best_t:
			best_t = t
			best = foe
	# M117.6: the first thing on the floor along the line (an enemy met first or at once wins).
	var item := _first_item(a, b) if not precise else []
	var item_first := not item.is_empty() and float(item[0]) < best_t
	var first_t := float(item[0]) if item_first else best_t
	var space := get_world_2d().direct_space_state
	var wall_to := b if first_t > 1.0 else a.lerp(b, first_t)
	var hit := space.intersect_ray(PhysicsRayQueryParameters2D.create(a, wall_to, Tuning.LAYER_WORLD))
	if not hit.is_empty():
		head = hit["position"]
		var body: Variant = hit.get("collider")
		if body is CardCrate and module != null and module.has_method(&"grab_crate"):
			var held: Variant = module.call(&"grab_crate", body, dir)
			if held is Node2D:
				_reel(["crate", held, (held as Node2D).global_position])   # M117.6 YEET: reeled in, then held
				return
		if not _second and not auto and is_instance_valid(game.player):
			_start_zip()
		else:
			_go_back()
		return
	if item_first:
		head = a.lerp(b, first_t)
		_reel(item.slice(1))
		return
	if best != null:
		head = a.lerp(b, best_t)
		_catch(best)
		return
	head = b
	if not hop.is_empty():
		_through(hop)
		return
	if travelled >= reach() - 0.5:
		if precise:
			_at_point()
			return
		_go_back()


## M138.2 CABLE MANAGEMENT: the port pass of the move a -> b ({} none: no Port forwarding, the ports not
## both standing, or this throw went through once already).
func _port_pass(a: Vector2, b: Vector2) -> Dictionary:
	if not via.is_empty() or game == null or game.card == null:
		return {}
	var port := game.card.module("port_forwarding")
	if port == null:
		return {}
	return port.call(&"hook_through", a, b, dir)


## M138.2: the hook entered a port: it leaves the other and flies on (a targeted one as a plain hook).
func _through(hop: Dictionary) -> void:
	var port := game.card.module("port_forwarding")
	var ports: Array = port.get(&"ports")
	via = {"in": hop["in"], "out": hop["out"], "from": int(hop["from"]), "to": int(hop["to"]),
		"a": ports[int(hop["from"])], "b": ports[int(hop["to"])]}
	head = Vector2(hop["out"])
	_past = false
	if target != Vector2.INF:
		target = Vector2.INF
	port.call(&"hook_passed", int(hop["from"]), int(hop["to"]))


## M138.2: a point `u` (0..1) of the way from `p` (beyond the ports when the hook went through) to `q`
## (the player's side): through the port it left, then out of the one it entered. A straight lerp with
## no pass.
func _along(p: Vector2, q: Vector2, u: float) -> Vector2:
	if via.is_empty():
		return p.lerp(q, u)
	var b := Vector2(via["b"])
	var a := Vector2(via["a"])
	var l1 := p.distance_to(b)
	var l2 := a.distance_to(q)
	var d := u * (l1 + l2)
	_past = d > l1 and l1 + l2 >= 0.001
	if not _past:
		return p.lerp(b, d / maxf(l1, 0.001))
	return a.lerp(q, (d - l1) / maxf(l2, 0.001))


## M138.2: true while the head is beyond the ports (the chain is drawn in two).
func beyond() -> bool:
	return not via.is_empty() and not _past


## M137.2 CLICK TO HOOK: the hook reached its point: the enemy nearest it within
## Tuning.card_clickhook_reach is caught, else the floor thing nearest it is reeled, else it winds back.
func _at_point() -> void:
	var r := Tuning.card_clickhook_reach
	var best: Node2D = null
	var best_d := r
	for e in get_tree().get_nodes_in_group(&"enemy"):
		var foe := e as Node2D
		if foe == null or foe == caught or not EnemyCommon.targetable(foe) or foe.has_meta(&"card_ally"):
			continue
		var d := foe.global_position.distance_to(head)   # M138.1: round the claw (it stands on the point)
		if d <= best_d:
			best_d = d
			best = foe
	target = Vector2.INF   # a chain leg after it flies as a plain one
	if best != null:
		_catch(best)
		return
	var item: Array = []
	best_d = r
	for s: Array in _spots():
		var d := Vector2(s[2]).distance_to(head)
		if d <= best_d:
			best_d = d
			item = s
	if not item.is_empty():
		_reel(item)
		return
	_go_back()


## M117.6: the first thing lying on the floor along a -> b: [t, kind, the node or the Dictionary,
## where it lies (world px)], or [] for none. In the tree's order then the lists' (no ids, no draw).
func _first_item(a: Vector2, b: Vector2) -> Array:
	var r := Tuning.card_hook_item_reach
	var best: Array = []
	var best_t := 2.0
	for s: Array in _spots():
		var at := Vector2(s[2])
		# M117.6b (owner: "grab hitbox for module should be increased a bit"): chips, cores and guns are
		# caught from farther than hearts and bits.
		var rr := r if s[0] == "pickup" else Tuning.card_hook_chip_reach
		var t := CardGame._segment_enters(a, b, Rect2(at - Vector2(rr, rr), Vector2(rr, rr) * 2.0))
		if t >= 0.0 and t < best_t:
			best_t = t
			best = [t, s[0], s[1], at]
	return best


## The things lying on the floor the hook may reel: [kind, the node or the Dictionary, where it lies],
## in the tree's order then the lists' (none already at the player's feet, none still locked).
func _spots() -> Array:
	if game == null or not is_instance_valid(game.player):
		return []
	var me := game.player.global_position
	var now := Time.get_ticks_msec()
	var here := game.here()
	var spots: Array = []
	for n in get_tree().get_nodes_in_group(&"pickup"):
		var p := n as Pickup
		if p != null and p.visible and not p.is_queued_for_deletion() and p.process_mode != Node.PROCESS_MODE_DISABLED:
			spots.append(["pickup", p, p.global_position])
	for d in game.drops_in(here):
		if now >= int(d["lock"]):
			spots.append(["chip", d, Vector2(d["spot"])])
	if not game.core.is_empty() and int(game.core["room"]) == here and now >= int(game.core["lock"]) \
			and not (is_instance_valid(game.core_view) and game.core_view.flying()):
		spots.append(["core", game.core, Vector2(game.core["spot"])])
	if game.floor_guns != null:
		for d in game.floor_guns.guns:
			if int(d["room"]) == here and now >= int(d.get("lock", 0)):
				spots.append(["gun", d, Vector2(d["spot"])])
	return spots.filter(func(s: Array) -> bool: return Vector2(s[2]).distance_to(me) > Tuning.card_hook_stop)   # not already at the player's feet


## M117.6: the hook caught `item` ([kind, the node or the Dictionary, where it lies]): it reels it in.
func _reel(item: Array) -> void:
	phase = "reel"
	age = 0.0
	reel_kind = String(item[0])
	reeled = item[1]
	_reel_from = Vector2(item[2])
	_reel_room = game.here()
	_reel_done = false
	_reel_view = null
	match reel_kind:
		"pickup":
			(reeled as Node).process_mode = Node.PROCESS_MODE_DISABLED   # its own pull and age wait
		"chip":
			for v in game._drop_views:
				if is_instance_valid(v) and v.id == String((reeled as Dictionary)["id"]):
					_reel_view = v
		"core":
			_reel_view = game.core_view if is_instance_valid(game.core_view) else null
		"gun":
			var spot := Vector2(game.room_at) + (_reel_from / CardGame.WORLD_PX).round()
			for v in game.floor_guns._views:
				if is_instance_valid(v) and not v.taken and v.gun == String((reeled as Dictionary)["gun"]) and v.position.is_equal_approx(spot):
					_reel_view = v
	if _reel_view != null:
		_reel_view.set(&"from", Vector2.ZERO)   # no pop arc while it rides the hook
	if module != null:
		module.set(&"reels", int(module.get(&"reels")) + 1)


func _reel_step() -> void:
	var u := clampf(age / maxf(Tuning.card_hook_reel_s, 0.01), 0.0, 1.0)
	var e := 1.0 - (1.0 - u) * (1.0 - u)
	if game.here() != _reel_room or ((reel_kind == "pickup" or reel_kind == "crate") and not _reeled_ok()):
		_unreel()
		_go_back()
		return
	var at := _along(_reel_from, _anchor(), e)
	head = at
	if reel_kind == "pickup" or reel_kind == "crate":
		(reeled as Node2D).global_position = at
	elif is_instance_valid(_reel_view):
		_reel_view.position = Vector2(game.room_at) + (at / CardGame.WORLD_PX).round()
	if u >= 1.0:
		_deliver()
		_go_back()


func _reeled_ok() -> bool:
	return reeled is Node and is_instance_valid(reeled) and not (reeled as Node).is_queued_for_deletion()


## The reeled thing arrived: a pickup is taken (the normal path), a crate is held (YEET), a chip,
## the core or a gun lies at the player's feet.
func _deliver() -> void:
	_reel_done = true
	via = {}   # it is at the player: the way back is short
	var feet := _reel_from
	if is_instance_valid(game.player):
		var off := Tuning.card_hook_drop_at
		if _reel_from.x < game.player.global_position.x:
			off.x = -off.x   # beside the player, on the side it came from (its view never covers the body)
		feet = (game.player.global_position + off).round()
	match reel_kind:
		"pickup":
			if _reeled_ok():
				var p := reeled as Pickup
				p.process_mode = Node.PROCESS_MODE_INHERIT
				p.global_position = game.player.global_position if is_instance_valid(game.player) else p.global_position
				p.take()
		"crate":
			if _reeled_ok() and module != null and module.has_method(&"crate_arrived"):
				module.call(&"crate_arrived", reeled)
		"chip", "gun":
			var list: Array = game.dropped if reel_kind == "chip" else game.floor_guns.guns
			for d: Dictionary in list:
				if is_same(d, reeled):
					d["spot"] = feet
			_place_view(feet)
		"core":
			if is_same(game.core, reeled):
				var on := game.player.global_position.round() if is_instance_valid(game.player) else feet
				game.core["spot"] = on   # walked onto at once (core_near)
				_place_view(on)


func _place_view(spot: Vector2) -> void:
	if is_instance_valid(_reel_view):
		_reel_view.position = Vector2(game.room_at) + (spot / CardGame.WORLD_PX).round()


## The reel stopped before it arrived (the room changed, the hook went): the thing is left where
## it lay (a pickup wakes; a crate is still handed over: it left its tile).
func _unreel() -> void:
	if reel_kind == "" or _reel_done or not is_instance_valid(game) or game.is_queued_for_deletion():
		return
	_reel_done = true
	match reel_kind:
		"pickup":
			if _reeled_ok():
				(reeled as Node).process_mode = Node.PROCESS_MODE_INHERIT
				(reeled as Node2D).global_position = _reel_from
		"crate":
			if _reeled_ok() and module != null and module.has_method(&"crate_arrived"):
				module.call(&"crate_arrived", reeled)
		_:
			if game != null and game.here() == _reel_room:
				_place_view(_reel_from)


## M75b: the hook bit a wall: the player is pulled along the chain to just short of it.
func _start_zip() -> void:
	var body := game.player as CharacterBody2D
	var to := head - dir * Tuning.card_hook_wall_stop
	var span := to - (Vector2(via["out"]) if not via.is_empty() else body.global_position)
	if span.dot(dir) <= 1.0:
		_go_back()   # already that close to the wall
		return
	phase = "zip"
	age = 0.0
	_zip_to = to
	zipped = true
	if module != null:
		module.set(&"zips", int(module.get(&"zips")) + 1)


func _zip(delta: float) -> void:
	var body := game.player as CharacterBody2D
	if body == null or not is_instance_valid(body) or age >= Tuning.card_hook_zip_s:
		_go_back()
		return
	var step := Tuning.card_hook_zip_speed * delta
	if not via.is_empty():
		_zip_in(body, step)
		return
	var left := _zip_to - body.global_position
	if left.length() <= step or left.dot(dir) <= 0.0:
		body.move_and_collide(left.project(dir) if left.dot(dir) > 0.0 else Vector2.ZERO)
		_go_back()
		return
	if body.move_and_collide(dir * step) != null:
		_go_back()   # a wall corner or a body in the way: it stops against it, never in it


## M138.2 CABLE MANAGEMENT: the zip's first part: the player is pulled into the port the hook went in
## by and out of the other (the port's OVERCLOCKED walk-in carry may do it first); then on to the wall.
func _zip_in(body: CharacterBody2D, step: float) -> void:
	var a := Vector2(via["a"])
	var b := Vector2(via["b"])
	var port := game.card.module("port_forwarding")
	if body.global_position.distance_to(b) <= Tuning.card_port_radius:
		via = {}   # already carried out (Port forwarding overclocked)
		return
	if port == null or not bool(port.call(&"linked")):
		_go_back()   # the ports went: the zip stops where it is
		return
	var left := a - body.global_position
	if left.length() <= Tuning.card_port_radius:
		var out := Vector2(via["out"]) + Vector2(0, 6)
		if not bool(port.call(&"_fits", out)):
			_go_back()
			return
		body.global_position = out
		port.call(&"carried_out", int(via["to"]))
		via = {}
		return
	if body.move_and_collide(left.normalized() * minf(step, left.length())) != null:
		_go_back()


func _go_back() -> void:
	phase = "back"
	age = 0.0
	_back_from = head


## The hook bites `foe`: damage, then a pull (a normal enemy) or back (the others).
func _catch(foe: Node2D) -> void:
	caught = foe
	if module != null and module.has_method(&"caught"):
		module.call(&"caught", foe)   # M80 IDENTITY THEFT: a champion's crown comes off first
	var h := Component.find(foe, Health) as Health
	if h != null:
		h.take(DamageInfo.make(Tuning.card_hook_damage, &"projectile", &"player", head, &"card_grapple"))
	if module != null:
		module.set(&"hits", int(module.get(&"hits")) + 1)
	if not is_instance_valid(foe) or foe.is_queued_for_deletion() or (h != null and h.dead):
		_next_leg(foe)
		return
	if not auto and module != null and module.has_method(&"spin") and bool(module.call(&"spin", foe)):
		_go_back()   # M129 SPIN CYCLE: the player swings round it (any enemy: the player moves, not it)
		return
	if not pullable(foe):
		_next_leg(foe)
		return
	var to := _anchor()
	var away := (foe.global_position - to) if via.is_empty() else (Vector2(via["a"]) - to)   # M138.2: it comes out of the port it went in by
	var stop := to + (away.normalized() if away.length() > 1.0 else Vector2.RIGHT) * Tuning.card_hook_stop
	var space := get_world_2d().direct_space_state
	if via.is_empty() and not space.intersect_ray(PhysicsRayQueryParameters2D.create(foe.global_position, stop, Tuning.LAYER_WORLD)).is_empty():
		_next_leg(foe)   # a wall between it and the player: it is only hurt
		return
	phase = "pull"
	age = 0.0
	_second = false
	_pull_from = foe.global_position
	_pull_to = stop
	if foe.process_mode != Node.PROCESS_MODE_DISABLED:
		foe.process_mode = Node.PROCESS_MODE_DISABLED
		_froze.append(foe)
	if module != null:
		module.set(&"pulls", int(module.get(&"pulls")) + 1)


## A normal enemy is pulled; an elite, a champion or the boss is not.
static func pullable(foe: Node) -> bool:
	return not (foe.get(&"card_elite") == true or foe.get(&"card_boss") == true or foe.has_meta(&"card_champion"))


func _pull(_delta: float) -> void:
	var u := clampf(age / maxf(Tuning.card_hook_pull_s, 0.01), 0.0, 1.0)
	var e := 1.0 - (1.0 - u) * (1.0 - u)
	if not is_instance_valid(caught) or caught.is_queued_for_deletion():
		_go_back()
		return
	caught.global_position = _along(_pull_from, _pull_to, e)
	head = caught.global_position + Vector2(0, -6)
	if u >= 1.0:
		via = {}   # M138.2: it came through: the rest is plain
		var arrived := caught
		_release(arrived)
		if module != null and module.has_method(&"arrived"):
			module.call(&"arrived", arrived)   # M77d: Grapple evolved, it explodes
		_next_leg(arrived)


## Lets `foe` go (1.0 and up: stunned for Tuning.card_hook_stun_s first, by the module).
func _release(foe: Node) -> void:
	if foe in _froze:
		_froze.erase(foe)
		if module != null and module.state >= CardModule.ONE and module.has_method(&"stun"):
			module.call(&"stun", foe)
		elif foe.process_mode == Node.PROCESS_MODE_DISABLED:
			foe.process_mode = Node.PROCESS_MODE_INHERIT


## Overclocked: from `foe` to the nearest other enemy within Tuning.card_hook_chain.
func _next_leg(foe: Node2D) -> void:
	if chain_left <= 0 or not is_instance_valid(foe):
		_go_back()
		return
	chain_left -= 1
	via = {}   # M138.2: a new leg from the enemy
	var best: Node2D = null
	var best_d := Tuning.card_hook_chain
	for e in get_tree().get_nodes_in_group(&"enemy"):
		var other := e as Node2D
		if other == foe or not EnemyCommon.targetable(other):
			continue
		var d := other.global_position.distance_to(foe.global_position)
		if d < best_d:
			best_d = d
			best = other
	if best == null:
		_go_back()
		return
	if module != null:
		module.set(&"chains", int(module.get(&"chains")) + 1)
	from = foe.global_position + Vector2(0, -6)
	head = from
	dir = (best.global_position - foe.global_position).normalized()
	travelled = 0.0
	phase = "out"
	age = 0.0
	_second = true
	caught = foe


## The chain's links from `a` to `b`.
func _links(a: Vector2, b: Vector2) -> void:
	var px := CardGame.WORLD_PX
	var link := KitArt.tex_of("hook_link", func() -> KitBuf: return KitMods2.hook_link())
	var n := int(a.distance_to(b) / (LINK * px))
	for i in n:
		var p := a.lerp(b, (i + 0.5) / maxf(1.0, float(n)))
		draw_texture_rect(link, Rect2((p / px).round() * px - Vector2(1, 1) * px, Vector2(3, 3) * px), false)


func _end() -> void:
	for f in _froze:
		if is_instance_valid(f) and f.process_mode == Node.PROCESS_MODE_DISABLED:
			f.process_mode = Node.PROCESS_MODE_INHERIT
	_froze = []
	queue_free()


func _exit_tree() -> void:
	_unreel()
	for f in _froze:
		if is_instance_valid(f) and f.process_mode == Node.PROCESS_MODE_DISABLED:
			f.process_mode = Node.PROCESS_MODE_INHERIT
	_froze = []


func _draw() -> void:
	var a := from if phase == "out" and _second else _anchor()
	if phase == "zip":
		a = _anchor()
	var b := draw_head()
	var px := CardGame.WORLD_PX
	if beyond():
		# M138.2 CABLE MANAGEMENT: the player to the port it went in by; the port it left to the claw.
		_links(a, Vector2(via["a"]))
		a = Vector2(via["b"])
	_links(a, b)
	var d := (b - a).normalized() if b != a else dir
	var q := posmod(roundi(d.angle() / (PI / 2.0)), 4)
	var claw := KitArt.tex_of("hook_claw|%d" % q, func() -> KitBuf: return KitMods2.hook_claw(q))
	var cs := claw.get_size() * px
	draw_texture_rect(claw, Rect2((b / px).round() * px - (cs / 2.0 / px).round() * px, cs), false)
