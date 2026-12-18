class_name CardTerminal
extends Node2D
## M71c (PLAN 0.16.6): the diagnostic terminal between two stages. M74, the minimum: two weapon
## offers (two different weapons the hand does not hold, rank 1, Tuning.card_term_weapon_price
## each; a full hand asks which slot it replaces), a heart (Tuning.card_term_heal_price, while
## one is missing), the module in the socket (a prototype, Tuning.card_term_module_price), the
## two module upgrades, DEPLOY. No weapon rank is sold: Level-up is the only source.
## M155 (owner 2026-12-18, mockup v56b): the wall sells no gun now. In the two weapon cards' place,
## the GUN BENCH: the gun in hand +1 / +2 / +3 (Tuning.card_gun_plus_prices; each step
## Tuning.card_gun_plus_step more damage on that gun, Weapon.card_plus). It shows whatever gun is in
## hand (Q / the wheel switches it), MAX at +3; no cap a visit, the price is the limit. Damage only:
## Level-up keeps the ranks. The wall is a choice of three: the bench, the module, the heart.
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
## - The upgrade machine is gone (owner 2026-12-08: two testers in four read its dice, fewer its
##   socket). In its corner the cable serpent (KitSerpent) nests on a low server pedestal
##   (KitTerm.pedestal); a child node draws it over the player (_draw_serpent). E by it (or a click
##   on it, in reach) opens the REWIRE overlay (KitRewire) on the right of the room: the player
##   stands still, the tower's rack stays live for the drag, the wall's bits count stays in view.
##   UPGRADE MODULE: TARGETED (drag a chip from its bay into the socket, then CONFIRM:
##   Tuning.card_term_up_pick_price) or RANDOM (the dice, ROLL: Tuning.card_term_up_random_price).
##   The chip, one state up, goes straight back into its bay while the overlay is open (shut
##   meanwhile: it lands on the floor by the pedestal, as the machine's did).
##   LINK BOOST: three cards, each a link colour (CardCombos.LINKS) whose boost goes up by
##   Tuning.card_term_link_step for Tuning.card_term_link_price, as often as the bits last (the
##   late-game sink); a bought card is replaced by one of the colours not on show. The three are
##   dealt at the first opening (three draws on the armory's rng), a replacement is one more draw.
##   E, Esc or LEAVE shuts it; a chip left in the socket goes back unpaid.
## - The HUD's buff bar is hidden in here: its chips show on the wall's PASSIVES display over the
##   door, at twice their size (_draw_passives).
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
const LINK_FX := 0.45        ## a bought link's flash and the screen's pulse
const DONE := 0.9            ## the machine's screen shows the result this long
const ASK_MS := 3000         ## DEPLOY with a chip on the floor: a second press within this goes
const PASSIVE_PAGE_MS := 3000   ## the PASSIVES display turns its page this often (more than four buffs)
const LINK_CARDS := 3        ## the Rewire overlay's LINK BOOST cards
const LINE_MS := 2600        ## the serpent's answer to a buy stays this long, then it prompts again
const VEIL := 0.62           ## the room's dimming under the overlay
const HELLO := "SSS... PLUG A CHIP IN: I TAKE IT ONE TIER UP. OR LET THE DICE PICK ONE. OR TIGHTEN A LINK."

var game: CardGame
var is_open := false
var sel := -1                ## the item the player stands at (-1 none): rows, the module, DEPLOY
var module_id := ""          ## the module in the socket ("" none)
var module_sold := false
var stage_no := 1
var bought: Array[String] = []   ## what was bought, in order ("gun_up:pistol:1", "heal", "module:gold", "upgrade:gold")
var size := Vector2i(432, 288)   ## the room, art px
## M155: the wall's offers before the heart (the gun bench): rows()[0] is the bench, rows()[OFFERS] the heart.
const OFFERS := 1
const PLUS_FX := 0.6         ## M155: a bought step's pip blinks this long (reduce_flashing: lit at once)
var _plus_at := -100000      ## M155: when the last step was bought (msec, _now)
var loaded := {}             ## CHOOSE: {bay, id, state} the chip waiting in the socket ({} none)
var dragging := {}           ## {bay, id, state, at (art px)} the chip under the mouse ({} none)
var flashing := {}           ## {bay, id, state (before), t0, pulled} the upgrade running ({} none)
var done := {}               ## {id, state (before), t0} the result on the screen
var top: Node2D              ## the game's overlay on the machine's art layer (the dragged chip)
var time_shift := 0          ## msec (tests)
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
var by_door := false         ## M116: the player walked in (the KEY STAGE's door): the airlock shuts behind them
var pad: Teleporter          ## M116: the exit booth's pad while the armory is open
const AIRLOCK_WAIT := 0.45   ## M116: seconds the airlock stays open behind the player (the wipe runs)...
const AIRLOCK_SHUT := 0.4    ## ...then takes to shut
const PAD_BOOT := 0.7        ## M116: seconds before the exit pad powers up
var _in_door := false        ## M74e: the player stood in the door's passage at the last frame
var mouse := Vector2.INF     ## the pointer, art px of the room (the game writes it; INF: none)
var _serpent: Node2D         ## the cable serpent's layer (over the player)
var _passive_n := 0          ## the buff chips at the last frame (one more: the newest flashes)
var _passive_at := -100000
var rewire := false          ## the serpent's Rewire overlay is open
var link_offers: Array[String] = []   ## its LINK BOOST cards (CardCombos.LINKS tags; [] until its first opening)
var link_hot := -1           ## the card under the pointer (-1 none)
var passive_tip := {}        ## the passive under the pointer: {at (its slot), lines ([[text, colour]])}; {} none
## The last LINK BOOST bought: {i (its card), ramp (the link's colour), t0 (_now)}. For LINK_FX s
## the card blinks white and throws a ring, and the screen pulses in the link's colour
## (reduce_flashing: nothing).
var link_fx := {}
var _leave_hot := false
var pad_hot := ""            ## M145.2: what a pad (or the arrow keys) lit on the overlay (pad_targets; "" none)
var _rng: RandomNumberGenerator
var _line := ""              ## the serpent's last answer
var _line_at := -100000
var _locks := {}             ## the player's locks as they were before the overlay
var _fly_top := false        ## the spent bits fly over the overlay (else on the room's floor)


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	process_mode = Node.PROCESS_MODE_ALWAYS
	z_index = -9
	scale = Vector2(CardGame.WORLD_PX, CardGame.WORLD_PX)
	visible = false
	_serpent = Node2D.new()
	_serpent.name = "Serpent"
	_serpent.z_as_relative = false
	_serpent.z_index = 1
	_serpent.draw.connect(_draw_serpent)
	add_child(_serpent)


func _now() -> int:
	return Time.get_ticks_msec() + time_shift


## Opens on the run as it is. The module in the socket: one draw from `rng` (M155: no gun draws).
func open(p_game: CardGame, rng: RandomNumberGenerator, p_stage_no := 1, p_by_door := false) -> void:
	game = p_game
	by_door = p_by_door
	stage_no = p_stage_no
	_rng = rng
	rewire = false
	link_offers = []
	link_hot = -1
	pad_hot = ""
	_line = ""
	var roll := rng.randi_range(0, 9999)
	var cands: Array[String] = []
	for id in CardModules.ids():
		if not game.card.has(id):
			cands.append(id)
	module_id = cands[roll % cands.size()] if not cands.is_empty() else ""
	module_sold = false
	_plus_at = -100000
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
	if is_instance_valid(pad):
		pad.queue_free()
	pad = Teleporter.new()
	pad.name = "ExitPad"
	pad.tag = ""
	pad.warp_in = false
	pad.powered = false
	pad.position = Vector2(KitTerm.pad_at(size.x))
	add_child(pad)
	_build_walls()
	queue_redraw()


func close() -> void:
	close_rewire()
	cancel()
	if not flashing.is_empty():
		finish_flash()
	is_open = false
	visible = false
	sel = -1
	if is_instance_valid(pad):
		pad.queue_free()
	pad = null
	if _walls != null:
		_walls.queue_free()
		_walls = null
	if top != null:
		top.queue_redraw()


## The armory's floor in world px (where the player walks and chips land).
func floor_world() -> Rect2:
	return Rect2(Vector2(0, KitTerm.WALL_H) * CardGame.WORLD_PX, Vector2(size.x, size.y - KitTerm.WALL_H) * CardGame.WORLD_PX)


## The pedestal's body in world px (no chip lands on it).
func machine_world() -> Rect2:
	var r := Rect2(KitTerm.machine_rect(size.x))
	return Rect2(r.position * CardGame.WORLD_PX, r.size * CardGame.WORLD_PX)


## Where the player stands as the armory opens (world px).
func entry_world() -> Vector2:
	return Vector2(KitTerm.door_entry_at(size.x, size.y) if by_door else KitTerm.entry_at(size.x, size.y)) * CardGame.WORLD_PX


## M116: how far the entry airlock has shut, 0 .. KitTerm.AIRLOCK_STEPS (shut at once under
## reduce_flashing, and always when the player teleported in).
func airlock_shut() -> int:
	if not by_door or SaveGame.reduce_flashing():
		return KitTerm.AIRLOCK_STEPS
	var t := (_now() - _opened) / 1000.0 - AIRLOCK_WAIT
	return clampi(int(t / AIRLOCK_SHUT * KitTerm.AIRLOCK_STEPS), 0, KitTerm.AIRLOCK_STEPS)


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
			Rect2(m.position.x, m.position.y + 2, m.size.x, m.size.y - 8)]:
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

## The things to buy, as KitTerm and the tests read them: the gun bench ("gun_up", M155), the heart,
## the machine's RANDOM dice ("up_random") and its CONFIRM ("up_pick").
func rows() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var w := hand()
	var plus := w.card_plus if w != null else 0
	var price := plus_price(plus) if w != null else -1
	out.append({"kind": "gun_up", "gun": String(w.def.id) if w != null else "", "plus": plus, "price": price,
		"can": price >= 0 and game.bits >= price})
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
		"price": Tuning.card_term_module_price, "can": not module_sold and game.bits >= Tuning.card_term_module_price, "sold": module_sold,
		"edges": CardCombos.edge_colours(module_id)}


## Items in all: the rows, the module, DEPLOY, the serpent.
func count() -> int:
	return rows().size() + 3


## The serpent on its pedestal: E or a click there opens the Rewire overlay.
func serpent_index() -> int:
	return rows().size() + 2


func deploy_index() -> int:
	return rows().size() + 1


func module_index() -> int:
	return rows().size()


func random_index() -> int:
	return OFFERS + 1


func pick_index() -> int:
	return OFFERS + 2


## M155: the gun the bench works on: the one in hand (null: none).
func hand() -> Weapon:
	var lo := game.loadout() if game != null and is_instance_valid(game.player) else null
	return lo.current() if lo != null else null


## M155: the price of the step after +`plus` (-1: at the cap).
static func plus_price(plus: int) -> int:
	var prices := Tuning.card_gun_plus_prices
	return prices[plus] if plus >= 0 and plus < prices.size() else -1


## M155: the bought step's blink, 0..1 (1: over, or reduce_flashing).
func plus_fx_u() -> float:
	if SaveGame.reduce_flashing():
		return 1.0
	return clampf((_now() - _plus_at) / (PLUS_FX * 1000.0), 0.0, 1.0)


## Item `i`'s rect, art px of the room.
func item_rect(i: int) -> Rect2:
	if i == 0:
		return Rect2(KitTerm.bench_rect())
	if i == OFFERS:
		return Rect2(KitTerm.heal_rect())
	if i == random_index():
		return Rect2(KitTerm.dice_rect(size.x))
	if i == pick_index():
		return Rect2(KitTerm.confirm_rect(size.x)).merge(Rect2(KitTerm.socket_rect(size.x)))
	if i == module_index():
		return Rect2(KitTerm.module_rect(size.x))
	if i == serpent_index():
		return Rect2(KitTerm.serpent_rect(size.x))
	return Rect2(KitTerm.deploy_rect(size.x))


## How far the player is from reaching item `i` (art px; INF: out of reach).
func reach_of(i: int) -> float:
	if game == null or not is_instance_valid(game.player):
		return INF
	var p := game.player.global_position / CardGame.WORLD_PX
	if i == random_index() or i == pick_index():
		return 0.0 if rewire else INF   # the overlay's: no walking to them
	if i == serpent_index():
		var d := _machine_dist()
		return d if d <= MACHINE_REACH else INF
	if p.y > KitTerm.WALL_H + REACH:
		return INF
	var r := item_rect(i)
	if p.x < r.position.x - SIDE or p.x > r.end.x + SIDE:
		return INF
	return absf(p.x - r.get_center().x)


## The item the player stands at (-1 none): a thing on the wall, or the serpent (the overlay open:
## the serpent, whatever else is near).
func near_item() -> int:
	if not is_open or game == null or not is_instance_valid(game.player):
		return -1
	if rewire:
		return serpent_index()
	var best := -1
	var best_d := INF
	for i in count():
		if i == random_index() or i == pick_index():
			continue
		var d := reach_of(i)
		if d < best_d:
			best_d = d
			best = i
	return best


## E: buys what the player stands at; by the serpent it opens the Rewire overlay, and shuts it
## again. False when nothing is in reach or it cannot be bought.
func interact() -> bool:
	if rewire:
		close_rewire()
		return true
	var i := near_item()
	if i < 0:
		return false
	return buy(i)


## A click at `p` (art px of the room): buys the thing under it if the player is in its reach.
## M74d: DEPLOY takes a click from anywhere in the room (it sells nothing). The overlay open: the
## click is the overlay's (the room under it takes none).
func click(p: Vector2) -> bool:
	if rewire:
		return _click_rewire(p)
	for i in count():
		if i == random_index() or i == pick_index():
			continue
		if item_rect(i).has_point(p):
			if reach_of(i) == INF and i != deploy_index():
				return false
			return buy(i)
	return false


# --- M145.2: the Rewire overlay for a pad (PadCursor's REWIRE mode) and the arrow keys -------------

## The overlay's things a pad steps across, left to right: ROLL, CONFIRM, the LINK BOOST cards, LEAVE.
func pad_targets() -> Array[String]:
	var out: Array[String] = ["roll", "confirm"]
	for i in link_offers.size():
		out.append("link%d" % i)
	out.append("leave")
	return out


## Left / right: the next thing lit (wraps). Up / down: the socket's chip, the next bay that can go
## a tier up (CHOOSE without a mouse drag).
func pad_step(d: Vector2i) -> void:
	if not rewire:
		return
	if d.y != 0:
		_pad_load(d.y)
		return
	var list := pad_targets()
	var at := list.find(pad_hot)
	pad_hot = list[posmod(at + d.x, list.size())] if at >= 0 else list[0 if d.x >= 0 else list.size() - 1]
	link_hot = int(pad_hot.substr(4)) if pad_hot.begins_with("link") else -1
	_leave_hot = pad_hot == "leave"
	queue_redraw()
	if top != null:
		top.queue_redraw()


## Confirm: takes the lit thing (nothing lit: ROLL is lit first).
func pad_take() -> bool:
	if not rewire:
		return false
	if pad_hot == "":
		pad_step(Vector2i.RIGHT)
		return false
	match pad_hot:
		"roll":
			return buy(random_index())
		"confirm":
			if loaded.is_empty():
				if flashing.is_empty():
					_say("UP / DOWN PUTS A CHIP IN THE SOCKET.")
				return false
			return buy(pick_index())
		"leave":
			close_rewire()
			return true
	return buy_link(int(pad_hot.substr(4)))


## Back: the chip in the socket goes back; else the overlay shuts.
func pad_back() -> void:
	if not cancel():
		close_rewire()


func _pad_load(step: int) -> void:
	if game == null or not flashing.is_empty():
		return
	var bays: Array[int] = []
	for b in mini(game.card.size(), KitTower.units):
		var m := game.card.at(b)
		if m != null and not m.maxed():
			bays.append(b)
	if bays.is_empty():
		_say("EVERY CHIP IS OVERCLOCKED. NOTHING LEFT TO REWIRE.")
		return
	var at := bays.find(int(loaded.get("bay", -1)))
	var bay := bays[posmod(at + step, bays.size())] if at >= 0 else bays[0 if step > 0 else bays.size() - 1]
	if load_bay(bay):
		pad_hot = "confirm"
		link_hot = -1
		_leave_hot = false


func _click_rewire(p: Vector2) -> bool:
	var w := size.x
	if Rect2(KitRewire.leave_rect(w)).has_point(p):
		close_rewire()
		return true
	if Rect2(KitRewire.confirm_rect(w)).has_point(p):
		if loaded.is_empty():
			if flashing.is_empty():
				_say("TAP THE SOCKET TO PICK A CHIP FIRST." if Mobile.is_mobile() else "DRAG A CHIP FROM YOUR RACK INTO THE SOCKET FIRST.")
			return false
		return buy(pick_index())
	if Rect2(KitRewire.dice_rect(w)).has_point(p):
		return buy(random_index())
	for i in link_offers.size():
		if Rect2(KitRewire.link_rect(w, i)).has_point(p):
			return buy_link(i)
	if Mobile.is_mobile() and Rect2(KitRewire.socket_rect(w)).grow(6.0).has_point(p):
		# Mobile Port Phase 2: no drag needed on a phone: each tap on the socket loads the next chip
		# that can go a tier up (the pad's up / down); a tap on a chip in the drawer loads that one.
		_pad_load(1)
		pad_hot = ""
		return true
	if Rect2(KitRewire.socket_rect(w)).has_point(p) and not loaded.is_empty():
		return cancel()   # a click on the waiting chip gives it back
	return false


# --- the serpent's Rewire overlay ----------------------------------------------------------------

## Opens the overlay: the player stands still (no step, no shot) until it shuts. Its three LINK
## BOOST cards are dealt at the first opening of this armory.
func open_rewire() -> bool:
	if not is_open or rewire or game == null:
		return false
	rewire = true
	if link_offers.is_empty():
		var names := link_names()
		for n in mini(LINK_CARDS, names.size()):
			var roll := _roll()
			link_offers.append(names.pop_at(roll % names.size()))
	_lock(true)
	_say(HELLO)
	queue_redraw()
	if top != null:
		top.queue_redraw()
	return true


## Shuts the overlay: a chip in the hand or the socket goes back, unpaid; the player moves again.
func close_rewire() -> void:
	if not rewire:
		return
	cancel()
	rewire = false
	link_hot = -1
	_leave_hot = false
	pad_hot = ""
	_line = ""
	_lock(false)
	queue_redraw()
	if top != null:
		top.queue_redraw()


func _roll() -> int:
	return (_rng if _rng != null else RunState.pick_rng).randi_range(0, 9999)


func _lock(on: bool) -> void:
	if game == null or not is_instance_valid(game.player):
		return
	var p := game.player
	if on:
		_locks = {"move": bool(p.get(&"movement_locked")), "fire": bool(p.get(&"fire_locked"))}
		p.set(&"movement_locked", true)
		p.set(&"fire_locked", true)
		p.velocity = Vector2.ZERO
	else:
		# M145.2: what the card says now, not the snapshot: a beast form (or a leap, a held crate) that
		# ended under the overlay must not leave the guns or the feet locked for good.
		var t := game.card.module("transform") if game.card != null else null
		var crates := game.card.module("crates") if game.card != null else null
		p.set(&"movement_locked", t != null and bool(t.call(&"leaping")))
		var auto := game.card != null and game.card.find("auto_fire") >= 0
		p.set(&"fire_locked", game.beast() or auto or (crates != null and bool(crates.get(&"_locking"))))
		_locks = {}


## The serpent answers (in its box while the overlay is open; else the mascot says it).
func _say(s: String, mood := -1) -> void:
	if rewire:
		_line = s
		_line_at = _now()
	elif game != null:
		game.perch.say(s, mood)


## Every link's tag (CardCombos.LINKS order).
static func link_names() -> Array[String]:
	var out: Array[String] = []
	for row: Array in CardCombos.LINKS:
		out.append(String(row[0]))
	return out


## LINK BOOST card `i`, as KitRewire.card and the tests read it: {tag, ramp (its colour), plus
## ("+1%"), stat ("FIRE RATE"), now ("+15%": the link's boost per seam as it stands)}.
func link_card(i: int) -> Dictionary:
	if i < 0 or i >= link_offers.size():
		return {}
	var tag := link_offers[i]
	var row := CardCombos.boost_row(tag)
	var base := String(row[4])
	var cut := base.find(" ")
	var now := CardCombos.stacked_readout(tag, 1, float(game.card.link_extra.get(tag, 0.0)))
	return {"tag": tag, "ramp": String(row[5]), "plus": "%s%d%%" % [base[0], roundi(Tuning.card_term_link_step * 100.0)],
		"stat": base.substr(cut + 1), "now": now.substr(0, now.find(" "))}


## Buys LINK BOOST card `i`: that link's boost is Tuning.card_term_link_step higher for the rest of
## the run (every seam of its colour), and another colour's card takes its place.
func buy_link(i: int) -> bool:
	if not rewire or i < 0 or i >= link_offers.size():
		return false
	var price := Tuning.card_term_link_price
	if game.bits < price:
		_deny_at = Time.get_ticks_msec()
		_say("NOT ENOUGH BITS.")
		queue_redraw()
		return false
	var tag := link_offers[i]
	link_fx = {"i": i, "tag": tag, "ramp": String(CardCombos.boost_row(tag)[5]), "t0": _now()}
	game.bits -= price
	game.card.link_extra[tag] = float(game.card.link_extra.get(tag, 0.0)) + Tuning.card_term_link_step
	bought.append("link:%s" % tag)
	game.buff_bar.extras = game.card.link_extra
	game.buff_bar.refresh(tag)
	_fly(Rect2(KitRewire.link_rect(size.x, i)).get_center(), 4)
	_say("%s: %s NOW." % [tag, CardCombos.stacked_readout(tag, 1, float(game.card.link_extra[tag]))])
	var rest: Array[String] = []
	for name in link_names():
		if not (name in link_offers):
			rest.append(name)
	if not rest.is_empty():
		link_offers[i] = rest[_roll() % rest.size()]
	_happy = true
	queue_redraw()
	return true


## Buys item `i` (or deploys). False when it cannot be bought: too dear, at the cap, sold.
func buy(i: int) -> bool:
	if not is_open or game == null:
		return false
	if i == deploy_index():
		return _deploy()
	if i == module_index():
		return _buy_module()
	if i == serpent_index():
		return open_rewire()
	var list := rows()
	if i < 0 or i >= list.size():
		return false
	var r := list[i]
	if not bool(r["can"]):
		if int(r["price"]) >= 0 and (String(r["kind"]) != "up_pick" or bool(r.get("loaded", false))):
			_deny_at = Time.get_ticks_msec()
		if rewire and flashing.is_empty():
			if int(r["price"]) < 0:
				_say("EVERY CHIP IS OVERCLOCKED. NOTHING LEFT TO REWIRE.")
			elif game.bits < int(r["price"]):
				_say("NOT ENOUGH BITS.")
		queue_redraw()
		return false
	var price := int(r["price"])
	match String(r["kind"]):
		"gun_up":
			# M155: the gun in hand, one step up, at once (it stays on that gun).
			var w := hand()
			if w == null:
				return false
			_spend_to(i)
			game.bits -= price
			w.card_plus += 1
			_plus_at = _now()
			# M155.1 (owner): the HUD's card shows it too: a band across it and its +N tag blinks.
			if game.tower != null:
				var slot := game.loadout().active
				game.tower.stamp(slot)
				game.tower.plus_flash(slot)
			bought.append("gun_up:%s:%d" % [String(w.def.id), w.card_plus])
			game.perch.say("%s +%d: DAMAGE +%d%%." % [w.def.title.to_upper(), w.card_plus, roundi(Tuning.card_gun_plus_step * 100.0 * w.card_plus)], KitArt.BLOB_HAPPY)
		"up_random":
			var roll := RunState.pick_rng.randi_range(0, 9999)
			var open_bays := game.card.upgradable()
			game.bits -= price
			_spend_to(i)
			_start_flash(open_bays[roll % open_bays.size()], true)
		"up_pick":
			var bay := int(loaded["bay"])
			var m := game.card.at(bay)
			if m == null or m.id != String(loaded["id"]) or m.maxed():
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


## The bits fly from the count to item `i` (an upgrade's: to its button in the overlay).
func _spend_to(i: int) -> void:
	if i == random_index():
		_fly(Rect2(KitRewire.dice_rect(size.x)).get_center(), 6)
	elif i == pick_index():
		_fly(Rect2(KitRewire.confirm_rect(size.x)).get_center(), 6)
	else:
		_fly(item_rect(i).get_center(), 5)
		_fly_top = false


func _fly(to: Vector2, n: int) -> void:
	_fly_at = Time.get_ticks_msec()
	_fly_n = n
	_fly_to = to
	_fly_top = rewire


func denied() -> bool:
	return (Time.get_ticks_msec() - _deny_at) / 1000.0 < DENY


func spending() -> bool:
	return (Time.get_ticks_msec() - _fly_at) / 1000.0 < FLY


# --- the upgrade (the Rewire overlay's socket and dice) --------------------------------------------

## The mouse took the chip of bay `bay` (`at`: art px of the room). Its bay shows empty. Only
## while the overlay is open: there is no socket in the room.
func drag_start(bay: int, at := Vector2.ZERO) -> bool:
	if not is_open or not rewire or not flashing.is_empty():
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
	if rewire:
		pad_hot = ""   # M145.2: the mouse lights things again
		link_hot = -1
		for i in link_offers.size():
			if Rect2(KitRewire.link_rect(size.x, i)).has_point(at):
				link_hot = i
		_leave_hot = Rect2(KitRewire.leave_rect(size.x)).has_point(at)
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
	if m.maxed():
		game.tower.hold_bay = -1
		_deny_at = Time.get_ticks_msec()
		_say("IT IS OVERCLOCKED ALREADY.")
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
	var bay := int(f["bay"])
	if rewire and bay >= 0 and bay < game.card.size() and game.card.at(bay) == null:
		# The overlay is open: the serpent hands the chip straight back into its bay.
		game.tower.fly_from = Vector2(game.room_at) + Vector2(KitTerm.socket_rect(size.x).position) + Vector2(10, 6)
		game.card.slot_in(String(f["id"]), bay, st)
		game.tower.fly_from = Vector2.ZERO
	else:
		var chute := Vector2(KitTerm.chute_at(size.x))
		game.drop_at(String(f["id"]), CardGame.TERMINAL_ROOM, st, game.free_spot(Vector2(KitTerm.pop_at(size.x)) * CardGame.WORLD_PX),
			Vector2(game.room_at) + chute, true, bay)
	done = {"id": String(f["id"]), "state": int(f["state"]), "t0": _now()}
	_say("%s IS %s NOW." % [CardModules.title_of(String(f["id"])).to_upper(), CardModule.STATE_NAMES[st]], KitArt.BLOB_HAPPY)
	game.tower.state_flash(int(f["bay"]))
	queue_redraw()


## M74b: Esc gives the chip in the hand or the socket back; with none, it shuts the overlay. True
## when the key was used.
func key(event: InputEventKey) -> bool:
	if event.keycode == KEY_ESCAPE or event.keycode == KEY_BACKSPACE:
		if cancel():
			return true
		if rewire:
			close_rewire()
			return true
	if rewire:   # M145.2: the overlay without a mouse
		var arrows := {KEY_LEFT: Vector2i.LEFT, KEY_RIGHT: Vector2i.RIGHT, KEY_UP: Vector2i.UP, KEY_DOWN: Vector2i.DOWN}
		if event.keycode in arrows:
			pad_step(arrows[event.keycode])
			return true
		if event.keycode == KEY_ENTER or event.keycode == KEY_KP_ENTER:
			pad_take()
			return true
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
	if is_instance_valid(pad):
		pad.powered = not asking() and _now() - _opened >= int(PAD_BOOT * 1000.0)
	if not flashing.is_empty() and flash_age() >= flash_time():
		finish_flash()
	if not rewire and not loaded.is_empty() and is_instance_valid(game.player) and _machine_dist() > _load_reach + LEAVE:
		cancel()   # walked away: the chip goes back
	if not done.is_empty() and (_now() - int(done["t0"])) / 1000.0 > DONE:
		done = {}
	queue_redraw()
	if top != null and (rewire or not dragging.is_empty() or spending()):
		top.queue_redraw()


# --- drawing -------------------------------------------------------------------------------------

func _near_name() -> String:
	if sel < 0:
		return ""
	if sel == 0:
		return "bench"
	if sel == OFFERS:
		return "heal"
	if sel == module_index():
		return "module"
	if sel == deploy_index():
		return "deploy"
	return ""


func _machine_state(k: int) -> Dictionary:
	var mode := "idle"
	var from := 0
	if not flashing.is_empty():
		mode = "flash"
		from = int(flashing["state"])
	elif not loaded.is_empty():
		mode = "loaded"
		from = int(loaded["state"])
	elif not done.is_empty():
		mode = "done"
		from = int(done["state"])
	elif not dragging.is_empty():
		mode = "target"
	var r := rows()
	var progress := 0.0
	if mode == "flash":
		progress = clampf((flash_age() - flash_time() * 0.15) / (flash_time() * 0.65), 0.0, 1.0)
	elif mode == "done":
		progress = 1.0
	return {"mode": mode, "from": from,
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
	# M155: the gun bench shows the gun in hand as the HUD's card does (its rank, its rarity).
	var bench := {}
	var w := hand()
	if w != null:
		var u := plus_fx_u()
		bench = {"gun": CardGuns.look_of(w), "tier": CardGuns.tier(String(w.def.id)), "plus": w.card_plus, "max": Tuning.card_gun_plus_prices.size(),
			"price": int(r[0]["price"]), "can": bool(r[0]["can"]), "rank": w.rank, "pips": game.cells_open() if game.card.module("level_up") != null else 0,
			"open": game.cells_open(), "mag": CardGame.mag_of(w.def.id), "step": roundi(Tuning.card_gun_plus_step * 100.0),
			"blink": -1 if u >= 1.0 else int(int(u * 8.0) % 2 == 0)}
	var heal := r[OFFERS]
	var minus := 0
	if spending():
		minus = Tuning.card_term_up_pick_price if bought.size() > 0 and String(bought.back()).begins_with("upgrade") and flashing.get("pulled", true) == false else 0
	var near := _near_name()
	var st := {"bits": game.bits, "deny": denied(), "minus": minus, "hearts": int(heal["hearts"]), "max": int(heal["max"]), "bench": bench,
		"heal": {"price": Tuning.card_term_heal_price, "can": bool(heal["can"]), "full": int(heal["price"]) < 0},
		"module": module_state(), "near": near if near != "deploy" else ""}
	var key_s := str(st) + str(size)
	if key_s != _wall_key or _wall_tex == null:
		_wall_key = key_s
		_wall_tex = KitTerm.wall(size.x, st).texture()
	draw_texture(_wall_tex, Vector2.ZERO)
	# M74e: the exit door (its chevrons step at 4 fps; still under reduce_flashing).
	var door := {"stage_no": stage_no, "last": stage_no >= game.last_stage(), "k": -1 if plain else (k >> 1) % 3,
		"ask": (1 if plain else int(k % 4 < 2)) if asking() else -1, "near": near == "deploy" or in_door()}
	draw_texture(KitArt.tex_of("exitdoor|" + str(door), func() -> KitBuf: return KitTerm.exit_door(door)), Vector2(KitTerm.deploy_rect(size.x).position))
	# M116: the entry airlock on the floor's bottom edge.
	var shut := airlock_shut()
	var sealed := not by_door
	draw_texture(KitArt.tex_of("airlock|%d|%d" % [shut, int(sealed)], func() -> KitBuf: return KitTerm.airlock(shut, sealed)), Vector2(KitTerm.airlock_at(size.x, size.y)))
	# The module on sale floats over the socket's well.
	if module_id != "" and not module_sold:
		var id := module_id
		var chip := KitArt.tex_of("termchip|" + id, func() -> KitBuf: return KitCard.chip(id, CardModules.tag_of(id), 0).outlined(KitArt.ink()))
		var well := Vector2(KitTerm.station_at(size.x)) + Vector2(24, 21)
		var bob := 0.0 if plain else float([0, 1, 2, 1][(k >> 1) % 4])
		draw_texture(KitArt.shadow_tex(20 - int(bob) * 2, 4), well + Vector2(12 + bob, 37))
		draw_texture(chip, well + Vector2(10, 8 - bob))
		# Its teeth's colours on its top and bottom borders, as a chip on the floor shows them.
		ChipDrop.edge_pips(self, id, Rect2(well + Vector2(10, 8 - bob), chip.get_size()))
	# The serpent's pedestal (its lights follow the overlay's state); the serpent is `_serpent`'s.
	var ped := {"mode": String(_machine_state(k)["mode"]), "k": -1 if plain else k % 8}
	draw_texture(KitArt.tex_of("pedestal|" + str(ped), func() -> KitBuf: return KitTerm.pedestal(ped)), Vector2(KitTerm.machine_at(size.x)))
	_draw_passives(plain, now)
	if _serpent != null:
		_serpent.queue_redraw()
	# The E key over what the player stands at.
	if sel >= 0 and sel != deploy_index() and not rewire:   # M74e: the door takes no key: walk in
		var cap := KitArt.tex_of("keycap|%s|%d" % [KitCard.use_key, int(k % 4 < 2)], func() -> KitBuf: return KitCard.key_buf(KitCard.use_key, k % 4 < 2))
		draw_texture(cap, _cap_at(sel))
	# The bits of a buy fly from the count to what was bought (the overlay's: over it, draw_top).
	if not _fly_top:
		_draw_fly(self)


func _draw_fly(node: Node2D) -> void:
	if not spending() or SaveGame.reduce_flashing():
		return
	var now := Time.get_ticks_msec()
	var from := Vector2(KitTerm.bits_at())
	var bit := KitArt.tex("bit", 0)
	for j in _fly_n:
		var u := clampf(((now - _fly_at) / 1000.0 - j * 0.03) / (FLY - 0.12), 0.0, 1.0)
		if u <= 0.0 or u >= 1.0:
			continue
		var ctl := Vector2((from.x + _fly_to.x) / 2.0, maxf(from.y, _fly_to.y) + 40.0)
		var p := from.lerp(ctl, u).lerp(ctl.lerp(_fly_to, u), u)
		node.draw_texture(bit, p.round())


## The PASSIVES display over the door: the buff bar's chips (the HUD's bar is hidden in here), four
## to a page, a page every PASSIVE_PAGE_MS when there are more. The newest flashes white as it
## docks (not under reduce_flashing). The pointer on a slot shows the bar's tags under it.
func _draw_passives(plain: bool, now: int) -> void:
	var chips: Array = game.buff_bar.chips if game.buff_bar != null else []
	if chips.size() > _passive_n:
		_passive_at = now
	_passive_n = chips.size()
	var per := KitTerm.PASSIVE_SLOTS
	var first := passive_page(now) * per
	passive_tip = {}
	for i in range(first, mini(first + per, chips.size())):
		var c: Dictionary = chips[i]
		var kind := String(c["kind"])
		var name := String(c["name"])
		var src := String(c["src"])
		var steps := KitTerm.PASSIVE_SLOT - 2
		var step := -1 if float(c["life"]) <= 0.0 else clampi(ceili(float(c["left"]) / float(c["life"]) * steps), 0, steps)
		var white := not plain and i == chips.size() - 1 and now - _passive_at < BuffBar.FLASH_MS
		var seams := int(c.get("n", 1))
		var up: bool = game.buff_bar.boosted(c)
		var tex := KitArt.tex_of("passive2|%s|%s|%s|%d|%d|%d|%d" % [kind, name, src, step, int(white), seams, int(up)], func() -> KitBuf:
			var tones: Array = KitArt.ramp("bone") if kind == "secret" or src == "" else KitStates.ramp(src, CardModules.tag_of(src))
			return KitTerm.passive_slot(BuffBar.glyph_of(kind, name), tones, BuffBar.rim_of(kind, src), float(step) / steps if step >= 0 else -1.0, white, kind, seams, up))
		var at := Vector2(KitTerm.passive_slot_at(size.x, i - first))
		draw_texture(tex, at)
		var lv := BuffBar.level_of(c, game.buff_bar.extras)
		if lv > 0:
			draw_texture(KitArt.tex_of("passive_lv|%d" % lv, func() -> KitBuf: return KitTerm.passive_level(lv)), at + Vector2(0, KitTerm.PASSIVE_SLOT_H + 1))
		if Rect2(at, Vector2(KitTerm.PASSIVE_SLOT, KitTerm.PASSIVE_SLOT_H + 1 + KitTerm.PASSIVE_LEVEL_H)).has_point(mouse):
			passive_tip = {"at": at, "lines": BuffBar.tip_lines(c, game.buff_bar.extras)}
	# The Rewire overlay open: its layer draws the tags, over its panel (which sits under the display).
	if not rewire:
		_draw_passive_tip(self)


## The hovered passive's tags (its name, its readout) under its slot.
func _draw_passive_tip(node: CanvasItem) -> void:
	if passive_tip.is_empty():
		return
	var at: Vector2 = passive_tip["at"]
	var lines: Array = passive_tip["lines"]
	for j in lines.size():
		node.draw_texture(BuffBar.tag_tex(lines[j]), at + Vector2(0, KitTerm.PASSIVE_SLOT_H + KitTerm.PASSIVE_LEVEL_H + 3 + j * (KitSlots.GAP_H + 1)))


## The page of passives on the display now (0 while they all fit).
func passive_page(now: int) -> int:
	var n: int = game.buff_bar.chips.size() if game != null and game.buff_bar != null else 0
	var pages := maxi(1, ceili(float(n) / KitTerm.PASSIVE_SLOTS))
	return (now / PASSIVE_PAGE_MS) % pages


## Where chip `i` of the buff bar docks on the display (art px of the room; a chip's
## top-left, centred in its slot): the combo banner's chips fly there while the armory is open.
func passive_dock(i: int) -> Vector2:
	var seat := Vector2i(KitTerm.PASSIVE_SLOT - KitRoute.CHIP, KitTerm.PASSIVE_SLOT_H - KitRoute.CHIP_H) / 2
	return Vector2(KitTerm.passive_slot_at(size.x, i % KitTerm.PASSIVE_SLOTS)) + Vector2(seat)


## The cable serpent on the pedestal (its own node, over the player: whoever walks behind the
## pedestal walks behind it). It breathes (1 px, 1 s up and 1 s down), its eyes pulse, its tongue
## flicks every 3.5 s; a chip dragged or waiting: bright eyes; the upgrade's flash: they blink and
## the tongue stays out. reduce_flashing: it holds still, eyes lit.
func _draw_serpent() -> void:
	if game == null or not is_open:
		return
	var plain := SaveGame.reduce_flashing()
	var k := int(_now() / 125.0)
	var f := serpent_frame(k, plain)
	var at := Vector2(KitTerm.machine_at(size.x) + KitSerpent.ORIGIN)
	var breath: int = f["breath"]
	var eye: int = f["eye"]
	var tongue: int = f["tongue"]
	_serpent.draw_texture(KitArt.tex_of("serpent|%d" % breath, func() -> KitBuf: return KitSerpent.body(breath)), at)
	_serpent.draw_texture(KitArt.tex_of("serpent_head|%d|%d" % [eye, tongue], func() -> KitBuf: return KitSerpent.head(eye, tongue)),
			at + Vector2(KitSerpent.HEAD_AT) - Vector2(0, breath))
	if sel == serpent_index() and not rewire:
		# The player stands at it: white corner brackets round the serpent and its pedestal.
		var r := Rect2(KitTerm.serpent_rect(size.x)).grow(2.0)
		for q: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(0, 1), Vector2(1, 1)]:
			var c := r.position + r.size * q
			_serpent.draw_rect(Rect2(c.x - 6.0 * q.x, c.y - 2.0 * q.y, 6, 2), Color.WHITE)
			_serpent.draw_rect(Rect2(c.x - 2.0 * q.x, c.y - 6.0 * q.y, 2, 6), Color.WHITE)


## The serpent's frame at 8 fps tick `k`: {breath 0 / 1, eye 0..2, tongue 0..2}.
func serpent_frame(k: int, plain: bool) -> Dictionary:
	if plain:
		return {"breath": 0, "eye": 1, "tongue": 0}
	var flick := k % 28
	var out := {"breath": (k >> 3) % 2, "eye": [0, 1, 2, 1][(k >> 1) % 4], "tongue": [1, 2, 2, 1][flick] if flick < 4 else 0}
	if not flashing.is_empty():
		out["eye"] = 2 if k % 2 == 0 else 0
		out["tongue"] = 2
	elif not loaded.is_empty() or not dragging.is_empty():
		out["eye"] = 2
	elif rewire and _now() - _line_at < 600:
		out["tongue"] = 2   # it just spoke
	return out


## Where the E key cap shows for item `i` (art px of the room).
func _cap_at(i: int) -> Vector2:
	var r := item_rect(i)
	if i == serpent_index():
		return Vector2(KitTerm.machine_at(size.x)) + Vector2(18, -66)
	if i == deploy_index():
		return Vector2(r.position.x - 11, r.position.y + 67)
	if i == module_index():
		return Vector2(r.position.x + 12, r.position.y + 80)
	if i == 0:   # M155.1: the bench's own socket, inside its brackets
		return Vector2(r.position.x + 3, KitTerm.bench_row().y)
	return Vector2(r.position.x - 7, r.position.y + 57)


## The chip in the machine's socket: waiting (clamps open), in the flash (clamps shut, the strip
## on the screen, a scan line leaving the new casing behind it, two sparks), then a white blink.
func _draw_socket(node: Node2D, plain: bool, k: int) -> void:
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
	node.draw_texture(old, seat - Vector2(1, 1))
	if mix > 0.0:
		var st2 := mini(st + 1, 2)
		var heat := KitCard.heat_phase(Time.get_ticks_msec(), 3) if st2 == 2 and not plain else -1
		var nu := KitArt.tex_of("sockchip|%s|%d|%d" % [id, st2, heat], func() -> KitBuf: return KitCard.chip(id, tag, st2, heat).outlined(KitArt.ink()))
		var hh := roundf(nu.get_height() * mix)
		node.draw_texture_rect_region(nu, Rect2(seat - Vector2(1, 1), Vector2(nu.get_width(), hh)), Rect2(0, 0, nu.get_width(), hh))
		if not plain and mix < 1.0:
			var ly := seat.y - 1 + hh
			node.draw_rect(Rect2(seat.x - 4, ly - 1, 32, 1), Color.WHITE)
			node.draw_rect(Rect2(seat.x - 4, ly, 32, 1), KitArt.c("mint", 3))
			for s in 2:
				var sx := seat.x - 4 + s * 31
				var f := (k + s) % 3
				node.draw_rect(Rect2(sx - f, ly - f, 1 + f * 2, 1), Color.WHITE)
				node.draw_rect(Rect2(sx, ly - 1 - f, 1, 3 + f * 2), KitArt.c("gold", 4))
	if not flashing.is_empty():
		node.draw_texture(KitArt.tex_of("clamps", func() -> KitBuf: return KitTerm.clamps()), well + Vector2(0, 13))
		if not plain and flash_age() > flash_time() * 0.85:
			node.draw_rect(Rect2(seat - Vector2(1, 1), Vector2(24, 28)), Color(1, 1, 1, 0.6))


## The overlay on the machine's art layer (the game connects it; its origin is the room's
## top-left on the art frame): the chip under the mouse, a gold trail from its bay and a mint
## line toward the socket.
func draw_top(node: Node2D) -> void:
	if game == null or not is_open:
		return
	if rewire:
		_draw_rewire(node)
	if _fly_top:
		_draw_fly(node)
	if dragging.is_empty() or bool(game.tower.lift.get("shown", false)):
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


## What the serpent says now: its answer to the last buy for LINE_MS, else a prompt for the
## overlay's state.
func serpent_line() -> String:
	if _line != "" and _now() - _line_at < LINE_MS:
		return _line
	if not flashing.is_empty():
		return "HOLD STILL... REWIRING."
	if not loaded.is_empty():
		var st := int(loaded["state"])
		return "%s: %s TO %s. CONFIRM?" % [CardModules.title_of(String(loaded["id"])).to_upper(), CardModule.STATE_NAMES[clampi(st, 0, 2)], CardModule.STATE_NAMES[clampi(st + 1, 0, 2)]]
	if not dragging.is_empty():
		return "DROP IT IN THE SOCKET."
	return HELLO


## How far a bought link's effect has run (0 .. 1; 1: none, or over).
func link_fx_u() -> float:
	if link_fx.is_empty():
		return 1.0
	return clampf((_now() - int(link_fx["t0"])) / 1000.0 / LINK_FX, 0.0, 1.0)


## A LINK BOOST was just bought: the screen pulses in the link's colour (a soft tint and a line
## round the panel, fading), the card blinks white and throws a ring in that colour, so the next
## card does not just pop in its place. Whole pixels; nothing under reduce_flashing.
func _draw_link_fx(node: Node2D, plain: bool) -> void:
	var u := link_fx_u()
	if u >= 1.0 or plain:
		return
	var r: Array = KitArt.ramp(String(link_fx["ramp"]))
	var out := 1.0 - u
	node.draw_rect(Rect2(Vector2.ZERO, Vector2(size)), KitArt.alpha(r[3], 0.2 * out * out))
	var panel := Rect2(KitRewire.panel_rect(size.x))
	for j in 2:
		node.draw_rect(panel.grow(1.0 + j + floorf(u * 4.0)), KitArt.alpha(r[4] if j == 0 else r[3], out), false, 1.0)
	var card := Rect2(KitRewire.link_rect(size.x, int(link_fx["i"])))
	if u < 0.5:
		node.draw_rect(card.grow(-1.0), KitArt.alpha(KitArt.WHITE, 1.0 if u < 0.15 else 0.85 * (1.0 - u * 2.0)))
	node.draw_rect(card.grow(1.0 + floorf(u * 7.0)), KitArt.alpha(r[4], out), false, 1.0)
	node.draw_rect(card.grow(floorf(u * 4.0)), KitArt.alpha(r[3], out * 0.7), false, 1.0)
	# A passive on the display that this link feeds blinks with it.
	for slot in link_fx_slots():
		var seat := Rect2(Vector2(KitTerm.passive_slot_at(size.x, slot)), Vector2(KitTerm.PASSIVE_SLOT, KitTerm.PASSIVE_SLOT_H))
		node.draw_rect(seat.grow(-1.0), KitArt.alpha(KitArt.WHITE, 0.9 * out * out))
		node.draw_rect(seat.grow(1.0 + floorf(u * 5.0)), KitArt.alpha(r[4], out), false, 1.0)
		node.draw_rect(seat.grow(floorf(u * 3.0)), KitArt.alpha(r[3], out * 0.7), false, 1.0)


## The display's slots (0 .. PASSIVE_SLOTS - 1, this page) whose passive is the link just boosted.
func link_fx_slots() -> Array[int]:
	var out: Array[int] = []
	if link_fx.is_empty() or game == null or game.buff_bar == null:
		return out
	var chips: Array = game.buff_bar.chips
	var first := passive_page(_now()) * KitTerm.PASSIVE_SLOTS
	for i in range(first, mini(first + KitTerm.PASSIVE_SLOTS, chips.size())):
		if String(chips[i]["name"]) == String(link_fx["tag"]):
			out.append(i - first)
	return out


## The Rewire overlay (the art layer over the room; `node`'s origin is the room's top-left): the
## room dims except the wall's bits count, then KitRewire's frame and, over it, what changes.
func _draw_rewire(node: Node2D) -> void:
	var plain := SaveGame.reduce_flashing()
	var k := int(_now() / 125.0)
	var w := size.x
	var veil := KitArt.alpha(KitArt.ink(), VEIL)
	# Two things stay lit: the bits count and the PASSIVES display (the panel sits under it).
	var keeps: Array[Rect2] = [Rect2(KitTerm.passives_at(w), KitTerm.PASSIVES).grow(2.0), Rect2(KitTerm.WALLET).grow(3.0)]
	var y0 := 0.0
	for keep in keeps:
		var top := maxf(keep.position.y, y0)
		node.draw_rect(Rect2(0, y0, w, top - y0), veil)
		node.draw_rect(Rect2(0, top, keep.position.x, keep.end.y - top), veil)
		node.draw_rect(Rect2(keep.end.x, top, w - keep.end.x, keep.end.y - top), veil)
		y0 = keep.end.y
	node.draw_rect(Rect2(0, y0, w, size.y - y0), veil)
	var at := Vector2(KitRewire.panel_at(w))
	node.draw_texture(KitArt.tex_of("rewire_frame", func() -> KitBuf: return KitRewire.frame()), at)
	var ms := _machine_state(k)
	var mode := String(ms["mode"])
	var tick := 0 if plain else k % 8
	var from := int(ms["from"])
	# TARGETED: the socket, the state's step, the price, CONFIRM.
	var lit := mode == "target"
	var lk := tick if lit else 0
	node.draw_texture(KitArt.tex_of("rewire_socket|%d|%d" % [int(lit), lk], func() -> KitBuf: return KitRewire.socket(lit, lk)), at + Vector2(KitRewire.SOCKET.position) - Vector2(2, 2))
	var side := {"mode": mode, "from": CardModule.STATE_NAMES[clampi(from, 0, 2)], "to": CardModule.STATE_NAMES[clampi(from + 1, 0, 2)], "from_i": from, "k": tick}
	node.draw_texture(KitArt.tex_of("rewire_side|" + str(side), func() -> KitBuf: return KitRewire.side(side)), at + Vector2(KitRewire.SIDE.position))
	var is_loaded := mode == "loaded"
	var pick_price: int = ms["pick_price"]
	var pick_ok := game.bits >= pick_price
	node.draw_texture(KitArt.tex_of("rewire_price|%d|%d|%d" % [pick_price, int(pick_ok), int(is_loaded)], func() -> KitBuf: return KitRewire.price(KitRewire.PICK_PILL.size.x, pick_price, pick_ok, is_loaded)),
			at + Vector2(KitRewire.PICK_PILL.position))
	var go := is_loaded and bool(ms["can_pick"])
	var hot := (go and tick % 4 < 2) or pad_hot == "confirm"   # M145.2: lit by a pad
	node.draw_texture(KitArt.tex_of("rewire_btn|CONFIRM|%d|%d" % [int(go), int(hot)], func() -> KitBuf: return KitRewire.button("CONFIRM", KitRewire.CONFIRM.size.x, go, hot, true)),
			at + Vector2(KitRewire.CONFIRM.position))
	# RANDOM: the dice, the price, ROLL.
	var can_random := bool(ms["can_random"])
	var dk := -1 if plain or mode != "idle" else tick
	node.draw_texture(KitArt.tex_of("rewire_dice|%d|%d" % [dk, int(can_random)], func() -> KitBuf: return KitRewire.dice_win(dk, can_random)), at + Vector2(KitRewire.DICE.position))
	var random_price: int = ms["random_price"]
	var random_ok := game.bits >= random_price
	node.draw_texture(KitArt.tex_of("rewire_price|%d|%d|0" % [random_price, int(random_ok)], func() -> KitBuf: return KitRewire.price(KitRewire.RANDOM_PILL.size.x, random_price, random_ok)),
			at + Vector2(KitRewire.RANDOM_PILL.position))
	node.draw_texture(KitArt.tex_of("rewire_btn|ROLL|%d|%d" % [int(can_random), int(pad_hot == "roll")], func() -> KitBuf: return KitRewire.button("ROLL", KitRewire.ROLL.size.x, can_random, pad_hot == "roll")),
			at + Vector2(KitRewire.ROLL.position))
	# LINK BOOST: its price, the three cards.
	var link_price := Tuning.card_term_link_price
	var link_ok := game.bits >= link_price
	node.draw_texture(KitArt.tex_of("rewire_price|%d|%d|0" % [link_price, int(link_ok)], func() -> KitBuf: return KitRewire.price(KitRewire.LINK_PILL.size.x, link_price, link_ok)),
			at + Vector2(KitRewire.LINK_PILL.position))
	for i in link_offers.size():
		var c := link_card(i)
		c["can"] = link_ok
		c["hot"] = i == link_hot
		node.draw_texture(KitArt.tex_of("rewire_card|" + str(c), func() -> KitBuf:
			c["rows"] = BuffBar.glyph_of("snap", String(c["tag"]))
			return KitRewire.card(c)), Vector2(KitRewire.link_rect(w, i).position))
	_draw_link_fx(node, plain)
	# The serpent: its portrait, what it says, the way out.
	var f := serpent_frame(k, plain)
	var eye: int = f["eye"]
	var tongue: int = f["tongue"]
	node.draw_texture(KitArt.tex_of("rewire_face|%d|%d" % [eye, tongue], func() -> KitBuf: return KitRewire.portrait(eye, tongue)), at + Vector2(KitRewire.PORTRAIT.position) + Vector2(1, 1))
	var line := serpent_line()
	node.draw_texture(KitArt.tex_of("rewire_say|" + line, func() -> KitBuf: return KitRewire.speech(line)), at + Vector2(KitRewire.SPEECH.position))
	var leave_lit := _leave_hot
	node.draw_texture(KitArt.tex_of("rewire_leave|%d" % int(leave_lit), func() -> KitBuf: return KitRewire.leave(leave_lit)), at + Vector2(KitRewire.LEAVE.position))
	_draw_socket(node, plain, k)
	_draw_passive_tip(node)
