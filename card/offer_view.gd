class_name OfferView
extends Node2D
## M71b / M71b.1 / M71b.2 (PLAN 0.16): the AI's offer in the room (art px; its origin is the chip's
## spot on the floor): the module's chip floating over its shadow at its own size,
## the mascot beside it, and the E key cap that pops over the chip when the player is close.
## No words but one short line as the mascot hops in. Presentation only: the game decides the
## offer and takes it.

const LINE_TIME := 2.5
const MASCOT_DX := 34       ## art px from the chip to the mascot: two tiles, a clear one between them
const CHIP_SCALE := 1.0

var offer := {}              ## {id, flavour, line} ({}: nothing shown)
var from := Vector2.ZERO     ## the ledge, relative to this node (the trail starts there)
var near := false:           ## the player is close enough to take it (the key cap shows)
	set(v):
		if v and not near:
			_near0 = Time.get_ticks_msec()
		near = v
var full := false            ## the swap is open: the mascot asks which one goes
var _t0 := 0
var _near0 := 0
var chip_top := 0.0          ## the chip's top above the spot, art px (the flight to the bay starts there)


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	process_mode = Node.PROCESS_MODE_ALWAYS
	z_index = 5


func show_offer(p_offer: Dictionary) -> void:
	offer = p_offer
	near = false
	_t0 = Time.get_ticks_msec()
	visible = not offer.is_empty()
	queue_redraw()


## True while the key cap is drawn.
func cap_shown() -> bool:
	return near and not offer.is_empty() and not full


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
	var mascot := Vector2(MASCOT_DX, 2)
	if age < LINE_TIME:
		for q: Array in KitCard.hop_trail(Vector2i(mascot - from)):
			draw_rect(Rect2(from.x + q[0], from.y + q[1], q[2], q[3]), q[4])
	# The chip: a gentle float over its shadow, its tag's glow under it.
	var bob := [0, 1, 2, 2, 2, 1, 0, 0][k % 8] as int
	var chip := KitArt.tex_of("chip|%s" % id, func() -> KitBuf: return KitCard.chip(id, tag).outlined(KitArt.ink()))
	var cs := chip.get_size() * CHIP_SCALE
	var shadow := KitArt.shadow_tex(18 - bob * 2, 4)
	draw_texture(shadow, Vector2(-shadow.get_width() / 2.0, -2))
	var glow: Color = KitCard.tag_ramp(tag)[3]
	draw_rect(Rect2(-5 + bob, 0, 10 - bob * 2, 1), glow)
	var top := -cs.y - 6 - bob
	draw_texture_rect(chip, Rect2(Vector2(-cs.x / 2.0, top), cs), false)
	chip_top = top
	# The mascot beside it.
	var blob := KitArt.tex("blob", KitArt.BLOB_THINKING if full else KitArt.BLOB_HAPPY)
	var bs := blob.get_size()
	var ms := KitArt.shadow_tex(20, 5)
	draw_texture(ms, mascot + Vector2(-ms.get_width() / 2.0, -3))
	draw_texture(blob, mascot + Vector2(-roundf(bs.x / 2.0), -bs.y + 1 + (1 if k % 4 == 3 else 0)))
	var said := CardOffers.FULL if full else (String(offer.get("line", "")) if age < LINE_TIME else "")
	if said != "":
		var bubble := KitArt.tex_of("bubble|" + said, func() -> KitBuf: return KitProps.bubble(said, 12, 8))
		draw_texture(bubble, mascot + Vector2(-8, -bs.y - bubble.get_height() + 2))
	if cap_shown():
		# The key pops in (no pop under reduce_flashing).
		var since := (Time.get_ticks_msec() - _near0) / 1000.0
		var pop := 0 if SaveGame.reduce_flashing() or since > 0.18 else (3 if since < 0.06 else (-2 if since < 0.12 else 1))
		var lit := k % 4 < 2
		var cap := KitArt.tex_of("keycap|E|%d" % int(lit), func() -> KitBuf: return KitCard.key_buf("E", lit))
		draw_texture(cap, Vector2(-5, top - 15 + pop))
