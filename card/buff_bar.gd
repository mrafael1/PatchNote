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
var extras := {}             ## the armory's LINK BOOST per snap tag (GameCard.link_extra): the readouts count it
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
	if kind == "snap" and float(extras.get(name, 0.0)) > 0.0:
		readout = CardCombos.stacked_readout(name, 1, float(extras[name]))
	chips.append({"kind": kind, "name": name, "readout": readout, "src": src, "life": seconds, "left": seconds})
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


## The armory's LINK BOOST raised snap `name`: its chip's readout follows.
func refresh(name: String) -> void:
	for c: Dictionary in chips:
		if String(c["kind"]) == "snap" and String(c["name"]) == name:
			var text := CardCombos.stacked_readout(name, int(c.get("n", 1)), float(extras.get(name, 0.0)))
			if text != "":
				c["readout"] = text
	queue_redraw()


## M95.1 (owner 2026-12-08): how many seams each snap's link holds now, {tag: count}: a chip with
## two or three lights that many foot pips (M98; an x2 / x3 badge before) and its readout is the
## total (+30% for two +15% seams).
func sync_counts(counts: Dictionary) -> void:
	for c: Dictionary in chips:
		if String(c["kind"]) != "snap":
			continue
		var n := maxi(1, int(counts.get(String(c["name"]), 1)))
		if n != int(c.get("n", 1)):
			c["n"] = n
			var text := CardCombos.stacked_readout(String(c["name"]), n, float(extras.get(String(c["name"]), 0.0)))
			if text != "":
				c["readout"] = text
			queue_redraw()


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


## The rim a chip of `kind` wears (5 colours): green a secret combo, orange a snap, the source
## module's colour a timed buff.
static func rim_of(kind: String, src: String) -> Array:
	if kind == "secret":
		return KitArt.ramp("lime")
	if kind == "snap":
		# M95: a snap's rim is its link's colour (LINKS' colour module); orange when unknown.
		return KitStates.ramp(src, CardModules.tag_of(src)) if src != "" else KitArt.ramp("orange")
	return KitStates.ramp(src, CardModules.tag_of(src))


## A chip's texture (the banner draws the same one as it flies in).
## M94.2: the glyph a buff wears (8 rows, KitRoute.GLYPHS): its own, or its snap's stat's.
static func glyph_key(kind: String, name: String) -> String:
	var row: Array = CardCombos.boost_row(name) if kind == "snap" else []
	return KitRoute.glyph_key(name, String(row[2]) if row.size() > 2 else "")


static func glyph_of(kind: String, name: String) -> Array:
	return KitRoute.GLYPHS[glyph_key(kind, name)]


## M94.2: a chip; its glyph is the buff's own (`name`), in the source module's colour (a secret
## combo's in bone), not a module's icon. M98: `n` a snap's seams (its foot pips), `boosted` the
## armory's LINK BOOST raised it (a gold corner).
static func chip_tex(kind: String, name: String, src: String, frac := -1.0, white := false, n := 1, boosted := false) -> Texture2D:
	var steps := KitRoute.CHIP - 2
	var step := -1 if frac < 0.0 else clampi(ceili(frac * steps), 0, steps)
	return KitArt.tex_of("buff_chip3|%s|%s|%s|%d|%d|%d|%d" % [kind, name, src, step, int(white), n, int(boosted)], func() -> KitBuf:
		var tones: Array = KitArt.ramp("bone") if kind == "secret" or src == "" else KitStates.ramp(src, CardModules.tag_of(src))
		return KitRoute.buff_chip(glyph_of(kind, name), tones, rim_of(kind, src), float(step) / steps if step >= 0 else -1.0, white, kind, n, boosted))


## M98 (owner 2026-12-09): the dark tags under chip `c` (a row of `chips`), [[text, colour], ...]:
## its name (and "x2" / "x3" for a link of two or three seams); what it gives (a secret combo:
## what it does, CardCombos.DESC); a boosted link's level, "LV 2: +2% PER LINK" (one level per
## LINK BOOST bought: `extras`, the bar's); a timed buff's seconds left.
static func tip_lines(c: Dictionary, p_extras: Dictionary) -> Array:
	var kind := String(c["kind"])
	var name := String(c["name"])
	var n := int(c.get("n", 1))
	var lines: Array = [[name + (" x%d" % n if n > 1 else ""), rim_of(kind, String(c["src"]))[3]]]
	var readout := String(c["readout"])
	if kind == "secret" and readout == "":
		readout = String(CardCombos.DESC.get(name, ""))
	if readout != "":
		lines.append([readout, KitArt.c("bone", 4)])
	var extra := float(p_extras.get(name, 0.0)) if kind == "snap" else 0.0
	if extra > 0.0 and readout != "":
		var lv := roundi(extra / maxf(0.0001, Tuning.card_term_link_step))
		lines.append(["LV %d: %s%d%% PER LINK" % [lv, readout[0], roundi(extra * 100.0)], KitArt.c("gold", 3)])
	if float(c["life"]) > 0.0:
		lines.append(["%.1f S" % maxf(0.0, float(c["left"])), KitArt.c("bone", 3)])
	return lines


## M98: the armory's LINK BOOST raised chip `c` (a snap's).
func boosted(c: Dictionary) -> bool:
	return String(c["kind"]) == "snap" and float(extras.get(String(c["name"]), 0.0)) > 0.0


## The chip under the pointer (-1: none).
func hovered() -> int:
	if mouse == Vector2.INF:
		return -1
	for i in chips.size():
		if Rect2(position + Vector2(KitRoute.slot_at(i)), Vector2(KitRoute.CHIP, KitRoute.CHIP_H)).has_point(mouse):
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
		draw_texture(chip_tex(String(c["kind"]), String(c["name"]), String(c["src"]), frac, flash and i == chips.size() - 1,
				int(c.get("n", 1)), boosted(c)), Vector2(KitRoute.slot_at(i)))
	if flash:
		var sz := Vector2(size())
		draw_rect(Rect2(Vector2(0.5, 0.5), sz - Vector2.ONE), KitArt.c("gold", 4), false, 1.0)
	var h := hovered()
	if h < 0:
		return
	# The rack's dark tags, under the chip (tip_lines).
	var lines := tip_lines(chips[h], extras)
	var at := Vector2(KitRoute.slot_at(h)) + Vector2(0, KitRoute.CHIP_H + 4)
	for j in lines.size():
		var text := String(lines[j][0])
		var tc: Color = lines[j][1]
		draw_texture(KitArt.tex_of("buff_tag|%s|%s" % [text, tc.to_html()], func() -> KitBuf: return KitSlots.tag(text, tc)),
				at + Vector2(0, j * (KitSlots.GAP_H + 1)))
