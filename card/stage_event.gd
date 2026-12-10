class_name StageEvent
extends Node2D
## M110a: what the map events of the stages past THE KERNEL share (stage 4's V-SYNC TEAR; LAG and
## REVERT later): the run they play in, the hold while slow motion holds the world, the room's two
## halves and the WALL BAR drawn along a wall as the kit's (red, filling, an ink notch every 8 art
## px). An event is a child of the world while its room's fight lasts (CardGame._event_room starts
## it, _end_event frees it): fixed timings, no stream draws, nothing in RunState.rules.

const PX := 3.0
const BAR_TH := 4.0 * PX

var game: CardGame


func _ready() -> void:
	z_index = -4
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_to_group(&"stage_event")


## True while Slow motion holds the world still (its frozen list): the event waits.
func held() -> bool:
	if game == null or game.card == null:
		return false
	var slow := game.card.module("slow_motion")
	return slow != null and not (slow.call(&"frozen") as Array).is_empty()


## The row the floor splits at (world px): whole tiles, the top half the smaller on an odd floor.
static func seam_y() -> float:
	var fr := StageRoom.floor_rect()
	return fr.position.y + floorf(fr.size.y / Tuning.TILE / 2.0) * Tuning.TILE


## A half of the floor (0: the top, 1: the bottom), in world px.
static func half_rect(half: int) -> Rect2:
	var fr := StageRoom.floor_rect()
	var y := seam_y()
	return Rect2(fr.position.x, fr.position.y, fr.size.x, y - fr.position.y) if half == 0 else Rect2(fr.position.x, y, fr.size.x, fr.end.y - y)


## The WALL BAR's rect along wall `side` ("n", "e", "s", "w") between `from` and `to` (world px
## along the wall), on the floor's edge.
static func bar_rect(side: String, from: float, to: float) -> Rect2:
	var fr := StageRoom.floor_rect()
	match side:
		"n":
			return Rect2(from, fr.position.y, to - from, BAR_TH)
		"s":
			return Rect2(from, fr.end.y - BAR_TH, to - from, BAR_TH)
		"w":
			return Rect2(fr.position.x, from, BAR_TH, to - from)
	return Rect2(fr.end.x - BAR_TH, from, BAR_TH, to - from)


## Draws a WALL BAR in `bar`, `u` (0..1) of it lit from its start.
func draw_wall_bar(bar: Rect2, u: float) -> void:
	var red := KitArt.c("red", 3)
	var along := bar.size.x > bar.size.y
	draw_rect(bar.grow(PX), KitArt.ink())
	draw_rect(bar, KitArt.c("red", 0))
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * u, bar.size.y) if along else Vector2(bar.size.x, bar.size.y * u)), red)
	var span := bar.size.x if along else bar.size.y
	for i in range(0, int(span / (8.0 * PX))):
		var o := i * 8.0 * PX
		draw_rect(Rect2(bar.position + (Vector2(o, 0) if along else Vector2(0, o)), Vector2(PX, bar.size.y) if along else Vector2(bar.size.x, PX)), KitArt.ink())
