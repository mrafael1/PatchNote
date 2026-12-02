extends CardModule
## ANTICIPATION (TIME): enemies show their attack before it lands (a pin over the one winding
## up, the spy's line of fire, the bomb's blast circle), and doors show what waits behind them.
## It only shows what the enemies already decide: no enemy rule changes.
## Ejected: the marks and the door signs go.

var _marks: TellMarks


func on_slot() -> void:
	_marks = TellMarks.new()
	_marks.name = "TellMarks"
	game.world.add_child(_marks)
	game.room_view.signs = game.stage
	game.room_view.signs_at = Time.get_ticks_msec() + (int(Tower.FLY * 1000.0) if not SaveGame.reduce_flashing() else -100000)
	game.room_view.queue_redraw()


func on_eject() -> void:
	if is_instance_valid(_marks):
		_marks.queue_free()
	_marks = null
	game.room_view.signs = null
	game.room_view.queue_redraw()


func marks() -> TellMarks:
	return _marks


func widget_state() -> Dictionary:
	var blips: Array = []
	var tells := 0
	if not is_instance_valid(game.player):
		return {"blips": blips, "tells": 0}
	var span := Vector2(StageRoom.art_size()) * 3.0 * 0.6
	for e in game.get_tree().get_nodes_in_group(&"enemy"):
		var n := e as Node2D
		if n == null or n.is_queued_for_deletion():
			continue
		var d := (n.global_position - game.player.global_position) / span
		blips.append([d.x, d.y])
		tells += int(TellMarks.telling(n))
	return {"blips": blips, "tells": mini(tells, 3)}
