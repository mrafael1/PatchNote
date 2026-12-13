class_name ShopStalls
extends Node2D
## M75: the Shop module's things in its room. M117.6 (mockup v36h, owner 2026-12-13): the kiosks are
## gone; the room holds one thing: the far end of the armory's cable serpent, a tail with a USB plug
## standing up out of a floor cable gland in the middle of the room (KitShop.tail / gland). It
## sways a little and leans toward the player when they are close; E there (an E cap over it)
## opens the dialogue (ShopPanel). It has no collision body: nothing blocks a door lane. A chip
## dragged from the tower onto the tail is loaded for sale: it floats over the tail with what it
## pays (a click on the tail sells it). A purchase nods the tail (M117.6.1: no white wash; a reroll,
## nothing).
## With HIGH ROLLER (Shop + Gold) three of the room's north wall racks wake up as a slot machine
## (KitShop.machine, its reels turning in their windows); CHEATER gilds the windows (its suspicion is
## never shown). Caught (M117.6.1): "CHEATER DETECTED", the racks go dark, the tail sinks into its
## gland, and while security lives the room's alarm lamps turn and a red wash pulses over the room
## (reduce_flashing: lamps lit, a steady red, no beams). The words under the racks ("+15") pop.
## Presentation only: it reads the module, real time for the sway and the reels.

const SWAY_MS := 1700.0              ## one sway, left and back
const LEAN_NEAR := 70.0              ## art px: closer than this, the tip leans toward the player

var shop: CardModule
var bought_at := -100000             ## msec
var _key := ""
var _strip: Texture2D
var _strip_cheat: Texture2D
var _alarm: Node2D


## The alarm's lamps on the walls (art px of the room, their top-left).
func lamp_spots() -> Array[Vector2]:
	var sz := Vector2(StageRoom.art_size())
	var at := Vector2(shop.call(&"slots_at")) if shop != null else Vector2(60, 16)
	return [Vector2(at.x - 16, 18), Vector2(StageGen.lane_cols().y * 16 + 40, 18), Vector2(3, sz.y * 0.3), Vector2(sz.x - 14, sz.y * 0.3),
		Vector2(3, sz.y * 0.78), Vector2(sz.x - 14, sz.y * 0.78)]


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	process_mode = Node.PROCESS_MODE_PAUSABLE
	z_index = -5


## The tail's pose now: [sway, lean] in whole px.
func pose() -> Vector2i:
	var sway := 0
	if not SaveGame.reduce_flashing():
		sway = roundi(sin(Time.get_ticks_msec() / SWAY_MS * TAU))
	var lean := 0
	var p := shop.get(&"game").get(&"player") as Node2D if shop != null else null
	if is_instance_valid(p):
		var d := p.global_position / CardGame.WORLD_PX - Vector2(shop.call(&"tail_foot"))
		if d.length() < LEAN_NEAR:
			lean = clampi(roundi(d.x / 10.0), -3, 3)
	return Vector2i(sway, lean)


func _process(_delta: float) -> void:
	if shop == null:
		return
	var key := str(pose()) + str(shop.call(&"near")) + str(shop.call(&"near_slots")) + str(shop.get(&"selling")) + str(shop.get(&"dragging"))
	key += str(shop.call(&"slot_view")) + str(Time.get_ticks_msec() - bought_at < 250) + str(shop.call(&"panel_open"))
	var sinking := bool(shop.call(&"tail_hidden")) and float(shop.call(&"tail_sink")) < 1.0
	if bool((shop.call(&"slot_view") as Dictionary).get("spinning", false)) or sinking or key != _key:
		_key = key
		queue_redraw()
	# The alarm: its own layer over the room (the wash, the lamps, their beams).
	var on := bool(shop.call(&"alarm_on"))
	if on and not is_instance_valid(_alarm):
		_alarm = Node2D.new()
		_alarm.name = "Alarm"
		_alarm.z_as_relative = false
		_alarm.z_index = 30
		_alarm.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_alarm.draw.connect(_draw_alarm)
		add_child(_alarm)
	elif not on and is_instance_valid(_alarm):
		_alarm.queue_free()
		_alarm = null
	if is_instance_valid(_alarm):
		_alarm.queue_redraw()


func alarm_shown() -> bool:
	return is_instance_valid(_alarm)


## The red over the room: a wash pulsing (steady under reduce_flashing), the lamps turning, a beam
## each sweeping round.
func _draw_alarm() -> void:
	var px := CardGame.WORLD_PX
	var calm := SaveGame.reduce_flashing()
	var t := RunState.real_time()
	var red := KitArt.c("red", 2)
	var a := 0.2 if calm else 0.12 + 0.16 * (0.5 + 0.5 * sin(t * TAU * 1.2))
	_alarm.draw_rect(Rect2(Vector2.ZERO, Vector2(StageRoom.art_size()) * px), KitArt.alpha(red, a))
	var spots := lamp_spots()
	for i in spots.size():
		var at: Vector2 = spots[i]
		var c := (at + Vector2(KitShop.LAMP) / 2.0) * px
		if not calm:
			var ang := t * 4.0 + i * 1.3
			var d := Vector2.RIGHT.rotated(ang) * 80.0 * px
			_alarm.draw_colored_polygon(PackedVector2Array([c, c + d.rotated(-0.22), c + d.rotated(0.22)]), KitArt.alpha(red, 0.16))
		var f := 0 if calm else int(t * 8.0 + i) % 4
		var lamp := KitArt.tex_of("shop_lamp|%d" % f, func() -> KitBuf: return KitShop.alarm_lamp(f, true))
		_alarm.draw_texture_rect(lamp, Rect2(at * px, lamp.get_size() * px), false)


func _draw() -> void:
	if shop == null:
		return
	var px := CardGame.WORLD_PX
	var foot: Vector2i = shop.call(&"tail_foot")
	# The gland, then the tail standing out of it.
	var gl := KitArt.tex_of("shop_gland", func() -> KitBuf: return KitShop.gland())
	draw_texture_rect(gl, Rect2((Vector2(foot) - KitShop.GLAND_C) * px, gl.get_size() * px), false)
	var p := pose()
	var dip := 2 if Time.get_ticks_msec() - bought_at < 250 else 0   # a sale's nod (no wash)
	var tl := KitArt.tex_of("shop_tail|%d|%d|%d" % [p.x, p.y, dip], func() -> KitBuf: return KitShop.tail(p.x, p.y, dip))
	var tail_at := Vector2(foot - KitShop.FOOT)
	# Caught: it sinks into the gland (the rows under the hole's middle are not drawn).
	var sink := roundi(float(shop.call(&"tail_sink")) * (KitShop.FOOT.y + 2))
	var rows := KitShop.FOOT.y + 1 - sink
	if rows > 0:
		draw_texture_rect_region(tl, Rect2((tail_at + Vector2(0, sink)) * px, Vector2(KitShop.TAIL.x, rows) * px), Rect2(0, 0, KitShop.TAIL.x, rows))
	var sel: Dictionary = shop.get(&"selling")
	if not sel.is_empty() and not shop.call(&"panel_open"):
		# A chip (or a gun) loaded for sale floats over the tail with what it pays.
		var id := String(sel["id"])
		var b: KitBuf
		if sel.has("gun"):
			b = KitMods2.gun_buf(id)
		else:
			b = KitCard.chip(id, CardModules.tag_of(id), int(sel.get("state", 0)))
		var tex := KitArt.tex_of("shop_load|%s|%s" % [id, str(sel.get("state", sel.get("rank", 0)))], func() -> KitBuf: return b.outlined(KitArt.ink()))
		var at := Vector2(foot.x - tex.get_size().x / 2.0, foot.y - 74 - tex.get_size().y).round()
		draw_texture_rect(tex, Rect2(at * px, tex.get_size() * px), false)
		var pays := int(shop.call(&"price", "sell"))
		var pill := KitArt.tex_of("shop_pays|%d" % pays, func() -> KitBuf:
			var g := KitBuf.new(34, 12)
			KitTerm.label_pill(g, 0, 0, 34, "+%d" % pays)
			return g)
		draw_texture_rect(pill, Rect2(Vector2(foot.x - 17, at.y + tex.get_size().y + 2) * px, pill.get_size() * px), false)
	elif bool(shop.call(&"near")) and not shop.call(&"panel_open"):
		var e := KitArt.tex_of("key_e", func() -> KitBuf: return KitMods4.key_e())
		draw_texture_rect(e, Rect2((tail_at + Vector2(KitShop.FOOT.x + p.x + p.y - 4, -15)) * px, e.get_size() * px), false)
	_draw_machine(px)
	var drag: Dictionary = shop.get(&"dragging")
	if not drag.is_empty():
		var id := String(drag["id"])
		var at: Vector2 = drag["at"]
		if drag.has("gun"):
			# M75b: a weapon card dragged from the tower: the gun follows the mouse.
			var gun := KitArt.tex_of("draggun|%s" % id, func() -> KitBuf: return KitMods2.gun_buf(id).outlined(KitArt.ink()))
			draw_texture_rect(gun, Rect2((at - gun.get_size() / 2.0).round() * px, gun.get_size() * px), false)
			return
		var st := int(drag["state"])
		var chip := KitArt.tex_of("dragchip|%s|%d" % [id, st], func() -> KitBuf: return KitCard.chip(id, CardModules.tag_of(id), st).outlined(KitArt.ink()))
		draw_texture_rect(chip, Rect2((at - Vector2(12, 14)).round() * px, chip.get_size() * px), false)


## HIGH ROLLER's racks in the north wall, their reels, the word over them, the E cap.
func _draw_machine(px: float) -> void:
	var v: Dictionary = shop.call(&"slot_view")
	if String(v.get("mode", "")) == "":
		return
	var at := Vector2(shop.call(&"slots_at"))
	var cheat := String(v["mode"]) == "cheater"
	var caught := bool(v.get("caught", false))
	var t := float(v.get("t", 99.0))
	var spinning := bool(v.get("spinning", false))
	var win := not spinning and t < 0.9 and int(v.get("pay", 0)) != 0 and not SaveGame.reduce_flashing() and fmod(t, 0.3) < 0.15
	var pulled := spinning and t < 0.22
	var price := int(v.get("price", 0))
	var body := KitArt.tex_of("shop_slots|%s|%s|%s|%s|%d" % [cheat, caught, pulled, win, price],
			func() -> KitBuf: return KitShop.machine(cheat, caught, pulled, win, price))
	draw_texture_rect(body, Rect2(at * px, body.get_size() * px), false)
	if _strip == null:
		_strip = KitArt.tex_of("shop_strip|false", func() -> KitBuf: return KitShop.strip(false))
		_strip_cheat = KitArt.tex_of("shop_strip|true", func() -> KitBuf: return KitShop.strip(true))
	var strip := _strip_cheat if cheat else _strip
	var reels: Array = v.get("reels", [0, 1, 2])
	var w := KitShop.WINDOW
	for r in 3:
		var wat := at + Vector2(r * KitShop.RACK_STEP + w.position.x, w.position.y)
		if caught:
			var dead := KitArt.tex_of("shop_dead_window", func() -> KitBuf: return KitShop.dead_window())
			draw_texture_rect(dead, Rect2(wat * px, dead.get_size() * px), false)
			continue
		var y := float(KitShop.strip_y(int(reels[r])))
		var stop := Tuning.card_slot_spin * (0.43 + 0.285 * r)
		if spinning and t < stop:
			y = fmod(t * 150.0 + r * 37.0, float(KitShop.SYM_H * KitShop.SYMS))
		var src := Rect2(0, floorf(y), w.size.x, w.size.y)
		draw_texture_rect_region(strip, Rect2(wat * px, Vector2(w.size) * px), src)
	# The word over the racks.
	var msg := String(v.get("msg", ""))
	if msg != "":
		var red := caught
		var tex := KitArt.tex_of("shop_msg|%s|%s" % [msg, red], func() -> KitBuf:
			var tw := KitArt.text_width(msg)
			var g := KitBuf.new(tw + 4, 11)
			g.rect(0, 0, g.w, g.h, KitArt.ink())
			KitArt.text(g, msg, 2, 1, KitArt.c("red", 3) if red else KitArt.c("gold", 4))
			return g)
		var rise := 0.0 if caught or SaveGame.reduce_flashing() else minf(2.0, floorf(t * 8.0))
		var mat := Vector2(at.x + KitShop.RACKS_W / 2.0 - tex.get_size().x / 2.0, at.y + KitShop.TAG.end.y + 2 + rise).round()
		draw_texture_rect(tex, Rect2(mat * px, tex.get_size() * px), false)
	elif bool(shop.call(&"near_slots")) and not caught:
		var e := KitArt.tex_of("key_e", func() -> KitBuf: return KitMods4.key_e())
		draw_texture_rect(e, Rect2((at + Vector2(KitShop.TAG.end.x + 3, KitShop.TAG.position.y - 1)) * px, e.get_size() * px), false)
