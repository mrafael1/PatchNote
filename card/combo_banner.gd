class_name ComboBanner
extends Node2D
## M92 (readability pass, owner 2026-12-07): the one place a combo is called out, at the top of
## the room view (art px; this node is the banner's top centre).
## Two things land here: a SECRET COMBO (a card-wide interaction of CardCombos.TABLE, the first
## time it forms in a run) and a SNAP (a boost of CardCombos.BOOSTS, as its teeth bite).
## They never stack and never show twice:
## - one banner at a time; a second one waits its turn (the queue);
## - a snap that comes with a secret combo (before it or while it shows) is not a banner of its
##   own: it hangs under the SECRET COMBO plate as a smaller tab;
## - a snap alone shows the same strip as the tab, without the plate ("COMBO", tag, readout).
## Real seconds (the install's slow-down does not stretch it). Nothing stops.
## reduce_flashing: no drop, no white frame, no sweep; the banner shows and goes.

const LIFE := 2.6            ## seconds a banner shows
const SNAP_LIFE := 1.8       ## ...a snap alone
const DROP := 0.14           ## the drop-in
const FADE := 0.3            ## the fade at the end
const FLASH := 0.07          ## the plate's white frame as it lands
const SWEEP := 0.45          ## the glint crossing the plate, after the flash
const SUB_IN := 0.16         ## the tab sliding out from under the plate
const SUB_HOLD := 1.4        ## a tab that came late still shows this long
const MERGE := 0.9           ## a combo arriving this soon after a lone snap takes it as its tab

## What shows now and what waits: {secret, src, snap, readout, snap_src, sub_at} (secret "": a
## snap alone; snap "": no tab; sub_at: the banner's age when the tab came).
var queue: Array = []
var age := 0.0
var _last := -1


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	process_mode = Node.PROCESS_MODE_ALWAYS
	z_index = 31   # over the rule banner
	visible = false


func showing() -> Dictionary:
	return queue[0] if not queue.is_empty() else {}


## The banner shows a SECRET COMBO plate now.
func is_secret() -> bool:
	return not queue.is_empty() and String(queue[0]["secret"]) != ""


func life() -> float:
	if queue.is_empty():
		return 0.0
	var e: Dictionary = queue[0]
	if String(e["secret"]) == "":
		return SNAP_LIFE
	# A tab that came late is held long enough to be read.
	return maxf(LIFE, float(e["sub_at"]) + SUB_HOLD) if String(e["snap"]) != "" else LIFE


static func _entry(secret_name: String, snap_tag: String) -> Dictionary:
	var row := CardCombos.boost_row(snap_tag)
	return {"secret": secret_name, "src": CardCombos.source(secret_name) if secret_name != "" else "",
		"snap": snap_tag, "readout": String(row[4]) if row.size() > 4 else "",
		"snap_src": CardCombos.source(snap_tag) if snap_tag != "" else "", "sub_at": 0.0}


## A secret combo formed. It takes the lone snap on screen as its tab if that one just came;
## otherwise it is the next banner.
func secret(name: String) -> void:
	for e: Dictionary in queue:
		if String(e["secret"]) == name:
			return
	if queue.size() == 1 and String(queue[0]["secret"]) == "" and age < MERGE:
		var tag := String(queue[0]["snap"])
		queue[0] = _entry(name, tag)
		age = 0.0
	else:
		queue.append(_entry(name, ""))
	_wake()


## A snap bit. It hangs under the newest SECRET COMBO plate that has no tab yet; without one it
## is a small banner of its own.
func snap(tag: String) -> void:
	for e: Dictionary in queue:
		if String(e["snap"]) == tag:
			return
	for i in range(queue.size() - 1, -1, -1):
		var e: Dictionary = queue[i]
		if String(e["secret"]) != "" and String(e["snap"]) == "":
			var s := _entry(String(e["secret"]), tag)
			s["sub_at"] = age if i == 0 else 0.0
			queue[i] = s
			_wake()
			return
	queue.append(_entry("", tag))
	_wake()


func clear() -> void:
	queue.clear()
	visible = false


func _wake() -> void:
	if not visible:
		age = 0.0
		_last = -1
	visible = true
	queue_redraw()


## Moves the banner by `real` seconds: the next one in the queue when this one is over.
func advance(real: float) -> void:
	if queue.is_empty():
		return
	age += real
	if age >= life():
		queue.pop_front()
		age = 0.0
		visible = not queue.is_empty()


func _process(_delta: float) -> void:
	if queue.is_empty():
		return
	var now := Time.get_ticks_msec()
	if _last >= 0:
		advance(mini(now - _last, 50) / 1000.0)
	_last = now
	queue_redraw()


## The tab's slide, 0 (hidden under the plate) .. 1 (out).
func sub_out() -> float:
	if queue.is_empty() or String(queue[0]["snap"]) == "":
		return 0.0
	if SaveGame.reduce_flashing():
		return 1.0
	return clampf((age - float(queue[0]["sub_at"]) - (DROP + FLASH if float(queue[0]["sub_at"]) <= 0.0 else 0.0)) / SUB_IN, 0.0, 1.0)


func _draw() -> void:
	if queue.is_empty():
		return
	var e: Dictionary = queue[0]
	var calm := SaveGame.reduce_flashing()
	var a := 1.0 if calm else clampf((life() - age) / FADE, 0.0, 1.0)
	var dy := 0.0 if calm else -roundf((1.0 - clampf(age / DROP, 0.0, 1.0)) * 12.0)
	var white := not calm and age >= DROP and age < DROP + FLASH
	var name := String(e["secret"])
	var tag := String(e["snap"])
	var src := String(e["src"])
	var rd := String(e["readout"])
	var ssrc := String(e["snap_src"])
	if name == "":
		var st := KitArt.tex_of("combo_snap|%s|%d" % [tag, int(white)], func() -> KitBuf:
			var b := KitReadout.combo_sub(tag, rd, ssrc, false)
			return b.flashed() if white else b)
		draw_texture(st, Vector2(-roundf(st.get_width() / 2.0), dy), Color(1, 1, 1, a))
		return
	var plate := KitArt.tex_of("combo_plate|%s|%d" % [name, int(white)], func() -> KitBuf:
		var b := KitReadout.combo_plate(name, src)
		return b.flashed() if white else b)
	var px := -roundf(plate.get_width() / 2.0)
	if tag != "":
		# The tab first: the plate covers it while it slides out.
		var sub := KitArt.tex_of("combo_sub|%s" % tag, func() -> KitBuf: return KitReadout.combo_sub(tag, rd, ssrc))
		var out := sub_out()
		if out > 0.0:
			var sy := dy + plate.get_height() - 1.0 - roundf((1.0 - out) * (sub.get_height() - 1.0))
			draw_texture(sub, Vector2(-roundf(sub.get_width() / 2.0), sy), Color(1, 1, 1, a))
	draw_texture(plate, Vector2(px, dy), Color(1, 1, 1, a))
	if calm or white:
		return
	# The glint: a slanted light bar crossing the plate once, then two sparks off its top corners.
	var t := (age - DROP - FLASH) / SWEEP
	if t >= 0.0 and t < 1.0:
		var gx := px + roundf(t * (plate.get_width() + 8.0)) - 8.0
		for j in range(2, plate.get_height() - 2):
			var x := gx + float((plate.get_height() - j) / 3)
			if x >= px + 2.0 and x <= px + plate.get_width() - 5.0:
				draw_rect(Rect2(x, dy + j, 3, 1), Color(1, 1, 1, 0.3 * a))
	var k := int((age - DROP) / 0.08)
	if age >= DROP and k < 3:
		var sp := KitArt.tex("fx_glint", k)
		draw_texture(sp, Vector2(px - 2.0, dy - 3.0))
		draw_texture(sp, Vector2(px + plate.get_width() - 3.0, dy - 3.0))
