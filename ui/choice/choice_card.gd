class_name ChoiceCard
extends Control
## M61 (PLAN v10 0.10.1 rule 5, 0.10.3 "Choice cards and tapes"): one choice card, drawn in code.
## Small (`big` false): a static card in the row, its key, its name and its pitch. Big: the
## expanded card over the paused game, its preview (a TapePlayer playing the option's tape in the
## look the take names) and its two keys. A left click emits `pressed` (ChoiceRow decides:
## expand, or confirm). No tween here.
##
## M64.1 (owner: "mockups preview & buttons should be polished to match asset change"): the card
## wears the look that is on, and nothing of the other one.
## - No look picked: the dev desktop's own style (Palette's DESK_* window colours, its sans font):
##   a small window with a key chip; big, a window with a title bar, the preview in a thin frame
##   and two keys under it.
## - The look's UI on (the Pixel cabinet): the cabinet's art kit (CabinetArt's 9-slices and
##   palette, the pixel font) on the cabinet's own pixel grid: a plate with a key cap, a gold
##   ring when it is the one expanded; big, a small cabinet (its body, a marquee as the title
##   bar, the screen's bezel around the preview) with a gold PICK IT key and a BACK key.
## It draws itself (no Label): in the Pixel look the texts are drawn at whole screen px, whatever
## the game view's scale, so the pixel font stays on its grid. The mouse over a card lights it;
## a click on the big card's BACK key emits `back`. Presentation only: no RNG, no sim.

signal pressed
signal back

const SMALL := Vector2(260, 118)       ## flat: a small card's least size
const BIG := Vector2(700, 530)         ## flat: with a tape
const BIG_TEXT := Vector2(620, 220)    ## flat: a card with no tape: its name, its pitch, the keys
const TAPE := Vector2(640, 360)        ## 16:9, the tape's view letterboxed into it
## The Pixel look's sizes, in art px (one art px is CabinetLayout.ART design px of the cabinet).
const PX_SMALL_W := 84
const PX_BIG_W := 216
const PX_BIG_TEXT_W := 186
const PX_TAPE := Vector2i(192, 108)    ## TAPE on the art grid at the cabinet's design size
const PX_BEZEL := 5                    ## the screen's bezel around the preview, as the cabinet's
const PICK := &"pick"
const BACK := &"back"
const MARK_TEXT := {&"current": "CURRENT", &"unbuilt": "NOT BUILT YET", &"picked": "IN THE GAME"}

var change: Change
var index := 0
var big := false
var lit := false:
	set(value):
		lit = value
		queue_redraw()
var hover := false                ## the mouse is over the card
var tape_player: TapePlayer       ## big only, null when the option has no tape
## M62a: the card's stamp. &"current": CURRENT (the look on now, after A3's "no"); &"unbuilt":
## NOT BUILT YET, the card dimmed (ChoiceRow never expands nor picks it); &"": none.
var mark: StringName = &""
## Big only: the most height it may take, in its own units (0: no limit). The Pixel card's
## preview shrinks (still 16:9) to fit under it.
var room := 0.0
## M64.9 (a many ask): the big card's pick key word (ADD IT / TAKE IT OUT); "PICK IT" elsewhere.
var pick_word := "PICK IT"

var _key := ""
var _title := ""
var _pitch := ""
var _hint := ""
var _preview: Control             ## the TapePlayer, or the LayoutPreview holding it
var _pixel := false               ## laid out for the Pixel look
var _r := {}                      ## the laid out rects (local): see _rects_flat() / _rects_pixel()
var _hot: StringName = &""        ## big: the key under the mouse (PICK, BACK)


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_entered.connect(_on_mouse.bind(true))
	mouse_exited.connect(_on_mouse.bind(false))


func _on_mouse(inside: bool) -> void:
	hover = inside
	if not inside:
		_hot = &""
	queue_redraw()


## M63a: `title` (non-empty) is the name to show instead of the change's own (ChoiceRow's titles).
func setup(c: Change, i: int, p_big := false, hint := "", title := "") -> void:
	change = c
	index = i
	big = p_big
	_key = key_text(i)
	_title = title if title != "" else title_of(c)
	_pitch = c.pitch if c != null else ""
	_hint = hint
	for child in get_children():
		remove_child(child)
		child.queue_free()
	tape_player = null
	_preview = null
	if big:
		var t := tape_of(c)
		if c.kind == &"hud_layout" and c.take != null:
			# M62c (PLAN v10 0.10.7): a layout card shows that layout drawn small. M64.3 (P2): the HUD
			# only, no gameplay tape (none is named; an older take's tape still plays).
			var lp := LayoutPreview.new()
			lp.name = "Layout"
			lp.size = TAPE
			lp.setup(c.take.id, t)
			tape_player = lp.player
			_preview = lp
		elif t != null:
			tape_player = TapePlayer.new()
			tape_player.name = "Tape"
			tape_player.look = c.take.tape_look if c.take != null else &""
			tape_player.tape = t
			if c.kind == &"hud" and c.take != null:   # M62b: the style drawn over the shared tape
				tape_player.hud = c.take.id
			_preview = tape_player
		if _preview != null:
			_preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
			add_child(_preview)
	refresh()


func set_mark(m: StringName) -> void:
	mark = m
	modulate.a = 0.5 if m == &"unbuilt" else 1.0
	refresh()


func stamp_text() -> String:
	return String(MARK_TEXT.get(mark, ""))


func title_text() -> String:
	return _title


func hint_text() -> String:
	return _hint


## Card i's key on the player's layout (as PickPanel names it), its number with key hints off.
static func key_text(i: int) -> String:
	return InputSetup.expand_keys("{key:choose_%d}" % (i + 1)) if Settings.key_hints() else str(i + 1)


## The card's name: its take's title, else the change's short name.
static func title_of(c: Change) -> String:
	return c.short_name() if c != null else ""


## The option's tape (its take names it), or null. M64.9 (PLAN v10.5 0.15.4 item 2): an enemy card
## with no take plays the tape named after the change (enemy_tank: that enemy alone, walking and
## doing its thing; TapePlayer draws it in the look that is on).
static func tape_of(c: Change) -> Tape:
	if c == null:
		return null
	if c.take == null or c.take.tape == &"":
		return Tape.named(c.id) if c.kind == &"enemy" and c.take == null else null
	return Tape.named(c.take.tape)


# --- The look, and the cabinet's pixel grid inside any canvas ---------------------------------------

## The look's own UI is on (the Pixel cabinet's kit dresses the cards), else the dev desktop's.
static func pixel_look() -> bool:
	return Skins.is_on(&"ui_panel") and Skins.current != null and Skins.current.ui_panel() != null


## Screen px per unit of `ci`'s canvas (the hosted game's view is 1280x720 units, stretched).
static func scale_of(ci: CanvasItem) -> float:
	if ci == null or not ci.is_inside_tree():
		return 1.0
	var k := ci.get_viewport().get_final_transform().get_scale().x
	return k if k > 0.01 else 1.0


## The window's scale as the cabinet reads it (1 at 1600x900).
static func window_scale(ci: CanvasItem) -> float:
	if ci == null or not ci.is_inside_tree():
		return 1.0
	return CabinetLayout.scale_for(Vector2(ci.get_tree().root.size))


## One art pixel of the cabinet in `ci`'s units: the same screen px as the frame around the game.
static func art_unit(ci: CanvasItem) -> float:
	return CabinetLayout.art_px(window_scale(ci)) / scale_of(ci)


## The pixel font's sizes in screen px: the cabinet's text, its names, and a card's small print.
static func px_text(ci: CanvasItem) -> int:
	return CabinetLayout.text_px(2, window_scale(ci))


static func px_name(ci: CanvasItem) -> int:
	return CabinetLayout.text_px(3, window_scale(ci))


static func px_small(ci: CanvasItem) -> int:
	return 8 * maxi(1, roundi(2.0 * window_scale(ci)))


## The local point `p` moved onto the screen's pixel grid.
static func snap(ci: CanvasItem, p: Vector2) -> Vector2:
	if ci == null or not ci.is_inside_tree():
		return p
	var to_screen := ci.get_viewport().get_final_transform() * ci.get_global_transform()
	if absf(to_screen.determinant()) < 0.000001:
		return p
	return to_screen.affine_inverse() * (to_screen * p).round()


## `t` in the pixel font at `px` screen px, its top-left at `p` (local): drawn 1:1 on the screen,
## so the game view's stretch never resamples it. `width` (units) aligns it.
static func pixel_text(ci: CanvasItem, p: Vector2, t: String, px: int, color: Color, bold := false,
		align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0) -> void:
	var f := UiTheme.pixel_font(bold)
	if CabinetArt.minimal():
		color = MinimalArt.text_color(color)   # M66: type on paper is ink
	var k := scale_of(ci)
	ci.draw_set_transform(snap(ci, p), 0.0, Vector2.ONE / k)
	ci.draw_string(f, Vector2(0, f.get_ascent(px)), t, align, width * k if width >= 0.0 else -1.0, px, color,
			TextServer.JUSTIFICATION_NONE, TextServer.DIRECTION_AUTO, TextServer.ORIENTATION_HORIZONTAL, 1.0)
	ci.draw_set_transform(Vector2.ZERO)


## The same with the kit's ink around it (text over the game: the question, the hint).
static func pixel_text_inked(ci: CanvasItem, p: Vector2, t: String, px: int, color: Color, bold := false,
		align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0) -> void:
	var a := art_unit(ci)
	if CabinetArt.minimal():   # M66: paper needs no ink around its type
		pixel_text(ci, p, t, px, color, bold, align, width)
		return
	for off: Vector2 in [Vector2(a, a), Vector2(-a, 0), Vector2(a, 0), Vector2(0, -a), Vector2(0, a)]:
		pixel_text(ci, p + off, t, px, CabinetArt.c(&"ink"), bold, align, width)
	pixel_text(ci, p, t, px, color, bold, align, width)


## A pixel text's width in `ci`'s units.
static func pixel_w(ci: CanvasItem, t: String, px: int, bold := false) -> float:
	return UiTheme.pixel_font(bold).get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x / scale_of(ci)


## The top (units, from a box's top) that centres the pixel font's capitals in a box `h` tall.
static func pixel_mid(ci: CanvasItem, h: float, px: int, bold := false) -> float:
	var k := scale_of(ci)
	var cap := px * 7.0 / 11.0
	return (roundf((h * k - cap) * 0.5) - (UiTheme.pixel_font(bold).get_ascent(px) - cap)) / k


# --- Layout -----------------------------------------------------------------------------------------

func _notification(what: int) -> void:
	match what:
		NOTIFICATION_ENTER_TREE:
			if not get_viewport().size_changed.is_connected(refresh):
				get_viewport().size_changed.connect(refresh)
			refresh()
		NOTIFICATION_EXIT_TREE:
			if get_viewport() != null and get_viewport().size_changed.is_connected(refresh):
				get_viewport().size_changed.disconnect(refresh)
		NOTIFICATION_RESIZED:
			_place()


## Lays the card out again for the look that is on (a look swap, a mark, the view's size).
func refresh() -> void:
	_pixel = pixel_look()
	var want := _least_pixel() if _pixel else _least_flat()
	custom_minimum_size = want
	if not (get_parent() is Container):
		size = want
	pivot_offset = want * 0.5
	_place()


func _place() -> void:
	_r = _rects_pixel() if _pixel else _rects_flat()
	if _preview != null and _r.has("tape"):
		var t: Rect2 = _r.tape
		_preview.position = t.position
		_preview.size = t.size
	queue_redraw()


## The laid out rect `key` (tests, captures): chip, pitch, stamp, bar, tape, bezel, pick, back.
func rect_of(key: String) -> Rect2:
	return _r[key] if _r.has(key) and _r[key] is Rect2 else Rect2()


# Flat (the dev desktop).

const F_PAD := 12.0
const F_CHIP := 24.0
const F_BAR := 46.0
const F_BUTTON := 36.0


func _flat_chip_w(t: String, font_px := 14) -> float:
	return maxf(26.0, ceilf(UiTheme.mono_font().get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, font_px).x) + 14.0)


func _flat_stamp_size() -> Vector2:
	if stamp_text() == "":
		return Vector2.ZERO
	return Vector2(ceilf(UiTheme.sans_font(true).get_string_size(stamp_text(), HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x) + 16.0, 20.0)


func _flat_pitch_h(width: float, font_px: int) -> float:
	if _pitch == "":
		return 0.0
	return ceilf(UiTheme.sans_font().get_multiline_string_size(_pitch, HORIZONTAL_ALIGNMENT_LEFT, width, font_px).y)


func _least_flat() -> Vector2:
	if big:
		return BIG if _preview != null else BIG_TEXT
	var h := F_PAD + F_CHIP + 8.0 + _flat_pitch_h(SMALL.x - F_PAD * 2.0, 13) + F_PAD
	if stamp_text() != "":
		h += _flat_stamp_size().y + 2.0
	return Vector2(SMALL.x, maxf(SMALL.y, h))


func _rects_flat() -> Dictionary:
	var out := {}
	var w := size.x
	var h := size.y
	var st := _flat_stamp_size()
	if not big:
		var chip := Rect2(F_PAD, F_PAD, _flat_chip_w(_key), F_CHIP)
		out.chip = chip
		out.title = Vector2(chip.end.x + 10.0, F_PAD)
		out.pitch = Rect2(F_PAD, F_PAD + F_CHIP + 8.0, w - F_PAD * 2.0, 0.0)
		if st != Vector2.ZERO:
			out.stamp = Rect2(Vector2(w - 10.0 - st.x, h - 10.0 - st.y), st)
		return out
	out.bar = Rect2(2.0, 2.0, w - 4.0, F_BAR)
	var big_chip := Rect2(16.0, 2.0 + (F_BAR - F_CHIP) * 0.5, _flat_chip_w(_key), F_CHIP)
	out.chip = big_chip
	out.title = Vector2(big_chip.end.x + 12.0, 2.0)
	if st != Vector2.ZERO:
		out.stamp = Rect2(Vector2(w - 16.0 - st.x, 2.0 + (F_BAR - st.y) * 0.5), st)
	var y := 2.0 + F_BAR + 12.0
	var side := 30.0
	if _preview != null:
		var tape := Rect2(Vector2((w - TAPE.x) * 0.5, y), TAPE)
		out.tape = tape
		side = tape.position.x
		y = tape.end.y + 10.0
	out.pitch = Rect2(side, y, w - side * 2.0, 0.0)
	# The two keys, centred as a pair on the card's foot.
	var f := UiTheme.sans_font(true)
	var pick_w := 12.0 + _flat_chip_w(_key, 13) + 6.0 + _flat_chip_w("Enter", 13) + 10.0 \
			+ ceilf(f.get_string_size("pick it", HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x) + 16.0
	var back_w := 12.0 + _flat_chip_w("Esc", 13) + 10.0 + ceilf(f.get_string_size("back", HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x) + 16.0
	var by := h - 14.0 - F_BUTTON
	var bx := roundf((w - pick_w - 12.0 - back_w) * 0.5)
	out.pick = Rect2(bx, by, pick_w, F_BUTTON)
	out.back = Rect2(bx + pick_w + 12.0, by, back_w, F_BUTTON)
	return out


# Pixel (the cabinet's kit): every rect is whole art px from the card's top-left.

func _a() -> float:
	return art_unit(self)


## A pixel text's width in art px (rounded up).
func _cells(t: String, px: int, bold := false) -> int:
	return ceili(pixel_w(self, t, px, bold) / _a() - 0.01)


func _px_badge_w(t: String) -> int:
	return maxi(9, _cells(t, px_text(self)) + 4)


func _px_stamp_w() -> int:
	return _cells(stamp_text(), px_small(self), true) + 6 if stamp_text() != "" else 0


## The pitch's height in art px at `px`, wrapped to `width` art px.
func _px_pitch_h(width: int, px: int) -> int:
	if _pitch == "":
		return 0
	var ak := _a() * scale_of(self)   # screen px per art px
	var h := UiTheme.pixel_font().get_multiline_string_size(_pitch, HORIZONTAL_ALIGNMENT_LEFT, width * ak, px).y
	return ceili(h / ak - 0.01)


func _px_pick_w() -> int:
	return 3 + _px_badge_w(_key) + 3 + _cells(pick_word, px_text(self), true) + 6


func _px_back_w() -> int:
	return 3 + _px_badge_w("ESC") + 3 + _cells("BACK", px_text(self), true) + 5


## The big Pixel card's parts, in art px: {w, h, bar, pitch, pick, back} and, with a preview,
## {bezel, tape}.
func _px_big() -> Dictionary:
	var out := {}
	var w := PX_BIG_W if _preview != null else PX_BIG_TEXT_W
	var bar := Rect2i(6, 6, w - 12, 13)
	out.bar = bar
	var y := 21
	var keys_w := _px_pick_w() + 3 + _px_back_w()
	var keys_y := y
	if _preview != null:
		# The foot: the pitch at the left, the two keys at the right. The preview takes what is
		# left of `room`, never more than its own size.
		var pitch_w := w - 16 - keys_w - 5
		var foot := maxi(14, _px_pitch_h(pitch_w, px_small(self)) + 1)
		var th := PX_TAPE.y
		if room > 0.0:
			th = clampi(floori(room / _a()) - (y + 2 * PX_BEZEL + 2 + foot + 2 + 8), 45, PX_TAPE.y)
		var tw := roundi(th * 16.0 / 9.0)
		var bezel := Rect2i(int((w - tw) * 0.5) - PX_BEZEL, y, tw + 2 * PX_BEZEL, th + 2 * PX_BEZEL)
		out.bezel = bezel
		out.tape = Rect2i(bezel.position + Vector2i(PX_BEZEL, PX_BEZEL), Vector2i(tw, th))
		y = bezel.end.y + 2
		out.pitch = Rect2i(8, y, pitch_w, foot)
		keys_y = y + int((foot - 13) * 0.5)
		y += foot
	else:
		var ph := _px_pitch_h(w - 20, px_text(self))
		out.pitch = Rect2i(10, y + 2, w - 20, ph)
		y += 2 + ph + 3
		keys_y = y
		y += 13
	var back_r := Rect2i(w - 8 - _px_back_w(), keys_y, _px_back_w(), 13)
	out.back = back_r
	out.pick = Rect2i(back_r.position.x - 3 - _px_pick_w(), keys_y, _px_pick_w(), 13)
	out.w = w
	out.h = y + 2 + 8
	return out


func _px_small_h() -> int:
	return maxi(34, 5 + 9 + 2 + _px_pitch_h(PX_SMALL_W - 10, px_small(self)) + 5)


func _least_pixel() -> Vector2:
	var a := _a()
	if big:
		var b := _px_big()
		return Vector2(int(b.w), int(b.h)) * a
	return Vector2(PX_SMALL_W, _px_small_h()) * a


func _rects_pixel() -> Dictionary:
	var a := _a()
	var out := {}
	var sw := _px_stamp_w()
	if not big:
		var cells := Vector2i(roundi(size.x / a), roundi(size.y / a))
		out.frame = Rect2(Vector2.ZERO, Vector2(cells) * a)
		var chip := Rect2(Vector2(5, 5) * a, Vector2(_px_badge_w(_key), 9) * a)
		out.chip = chip
		out.title = Vector2(chip.end.x + 3.0 * a, 5.0 * a)
		out.pitch = Rect2(Vector2(5, 16) * a, Vector2(cells.x - 10, 0) * a)
		if sw > 0:   # on the top edge, as the mood plate sits on the caption's
			out.stamp = Rect2(Vector2(cells.x - 4 - sw, -4) * a, Vector2(sw, 9) * a)
		return out
	var b := _px_big()
	var bar: Rect2i = b.bar
	out.frame = Rect2(Vector2.ZERO, Vector2(int(b.w), int(b.h)) * a)
	out.bar = _u(bar, a)
	var big_chip := Rect2(Vector2(bar.position + Vector2i(4, 2)) * a, Vector2(_px_badge_w(_key), 9) * a)
	out.chip = big_chip
	out.title = Vector2(big_chip.end.x + 4.0 * a, bar.position.y * a)
	if sw > 0:
		out.stamp = Rect2(Vector2(bar.end.x - 4 - sw, bar.position.y + 2) * a, Vector2(sw, 9) * a)
	if b.has("tape"):
		out.bezel = _u(b.bezel, a)
		out.tape = _u(b.tape, a)
	out.pitch = _u(b.pitch, a)
	out.pick = _u(b.pick, a)
	out.back = _u(b.back, a)
	return out


static func _u(r: Rect2i, a: float) -> Rect2:
	return Rect2(Vector2(r.position) * a, Vector2(r.size) * a)


# --- Drawing ----------------------------------------------------------------------------------------

func _draw() -> void:
	if _r.is_empty():
		return
	if _pixel:
		_draw_pixel()
	else:
		_draw_flat()


func _flat_box(bg: Color, border: Color, width: int, radius: int, shadow := 0) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = bg
	box.border_color = border
	box.set_border_width_all(width)
	box.set_corner_radius_all(radius)
	if shadow > 0:
		box.shadow_color = Palette.DESK_SHADOW
		box.shadow_size = shadow
		box.shadow_offset = Vector2(0, 2)
	return box


## `h` >= 0: the text is centred in a row that tall.
func _flat_text(p: Vector2, t: String, px: int, color: Color, font: Font, h := -1.0, align := HORIZONTAL_ALIGNMENT_LEFT,
		width := -1.0) -> void:
	var y := p.y + font.get_ascent(px)
	if h >= 0.0:
		y = p.y + roundf((h - font.get_height(px)) * 0.5) + font.get_ascent(px)
	draw_string(font, Vector2(p.x, y), t, align, width, px, color)


func _flat_chip(r: Rect2, t: String, on: bool, font_px := 14) -> void:
	draw_style_box(_flat_box(Palette.DESK_BAR, Palette.ACCENT if on else Palette.DESK_EDGE, 1, 4), r)
	_flat_text(r.position, t, font_px, Palette.TERM_CHOICE, UiTheme.mono_font(), r.size.y, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)


func _flat_stamp() -> void:
	if not _r.has("stamp"):
		return
	var r: Rect2 = _r.stamp
	var now := mark == &"current"
	draw_style_box(_flat_box(Color(Palette.ACCENT, 0.14) if now else Palette.DESK_BAR_IDLE,
			Palette.ACCENT if now else Palette.DESK_EDGE, 1, 4), r)
	_flat_text(r.position, stamp_text(), 11, Palette.ACCENT if now else Palette.DESK_STATUS, UiTheme.sans_font(true), r.size.y,
			HORIZONTAL_ALIGNMENT_CENTER, r.size.x)


func _draw_flat() -> void:
	var r := Rect2(Vector2.ZERO, size)
	var on := lit or big
	var edge := Palette.ACCENT if on else (Color(Palette.ACCENT, 0.55) if hover else Palette.DESK_EDGE)
	draw_style_box(_flat_box(Color(Palette.DESK_WIN, 0.97), edge, 2 if on else 1, 6, 8 if big else 4), r)
	var sans := UiTheme.sans_font()
	var bold := UiTheme.sans_font(true)
	var chip: Rect2 = _r.chip
	var title_at: Vector2 = _r.title
	var pitch: Rect2 = _r.pitch
	if not big:
		_flat_chip(chip, _key, on or hover)
		_flat_text(title_at, _title, 20, Palette.UI_TEXT if on or hover else Palette.DESK_TITLE, bold, F_CHIP)
		draw_multiline_string(sans, pitch.position + Vector2(0, sans.get_ascent(13)), _pitch, HORIZONTAL_ALIGNMENT_LEFT, pitch.size.x,
				13, -1, Palette.DESK_STATUS)
		_flat_stamp()
		return
	# The title bar (the desktop's focused window), a rule under it.
	var bar: Rect2 = _r.bar
	var top := _flat_box(Palette.DESK_BAR, Palette.DESK_BAR, 0, 0)
	top.corner_radius_top_left = 4
	top.corner_radius_top_right = 4
	draw_style_box(top, bar)
	draw_rect(Rect2(bar.position.x, bar.end.y, bar.size.x, 1.0), Palette.DESK_EDGE)
	_flat_chip(chip, _key, true)
	_flat_text(title_at, _title, 24, Palette.UI_TEXT, bold, F_BAR)
	_flat_stamp()
	if _r.has("tape"):
		var t: Rect2 = _r.tape
		draw_rect(t.grow(1.0), Palette.DESK_EDGE)
		draw_rect(t, Palette.CURTAIN)
	var pitch_px := 18 if _r.has("tape") else 20
	draw_multiline_string(sans, pitch.position + Vector2(0, sans.get_ascent(pitch_px)), _pitch, HORIZONTAL_ALIGNMENT_LEFT,
			pitch.size.x, pitch_px, -1, Palette.UI_SOFT)
	# The keys: pick it (the accent, lit under the mouse) and back.
	var pick: Rect2 = _r.pick
	var hot_pick := _hot == PICK
	draw_style_box(_flat_box(Color(Palette.ACCENT, 0.3 if hot_pick else 0.16), Palette.ACCENT, 1, 5), pick)
	var x := pick.position.x + 12.0
	var chip_y := pick.position.y + (F_BUTTON - 22.0) * 0.5
	for label: String in [_key, "Enter"]:
		var cw := _flat_chip_w(label, 13)
		_flat_chip(Rect2(x, chip_y, cw, 22.0), label, hot_pick, 13)
		x += cw + 6.0
	_flat_text(Vector2(x + 4.0, pick.position.y), "pick it", 15, Palette.ACCENT, bold, F_BUTTON)
	var back_r: Rect2 = _r.back
	var hot_back := _hot == BACK
	draw_style_box(_flat_box(Palette.DESK_TAB_ON if hot_back else Palette.DESK_BAR_IDLE,
			Palette.DESK_STATUS if hot_back else Palette.DESK_EDGE, 1, 5), back_r)
	var esc_w := _flat_chip_w("Esc", 13)
	_flat_chip(Rect2(back_r.position.x + 12.0, chip_y, esc_w, 22.0), "Esc", false, 13)
	_flat_text(Vector2(back_r.position.x + 12.0 + esc_w + 10.0, back_r.position.y), "back", 15,
			Palette.DESK_TITLE if hot_back else Palette.DESK_TITLE_IDLE, bold, F_BUTTON)


## A key cap in the kit (`slice`), the key in `ink`.
func _px_badge(r: Rect2, t: String, slice: StringName, ink: Color) -> void:
	CabinetArt.draw9_rect(self, slice, r, _a())
	var px := px_text(self)
	pixel_text(self, r.position + Vector2(0, pixel_mid(self, r.size.y, px)), t, px, ink, false, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)


func _px_stamp() -> void:
	if not _r.has("stamp"):
		return
	var r: Rect2 = _r.stamp
	var now := mark == &"current"
	CabinetArt.draw9_rect(self, &"cap_gold" if now else &"cap_ink", r, _a())
	var px := px_small(self)
	pixel_text(self, r.position + Vector2(0, pixel_mid(self, r.size.y, px, true)), stamp_text(), px,
			CabinetArt.c(&"ink") if now else CabinetArt.c(&"metal"), true, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)


func _px_pitch(r: Rect2, px: int, color: Color) -> void:
	var f := UiTheme.pixel_font()
	if CabinetArt.minimal():
		color = MinimalArt.text_color(color)   # M66
	var k := scale_of(self)
	draw_set_transform(snap(self, r.position), 0.0, Vector2.ONE / k)
	draw_multiline_string(f, Vector2(0, f.get_ascent(px)), _pitch, HORIZONTAL_ALIGNMENT_LEFT, r.size.x * k, px, -1, color,
			TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND, TextServer.JUSTIFICATION_NONE, TextServer.DIRECTION_AUTO,
			TextServer.ORIENTATION_HORIZONTAL, 1.0)
	draw_set_transform(Vector2.ZERO)


func _draw_pixel() -> void:
	var a := _a()
	var px := px_text(self)
	var chip: Rect2 = _r.chip
	var title_at: Vector2 = _r.title
	var pitch: Rect2 = _r.pitch
	if not big:
		# A plate; its ring shows under the mouse; the gold ring is the one expanded.
		var on := lit or hover
		CabinetArt.draw9_rect(self, &"session" if lit else (&"corner_plate" if hover else &"kill_plate"), _r.frame, a)
		_px_badge(chip, _key, &"cap_gold" if on else &"chip_mint", CabinetArt.c(&"ink"))
		pixel_text(self, title_at + Vector2(0, pixel_mid(self, 9.0 * a, px, true)), _title, px,
				CabinetArt.c(&"gold") if lit else CabinetArt.c(&"slip"), true)
		_px_pitch(pitch, px_small(self), CabinetArt.c(&"metal"))
		_px_stamp()
		return
	# A small cabinet: the body, the marquee as its title bar, the screen's bezel, two keys.
	CabinetArt.draw9_rect(self, &"cab", _r.frame, a)
	var bar: Rect2 = _r.bar
	CabinetArt.draw9_rect(self, &"marq", bar, a)
	_px_badge(chip, _key, &"cap_gold", CabinetArt.c(&"ink"))
	var name_px := px_name(self)
	var title_end: float = (_r.stamp as Rect2).position.x if _r.has("stamp") else bar.end.x - 4.0 * a
	if pixel_w(self, _title, name_px, true) > title_end - 2.0 * a - title_at.x:
		name_px = px
	var ty := title_at.y + pixel_mid(self, bar.size.y, name_px, true)
	if CabinetArt.minimal():   # M66.1: the title in ink on the paper bar, no drop
		pixel_text(self, Vector2(title_at.x, ty), _title, name_px, MinimalArt.INK, true)
	else:
		pixel_text(self, Vector2(title_at.x + a, ty + a), _title, name_px, CabinetArt.c(&"rust"), true)
		pixel_text(self, Vector2(title_at.x, ty), _title, name_px, CabinetArt.c(&"gold"), true)
	_px_stamp()
	if _r.has("bezel"):
		draw_rect(_r.tape, CabinetArt.c(&"night"))
		CabinetArt.draw9_rect(self, &"scr", _r.bezel, a)
	_px_pitch(pitch, px_small(self) if _r.has("bezel") else px, CabinetArt.c(&"slip"))
	var pick: Rect2 = _r.pick
	CabinetArt.draw9_rect(self, &"cta_live" if _hot == PICK else &"cta", pick, a)
	var kb := Rect2(pick.position + Vector2(3, 2) * a, Vector2(_px_badge_w(_key), 9) * a)
	_px_badge(kb, _key, &"cap_ink", CabinetArt.c(&"gold_hi"))
	pixel_text(self, Vector2(kb.end.x + 3.0 * a, pick.position.y + pixel_mid(self, 12.0 * a, px, true)), pick_word, px,
			CabinetArt.c(&"ink"), true)
	var back_r: Rect2 = _r.back
	var hot_back := _hot == BACK
	CabinetArt.draw9_rect(self, &"cta_off", back_r, a)
	var eb := Rect2(back_r.position + Vector2(3, 2) * a, Vector2(_px_badge_w("ESC"), 9) * a)
	_px_badge(eb, "ESC", &"cap_ink", CabinetArt.c(&"mint_hi") if hot_back else CabinetArt.c(&"metal"))
	pixel_text(self, Vector2(eb.end.x + 3.0 * a, back_r.position.y + pixel_mid(self, 12.0 * a, px, true)), "BACK", px,
			CabinetArt.c(&"metal_hi") if hot_back else CabinetArt.c(&"metal"), true)


# --- Input ------------------------------------------------------------------------------------------

## The big card's key under `at` (local): BACK on its back key, else PICK (a click anywhere else
## on the card picks it, as before). Nothing on a small card.
func key_at(at: Vector2) -> StringName:
	if not big:
		return &""
	if _r.has("back") and (_r.back as Rect2).grow(2.0).has_point(at):
		return BACK
	return PICK


func _gui_input(event: InputEvent) -> void:
	var mm := event as InputEventMouseMotion
	if mm != null:
		var h := key_at(mm.position)
		if h != _hot:
			_hot = h
			queue_redraw()
		return
	var mb := event as InputEventMouseButton
	if mb != null and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		if key_at(mb.position) == BACK:
			back.emit()
		else:
			pressed.emit()
