class_name RootLabel
extends Node2D
## M81b: what ROOT shows that changes as it fights, drawn over its sprite (a child of the body,
## over the KitActor): the label strip's 4-digit LCD (the kill count; white on ink, red for a
## moment when it changes, never gold; steady under reduce_flashing) and its armour plates as grey
## segments across its chest. Presentation only: it reads the boss and never writes it.
## M81c: in phase 3 the strip is the core's scrap (higher: a smaller sprite); over the strip, a copy
## in use pops its module's chip (the gun copy: a grey tag badge) for its moment, RANK UP's pips
## stack, and MUTATE's RUSH shows its danger as red bars.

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
	# The strip sits on the card's top (art row 3 of the 68-px sprite, feet at kit_ground; the
	# core's scrap: row 5 of its 36-px sprite).
	var tall := float(KitRoot.CORE_H) if root.core else float(KitRoot.H)
	var top := root.kit_ground - tall * PX
	var strip := top + (5.0 if root.core else 3.0) * PX
	draw_texture_rect(tex, Rect2(Vector2(-size.x / 2.0, strip).round(), size), false)
	var over := top - 4.0 * PX
	if root.rank_pips > 0:
		var pp := KitArt.tex_of("root_pips|%d" % root.rank_pips, func() -> KitBuf: return KitRoot.pips(root.rank_pips))
		var pps := pp.get_size() * PX
		over -= pps.y
		draw_texture_rect(pp, Rect2(Vector2(-pps.x / 2.0, over).round(), pps), false)
	if root.rush_left > 0.0:
		var dt := KitArt.tex_of("root_danger|%d" % RootBoss.MUTATE_DANGER, func() -> KitBuf: return KitRoot.danger(RootBoss.MUTATE_DANGER))
		var ds := dt.get_size() * PX
		draw_texture_rect(dt, Rect2(Vector2(size.x / 2.0 + 2.0 * PX, strip).round(), ds), false)
	if root.copy_pop > 0.0 and not root.copy_now.is_empty():
		var id := String(root.copy_now.get("id", ""))
		var tag := String(root.copy_now.get("tag", "GUN"))
		var it := KitArt.tex_of("root_pop|%s|%s" % [id, tag], func() -> KitBuf:
			return KitCard.chip(id, tag, 0).outlined(KitArt.ink()) if id != "" else KitKernel.tag_badge("NONE"))
		var its := it.get_size() * PX
		draw_texture_rect(it, Rect2(Vector2(-its.x / 2.0, over - its.y - PX).round(), its), false)
	if root.plates > 0:
		var pt := KitArt.tex_of("root_plates|%d|%d" % [root.plates, roundi(root.plate_left)], func() -> KitBuf:
			return KitRoot.plates(root.plates, root.plate_left / maxf(Tuning.kernel_root_plate_hp, 0.01)))
		var ps := pt.get_size() * PX
		draw_texture_rect(pt, Rect2(Vector2(-ps.x / 2.0, top + 44.0 * PX).round(), ps), false)
