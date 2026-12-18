extends CardModule
## CURSOR (CONTROL, M134; owner go 2026-12-15, FUTURE_MODULES "Second brainstorm, 2026-12-13"). The
## mouse pointer is a body in the room: a small circle (Tuning.card_cursor_radius) at the pointer's
## world point (CardGame.screen_to_world, the aim's own mapping). It acts only on the room's floor
## (StageRoom.floor_rect), never over the HUD (CardGame.hud_at: the tower, the passives bar), never
## in the armory. M134.1 (a BONUS in STRATEGY MODE): on the enemies' turn (time runs) it pokes and
## drags as in real time; while your turn (or the squad's) holds the world it lets go of what it holds
## (M134: nothing on either side's turn).
## PROTOTYPE: it POKES what it touches: Tuning.card_cursor_damage to each enemy body under the circle,
## once every Tuning.card_cursor_gap game seconds an enemy (allies and untargetable ones never).
## 1.0: a poke also stuns Tuning.card_cursor_stun_s (the Parry's way: the enemy stops, stars over it;
## never a boss); and the DRAG: hold its module key (CardGame.KEYED: SPACE alone on the card) or the
## middle mouse button over a pickup (bits, hearts, keys, link chips: any Pickup) or a standing
## crate (the Crates module's), it follows the pointer while held and stays where it is let go. A
## pickup only moves over free floor (off the blocks); a crate moves as a body (it stops on walls,
## blocks and bodies). The right button stays the dash, the left the gun.
## OVERCLOCKED: the drag also lifts a common enemy (the Trainer's capture rule without its HP test:
## never an elite, a boss, a carrier, an ally, a thread or a copy): it does nothing while held (its
## process stops, stars over it) but stays a body that shots hit; it moves as a body; after
## Tuning.card_cursor_hold_s it wriggles free. Dropped onto another enemy (middles within
## card_cursor_thud_reach) both take card_cursor_thud. A dropped enemy cannot be lifted again for
## card_cursor_regrab. The enemy in hand is not poked (nor for card_cursor_gap after its drop).
## EVOLVED (Evolve overclocked right above it): BOX-SELECT. A drag press on nothing draws a box from
## there; let go, every enemy inside takes card_cursor_box_damage and is stunned card_cursor_box_stun_s
## (never a boss); then the box waits card_cursor_box_gap game seconds. A box smaller than
## card_cursor_box_min both ways is a click (nothing spent).
## M137.2 COPY PASTE (with Crates, card-wide): a crate dragged and let go at least
## Tuning.card_paste_min from where it was picked up leaves a copy there, once a room (Crates.paste).
## M138.1: with the pair the drag works from PROTOTYPE, for crates only (crates_early). And CURSOR at
## 1.0 or up moves the tower's chips in a fight too (CardGame.can_swap_units: the M78a drag-swap).
## M137.2 CLICK TO HOOK (with Grapple): the hook flies to the pointer (mod_grapple.gd click_point).
## Overheat ignores it (no key cooldown; the box's wait is the evolution's own). CursorFx shows the
## pointer's body (a ring), the pokes, the drag and the box. Ejected or a new room: it lets go of
## everything, the stunned wake. Draws no RNG; reads the tree's order only.

const SOURCE := &"card:cursor"

var pointer := Vector2.INF   ## a test or a tool places the pointer (world px; INF: the real mouse)
var held := false            ## a test or a tool holds the drag (play reads the key and the middle button)
var at := Vector2.INF        ## the pointer's body this tick (world px; INF: off the floor, none)
var pokes := 0               ## pokes landed
var stuns := 0               ## enemies stunned (a poke at 1.0, the box)
var drags := 0               ## pickups and crates dragged
var lifts := 0               ## OVERCLOCKED: enemies lifted
var thuds := 0               ## ...dropped onto another enemy
var boxes := 0               ## evolved: boxes let go
var box_hits := 0            ## ...enemies they hit
var grabbed: Node2D          ## what the drag holds (null: nothing)
var grab_kind := ""          ## "item", "crate", "foe" ("" nothing)
var box_from := Vector2.INF  ## evolved: where the box being drawn started (INF: none)
var box_cool := 0.0          ## evolved: game seconds before a new box
var sparks: Array = []       ## [where, real seconds] of recent pokes (CursorFx draws them)
var last_box := Rect2()      ## evolved: the last box let go (CursorFx)
var last_box_t := -100.0     ## ...real seconds then
var fx: Node2D
var _poked := {}             ## enemy -> game seconds of its last poke
var _stunned := {}           ## enemy -> game seconds its stun ends
var _dropped := {}           ## enemy -> game seconds it may be lifted again
var _hold_t := 0.0           ## game seconds the lifted enemy has been held
var _off := Vector2.ZERO     ## the held thing's offset from the pointer
var _grab_from := Vector2.INF   ## M137.2 COPY PASTE: where the dragged crate was picked up (world px)
var pastes := 0              ## M137.2 COPY PASTE: crates copied
var _was_down := false
var _last_at := Vector2.INF  ## the last floor point the pointer had (a box let go off the floor)
var _poke_until := -1.0      ## real seconds the widget shows the poke until
var _stun_until := -1.0      ## ...the stun


func on_slot() -> void:
	_show_fx()


func on_eject() -> void:
	let_go()
	_unstun_all()
	box_from = Vector2.INF
	if is_instance_valid(fx):
		fx.queue_free()
	fx = null


func on_room_entered(_room: StageRoom) -> void:
	let_go()
	_unstun_all()
	_poked = {}
	_dropped = {}
	box_from = Vector2.INF
	_show_fx()


func on_evolved(on: bool) -> void:
	if not on:
		box_from = Vector2.INF


func _show_fx() -> void:
	if is_instance_valid(fx) or game == null or not is_instance_valid(game.world):
		return
	fx = CursorFx.new()
	fx.name = "CursorFx"
	fx.set(&"cursor", self)
	game.world.add_child(fx)


# --- the pointer -------------------------------------------------------------------------------

## The pointer's world point now (INF: none: no mouse seen yet).
func pointer_now() -> Vector2:
	if pointer != Vector2.INF:
		return pointer
	if game != null and game.touch != null:
		return game.touch.reticle_world()   # Mobile Port Phase 2: a phone has no pointer: the aim's reticle
	if game == null or game._mouse_ui == Vector2.INF or game.get_viewport() == null:
		return Vector2.INF
	return game.screen_to_world(game.get_viewport().get_mouse_position())


## True when the pointer at world point `p` is a body: on the room's floor, not under the HUD.
func acts_at(p: Vector2) -> bool:
	if p == Vector2.INF or game == null:
		return false
	if game.hud_at(Vector2(game.room_at) + p / CardGame.WORLD_PX):
		return false
	return StageRoom.floor_rect().has_point(p)


## Free floor for a pickup at `p`: the floor, off the blocks.
func free_floor(p: Vector2) -> bool:
	return StageRoom.floor_rect().grow(-8.0).has_point(p) and not game._on_block(p, 8.0)


## M138.1: COPY PASTE lets a PROTOTYPE Cursor drag crates (CURSOR's drag is 1.0's otherwise).
func crates_early() -> bool:
	return state < ONE and game != null and game.card != null and game.card.has_combo(CardCombos.COPY_PASTE)


## The drag is held: the module key, the middle mouse button (or `held`).
func drag_down() -> bool:
	if held:
		return true
	if pointer != Vector2.INF:
		return false   # a placed pointer (a test, a tool) reads `held` only
	var act := game.module_action(id)
	return (act != &"" and InputMap.has_action(act) and Input.is_action_pressed(act)) \
			or Input.is_mouse_button_pressed(MOUSE_BUTTON_MIDDLE)


# --- the tick ----------------------------------------------------------------------------------

func tick(delta: float) -> void:
	_tick_stuns()
	if box_cool > 0.0:
		box_cool = maxf(0.0, box_cool - delta)
	if not is_instance_valid(game.player) or game.terminal.is_open or game.ended != &"" \
			or (game.strategy != null and game.strategy.holding()):   # M134.1: the enemies' turn is real time
		at = Vector2.INF
		let_go()
		box_from = Vector2.INF
		_was_down = false
		return
	var p := pointer_now()
	at = p if acts_at(p) else Vector2.INF
	if at != Vector2.INF:
		_last_at = at
		_poke()
	var down := drag_down()
	if down and not _was_down:
		_press()
	elif not down and _was_down:
		_release()
	_was_down = down
	if grab_kind != "":
		_drag_step(delta)


# --- the poke ----------------------------------------------------------------------------------

## The enemy bodies under the pointer's circle (the tree's order).
func under() -> Array[Node2D]:
	var out: Array[Node2D] = []
	if at == Vector2.INF:
		return out
	var q := PhysicsShapeQueryParameters2D.new()
	var c := CircleShape2D.new()
	c.radius = Tuning.card_cursor_radius
	q.shape = c
	q.transform = Transform2D(0.0, at)
	q.collision_mask = Tuning.LAYER_ENEMY_BODY
	var hits := {}
	for h: Dictionary in game.world.get_world_2d().direct_space_state.intersect_shape(q, 32):
		hits[h["collider"]] = true
	for e in game.get_tree().get_nodes_in_group(&"enemy"):
		if hits.has(e) and e is Node2D and EnemyCommon.targetable(e) and not e.has_meta(&"card_ally"):
			out.append(e as Node2D)
	return out


func _poke() -> void:
	var now := RunState.game_time
	for foe in under():
		if foe == grabbed or now < float(_poked.get(foe, -100.0)) + Tuning.card_cursor_gap - 0.0001:
			continue   # (the enemy in hand is held, not poked)
		var h := Component.find(foe, Health) as Health
		if h == null or h.dead:
			continue
		_poked[foe] = now
		h.take(DamageInfo.make(Tuning.card_cursor_damage, &"blast", &"player", at, SOURCE))
		pokes += 1
		sparks.append([at, RunState.real_time()])
		_poke_until = RunState.real_time() + 0.25
		if state >= ONE and is_instance_valid(foe) and not foe.is_queued_for_deletion():
			_stun(foe, Tuning.card_cursor_stun_s)
	while sparks.size() > 8:
		sparks.pop_front()


## Seconds since enemy `foe` was last poked (INF: never).
func poked_ago(foe: Node) -> float:
	return RunState.game_time - float(_poked[foe]) if _poked.has(foe) else INF


# --- the stun (the Parry's way: the enemy stops, stars over it) --------------------------------

func stunned(foe: Node) -> bool:
	return _stunned.has(foe)


func _stun(foe: Node, secs: float) -> void:
	if foe.get(&"card_boss") == true:
		return
	if foe.process_mode == Node.PROCESS_MODE_DISABLED and not _stunned.has(foe):
		return   # stopped by something else already
	foe.process_mode = Node.PROCESS_MODE_DISABLED
	_stunned[foe] = maxf(float(_stunned.get(foe, 0.0)), RunState.game_time + secs)
	stuns += 1
	_stun_until = RunState.real_time() + 0.4
	var kit := foe.get_node_or_null(^"Kit") as KitActor
	if kit != null:
		kit.set(&"stunned", true)
		kit.queue_redraw()


func _tick_stuns() -> void:
	for foe: Variant in _stunned.keys():   # untyped: an enemy can be freed (killed) meanwhile
		if not is_instance_valid(foe):
			_stunned.erase(foe)
		elif RunState.game_time >= float(_stunned[foe]):
			_unstun(foe)


func _unstun(foe: Variant) -> void:
	_stunned.erase(foe)
	if is_instance_valid(foe) and foe != grabbed:
		var n := foe as Node
		if n.process_mode == Node.PROCESS_MODE_DISABLED and not n.has_meta(&"card_transforming"):
			n.process_mode = Node.PROCESS_MODE_INHERIT
		var kit := n.get_node_or_null(^"Kit") as KitActor
		if kit != null:
			kit.set(&"stunned", false)


func _unstun_all() -> void:
	for foe: Variant in _stunned.keys():
		_unstun(foe)
	_stunned = {}


# --- the drag ----------------------------------------------------------------------------------

## OVERCLOCKED: `foe` may be lifted (the Trainer's capture rule without its HP test).
func liftable(foe: Node) -> bool:
	if not (foe is Node2D) or not foe.is_in_group(&"enemy") or not EnemyCommon.targetable(foe):
		return false
	if foe.get(&"card_plain") == true or foe.get(&"card_boss") == true or foe.get(&"card_elite") == true:
		return false
	if foe.has_meta(CardGame.CARRY_META) or foe.has_meta(&"card_ally") or foe.has_meta(&"card_transforming"):
		return false
	if RunState.game_time < float(_dropped.get(foe, -100.0)):
		return false
	if foe.process_mode == Node.PROCESS_MODE_DISABLED and not _stunned.has(foe):
		return false   # stopped by something else (a parry's stun, the hook's reel)
	var h := Component.find(foe, Health) as Health
	return h != null and not h.dead


func _ok(n: Variant) -> bool:
	return n is Node and is_instance_valid(n) and not (n as Node).is_queued_for_deletion() and (n as Node).is_inside_tree()


## The thing the drag would take at the pointer now ([node, kind]; [] none): the nearest within
## Tuning.card_cursor_grab (a crate when the pointer is on it), an enemy only OVERCLOCKED.
## M138.1 (owner 2026-12-15): with COPY PASTE on the card the drag works from PROTOTYPE, for crates only
## (pickups and enemies keep their states).
func grab_target() -> Array:
	if at == Vector2.INF or (state < ONE and not crates_early()):
		return []
	var best: Array = []
	var best_d := Tuning.card_cursor_grab
	for n in game.get_tree().get_nodes_in_group(&"pickup"):
		if state < ONE:
			break   # M138.1: PROTOTYPE drags crates only (COPY PASTE)
		var p := n as Pickup
		if p == null or not _ok(p) or not p.visible or p.untouchable or p.process_mode == Node.PROCESS_MODE_DISABLED:
			continue
		var d := p.global_position.distance_to(at)
		if d <= best_d:
			best_d = d
			best = [p, "item"]
	var crates := game.card.module("crates")
	if crates != null:
		for c: CardCrate in crates.call(&"standing"):
			var r := c.rect()
			var d := 0.0 if r.has_point(at) else at.distance_to(at.clamp(r.position, r.end))
			if d <= best_d:
				best_d = d
				best = [c, "crate"]
	if state >= OVERCLOCKED:
		for e in game.get_tree().get_nodes_in_group(&"enemy"):
			if not liftable(e):
				continue
			var d := (e as Node2D).global_position.distance_to(at)
			if d <= best_d:
				best_d = d
				best = [e, "foe"]
	return best


func _press() -> void:
	if at == Vector2.INF:
		return
	var t := grab_target()
	if not t.is_empty():
		_take(t[0] as Node2D, String(t[1]))
		return
	if evolved() and box_cool <= 0.0:
		box_from = at


func _take(n: Node2D, kind: String) -> void:
	grabbed = n
	grab_kind = kind
	_off = n.global_position - at if kind != "item" else Vector2.ZERO
	_grab_from = n.global_position
	_hold_t = 0.0
	match kind:
		"item":
			n.process_mode = Node.PROCESS_MODE_DISABLED   # its own pull and age wait (the Magnet's way)
			drags += 1
		"crate":
			drags += 1
		"foe":
			if _stunned.has(n):
				_stunned.erase(n)
			n.set_meta(&"card_cursor_mode", n.get(&"disable_mode"))
			if n is CollisionObject2D:
				(n as CollisionObject2D).disable_mode = CollisionObject2D.DISABLE_MODE_KEEP_ACTIVE   # still a body shots hit
			n.process_mode = Node.PROCESS_MODE_DISABLED   # no walk, no attack while held
			var kit := n.get_node_or_null(^"Kit") as KitActor
			if kit != null:
				kit.set(&"stunned", true)
				kit.process_mode = Node.PROCESS_MODE_PAUSABLE   # its looks run on (a hit's flash fades) while the body waits
				kit.queue_redraw()
			lifts += 1


func _release() -> void:
	if box_from != Vector2.INF:
		_box(box_from, at if at != Vector2.INF else _last_at)
		box_from = Vector2.INF
	var crate: CardCrate = grabbed as CardCrate if grab_kind == "crate" else null
	let_go()
	if crate != null:
		_paste(crate)   # M137.2 COPY PASTE: only a real let go (not a room change, an eject, a turn)


## What the drag holds stays where it is (a lifted enemy wakes; dropped onto another, a thud).
func let_go() -> void:
	var n := grabbed
	var kind := grab_kind
	grabbed = null
	grab_kind = ""
	if not _ok(n):
		return
	match kind:
		"item":
			n.process_mode = Node.PROCESS_MODE_INHERIT
		"foe":
			if n.has_meta(&"card_cursor_mode"):
				n.set(&"disable_mode", int(n.get_meta(&"card_cursor_mode")))
				n.remove_meta(&"card_cursor_mode")
			if not n.has_meta(&"card_transforming"):
				n.process_mode = Node.PROCESS_MODE_INHERIT
			var kit := n.get_node_or_null(^"Kit") as KitActor
			if kit != null:
				kit.set(&"stunned", false)
				kit.process_mode = Node.PROCESS_MODE_INHERIT
			_dropped[n] = RunState.game_time + Tuning.card_cursor_regrab
			_poked[n] = RunState.game_time   # the pointer lies on it: no poke for a second after the drop
			_thud(n)


func _drag_step(delta: float) -> void:
	if not _ok(grabbed):
		grabbed = null
		grab_kind = ""
		return
	if grab_kind == "foe":
		var h := Component.find(grabbed, Health) as Health
		_hold_t += delta
		if h == null or h.dead or _hold_t >= Tuning.card_cursor_hold_s:
			let_go()   # it wriggles free
			return
	if at == Vector2.INF:
		return   # the pointer is off the floor: it waits where it is
	var to := at + _off
	match grab_kind:
		"item":
			if free_floor(to):
				grabbed.global_position = to
		"crate":
			var crate := grabbed as CardCrate
			var was := crate.collision_mask
			crate.collision_mask = Tuning.LAYER_WORLD | Tuning.LAYER_PLAYER_BODY | Tuning.LAYER_ENEMY_BODY
			crate.move_and_collide(to - crate.position)
			crate.collision_mask = was
			crate.position = crate.position.round()
		"foe":
			if grabbed is PhysicsBody2D:
				(grabbed as PhysicsBody2D).move_and_collide(to - grabbed.global_position)
			elif free_floor(to):
				grabbed.global_position = to


## M137.2 COPY PASTE: the dragged crate `c` was let go: with the pair on the card, its copy stands
## where it was picked up (Crates.paste: once a room, far enough, the spot free).
func _paste(c: CardCrate) -> void:
	var from := _grab_from
	_grab_from = Vector2.INF
	if c == null or from == Vector2.INF or not game.card.has_combo(CardCombos.COPY_PASTE):
		return
	var crates := game.card.module("crates")
	if crates != null and bool(crates.call(&"paste", c, from)):
		pastes += 1
		game.combo_fired(CardCombos.COPY_PASTE, id)


## OVERCLOCKED: the dropped enemy landed on another: both take card_cursor_thud.
func _thud(foe: Node2D) -> void:
	var hit: Array[Node2D] = []
	for e in game.get_tree().get_nodes_in_group(&"enemy"):
		if e == foe or not (e is Node2D) or not EnemyCommon.targetable(e) or e.has_meta(&"card_ally"):
			continue
		if (e as Node2D).global_position.distance_to(foe.global_position) <= Tuning.card_cursor_thud_reach:
			hit.append(e as Node2D)
	if hit.is_empty():
		return
	hit.push_front(foe)
	for e in hit:
		var h := Component.find(e, Health) as Health
		if h != null and not h.dead:
			h.take(DamageInfo.make(Tuning.card_cursor_thud, &"blast", &"player", foe.global_position, SOURCE))
	thuds += 1
	if is_instance_valid(game.world) and not SaveGame.reduce_flashing():
		KitFx.ring(game.world, foe.global_position + Vector2(0, 10), 10, "cyan")


# --- evolved: the box --------------------------------------------------------------------------

## The box from `a` to `b` (world px), as a rect.
static func box_rect(a: Vector2, b: Vector2) -> Rect2:
	return Rect2(a.min(b), (b - a).abs())


func _box(a: Vector2, b: Vector2) -> void:
	if a == Vector2.INF or b == Vector2.INF:
		return
	var r := box_rect(a, b)
	if r.size.x < Tuning.card_cursor_box_min and r.size.y < Tuning.card_cursor_box_min:
		return   # a click, not a box
	boxes += 1
	box_cool = Tuning.card_cursor_box_gap
	last_box = r
	last_box_t = RunState.real_time()
	for e in game.get_tree().get_nodes_in_group(&"enemy"):
		var foe := e as Node2D
		if foe == null or not EnemyCommon.targetable(foe) or foe.has_meta(&"card_ally") or not r.has_point(foe.global_position):
			continue
		var h := Component.find(foe, Health) as Health
		if h != null and not h.dead:
			h.take(DamageInfo.make(Tuning.card_cursor_box_damage, &"blast", &"player", foe.global_position, SOURCE))
			box_hits += 1
		if is_instance_valid(foe) and not foe.is_queued_for_deletion():
			_stun(foe, Tuning.card_cursor_box_stun_s)
	evo_sign(r.get_center())


func widget_state() -> Dictionary:
	var now := RunState.real_time()
	return {"level": state, "on": at != Vector2.INF, "poke": now < _poke_until, "stun": now < _stun_until,
		"grab": grab_kind, "held": _was_down, "evo": evolved(), "box": box_from != Vector2.INF,
		"box_ready": clampf(1.0 - box_cool / maxf(0.01, Tuning.card_cursor_box_gap), 0.0, 1.0)}
