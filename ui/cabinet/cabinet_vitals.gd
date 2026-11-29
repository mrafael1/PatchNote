extends Control
## M62b (PLAN v10 0.10.3, the PANEL HUD style), M62c (PLAN v10 0.10.7): the vitals panel, in the
## deck between the caption and the path's dock (CabinetLayout.VITALS; the caption gives up that
## width) or in the side column's panel card. It holds every piece the player (or the preset) puts
## in the panel. The kit's kill plate as its frame; inside, top to bottom: the hearts (five to a
## row), the dash ring with Survival's rounds beside it, the skull (or the clock) and the count. A
## row exists for each piece given to the panel; a piece shows once it is built (A5 lands them one
## by one); the frame shows as soon as something is given to the panel. Nothing of it is on the
## view. A child of the frame; presentation only (it reads the frame's snap).

const PAD := 4      ## art px inside the frame
const RING_R := 4   ## the panel's dash ring (art px)

var frame: Node   ## the CabinetFrame


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func reading() -> Dictionary:
	return frame.snap if frame != null and is_instance_valid(frame) else {}


## The panel shows: the cabinet is on and the layout made its room (something is in the panel).
func shown() -> bool:
	return frame != null and is_instance_valid(frame) and bool(frame.on) and frame.layout.has("vitals")


func piece_shown(piece: StringName) -> bool:
	return shown() and HudStyle.place(piece) == HudStyle.IN_PANEL


func _in(piece: StringName) -> bool:
	return HudStyle.assigned(piece) == HudStyle.IN_PANEL


func _process(_delta: float) -> void:
	var on := shown()
	if visible != on:
		visible = on
	if on:
		queue_redraw()


## The rows' tops in art px from the panel's top: hearts, the dash row (the ring and the rounds),
## the count row; -1 for a row no piece of the panel needs.
func rows() -> Dictionary:
	var out := {"hearts": -1, "dash": -1, "count": -1}
	var y := PAD
	if _in(HudStyle.HP):
		var n := mini(int(reading().get("hp", {}).get("max", 0)), HudKit.MAX_HEARTS)
		out.hearts = y
		y += maxi(1, ceili(n / 5.0)) * (HudKit.HEART_H + 1) + 1
	if _in(HudStyle.DASH) or _in(HudStyle.AMMO):
		out.dash = y
		y += 2 * (RING_R + 1) + 1 + 2
	if _in(HudStyle.COUNT):
		out.count = y
	return out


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
	var x := float(PAD)
	if piece_shown(HudStyle.DASH):
		var d: Dictionary = reading().get("dash", {})
		if bool(d.get("on", false)):
			HudKit.draw_ring(self, o + Vector2(x + RING_R + 1, int(y.dash) + RING_R + 1) * a, RING_R,
					float(d.get("frac", 1.0)), bool(d.get("ready", true)), a)
			x += 2 * (RING_R + 1) + 1 + 3
	if piece_shown(HudStyle.AMMO):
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
