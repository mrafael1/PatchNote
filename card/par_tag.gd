class_name ParTag
extends Node2D
## M73 (the Timer module): the room's par clock, small, in the HUD row at the top of the game view (art px).
## M116.2: it sits right of the buff bar, centred on the status bar's height, and follows the bar
## as it grows (CardGame.par_tag_at, its top-left; before: a fixed spot under the keys). Gold while it runs, red and blinking in the last seconds, mint when
## the par was beaten, grey when it passed. Nothing outside a timed room. Presentation only.

var module: CardModule


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	process_mode = Node.PROCESS_MODE_ALWAYS
	z_index = 3


## What it shows now: "" nothing, "run", "low", "won", "lost".
func shown() -> String:
	if module == null:
		return ""
	var state := String(module.get(&"clock"))
	return "low" if state == "run" and bool(module.call(&"low")) else state


func _process(_delta: float) -> void:
	if module != null and module.game != null:
		position = module.game.par_tag_at
	queue_redraw()


func _draw() -> void:
	var state := shown()
	if state == "":
		return
	if state == "low" and not SaveGame.reduce_flashing() and int(Time.get_ticks_msec() / 125.0) % 4 == 3:
		return
	var txt := String(module.call(&"text"))
	var tex := KitArt.tex_of("par|%s|%s" % [txt, state], func() -> KitBuf: return KitMods.par_tag(txt, state))
	draw_texture(tex, Vector2.ZERO)
