extends Control
## M64.16 (owner: "the chat panel does not slide out for each choice"): an ask's chat propositions
## (ChatAsk: a HUD pass's CONFIRM, IT'S PERFECT / REWORK, the boss's "go again" buttons) as buttons in
## the game view while the chat is on its tab. The question is in the AI's bubble; the chat still logs
## the ask and shows the same buttons when the player opens it (Enter, or a click on the tab). A click
## on a button is the terminal's `chosen`, as a click on its chat button; the number keys are ChatAsk's.
## A child of the host over the view. Presentation only: real time, no RNG, nothing written to the sim.

const W := 300.0        ## a button's width, design px
const H := 52.0
const GAP := 14.0
const BOTTOM := 150.0   ## the row's top, design px over the view's bottom edge

var frame: Node   ## the CabinetFrame
var hover := -1
var _down := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func _exit_tree() -> void:
	if _down:
		HumanInput.hud_drag = false


func _terminal() -> TerminalPanel:
	return frame.host.get(&"terminal") as TerminalPanel if frame != null and is_instance_valid(frame) and frame.host != null else null


## The open propositions' words ([] none, or the play gate's own pill).
func choices() -> Array:
	var t := _terminal()
	if t == null:
		return []
	var st: Dictionary = frame.chat_view.call(&"state") if frame.chat_view != null and is_instance_valid(frame.chat_view) else {}
	return st.get("choices", []) if not bool(st.get("gate", false)) else []


## The buttons show: the cabinet is on, the chat is on its tab, and an ask has propositions.
func shown() -> bool:
	return frame != null and is_instance_valid(frame) and bool(frame.on) and frame.layout.has("view") \
			and not bool(frame.call(&"chat_open")) and not choices().is_empty()


## One large CONFIRM (a HUD pass), else a row of buttons.
func confirm_style() -> bool:
	var t := _terminal()
	return t != null and t.ask_style == &"confirm"


## The buttons' boxes, window px: a row over the view's bottom edge, clear of the AI's bubble.
func rects() -> Array[Rect2]:
	var out: Array[Rect2] = []
	var n := choices().size()
	if n == 0 or frame == null or not frame.layout.has("view"):
		return out
	var s: float = frame.s()
	var v: Rect2 = frame.layout.view
	var left := v.position.x
	var cap: Rect2 = frame.layout.get("cap", Rect2())
	if cap.size.x > 0.0 and cap.end.y > v.end.y - (BOTTOM + 10.0) * s:
		left = cap.end.x + 12.0 * s   # BOTTOM: the bubble is in that corner
	var w := (W * (1.3 if confirm_style() else 1.0)) * s
	var total := n * w + (n - 1) * GAP * s
	var x := maxf(left, (left + v.end.x - total) * 0.5)
	var y := v.end.y - BOTTOM * s - maxf(0.0, float(frame.call(&"strip_room")) * float(frame.art()) - 60.0 * s)
	for i in n:
		out.append(Rect2(Vector2(x + i * (w + GAP * s), y).round(), Vector2(w, H * s).round()))
	return out


func button_at(at: Vector2) -> int:
	if not shown():
		return -1
	var rs := rects()
	for i in rs.size():
		if rs[i].has_point(at):
			return i
	return -1


## Button i pressed: the terminal's `chosen` (ChatAsk hears it, as from the chat's own button).
func press(i: int) -> bool:
	var t := _terminal()
	if t == null or i < 0 or i >= choices().size():
		return false
	t.chosen.emit(i)
	return true


func _input(event: InputEvent) -> void:
	var mb := event as InputEventMouseButton
	if mb != null and mb.button_index == MOUSE_BUTTON_LEFT:
		if mb.pressed:
			var i := button_at(mb.position)
			if i >= 0:
				_down = true
				HumanInput.hud_drag = true   # the press is ours: no shot
				get_viewport().set_input_as_handled()
				press(i)
		elif _down:
			_down = false
			HumanInput.hud_drag = false
			get_viewport().set_input_as_handled()
		return
	var mm := event as InputEventMouseMotion
	if mm != null:
		var h := button_at(mm.position)
		if h != hover:
			hover = h
			queue_redraw()


func _process(_delta: float) -> void:
	var on := shown()
	if visible != on:
		visible = on
	if on:
		queue_redraw()


func _draw() -> void:
	if not shown():
		return
	var a: float = frame.art()
	var s: float = frame.s()
	var words := choices()
	var rs := rects()
	var big := confirm_style()
	var size := CabinetLayout.text_px(3 if big else 2, s)
	for i in rs.size():
		var r := rs[i]
		var lit := hover == i or big
		CabinetArt.draw9_rect(self, &"cap_gold" if lit else &"corner_plate", r, a)
		var key := ChoiceCard.key_text(i)
		var kw := 0.0
		if not big:
			var box := Rect2(r.position + Vector2(10, 8) * s, Vector2(36, 36) * s)
			CabinetArt.draw9_rect(self, &"chip_mint", box, a)
			RailFrame.text(self, Vector2(box.position.x, box.position.y + (box.size.y - size) * 0.5 - s), key, size, CabinetArt.c(&"ink"),
					true, HORIZONTAL_ALIGNMENT_CENTER, box.size.x)
			kw = 46.0 * s
		var word := String(words[i]).to_upper()
		var ts := RailFrame.fit(word, size, r.size.x - kw - 16.0 * s, true, 11)
		RailFrame.text(self, Vector2(r.position.x + kw, r.position.y + (r.size.y - ts) * 0.5 - s), word, ts,
				CabinetArt.c(&"ink") if lit else CabinetArt.c(&"slip"), true, HORIZONTAL_ALIGNMENT_CENTER, r.size.x - kw)
