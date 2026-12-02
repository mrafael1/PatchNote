class_name Tower
extends Node2D
## M71a (PLAN 0.16): the machine's left tower on screen (art px; the game scales this node):
## the kit's fixed tower art, the live board's lights and the two weapon cards, read from the
## player's Loadout (which gun, its rank, which one is in hand). The Game Card's four bays are
## empty in M71a: M71b's widgets and chips land on KitTower.mount_rect / bay_rect.

var loadout: Loadout
var height := 300   ## the art frame's height (the game sets it before the tower enters the tree)
var _base: Texture2D
var _tick := -1


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_base = KitArt.tex_of("tower|base|%d" % height, func() -> KitBuf: return KitTower.base(height))


## The parts a test (and M71b) can ask for: the weapon card slots and the four bays.
func card_count() -> int:
	return KitTower.CARD_X.size()


func bay_count() -> int:
	return KitTower.UNITS


## What a card slot shows: {id, active, rank} or {} when the slot is empty.
func card(i: int) -> Dictionary:
	if loadout == null or i < 0 or i >= loadout.slots.size():
		return {}
	var w := loadout.slots[i]
	return {"id": String(w.def.id), "active": i == loadout.active, "rank": w.rank}


func _process(_delta: float) -> void:
	var t := int(RunState.real_time() * 8.0)
	if t != _tick:
		_tick = t
		queue_redraw()


func _draw() -> void:
	draw_texture(_base, Vector2.ZERO)
	var t := RunState.real_time()
	for q: Array in KitTower.lights(t):
		draw_rect(Rect2(q[0], q[1], q[2], q[3]), q[4])
	# The held card first, the card in hand on top (its ring overlaps its neighbour).
	for pass_active: bool in [false, true]:
		for i in card_count():
			var c := card(i)
			if c.is_empty() or bool(c["active"]) != pass_active:
				continue
			var id: String = c["id"]
			var active: bool = c["active"]
			var rounds := 6 if id == "pistol" else 4
			var bob := active and (int(t * 2.0) % 2) == 1
			var tex := KitArt.tex_of("card|%s|%d|%d|%d|%d" % [id, int(active), i, int(c["rank"]), int(bob)], func() -> KitBuf:
				return KitTower.weapon_card(id, active, i + 1, int(c["rank"]), rounds, rounds, bob))
			draw_texture(tex, Vector2(KitTower.CARD_X[i] - KitTower.CARD_PAD.x, KitTower.CARD_Y - KitTower.CARD_PAD.y))
