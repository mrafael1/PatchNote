class_name OfferView
extends Node2D
## M71b (PLAN 0.16): the AI's offer in the room (art px; its origin is the offer's spot, the
## mascot's feet): the mascot off its ledge, the chip beside it, the module's name card, one
## short line in a bubble and the key that takes it, with the hop's trail from the ledge.
## Presentation only: the game decides the offer and takes it.

var offer := {}              ## {id, flavour, line} ({}: nothing shown)
var from := Vector2.ZERO     ## the ledge, relative to this node (the trail starts there)
var near := false            ## the player is close enough to take it (the key cap lights)
var pair := false            ## taking it would make a pair
var full := false            ## the card is full: the line asks which one goes
var _t0 := 0


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	process_mode = Node.PROCESS_MODE_ALWAYS
	z_index = 5


func show_offer(p_offer: Dictionary) -> void:
	offer = p_offer
	_t0 = Time.get_ticks_msec()
	visible = not offer.is_empty()
	queue_redraw()


func _process(_delta: float) -> void:
	if visible:
		queue_redraw()


func _draw() -> void:
	if offer.is_empty():
		return
	var id: String = offer["id"]
	var tag := CardModules.tag_of(id)
	var age := (Time.get_ticks_msec() - _t0) / 1000.0
	var k := int(Time.get_ticks_msec() / 125.0)
	if age < 2.5:
		for q: Array in KitCard.hop_trail(Vector2i(-from)):
			draw_rect(Rect2(from.x + q[0], from.y + q[1], q[2], q[3]), q[4])
	var blob := KitArt.tex("blob", KitArt.BLOB_HAPPY if not full else KitArt.BLOB_THINKING)
	var bs := blob.get_size()
	var bob := 1 if k % 4 == 3 else 0
	var shadow := KitArt.shadow_tex(20, 5)
	draw_texture(shadow, Vector2(-shadow.get_width() / 2.0, -3))
	draw_texture(blob, Vector2(-roundf(bs.x / 2.0), -bs.y + 1 + bob))
	var chip_bob := 1 if k % 4 < 2 else 0
	var chip := KitArt.tex_of("offered|%s|%d" % [id, chip_bob], func() -> KitBuf: return KitCard.offered_chip(id, tag, chip_bob))
	draw_texture(chip, Vector2(-bs.x / 2.0 - 30, -30))
	var with_pair := pair
	var title := CardModules.title_of(id)
	var card := KitArt.tex_of("name|%s|%d" % [id, int(with_pair)], func() -> KitBuf: return KitCard.name_card(title, tag, with_pair))
	draw_texture(card, Vector2(bs.x / 2.0 + 6, -22))
	var said: String = CardOffers.FULL if full else String(offer["line"])
	var bubble := KitArt.tex_of("bubble|" + said, func() -> KitBuf: return KitProps.bubble(said, 12, 8))
	draw_texture(bubble, Vector2(-14, -bs.y - bubble.get_height() + 2))
	var lit := near and k % 2 == 0
	var cap := KitArt.tex_of("keycap|E|%d" % int(lit), func() -> KitBuf: return KitCard.key_buf("E", lit))
	draw_texture(cap, Vector2(bs.x / 2.0 + 8 + card.get_width(), -18))
