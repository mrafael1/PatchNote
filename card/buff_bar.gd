class_name BuffBar
extends Node2D
## M93 (a mockup), M94 (owner 2026-12-07: in the live run; CardGame makes it and keeps it true to
## the card): what is
## on, at a glance, beside the status bar: one 16 x 16 chip per active secret combo (green rim),
## snap (orange rim) and timed buff (the module's colour, a 2 px bar of its time left).
## Art px, its origin the bar's top-left. The combo banner's chips dock here (`take`), the bar's
## rim flashes as one lands. The pointer on a chip (`mouse`, the parent's art px) shows the rack's
## dark tags under it: the name, then the readout.
## Real time, no RNG. reduce_flashing: no flash.

signal landed(kind: String, src: String)   ## a chip docked (the status bar flashes, the cables pulse)

const MIN_SLOTS := 4
const FLASH_MS := 150

## [{kind: "secret" | "snap" | "timed", name, readout, src, life, left}] (life 0: permanent).
var chips: Array = []
var mouse := Vector2.INF
var _flash_at := -100000
var _last := -1


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	process_mode = Node.PROCESS_MODE_ALWAYS


func slots() -> int:
	return maxi(MIN_SLOTS, chips.size())


func size() -> Vector2i:
	return KitRoute.bar_size(slots())


## Where the next chip will sit (this node's parent's art px, the chip's top-left), `ahead` chips
## after the ones already docked.
func next_at(ahead := 0) -> Vector2:
	return position + Vector2(KitRoute.slot_at(chips.size() + ahead))


func has(name: String) -> bool:
	for c: Dictionary in chips:
		if String(c["name"]) == name:
			return true
	return false


## A chip docks (a timed one restarts if it is already there). `seconds` 0: permanent.
func add(kind: String, name: String, readout: String, src: String, seconds := 0.0) -> void:
	for c: Dictionary in chips:
		if String(c["name"]) == name:
			c["left"] = seconds
			c["life"] = seconds
			return
	chips.append({"kind": kind, "name": name, "readout": readout, "src": src, "icon": icon_id(kind, name, src), "life": seconds, "left": seconds})
	_flash_at = Time.get_ticks_msec()
	landed.emit(kind, src)
	queue_redraw()


## A combo banner entry is over: its secret combo and each of its snaps dock.
func take(e: Dictionary) -> void:
	if String(e["secret"]) != "":
		add("secret", String(e["secret"]), "", String(e["src"]))
	for st: Array in ComboBanner.strips(e):
		add("snap", String(st[0]), String(st[1]), String(st[2]))


## M94: the timed buffs running now, [[name, readout, src, seconds left, seconds in all], ...]: a
## new one docks, a running one takes its time from here, one that is over leaves. The run calls
## this every frame (these chips are "live": the bar does not count them down itself).
func sync_timed(list: Array) -> void:
	var names := {}
	for t: Array in list:
		var name := String(t[0])
		names[name] = true
		if not has(name):
			add("timed", name, String(t[1]), String(t[2]), maxf(float(t[4]), 0.01))
		for c: Dictionary in chips:
			if String(c["name"]) == name:
				c["readout"] = String(t[1])
				c["left"] = float(t[3])
				c["life"] = maxf(float(t[4]), 0.01)
				c["live"] = true
	for c: Dictionary in chips.duplicate():
		if bool(c.get("live", false)) and not names.has(String(c["name"])):
			drop(String(c["name"]))


## M94: only the secret combos and snaps in `on` stay (the card changed: a lost one leaves).
func keep_combos(on: Dictionary) -> void:
	for c: Dictionary in chips.duplicate():
		if String(c["kind"]) != "timed" and not on.has(String(c["name"])):
			drop(String(c["name"]))


func drop(name: String) -> void:
	chips = chips.filter(func(c: Dictionary) -> bool: return String(c["name"]) != name)
	queue_redraw()


func clear() -> void:
	chips.clear()
	queue_redraw()


## M94: the module whose icon a chip shows: a snap's is its second member (two snaps of one source,
## AUTO FIRE ++ and HAIR TRIGGER, would wear the same icon otherwise); the others their source's.
static func icon_id(kind: String, name: String, src: String) -> String:
	if kind == "snap":
		var row := CardCombos.boost_row(name)
		if row.size() > 1:
			return String((row[1] as Array)[1])
	return src


## The rim a chip of `kind` wears (5 colours): green a secret combo, orange a snap, the source
## module's colour a timed buff.
static func rim_of(kind: String, src: String) -> Array:
	if kind == "secret":
		return KitArt.ramp("lime")
	if kind == "snap":
		return KitArt.ramp("orange")
	return KitStates.ramp(src, CardModules.tag_of(src))


## A chip's texture (the banner draws the same one as it flies in).
static func chip_tex(kind: String, src: String, frac := -1.0, white := false) -> Texture2D:
	var step := -1 if frac < 0.0 else clampi(ceili(frac * 12.0), 0, 12)
	return KitArt.tex_of("buff_chip|%s|%s|%d|%d" % [kind, src, step, int(white)], func() -> KitBuf:
		var icon := KitCard.icon(src, CardModules.tag_of(src)) if src != "" else null
		return KitRoute.buff_chip(icon, rim_of(kind, src), step / 12.0 if step >= 0 else -1.0, white))


## The chip under the pointer (-1: none).
func hovered() -> int:
	if mouse == Vector2.INF:
		return -1
	for i in chips.size():
		if Rect2(position + Vector2(KitRoute.slot_at(i)), Vector2(KitRoute.CHIP, KitRoute.CHIP)).has_point(mouse):
			return i
	return -1


func advance(real: float) -> void:
	var gone: Array = []
	for c: Dictionary in chips:
		if float(c["life"]) > 0.0 and not bool(c.get("live", false)):
			c["left"] = float(c["left"]) - real
			if float(c["left"]) <= 0.0:
				gone.append(String(c["name"]))
	for n: String in gone:
		drop(n)


func _process(_delta: float) -> void:
	var now := Time.get_ticks_msec()
	if _last >= 0:
		advance(mini(now - _last, 50) / 1000.0)
	_last = now
	queue_redraw()


func _draw() -> void:
	var n := slots()
	draw_texture(KitArt.tex_of("buff_case|%d" % n, func() -> KitBuf: return KitRoute.bar_case(n)), Vector2.ZERO)
	var now := Time.get_ticks_msec()
	var flash := not SaveGame.reduce_flashing() and now - _flash_at < FLASH_MS
	for i in chips.size():
		var c: Dictionary = chips[i]
		var frac := float(c["left"]) / float(c["life"]) if float(c["life"]) > 0.0 else -1.0
		draw_texture(chip_tex(String(c["kind"]), String(c["icon"]), frac, flash and i == chips.size() - 1), Vector2(KitRoute.slot_at(i)))
	if flash:
		var sz := Vector2(size())
		draw_rect(Rect2(Vector2(0.5, 0.5), sz - Vector2.ONE), KitArt.c("gold", 4), false, 1.0)
	var h := hovered()
	if h < 0:
		return
	# The rack's dark tags, under the chip: the name in its colour, then the readout.
	var c: Dictionary = chips[h]
	var col: Color = rim_of(String(c["kind"]), String(c["src"]))[3]
	# The name on the top tag, the stat under it (two snaps may give the same stat: the name tells).
	var lines: Array = [[String(c["name"]), col]]
	if String(c["readout"]) != "":
		lines.append([String(c["readout"]), KitArt.c("bone", 4)])
	if float(c["life"]) > 0.0:
		lines.append(["%.1f S" % maxf(0.0, float(c["left"])), KitArt.c("bone", 3)])
	var at := Vector2(KitRoute.slot_at(h)) + Vector2(0, KitRoute.CHIP + 4)
	for j in lines.size():
		var text := String(lines[j][0])
		var tc: Color = lines[j][1]
		draw_texture(KitArt.tex_of("buff_tag|%s|%s" % [text, tc.to_html()], func() -> KitBuf: return KitSlots.tag(text, tc)),
				at + Vector2(0, j * (KitSlots.GAP_H + 1)))
