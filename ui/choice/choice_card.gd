class_name ChoiceCard
extends Control
## M61 (PLAN v10 0.10.1 rule 5, 0.10.3 "Choice cards and tapes"): one choice card, drawn in code.
## Small (`big` false): a static card in the row, its key, its name and its pitch. Big: the
## expanded card over the paused game, its preview (a TapePlayer playing the option's tape in the
## look the take names) and the confirm hint. The frame is the look's UI panel once the Pixel
## `ui_panel` is on (the cabinet), else a flat panel in Palette colours; lit when it is the one
## expanded. A left click emits `pressed` (ChoiceRow decides: expand, or confirm). No tween here.

signal pressed

const SMALL := Vector2(260, 118)
const BIG := Vector2(700, 530)         ## with a tape
const BIG_TEXT := Vector2(620, 220)    ## a card with no tape: its name, its pitch, the hint
const TAPE := Vector2(640, 360)   ## 16:9, the tape's view letterboxed into it

var change: Change
var index := 0
var big := false
var lit := false:
	set(value):
		lit = value
		queue_redraw()
var tape_player: TapePlayer   ## big only, null when the option has no tape

var _key: Label
var _title: Label
var _pitch: Label
var _hint: Label
var _stamp: Label   ## M62a: the mark's stamp (set_mark), or null


## M63a: `title` (non-empty) is the name to show instead of the change's own (ChoiceRow's titles).
func setup(c: Change, i: int, p_big := false, hint := "", title := "") -> void:
	change = c
	index = i
	big = p_big
	custom_minimum_size = (BIG if tape_of(c) != null else BIG_TEXT) if big else SMALL
	size = custom_minimum_size
	mouse_filter = Control.MOUSE_FILTER_STOP
	for child in get_children():
		remove_child(child)
		child.queue_free()
	tape_player = null
	_stamp = null
	var pad := 18.0 if big else 12.0
	var col := VBoxContainer.new()
	col.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	col.offset_left = pad
	col.offset_right = -pad
	col.offset_top = pad - 4.0
	col.offset_bottom = -pad + 4.0
	col.add_theme_constant_override(&"separation", 8 if big else 2)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(col)
	var head := HBoxContainer.new()
	head.add_theme_constant_override(&"separation", 10)
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(head)
	_key = _label("[%s]" % key_text(i), 18 if big else 15, Palette.TERM_CHOICE)
	_key.add_theme_font_override(&"font", UiTheme.mono_font())
	head.add_child(_key)
	_title = _label(title if title != "" else title_of(c), 30 if big else 22, Palette.UI_TEXT)
	head.add_child(_title)
	if big:
		var t := tape_of(c)
		if t != null and c.kind == &"hud_layout" and c.take != null:
			# M62c (PLAN v10 0.10.7): a layout card shows that layout drawn small around the tape.
			var lp := LayoutPreview.new()
			lp.name = "Layout"
			lp.custom_minimum_size = TAPE
			lp.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			lp.setup(c.take.id, t)
			tape_player = lp.player
			col.add_child(lp)
		elif t != null:
			tape_player = TapePlayer.new()
			tape_player.name = "Tape"
			tape_player.custom_minimum_size = TAPE
			tape_player.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			tape_player.look = c.take.tape_look if c.take != null else &""
			tape_player.tape = t
			if c.kind == &"hud" and c.take != null:   # M62b: the style drawn over the shared tape
				tape_player.hud = c.take.id
			col.add_child(tape_player)
	_pitch = _label(c.pitch if c != null else "", 20 if big else 13, Color(1, 1, 1, 0.78))
	_pitch.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_pitch.custom_minimum_size.x = custom_minimum_size.x - pad * 2.0
	col.add_child(_pitch)
	if big:
		var fill := Control.new()
		fill.size_flags_vertical = Control.SIZE_EXPAND_FILL
		fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		col.add_child(fill)
		_hint = _label(hint, 16, Palette.ACCENT)
		_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		col.add_child(_hint)
	queue_redraw()


## M62a: the card's stamp. &"current": CURRENT (the look on now, after A3's "no"); &"unbuilt":
## NOT BUILT YET, the card dimmed (ChoiceRow never expands nor picks it); &"": none.
var mark: StringName = &""
const MARK_TEXT := {&"current": "CURRENT", &"unbuilt": "NOT BUILT YET"}


func set_mark(m: StringName) -> void:
	mark = m
	if _stamp != null:
		remove_child(_stamp)
		_stamp.queue_free()
		_stamp = null
	modulate.a = 0.5 if m == &"unbuilt" else 1.0
	if not MARK_TEXT.has(m):
		return
	_stamp = _label(MARK_TEXT[m], 14 if not big else 18, Palette.ACCENT if m == &"current" else Palette.UI_TEXT)
	_stamp.name = "Stamp"
	_stamp.add_theme_color_override(&"font_outline_color", Palette.OUTLINE)
	_stamp.add_theme_constant_override(&"outline_size", 4)
	_stamp.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_stamp.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	# Bottom right (capture review): at the top it ran into a long title (MINIMAL).
	_stamp.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	_stamp.offset_left = -200.0
	_stamp.offset_right = -10.0
	_stamp.offset_top = -30.0
	_stamp.offset_bottom = -6.0
	add_child(_stamp)


func stamp_text() -> String:
	return _stamp.text if _stamp != null else ""


## Card i's key on the player's layout (as PickPanel names it), its number with key hints off.
static func key_text(i: int) -> String:
	return InputSetup.expand_keys("{key:choose_%d}" % (i + 1)) if Settings.key_hints() else str(i + 1)


## The card's name: its take's title, else the change's short name.
static func title_of(c: Change) -> String:
	return c.short_name() if c != null else ""


## The option's tape (its take names it), or null.
static func tape_of(c: Change) -> Tape:
	if c == null or c.take == null or c.take.tape == &"":
		return null
	return Tape.named(c.take.tape)


func title_text() -> String:
	return _title.text if _title != null else ""


func hint_text() -> String:
	return _hint.text if _hint != null else ""


func _label(text: String, font_px: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override(&"font_size", font_px)
	l.add_theme_color_override(&"font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	if Skins.is_on(&"ui_panel") and Skins.current.ui_panel() != null:
		draw_style_box(Skins.current.ui_panel(lit), r)   # the cabinet's own panel
		return
	var box := StyleBoxFlat.new()
	box.bg_color = Palette.UI_PANEL
	box.border_color = Palette.ACCENT if lit else Color(Palette.ACCENT, 0.3)
	box.set_border_width_all(2 if lit else 1)
	box.set_corner_radius_all(6)
	draw_style_box(box, r)


func _gui_input(event: InputEvent) -> void:
	var mb := event as InputEventMouseButton
	if mb != null and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		pressed.emit()
