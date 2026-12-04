class_name CardDecoy
extends Node2D
## M77d (Teleport evolved): where the player blinked from, a decoy stands for
## Tuning.card_evo_decoy_s game seconds: the player's sprite as a lime hologram over a lime ring.
## It is in the group "card_decoy", so EnemyCommon.find_player gives it to the enemies (they walk,
## aim and wind up at it); it takes no hit and deals none. It flickers in its last half second
## (steady under reduce_flashing). World px; the run's world layer.

const PX := 3.0

var life := 2.5              ## game seconds left
var _frame := 0


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	process_mode = Node.PROCESS_MODE_PAUSABLE
	z_index = 1
	add_to_group(&"card_decoy")


func _physics_process(delta: float) -> void:
	life -= delta
	if life <= 0.0:
		queue_free()
		return
	_frame = int(Time.get_ticks_msec() / 150.0) % 2
	queue_redraw()


func _draw() -> void:
	if life < 0.5 and _frame == 0 and not SaveGame.reduce_flashing():
		return
	var ring := KitArt.tex_of("decoy_ring", func() -> KitBuf: return KitMods.ring_burst(8, 1, "lime"))
	var rs := ring.get_size() * PX
	draw_texture_rect(ring, Rect2(Vector2(-roundf(rs.x / 2.0), 15.0 - roundf(rs.y / 2.0)), rs), false)
	var tex := KitArt.tex("player", 0)
	if tex == null:
		return
	var size := tex.get_size() * PX
	draw_texture_rect(tex, Rect2(Vector2(-roundf(size.x / 2.0), 15.0 - size.y + PX), size), false, KitArt.alpha(KitArt.c("lime", 4), 0.6))
