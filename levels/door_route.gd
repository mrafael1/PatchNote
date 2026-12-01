class_name DoorRoute
extends Node2D
## M68 (PLAN 0.12 decision 1): the route strip, the road so far, one icon per door taken, drawn on
## the room's top edge; and the shut doors: a plate over every doorway that is not open now.
## Presentation only: it reads the DoorRoad's route and its open doors.

var road: Node          ## the DoorRoad
var room := Rect2()     ## the room, px


func _ready() -> void:
	add_to_group(Skins.SKINNED)
	z_index = 4


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	if road == null or not is_instance_valid(road) or room.size.x <= 0.0:
		return
	var route: Array = road.get(&"route")
	var total := int(road.call(&"picks_total"))
	if total <= 0:
		return
	var t := float(Tuning.TILE)
	var step := 1.1 * t
	var w := (total + 1) * step
	var at := Vector2(room.get_center().x - w * 0.5, room.position.y + 0.2 * t)
	# The shut doors: a wall-coloured plate with a bar, over each doorway with no open door.
	var open: Array = road.call(&"open_slots")
	for slot in DoorRoad.DOOR_ROWS.size():
		if slot in open:
			continue
		var plate := Rect2(room.end.x, room.position.y + (DoorRoad.DOOR_ROWS[slot] - 1.0) * t, 1.0 * t, 2.0 * t)
		draw_rect(plate, Palette.color(&"wall"))
		draw_rect(plate, Color(Palette.color(&"shadow"), 0.45))
		draw_rect(plate, Color(Palette.color(&"outline"), 0.8), false, 3.0)
		draw_line(plate.position + Vector2(0.5 * t, 0.2 * t), plate.position + Vector2(0.5 * t, 1.8 * t), Color(Palette.color(&"outline"), 0.8), 3.0)
	draw_rect(Rect2(at - Vector2(0.2, 0.1) * t, Vector2(w + 0.4 * t, 1.0 * t)), Palette.color(&"ui_panel"))
	for i in total + 1:
		var c := at + Vector2((i + 0.5) * step, 0.4 * t)
		if i > 0:
			draw_line(c - Vector2(step - 0.36 * t, 0), c - Vector2(0.36 * t, 0), Palette.color(&"ui_dim"), 2.0)
		if i == 0:
			draw_circle(c, 0.16 * t, Palette.color(&"ui_soft"))   # the first room
		elif i - 1 < route.size():
			DoorGate.draw_icon(self, route[i - 1], c, 0.62 * t)
		else:
			draw_arc(c, 0.22 * t, 0.0, TAU, 16, Palette.color(&"ui_dim"), 2.0)
		if i == route.size():
			draw_arc(c, 0.36 * t, 0.0, TAU, 20, Palette.color(&"gate"), 2.0)   # you are here
