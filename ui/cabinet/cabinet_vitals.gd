extends Control
## M62b (PLAN v10 0.10.3, the PANEL HUD style): the vitals in one panel in the deck, between the
## caption and the path's dock (CabinetLayout.VITALS, given only while the style is PANEL; the
## caption gives up that width). The kit's kill plate as its frame; inside, top to bottom: the
## hearts (five to a row), the dash ring with Survival's rounds beside it, the skull (or the
## clock) and the count. A piece shows once HudStyle has it in the panel (A5 lands them one by
## one); the frame shows as soon as the style is PANEL. Nothing of it is on the view. A child of
## the frame (in the deck); presentation only (it reads the frame's snap).

const PAD := 4      ## art px inside the frame
const RING_R := 4   ## the panel's dash ring (art px)

var frame: Node   ## the CabinetFrame


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func reading() -> Dictionary:
	return frame.snap if frame != null and is_instance_valid(frame) else {}


## The panel shows: the cabinet is on, the style is PANEL and the layout made its room.
func shown() -> bool:
	return frame != null and is_instance_valid(frame) and bool(frame.on) and HudStyle.panel() \
			and frame.layout.has("vitals")


func piece_shown(piece: StringName) -> bool:
	return shown() and HudStyle.place(piece) == HudStyle.IN_PANEL


func _process(_delta: float) -> void:
	var on := shown()
	if visible != on:
		visible = on
	if on:
		queue_redraw()


## The rows' tops in art px from the panel's top: hearts, the dash row, the count row.
func rows() -> Dictionary:
	var n := mini(int(reading().get("hp", {}).get("max", 0)), HudKit.MAX_HEARTS)
	var heart_rows := maxi(1, ceili(n / 5.0))
	var dash_y := PAD + heart_rows * (HudKit.HEART_H + 1) + 1
	return {"hearts": PAD, "dash": dash_y, "count": dash_y + 2 * (RING_R + 1) + 1 + 2}


func _draw() -> void:
	if not shown():
		return
	var a: float = frame.art()
	var r: Rect2 = frame.layout.vitals
	CabinetArt.draw9_rect(self, &"kill_plate", r, a)
	var y := rows()
	var o := r.position
	if piece_shown(HudStyle.HP):
		var hp: Dictionary = reading().get("hp", {})
		if bool(hp.get("on", false)):
			var left := int(hp.get("hp", 0))
			var beat := left > 0 and left <= 2 and int(hp.get("max", 0)) > 2 and not SaveGame.reduce_flashing() \
					and sin(Time.get_ticks_msec() / 110.0) > 0.0
			HudKit.draw_hearts(self, o + Vector2(PAD, int(y.hearts)) * a, left, int(hp.get("max", 0)), a, 5, beat)
	if piece_shown(HudStyle.DASH):
		var x := float(PAD)
		var d: Dictionary = reading().get("dash", {})
		if bool(d.get("on", false)):
			HudKit.draw_ring(self, o + Vector2(x + RING_R + 1, int(y.dash) + RING_R + 1) * a, RING_R,
					float(d.get("frac", 1.0)), bool(d.get("ready", true)), a)
			x += 2 * (RING_R + 1) + 1 + 3
		var rr := HudKit.rounds_of(reading())
		if rr.kind != &"":
			var h := HudKit.rounds_size(rr).y
			HudKit.draw_rounds(self, o + Vector2(x, int(y.dash) + floorf((2 * (RING_R + 1) + 1 - h) * 0.5)) * a, rr, a)
	if piece_shown(HudStyle.COUNT):
		var c: Dictionary = reading().get("count", {})
		if bool(c.get("on", false)):
			var clock: bool = c.get("kind", &"bugs") == &"clock"
			HudKit.draw_count_icon(self, o + Vector2(PAD, int(y.count)) * a, clock, a)
			var size := CabinetLayout.text_px(3, frame.s())
			var font := UiTheme.pixel_font(true)
			var cap_h := size * 7.0 / 11.0
			var ty := roundf(o.y + int(y.count) * a + (8.0 * a - cap_h) * 0.5 - (font.get_ascent(size) - cap_h))
			HudKit.draw_number(self, Vector2(o.x + (PAD + 11) * a, ty), RailState.count_text(c), size,
					HudKit.count_color(int(c.get("n", 0)) <= 0, clock), a)
