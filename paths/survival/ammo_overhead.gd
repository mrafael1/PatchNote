class_name AmmoOverhead
extends Node2D
# path:survival
## M47.6d1 (PLAN v9.4 0.8, owner: "the ammo count shown above the player"): Survival's rounds
## over the player's head, OFFSET px above its centre. The revolver (a magazine) shows the
## rounds in its load ("4") and, while it reloads, a small arc filling over the reload; a
## scavenged gun shows its ammo left ("18"). PathRunner adds it to the player while Survival
## is live (the corner's ammo widget keeps the full readout).
##
## M69a (the hot reload, FLAT's text): while the sweep runs (HotReload.sweep), a text bar over the
## arc: "-" the sweep, "=" the gold zone, "|" the cursor ("x" and coral after a jam); a perfect
## reload's hot rounds read "6 hot 2".
##
## Presentation only: it reads the Loadout, writes nothing, reads no RNG.

const OFFSET := Vector2(0, -38)
const FONT_SIZE := 18
const ARC_R := 9.0
const ARC_W := 2.5
const SWEEP_CELLS := 14       ## M69a: the text sweep's cells
const SWEEP_Y := -22.0        ## its baseline over OFFSET

var loadout: Loadout
var _font: Font


func _ready() -> void:
	z_index = 50
	_font = ThemeDB.fallback_font


## M69a: the text sweep: [cells as one String, the cursor's cell, jam] or [] when no sweep runs.
func sweep_text() -> Array:
	var s := HotReload.sweep(loadout) if is_instance_valid(loadout) else {}
	if not bool(s.get("on", false)):
		return []
	var jam := StringName(s.try) == &"jam"
	var cur := clampi(roundi(float(s.at) * (SWEEP_CELLS - 1)), 0, SWEEP_CELLS - 1)
	var g0 := roundi(float(s.from) * SWEEP_CELLS)
	var g1 := maxi(g0 + 1, roundi(float(s.to) * SWEEP_CELLS))
	var t := ""
	for i in SWEEP_CELLS:
		if i == cur:
			t += "x" if jam else "|"
		elif i >= g0 and i < g1 and not jam:
			t += "="
		else:
			t += "-"
	return [t, cur, jam]


## What it shows now: the rounds as text ("" when nothing), and the reload 0..1 (-1: none).
func readout() -> Array:
	if not is_instance_valid(loadout) or loadout.current() == null:
		return ["", -1.0]
	var w := loadout.current()
	if w.has_magazine():
		if w.reloading():
			var full := maxf(0.001, float(w.value(&"reload_s")))
			return ["", clampf(1.0 - w.reload_left / maxf(full, w.reload_total), 0.0, 1.0)]
		if w.hot_left > 0:
			return ["%d hot %d" % [w.mag_left, w.hot_left], -1.0]   # M69a: a perfect reload's hot rounds
		return [str(w.mag_left), -1.0]
	if w.def.ammo > 0 and not loadout.on_sidearm():
		return [str(w.ammo_left), -1.0]
	return ["", -1.0]


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	var r := readout()
	var text: String = r[0]
	var reload: float = r[1]
	_draw_sweep()
	if reload >= 0.0:
		draw_arc(OFFSET, ARC_R, 0.0, TAU, 24, Color(Palette.SHADOW, 0.6), ARC_W + 2.0, true)
		draw_arc(OFFSET, ARC_R, -PI / 2.0, -PI / 2.0 + TAU * reload, 24, Palette.PICKUP, ARC_W, true)
		return
	if text == "":
		return
	var sz := _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE)
	var at := OFFSET + Vector2(-sz.x * 0.5, sz.y * 0.3)
	draw_string_outline(_font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, 5, Palette.OUTLINE)
	draw_string(_font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, Palette.BLAST if text.contains("hot") else Palette.UI_TEXT)


## M69a: the text sweep, one cell at a time (gold zone in the pickup gold, the cursor white).
func _draw_sweep() -> void:
	var s := sweep_text()
	if s.is_empty():
		return
	var t: String = s[0]
	var cw := _font.get_string_size("=", HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x
	var x0 := OFFSET.x - cw * SWEEP_CELLS * 0.5
	for i in t.length():
		var ch := t[i]
		var col := Palette.UI_DIM
		if ch == "=":
			col = Palette.PICKUP
		elif ch == "|":
			col = Palette.UI_TEXT
		elif ch == "x" or bool(s[2]):
			col = Palette.LOSE
		var at := Vector2(x0 + i * cw, OFFSET.y + SWEEP_Y)
		draw_string_outline(_font, at, ch, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, 5, Palette.OUTLINE)
		draw_string(_font, at, ch, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, col)
