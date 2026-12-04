class_name RootLabel
extends Node2D
## M81b: what ROOT shows that changes as it fights, drawn over its sprite (a child of the body,
## over the KitActor): the label strip's 4-digit LCD (the kill count; white on ink, red for a
## moment when it changes, never gold; steady under reduce_flashing) and its armour plates as grey
## segments across its chest. Presentation only: it reads the boss and never writes it.

const PX := 3.0
const FLASH_MS := 220

var root: RootBoss
var _shown := -1
var _changed_ms := -100000


func _process(_delta: float) -> void:
	if root == null:
		return
	var v := root.label_value()
	if v != _shown:
		_shown = v
		_changed_ms = Time.get_ticks_msec()
	queue_redraw()


func _draw() -> void:
	if root == null:
		return
	var calm := SaveGame.reduce_flashing()
	var hot := not calm and Time.get_ticks_msec() - _changed_ms < FLASH_MS
	var s := "%04d" % clampi(_shown, 0, 9999)
	var tex := KitArt.tex_of("root_lcd|%s|%d" % [s, int(hot)], func() -> KitBuf: return KitRoot.lcd(s, hot))
	var size := tex.get_size() * PX
	# The strip sits on the card's top (art row 3 of the 68-px sprite, feet at kit_ground).
	var top := root.kit_ground - 68.0 * PX
	draw_texture_rect(tex, Rect2(Vector2(-size.x / 2.0, top + 3.0 * PX).round(), size), false)
	if root.plates > 0:
		var pt := KitArt.tex_of("root_plates|%d|%d" % [root.plates, roundi(root.plate_left)], func() -> KitBuf:
			return KitRoot.plates(root.plates, root.plate_left / maxf(Tuning.kernel_root_plate_hp, 0.01)))
		var ps := pt.get_size() * PX
		draw_texture_rect(pt, Rect2(Vector2(-ps.x / 2.0, top + 44.0 * PX).round(), ps), false)
