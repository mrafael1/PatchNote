class_name VariantBossMarks
extends Node2D
## M164: what a VariantBoss shows on the floor (its pylons, files, sliding copies, the tells of
## its attacks): it calls the boss's `_draw_marks` each frame. Reads the boss; never writes it.

var boss: VariantBoss


func _ready() -> void:
	z_index = -2
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	if is_instance_valid(boss) and not boss.is_queued_for_deletion():
		boss._draw_marks(self)
