class_name CardTerminal
extends Node2D
## M71c (PLAN 0.16.6): the diagnostic terminal, the screen between two stages (art px; its
## origin is the game view's top-left, right of the tower). Bits buy: one rank for either held
## weapon (Tuning.card_term_rank_price times its rank, never past the rank cap), a heart
## (Tuning.card_term_heal_price, while one is missing), the one module in the socket
## (Tuning.card_term_module_price; drawn from RunState.pick_rng among the modules not slotted;
## on a full card the swap opens and the bits go when a bay is chosen). DEPLOY leaves for the
## next stage (M73: after the last one, Tuning.card_stages, the run ends there).
## Keys: up / down (W / S) and Enter (Space, E) or 1-5; the mouse hovers and clicks.
## Reusable per stage: open() reads the run as it is. The game owns the pause.

signal deployed

## M71c.1: no text line: a buy sends bits flying from the count to what was bought; a price
## that is too high flashes the count red.
const FLY := 0.32
const DENY := 0.35
## The weapons the "add weapon" row may sell (the Booster's pool).
const POOL: Array[String] = ["laser", "launcher", "pistol", "revolver", "shotgun"]

var game: CardGame
var is_open := false
var sel := 0
var module_id := ""          ## the module in the socket ("" none)
var module_sold := false
var stage_no := 1
var bought: Array[String] = []   ## what was bought, in order ("rank:pistol", "heal", "module:gold")
var size := Vector2i(432, 300)
var weapon_id := ""          ## the weapon the "add weapon" row sells while slot 2 is empty
var _happy := false
var _deny_at := -100000
var _fly_at := -100000
var _fly_to := Vector2.ZERO
var _tex: Texture2D
var _key := ""
var _opened := 0


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	process_mode = Node.PROCESS_MODE_ALWAYS
	z_index = 12
	visible = false


## Opens on the run as it is. The module in the socket: one draw from `rng`, whatever the card holds.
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
	# The weapon on sale while a slot is empty: the same draw picks it (no second draw), among
	# the pool's weapons the hand does not hold, ids in String order.
	var guns: Array[String] = []
	for id in POOL:
		if game.loadout().held(StringName(id)) == null:
			guns.append(id)
	weapon_id = guns[(roll / 7) % guns.size()] if not guns.is_empty() else ""
	sel = 0
	_happy = false
	is_open = true
	visible = true
	_opened = Time.get_ticks_msec()
	queue_redraw()


func close() -> void:
	is_open = false
	visible = false


## A rank's price for a weapon (-1: it is at the cap).
static func rank_price(w: Weapon, cap: int) -> int:
	if w == null or (cap > 0 and w.rank >= cap):
		return -1
	return Tuning.card_term_rank_price * maxi(1, w.rank)


func _cap() -> int:
	var lo := game.loadout()
	return lo.rank_cap if lo.rank_cap > 0 else Loadout.MAX_RANK


func _health() -> Health:
	return Component.find(game.player, Health) as Health


## The rows of the CRT, as KitTerm reads them: a rank per held weapon, then the heart.
func rows() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var lo := game.loadout()
	for w in lo.slots:
		var price := rank_price(w, _cap())
		out.append({"kind": "rank", "gun": String(w.def.id), "name": String(w.def.id), "rank": w.rank, "cap": _cap(), "price": price,
			"can": price >= 0 and game.bits >= price})
	if not lo.hand_full() and weapon_id != "" and lo.held(StringName(weapon_id)) == null:
		out.append({"kind": "weapon", "gun": weapon_id, "price": Tuning.card_term_weapon_price, "can": game.bits >= Tuning.card_term_weapon_price})
	var h := _health()
	var missing := roundi(h.max_hp()) - ceili(h.hp() - 0.001)
	out.append({"kind": "heal", "hearts": ceili(h.hp() - 0.001), "max": roundi(h.max_hp()), "price": Tuning.card_term_heal_price if missing > 0 else -1,
		"can": missing > 0 and game.bits >= Tuning.card_term_heal_price})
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


## Buys item `i` (or deploys). False when it cannot be bought: too dear, at the cap, sold.
func buy(i: int) -> bool:
	if not is_open or game == null:
		return false
	var list := rows()
	if i == deploy_index():
		deployed.emit()
		return true
	if i == module_index():
		return _buy_module()
	if i < 0 or i >= list.size():
		return false
	var r := list[i]
	if not bool(r["can"]):
		if int(r["price"]) >= 0:
			_deny_at = Time.get_ticks_msec()
		queue_redraw()
		return false
	var price := int(r["price"])
	_spend_to(i)
	if String(r["kind"]) == "weapon":
		if not game.loadout().give(StringName(weapon_id), 1):
			return false
		game.bits -= price
		bought.append("weapon:%s" % weapon_id)
		game.tower.stamp(game.loadout().slots.size() - 1)
	elif String(r["kind"]) == "rank":
		var w := game.loadout().slots[i]
		if not game.loadout().upgrade(w.def.id):
			return false
		game.bits -= price
		bought.append("rank:%s" % w.def.id)
		game.tower.stamp(i)
	else:
		game.heal_heart()
		game.bits -= price
		bought.append("heal")
	_happy = true
	queue_redraw()
	return true


## The bits fly from the count to item `i`.
func _spend_to(i: int) -> void:
	_fly_at = Time.get_ticks_msec()
	var r := item_rect(i)
	_fly_to = Vector2(r.end.x - 30, r.get_center().y) if i < rows().size() else r.get_center()


func denied() -> bool:
	return (Time.get_ticks_msec() - _deny_at) / 1000.0 < DENY


func spending() -> bool:
	return (Time.get_ticks_msec() - _fly_at) / 1000.0 < FLY


func _buy_module() -> bool:
	var st := module_state()
	if st.is_empty() or module_sold or not bool(st["can"]) or game.card.has(module_id):
		if not st.is_empty() and not module_sold:
			_deny_at = Time.get_ticks_msec()
		queue_redraw()
		return false
	if game.card.full():
		game.offer_from_terminal(module_id)   # the swap: the bits go when a bay is chosen
		return true
	game.tower.fly_from = Vector2(position) + Vector2(KitTerm.chip_at(size.x, size.y))
	var ok := game.card.slot_in(module_id)
	game.tower.fly_from = Vector2.ZERO
	if ok:
		module_paid()
	return ok


## The socket's module went onto the card: the bits go.
func module_paid() -> void:
	game.bits -= Tuning.card_term_module_price
	bought.append("module:%s" % module_id)
	_spend_to(module_index())
	module_sold = true
	_happy = true
	queue_redraw()


func item_rect(i: int) -> Rect2:
	return Rect2(KitTerm.item_rect(size.x, size.y, i, rows().size()))


## The cursor moved to `p` (this node's art px).
func hover(p: Vector2) -> void:
	for i in count():
		if item_rect(i).has_point(p) and sel != i:
			sel = i
			queue_redraw()


func click(p: Vector2) -> bool:
	for i in count():
		if item_rect(i).has_point(p):
			sel = i
			return buy(i)
	return false


func key(event: InputEventKey) -> bool:
	var n := count()
	match event.keycode:
		KEY_UP, KEY_W, KEY_LEFT, KEY_A:
			sel = posmod(sel - 1, n)
		KEY_DOWN, KEY_S, KEY_RIGHT, KEY_D, KEY_TAB:
			sel = posmod(sel + 1, n)
		KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_E:
			buy(sel)
		_:
			var i := event.keycode - KEY_1
			if i < 0 or i >= n:
				return false
			sel = i
			buy(i)
	queue_redraw()
	return true


func _process(_delta: float) -> void:
	if is_open:
		queue_redraw()


func _draw() -> void:
	if not is_open or game == null:
		return
	var st := {"bits": game.bits, "rows": rows(), "module": module_state(), "sel": sel, "stage_no": stage_no, "deny": denied(),
		"last": stage_no >= Tuning.card_stages}
	var key_s := str(st) + str(size)
	if key_s != _key:
		_key = key_s
		_tex = KitTerm.screen(size.x, size.y, st).texture()
	draw_texture(_tex, Vector2.ZERO)
	# What moves: the scan beam on the pad, the player in it, the mascot watching, the module
	# floating beside the computer, the bits of a buy.
	var k := int(Time.get_ticks_msec() / 125.0)
	var plain := SaveGame.reduce_flashing()
	var pad := Vector2(KitTerm.pad_at(size.x, size.y))
	var hero := KitArt.tex("player", KitArt.ANIM_PLAYER["idle"][(k >> 2) % 2])
	draw_texture(hero, pad + Vector2(-roundf(hero.get_width() / 2.0), -hero.get_height() + 2))
	if not plain:
		draw_rect(Rect2(pad.x - 17, pad.y - 30, 34, 30), KitArt.alpha(KitArt.c("mint", 3), 0.2))
		draw_rect(Rect2(pad.x - 17, pad.y - 30 + (k * 2) % 28, 34, 1), KitArt.alpha(KitArt.c("mint", 4), 0.7))
	var blob := KitArt.tex("blob", KitArt.BLOB_HAPPY if _happy else KitArt.BLOB_THINKING)
	draw_texture(blob, Vector2(KitTerm.crt_rect(size.x, size.y).end.x + 20, size.y - 14 - blob.get_height() + (1 if k % 4 == 3 else 0)))
	if module_id != "" and not module_sold:
		var id := module_id
		var chip := KitArt.tex_of("termchip|" + id, func() -> KitBuf: return KitCard.chip(id, CardModules.tag_of(id)).outlined(KitArt.ink()))
		var bob := 0.0 if plain else roundf(sin(Time.get_ticks_msec() / 320.0) * 2.0)
		draw_texture(chip, Vector2(KitTerm.chip_at(size.x, size.y)) + Vector2(-1, -1 + bob))
	# M71c.2: modules a purchase pushed off the card lie on the floor here.
	var lying := game.drops_in(CardGame.TERMINAL_ROOM)
	for j in lying.size():
		var did := String(lying[j]["id"])
		var dt := KitArt.tex_of("chip|%s" % did, func() -> KitBuf: return KitCard.chip(did, CardModules.tag_of(did)).outlined(KitArt.ink()))
		var dp := Vector2(pad.x + 60 + j * 30, pad.y - 4)
		var sh := KitArt.shadow_tex(18, 4)
		draw_texture(sh, dp + Vector2(-sh.get_width() / 2.0, -2))
		draw_texture(dt, dp + Vector2(-dt.get_width() / 2.0, -dt.get_height() - 4 - (0 if plain else int(k / 2) % 2)))
	if spending() and not plain:
		var from := Vector2(KitTerm.bits_at(size.x, size.y)) + Vector2(4, 4)
		var bit := KitArt.tex("bit", 0)
		for j in 5:
			var u := clampf(((Time.get_ticks_msec() - _fly_at) / 1000.0 - j * 0.03) / (FLY - 0.12), 0.0, 1.0)
			if u <= 0.0 or u >= 1.0:
				continue
			var p := from.lerp(_fly_to, u * u) + Vector2(0, -sin(u * PI) * (8.0 + j * 2.0))
			draw_texture(bit, p.round())
