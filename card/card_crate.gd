class_name CardCrate
extends StaticBody2D
## M73 (the Crates module): a loot crate in a room. Solid like a wall (shots stop on it, bodies
## walk round it); the module breaks it when a player's shot or a blast lands on it. It draws
## the kit's small wooden crate, three world px to the art px, its foot on its tile.

const SIZE := Vector2(42, 33)     ## its body, world px
const PX := 3.0

var index := -1                   ## its place in the room's list (the module's)
var hollow := false               ## M138.2 CTRL+Z: rebuilt by a rewind, empty: drawn see-through


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	collision_layer = Tuning.LAYER_WORLD
	collision_mask = 0
	var shape := RectangleShape2D.new()
	shape.size = SIZE
	var cs := CollisionShape2D.new()
	cs.shape = shape
	add_child(cs)


## Its body in the room (world px).
func rect() -> Rect2:
	return Rect2(position - SIZE / 2.0, SIZE)


func _draw() -> void:
	var tex := KitArt.tex("loot_crate", 0)
	var size := tex.get_size() * PX
	var shadow := KitArt.shadow_tex(16, 4)
	var ss := shadow.get_size() * PX
	draw_texture_rect(shadow, Rect2(Vector2(-roundf(ss.x / 2.0), SIZE.y / 2.0 - roundf(ss.y / 2.0)), ss), false)
	draw_texture_rect(tex, Rect2(Vector2(-roundf(size.x / 2.0), SIZE.y / 2.0 - size.y + PX), size), false,
			Color(1, 1, 1, 0.6) if hollow else Color.WHITE)
