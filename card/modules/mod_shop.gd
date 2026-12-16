extends CardModule
## SHOP (MAP, M75): one ordinary fight room of each stage (never the start, the elite's, the
## fountain's or the boss's; one not entered yet when there is one) becomes a shop room: no
## enemies, no interior blocks, its icon on the minimap from the start and on Anticipation's door
## signs. Inside, small kiosks stand on the floor (ShopStalls: the armory's parts at a smaller
## scale, no collision body: nothing blocks the way). Walk under one and press E to buy, in bits.
## It is not the armory: one room in the stage, no module upgrades, no module for sale; but it
## BUYS modules (owner, M75 review): the SELL kiosk takes a slotted chip for bits by its state
## (Tuning.card_shop_sell_*). Drag a chip from its bay onto the kiosk with the mouse (as into the
## armory's upgrade machine), or press E under it to load the next slotted chip; E again (or a
## click on it) sells the loaded chip; walking away from it (when it was loaded from under it),
## a right click or leaving the room gives it back. The Shop never buys itself.
## M75b (owner): it buys a WEAPON too, while another one stays in the hand: drag the weapon card
## from the tower onto the SELL kiosk, or press E under it (E's loads run through the slotted
## chips, then the gun in hand). A weapon pays Tuning.card_shop_sell_gun by its rarity plus
## card_shop_sell_gun_rank a rank above 1. The last weapon is refused (the pill flashes red, a
## short "no", the mascot: "KEEP ONE GUN.").
## Which room, which weapon and which card: draws on RunState.pick_rng (kept for the stage in
## CardGame.memo). Ejected: the kiosks close (the room stays empty); what was bought stays.
## M117.6 (mockup v36h, owner 2026-12-13): the presentation changed, every rule and price here
## stays. The room holds one thing: the far end of the armory's cable serpent, a tail with a USB
## plug standing up out of a floor cable gland in its middle (ShopStalls; no body: every door lane
## stays free). E at the tail opens ONE dialogue panel over the paused run (ShopPanel): the
## serpent's head on the line, one sentence, the offers ("kiosks" below are its BUY cells) with
## their prices; Q flips to SELL in the same panel (the chips and guns, each with what it pays). A
## chip dragged from the tower onto the tail is loaded for sale (a click on the tail sells it).
## HIGH ROLLER (Shop + Gold, a secret pair): three of the room's north wall racks wake up as a slot
## machine. E under them pays Tuning.card_slot_price bits; three reels (loot_rng, through
## CardGame.luck_roll) stop left to right in card_slot_spin s; a skull anywhere pays nothing, two
## alike the bits back, three alike card_slot_pay (three hearts: a heart). The bits drop on the
## floor like any pickup. CHEATER (Shop + Gold + Lucky 7 anywhere on the card, the first legendary
## combo; owner's pick "rigged, then caught"): every spin is three alike (card_cheat_weights, never
## a skull) and each win pays card_cheat_grow more than the first, but each win fills the
## SUSPICION meter on the machine by card_cheat_suspicion; full, security comes: card_cheat_security
## of the stage's enemies in the shop room, and the machine is locked for the rest of the stage.
## M117.6.1 (owner feedback): the SUSPICION is never shown (a surprise); caught reads "CHEATER
## DETECTED", the room's alarm lamps turn and a red wash pulses over it while security lives
## (reduce_flashing: steady red), and the tail sinks into its gland for the rest of the stage (no
## dialogue). A win's bits fly out of the machine in arcs and lie on the floor to be walked over:
## never straight to the wallet (under the pickups' cap the machine keeps spilling as they are
## picked up; left mid-spin, they lie in the room's floor memory). Overclocked, a stock now and then
## (Tuning.card_shop_link_chance, pick_rng) holds a LINK LV UP: one LINK BOOST step of a random
## link colour, as the armory sells, free like the rest.
## States (owner, M75 review): PROTOTYPE a heart (Tuning.card_shop_heart_price), a weapon
## (card_shop_weapon_price) and the SELL kiosk; 1.0 also a Booster-style bullet-mod card for the
## gun in hand (card_shop_mod_price) and a reroll of the weapon and the card
## (card_shop_reroll_price), every price card_shop_discount lower; OVERCLOCKED everything in the
## shop is free (each kiosk still sells once; selling still pays).
## M77d EVOLVED (Evolve overclocked): one free item restocks after every room cleared: the first
## sold-out kiosk in kiosk order (heart, weapon, mod; a weapon or a mod is drawn again on
## pick_rng) is back, free (price 0 whatever the state) until it is bought. Nothing sold out:
## nothing restocks. A small lime sign over the player (the kiosk stamps when the shop is on screen).
## M80 PAY TO WIN (Bank in a touching bay): the Shop sells on the Bank's credit: an item costs
## the wallet down to 0 and the rest goes on the Bank's debt (Bank.borrow, up to
## Tuning.card_credit_limit owed in all). The spark runs from this module to the Bank.

const KINDS: Array[String] = ["heart", "weapon", "mod", "reroll", "sell"]

var bought: Array[String] = []   ## what was bought, in order ("heart", "weapon:laser", "mod:pierce", "reroll")
var denied := 0
var stalls: ShopStalls           ## the room's tail and racks (null: not in the shop room)
var panel: ShopPanel             ## M117.6: the dialogue while it is up (null: closed)
var deny_at := -100000       ## msec
var selling := {}            ## the chip on the SELL kiosk: {bay, id, state}; M75b a weapon: {gun (its slot), id, rank} ({} none)
var dragging := {}           ## the chip under the mouse: {bay, id, state, at (art px of the room)}
var sales: Array[String] = []   ## what was sold, "id:state" (M75b a weapon: "gun:id:rank")
var refusals := 0            ## M75b: the last weapon refused
var restocks := 0            ## M77d: items restocked free after a room cleared (evolved)
var _sell_from := -1         ## E's last loaded bay (the next E loads the one after; GUN: the gun in hand)
var _loaded_near := false    ## the chip was loaded with the player at the tail (walking away gives it back)
var spins := 0               ## M117.6: slot machine spins this run (HIGH ROLLER / CHEATER)
var slot_paid := 0           ## ...bits it paid out
var caught := 0              ## ...CHEATER: times security came
var last_spin := {}          ## ...the last spin: {reels, pay ("heart": a heart), mode, at (msec), due (game time), settled}
var spill := 0               ## M117.6.1: bits still to fly out of the machine (the pickups' cap holds them back)
var spilled := 0             ## ...bits it has thrown onto the floor this run
var _spill_n := 0            ## ...the throws so far (each lands on its own spot of the fan)
var _spill_cd := 0           ## ...physics frames to the next throw
var links_bought := 0        ## M117.6.1: LINK LV UPs bought (overclocked)


const GUN := 100             ## M75b: E's load order puts the gun in hand after the last bay
const PAUSE := &"card_shop"  ## M117.6: the run waits under the dialogue
const SEVEN := 1             ## M117.6: KitCard.sym's symbols (as the Gold module's reel)
const HEART := 3
const SKULL := 4


func _memo() -> Dictionary:
	if not game.memo.has(id):
		game.memo[id] = {}
	return game.memo[id]


## The shop room of this stage (-1: none).
func room_index() -> int:
	return int(_memo().get("room", -1))


func on_slot() -> void:
	_ensure()
	if game.stage != null and not game.terminal.is_open and game.current == room_index():
		_open()


func on_eject() -> void:
	_settle()
	close_panel()
	_give_back()
	_close()
	_mark(StageRoom.NORMAL)   # the room stays empty, but it is no shop on the map any more


func on_room_entered(room: StageRoom) -> void:
	_settle()
	_spill_away()
	close_panel()
	_give_back()
	_ensure()
	if room.index == room_index():
		_open()
	else:
		_close()


## This stage's shop room, chosen once (the room's fight goes; its art is baked again).
func _ensure() -> void:
	if game.stage == null:
		return
	if _memo().has("room"):
		_mark(StageRoom.SHOP)   # slotted again in the same stage
		return
	var fresh: Array[int] = []
	var any: Array[int] = []
	var plain_fresh: Array[int] = []   # M145.2: rooms that carry no module offer still to come...
	var plain_any: Array[int] = []
	for r in game.stage.rooms:
		if r.kind != StageRoom.NORMAL or r.index == game.current:
			continue
		if game.sealed_room(r):
			continue   # M147: the corridor wing's classic room is visited but out of reach
		any.append(r.index)
		var carrier := r.offer and not r.carry_done and not r.cleared
		if not carrier:
			plain_any.append(r.index)
		if not r.visited:
			fresh.append(r.index)
			if not carrier:
				plain_fresh.append(r.index)
	# ...first: the shop never eats a carrier's offer while another room can take it (one draw either way).
	var pool := plain_fresh if not plain_fresh.is_empty() else (plain_any if not plain_any.is_empty() else (fresh if not fresh.is_empty() else any))
	var roll := RunState.pick_rng.randi_range(0, 9999)
	if pool.is_empty():
		_memo()["room"] = -1
		return
	var r := game.stage.rooms[pool[roll % pool.size()]]
	_memo()["room"] = r.index
	r.kind = StageRoom.SHOP
	r.spawns = []
	r.blocks = []
	r.props = []
	r.cleared = true
	game.room_view.unbake(r.index)
	game.room_view.bake(r)
	game.hud.forget_map()
	_memo()["weapon"] = _draw_weapon()
	_memo()["mod"] = _draw_mod()
	_memo()["link"] = _draw_link()
	_memo()["sold"] = {}


## M77d evolved: a room cleared restocks one sold-out item, free.
func on_room_cleared(_room: StageRoom) -> void:
	if not evolved() or room_index() < 0 or not _memo().has("sold"):
		return
	var sold_map := _memo()["sold"] as Dictionary
	for kind: String in ["heart", "weapon", "mod", "link"]:
		if not (kind in kinds()) or not bool(sold_map.get(kind, false)):
			continue
		sold_map.erase(kind)
		if kind == "weapon":
			_memo()["weapon"] = _draw_weapon()
		elif kind == "mod":
			_memo()["mod"] = _draw_mod()
		elif kind == "link":
			_memo()["link"] = _draw_link()   # M117.6.1: a restock draws its chance again
		(_memo().get_or_add("free", {}) as Dictionary)[kind] = true
		restocks += 1
		if is_instance_valid(stalls):
			stalls.bought_at = Time.get_ticks_msec()
			stalls.queue_redraw()
		evo_sign()
		return


## True when kiosk `kind` holds a restocked free item (evolved).
func free_item(kind: String) -> bool:
	return bool((_memo().get("free", {}) as Dictionary).get(kind, false))


## The shop room's kind on the map (the minimap is drawn again when it changes).
func _mark(kind: String) -> void:
	var i := room_index()
	if game.stage == null or i < 0 or i >= game.stage.rooms.size() or game.stage.rooms[i].kind == kind:
		return
	game.stage.rooms[i].kind = kind
	game.hud.forget_map()


## M77: by rarity (CardGuns.draw on pick_rng; a reroll never deals the same gun again).
func _draw_weapon() -> String:
	return CardGuns.draw(game, RunState.pick_rng, Tuning.card_rarity_weights, [String(_memo().get("weapon", ""))])


## M117.6.1: an overclocked stock's LINK LV UP: a link tag, or "" (none this time). One pick_rng draw
## (only with the Shop overclocked): under Tuning.card_shop_link_chance, a link colour by it.
func _draw_link() -> String:
	if state < OVERCLOCKED:
		return ""
	var names: Array[String] = []
	for row: Array in CardCombos.LINKS:
		names.append(String(row[0]))
	names.sort()
	var roll := RunState.pick_rng.randi_range(0, 9999)
	if roll % 100 >= roundi(Tuning.card_shop_link_chance * 100.0):
		return ""
	return names[(roll / 100) % names.size()]


func _draw_mod() -> String:
	var pool: Array[String] = []
	for m: String in CardBullets.IDS:
		if m != String(_memo().get("mod", "")):
			pool.append(m)
	var roll := RunState.pick_rng.randi_range(0, 9999)
	return pool[roll % pool.size()]


func _open() -> void:
	if is_instance_valid(stalls):
		return
	stalls = ShopStalls.new()
	stalls.name = "Shop"
	stalls.shop = self
	game.world.add_child(stalls)


func tick(_delta: float) -> void:
	# A chip loaded at the tail goes back when the player walks away from it (one dropped there
	# with the mouse from afar waits: a click sells it, a right click takes it back).
	if not selling.is_empty() and _loaded_near and not near():
		_give_back()
	# M117.6: the reels have stopped: the spin pays.
	if spinning() and RunState.game_time >= float(last_spin["due"]):
		_settle()
	_spill_tick()


func _close() -> void:
	if is_instance_valid(stalls):
		stalls.queue_free()
	stalls = null


## The kiosks this state shows, left to right (SELL last).
func kinds() -> Array[String]:
	if state == PROTOTYPE:
		return ["heart", "weapon", "sell"] as Array[String]
	var out := KINDS.duplicate()
	if state >= OVERCLOCKED and String(_memo().get("link", "")) != "":
		out.insert(out.size() - 1, "link")   # M117.6.1: before SELL
	return out


func sold(kind: String) -> bool:
	return bool((_memo().get("sold", {}) as Dictionary).get(kind, false))


## What kiosk `kind` sells now ("" none: sold out or nothing left to sell).
func item(kind: String) -> String:
	match kind:
		"weapon":
			return String(_memo().get("weapon", ""))
		"mod":
			return String(_memo().get("mod", ""))
		"link":
			return String(_memo().get("link", ""))
		"sell":
			return String(selling.get("id", ""))
	return kind


func base_price(kind: String) -> int:
	match kind:
		"weapon":   # M77: by the gun's rarity (common: the plain price)
			var mult := Tuning.card_shop_weapon_rarity
			return roundi(Tuning.card_shop_weapon_price * mult[clampi(CardGuns.tier(String(_memo().get("weapon", ""))), 0, mult.size() - 1)])
		"mod":
			return Tuning.card_shop_mod_price
		"reroll":
			return Tuning.card_shop_reroll_price
		"link":
			return Tuning.card_term_link_price   # the armory's (only stocked overclocked: free)
	return Tuning.card_shop_heart_price


## The price now (0: free, overclocked). The SELL kiosk's is what the loaded chip pays.
func price(kind: String) -> int:
	if kind == "sell":
		if selling.has("gun"):
			return gun_price(String(selling["id"]), int(selling.get("rank", 1)))
		return sell_price(int(selling.get("state", 0))) if not selling.is_empty() else 0
	if state >= OVERCLOCKED or free_item(kind):
		return 0
	if state >= ONE:
		return roundi(base_price(kind) * (1.0 - Tuning.card_shop_discount))
	return base_price(kind)


## What a chip in state `st` sells for.
static func sell_price(st: int) -> int:
	return [Tuning.card_shop_sell_proto, Tuning.card_shop_sell_1, Tuning.card_shop_sell_oc][clampi(st, 0, 2)]


## M75b: what a weapon `gun` at `rank` sells for (its rarity's price, more a rank above 1).
static func gun_price(gun: String, rank: int) -> int:
	var tier := CardGuns.tier(gun)   # M77: the card run's rarity (legendary: the fused guns)
	return Tuning.card_shop_sell_gun[clampi(tier, 0, Tuning.card_shop_sell_gun.size() - 1)] + maxi(0, rank - 1) * Tuning.card_shop_sell_gun_rank


## True when `kind` can be bought now (bits, stock, a heart missing).
func can_buy(kind: String) -> bool:
	if kind == "sell":
		return not selling.is_empty()
	if sold(kind) or (kind != "heart" and kind != "reroll" and item(kind) == ""):
		return false
	if kind == "reroll" and sold("weapon") and sold("mod") and (state < OVERCLOCKED or sold("link") or item("link") == ""):
		return false   # M145.2: nothing left to redraw, so nothing to pay for
	if game.bits + credit() < price(kind):
		return false
	if kind == "weapon" and game.loadout().held(StringName(item(kind))) != null:
		return false
	if kind == "heart":
		var h := Component.find(game.player, Health) as Health
		return h != null and h.hp() < h.max_hp() - 0.001
	return true


## M117.6: where the tail stands out of its gland (art px of the room): the room's middle.
func tail_foot() -> Vector2i:
	return Vector2i((StageRoom.middle() / CardGame.WORLD_PX).round())


## M117.6: the tail's rect (art px of the room): what a dragged chip is dropped on, and clicked.
func sell_rect() -> Rect2:
	var f := Vector2(tail_foot())
	return Rect2(f + Vector2(-16, -64), Vector2(32, 72))


## M117.6: true while the player stands at the tail (E talks to it).
func near() -> bool:
	if not is_instance_valid(stalls) or not is_instance_valid(game.player) or tail_hidden():
		return false
	var p := game.player.global_position / CardGame.WORLD_PX
	return p.distance_to(Vector2(tail_foot())) <= Tuning.card_shop_reach


func on_action(action: StringName) -> void:
	if action != &"interact" or not is_instance_valid(stalls):
		return
	if near_slots():
		spin()
	elif near():
		open_panel()


# --- M117.6: the dialogue --------------------------------------------------------------------------

func panel_open() -> bool:
	return is_instance_valid(panel) and not panel.done


## E at the tail: the dialogue over the paused run (on SELL when a chip is loaded already).
func open_panel() -> bool:
	if panel_open() or not is_instance_valid(stalls) or tail_hidden():
		return false
	panel = ShopPanel.new()
	panel.name = "ShopPanel"
	panel.shop = self
	var room := Vector2(StageRoom.art_size())
	panel.position = (Vector2(game.room_at) + Vector2((room.x - KitShop.PANEL.x) / 2.0, room.y - KitShop.PANEL.y - 18.0)).round()
	panel.z_index = 54
	panel.closed.connect(close_panel)
	if not selling.is_empty():
		var list := sell_entries()
		var at := 0
		for i in list.size():
			var e: Dictionary = list[i]
			if (selling.has("gun") and e.has("gun") and int(e["gun"]) == int(selling["gun"])) or (selling.has("bay") and e.has("bay") and int(e["bay"]) == int(selling["bay"])):
				at = i
		panel.page = "sell"
		panel.sel = at
	game._ui.add_child(panel)
	RunState.set_pause(PAUSE, true)
	stalls.queue_redraw()   # its E cap goes (the tail waits with the run)
	return true


## The dialogue goes (Esc, a click on the room, leaving the room); a chip still on the counter goes
## back to its bay.
func close_panel() -> void:
	var was := is_instance_valid(panel)
	if was:
		panel.done = true
		panel.queue_free()
	panel = null
	if was:
		_give_back()
	RunState.set_pause(PAUSE, false)
	if is_instance_valid(stalls):
		stalls.queue_redraw()


## The SELL page's entries, in E's load order (load_next): the slotted chips but the Shop, bay by bay,
## then the guns (when more than one; never the Katana's blade): [{kind "chip" | "gun", bay | gun,
## item, tag, st | rank, pays}].
func sell_entries() -> Array:
	var out: Array = []
	for b in sellable():
		var m := game.card.at(b)
		out.append({"kind": "chip", "bay": b, "item": m.id, "tag": m.tag, "st": m.state, "pays": sell_price(m.state)})
	var lo := game.loadout()
	if lo.slots.size() > 1:
		for i in lo.slots.size():
			var w := lo.slots[i]
			if w == null or CardGuns.is_blade(w):
				continue
			out.append({"kind": "gun", "gun": i, "item": String(w.def.id), "rank": w.rank, "pays": gun_price(String(w.def.id), w.rank)})
	return out


## Buys `kind`. False (a red flash, a short "no") when it cannot be bought.
func buy(kind: String) -> bool:
	if not is_instance_valid(stalls) or not can_buy(kind):
		denied += 1
		deny_at = Time.get_ticks_msec()
		return false
	var cost := price(kind)
	if kind == "sell":
		return _sell()
	match kind:
		"heart":
			game.heal_heart()
		"weapon":
			# M77c (owner 2026-12-04): paid now, the gun drops on the floor (as the armory's do); E
			# there takes it, or swaps it with the gun in hand. No "which slot" panel. M117.6: it drops
			# below the tail, out of its reach (E there takes the gun, not the dialogue).
			var gun := item(kind)
			var px := CardGame.WORLD_PX
			var foot := Vector2(tail_foot())
			game.floor_guns.place(gun, game.current, game.free_spot((foot + Vector2(0, Tuning.card_shop_reach + 30.0)) * px), (foot + Vector2(0, -40)) * px)
		"mod":
			var w := game.loadout().current()
			if w == null:
				return false
			var bo := game.card.module("booster")
			CardBullets.give(w, item(kind), false, int(bo.call(&"mod_room")) if bo != null else 1)
			game.mod_fx(game.player.global_position, game.loadout().active)
		"reroll":
			for k: String in ["weapon", "mod"]:
				if not sold(k):
					_memo()[k] = _draw_weapon() if k == "weapon" else _draw_mod()
			if state >= OVERCLOCKED and not sold("link"):
				_memo()["link"] = _draw_link()   # M117.6.1: a fresh stock, a fresh chance
		"link":
			var tag := item(kind)
			game.card.link_extra[tag] = float(game.card.link_extra.get(tag, 0.0)) + Tuning.card_term_link_step
			game.buff_bar.extras = game.card.link_extra
			game.buff_bar.refresh(tag)
			links_bought += 1
			game.perch.say("%s LV UP!" % tag, KitArt.BLOB_HAPPY)
	_paid(kind, cost)
	return true


## M80 PAY TO WIN: bits the Bank lends now (0: no credit line).
func credit() -> int:
	var bank := game.card.module("bank")
	return int(bank.call(&"credit")) if bank != null else 0


func _paid(kind: String, cost: int) -> void:
	var short := cost - game.bits
	if short > 0:
		# M80 PAY TO WIN: the wallet goes to 0, the rest is the Bank's debt (can_buy checked the credit).
		game.card.module("bank").call(&"borrow", short)
		cost = game.bits
		game.combo_fired(CardCombos.PAY_TO_WIN, id)
	game.bits -= cost
	if kind != "reroll":
		(_memo()["sold"] as Dictionary)[kind] = true
		(_memo().get("free", {}) as Dictionary).erase(kind)   # M77d: a restocked free item is bought
	bought.append(kind if kind == "heart" or kind == "reroll" else "%s:%s" % [kind, item(kind)])
	if is_instance_valid(stalls):
		if kind != "reroll":
			stalls.bought_at = Time.get_ticks_msec()   # the tail nods (M117.6.1: no wash; a reroll, nothing)
		stalls.queue_redraw()


# --- selling -------------------------------------------------------------------------------------

## The bays whose chip the shop buys (all slotted modules but the Shop), in bay order.
func sellable() -> Array[int]:
	var out: Array[int] = []
	for i in game.card.slots.size():
		var m := game.card.at(i)
		if m != null and m != self:
			out.append(i)
	return out


## The next slotted chip goes onto the counter (M117.6: E on the SELL page with nothing to sell
## gives its cue); M75b after the last bay, the gun in hand (when another weapon stays), then the
## first bay again.
func load_next() -> bool:
	var order := sellable()
	if game.loadout().slots.size() > 1:
		order.append(GUN)
	if order.is_empty() or not is_instance_valid(stalls):
		if game.loadout().slots.size() <= 1 and is_instance_valid(stalls):
			_refuse_last_gun()
		else:
			denied += 1
			deny_at = Time.get_ticks_msec()
		return false
	var pick := order[0]
	for b in order:
		if b > _sell_from:
			pick = b
			break
	if pick == GUN:
		return load_gun(game.loadout().active)
	return load_bay(pick)


## M75b: weapon slot `slot` goes onto the SELL kiosk (nothing is paid yet). The last weapon is
## refused with a small cue.
func load_gun(slot: int) -> bool:
	var lo := game.loadout()
	if not is_instance_valid(stalls) or slot < 0 or slot >= lo.slots.size():
		return false
	if lo.slots.size() <= 1 or CardGuns.is_blade(lo.slots[slot]):   # M108: the Katana's blade is the module's, never sold
		_refuse_last_gun()
		return false
	_give_back()
	var w := lo.slots[slot]
	selling = {"gun": slot, "id": String(w.def.id), "rank": w.rank}
	_sell_from = GUN
	_loaded_near = near()
	if is_instance_valid(stalls):
		stalls.queue_redraw()
	return true


func _refuse_last_gun() -> void:
	denied += 1
	deny_at = Time.get_ticks_msec()
	refusals += 1
	game.sound.play(&"fountain_no")
	game.perch.say("KEEP ONE GUN.", KitArt.BLOB_THINKING)


## Bay `bay`'s chip goes onto the SELL kiosk (its bay shows empty; nothing is paid yet).
func load_bay(bay: int) -> bool:
	var m := game.card.at(bay)
	if m == null or m == self or not is_instance_valid(stalls):
		return false
	_give_back()
	selling = {"bay": bay, "id": m.id, "state": m.state}
	_sell_from = bay
	_loaded_near = near()
	game.tower.hold_bay = bay
	return true


## The loaded chip back to its bay, unsold.
func _give_back() -> void:
	if selling.is_empty() and dragging.is_empty():
		return
	selling = {}
	dragging = {}
	if game.tower != null:
		game.tower.hold_bay = -1
	if is_instance_valid(stalls):
		stalls.queue_redraw()


func _sell() -> bool:
	if selling.has("gun"):
		return _sell_gun()
	var bay := int(selling["bay"])
	var m := game.card.at(bay)
	if m == null or m.id != String(selling["id"]):
		_give_back()
		return false
	var pay := sell_price(m.state)
	sales.append("%s:%d" % [m.id, m.state])
	selling = {}
	game.tower.hold_bay = -1
	game.card.eject(bay)   # gone for good: no chip on the floor
	game.bits += pay
	if is_instance_valid(stalls):
		stalls.bought_at = Time.get_ticks_msec()
		stalls.queue_redraw()
	return true


## M75b: the loaded weapon goes for bits (refused, and given back, if it is the last one now).
func _sell_gun() -> bool:
	var lo := game.loadout()
	var slot := int(selling["gun"])
	if slot >= lo.slots.size() or String(lo.slots[slot].def.id) != String(selling["id"]):
		_give_back()
		return false
	if lo.slots.size() <= 1:
		_give_back()
		_refuse_last_gun()
		return false
	var pay := gun_price(String(selling["id"]), lo.slots[slot].rank)
	sales.append("gun:%s:%d" % [selling["id"], lo.slots[slot].rank])
	selling = {}
	lo.remove_slot(slot)
	game.bits += pay
	if is_instance_valid(stalls):
		stalls.bought_at = Time.get_ticks_msec()
		stalls.queue_redraw()
	return true


## The mouse in the shop room (`ui`: art px of the frame, `at`: of the room). A press on a bay
## takes its chip, the release over the SELL kiosk loads it, a click on the loaded kiosk sells,
## a right click gives it back. True when the event was the shop's.
func mouse(event: InputEvent, ui: Vector2, at: Vector2) -> bool:
	if not is_instance_valid(stalls) or tail_hidden():
		return false
	var kiosk := sell_rect()   # M117.6: the tail takes what is dropped on it, and a click sells
	if event is InputEventMouseMotion:
		if not dragging.is_empty():
			dragging["at"] = at
			stalls.queue_redraw()
		return false
	if not (event is InputEventMouseButton):
		return false
	var b := event as InputEventMouseButton
	if b.button_index == MOUSE_BUTTON_RIGHT and b.pressed and not (selling.is_empty() and dragging.is_empty()):
		_give_back()
		return true
	if b.button_index != MOUSE_BUTTON_LEFT:
		return false
	if b.pressed:
		var bay := game.tower.bay_at(ui)
		if bay >= 0 and game.card.at(bay) != null and game.card.at(bay) != self:
			_give_back()
			dragging = {"bay": bay, "id": game.card.at(bay).id, "state": game.card.at(bay).state, "at": at}
			game.tower.hold_bay = bay
			return true
		var card := _card_at(ui)
		if card >= 0:
			_give_back()
			var w := game.loadout().slots[card]
			dragging = {"gun": card, "id": String(w.def.id), "rank": w.rank, "at": at}
			return true
		if not selling.is_empty() and kiosk.has_point(at):
			return buy("sell")
		return false
	if dragging.is_empty():
		return false
	var d := dragging
	dragging = {}
	if kiosk.has_point(at):
		if d.has("gun"):
			load_gun(int(d["gun"]))
			return true
		return load_bay(int(d["bay"]))
	game.tower.hold_bay = -1
	stalls.queue_redraw()
	return true


## M78a: a chip drag from the tower is called off (it was dropped on another bay: the drag-swap's).
func drop_drag() -> void:
	if dragging.is_empty() or not dragging.has("bay"):
		return
	dragging = {}
	game.tower.hold_bay = -1
	if is_instance_valid(stalls):
		stalls.queue_redraw()


## M75b: the weapon card under a tower point (-1: none).
func _card_at(ui: Vector2) -> int:
	for i in mini(game.tower.card_count(), game.loadout().slots.size()):
		if game.tower.card_rect(i).has_point(ui):
			return i
	return -1


func widget_state() -> Dictionary:
	var here := is_instance_valid(stalls)
	return {"open": here, "bought": bought.size() + sales.size(), "no": Time.get_ticks_msec() - deny_at < 400, "sale": state >= ONE,
		"free": state >= OVERCLOCKED, "off": roundi(Tuning.card_shop_discount * 100.0),
		"found": room_index() >= 0}


# --- M117.6: the slot machine (HIGH ROLLER, CHEATER) ------------------------------------------------

## This stage's machine: {wins (CHEATER's), sus (0..1), locked}.
func _slot_memo() -> Dictionary:
	return _memo().get_or_add("slots", {"wins": 0, "sus": 0.0, "locked": false}) as Dictionary


## "": no machine; "normal" (HIGH ROLLER: Shop + Gold) or "cheater" (CHEATER: Shop + Gold + Lucky 7).
func slot_mode() -> String:
	if game.card == null:
		return ""
	if game.card.has_combo(CardCombos.CHEATER):
		return "cheater"
	return "normal" if game.card.has_combo(CardCombos.HIGH_ROLLER) else ""


## The machine's top-left (art px of the room): three racks hung in the north wall, left of the north
## door's lane (StageGen.lane_cols), whatever doors the room has.
func slots_at() -> Vector2i:
	var x := StageGen.lane_cols().x * 16 - 12 - KitShop.MACHINE.x
	return Vector2i(maxi(18, x), 16)   # low enough that the frame's top bar never hides the gold caps


## The floor under the racks where E spins (art px of the room).
func slots_rect() -> Rect2:
	var at := Vector2(slots_at())
	return Rect2(at + Vector2(-6, 0), Vector2(KitShop.MACHINE.x + 12, KitShop.MACHINE.y + Tuning.card_shop_reach))


func near_slots() -> bool:
	if slot_mode() == "" or not is_instance_valid(stalls) or not is_instance_valid(game.player):
		return false
	return slots_rect().has_point(game.player.global_position / CardGame.WORLD_PX)


func slot_locked() -> bool:
	return bool(_slot_memo()["locked"])


## CHEATER's SUSPICION, 0..1 (full: caught).
func suspicion() -> float:
	return float(_slot_memo()["sus"])


func spinning() -> bool:
	return not last_spin.is_empty() and not bool(last_spin.get("settled", true))


## One spin: Tuning.card_slot_price bits now, the reels drawn now (loot_rng, through CardGame.luck_roll),
## the pay once they have stopped (_settle). False (a short "no") when there is no machine, it is
## locked or turning, or the wallet is short (no credit at the slots).
func spin() -> bool:
	var mode := slot_mode()
	if mode == "" or slot_locked() or spinning() or game.bits < Tuning.card_slot_price:
		denied += 1
		deny_at = Time.get_ticks_msec()
		game.sound.play(&"term_no")
		return false
	game.bits -= Tuning.card_slot_price
	spins += 1
	var reels: Array
	var pay: Variant = 0
	var at := (Vector2(slots_at()) + Vector2(KitShop.MACHINE.x / 2.0, 40.0)) * CardGame.WORLD_PX
	if mode == "cheater":
		# Rigged: three alike, never a skull (Lucky 7's own luck still applies to the draw).
		var sym := int(game.luck_roll(RunState.loot_rng, func(rng: RandomNumberGenerator) -> int: return _symbol(Tuning.card_cheat_weights, rng),
				func(v: Variant) -> float: return _worth(int(v)), SEVEN, null, at))
		reels = [sym, sym, sym]
		var wins := int(_slot_memo()["wins"])
		if sym == HEART:
			pay = "heart"
		else:
			pay = roundi(Tuning.card_slot_pay[sym] * (1.0 + Tuning.card_cheat_grow * wins))
		_slot_memo()["wins"] = wins + 1
		_slot_memo()["sus"] = minf(1.0, suspicion() + Tuning.card_cheat_suspicion)
	else:
		reels = game.luck_roll(RunState.loot_rng, func(rng: RandomNumberGenerator) -> Array:
				return [_symbol(Tuning.card_slot_weights, rng), _symbol(Tuning.card_slot_weights, rng), _symbol(Tuning.card_slot_weights, rng)],
				func(v: Variant) -> float: return _line_worth(v as Array), [SEVEN, SEVEN, SEVEN], null, at)
		pay = line_pay(reels)
	last_spin = {"reels": reels, "pay": pay, "mode": mode, "at": Time.get_ticks_msec(), "due": RunState.game_time + Tuning.card_slot_spin, "settled": false}
	game.sound.play(&"reel_tick")
	if is_instance_valid(stalls):
		stalls.queue_redraw()
	return true


## What a line of three pays on HIGH ROLLER: a skull anywhere nothing, three alike card_slot_pay
## (three hearts: "heart"), two alike card_slot_pair, else nothing.
static func line_pay(reels: Array) -> Variant:
	var a := int(reels[0])
	var b := int(reels[1])
	var c := int(reels[2])
	if SKULL in [a, b, c]:
		return 0
	if a == b and b == c:
		return "heart" if a == HEART else Tuning.card_slot_pay[a]
	if a == b or b == c or a == c:
		return Tuning.card_slot_pair
	return 0


static func _worth(sym: int) -> float:
	return 0.0 if sym == SKULL else (30.0 if sym == HEART else float(Tuning.card_slot_pay[sym]))


static func _line_worth(reels: Array) -> float:
	var p: Variant = line_pay(reels)
	return 30.0 if p is String else float(p)


## A symbol drawn on `rng` by `weights` (KitCard.sym order).
static func _symbol(weights: Array[int], rng: RandomNumberGenerator) -> int:
	var total := 0
	for w in weights:
		total += w
	var r := rng.randi_range(0, maxi(0, total - 1))
	for i in weights.size():
		r -= weights[i]
		if r < 0:
			return i
	return 0


## The reels have stopped: the pay drops on the floor under the machine (bits like any pickup; a heart
## heals). Out of the room (the player left mid-spin), the bits go straight to the wallet.
## CHEATER's full meter calls security and locks the machine for the stage.
func _settle() -> void:
	if not spinning():
		return
	last_spin["settled"] = true
	var pay: Variant = last_spin["pay"]
	var here := is_instance_valid(stalls) and game.current == room_index()
	if pay is String:
		game.heal_heart()
		game.sound.play(&"reel_heart")
	elif int(pay) > 0:
		slot_paid += int(pay)
		game.sound.play(&"reel_seven" if int(last_spin["reels"][0]) == SEVEN and int(pay) >= Tuning.card_slot_pay[SEVEN] else &"reel_coin")
		# M117.6.1 (owner): the bits fly out onto the floor (tick throws them); never the wallet.
		spill += int(pay)
		if not here:
			_spill_away()
	else:
		game.sound.play(&"reel_skull")
	if String(last_spin["mode"]) == "cheater" and suspicion() >= 0.999 and not slot_locked():
		_get_caught()


## CHEATER, caught: the machine locks for the rest of the stage and security comes in: the stage's
## common enemies (Tuning.card_cheat_security), at the room's far corners. They pay no bits. No draw.
func _get_caught() -> void:
	_slot_memo()["locked"] = true
	_slot_memo()["caught_ms"] = Time.get_ticks_msec()   # the tail's retract and the alarm start here
	caught += 1
	game.perch.say("CHEATER DETECTED. SECURITY!", KitArt.BLOB_SURPRISED)
	game.sound.play(&"term_no")
	if not is_instance_valid(stalls) or game.stage == null or game.current != room_index():
		return   # M145.2: settled after the player left: security never walks into the next room
	var ids := security_ids()
	var spots := security_spots()
	for i in Tuning.card_cheat_security:
		var foe := CardFoes.spawn(ids[i % ids.size()], spots[i % spots.size()], game.stage.stage_no)
		if foe != null:
			foe.set_meta(&"card_security", true)
			foe.set_meta(CardFoes.SHARE, 0.0)


## The stage's common kinds, in room order (first seen first): what security is made of.
func security_ids() -> Array[String]:
	var out: Array[String] = []
	if game.stage != null:
		for r in game.stage.rooms:
			for s: Array in r.spawns:
				var id := String(s[0])
				if id in ["boss", "installer", StageRoom.ELITE] or id in CardFoes.PAIR_ELITES or id in out:
					continue
				out.append(id)
	if out.is_empty():
		out.append(CardFoes.IDS[0])
	return out


## Where security comes in (world px): the room's four floor corners, farthest from the player first.
func security_spots() -> Array[Vector2]:
	var c := StageRoom.cols
	var r := StageRoom.rows
	var out: Array[Vector2] = []
	for t: Vector2i in [Vector2i(3, 4), Vector2i(c - 4, 4), Vector2i(3, r - 4), Vector2i(c - 4, r - 4)]:
		out.append(StageRoom.tile_center(t.x, t.y))
	var p := game.player.global_position if is_instance_valid(game.player) else StageRoom.middle()
	out.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.distance_squared_to(p) > b.distance_squared_to(p))
	return out


## What ShopStalls draws of the machine: {mode, reels, spinning, t (s since the spin), pay, msg,
## caught, price} ({} no machine). M117.6.1: no suspicion in it (it stays hidden).
func slot_view() -> Dictionary:
	var mode := slot_mode()
	if mode == "":
		return {}
	var t := 99.0 if last_spin.is_empty() else (Time.get_ticks_msec() - int(last_spin["at"])) / 1000.0
	var turning := spinning() and t < Tuning.card_slot_spin + 0.5
	var pay: Variant = last_spin.get("pay", 0)
	var msg := ""
	if slot_locked():
		msg = "CHEATER DETECTED"
	elif not last_spin.is_empty() and not turning and t < Tuning.card_slot_spin + 1.6:
		msg = "+1 HEART" if pay is String else ("+%d" % int(pay) if int(pay) > 0 else "")
	return {"mode": mode, "reels": last_spin.get("reels", [0, 2, 3]), "spinning": turning, "t": t,
		"pay": 1 if pay is String else int(pay), "msg": msg, "caught": slot_locked(), "price": Tuning.card_slot_price}


# --- M117.6.1: caught (the alarm, the tail hidden) and the bits spilling ---------------------------

## Caught cheating this stage: the tail is down in its gland (no dialogue, no selling).
func tail_hidden() -> bool:
	return slot_locked()


## 0..1: how far the tail has sunk (0.6 s after the catch; 1: gone).
func tail_sink() -> float:
	if not tail_hidden():
		return 0.0
	return clampf((Time.get_ticks_msec() - int(_slot_memo().get("caught_ms", 0))) / 600.0, 0.0, 1.0)


## The alarm runs while security lives in the shop room.
func alarm_on() -> bool:
	if not tail_hidden() or not is_instance_valid(stalls):
		return false
	for e in game.get_tree().get_nodes_in_group(&"enemy"):
		if e.has_meta(&"card_security") and not e.is_queued_for_deletion():
			return true
	return false


## The machine's mouth (world px): where the bits fly out of, under the racks.
func spill_from() -> Vector2:
	return (Vector2(slots_at()) + Vector2(KitShop.RACKS_W / 2.0, KitShop.TAG.end.y)) * CardGame.WORLD_PX


## M117.6c (owner: "bits should come out of the machine, not from the text under"): throw `n` leaves
## from one of the three racks' reel windows in turn (world px), never from the tag or the message.
func rack_mouth(n: int) -> Vector2:
	var at := Vector2(slots_at()) + Vector2(KitShop.RACK_STEP * (n % 3) + KitShop.RACK.x / 2.0, KitShop.RACK.y * 0.45)
	return at * CardGame.WORLD_PX


## Where throw `n` lands (world px): scattered over a half disc in front of the machine, 28 to 96
## art px out. No draw.
func spill_spot(n: int) -> Vector2:
	var a := PI * (0.06 + 0.88 * fmod(n * 0.618034 + 0.31, 1.0))   # an even scatter (two low-discrepancy sequences)
	var r := 28.0 + 68.0 * sqrt(fmod(n * 0.754878 + 0.17, 1.0))
	var at := spill_from() + Vector2(cos(a), sin(a) * 0.8) * r * CardGame.WORLD_PX
	var inside := StageRoom.floor_rect().grow(-14.0)
	return at.clamp(inside.position, inside.end)


## A bit or two a few frames: each one a pickup thrown out of the machine in an arc. Under the
## pickups' cap (a few kept free) the rest waits in the machine until bits are picked up.
func _spill_tick() -> void:
	if spill <= 0:
		return
	if not is_instance_valid(stalls) or game.current != room_index():
		_spill_away()
		return
	_spill_cd -= 1
	if _spill_cd > 0:
		return
	_spill_cd = 2
	for i in 2:
		if spill <= 0 or RunState.count(&"pickup") + RunState.pending_count(&"pickup") >= Tuning.hard_max_pickups - 6:
			return
		_throw_bit()


func _throw_bit() -> void:
	var from := rack_mouth(_spill_n)
	var to := spill_spot(_spill_n)
	_spill_n += 1
	spill -= 1
	spilled += 1
	game._serial += 1
	var p := RunState.spawn(CardGame.PICKUP_SCENE, from, {&"pickup_kind": &"gem", &"serial": game._serial, &"weapon_id": CardGame.BIT}) as Node2D
	if p == null:
		spill += 1   # refused (the cap): it waits in the machine
		spilled -= 1
		return
	p.set_meta(&"card_room", [game.stage_no, game.current])
	var hop := 18.0 + float((_spill_n * 7) % 14)
	var tw := game.get_tree().create_tween()
	tw.set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	tw.tween_method(_arc.bind(weakref(p), from, to, hop), 0.0, 1.0, 0.42)   # weak: a bit picked up mid-air is gone
	if spilled % 4 == 1:
		game.sound.play(&"reel_coin")


## A thrown bit's flight: `u` 0..1 from the machine's mouth to its spot, `hop` art px high.
func _arc(u: float, ref: WeakRef, from: Vector2, to: Vector2, hop: float) -> void:
	var p := ref.get_ref() as Node2D
	if p != null and not p.is_queued_for_deletion():
		p.position = from.lerp(to, u) + Vector2(0, -hop * CardGame.WORLD_PX * 4.0 * u * (1.0 - u))


## The player left the shop room with bits still in the machine: they lie on its floor anyway (the
## room's floor memory, where they would have landed), never in the wallet.
func _spill_away() -> void:
	if spill <= 0 or room_index() < 0:
		return
	var kept: Array = game.floor_items.get_or_add(room_index(), [])
	while spill > 0:
		game._serial += 1
		kept.append({"kind": &"gem", "id": CardGame.BIT, "value": 1, "serial": game._serial, "age": 0.0, "at": spill_spot(_spill_n)})
		_spill_n += 1
		spill -= 1
		spilled += 1
