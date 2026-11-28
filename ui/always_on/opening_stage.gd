class_name OpeningStage
extends Control
## M60a (PLAN v10 0.10.2, the opening): what the desktop shows where the game window will be,
## before it exists: the blob, large, alone on the desktop, with its speech bubble above it.
## The bubble repeats every line the AI says in the chat (GameHost routes TerminalPanel.voiced
## here while no game is attached), typed at the text speed. O4's burst of joy: the blob jumps
## for joy and pixel sparks fly out with a short flash; under reduce flashing no flash and no
## sparks, only the blob's happy face and a soft ring that fades.
##
## Presentation only: real time, no RNG (the sparks are placed by their index), it reads no
## game state. Colours through Palette. Mouse: ignored.

const BLOB_SCALE := 2.2
const BUBBLE_FONT := 20
const BUBBLE_MAX_W := 460.0
const BUBBLE_GAP := 18.0         ## from the bubble's bottom to the blob's top
const BURST_S := 1.1
const SPARKS := 18
const SPARK_REACH := 260.0
const FLASH_S := 0.18
const HOP := 26.0                ## the joy hop's height (px), gentle: none

var body: MascotBody
var text := ""                   ## the line in the bubble
var shown: Array[String] = []    ## every line the bubble showed (tests)
var gentle := false              ## reduce flashing, read when the burst starts
var burst_t := -1.0              ## seconds into the burst (-1: none)

var _bubble: PanelContainer
var _label: Label
var _chars := 0.0
var _last_usec := 0


func _ready() -> void:
	name = "OpeningStage" if name == "" else name
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS
	body = MascotBody.make(&"blob")
	body.gentle = SaveGame.reduce_flashing()
	body.scale = Vector2.ONE * BLOB_SCALE
	add_child(body)
	_bubble = PanelContainer.new()
	_bubble.name = "Bubble"
	_bubble.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bubble.add_theme_stylebox_override(&"panel", Mascot.bubble_style())
	_bubble.visible = false
	add_child(_bubble)
	_label = Label.new()
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label.add_theme_font_size_override(&"font_size", BUBBLE_FONT)
	_label.add_theme_color_override(&"font_color", MascotBody.INK)
	_bubble.add_child(_label)
	_last_usec = Time.get_ticks_usec()
	resized.connect(_place)
	_place()


## The blob's centre in this control (the bubble sits above it).
func blob_center() -> Vector2:
	return Vector2(size.x * 0.5, size.y * 0.58)


## A line the AI said (the chat's): it types in the bubble; the blob's face follows the line.
func say(t: String, expression: StringName = &"idle") -> void:
	text = t
	shown.append(t)
	_chars = 0.0 if Settings.type_cps() > 0.0 else float(t.length())
	_label.text = t
	_label.visible_characters = int(_chars)
	_label.custom_minimum_size.x = Mascot.bubble_width(t, BUBBLE_FONT, BUBBLE_MAX_W)
	_bubble.visible = true
	_bubble.reset_size()
	if body != null:
		body.set_expression(expression if expression in Line.EXPRESSIONS else &"idle")
		body.say_start()
	_place()


## The bubble is typing (tests).
func typing() -> bool:
	return text != "" and _chars < text.length()


## O4: the burst of joy starts now. `p_gentle`: reduce flashing (no flash, no sparks, no hop).
func burst(p_gentle: bool) -> void:
	gentle = p_gentle
	burst_t = 0.0
	if body != null:
		body.gentle = p_gentle
		body.set_expression(&"happy")
	queue_redraw()


func bursting() -> bool:
	return burst_t >= 0.0 and burst_t < BURST_S


## The burst's flash (0..1) now; always 0 under reduce flashing.
func flash_alpha() -> float:
	if gentle or burst_t < 0.0 or burst_t >= FLASH_S:
		return 0.0
	return 0.8 * (1.0 - burst_t / FLASH_S)


## How many sparks fly now; none under reduce flashing.
func spark_count() -> int:
	return 0 if gentle or not bursting() else SPARKS


## The hop (px above rest) now; none under reduce flashing.
func hop() -> float:
	if gentle or not bursting():
		return 0.0
	var t := burst_t / BURST_S
	return HOP * absf(sin(t * PI * 3.0)) * (1.0 - t)


func _process(_delta: float) -> void:
	var now := Time.get_ticks_usec()
	var dt := (now - _last_usec) / 1000000.0
	_last_usec = now
	step(dt)


## One tick (tests call it with a chosen delta).
func step(dt: float) -> void:
	if typing():
		var cps := Settings.type_cps()
		_chars = float(text.length()) if cps <= 0.0 else minf(text.length(), _chars + cps * dt)
		_label.visible_characters = int(_chars)
		if not typing() and body != null:
			body.say_end()
	if burst_t >= 0.0:
		burst_t += dt
		if burst_t >= BURST_S:
			burst_t = BURST_S
		_place()
		queue_redraw()


func _place() -> void:
	if body == null or _bubble == null:
		return
	var c := blob_center()
	body.position = c - Vector2(0, hop())
	var bs := _bubble.get_combined_minimum_size()
	var top := c.y - 50.0 * BLOB_SCALE - BUBBLE_GAP - bs.y
	_bubble.position = Vector2(roundf(c.x - bs.x * 0.5), roundf(maxf(8.0, top)))
	_bubble.size = bs


func _draw() -> void:
	if burst_t < 0.0:
		return
	var c := blob_center()
	var t := clampf(burst_t / BURST_S, 0.0, 1.0)
	if gentle:   # reduce flashing: one soft ring that fades, nothing flashes or flies
		draw_arc(c, 60.0 * BLOB_SCALE, 0.0, TAU, 48, Color(Palette.ACCENT, 0.35 * (1.0 - t)), 3.0)
		return
	var f := flash_alpha()
	if f > 0.0:
		draw_circle(c, 70.0 * BLOB_SCALE, Color(1, 1, 1, f * 0.5))
	var colors: Array[Color] = [Palette.ACCENT, Palette.PICKUP, Palette.TERM_CMD, Palette.BUBBLE]
	for i in spark_count():
		var a := TAU * float(i) / SPARKS + 0.35 * float(i % 3)
		var reach := SPARK_REACH * (0.55 + 0.15 * float(i % 4)) * ease(t, 0.4)
		var p := c + Vector2.from_angle(a) * reach + Vector2(0, 90.0 * t * t)
		var s := roundf(lerpf(10.0, 3.0, t))
		var col := colors[i % colors.size()]
		draw_rect(Rect2((p - Vector2(s, s) * 0.5).round(), Vector2(s, s)), Color(col, 1.0 - t))
	draw_arc(c, lerpf(40.0, 120.0, t) * BLOB_SCALE, 0.0, TAU, 48, Color(1, 1, 1, 0.6 * (1.0 - t)), 3.0)
