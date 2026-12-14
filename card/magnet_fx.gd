class_name MagnetFx
extends Node2D
## M130: what the Magnet module (mod_magnet.gd) shows in the room: SCRAPYARD's crate pieces flying to
## the player, and a small field spark on each enemy shot the 1.0 bend turns this tick (violet; mint
## when LIGHTNING ROD pulls it in). The pulled pickups draw themselves. Looks only: it reads the
## module's lists, draws pixels (KitMods5), changes nothing. Nothing blinks under reduce_flashing.

var magnet: CardModule


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	process_mode = Node.PROCESS_MODE_PAUSABLE
	z_index = 3


func _draw() -> void:
	if magnet == null:
		return
	var px := CardGame.WORLD_PX
	for pc: Dictionary in magnet.get(&"pieces"):
		var i := int(pc["i"]) % KitMods5.SCRAP_KINDS
		var tex := KitArt.tex_of("m130scrap|%d" % i, func() -> KitBuf: return KitMods5.scrap(i))
		var sz := tex.get_size() * px
		draw_texture_rect(tex, Rect2((Vector2(pc["at"]) / px).round() * px - (sz / 2.0 / px).round() * px, sz), false)
	if SaveGame.reduce_flashing():
		return
	var rod := bool(magnet.call(&"widget_state").get("rod", false))
	var spark := KitArt.tex_of("m130spark|%s" % rod, func() -> KitBuf: return KitMods5.spark(rod))
	var ss := spark.get_size() * px
	for at: Vector2 in magnet.get(&"sparks"):
		draw_texture_rect(spark, Rect2((at / px).round() * px - (ss / 2.0 / px).round() * px, ss), false)
