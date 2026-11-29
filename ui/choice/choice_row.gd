class_name ChoiceRow
extends CanvasLayer
## M61 (PLAN v10 0.10.1 rule 5, 0.10.3 "Choice cards and tapes"): the row of choice cards an open
## ask shows over the game view (FlowAsks opens it; Main wires them). The cards are static, at the
## bottom of the view, under the question; the player roams meanwhile. A click on a card, or its
## number (choose_1..3, by physical key), expands it: the big card over a dim plays its preview,
## one at a time, and the sim pauses (&"preview", PLAN 0.10.6) because the square is hidden under
## it. A second action confirms: the same number again, a click on the big card, or Enter. Another
## number or card swaps the preview; Esc, or a click on the dim, folds it back and play goes on.
## `confirmed(index)` fires once; the ask applies it on the sim's next tick (an input on a tick).
##
## Drawn in code (ChoiceCard, TapePlayer), colours through Palette, the Pixel UI panel once the
## look's `ui_panel` is on. The expand's grow is a real-time tween, skipped under reduce
## flashing; nothing flashes. The row never reads or writes the sim besides its pause reason.
##
## M62b (M62a's rough spots): while the player stands under the question or the cards, the column
## fades to FADED (it reads player's place on the canvas, set by Main; presentation only), back
## once it walks out; the change eases over FADE_S, instant under reduce flashing. The hint line is
## brighter, with a thicker outline, so it reads over Pixel's brick wall.

signal confirmed(index: int)
signal previewed(index: int)

const LAYER := 74     ## over the HUD (50), the mascot (60) and the pick panel (72), under the debrief (95)
const PAUSE := &"preview"
const INPUT_DELAY := 0.3   ## real seconds after opening before a key or click counts
const GROW_S := 0.14
const GAP := 16
const BOTTOM := 22.0
## M62b: the column's alpha while the player is under it, and the ease's time (real seconds).
const FADED := 0.3
const FADE_S := 0.15
const HINT_ALPHA := 0.9

var question := ""
var options: Array[Change] = []
var marks := {}   ## M62a: change id -> &"current" / &"unbuilt"
var titles := {}  ## M63a: change id -> the name its card shows (FlowAsks.titles), else its own
var expanded := -1
var input_delay := INPUT_DELAY   ## tests set 0
var cards: Array[ChoiceCard] = []
var big: ChoiceCard
## M62b: the live player (Main sets it); the column fades while it stands under it.
var player: Node2D

var _open := false
var _done := false
var _opened_msec := 0
var _root: Control
var _dim: ColorRect
var _head: Label
var _row: HBoxContainer
var _hint: Label
var _column: VBoxContainer
var _big_holder: CenterContainer


func _ready() -> void:
	layer = LAYER
	process_mode = Node.PROCESS_MODE_ALWAYS
	_root = Control.new()
	_root.name = "Choice"
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.visible = false
	UiTheme.apply(_root)
	add_child(_root)
	_dim = ColorRect.new()
	_dim.name = "Dim"
	_dim.color = Color(Palette.SCRIM, 0.72)
	_dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_dim.visible = false
	_dim.gui_input.connect(_on_dim_input)
	_root.add_child(_dim)
	_big_holder = CenterContainer.new()
	_big_holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_big_holder.offset_bottom = -(ChoiceCard.SMALL.y + BOTTOM + 8.0)
	_big_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_big_holder)
	var column := VBoxContainer.new()
	_column = column
	column.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	column.offset_bottom = -BOTTOM
	column.alignment = BoxContainer.ALIGNMENT_END
	column.add_theme_constant_override(&"separation", 6)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(column)
	_head = Label.new()
	_head.name = "Question"
	_head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_head.add_theme_font_size_override(&"font_size", 22)
	_head.add_theme_color_override(&"font_color", Palette.UI_TEXT)
	_head.add_theme_color_override(&"font_outline_color", Palette.OUTLINE)
	_head.add_theme_constant_override(&"outline_size", 6)
	_head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(_head)
	_row = HBoxContainer.new()
	_row.name = "Cards"
	_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_row.add_theme_constant_override(&"separation", GAP)
	_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(_row)
	_hint = Label.new()
	_hint.name = "Hint"
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.add_theme_font_size_override(&"font_size", 14)
	_hint.add_theme_color_override(&"font_color", Color(1, 1, 1, HINT_ALPHA))
	_hint.add_theme_color_override(&"font_outline_color", Palette.OUTLINE)
	_hint.add_theme_constant_override(&"outline_size", 6)
	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(_hint)
	Skins.hub.skin_changed.connect(_on_skin_changed)


func _exit_tree() -> void:
	if Skins.hub.skin_changed.is_connected(_on_skin_changed):
		Skins.hub.skin_changed.disconnect(_on_skin_changed)
	if RunState.is_paused_for(PAUSE):
		RunState.set_pause(PAUSE, false)   # never leak the preview's pause to the next scene


## Shows the question and its cards (static, nothing expanded). M62a: `p_marks` (change id ->
## &"current" or &"unbuilt", FlowAsks.marks) stamps cards: CURRENT (the last pick of this fork), or
## NOT BUILT YET (shown, dimmed, never expanded nor picked).
func open(p_question: String, p_options: Array[Change], p_marks := {}, p_titles := {}) -> void:
	question = p_question
	options = p_options.duplicate()
	marks = p_marks.duplicate()
	titles = p_titles.duplicate()
	expanded = -1
	_open = true
	_done = false
	_opened_msec = Time.get_ticks_msec()
	_head.text = question
	_build_cards()
	_set_big(-1)
	_hint.text = "%s or click: preview" % " / ".join(_keys())
	_root.visible = true


func close() -> void:
	_open = false
	expanded = -1
	_set_big(-1)
	_root.visible = false
	RunState.set_pause(PAUSE, false)


func is_open() -> bool:
	return _open


func is_expanded() -> bool:
	return _open and expanded >= 0


## Keys and clicks count once the input delay is over.
func ready_for_input() -> bool:
	return _open and not _done and Time.get_ticks_msec() - _opened_msec >= int(input_delay * 1000.0)


## A click on card i or its number: expand it, or confirm it when it is the one expanded.
func press(i: int) -> bool:
	if not _open or _done or i < 0 or i >= options.size():
		return false
	if locked(i):   # M62a: not built yet: it stays small, the hint says so
		_hint.text = "%s: not built yet" % String(titles.get(options[i].id, ChoiceCard.title_of(options[i])))
		return false
	if expanded == i:
		return confirm()
	expand(i)
	return true


## M62a: card i cannot be picked (marked unbuilt).
func locked(i: int) -> bool:
	return i >= 0 and i < options.size() and marks.get(options[i].id, &"") == &"unbuilt"


func expand(i: int) -> void:
	if not _open or i < 0 or i >= options.size() or locked(i):
		return
	expanded = i
	_set_big(i)
	RunState.set_pause(PAUSE, true)
	previewed.emit(i)


## Folds the big card back; play goes on.
func collapse() -> void:
	if expanded < 0:
		return
	expanded = -1
	_set_big(-1)
	RunState.set_pause(PAUSE, false)


## The expanded card is the answer (once): the row folds, the sim runs, the ask applies it.
func confirm() -> bool:
	if not _open or _done or expanded < 0:
		return false
	var i := expanded
	_done = true
	collapse()
	_hint.text = ""
	confirmed.emit(i)
	return true


func _keys() -> Array[String]:
	var out: Array[String] = []
	for i in options.size():
		out.append(ChoiceCard.key_text(i))
	return out


func _build_cards() -> void:
	for c in _row.get_children():
		_row.remove_child(c)
		c.queue_free()
	cards.clear()
	for i in options.size():
		var card := ChoiceCard.new()
		card.name = "Card%d" % (i + 1)
		card.setup(options[i], i, false, "", String(titles.get(options[i].id, "")))
		card.set_mark(StringName(marks.get(options[i].id, &"")))
		card.pressed.connect(func() -> void:
			if ready_for_input():
				press(i))
		_row.add_child(card)
		cards.append(card)


func _set_big(i: int) -> void:
	for j in cards.size():
		cards[j].lit = j == i
	if big != null:
		_big_holder.remove_child(big)
		big.queue_free()
		big = null
	_dim.visible = i >= 0
	_head.visible = i < 0   # the big card has its own name and hint
	_hint.visible = i < 0
	if i < 0:
		return
	var key := ChoiceCard.key_text(i)
	big = ChoiceCard.new()
	big.name = "Big"
	big.setup(options[i], i, true, "%s again, Enter or click: pick it   ·   Esc: back" % key,
			String(titles.get(options[i].id, "")))
	big.set_mark(StringName(marks.get(options[i].id, &"")))
	big.lit = true
	big.pressed.connect(func() -> void:
		if ready_for_input():
			confirm())
	_big_holder.add_child(big)
	if not SaveGame.reduce_flashing() and is_inside_tree():
		big.pivot_offset = big.custom_minimum_size * 0.5
		big.scale = Vector2.ONE * 0.94
		big.modulate.a = 0.0
		var tw := big.create_tween().set_ignore_time_scale(true).set_parallel(true)
		tw.tween_property(big, ^"scale", Vector2.ONE, GROW_S)
		tw.tween_property(big, ^"modulate:a", 1.0, GROW_S)


## M62b: the player stands under the question or the cards (row open, nothing expanded).
func covered() -> bool:
	if not _open or expanded >= 0 or player == null or not is_instance_valid(player) or not player.is_inside_tree():
		return false
	var at := player.get_global_transform_with_canvas().origin
	for c: Control in [_head, _row]:
		if c.visible and c.get_global_rect().grow(8.0).has_point(at):
			return true
	return false


func _process(delta: float) -> void:
	if _column == null:
		return
	var want := FADED if covered() else 1.0
	var a := _column.modulate.a
	if is_equal_approx(a, want):
		return
	if SaveGame.reduce_flashing() or FADE_S <= 0.0:
		a = want
	else:
		a = move_toward(a, want, delta * (1.0 - FADED) / FADE_S)
	_column.modulate.a = a


func _on_dim_input(event: InputEvent) -> void:
	var mb := event as InputEventMouseButton
	if mb != null and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
		_dim.accept_event()
		collapse()


func _on_skin_changed(_skin: ArtSkin) -> void:
	for c in cards:
		c.queue_redraw()
	if big != null:
		big.queue_redraw()


## Keys first (_input: before the pause menu's Esc and the game's own reads). Only while open.
func _input(event: InputEvent) -> void:
	if not _open or _done or event.is_echo() or not event.is_pressed():
		return
	if expanded >= 0 and (event.is_action_pressed(&"pause") or event.is_action_pressed(&"ui_cancel")):
		get_viewport().set_input_as_handled()
		collapse()
		return
	if expanded >= 0 and event is InputEventKey and event.is_action_pressed(&"ui_accept"):
		get_viewport().set_input_as_handled()
		if ready_for_input():
			confirm()
		return
	for i in options.size():
		if event.is_action_pressed(StringName("choose_%d" % (i + 1))):
			get_viewport().set_input_as_handled()
			if ready_for_input():
				press(i)
			return
