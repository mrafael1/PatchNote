class_name RuleFloor
extends Node2D
## M75: the Mutation module's "ice" rule on the floor: a frost over the room's floor with a few
## glints (KitMods2.frost), under everything that stands on it. Drawn once; nothing moves.

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	z_index = -9


func _draw() -> void:
	var size := StageRoom.art_size()
	var tex := KitArt.tex_of("frost|%d|%d" % [size.x, size.y], func() -> KitBuf: return KitMods2.frost(size.x, size.y))
	draw_texture_rect(tex, Rect2(Vector2.ZERO, Vector2(size) * CardGame.WORLD_PX), false)
