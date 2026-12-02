class_name ViewHud
extends Node2D
## M71a (PLAN 0.16): what stays in the game view (art px, its origin the view's top-left):
## hearts and the bits counter top-left (over the wall, as the mockup), the minimap top-right (the current room, the visited
## ones, the ones not seen yet). Presentation only: it reads the player's Health, the run's
## bits and the stage.

const HEARTS_AT := Vector2i(9, 9)
const MAP_MARGIN := Vector2i(21, 9)   ## from the view's top-right, clear of the wall corner

var view_w := 432                     ## the room's width in art px (the game sets it)
var health: Health
var stage: Stage
var current := 0
var bits := 0
var _map_key := ""
var _map: Texture2D
var _tick := -1


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func hearts_max() -> int:
	return roundi(health.max_hp()) if health != null else 0


func hearts() -> int:
	return ceili(health.hp() - 0.001) if health != null else 0


## A room's state on the minimap: "current", "visited" or "unseen".
func room_state(i: int) -> String:
	if stage == null or i < 0 or i >= stage.rooms.size():
		return ""
	if i == current:
		return "current"
	return "visited" if stage.rooms[i].visited else "unseen"


func map_origin() -> Vector2i:
	var sz := KitProps.minimap_size(Stage.GRID.x, Stage.GRID.y)
	return Vector2i(view_w - MAP_MARGIN.x - sz.x, MAP_MARGIN.y)


func _process(_delta: float) -> void:
	var t := int(RunState.real_time() * 8.0)
	if t != _tick:
		_tick = t
		queue_redraw()


func _draw() -> void:
	var full := KitArt.tex("heart")
	var empty := KitArt.tex_of("heart|empty", func() -> KitBuf: return KitProps.heart_empty())
	var have := hearts()
	for i in hearts_max():
		draw_texture(full if i < have else empty, Vector2(HEARTS_AT.x + i * 11 - (1 if i < have else 0), HEARTS_AT.y - (1 if i < have else 0)))
	var bx := HEARTS_AT.x + hearts_max() * 11 + 4
	draw_texture(KitArt.tex_of("bits|%d" % bits, func() -> KitBuf: return KitProps.bits_box(bits)), Vector2(bx, HEARTS_AT.y - 1))
	if stage == null:
		return
	var key := "%d|%s" % [current, str(stage.visited())]
	if key != _map_key:
		_map_key = key
		var cells: Array = []
		var kinds: Array = []
		for r in stage.rooms:
			cells.append(r.cell)
			kinds.append(r.kind)
		_map = KitProps.minimap(Stage.GRID.x, Stage.GRID.y, cells, kinds, stage.links, current, stage.visited()).texture()
	var at := Vector2(map_origin())
	draw_texture(_map, at)
	if _tick % 4 >= 2:   # the current room's ring blinks gold / white
		var p := Vector2(KitProps.minimap_cell(stage.rooms[current].cell)) + at
		draw_rect(Rect2(p - Vector2.ONE, Vector2(KitProps.MAP_CW + 2, KitProps.MAP_CH + 2)), Color.WHITE, false, 1.0)
