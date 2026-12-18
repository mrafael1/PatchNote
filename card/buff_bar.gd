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
const BASE_Z := 3    ## its place among the HUD (CardGame used to set it)
const HOVER_Z := 32  ## a hovered chip's tags over the combo banner (z 31) and its snap strip

## [{kind: "secret" | "snap" | "timed", name, readout, src, life, left}] (life 0: permanent).
var chips: Array = []
var extras := {}             ## the armory's LINK BOOST per snap tag (GameCard.link_extra): the readouts count it
var mouse := Vector2.INF
## M128.2: a chip's extra tip line and whether it is switched off: name -> [text, Color, off: bool]
## (STRATEGY MODE / SQUAD: "T: REAL TIME", or "OFF, T: TURNS" greyed). CardGame sets it every frame.
var notes := {}
var _flash_at := -100000
var _last := -1


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	process_mode = Node.PROCESS_MODE_ALWAYS


## Polish (owner 2026-12-16: "a button in the top HUD bar, right of the 4 slots" instead of a click on
## the bar; then "bronze edge & round corner, TAB text centred, the button sized to fit"): the chart's
## key (`patch_history`, as the player's keyboard prints it), centred on a dark plate with a bronze rim
## and 2 px round corners, BTN_PAD px each side, the bar's height, BTN_GAP px right of the bar.
## Hovered: the rim brightens and the tag LINKS + CODEX (the chart's two sections) shows under it.
## A click opens the chart (CardGame.links_wanted); the bar itself no longer does.
## Until the save's player opens the chart once (CardCoach "tab": a first-run save; `nudge`, set by
## CardGame), a small red "!" badge on its corner and the rim's 2-frame pulse (the badge alone under
## reduce_flashing).
const BTN_GAP := 3
const BTN_PAD := 6
const BTN_TIP := "LINKS + CODEX"
const PULSE_S := 0.5          ## s a pulse frame holds
var nudge := false
var no_button := false        ## a phone: its own LINKS button stands in (TouchControls)


## The button's box in this node's parent's art px.
func button_rect() -> Rect2:
	if no_button:
		return Rect2(position + Vector2(size().x, 0), Vector2(0, KitRoute.BUFF_H))
	return Rect2(position + Vector2(size().x + BTN_GAP, 0), Vector2(button_w(), KitRoute.BUFF_H))


static func button_key() -> String:
	return InputSetup.expand_caps("{key:patch_history}")


static func button_w() -> int:
	return BTN_PAD + KitArt.text_width(button_key()) + BTN_PAD


func button_hot() -> bool:
	return mouse != Vector2.INF and button_rect().has_point(mouse)


## The button's plate. `lit`: the rim one step up (hovered, or the nudge's bright frame).
static func button_tex(hot: bool, lit := false) -> Texture2D:
	var key := button_key()
	return KitArt.tex_of("links_btn2|%s|%d|%d" % [key, int(hot), int(lit)], func() -> KitBuf:
		var w := button_w()
		var h := KitRoute.BUFF_H
		var g := KitBuf.new(w, h + 1)
		var cu := KitArt.ramp("orange")   # bronze (the board's copper)
		var up := 1 if hot or lit else 0
		var face := KitArt.c("mint", 0)
		g.tint(1, 1, w, h, KitArt.SHADE)
		# Ink outline, 2 px round corners.
		g.rect(2, 0, w - 4, h, KitArt.ink()).rect(1, 1, w - 2, h - 2, KitArt.ink()).rect(0, 2, w, h - 4, KitArt.ink())
		# The bronze rim: lit along the top, deep along the bottom.
		g.rect(2, 1, w - 4, h - 2, cu[1 + up]).rect(1, 2, w - 2, h - 4, cu[1 + up])
		g.rect(2, 1, w - 4, 1, cu[3 + up]).rect(1, 2, 1, h - 5, cu[2 + up])
		# The face, its corners round too.
		g.rect(3, 2, w - 6, h - 4, face).rect(2, 3, w - 4, h - 6, face)
		g.rect(3, 2, w - 6, 1, KitArt.c("mint", 1))
		var tw := KitArt.text_width(key)
		KitArt.text(g, key, (w - tw) / 2, 5, KitArt.c("bone", 4) if hot else KitArt.c("gold", 4), false, null, KitArt.ink())
		return g)


## The first-run badge: a red round "!" 5 x 7.
static func badge_tex() -> Texture2D:
	return KitArt.tex_of("links_btn_badge", func() -> KitBuf:
		var g := KitBuf.new(7, 9)
		var r := KitArt.ramp("red")
		g.rect(1, 0, 5, 9, KitArt.ink()).rect(0, 1, 7, 7, KitArt.ink())
		g.rect(1, 1, 5, 7, r[3]).rect(2, 1, 3, 1, r[4])
		g.rect(3, 2, 1, 3, KitArt.WHITE).rect(3, 6, 1, 1, KitArt.WHITE)
		return g)


func slots() -> int:
	return maxi(MIN_SLOTS, chips.size())


func size() -> Vector2i:
	return KitRoute.bar_size(slots())


## Where the next chip will sit (this node's parent's art px, the chip's top-left), `ahead` chips
## after the ones already docked.
func next_at(ahead := 0) -> Vector2:
	return position + Vector2(KitRoute.slot_at(chips.size() + ahead))


## M98.2: chip `name`'s place (this node's parent's art px, its top-left); Vector2.INF: not here.
func at_of(name: String) -> Vector2:
	return position + Vector2(KitRoute.slot_at(index_of(name))) if index_of(name) >= 0 else Vector2.INF


func index_of(name: String) -> int:
	for i in chips.size():
		if String(chips[i]["name"]) == name:
			return i
	return -1


func has(name: String) -> bool:
	for c: Dictionary in chips:
		if String(c["name"]) == name:
			return true
	return false


## A chip docks (a timed one restarts if it is already there). `seconds` 0: permanent. M101.2: `n`
## a snap's seams as its banner strip called them: a link's x2 / x3 shows when its chip lands.
## M117.3: `mods` a secret combo's modules (CardCombos.members_on): their icons by its name on hover.
func add(kind: String, name: String, readout: String, src: String, seconds := 0.0, n := 1, mods: Array = []) -> void:
	for c: Dictionary in chips:
		if String(c["name"]) == name:
			c["left"] = seconds
			c["life"] = seconds
			if kind == "snap":
				_set_n(c, maxi(int(c.get("n", 1)), n))
				landed.emit(kind, src)   # M98.2: a link's x2 / x3 chip flew into its own
			return
	if kind == "snap" and float(extras.get(name, 0.0)) > 0.0:
		readout = CardCombos.stacked_readout(name, 1, float(extras[name]))
	chips.append({"kind": kind, "name": name, "readout": readout, "src": src, "life": seconds, "left": seconds, "n": 1,
		"mods": mods.duplicate() if kind == "secret" else []})
	if kind == "snap" and n > 1:
		_set_n(chips[chips.size() - 1], n)
	_flash_at = Time.get_ticks_msec()
	landed.emit(kind, src)
	queue_redraw()


## A combo banner entry is over: its secret combo and each of its snaps dock.
func take(e: Dictionary) -> void:
	if String(e["secret"]) != "":
		add("secret", String(e["secret"]), "", String(e["src"]), 0.0, 1, e.get("mods", []))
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
## M101.2 (owner 2026-12-09): a lost seam lowers the chip at once, but a new one waits for the
## banner's chip to land (add() with its `n`), so the pips never change before the flight. `held`:
## the snap tags the combo banner still holds; a raise nobody calls out applies after RAISE_LATE s.
const RAISE_LATE := 2.5


func sync_counts(counts: Dictionary, held := {}) -> void:
	var now := Time.get_ticks_msec()
	for c: Dictionary in chips:
		if String(c["kind"]) != "snap":
			continue
		var n := maxi(1, int(counts.get(String(c["name"]), 1)))
		var have := int(c.get("n", 1))
		if n < have:
			_set_n(c, n)
		if n <= have:
			c.erase("raise_at")
			continue
		if not c.has("raise_at"):
			c["raise_at"] = now
		if not held.has(String(c["name"])) and now - int(c["raise_at"]) >= int(RAISE_LATE * 1000.0):
			_set_n(c, n)
			c.erase("raise_at")


func _set_n(c: Dictionary, n: int) -> void:
	if n == int(c.get("n", 1)):
		return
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
## M127: a legendary's (`name` a secret combo of 3+ chips, CardCombos.legendary) is gold.
static func rim_of(kind: String, src: String, name := "") -> Array:
	if kind == "secret":
		return KitArt.ramp("gold") if name != "" and CardCombos.legendary(name) else KitArt.ramp("lime")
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
## M127: a legendary's chip is gold (KitRoute's "legend" look); `n` 3 on it: its slow pulse's lit beat.
static func chip_tex(kind: String, name: String, src: String, frac := -1.0, white := false, n := 1, boosted := false) -> Texture2D:
	var steps := KitRoute.CHIP - 2
	var step := -1 if frac < 0.0 else clampi(ceili(frac * steps), 0, steps)
	var look := "legend" if kind == "secret" and CardCombos.legendary(name) else kind
	return KitArt.tex_of("buff_chip3|%s|%s|%s|%d|%d|%d|%d" % [look, name, src, step, int(white), n, int(boosted)], func() -> KitBuf:
		return chip_buf(kind, name, src, float(step) / steps if step >= 0 else -1.0, white, n, boosted))


## The chip's pixels (chip_tex's; `frac` -1: no time bar). Polish (2026-12-15): the SECRET COMBO plate
## shows the same chip beside its modules' icons.
static func chip_buf(kind: String, name: String, src: String, frac := -1.0, white := false, n := 1, boosted := false) -> KitBuf:
	var look := "legend" if kind == "secret" and CardCombos.legendary(name) else kind
	var tones: Array = KitArt.ramp("bone") if kind == "secret" or src == "" else KitStates.ramp(src, CardModules.tag_of(src))
	if look == "legend":
		tones = KitArt.ramp("gold")   # M127: gold through and through
	return KitRoute.buff_chip(glyph_of(kind, name), tones, rim_of(kind, src, name), frac, white, look, n, boosted)


## M127 (owner default, v44): a legendary's chip pulses slowly on the bar (its rim one step brighter
## for PULSE_ON of every PULSE seconds); steady under reduce_flashing.
const PULSE := 1.6
const PULSE_ON := 0.6


static func pulse_lit(msec: int) -> bool:
	return not SaveGame.reduce_flashing() and fmod(msec / 1000.0, PULSE) < PULSE_ON


## M98 (owner 2026-12-09): the dark tags under chip `c` (a row of `chips`), [[text, colour], ...]:
## its name (and "x2" / "x3" for a link of two or three seams); what it gives (a secret combo:
## what it does, CardCombos.DESC); a boosted link's bought amount, "+2% PER LINK"; a timed buff's
## seconds left. M98.1: a boosted link's level is on its name's tag, "RAPID LINK x2 (LV 4)", the
## "(LV 4)" in the upgrade's gold: that line is [text, colour, tail, tail colour] (tag_tex).
static func tip_lines(c: Dictionary, p_extras: Dictionary) -> Array:
	var kind := String(c["kind"])
	var name := String(c["name"])
	var n := int(c.get("n", 1))
	var gold := KitArt.c("gold", 3)
	var lv := level_of(c, p_extras)
	var head: Array = [name + (" x%d" % n if n > 1 else ""), rim_of(kind, String(c["src"]), name)[3]]
	if lv > 0:
		head.append_array([" (LV %d)" % lv, gold])
	var lines: Array = [head]
	var readout := String(c["readout"])
	if kind == "secret" and readout == "":
		readout = String(CardCombos.DESC.get(name, ""))
	if readout != "":
		lines.append([readout, KitArt.c("bone", 4)])
	if lv > 0 and readout != "":
		lines.append(["%s%d%% PER LINK" % [readout[0], roundi(float(p_extras[name]) * 100.0)], gold])
	if float(c["life"]) > 0.0:
		lines.append(["%.1f S" % maxf(0.0, float(c["left"])), KitArt.c("bone", 3)])
	return lines


## M117.3: a secret combo's modules as a tag: their 16 x 16 icons on the rack's dark plate, joined
## by a gold "+".
static func mods_tex(mods: Array) -> Texture2D:
	return KitArt.tex_of("buff_mods|" + ",".join(PackedStringArray(mods)), func() -> KitBuf:
		var n := mods.size()
		var w := 4 + n * 16 + (n - 1) * 7
		var g := KitBuf.new(w, 20)
		var k := KitArt.ink()
		g.rect(0, 0, w, 20, k).rect(1, 1, w - 2, 18, KitArt.c("ink", 1)).rect(1, 1, w - 2, 1, KitArt.c("ink", 2))
		var gold := KitArt.ramp("gold")
		var x := 2
		for i in n:
			if i > 0:
				g.rect(x - 6, 9, 5, 1, gold[3]).rect(x - 4, 7, 1, 5, gold[3])
			g.blit(KitCard.icon(String(mods[i]), CardModules.tag_of(String(mods[i]))), x, 2)
			x += 16 + 7
		return g)


## M98.1: chip `c`'s level: the LINK BOOSTs bought for it (0: not a link, or none).
static func level_of(c: Dictionary, p_extras: Dictionary) -> int:
	if String(c["kind"]) != "snap":
		return 0
	return roundi(float(p_extras.get(String(c["name"]), 0.0)) / maxf(0.0001, Tuning.card_term_link_step))


## One of tip_lines' tags: the rack's dark tag, its tail (if any) in its own colour.
static func tag_tex(line: Array) -> Texture2D:
	var text := String(line[0])
	var tc: Color = line[1]
	var tail := String(line[2]) if line.size() > 3 else ""
	var tail_c: Color = line[3] if line.size() > 3 else tc
	return KitArt.tex_of("buff_tag2|%s|%s|%s|%s" % [text, tc.to_html(), tail, tail_c.to_html()], func() -> KitBuf:
		var g := KitSlots.tag(text + tail, tc)
		if tail != "":
			KitArt.text(g, tail, 3 + KitArt.text_width(text + tail) - KitArt.text_width(tail), 2, tail_c)
		return g)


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
	# Polish (owner 2026-12-15): a hovered chip's tags draw over the combo banner (z 31) and its snap
	# strip, which shows just under the bar after a link; the bar sits back at 3 otherwise.
	z_index = HOVER_Z if hovered() >= 0 or button_hot() else BASE_Z   # Polish: the button's tag too
	queue_redraw()


## Polish (owner 2026-12-16): the LINKS button, its first-run nudge, its tag when hovered.
func _draw_button() -> void:
	if no_button:
		return
	var hot := button_hot()
	var calm := SaveGame.reduce_flashing()
	var lit := nudge and not calm and int(Time.get_ticks_msec() / (PULSE_S * 1000.0)) % 2 == 1
	var at := button_rect().position - position
	draw_texture(button_tex(hot, lit), at)
	if nudge:
		draw_texture(badge_tex(), at + Vector2(button_w() - 5, 0))
	if hot:
		draw_texture(tag_tex([BTN_TIP, KitArt.c("bone", 4)]), at + Vector2(0, KitRoute.BUFF_H + 3))


func _draw() -> void:
	var n := slots()
	draw_texture(KitArt.tex_of("buff_case|%d" % n, func() -> KitBuf: return KitRoute.bar_case(n)), Vector2.ZERO)
	_draw_button()
	var now := Time.get_ticks_msec()
	var flash := not SaveGame.reduce_flashing() and now - _flash_at < FLASH_MS
	for i in chips.size():
		var c: Dictionary = chips[i]
		var frac := float(c["left"]) / float(c["life"]) if float(c["life"]) > 0.0 else -1.0
		var cn := int(c.get("n", 1))
		if String(c["kind"]) == "secret" and CardCombos.legendary(String(c["name"])):
			cn = 3 if pulse_lit(now) else 1   # M127: the gold chip's slow pulse
		draw_texture(chip_tex(String(c["kind"]), String(c["name"]), String(c["src"]), frac, flash and i == chips.size() - 1,
				cn, boosted(c)), Vector2(KitRoute.slot_at(i)))
		var note: Array = notes.get(String(c["name"]), [])
		if note.size() > 2 and bool(note[2]):
			# M128.2: switched off (T): the chip greyed under the ink's dither.
			draw_rect(Rect2(Vector2(KitRoute.slot_at(i)), Vector2(KitRoute.CHIP, KitRoute.CHIP_H)), KitArt.alpha(KitArt.c("ink", 0), 0.6))
	if flash:
		var sz := Vector2(size())
		draw_rect(Rect2(Vector2(0.5, 0.5), sz - Vector2.ONE), KitArt.c("gold", 4), false, 1.0)
	var h := hovered()
	if h < 0:
		return
	# The rack's dark tags, under the chip (tip_lines).
	var lines := tip_lines(chips[h], extras)
	var note2: Array = notes.get(String(chips[h]["name"]), [])
	if note2.size() > 1:
		lines.append([String(note2[0]), note2[1]])   # M128.2: the toggle's key and state
	var at := Vector2(KitRoute.slot_at(h)) + Vector2(0, KitRoute.CHIP_H + 4)
	# M117.3 (owner 2026-12-13: "add its icon when hovering the secret combo next to its name"): the
	# modules that made it. Polish (owner 2026-12-15: "under the explanation"): under the last line, on
	# the tags' left edge, 1 px clear (it sat right of the name, 2 px high, off its line).
	var mods: Array = chips[h].get("mods", [])
	for j in lines.size():
		draw_texture(tag_tex(lines[j]), at + Vector2(0, j * (KitSlots.GAP_H + 1)))
	if mods.size() >= 2:
		draw_texture(mods_tex(mods), at + Vector2(0, lines.size() * (KitSlots.GAP_H + 1) + 1))
