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
var stalls: ShopStalls
var deny_at := -100000       ## msec
var selling := {}            ## the chip on the SELL kiosk: {bay, id, state}; M75b a weapon: {gun (its slot), id, rank} ({} none)
var dragging := {}           ## the chip under the mouse: {bay, id, state, at (art px of the room)}
var sales: Array[String] = []   ## what was sold, "id:state" (M75b a weapon: "gun:id:rank")
var refusals := 0            ## M75b: the last weapon refused
var restocks := 0            ## M77d: items restocked free after a room cleared (evolved)
var _sell_from := -1         ## E's last loaded bay (the next E loads the one after; GUN: the gun in hand)
var _loaded_near := false    ## the chip was loaded with the player under the kiosk (walking away gives it back)


const GUN := 100             ## M75b: E's load order puts the gun in hand after the last bay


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
	_give_back()
	_close()
	_mark(StageRoom.NORMAL)   # the room stays empty, but it is no shop on the map any more


func on_room_entered(room: StageRoom) -> void:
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
	for r in game.stage.rooms:
		if r.kind != StageRoom.NORMAL or r.index == game.current:
			continue
		any.append(r.index)
		if not r.visited:
			fresh.append(r.index)
	var pool := fresh if not fresh.is_empty() else any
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
	_memo()["sold"] = {}


## M77d evolved: a room cleared restocks one sold-out item, free.
func on_room_cleared(_room: StageRoom) -> void:
	if not evolved() or room_index() < 0 or not _memo().has("sold"):
		return
	var sold_map := _memo()["sold"] as Dictionary
	for kind: String in ["heart", "weapon", "mod"]:
		if not (kind in kinds()) or not bool(sold_map.get(kind, false)):
			continue
		sold_map.erase(kind)
		if kind == "weapon":
			_memo()["weapon"] = _draw_weapon()
		elif kind == "mod":
			_memo()["mod"] = _draw_mod()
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
	# A chip loaded from under the SELL kiosk goes back when the player walks away from it (one
	# dropped there with the mouse from afar waits: a click sells it, a right click takes it back).
	var here := near() == kinds().find("sell")
	if not selling.is_empty() and _loaded_near and not here:
		_give_back()


func _close() -> void:
	if is_instance_valid(stalls):
		stalls.queue_free()
	stalls = null


## The kiosks this state shows, left to right (SELL last).
func kinds() -> Array[String]:
	if state == PROTOTYPE:
		return ["heart", "weapon", "sell"] as Array[String]
	return KINDS.duplicate()


func sold(kind: String) -> bool:
	return bool((_memo().get("sold", {}) as Dictionary).get(kind, false))


## What kiosk `kind` sells now ("" none: sold out or nothing left to sell).
func item(kind: String) -> String:
	match kind:
		"weapon":
			return String(_memo().get("weapon", ""))
		"mod":
			return String(_memo().get("mod", ""))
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
	if game.bits + credit() < price(kind):
		return false
	if kind == "weapon" and game.loadout().held(StringName(item(kind))) != null:
		return false
	if kind == "heart":
		var h := Component.find(game.player, Health) as Health
		return h != null and h.hp() < h.max_hp() - 0.001
	return true


## The kiosk the player stands under (-1 none), an index into kinds().
func near() -> int:
	if not is_instance_valid(stalls) or not is_instance_valid(game.player):
		return -1
	var p := game.player.global_position / CardGame.WORLD_PX
	var list := kinds()
	var best := -1
	var best_d := INF
	for i in list.size():
		var r := ShopStalls.kiosk_rect(i, list.size())
		if p.x < r.position.x - 6.0 or p.x > r.end.x + 6.0 or p.y < r.position.y + 10.0 or p.y > r.end.y + Tuning.card_shop_reach:
			continue
		var d := absf(p.x - r.get_center().x)
		if d < best_d:
			best_d = d
			best = i
	return best


func on_action(action: StringName) -> void:
	if action != &"interact":
		return
	var i := near()
	if i < 0:
		return
	if kinds()[i] == "sell" and selling.is_empty():
		load_next()
		return
	buy(kinds()[i])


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
			# M77c (owner 2026-12-04): paid now, the gun drops on the floor under its kiosk (as the
			# armory's do); E there takes it, or swaps it with the gun in hand. No "which slot" panel.
			var gun := item(kind)
			var r := ShopStalls.kiosk_rect(kinds().find(kind), kinds().size())
			var px := CardGame.WORLD_PX
			game.floor_guns.place(gun, game.current, game.free_spot(Vector2(r.get_center().x, r.end.y + 34.0) * px), r.get_center() * px)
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
		stalls.bought_at = Time.get_ticks_msec()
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


## E under the SELL kiosk with nothing on it: the next slotted chip goes onto it; M75b after the
## last bay, the gun in hand (when another weapon stays), then the first bay again.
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
	_loaded_near = near() == kinds().find("sell")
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
	_loaded_near = near() == kinds().find("sell")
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
	if not is_instance_valid(stalls):
		return false
	var si := kinds().find("sell")
	var kiosk := ShopStalls.kiosk_rect(si, kinds().size()).grow(6.0)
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
