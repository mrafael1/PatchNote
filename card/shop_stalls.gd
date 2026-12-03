class_name ShopStalls
extends Node2D
## M75: the Shop module's kiosks in its room: small free-standing machines on the floor in a row
## across the upper half of the room (KitMods2.kiosk: the armory's screen, its weapon card
## drawing, its heart, its dice and its price pills at a smaller scale). They have no collision
## body: the player walks through them and nothing blocks a door. The kiosk the player stands
## under wears the armory's white brackets; E buys it (the module hears the press). A purchase
## flashes the kiosk; a refused one turns its price red a moment. The SELL kiosk (last) shows
## the chip loaded on it and what it pays; a chip dragged from the tower follows the mouse.

const W := 40                ## a kiosk, art px
const H := 46
const TOP := 44              ## its top, art px from the room's top (the HUD's strip stays clear)
const GAP := 18              ## between two kiosks beside the door's lane
const LANE := 44             ## the middle kept free under the north door

var shop: CardModule
var bought_at := -100000     ## msec
var _key := ""


## Kiosk `i` of `n` (art px of the room): left of the door's lane, then right of it.
static func kiosk_rect(i: int, n: int) -> Rect2:
	var mid := StageRoom.art_size().x / 2.0
	var left := (n + 1) / 2
	var x := 0.0
	if i < left:
		x = mid - LANE / 2.0 - (left - i) * (W + GAP) + GAP
	else:
		x = mid + LANE / 2.0 + (i - left) * (W + GAP)
	return Rect2(roundf(x), TOP, W, H)


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	process_mode = Node.PROCESS_MODE_PAUSABLE
	z_index = -5


## What kiosk `i` shows: plain values for KitMods2.kiosk.
func view(i: int) -> Dictionary:
	var list: Array = shop.call(&"kinds")
	var kind := String(list[i])
	var now := Time.get_ticks_msec()
	return {"kind": kind, "item": String(shop.call(&"item", kind)), "price": int(shop.call(&"price", kind)), "can": bool(shop.call(&"can_buy", kind)),
		"sold": bool(shop.call(&"sold", kind)), "near": int(shop.call(&"near")) == i,
		"st": int((shop.get(&"selling") as Dictionary).get("state", 0)) if kind == "sell" else 0,
		"gun": kind == "sell" and (shop.get(&"selling") as Dictionary).has("gun"),
		"tag": CardModules.tag_of(String(shop.call(&"item", kind))) if kind == "sell" else "",
		"no": int(shop.call(&"near")) == i and now - int(shop.get(&"deny_at")) < 400,
		"flash": now - bought_at < 250 and not SaveGame.reduce_flashing()}


func _process(_delta: float) -> void:
	if shop == null:
		return
	var key := ""
	var list: Array = shop.call(&"kinds")
	for i in list.size():
		key += str(view(i))
	key += str(shop.get(&"state")) + str(shop.get(&"dragging"))
	if key != _key:
		_key = key
		queue_redraw()


func _draw() -> void:
	if shop == null:
		return
	var px := CardGame.WORLD_PX
	var list: Array = shop.call(&"kinds")
	for i in list.size():
		var v := view(i)
		var r := kiosk_rect(i, list.size())
		var tex := KitArt.tex_of("kiosk|%s" % str(v), func() -> KitBuf: return KitMods2.kiosk(v))
		var shadow := KitArt.shadow_tex(W + 4, 5)
		draw_texture_rect(shadow, Rect2((r.position + Vector2(-2, H - 3)) * px, Vector2(W + 4, 5) * px), false)
		draw_texture_rect(tex, Rect2(r.position * px - Vector2(2, 2) * px, tex.get_size() * px), false)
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
