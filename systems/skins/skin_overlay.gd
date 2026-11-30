class_name SkinOverlay
extends Node2D
## M67: a look's view-wide layer over the arena (Splat's scan line when a new piece lands), drawn
## by ArtSkin.draw_overlay over the arena's bounds. Made lazily by the arena (ensure) the first time
## a look has one live; it redraws every frame while it is (and once after). Presentation only.

const NAME := &"SkinOverlay"

var _was_live := false


## The overlay under `arena`, made when the current look has one live (none otherwise).
static func ensure(arena: Node2D) -> void:
	if Skins.current == null or arena.has_node(NodePath(String(NAME))):
		return
	if not Skins.current.overlay_live():
		return
	var o := SkinOverlay.new()
	o.name = NAME
	o.z_index = 100
	o.z_as_relative = false
	arena.add_child(o)


func _process(_delta: float) -> void:
	var live := Skins.current != null and Skins.current.overlay_live()
	if live or _was_live:
		queue_redraw()
	_was_live = live


func _draw() -> void:
	if Skins.current == null:
		return
	var b: Variant = get_parent().get(&"bounds")
	if b is Rect2:
		Skins.current.draw_overlay(self, b)
