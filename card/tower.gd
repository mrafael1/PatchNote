class_name Tower
extends Node2D
## M71a / M71b (PLAN 0.16): the machine's left tower on screen (art px; the game scales this
## node): the kit's fixed tower art, the live board's lights, the two weapon cards read from the
## player's Loadout, and the Game Card: each slotted module's live widget on its mount, its
## chip in its bay, its traces lit in its tag's colour, the gold pair link and its "x2" tab
## between two modules of one tag. A module seats with a short animation (the chip drops in,
## the widget builds) and leaves with one (the chip pops, the widget powers down); under
## reduce_flashing both are skipped.

const IN_TIME := 0.5
const OUT_TIME := 0.35

var loadout: Loadout
var game_card: GameCard:
	set(v):
		game_card = v
		if game_card != null:
			game_card.slotted.connect(_on_slotted)
			game_card.ejected.connect(_on_ejected)
var height := 300   ## the art frame's height (the game sets it before the tower enters the tree)
## The swap: every bay is a target, `swap_sel` the chosen one (-1: no swap).
var swap_on := false
var swap_sel := -1
## M71b.1: the offered module while the player stands by its chip ("" none): the bay it would
## take is lit and its widget shows dimmed there (a full card: every bay could give way).
var preview := "":
	set(v):
		if v != preview:
			preview = v
			queue_redraw()
var _base: Texture2D
var _tick := -1
var _anims := {}     ## bay -> {out: {id, tag, state} or null, t0 (msec), into: bool}
var _widgets: Array[ImageTexture] = []


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	process_mode = Node.PROCESS_MODE_ALWAYS
	_base = KitArt.tex_of("tower|base|%d" % height, func() -> KitBuf: return KitTower.base(height))


## The parts a test can ask for: the weapon card slots and the four bays.
func card_count() -> int:
	return KitTower.CARD_X.size()


func bay_count() -> int:
	return KitTower.UNITS


## What a card slot shows: {id, active, rank, rounds, max_rounds} or {} when the slot is empty.
## max_rounds is 0 unless the weapon has a magazine (the Time-reload module): a plain tray.
func card(i: int) -> Dictionary:
	if loadout == null or i < 0 or i >= loadout.slots.size():
		return {}
	var w := loadout.slots[i]
	return {"id": String(w.def.id), "active": i == loadout.active, "rank": w.rank,
		"rounds": w.mag_left if w.has_magazine() else 0, "max_rounds": w.magazine()}


## The module id whose widget bay `i` shows now ("" none).
func widget_of(i: int) -> String:
	var m := game_card.at(i) if game_card != null else null
	return m.id if m != null else ""


## The bay under a point of the tower (art px), -1 none.
func bay_at(p: Vector2) -> int:
	if p.x < 0 or p.x >= KitTower.W:
		return -1
	for i in KitTower.UNITS:
		if p.y >= KitTower.unit_y(i) - 2 and p.y < KitTower.unit_y(i) + 50:
			return i
	return -1


func _on_slotted(index: int, _id: String) -> void:
	if SaveGame.reduce_flashing():
		_anims.erase(index)
		return
	var a: Dictionary = _anims.get(index, {})
	if a.has("out") and _elapsed(a) < OUT_TIME:
		a["into"] = true
	else:
		a = {"t0": Time.get_ticks_msec(), "into": true}
	_anims[index] = a


func _on_ejected(index: int, id: String) -> void:
	if SaveGame.reduce_flashing():
		_anims.erase(index)
		return
	_anims[index] = {"out": {"id": id, "tag": CardModules.tag_of(id)}, "t0": Time.get_ticks_msec(), "into": false}


static func _elapsed(a: Dictionary) -> float:
	return (Time.get_ticks_msec() - int(a["t0"])) / 1000.0


func _process(_delta: float) -> void:
	var t := int(Time.get_ticks_msec() / 66.0)
	if t != _tick:
		_tick = t
		queue_redraw()


func _draw() -> void:
	draw_texture(_base, Vector2.ZERO)
	var t := RunState.real_time()
	for q: Array in KitTower.lights(t):
		draw_rect(Rect2(q[0], q[1], q[2], q[3]), q[4])
	_draw_weapons(t)
	if game_card == null:
		return
	for i in mini(game_card.size(), KitTower.UNITS):
		_draw_unit(i, t)
	for p: Array in game_card.pairs():
		if maxi(p[0], p[1]) >= KitTower.UNITS:
			continue
		for q: Array in KitCard.pair_rects(KitTower.unit_y(p[0]), KitTower.unit_y(p[1]), t):
			draw_rect(Rect2(q[0], q[1], q[2], q[3]), q[4])
		var lit := int(t * 4.0) % 2 == 1
		draw_texture(KitArt.tex_of("pair_tab|%d" % int(lit), func() -> KitBuf: return KitCard.pair_tab(lit)),
				Vector2(82, KitTower.unit_y(p[0]) + 48))


func _draw_weapons(t: float) -> void:
	# The held card first, the card in hand on top (its ring overlaps its neighbour).
	for pass_active: bool in [false, true]:
		for i in card_count():
			var c := card(i)
			if c.is_empty() or bool(c["active"]) != pass_active:
				continue
			var id: String = c["id"]
			var active: bool = c["active"]
			var rounds: int = c["rounds"]
			var max_rounds: int = c["max_rounds"]
			var bob := active and (int(t * 2.0) % 2) == 1
			var tex := KitArt.tex_of("card|%s|%d|%d|%d|%d|%d|%d" % [id, int(active), i, int(c["rank"]), int(bob), rounds, max_rounds], func() -> KitBuf:
				return KitTower.weapon_card(id, active, i + 1, int(c["rank"]), rounds, max_rounds, bob))
			draw_texture(tex, Vector2(KitTower.CARD_X[i] - KitTower.CARD_PAD.x, KitTower.CARD_Y - KitTower.CARD_PAD.y))


## A bay's frame, cached (a texture made inside _draw would be freed before it is drawn).
static func _bay_tex(id: String, tag: String, n: int, lift: int, mark: String, blink: bool) -> Texture2D:
	return KitArt.tex_of("bay|%s|%d|%d|%s|%d" % [id, n, lift, mark, int(blink)], func() -> KitBuf:
		return KitCard.bay_with_chip(id, tag, n, lift, mark, blink))


func _draw_unit(i: int, t: float) -> void:
	var m := game_card.at(i)
	var a: Dictionary = _anims.get(i, {})
	var mount := KitTower.mount_rect(i)
	var bay := KitTower.bay_rect(i)
	var bay_at_px := Vector2(bay.position - KitCard.BAY_PAD)
	var mark := ""
	if swap_on:
		mark = "hl" if i == swap_sel else "swap"
	var blink := int(t * 3.0) % 2 == 1
	if mark == "" and preview != "" and game_card.full():
		mark = "swap"
	# Leaving: the old widget powers down, its chip pops out of the bay.
	if a.has("out") and _elapsed(a) < OUT_TIME:
		var old: Dictionary = a["out"]
		var u := _elapsed(a) / OUT_TIME
		var old_id: String = old["id"]
		draw_texture(KitArt.tex_of("off|%s" % old_id, func() -> KitBuf: return KitCard.widget_off(old_id, {}, false)), Vector2(mount.position))
		var lift := roundi(u * 8.0)
		draw_texture(_bay_tex(old_id, String(old["tag"]), i, lift, "", false), bay_at_px)
		return
	if m == null:
		_anims.erase(i)
		if preview != "" and not swap_on and i == game_card.free_slot():
			var pid := preview
			draw_texture(KitArt.tex_of("ghost|%s" % pid, func() -> KitBuf: return KitCard.widget_off(pid, {}, false)), Vector2(mount.position))
			draw_texture(_bay_tex(pid, CardModules.tag_of(pid), i, 4 if blink else 5, "hl", blink), bay_at_px)
			return
		if mark != "":
			draw_texture(_bay_tex("", "", i, 0, mark, blink), bay_at_px)
		return
	var since := _elapsed(a) - (OUT_TIME if a.has("out") else 0.0) if a.get("into", false) else IN_TIME
	if since >= IN_TIME:
		_anims.erase(i)
	var live := since >= 0.2
	# Its three traces, in its tag's colour once the chip is seated.
	if live:
		var col: Color = KitCard.tag_ramp(m.tag)[3]
		var wy := KitTower.unit_y(i)
		for k in 3:
			var tx := 67 + 6 + k * 7
			var ty := wy + 12 - k * 4
			draw_rect(Rect2(tx, ty, 1, wy + 16 - ty), col)
			draw_rect(Rect2(64, ty, tx - 64, 1), col)
			var length := (wy + 16 - ty) + (tx - 64)
			var ph := (int(t * 14.0) + k * 9) % (length + 10)
			if ph < wy + 16 - ty:
				draw_rect(Rect2(tx, wy + 15 - ph, 1, 2), Color.WHITE)
			elif ph < length:
				draw_rect(Rect2(tx - (ph - (wy + 16 - ty)) - 1, ty, 2, 1), Color.WHITE)
	# The widget: building from the top while it seats, live after.
	var lose := swap_on and i == swap_sel
	var buf := KitCard.widget_off(m.id, m.widget_state(), true) if lose else KitCard.widget(m.id, m.widget_state(), t)
	while _widgets.size() <= i:
		_widgets.append(null)
	if _widgets[i] == null:
		_widgets[i] = ImageTexture.create_from_image(buf.img)
	else:
		_widgets[i].update(buf.img)
	var rows := KitCard.WH if since >= IN_TIME else clampi(roundi((since - 0.15) / 0.3 * KitCard.WH), 0, KitCard.WH)
	if rows > 0:
		draw_texture_rect_region(_widgets[i], Rect2(mount.position, Vector2(KitCard.WW, rows)), Rect2(0, 0, KitCard.WW, rows))
	if since < IN_TIME and rows > 0 and rows < KitCard.WH:
		draw_rect(Rect2(mount.position.x, mount.position.y + rows, KitCard.WW, 1), Color.WHITE)
	var lift_in := 0 if since >= 0.2 else roundi((1.0 - since / 0.2) * 8.0)
	draw_texture(_bay_tex(m.id, m.tag, i, lift_in, mark, blink), bay_at_px)
