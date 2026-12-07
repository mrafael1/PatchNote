class_name CardTerminal
extends Node2D
## M71c (PLAN 0.16.6): the diagnostic terminal between two stages. M74, the minimum: two weapon
## offers (two different weapons the hand does not hold, rank 1, Tuning.card_term_weapon_price
## each; a full hand asks which slot it replaces), a heart (Tuning.card_term_heal_price, while
## one is missing), the module in the socket (a prototype, Tuning.card_term_module_price), the
## two module upgrades, DEPLOY. No weapon rank is sold: Level-up is the only source.
##
## M74b (owner 2026-12-03, the v14 armory): the terminal is a ROOM the player walks in, with no
## pause. This node lives in the world (under the player), scaled to art px: its origin is the
## room's top-left. A wall of machines along the top (KitTerm.wall); the free floor under it;
## the upgrade machine standing on the floor's right. The tower stays live, chips on this floor
## are taken with E as anywhere, and the gun fires at a target dummy (M84: free rounds, nothing counts).
## - Buying: walk up to a thing on the wall and press E (or click it while in reach). A price
##   too high flashes the bits count red. No number keys.
## - The module drops out of the hatch under the socket onto the floor, a plain floor chip (a
##   prototype); it is not slotted.
## - RANDOM (the machine's dice, Tuning.card_term_up_random_price): one draw on RunState.pick_rng
##   among the slotted modules below overclocked; that chip is pulled from its bay into the socket.
## - CHOOSE: the mouse drags a slotted chip from its bay into the socket (drag_start / drag_drop;
##   an overclocked one is refused and goes back); then CONFIRM (a click, or E by the machine)
##   pays Tuning.card_term_up_pick_price. Right click, Esc or walking away gives it back, unpaid.
## - Either way the approved flash plays on the chip in the socket (clamps, a ten-cell strip, a
##   scan line with two sparks; reduce_flashing: a short plain swap), then the chip, one state
##   up, pops out of the chute onto the floor with a glint. Its bay stays empty until the player
##   takes it with E (it goes back into that bay if it is still free).
## - DEPLOY: walk to the plate and press E (a chip still on the floor asks once more first).
## - M74e (owner playtest): the plate is gone; the way on is the DOOR in the wall between the
##   computer and the socket (KitTerm.exit_door, a "STAGE n" / "EXIT" sign over it). The player
##   walks up into its passage and goes, like a room's exit (E there and a click on it from
##   anywhere still work). A chip still on the floor: the first walk-in stops, the door blinks
##   red and the mascot warns; stepping out and in again within ASK_MS goes.
## Reusable per stage: open() reads the run as it is.

signal deployed

const FLY := 0.32
const DENY := 0.35
## The weapons the offers come from (the Booster's pool).
## M77: every gun the card run sells or drops (CardGuns.POOL: the five base guns and the epics).
const POOL: Array[String] = CardGuns.POOL
const REACH := 30.0          ## art px under the wall: E reaches a thing on it from this close
const SIDE := 10.0           ## art px past a thing's sides that still count
const MACHINE_REACH := 26.0  ## art px from the machine's body
const LEAVE := 40.0          ## art px further than where the chip was loaded: it goes back
const PULL := 0.35           ## a RANDOM chip's flight from its bay to the socket (Tower.OUT_TIME)
const FLASH := 0.9           ## the flash in the socket
const PLAIN_FLASH := 0.3     ## ... under reduce_flashing
const DONE := 0.9            ## the machine's screen shows the result this long
const ASK_MS := 3000         ## DEPLOY with a chip on the floor: a second press within this goes

var game: CardGame
var is_open := false
var sel := -1                ## the item the player stands at (-1 none): rows, the module, DEPLOY
var module_id := ""          ## the module in the socket ("" none)
var module_sold := false
var stage_no := 1
var bought: Array[String] = []   ## what was bought, in order ("weapon:laser", "heal", "module:gold", "upgrade:gold")
var size := Vector2i(432, 288)   ## the room, art px
var weapon_ids: Array[String] = []   ## the two weapons on sale (fewer when the pool is short)
var weapon_sold: Array[bool] = []
var loaded := {}             ## CHOOSE: {bay, id, state} the chip waiting in the socket ({} none)
var dragging := {}           ## {bay, id, state, at (art px)} the chip under the mouse ({} none)
var flashing := {}           ## {bay, id, state (before), t0, pulled} the upgrade running ({} none)
var done := {}               ## {id, state (before), t0} the result on the screen
var top: Node2D              ## the game's overlay on the machine's art layer (the dragged chip)
var time_shift := 0          ## msec (tests)
var weapon_id: String:       ## the first weapon on sale ("" none)
	get:
		return weapon_ids[0] if not weapon_ids.is_empty() else ""
var _walls: Node2D
var _happy := false
var _deny_at := -100000
var _fly_at := -100000
var _fly_to := Vector2.ZERO
var _fly_n := 0
var _ask_at := -100000
var _load_reach := 0.0
var _bg: Texture2D
var _wall_tex: Texture2D
var _wall_key := ""
var _opened := 0
var _in_door := false        ## M74e: the player stood in the door's passage at the last frame


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	process_mode = Node.PROCESS_MODE_ALWAYS
	z_index = -9
	scale = Vector2(CardGame.WORLD_PX, CardGame.WORLD_PX)
	visible = false


func _now() -> int:
	return Time.get_ticks_msec() + time_shift


## Opens on the run as it is. The module in the socket and both weapons: one draw from `rng`.
func open(p_game: CardGame, rng: RandomNumberGenerator, p_stage_no := 1) -> void:
	game = p_game
	stage_no = p_stage_no
	var roll := rng.randi_range(0, 9999)
	var cands: Array[String] = []
	for id in CardModules.ids():
		if not game.card.has(id):
			cands.append(id)
	module_id = cands[roll % cands.size()] if not cands.is_empty() else ""
	module_sold = false
	weapon_ids = []
	weapon_sold = []
	# M77: the two weapons by rarity (CardGuns.draw: a tier, then a gun in it; Lucky 7 raises it).
	var first := CardGuns.draw(game, rng, Tuning.card_rarity_weights)
	if first != "":
		weapon_ids.append(first)
		var second := CardGuns.draw(game, rng, Tuning.card_rarity_weights, [first])
		if second != "":
			weapon_ids.append(second)
	for id in weapon_ids:
		weapon_sold.append(false)
	loaded = {}
	dragging = {}
	flashing = {}
	done = {}
	sel = -1
	_happy = false
	_ask_at = -100000
	_in_door = false
	is_open = true
	visible = true
	_opened = Time.get_ticks_msec()
	_build_walls()
	queue_redraw()


func close() -> void:
	cancel()
	if not flashing.is_empty():
		finish_flash()
	is_open = false
	visible = false
	sel = -1
	if _walls != null:
		_walls.queue_free()
		_walls = null
	if top != null:
		top.queue_redraw()


## The armory's floor in world px (where the player walks and chips land).
func floor_world() -> Rect2:
	return Rect2(Vector2(0, KitTerm.WALL_H) * CardGame.WORLD_PX, Vector2(size.x, size.y - KitTerm.WALL_H) * CardGame.WORLD_PX)


## The machine's body in world px (no chip lands on it).
func machine_world() -> Rect2:
	var r := Rect2(KitTerm.machine_rect(size.x))
	return Rect2(r.position * CardGame.WORLD_PX, r.size * CardGame.WORLD_PX)


## Where the player stands as the armory opens (world px).
func entry_world() -> Vector2:
	return Vector2(KitTerm.entry_at(size.x, size.y)) * CardGame.WORLD_PX


## The room's bodies: the wall of machines, the room's three open sides, the upgrade machine
## (from just under its top to its base). On the world layer: shots stop on them too.
## M74e: the wall has a gap at the exit door's passage, DOOR_IN deep (the player walks in).
## M74d: the machine's body used to start at the wall (WALL_H - 4), which sealed the strip
## under the DEPLOY plate (the plate is above the machine): no player could reach it. The
## machine now stands KitTerm.LANE under the wall with a walkway between the two.
func _build_walls() -> void:
	if _walls != null:
		_walls.queue_free()
	_walls = Node2D.new()
	_walls.name = "ArmoryWalls"
	game.world.add_child(_walls)
	var px := CardGame.WORLD_PX
	var w := float(size.x)
	var h := float(size.y)
	var m := Rect2(KitTerm.machine_rect(size.x))
	var gap := Rect2(KitTerm.passage_rect(size.x))
	var wall_h := float(KitTerm.WALL_H)
	for r: Rect2 in [Rect2(-16, -16, gap.position.x + 16, wall_h + 16), Rect2(gap.end.x, -16, w + 16 - gap.end.x, wall_h + 16),
			Rect2(gap.position.x, -16, gap.size.x, wall_h - KitTerm.DOOR_IN + 16),
			Rect2(-16, 0, 16, h), Rect2(w, 0, 16, h), Rect2(0, h - 8, w, 24),
			Rect2(m.position.x, m.position.y + 2, m.size.x, m.size.y - 10)]:
		var body := StaticBody2D.new()
		body.collision_layer = Tuning.LAYER_WORLD
		body.collision_mask = 0
		body.position = r.get_center() * px
		var shape := RectangleShape2D.new()
		shape.size = r.size * px
		var cs := CollisionShape2D.new()
		cs.shape = shape
		body.add_child(cs)
		_walls.add_child(body)


func _health() -> Health:
	return Component.find(game.player, Health) as Health


# --- what is on sale -----------------------------------------------------------------------------

## The things to buy, as KitTerm and the tests read them: the weapons on sale, the heart, the
## machine's RANDOM dice ("up_random") and its CONFIRM ("up_pick").
func rows() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for i in weapon_ids.size():
		var sold := weapon_sold[i] or game.loadout().held(StringName(weapon_ids[i])) != null
		out.append({"kind": "weapon", "gun": weapon_ids[i], "price": -1 if sold else gun_price(weapon_ids[i]), "sold": sold,
			"can": not sold and game.bits >= gun_price(weapon_ids[i])})
	var h := _health()
	var missing := roundi(h.max_hp()) - ceili(h.hp() - 0.001)
	out.append({"kind": "heal", "hearts": ceili(h.hp() - 0.001), "max": roundi(h.max_hp()), "price": Tuning.card_term_heal_price if missing > 0 else -1,
		"can": missing > 0 and game.bits >= Tuning.card_term_heal_price})
	var idle := flashing.is_empty() and loaded.is_empty() and dragging.is_empty()
	var open_bays := not game.card.upgradable().is_empty()
	out.append({"kind": "up_random", "price": Tuning.card_term_up_random_price if open_bays else -1,
		"can": open_bays and idle and game.bits >= Tuning.card_term_up_random_price})
	out.append({"kind": "up_pick", "price": Tuning.card_term_up_pick_price, "loaded": not loaded.is_empty(),
		"can": not loaded.is_empty() and flashing.is_empty() and game.bits >= Tuning.card_term_up_pick_price})
	return out


func module_state() -> Dictionary:
	if module_id == "":
		return {}
	return {"id": module_id, "tag": CardModules.tag_of(module_id), "title": CardModules.title_of(module_id),
		"price": Tuning.card_term_module_price, "can": not module_sold and game.bits >= Tuning.card_term_module_price, "sold": module_sold}


## Items in all: the rows, the module, DEPLOY.
func count() -> int:
	return rows().size() + 2


func deploy_index() -> int:
	return rows().size() + 1


func module_index() -> int:
	return rows().size()


func random_index() -> int:
	return weapon_ids.size() + 1


func pick_index() -> int:
	return weapon_ids.size() + 2


## Item `i`'s rect, art px of the room.
func item_rect(i: int) -> Rect2:
	var n := weapon_ids.size()
	if i < n:
		return Rect2(KitTerm.weapon_rect(i))
	if i == n:
		return Rect2(KitTerm.heal_rect())
	if i == random_index():
		return Rect2(KitTerm.dice_rect(size.x))
	if i == pick_index():
		return Rect2(KitTerm.confirm_rect(size.x)).merge(Rect2(KitTerm.socket_rect(size.x)))
	if i == module_index():
		return Rect2(KitTerm.module_rect(size.x))
	return Rect2(KitTerm.deploy_rect(size.x))


## How far the player is from reaching item `i` (art px; INF: out of reach).
func reach_of(i: int) -> float:
	if game == null or not is_instance_valid(game.player):
		return INF
	var p := game.player.global_position / CardGame.WORLD_PX
	if i == random_index() or i == pick_index():
		var m := Rect2(KitTerm.machine_rect(size.x))
		var d := Vector2(maxf(maxf(m.position.x - p.x, 0.0), p.x - m.end.x), maxf(maxf(m.position.y - p.y, 0.0), p.y - m.end.y)).length()
		return d if d <= MACHINE_REACH else INF
	if p.y > KitTerm.WALL_H + REACH:
		return INF
	var r := item_rect(i)
	if p.x < r.position.x - SIDE or p.x > r.end.x + SIDE:
		return INF
	return absf(p.x - r.get_center().x)


## The item the player stands at (-1 none). By the machine: CONFIRM while a chip waits in the
## socket, else the dice on its right half and the socket on its left.
func near_item() -> int:
	if not is_open or game == null or not is_instance_valid(game.player):
		return -1
	var p := game.player.global_position / CardGame.WORLD_PX
	var best := -1
	var best_d := INF
	for i in count():
		if i == random_index() or i == pick_index():
			continue
		var d := reach_of(i)
		if d < best_d:
			best_d = d
			best = i
	# Under the wall the wall's things come first; the machine when the player is beside it.
	if best >= 0 and p.y < KitTerm.machine_at(size.x).y:
		return best
	if reach_of(pick_index()) < INF:
		if loaded.is_empty() and flashing.is_empty() and p.x >= KitTerm.machine_at(size.x).x + 100:
			return random_index()
		return pick_index()
	return best


## E: buys what the player stands at. False when nothing is in reach or it cannot be bought.
func interact() -> bool:
	var i := near_item()
	if i < 0:
		return false
	if i == pick_index() and loaded.is_empty() and flashing.is_empty():
		game.perch.say("DRAG A CHIP INTO THE SOCKET.")
		return false
	return buy(i)


## A click at `p` (art px of the room): buys the thing under it if the player is in its reach.
## M74d: DEPLOY takes a click from anywhere in the room (it sells nothing).
func click(p: Vector2) -> bool:
	for i in count():
		if item_rect(i).has_point(p):
			if reach_of(i) == INF and i != deploy_index():
				return false
			return buy(i)
	return false


## Buys item `i` (or deploys). False when it cannot be bought: too dear, at the cap, sold.
func buy(i: int) -> bool:
	if not is_open or game == null:
		return false
	if i == deploy_index():
		return _deploy()
	if i == module_index():
		return _buy_module()
	var list := rows()
	if i < 0 or i >= list.size():
		return false
	var r := list[i]
	if not bool(r["can"]):
		if int(r["price"]) >= 0 and (String(r["kind"]) != "up_pick" or bool(r.get("loaded", false))):
			_deny_at = Time.get_ticks_msec()
		queue_redraw()
		return false
	var price := int(r["price"])
	match String(r["kind"]):
		"weapon":
			# M77c (owner 2026-12-04): paid now, the gun drops onto the armory's floor under its
			# screen, as a bought module drops out of the hatch; E there takes it (the free slot, or
			# a swap with the gun in hand, which drops in its place). No "which slot" panel.
			var gun := String(r["gun"])
			_spend_to(i)
			_weapon_paid(i, gun)
			var px := CardGame.WORLD_PX
			# Out of E's reach from the wall (REACH), so the next E there still buys.
			var under := Vector2(item_rect(i).get_center().x * px, floor_world().position.y + (REACH + 40.0) * px)
			game.floor_guns.place(gun, CardGame.TERMINAL_ROOM, game.free_spot(under), item_rect(i).get_center() * px)
		"up_random":
			var roll := RunState.pick_rng.randi_range(0, 9999)
			var open_bays := game.card.upgradable()
			game.bits -= price
			_spend_to(i)
			_start_flash(open_bays[roll % open_bays.size()], true)
		"up_pick":
			var bay := int(loaded["bay"])
			var m := game.card.at(bay)
			if m == null or m.id != String(loaded["id"]) or m.state >= CardModule.OVERCLOCKED:
				cancel()
				return false
			game.bits -= price
			_spend_to(i)
			loaded = {}
			_start_flash(bay, false)
		_:
			_spend_to(i)
			game.heal_heart()
			game.bits -= price
			bought.append("heal")
	_happy = true
	queue_redraw()
	return true


## M77: a weapon's price here, by its rarity (Tuning.card_term_weapon_prices).
static func gun_price(gun: String) -> int:
	var prices := Tuning.card_term_weapon_prices
	return prices[clampi(CardGuns.tier(gun), 0, prices.size() - 1)]


func _weapon_paid(i: int, gun: String) -> void:
	game.bits -= gun_price(gun)
	weapon_sold[i] = true
	bought.append("weapon:%s" % gun)
	_happy = true
	queue_redraw()


## The socket's module: paid, it drops out of the hatch onto the floor as a prototype chip.
func _buy_module() -> bool:
	var st := module_state()
	if st.is_empty() or module_sold:
		return false
	if not bool(st["can"]):
		_deny_at = Time.get_ticks_msec()
		queue_redraw()
		return false
	game.bits -= Tuning.card_term_module_price
	bought.append("module:%s" % module_id)
	_spend_to(module_index())
	module_sold = true
	_happy = true
	var hatch := Rect2(KitTerm.hatch_rect(size.x))
	game.drop_at(module_id, CardGame.TERMINAL_ROOM, CardModule.PROTOTYPE, game.free_spot(Vector2(KitTerm.land_at(size.x)) * CardGame.WORLD_PX),
		Vector2(game.room_at) + Vector2(hatch.get_center().x, hatch.end.y - 18))
	queue_redraw()
	return true


func _deploy() -> bool:
	if not flashing.is_empty():
		return false
	var now := Time.get_ticks_msec()
	var guns := game.floor_guns.count_in(CardGame.TERMINAL_ROOM) if game.floor_guns != null else 0
	if (guns > 0 or not game.drops_in(CardGame.TERMINAL_ROOM).is_empty()) and now - _ask_at > ASK_MS:
		_ask_at = now
		game.perch.say("A %s IS ON THE FLOOR! IN AGAIN TO GO." % ("CHIP" if guns == 0 else "GUN"), KitArt.BLOB_SURPRISED)
		queue_redraw()
		return false
	cancel()
	deployed.emit()
	return true


## M74e: true while the player's middle is inside the door's passage (DOOR_GO past the wall line).
func in_door() -> bool:
	if not is_open or game == null or not is_instance_valid(game.player):
		return false
	var p := game.player.global_position / CardGame.WORLD_PX
	var gap := Rect2(KitTerm.passage_rect(size.x))
	return p.x >= gap.position.x and p.x <= gap.end.x and p.y < KitTerm.WALL_H - KitTerm.DOOR_GO


## M74d: DEPLOY was pressed with a chip on the floor: the plate blinks red until ASK_MS ran out.
func asking() -> bool:
	return is_open and Time.get_ticks_msec() - _ask_at <= ASK_MS


## The bits fly from the count to item `i`.
func _spend_to(i: int) -> void:
	_fly_at = Time.get_ticks_msec()
	_fly_n = 6 if i == random_index() or i == pick_index() else 5
	_fly_to = item_rect(i).get_center()
	if i == random_index() or i == pick_index():
		_fly_to = Vector2(KitTerm.machine_at(size.x)) + Vector2(20, 2)


func denied() -> bool:
	return (Time.get_ticks_msec() - _deny_at) / 1000.0 < DENY


func spending() -> bool:
	return (Time.get_ticks_msec() - _fly_at) / 1000.0 < FLY


# --- the upgrade machine -------------------------------------------------------------------------

## The mouse took the chip of bay `bay` (`at`: art px of the room). Its bay shows empty.
func drag_start(bay: int, at := Vector2.ZERO) -> bool:
	if not is_open or not flashing.is_empty():
		return false
	var m := game.card.at(bay)
	if m == null:
		return false
	if not loaded.is_empty():
		cancel()
	dragging = {"bay": bay, "id": m.id, "state": m.state, "at": at}
	game.tower.hold_bay = bay
	return true


func drag_active() -> bool:
	return not dragging.is_empty()


## The pointer moved to `at` (art px of the room).
func pointer(at: Vector2) -> void:
	if not dragging.is_empty():
		dragging["at"] = at
		if top != null:
			top.queue_redraw()


## The mouse let go at `at`: over the socket the chip loads, elsewhere it goes back.
func drag_drop(at: Vector2) -> bool:
	if dragging.is_empty():
		return false
	var bay := int(dragging["bay"])
	dragging = {}
	if top != null:
		top.queue_redraw()
	if Rect2(KitTerm.socket_rect(size.x)).grow(8.0).has_point(at):
		return load_bay(bay)
	game.tower.hold_bay = -1
	return false


## Bay `bay`'s chip goes into the socket (CHOOSE): it waits there, unpaid, for CONFIRM. An
## overclocked chip is refused and goes back to its bay.
func load_bay(bay: int) -> bool:
	var m := game.card.at(bay)
	if not is_open or m == null or not flashing.is_empty():
		game.tower.hold_bay = -1
		return false
	if m.state >= CardModule.OVERCLOCKED:
		game.tower.hold_bay = -1
		_deny_at = Time.get_ticks_msec()
		game.perch.say("IT IS OVERCLOCKED ALREADY.")
		return false
	loaded = {"bay": bay, "id": m.id, "state": m.state}
	game.tower.hold_bay = bay
	var d := reach_of(pick_index())
	_load_reach = maxf(MACHINE_REACH, d if d < INF else _machine_dist())
	queue_redraw()
	return true


## The chip in the mouse's hand or in the socket goes back to its bay, nothing paid.
func cancel() -> bool:
	var had := not loaded.is_empty() or not dragging.is_empty()
	loaded = {}
	dragging = {}
	if game != null and game.tower != null and flashing.is_empty():
		game.tower.hold_bay = -1
	if top != null:
		top.queue_redraw()
	queue_redraw()
	return had


func _machine_dist() -> float:
	var p := game.player.global_position / CardGame.WORLD_PX
	var m := Rect2(KitTerm.machine_rect(size.x))
	return Vector2(maxf(maxf(m.position.x - p.x, 0.0), p.x - m.end.x), maxf(maxf(m.position.y - p.y, 0.0), p.y - m.end.y)).length()


## Bay `bay`'s chip leaves the card for the socket (`pulled`: RANDOM pulls it from its bay in
## flight; CHOOSE's chip is there already) and the flash starts.
func _start_flash(bay: int, pulled: bool) -> void:
	var m := game.card.at(bay)
	flashing = {"bay": bay, "id": m.id, "state": m.state, "t0": _now(), "pulled": pulled}
	game.tower.hold_bay = -1
	if pulled:
		game.tower.pull_to = Vector2(game.room_at) + Vector2(KitTerm.socket_rect(size.x).position) + Vector2(10, 6)
	else:
		game.tower.quiet_eject = true
	game.card.carried[m.id] = m.carry()   # M89.3: its balance / bar / stack comes back with the chip
	game.card.eject(bay)
	game.upgrades += 1
	game.last_upgrade = bay
	bought.append("upgrade:%s" % m.id)


## Seconds into the flash (negative while a RANDOM chip is still flying in).
func flash_age() -> float:
	if flashing.is_empty():
		return -1.0
	return (_now() - int(flashing["t0"])) / 1000.0 - (PULL if bool(flashing["pulled"]) else 0.0)


func flash_time() -> float:
	return PLAIN_FLASH if SaveGame.reduce_flashing() else FLASH


## The flash ends: the chip, one state up, pops out of the chute onto the floor with a glint.
func finish_flash() -> void:
	if flashing.is_empty():
		return
	var f := flashing
	flashing = {}
	var st := mini(int(f["state"]) + 1, CardModule.OVERCLOCKED)
	var chute := Vector2(KitTerm.chute_at(size.x))
	game.drop_at(String(f["id"]), CardGame.TERMINAL_ROOM, st, game.free_spot(Vector2(KitTerm.pop_at(size.x)) * CardGame.WORLD_PX),
		Vector2(game.room_at) + chute, true, int(f["bay"]))
	done = {"id": String(f["id"]), "state": int(f["state"]), "t0": _now()}
	game.perch.say("%s: %s." % [CardModules.title_of(String(f["id"])).to_upper(), CardModule.STATE_NAMES[st]], KitArt.BLOB_HAPPY)
	game.tower.state_flash(int(f["bay"]))
	queue_redraw()


## M74b: Esc gives the chip in the hand or the socket back. True when the key was used.
func key(event: InputEventKey) -> bool:
	if event.keycode == KEY_ESCAPE or event.keycode == KEY_BACKSPACE:
		return cancel()
	return false


func _process(_delta: float) -> void:
	if not is_open:
		return
	var was := sel
	sel = near_item()
	if sel != was:
		queue_redraw()
	# M74e: walking into the door's passage deploys (once per walk-in: after the warning the
	# player steps out and in again).
	var inside := in_door()
	if inside and not _in_door and flashing.is_empty():
		_in_door = true
		if _deploy():
			return
	_in_door = inside
	if not flashing.is_empty() and flash_age() >= flash_time():
		finish_flash()
	if not loaded.is_empty() and is_instance_valid(game.player) and _machine_dist() > _load_reach + LEAVE:
		cancel()   # walked away: the chip goes back
	if not done.is_empty() and (_now() - int(done["t0"])) / 1000.0 > DONE:
		done = {}
	queue_redraw()
	if top != null and (not dragging.is_empty() or spending()):
		top.queue_redraw()


# --- drawing -------------------------------------------------------------------------------------

func _near_name() -> String:
	if sel < 0:
		return ""
	if sel < weapon_ids.size():
		return "weapon%d" % sel
	if sel == weapon_ids.size():
		return "heal"
	if sel == module_index():
		return "module"
	if sel == deploy_index():
		return "deploy"
	return ""


func _machine_state(k: int) -> Dictionary:
	var mode := "idle"
	var id := ""
	var from := 0
	if not flashing.is_empty():
		mode = "flash"
		id = String(flashing["id"])
		from = int(flashing["state"])
	elif not loaded.is_empty():
		mode = "loaded"
		id = String(loaded["id"])
		from = int(loaded["state"])
	elif not done.is_empty():
		mode = "done"
		id = String(done["id"])
		from = int(done["state"])
	elif not dragging.is_empty():
		mode = "target"
	var r := rows()
	var progress := 0.0
	if mode == "flash":
		progress = clampf((flash_age() - flash_time() * 0.15) / (flash_time() * 0.65), 0.0, 1.0)
	elif mode == "done":
		progress = 1.0
	return {"mode": mode, "title": CardModules.title_of(id) if id != "" else "", "from": from,
		"from_name": CardModule.STATE_NAMES[clampi(from, 0, 2)], "to_name": CardModule.STATE_NAMES[clampi(from + 1, 0, 2)],
		"progress": snappedf(progress, 0.1), "can_pick": bool(r[pick_index()]["can"]), "can_random": bool(r[random_index()]["can"]),
		"pick_price": Tuning.card_term_up_pick_price, "random_price": Tuning.card_term_up_random_price,
		"near_pick": sel == pick_index(), "near_random": sel == random_index(), "k": k % 8}


func _draw() -> void:
	if game == null or not visible:
		return
	if _bg == null or Vector2i(_bg.get_size()) != size:
		var w := size.x
		var h := size.y
		_bg = KitArt.tex_of("armory_bg|%d|%d" % [w, h], func() -> KitBuf: return KitTerm.room_bg(w, h))
	draw_texture(_bg, Vector2.ZERO)
	var plain := SaveGame.reduce_flashing()
	var now := Time.get_ticks_msec()
	var k := int(now / 125.0)
	# The wall of machines, rebuilt when what it shows changes.
	var r := rows()
	var weapons: Array = []
	for i in weapon_ids.size():
		weapons.append({"gun": weapon_ids[i], "price": int(r[i]["price"]), "can": bool(r[i]["can"]), "sold": bool(r[i]["sold"]),
			"rank": 1, "pips": game.cells_open() if game.card.module("level_up") != null else 0, "open": game.cells_open(), "mag": CardGame.mag_of(StringName(weapon_ids[i]))})
	var heal := r[weapon_ids.size()]
	var minus := 0
	if spending():
		minus = Tuning.card_term_up_pick_price if bought.size() > 0 and String(bought.back()).begins_with("upgrade") and flashing.get("pulled", true) == false else 0
	var near := _near_name()
	var st := {"bits": game.bits, "deny": denied(), "minus": minus, "hearts": int(heal["hearts"]), "max": int(heal["max"]), "weapons": weapons,
		"heal": {"price": Tuning.card_term_heal_price, "can": bool(heal["can"]), "full": int(heal["price"]) < 0},
		"module": module_state(), "near": near if near != "deploy" else ""}
	var key_s := str(st) + str(size)
	if key_s != _wall_key or _wall_tex == null:
		_wall_key = key_s
		_wall_tex = KitTerm.wall(size.x, st).texture()
	draw_texture(_wall_tex, Vector2.ZERO)
	# M74e: the exit door (its chevrons step at 4 fps; still under reduce_flashing).
	var door := {"stage_no": stage_no, "last": stage_no >= Tuning.card_stages, "k": -1 if plain else (k >> 1) % 3,
		"ask": (1 if plain else int(k % 4 < 2)) if asking() else -1, "near": near == "deploy" or in_door()}
	draw_texture(KitArt.tex_of("exitdoor|" + str(door), func() -> KitBuf: return KitTerm.exit_door(door)), Vector2(KitTerm.deploy_rect(size.x).position))
	# The module on sale floats over the socket's well.
	if module_id != "" and not module_sold:
		var id := module_id
		var chip := KitArt.tex_of("termchip|" + id, func() -> KitBuf: return KitCard.chip(id, CardModules.tag_of(id), 0).outlined(KitArt.ink()))
		var well := Vector2(KitTerm.station_at(size.x)) + Vector2(24, 22)
		var bob := 0.0 if plain else float([0, 1, 2, 1][(k >> 1) % 4])
		draw_texture(KitArt.shadow_tex(20 - int(bob) * 2, 4), well + Vector2(12 + bob, 29))
		draw_texture(chip, well + Vector2(10, -2 - bob))
	# The upgrade machine.
	var ms := _machine_state(k)
	var mtex := KitArt.tex_of("machine|" + str(ms), func() -> KitBuf: return KitTerm.machine(ms))
	var mat := Vector2(KitTerm.machine_at(size.x) - KitTerm.MACHINE_PAD)
	draw_texture(mtex, mat)
	_draw_socket(plain, k)
	# The E key over what the player stands at.
	if sel >= 0 and sel != deploy_index():   # M74e: the door takes no key: walk in
		var cap := KitArt.tex_of("keycap|E|%d" % int(k % 4 < 2), func() -> KitBuf: return KitCard.key_buf("E", k % 4 < 2))
		draw_texture(cap, _cap_at(sel))
	# The bits of a buy fly from the count to what was bought.
	if spending() and not plain:
		var from := Vector2(KitTerm.bits_at())
		var bit := KitArt.tex("bit", 0)
		for j in _fly_n:
			var u := clampf(((now - _fly_at) / 1000.0 - j * 0.03) / (FLY - 0.12), 0.0, 1.0)
			if u <= 0.0 or u >= 1.0:
				continue
			var ctl := Vector2((from.x + _fly_to.x) / 2.0, maxf(from.y, _fly_to.y) + 40.0)
			var p := from.lerp(ctl, u).lerp(ctl.lerp(_fly_to, u), u)
			draw_texture(bit, p.round())


## Where the E key cap shows for item `i` (art px of the room).
func _cap_at(i: int) -> Vector2:
	var r := item_rect(i)
	if i == random_index() or i == pick_index():
		var m := Vector2(KitTerm.machine_at(size.x))
		var x := (KitTerm.dice_rect(size.x).get_center().x if i == random_index() else KitTerm.confirm_rect(size.x).get_center().x)
		return Vector2(x - 4, m.y - 22)
	if i == deploy_index():
		return Vector2(r.position.x - 11, r.position.y + 67)
	if i == module_index():
		return Vector2(r.position.x + 12, r.position.y + 80)
	return Vector2(r.position.x - 7, r.position.y + 57)


## The chip in the machine's socket: waiting (clamps open), in the flash (clamps shut, the strip
## on the screen, a scan line leaving the new casing behind it, two sparks), then a white blink.
func _draw_socket(plain: bool, k: int) -> void:
	var well := Vector2(KitTerm.socket_rect(size.x).position)
	var seat := well + Vector2(10, 6)
	var id := ""
	var st := 0
	var mix := -1.0
	if not loaded.is_empty():
		id = String(loaded["id"])
		st = int(loaded["state"])
	elif not flashing.is_empty() and flash_age() >= 0.0:
		id = String(flashing["id"])
		st = int(flashing["state"])
		var u := flash_age() / flash_time()
		mix = 1.0 if plain and u >= 0.5 else (0.0 if plain else clampf((u - 0.15) / 0.65, 0.0, 1.0))
	if id == "":
		return
	var tag := CardModules.tag_of(id)
	var old := KitArt.tex_of("sockchip|%s|%d" % [id, st], func() -> KitBuf: return KitCard.chip(id, tag, st).outlined(KitArt.ink()))
	draw_texture(old, seat - Vector2(1, 1))
	if mix > 0.0:
		var st2 := mini(st + 1, 2)
		var heat := KitCard.heat_phase(Time.get_ticks_msec(), 3) if st2 == 2 and not plain else -1
		var nu := KitArt.tex_of("sockchip|%s|%d|%d" % [id, st2, heat], func() -> KitBuf: return KitCard.chip(id, tag, st2, heat).outlined(KitArt.ink()))
		var hh := roundf(nu.get_height() * mix)
		draw_texture_rect_region(nu, Rect2(seat - Vector2(1, 1), Vector2(nu.get_width(), hh)), Rect2(0, 0, nu.get_width(), hh))
		if not plain and mix < 1.0:
			var ly := seat.y - 1 + hh
			draw_rect(Rect2(seat.x - 4, ly - 1, 32, 1), Color.WHITE)
			draw_rect(Rect2(seat.x - 4, ly, 32, 1), KitArt.c("mint", 3))
			for s in 2:
				var sx := seat.x - 4 + s * 31
				var f := (k + s) % 3
				draw_rect(Rect2(sx - f, ly - f, 1 + f * 2, 1), Color.WHITE)
				draw_rect(Rect2(sx, ly - 1 - f, 1, 3 + f * 2), KitArt.c("gold", 4))
	if not flashing.is_empty():
		draw_texture(KitArt.tex_of("clamps", func() -> KitBuf: return KitTerm.clamps()), well + Vector2(0, 13))
		if not plain and flash_age() > flash_time() * 0.85:
			draw_rect(Rect2(seat - Vector2(1, 1), Vector2(24, 28)), Color(1, 1, 1, 0.6))


## The overlay on the machine's art layer (the game connects it; its origin is the room's
## top-left on the art frame): the chip under the mouse, a gold trail from its bay and a mint
## line toward the socket.
func draw_top(node: Node2D) -> void:
	if dragging.is_empty() or game == null or bool(game.tower.lift.get("shown", false)):
		return   # M78a: over the tower the held unit itself shows (the drag-swap)
	var id := String(dragging["id"])
	var st := int(dragging["state"])
	var at: Vector2 = dragging["at"]
	var bay := game.tower.bay_chip_at(int(dragging["bay"])) - Vector2(game.room_at)
	var k := int(Time.get_ticks_msec() / 125.0)
	var n := int(bay.distance_to(at) / 7.0)
	for i in n:
		if (i + k) % 3 == 0:
			continue
		node.draw_rect(Rect2(bay.lerp(at, float(i) / maxf(1.0, n)).round(), Vector2(2, 2)), KitArt.c("gold", 4))
	var sock := Vector2(KitTerm.socket_rect(size.x).get_center())
	var m := int(at.distance_to(sock) / 6.0)
	for i in m:
		if (i + k) % 2 == 0:
			node.draw_rect(Rect2(at.lerp(sock, float(i) / maxf(1.0, m)).round(), Vector2(2, 1)), KitArt.c("mint", 3))
	var chip := KitArt.tex_of("dragchip|%s|%d" % [id, st], func() -> KitBuf: return KitCard.chip(id, CardModules.tag_of(id), st).outlined(KitArt.ink()))
	node.draw_rect(Rect2(at + Vector2(-8, 16), Vector2(22, 3)), KitArt.alpha(KitArt.ink(), 0.4))
	node.draw_texture(chip, (at - Vector2(12, 14)).round())
