class_name OverheatFx
extends Node2D
## M132: what the Overheat module (mod_overheat.gd) shows in the room: the heat bar under the
## player's feet (only while there is heat; it blinks past 75%, steady under reduce_flashing; the
## half mark from 1.0), a burning shot's flame (RED HOT), the signs of a full bar ("OVERHEAT" when it
## costs a heart, "VENT" when it vents, "COOLED" on COOLANT's drink). Looks only: it reads the
## module and draws pixels (KitMods6); it changes nothing.

var overheat: CardModule
const BAR_Y := 40.0   ## world px under the player's middle (under the ring at its feet)


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	process_mode = Node.PROCESS_MODE_PAUSABLE
	z_index = 4


func _process(_delta: float) -> void:
	queue_redraw()


func _snap(at: Vector2, sz: Vector2) -> Rect2:
	var px := CardGame.WORLD_PX
	return Rect2((at / px).round() * px - (sz / 2.0 / px).round() * px, sz)


func _draw() -> void:
	if overheat == null or overheat.game == null:
		return
	var game := overheat.game
	var px := CardGame.WORLD_PX
	var calm := SaveGame.reduce_flashing()
	var now := RunState.real_time()
	var h := float(overheat.get(&"heat"))
	if h > 0.005 and is_instance_valid(game.player):
		var flash := h > 0.75 and not calm and int(now * 7.0) % 2 == 0
		var mark := overheat.state >= CardModule.ONE
		var tex := KitArt.tex_of("m132bar|%d|%s|%s" % [roundi(h * 14.0), mark, flash],
				func() -> KitBuf: return KitMods6.heat_bar(h, mark, flash))
		draw_texture_rect(tex, _snap(game.player.global_position + Vector2(0, BAR_Y), tex.get_size() * px), false)
	var f := 0 if calm else int(now * 12.0) % 2
	var fl := KitArt.tex_of("m132flame|%d" % f, func() -> KitBuf: return KitMods6.flame(f))
	var fs := fl.get_size() * px
	for s: Variant in overheat.get(&"shots"):
		if not is_instance_valid(s):
			continue
		var shot := s as Node2D
		var v: Variant = shot.get(&"velocity")
		var dir := (v as Vector2).normalized() if v is Vector2 and (v as Vector2) != Vector2.ZERO else Vector2.RIGHT
		draw_set_transform(shot.global_position - dir * 12.0, dir.angle())
		draw_texture_rect(fl, Rect2(-fs / 2.0, fs), false)
	draw_set_transform(Vector2.ZERO, 0.0)


func _sign(text: String, ramp: String) -> void:
	var game := overheat.game if overheat != null else null
	if game == null or not is_instance_valid(game.world) or not is_instance_valid(game.player):
		return
	KitFx.rise(game.world, KitArt.tex_of("m109sign|%s|%s" % [text, ramp], func() -> KitBuf: return KitMods4.sign(text, ramp)),
			game.player.global_position + Vector2(0, -44), 0.8)


## A full bar vented (OVERCLOCKED): its sign.
func vent(_at: Vector2) -> void:
	_sign("VENT", "orange")


## A full bar cost a heart.
func burnt(_at: Vector2) -> void:
	_sign("OVERHEAT", "red")


## COOLANT's drink emptied the bar: its sign and a cyan ring (no ring under reduce_flashing).
func steam() -> void:
	_sign("COOLED", "cyan")
	var game := overheat.game if overheat != null else null
	if game != null and not SaveGame.reduce_flashing() and is_instance_valid(game.world) and is_instance_valid(game.player):
		KitFx.ring(game.world, game.player.global_position, 12, "cyan")
