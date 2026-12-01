extends Control
## M62b (PLAN v10 0.10.3, the PANEL HUD style), M62c (PLAN v10 0.10.7): the vitals panel, in the
## deck between the camera and the path's dock (CabinetLayout.VITALS; M64.10: the caption is on the
## arena now) or in the side column's panel card. It holds every piece the player (or the preset) puts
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


## M64.5 (owner, "HUD sizes"): the panel's pieces drawn at this many times their art size, so they
## fill the box instead of sitting small in its corner: the largest half step (1 to 3) at which
## the content (five hearts wide, its rows tall) still fits inside the frame's padding.
func scale_k() -> float:
	if frame == null or not is_instance_valid(frame) or not frame.layout.has("vitals"):
		return 1.0
	var a: float = frame.art()
	var r: Rect2 = frame.layout.vitals
	var w := float(PAD * 2 + HudKit.hearts_w(5))
	var h := float(content_h() + PAD * 2)
	var k := minf(r.size.x / (w * a), r.size.y / (h * a))
	return clampf(floorf(k * 2.0) / 2.0, 1.0, 3.0)


## The content's height in art px (its rows; the count row is 8 tall).
func content_h() -> int:
	var y := rows()
	var end := PAD
	if int(y.hearts) >= 0:
		end = int(y.hearts) + (HudKit.HEART_H + 1) * maxi(1, ceili(mini(int(reading().get("hp", {}).get("max", 0)), HudKit.MAX_HEARTS) / 5.0))
	if int(y.dash) >= 0:
		end = int(y.dash) + 2 * (RING_R + 1) + 1
	if int(y.count) >= 0:
		end = int(y.count) + 8
	return end - PAD


## Where the content's art grid starts (window px): left at the frame, centred in its height.
func content_origin() -> Vector2:
	var r: Rect2 = frame.layout.vitals
	var ak: float = frame.art() * scale_k()
	var h := (content_h() + PAD * 2) * ak
	var x := (r.size.x - (PAD * 2 + HudKit.hearts_w(5)) * ak) * 0.5
	return (r.position + Vector2(maxf(0.0, x), maxf(0.0, (r.size.y - h) * 0.5))).round()


## M64.5 (G3): a piece is in the panel now (else its room is only held open for a pass's drop).
func holds_a_piece() -> bool:
	for p: StringName in [HudStyle.HP, HudStyle.COUNT, HudStyle.DASH, HudStyle.AMMO]:
		if piece_shown(p):
			return true
	return false


## A pass is placing pieces and may drop one here: the room shows as a dashed "drop here".
func reserved() -> bool:
	var st: Variant = frame.get(&"setup")
	return st != null and is_instance_valid(st) and bool((st as Node).call(&"reserves_panel"))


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
	if not holds_a_piece():   # M64.5 (the flow review's G3): no empty box in the band
		if not reserved():
			return
		var col := Color(CabinetArt.c(&"mint_hi"), 0.6)
		var c := [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]
		for i in 4:
			draw_dashed_line(c[i], c[(i + 1) % 4], col, maxf(1.0, a * 0.5), 3.0 * a)
		var fs := CabinetLayout.text_px(2, frame.s())
		RailFrame.text(self, Vector2(r.position.x, r.get_center().y - fs * 0.5), "drop here", fs, col, false,
				HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
		return
	CabinetArt.draw9_rect(self, &"kill_plate", r, a)
	var y := rows()
	var o := content_origin()
	a *= scale_k()   # M64.5 (owner): the pieces fill their box (bigger hearts, ring and count)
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
			var size := roundi(CabinetLayout.text_px(3, frame.s()) * scale_k())
			var font := UiTheme.pixel_font(true)
			var cap_h := size * 7.0 / 11.0
			var ty := roundf(o.y + int(y.count) * a + (8.0 * a - cap_h) * 0.5 - (font.get_ascent(size) - cap_h))
			HudKit.draw_number(self, Vector2(o.x + (PAD + 11) * a, ty), RailState.count_text(c), size,
					HudKit.count_color(int(c.get("n", 0)) <= 0, clock), a)
