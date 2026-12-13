class_name OfferView
extends Node2D
## M71b / M71b.1 / M71b.2 (PLAN 0.16): the AI's offer in the room (art px; its origin is the chip's
## spot on the floor): the module's chip floating over its shadow at its own size,
## and the E key cap that pops over the chip when the player is close. M74f (owner): the mascot no
## longer hops in beside it; it stays on its ledge and says the line from there. M75 (owner,
## M74f play): the mascot THROWS the chip from its ledge: it flies in an arc to its spot
## (THROW s), bounces once (BOUNCE s) and settles into its float. Nothing waits for it (the
## chip can be taken at any time); under reduce_flashing it is simply there. Presentation
## only: the game decides the offer and takes it.

const LINE_TIME := 2.5
const MASCOT_DX := 34       ## art px from the chip to the mascot: two tiles, a clear one between them
const CHIP_SCALE := 1.0
const THROW := 0.5           ## the arc from the ledge, real seconds
const BOUNCE := 0.2          ## then one bounce
const ARC := 46.0            ## art px: the arc's height over the straight line
const HOP := 7.0             ## the bounce's height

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


## Seconds since the offer showed.
func age() -> float:
	return (Time.get_ticks_msec() - _t0) / 1000.0


## True once the thrown chip lies at its spot (always under reduce_flashing).
func landed() -> bool:
	return SaveGame.reduce_flashing() or age() >= THROW + BOUNCE


## The thrown chip's offset from its resting place now (ZERO once landed): the arc from the
## ledge (`from`), then the bounce.
func throw_offset() -> Vector2:
	if landed():
		return Vector2.ZERO
	var t := age()
	if t < THROW:
		var u := t / THROW
		var start := from + Vector2(0, -10)
		return start.lerp(Vector2.ZERO, u) + Vector2(0, -sin(u * PI) * ARC)
	var b := (t - THROW) / BOUNCE
	return Vector2(0, -sin(b * PI) * HOP)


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
	var tag := CardModules.tag_of(id) if not CardOffers.is_upgrade(offer) else "MOVE"
	var k := int(Time.get_ticks_msec() / 125.0)
	# The chip: a gentle float over its shadow, its tag's glow under it.
	var bob := [0, 1, 2, 2, 2, 1, 0, 0][k % 8] as int if landed() else 0
	var chip: Texture2D
	if CardOffers.is_upgrade(offer):
		# M85: the UPGRADE chip (no module): its own art, its glow lime (MOVE's ramp).
		tag = "MOVE"
		chip = KitArt.tex_of("chip|@upgrade", func() -> KitBuf: return KitCard.upgrade_chip().outlined(KitArt.ink()))
	else:
		chip = KitArt.tex_of("chip|%s" % id, func() -> KitBuf: return KitCard.chip(id, tag).outlined(KitArt.ink()))
	var cs := chip.get_size() * CHIP_SCALE
	var fly := throw_offset().round()
	# The shadow waits on the landing spot and grows as the chip comes down.
	var u := 1.0 if landed() else clampf(age() / THROW, 0.0, 1.0)
	var shadow := KitArt.shadow_tex(roundi(lerpf(4.0, 18.0 - bob * 2, u)), 4)
	draw_texture(shadow, Vector2(-shadow.get_width() / 2.0, -2))
	if landed() and CardOffers.is_upgrade(offer):
		var glow: Color = KitCard.tag_ramp(tag)[3]
		draw_rect(Rect2(-5 + bob, 0, 10 - bob * 2, 1), glow)
	var top := -cs.y - 6 - bob
	if not CardOffers.is_upgrade(offer):
		ChipDrop.edge_glow(self, id, Rect2(Vector2(-cs.x / 2.0, top) + fly, cs), float(CHIP_SCALE))
	draw_texture_rect(chip, Rect2(Vector2(-cs.x / 2.0, top) + fly, cs), false)
	if not CardOffers.is_upgrade(offer):
		# M95.2: a module's teeth colours on the chip's top and bottom borders (no bar on the floor).
		ChipDrop.edge_pips(self, id, Rect2(Vector2(-cs.x / 2.0, top) + fly, cs), float(CHIP_SCALE))
	chip_top = top + fly.y
	# M74f (owner): no mascot here any more: it stays on its ledge and says the line from there.
	if cap_shown():
		# The key pops in (no pop under reduce_flashing).
		var since := (Time.get_ticks_msec() - _near0) / 1000.0
		var pop := 0 if SaveGame.reduce_flashing() or since > 0.18 else (3 if since < 0.06 else (-2 if since < 0.12 else 1))
		var lit := k % 4 < 2
		var cap := KitArt.tex_of("keycap|%s|%d" % [KitCard.use_key, int(lit)], func() -> KitBuf: return KitCard.key_buf(KitCard.use_key, lit))
		draw_texture(cap, Vector2(-5, top - 15 + pop))
