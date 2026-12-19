class_name CardWorkshop
extends Node2D
## M126 (mockup v42, owner 2026-12-13: "perfect"): the hub's UPGRADES workshop, a 640 x 360 art-px
## screen over the paused game. The armory's room (KitTerm.room_bg) with one station in the middle:
## a big CRT showing the robot x4 with every part it wears, a liquid tube each side, and under it a
## copper booth with the teleporter's pad (card/teleporter.gd's drawing) where the robot stands at
## the game's size. The four upgrades (CardUpgrades.IDS) are holograms over their own projectors,
## a dithered cone of light under each: idle ones one blue with cut scanlines and a glitch now and
## then; the chosen one in its real colours with a gold frame, its floor cable to the booth carrying
## gold pulses. The install (DUR, Enter / a click skips): the picture drops into the booth, the
## clamps close, the scan line runs twice on the robot and on the CRT, one white frame, the part is
## on. CardUpgrades.buy() pays when it starts; the picture keeps the old level until APPLY.
## Under the room: the chosen upgrade's card (versions, prices, ticks) and SYSOP's panel.
## LEFT / RIGHT (A / D) or the mouse choose, Enter / Space / E or a click install, Esc, a right
## click or the x close (Esc during an install skips it first). reduce_flashing (`calm`): no white
## frame, no glitch, no bob, no chases. Presentation only: no RNG, nothing of the run is touched.

signal closed

const W := 640
const H := 360
const DUR := 1.8                  ## the install, seconds
const APPLY := 0.65               ## ...the part is on from here
const TOP := 17                   ## the room's top (under the bar)
const WALLB := TOP + 164          ## the wall's foot
const HW := 104                   ## a hologram
const HH := 104
const HY := 38
const CX := 320                   ## the station's middle
const PADC := WALLB - 6           ## the pad's centre
const HC: Array[int] = [64, 174, 466, 576]   ## the holograms' centres
const CRT := Rect2i(CX - 70, TOP + 7, 140, 98)
const BOOTH := Rect2i(CX - 34, TOP + 7 + 98 + 8, 68, 0)   ## x, y, w (its foot is WALLB - 2)
const CARD_AT := Vector2i(16, 262)
const SAY := Rect2i(326, 262, 298, 82)
const CLOSE := Rect2(628, 3, 9, 9)

var calm := false
var frame := Rect2()              ## the whole art frame, this node's px (filled with ink round the screen)
var sel := 0
var t := 0.0
var inst := {}                    ## the install: {i, id, p, old, cost}; empty: none
var done := false


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	process_mode = Node.PROCESS_MODE_ALWAYS


func _process(delta: float) -> void:
	step(delta)


func step(dt: float) -> void:
	t += dt
	if not inst.is_empty():
		inst.p = float(inst.p) + dt / DUR
		if float(inst.p) >= 1.0:
			inst = {}
	queue_redraw()


# --- state -------------------------------------------------------------------------------------

func installing() -> bool:
	return not inst.is_empty()


## The level `id` shows: the old one until the install reaches APPLY.
func shown_level(id: String) -> int:
	if installing() and String(inst.id) == id and float(inst.p) < APPLY:
		return int(inst.old)
	return CardUpgrades.level(id)


## The BYTES the counter shows (the price comes off at APPLY).
func shown_bytes() -> int:
	if installing() and float(inst.p) < APPLY:
		return CardUpgrades.bytes() + int(inst.cost)
	return CardUpgrades.bytes()


func hologram_rect(i: int) -> Rect2:
	return Rect2(HC[i] - HW / 2, HY, HW, HH)


func hologram_at(at: Vector2) -> int:
	for i in HC.size():
		if hologram_rect(i).has_point(at):
			return i
	return -1


## Starts installing hologram `i`: false when it is maxed, short of BYTES, or one is going.
func install(i: int) -> bool:
	if installing() or i < 0 or i >= CardUpgrades.IDS.size():
		return false
	sel = i
	var id: String = CardUpgrades.IDS[i]
	var old := CardUpgrades.level(id)
	var cost := CardUpgrades.price(id, old)
	if cost < 0 or not CardUpgrades.buy(id):
		Sound.ui(&"ws_poor" if cost >= 0 else &"ui_denied")   # M140 (mockup v48): short of BYTES, or maxed
		return false
	Sound.ui(&"ws_install")   # M140: the 1.8 s scene's clamps, beam and done
	inst = {"i": i, "id": id, "p": 0.0, "old": old, "cost": cost}
	queue_redraw()
	return true


## M146 (PLAN 0.21.3; replaces M139.1's first-visit gift): a free upgrade (CardUpgrades.FREE: the
## EXPANSION BAY) came with a real profile (CardProfile.free_on): no animation: its
## hologram reads FOR THE PLAYTEST and SYSOP INSTALLED FOR THE PLAYTEST. A test's or a tool's profile has none.
static func playtest_free(id: String) -> bool:
	return CardProfile.free_on and id in CardUpgrades.FREE


## Ends the install now (the part is on).
func skip() -> void:
	inst = {}
	queue_redraw()


func move(d: int) -> void:
	if installing():
		return
	var was := sel
	sel = clampi(sel + d, 0, CardUpgrades.IDS.size() - 1)
	if sel != was:
		Sound.ui(&"ws_pick")   # M140
	queue_redraw()


func close() -> void:
	if done:
		return
	done = true
	Sound.ui(&"ui_close")   # M140
	closed.emit()


## One input event (`at`: the pointer in this node's px). Every key and click is the workshop's.
func handle(event: InputEvent, at := Vector2.INF) -> bool:
	if done:
		return false
	var key := event as InputEventKey
	if key != null:
		if not key.pressed or key.echo:
			return true
		var k := key.physical_keycode if key.physical_keycode != KEY_NONE else key.keycode
		match k:
			KEY_ESCAPE:
				if installing():
					skip()
				else:
					close()
			KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_E:
				if installing():
					skip()
				else:
					install(sel)
			KEY_LEFT, KEY_A:
				move(-1)
			KEY_RIGHT, KEY_D:
				move(1)
		return true
	if event is InputEventMouseMotion and at != Vector2.INF:
		var i := hologram_at(at)
		if i >= 0 and i != sel and not installing():
			sel = i
			Sound.ui(&"ws_pick")   # M140
			queue_redraw()
		return true
	var click := event as InputEventMouseButton
	if click != null and click.pressed and at != Vector2.INF:
		if click.button_index == MOUSE_BUTTON_RIGHT:
			if installing():
				skip()
			else:
				close()
		elif click.button_index == MOUSE_BUTTON_LEFT:
			if installing():
				skip()
			elif CLOSE.grow(2).has_point(at):
				close()
			else:
				var i := hologram_at(at)
				if i >= 0:
					sel = i
					install(i)
		return true
	if event is InputEventJoypadButton and (event.is_action_pressed(&"pause") or event.is_action_pressed(&"dash")):
		if installing():
			skip()
		else:
			close()
		return true
	return event is InputEventMouse or event is InputEventJoypadButton


# --- colours and text ----------------------------------------------------------------------------

static func _c(r: String, i: int) -> Color:
	return KitArt.c(r, i)


## A version's colour: V0.1 lime, V1.0 cyan, OC orange.
static func vcol(i: int) -> Color:
	return [_c("lime", 2), _c("cyan", 2), _c("orange", 2)][clampi(i, 0, 2)]


static func _ink() -> Color:
	return KitArt.ink()


## Text into a buffer; `sc` 2 doubles it (its ink shadow 2 px off). Returns its width.
static func _text(b: KitBuf, s: String, x: int, y: int, col: Color, sc := 1, sh := true) -> int:
	if sc == 1:
		return KitArt.text(b, s, x, y, col, false, null, _ink() if sh else null)
	_blit_s(b, KitArt.text_buf(s, col, false, null, _ink() if sh else null), x, y, sc)
	return KitArt.text_width(s) * sc


static func _tw(s: String, sc := 1) -> int:
	return KitArt.text_width(s) * sc


## `src` scaled by `s` (nearest) into `dst` at (x, y), blended.
static func _blit_s(dst: KitBuf, src: KitBuf, x: int, y: int, s: float, a := 1.0) -> void:
	var w := ceili(src.w * s)
	var h := ceili(src.h * s)
	for j in h:
		for i in w:
			var col := src.at(floori(i / s), floori(j / s))
			if col.a <= 0.0:
				continue
			if a < 1.0:
				col.a *= a
			var dx := x + i
			var dy := y + j
			if dx >= 0 and dy >= 0 and dx < dst.w and dy < dst.h:
				dst.img.set_pixel(dx, dy, dst.at(dx, dy).blend(col))


## A byte: eight bits in a 2 x 4 block (9 x 5), on an ink backing.
static func _byte(b: KitBuf, x: int, y: int, col: Color) -> void:
	b.rect(x - 1, y - 1, 11, 7, _ink())
	for i in 4:
		for j in 2:
			b.rect(x + i * 2 + (1 if i > 1 else 0), y + j * 3, 2, 2, col)


## A plate in the kit's shading: ink outline (cut corners), body, a lit top-left, a dark bottom-right.
static func _plate(b: KitBuf, x: int, y: int, w: int, h: int, r: String) -> void:
	b.rect(x + 1, y, w - 2, h, _ink()).rect(x, y + 1, w, h - 2, _ink())
	b.rect(x + 1, y + 1, w - 2, h - 2, _c(r, 1)).rect(x + 1, y + 1, w - 2, 1, _c(r, 3)).rect(x + 1, y + 1, 1, h - 2, _c(r, 2))
	b.rect(x + 1, y + h - 2, w - 2, 1, _c(r, 0)).rect(x + w - 2, y + 1, 1, h - 2, _c(r, 0))


static func _oval(b: KitBuf, cx: int, cy: int, w: int, h: int, col: Color) -> void:
	if w <= 0 or h <= 0:
		return
	var a := w / 2.0
	var bh := h / 2.0
	for y in h:
		var dy := (y + 0.5 - bh) / bh
		var half := roundi(a * sqrt(maxf(0.0, 1.0 - dy * dy)))
		if half > 0:
			b.rect(cx - half, cy - h / 2 + y, half * 2, 1, col)


# --- the robot's parts ---------------------------------------------------------------------------

## The parts the robot wears (sprite px of the 18 x 17 player frame, facing right) by upgrade level:
## the kit's chest chip coloured by version, the locker's holster, the bay's gold plate on the
## head, the backup's red pack. `levels`: id -> level (-1 none); `hide`: an id left off. `f`: the
## player frame drawn under them (Polish, owner 2026-12-15: the parts on the head, chest and back
## ride its idle bob, idle_bob; the holster on the hip stays, as the idle frames' hips and legs do).
static func preview_parts(ci: CanvasItem, at: Vector2, s: float, levels: Dictionary, flip := false, left_off := "", f := 0) -> void:
	var bob := idle_bob(f)
	for id: String in CardUpgrades.IDS:
		var lv := int(levels.get(id, -1))
		if lv < 0 or id == left_off:
			continue
		var dy := 0 if id == CardUpgrades.GUN else bob
		var px := func(ax: int, ay: int, w: int, h: int, col: Color) -> void:
			ci.draw_rect(Rect2(at.x + (18 - ax - w if flip else ax) * s, at.y + (ay + dy) * s, w * s, h * s), col)
		match id:
			# M126 polish (owner: "effect added on robot could be polished a bit"): every part sits
			# on the body (sprite px, facing right; the 18 x 17 player frame), ink-outlined, lit top-left.
			CardUpgrades.KIT:   # a chip on the chest: ink case, its version's colour, a lit corner
				px.call(6, 10, 5, 3, _ink())
				px.call(7, 11, 3, 1, vcol(lv))
				px.call(7, 11, 1, 1, _c("bone", 4))
			CardUpgrades.GUN:   # a belt with a gold buckle, a holster on the front hip, its grip in the version's colour
				px.call(5, 13, 5, 1, _c("orange", 0))
				px.call(7, 13, 1, 1, _c("gold", 3))
				px.call(10, 12, 3, 4, _ink())
				px.call(11, 13, 1, 2, _c("orange", 1))
				px.call(11, 13, 1, 1, _c("orange", 3))
				px.call(11, 12, 1, 1, vcol(lv))
			CardUpgrades.BAY:   # a gold crest set into the helmet's top: the 5th bay's cartridge
				px.call(4, 1, 6, 2, _ink())
				px.call(5, 1, 4, 1, _c("gold", 3))
				px.call(5, 1, 1, 1, _c("gold", 4))
				px.call(8, 1, 1, 1, _c("gold", 1))
			CardUpgrades.BACKUP:   # a backpack: a red floppy on the back, its label and a lit edge
				px.call(0, 6, 3, 5, _ink())
				px.call(1, 7, 1, 3, _c("red", 2))
				px.call(1, 7, 1, 1, _c("red", 4))
				px.call(1, 9, 1, 1, _c("bone", 4))


## Polish (owner 2026-12-15): player frame `f`'s idle bob in sprite px, read off KitArt's own frames:
## how far its top row (the helmet's antenna) sits below frame 0's (idle frame 1: 1 px down).
static func idle_bob(f: int) -> int:
	if not _bobs.has(f):
		_bobs[f] = _top_row(f) - _top_row(0)
	return int(_bobs[f])


static var _bobs := {}   ## Polish (owner 2026-12-15): frame -> idle_bob, cached


static func _top_row(f: int) -> int:
	var b := KitArt.sprite("player", f)
	if b == null:
		return 0
	for y in b.h:
		for x in b.w:
			if b.filled(x, y):
				return y
	return 0


func _levels() -> Dictionary:
	var out := {}
	for id: String in CardUpgrades.IDS:
		out[id] = shown_level(id)
	return out


# --- the static pictures (cached) ----------------------------------------------------------------

## An upgrade's machine face, in a 52 x 60 well (the guns spill over: the buffer is 60 x 72).
static func icon_buf(id: String, lv: int) -> KitBuf:
	var b := KitBuf.new(60, 72)
	var k := _ink()
	match id:
		CardUpgrades.BAY:
			for i in 4:
				b.rect(9, 4 + i * 10, 34, 9, _c("ink", 2)).rect(10, 5 + i * 10, 32, 7, _c("grey", 1)).rect(10, 5 + i * 10, 32, 1, _c("grey", 2))
			b.rect(8, 45, 36, 11, k).rect(9, 46, 34, 9, _c("grey", 1) if lv < 0 else _c("gold", 3)).rect(9, 46, 34, 1, Color.WHITE)
			_text(b, "5", roundi(26 - _tw("5") / 2.0), 47, k, 1, false)
		CardUpgrades.KIT:
			var s := 1 if lv == 2 else 0
			var at := [[4, 8, "grapple"], [15, 17, "crates"], [26, 26, "auto_fire"]]
			for a: Array in at:
				b.blit(KitCard.chip(String(a[2]), CardModules.tag_of(String(a[2])), s, 3), int(a[0]), int(a[1]))
		CardUpgrades.GUN:
			_blit_s(b, KitGuns.big("pistol"), 4, 4, 2)
			b.blit(KitGuns.big("shotgun"), 10, 40)
			b.blit(KitGuns.big("revolver"), 26, 28)
		CardUpgrades.BACKUP:
			b.rect(6, 8, 40, 44, k).rect(7, 9, 38, 42, _c("cyan", 1)).rect(13, 9, 22, 12, _c("grey", 3)).rect(28, 11, 4, 8, _c("cyan", 0))
			b.rect(11, 27, 30, 24, _c("bone", 4))
			var h := KitBuf.new(7, 6)
			KitCard.heart_icon(h, 0, 0)
			_blit_s(b, h, 17, 31, 1.5)
	return b


## One hologram's picture (HW x HH) in its real colours; idle (`sel` false): tinted blue, its
## scanlines cut at `phase` (0-3).
static func holo_buf(id: String, lv: int, can: bool, sel: bool, phase: int) -> KitBuf:
	var b := KitBuf.new(HW, HH)
	var d := CardUpgrades.def(id)
	var single := CardUpgrades.single(id)
	var n := CardUpgrades.steps(id)
	var nx := lv + 1
	var k := _ink()
	for y in range(12, HH):
		for x in range(y % 2, HW, 2):
			b.put(x, y, _c("cyan", 0))
	b.rect(0, 0, HW, 12, _c("gold", 2) if sel else _c("cyan", 1)).rect(0, 0, HW, 1, _c("gold", 4) if sel else _c("cyan", 3))
	var nm := String(d.get("name", ""))
	_text(b, nm, roundi(HW / 2.0 - _tw(nm) / 2.0), 3, k if sel else _c("cyan", 4), 1, false)
	b.blit(icon_buf(id, lv), 26, 15)
	var x0 := roundi(HW / 2.0 - (n * 28 - 3) / 2.0)
	for i in n:
		var x := x0 + i * 28
		var got := i <= lv
		b.rect(x, 77, 25, 11, k)
		b.rect(x + 1, 78, 23, 9, (_c("gold", 2) if single else vcol(i)) if got else (_c("gold", 1) if i == nx else _c("ink", 3)))
		var tg := "ON" if single else CardUpgrades.STATES[i]
		_text(b, tg, roundi(x + 12.5 - _tw(tg) / 2.0), 79, k if got or i == nx else _c("grey", 2), 1, false)
	if nx < n:
		var s := str(CardUpgrades.price(id, lv))
		var w := _tw(s) + 14
		var bx := floori(HW / 2.0 - w / 2.0)
		_byte(b, bx, 93, _c("cyan", 3) if can else _c("red", 2))
		_text(b, s, bx + 14, 92, _c("cyan", 4) if can else _c("red", 3))
	elif playtest_free(id):
		var s3 := "FOR THE PLAYTEST"   # M146: one line under the ON badge (two ran into it)
		_text(b, s3, roundi(HW / 2.0 - _tw(s3) / 2.0), 92, _c("gold", 3))
	else:
		var s2 := "INSTALLED" if single else "MAXED"
		_text(b, s2, roundi(HW / 2.0 - _tw(s2) / 2.0), 92, _c("gold", 3))
	if sel:
		return b
	var blue := KitArt.alpha(_c("cyan", 2), 0.5)
	for y in range(12, HH):
		for x in HW:
			var col := b.at(x, y)
			if col.a > 0.0:
				b.img.set_pixel(x, y, col.blend(blue))
	for yy in range(14 + phase, 76, 4):
		b.rect(0, yy, HW, 1, KitBuf.CLEAR)
	return b


## The dithered cone of light under hologram `i` (its top `y`, the hologram's), in frame px from (x0, y0).
static func cone_buf(i: int, y: int, sel: bool) -> KitBuf:
	var hc := HC[i]
	var ey := WALLB + 14
	var b := KitBuf.new(HW + 12, 64)
	var x0 := hc - HW / 2 - 6
	var y0 := HY + HH - 4
	var r := "gold" if sel else "cyan"
	for yy in range(y + HH + 2, ey - 3, 2):
		var kk := float(yy - (y + HH)) / float(ey - 3 - (y + HH))
		var half := roundi(HW / 2.0 * (1.0 - kk) + 5.0 * kk)
		for xx in range(hc - half + ((yy >> 1) % 2) * 2, hc + half, 4):
			b.put(xx - x0, yy - y0, _c(r, 1 if kk < 0.5 else 2))
	return b


## The card under the room (300 x 82): the upgrade's face, name, tag, its version rows.
static func card_buf(id: String, lv: int, bytes: int, blink: int) -> KitBuf:
	var w := 300
	var h := 82
	var b := KitBuf.new(w, h)
	var d := CardUpgrades.def(id)
	var single := CardUpgrades.single(id)
	var k := _ink()
	var silk := _c("grey", 2)
	if lv < 0:
		for dd in range(0, w, 6):
			b.rect(dd, 0, 3, 1, silk).rect(dd, h - 1, 3, 1, silk)
		for dd in range(0, h, 6):
			b.rect(0, dd, 1, 3, silk).rect(w - 1, dd, 1, 3, silk)
	else:
		var look := 1 if single else lv
		var body := _c("lime", 0) if look == 0 else _c("grey", 0)
		var rim := _c("gold", 2) if single else (_c("lime", 2) if look == 0 else (_c("cyan", 2) if look == 1 else _c("orange", 2 + blink)))
		b.rect(1, 0, w - 2, h, k).rect(0, 1, w, h - 2, k)
		b.rect(1, 1, w - 2, h - 2, rim).rect(2, 2, w - 4, h - 4, body)
		for dd in range(10, w - 10, 4):
			b.rect(dd, h - 6, 2, 4, _c("gold", 2)).rect(dd, h - 6, 2, 1, _c("gold", 4))
	b.rect(6, 6, 54, 62, k).rect(7, 7, 52, 60, _c("ink", 2))
	var ic := icon_buf(id, lv)
	_blit_s(b, ic, 7, 7, 1.0, 0.5 if lv < 0 else 1.0)
	_text(b, String(d.get("name", "")), 68, 6, _c("grey", 3) if lv < 0 else _c("bone", 4), 2)
	var tag := "NOT INSTALLED" if lv < 0 else ("INSTALLED" if single else CardUpgrades.STATES[lv])   # M146: the panel says FOR THE PLAYTEST (the long tag ran into the name)
	_text(b, tag, w - 8 - _tw(tag), 6, _c("grey", 2) if lv < 0 else (_c("gold", 3) if single else vcol(lv)))
	var lines: Array = d.get("lines", [])
	for i in lines.size():
		var ly := 27 + i * 13
		var got := i <= lv
		var next := i == lv + 1
		var pr := CardUpgrades.price(id, i - 1)
		var can := bytes >= pr
		var bc := (_c("gold", 2) if single else vcol(i)) if got else (_c("gold", 2) if next else _c("ink", 3))
		b.rect(68, ly - 1, 25, 11, k).rect(69, ly, 23, 9, bc)
		var tg := "ON" if single else CardUpgrades.STATES[i]
		_text(b, tg, roundi(80.5 - _tw(tg) / 2.0), ly + 1, k, 1, false)
		var tc := _c("bone", 4) if got else (_c("gold", 3) if next else (_c("lime", 2) if lv == 0 and not single else _c("grey", 2)))
		_text(b, String(lines[i]), 98, ly + 1, tc)
		if next:
			_byte(b, w - 16, ly + 2, _c("cyan", 3) if can else _c("red", 2))
			var s := str(pr)
			_text(b, s, w - 20 - _tw(s), ly + 1, _c("cyan", 4) if can else _c("red", 3))
		if got:
			var cx := w - 14
			for ab: Array in [[0, 3], [1, 4], [2, 5], [3, 4], [4, 3], [5, 2], [6, 1]]:
				b.rect(cx + int(ab[0]), ly + int(ab[1]), 1, 2, _c("lime", 3))
	return b


## The teleporter's pad (card/teleporter.gd, 34 x 14), its centre at (22, 10). `step`: the ring
## lit white (-1 none); `light`: the status light's colour.
static func pad_buf(on: bool, step: int, light: Color) -> KitBuf:
	var b := KitBuf.new(44, 24)
	var cx := 22
	var cy := 10
	var pw := Teleporter.PAD_W
	var ph := Teleporter.PAD_H
	var k := _ink()
	_oval(b, cx, cy + 4, pw + 4, ph + 4, k)
	_oval(b, cx, cy + 3, pw + 2, ph + 2, _c("ink", 2))
	for fx: int in [-pw / 2 - 1, pw / 2 - 2]:
		b.rect(cx + fx, cy + 2, 3, 5, k).rect(cx + fx + 1, cy + 3, 1, 3, _c("orange", 2))
	_oval(b, cx, cy, pw + 2, ph + 2, k)
	_oval(b, cx, cy, pw, ph, _c("orange", 1))
	_oval(b, cx, cy - 1, pw, ph - 1, _c("orange", 2))
	_oval(b, cx, cy - 1, pw - 2, ph - 3, _c("orange", 3))
	_oval(b, cx, cy, pw - 4, ph - 3, k)
	_oval(b, cx, cy, pw - 6, ph - 4, _c("ink", 1))
	var rings := [[pw - 8, ph - 5], [pw - 16, ph - 8], [pw - 24, ph - 11]]
	for i in 3:
		var rw: int = rings[i][0]
		var rh: int = rings[i][1]
		_oval(b, cx, cy, rw, rh, (Color.WHITE if step == 2 - i else _c("cyan", 2 if i == 0 else 3)) if on else _c("cyan", 0))
		_oval(b, cx, cy, rw - 4, rh - 2, _c("ink", 1) if i < 2 else (_c("cyan", 4) if on else _c("cyan", 1)))
	b.rect(cx - 2, cy + ph / 2, 4, 3, k).rect(cx - 1, cy + ph / 2 + 1, 2, 1, light)
	return b


## Everything that does not move, `sel` the chosen hologram: the room, the cables and projectors,
## the CRT's case and glass, the tubes' case, the booth, the bars and the panels' backs.
static func static_buf(sel: int) -> KitBuf:
	var b := KitBuf.new(W, H)
	var k := _ink()
	b.rect(0, 0, W, H, k)
	b.blit(KitTerm.room_bg(W, 232), 0, TOP)
	# The cables on the floor, each projector to the booth.
	for i in HC.size():
		var hc := HC[i]
		var y := WALLB + 30 + (i % 2) * 3
		var a := mini(hc, CX)
		var e := maxi(hc, CX)
		var on := i == sel
		b.rect(a, y - 1, e - a, 3, k).rect(a, y, e - a, 1, _c("gold", 1) if on else _c("grey", 1))
		b.rect(hc - 1, WALLB + 26, 3, y - WALLB - 25, k).rect(hc, WALLB + 26, 1, y - WALLB - 26, _c("gold", 1) if on else _c("grey", 1))
	b.rect(CX - 2, WALLB + 6, 5, 28, k).rect(CX - 1, WALLB + 6, 3, 27, _c("grey", 1)).rect(CX, WALLB + 6, 1, 27, _c("grey", 3))
	# The projectors.
	var ey := WALLB + 14
	for i in HC.size():
		var hc := HC[i]
		var on := i == sel
		var r := "gold" if on else "cyan"
		_plate(b, hc - 13, ey, 26, 12, "grey")
		b.rect(hc - 9, ey + 12, 4, 2, k).rect(hc + 5, ey + 12, 4, 2, k)
		b.rect(hc - 6, ey - 3, 12, 4, k).rect(hc - 5, ey - 2, 10, 3, _c(r, 3 if on else 2)).rect(hc - 3, ey - 2, 6, 1, _c(r, 4))
		b.rect(hc - 9, ey + 5, 3, 3, k).rect(hc - 8, ey + 6, 1, 1, _c("gold", 3) if on else _c("mint", 2))
		for j in 3:
			b.rect(hc + 1 + j * 3, ey + 5, 2, 4, _c("grey", 0))
	# The CRT (the armory's style): a steel bezel, teal glass, scanlines.
	var bx := CRT.position.x
	var by := CRT.position.y
	var bw := CRT.size.x
	var bh := CRT.size.y
	_plate(b, bx, by, bw, bh, "grey")
	for ab: Array in [[3, 3], [bw - 5, 3], [3, bh - 5], [bw - 5, bh - 5]]:
		b.rect(bx + int(ab[0]), by + int(ab[1]), 2, 2, k).rect(bx + int(ab[0]), by + int(ab[1]), 1, 1, _c("grey", 3))
	var gx := bx + 7
	var gy := by + 7
	var gw := bw - 14
	var gh := bh - 14
	b.rect(gx, gy, gw, gh, k).rect(gx + 1, gy + 1, gw - 2, gh - 2, _c("mint", 0))
	var scan := _c("mint", 0).lerp(k, 0.2)
	for yy in range(gy + 2, gy + gh - 1, 2):
		b.rect(gx + 1, yy, gw - 2, 1, scan)
	for i in 5:
		b.rect(gx + 4 + i, gy + 8 - i, 1, 1, _c("mint", 1))
	# The tubes' cases (the liquid moves).
	for dd: int in [-1, 1]:
		var tx := bx - 13 if dd < 0 else bx + bw + 3
		_plate(b, tx, by + 10, 10, 78, "grey")
		b.rect(tx + 2, by + 14, 6, 70, k).rect(tx + 3, by + 15, 4, 68, _c("ink", 1))
		var cx := tx + 10 if dd < 0 else tx - 3
		b.rect(cx, by + 40, 3, 5, k).rect(cx, by + 41, 3, 3, _c("grey", 2))
	_plate(b, CX - 26, by + bh - 1, 52, 11, "grey")
	for i in 6:
		b.rect(CX - 18 + i * 6, by + bh + 2, 3, 5, _c("grey", 0))
	# The booth: a copper lintel with an emitter row, two posts, a dark alcove.
	var lx := BOOTH.position.x
	var ly := BOOTH.position.y
	var lw := BOOTH.size.x
	var pb := WALLB - 2
	b.rect(lx + 6, ly + 8, lw - 12, pb - ly - 8, k).rect(lx + 8, ly + 10, lw - 16, pb - ly - 10, _c("ink", 1))
	for xx in range(lx + 14, lx + lw - 10, 8):
		b.rect(xx, ly + 10, 1, pb - ly - 10, k)
	_plate(b, lx, ly, lw, 10, "orange")
	for i in 6:
		b.rect(lx + 9 + i * 9, ly + 4, 5, 3, k).rect(lx + 10 + i * 9, ly + 5, 3, 1, _c("cyan", 2))
	for xx: int in [lx, lx + lw - 8]:
		_plate(b, xx, ly + 9, 8, pb - ly - 7, "orange")
		b.rect(xx + 3, ly + 14, 2, 2, _c("orange", 0)).rect(xx + 3, pb - 6, 2, 2, _c("orange", 0))
	# The top bar.
	b.rect(0, 0, W, 16, _c("ink", 2)).rect(0, 15, W, 1, _c("ink", 3))
	_text(b, "C:/UPGRADES", 8, 4, _c("bone", 4))
	_text(b, "WORKSHOP", 84, 4, _c("grey", 2))
	b.rect(500, 1, 124, 13, k).rect(501, 2, 122, 11, _c("cyan", 0))
	_byte(b, 506, 5, _c("cyan", 3))
	_text(b, "BYTES", 520, 4, _c("cyan", 2), 1, false)
	b.rect(628, 3, 9, 9, _c("red", 1))
	_text(b, "x", 630, 3, _c("bone", 4), 1, false)
	# The bottom panel and SYSOP's frame.
	b.rect(0, 250, W, 110, k).rect(0, 250, W, 1, _c("ink", 3))
	var sx := SAY.position.x
	var sy := SAY.position.y
	var sw := SAY.size.x
	var sh := SAY.size.y
	b.rect(sx + 1, sy, sw - 2, sh, k).rect(sx, sy + 1, sw, sh - 2, k)
	b.rect(sx + 1, sy + 1, sw - 2, sh - 2, _c("heap", 0).lerp(k, 0.4)).rect(sx + 1, sy + 1, sw - 2, 1, _c("mint", 0))
	var back := Mobile.copy("ESC: BACK", "X: BACK")
	_text(b, Mobile.copy("ARROWS / MOUSE", "TAP A PART"), sx + 8, sy + 69, _c("grey", 1))
	_text(b, back, sx + sw - 8 - _tw(back), sy + 69, _c("grey", 2))
	return b


# --- drawing -------------------------------------------------------------------------------------

func _tx(s: String, col: Color, sh := true) -> Texture2D:
	return KitArt.tex_of("ws_tx|%s|%s|%d" % [s, col.to_html(), int(sh)], func() -> KitBuf:
		return KitArt.text_buf(s, col, false, null, _ink() if sh else null))


## Text at (x, y); `sc` 2 doubles it. Returns its width.
func _t(s: String, x: float, y: float, col: Color, sc := 1, sh := true) -> int:
	var tex := _tx(s, col, sh)
	draw_texture_rect(tex, Rect2(Vector2(x, y), tex.get_size() * sc), false)
	return _tw(s, sc)


func _tc(s: String, cx: float, y: float, col: Color, sc := 1, sh := true) -> void:
	_t(s, roundf(cx - _tw(s, sc) / 2.0), y, col, sc, sh)


func _r(x: float, y: float, w: float, h: float, col: Color) -> void:
	draw_rect(Rect2(x, y, w, h), col)


func _brackets(x: float, y: float, w: float, h: float, col: Color, l: int) -> void:
	var cs := [[x, y, 1, 1], [x + w - 1, y, -1, 1], [x, y + h - 1, 1, -1], [x + w - 1, y + h - 1, -1, -1]]
	for pass_ink: bool in [true, false]:
		for q: Array in cs:
			var bx: float = q[0]
			var by: float = q[1]
			var dx: float = q[2]
			var dy: float = q[3]
			var hx := minf(bx, bx + dx * (l - 1))
			var vy := minf(by, by + dy * (l - 1))
			if pass_ink:
				_r(hx - 1, by - 1, l + 2, 3, _ink())
				_r(bx - 1, vy - 1, 3, l + 2, _ink())
			else:
				_r(hx, by, l, 1, col)
				_r(bx, vy, 1, l, col)


func _sprite(spr: String, f: int, at: Vector2, s := 1.0, white := false, flip := false) -> void:
	var tex := KitArt.tex(spr, f, white, flip)
	draw_texture_rect(tex, Rect2(at, tex.get_size() * s), false)


func _draw() -> void:
	if frame.size != Vector2.ZERO:
		draw_rect(frame, _ink())
	var k := _ink()
	var p := float(inst.p) if installing() else -1.0
	var iid := String(inst.id) if installing() else ""
	var bytes := shown_bytes()
	var levels := _levels()
	draw_texture(KitArt.tex_of("ws_static|%d" % sel, func() -> KitBuf: return static_buf(sel)), Vector2.ZERO)
	# The chosen cable's gold pulses.
	var hc := HC[sel]
	var cy := WALLB + 30 + (sel % 2) * 3
	var a := mini(hc, CX)
	var e := maxi(hc, CX)
	var d0 := 0 if calm else int(t * 30.0) % 12
	for d in range(d0, e - a, 12):
		_r(a + d if hc < CX else e - d - 2, cy, 2, 1, _c("gold", 4))
	for i in HC.size():
		_draw_holo(i, i == sel, levels, bytes)
	# The CRT: the robot four times bigger, wearing its parts.
	var gx := CRT.position.x + 7
	var gy := CRT.position.y + 7
	var gw := CRT.size.x - 14
	var gh := CRT.size.y - 14
	var flash := installing() and p >= 0.62 and p < 0.68 and not calm
	var hid := iid if installing() and p < APPLY else ""
	var f := 0 if installing() else int(t * 2.0) % 2
	var r4 := Vector2(CX - 36, gy + 9)
	_sprite("player", f, r4, 4.0, flash)
	if not flash:
		preview_parts(self, r4, 4.0, levels, false, hid, f)   # Polish (owner 2026-12-15): the parts ride frame f's bob
	_t("UNIT", gx + 4, gy + 4, _c("mint", 2), 1, false)
	var n := 0
	for id: String in CardUpgrades.IDS:
		if int(levels[id]) >= 0:
			n += 1
	var ns := "%d/%d" % [n, CardUpgrades.IDS.size()]
	_t(ns, gx + gw - 4 - _tw(ns), gy + 4, _c("mint", 2), 1, false)
	if installing() and p > 0.2 and p < 0.62:
		var q := fmod((p - 0.2) / 0.42 * 2.0, 1.0)
		var sy := r4.y - 2 + roundf(q * 70.0)
		_r(gx + 1, sy, gw - 2, 2, _c("mint", 4))
		_r(gx + 1, sy + 2, gw - 2, 1, _c("mint", 2))
	if installing() and p >= APPLY:
		var lv := CardUpgrades.level(iid)
		_tc("INSTALLED" + ("" if CardUpgrades.single(iid) else ": " + CardUpgrades.STATES[clampi(lv, 0, 2)]), CX, gy + gh - 12, _c("gold", 3))
	elif installing() and (calm or int(t * 4.0) % 2 == 1):
		_tc("INSTALLING", CX, gy + gh - 12, _c("mint", 3), 1, false)
	# The tubes' liquid: it fills as the install runs.
	var bx := CRT.position.x
	var by := CRT.position.y
	for dd: int in [-1, 1]:
		var tx := bx - 13 if dd < 0 else bx + CRT.size.x + 3
		var lvl := roundi(60.0 * minf(1.0, p / 0.62)) if installing() else 18
		var r := "cyan" if dd < 0 else "red"
		_r(tx + 3, by + 83 - lvl, 4, lvl, _c(r, 2))
		_r(tx + 3, by + 83 - lvl, 4, 1, _c(r, 4))
		_r(tx + 3, by + 15, 1, 68, Color(1, 1, 1, 0.25))
	# The booth: the emitters chase while it works, the pad, the motes.
	var lx := BOOTH.position.x
	var ly := BOOTH.position.y
	var lw := BOOTH.size.x
	if installing() and not calm:
		for i in 6:
			_r(lx + 10 + i * 9, ly + 5, 3, 1, _c("cyan", 4) if (i + int(t * 10.0)) % 3 == 0 else _c("cyan", 2))
	var on := installing()
	var step_i := int(t * 6.0) % 4 if on and not calm else -1
	var light := _c("mint", 3) if on else (_c("red", 3) if calm or int(t * 2.0) % 2 == 1 else _c("red", 1))
	draw_texture(KitArt.tex_of("ws_pad|%s|%d|%s" % [on, step_i, light.to_html()], func() -> KitBuf: return pad_buf(on, step_i, light)),
			Vector2(CX - 22, PADC - 10))
	if on and not calm:
		var tick := int(t * 12.0)
		for yy in range(PADC - 34, PADC - 2):
			for xx in range(CX - 11 + posmod(yy, 2), CX + 11, 2):
				if (xx * 7 + yy * 3 + tick) % 5 == 0:
					_r(xx, yy, 1, 1, _c("cyan", 3))
	# The robot on the pad, at the game's size.
	var rr := Vector2(CX - 9, PADC - 16)
	_sprite("player", f, rr, 1.0, flash)
	if not flash:
		preview_parts(self, rr, 1.0, levels, false, hid, f)   # Polish (owner 2026-12-15): the parts ride frame f's bob
	# The clamps close round it.
	var c := 0.0
	if installing():
		c = p / 0.17 if p < 0.17 else (maxf(0.0, 1.0 - (p - 0.72) / 0.2) if p > 0.72 else 1.0)
	var reach := roundi(c * 9.0)
	for dd: int in [-1, 1]:
		var ax := lx + 8 if dd < 0 else lx + lw - 8 - reach - 2
		_r(ax, PADC - 10, reach + 2, 4, k)
		if reach > 0:
			_r(ax + (0 if dd < 0 else 1), PADC - 9, reach + 1, 2, _c("grey", 3))
	if installing():
		if p < 0.3:   # the hologram's picture drops into the booth
			var kk := p / 0.3
			var ee := kk * kk
			var sx := float(HC[int(inst.i)] - HW / 2 + 26)
			var sy0 := float(HY + 15)
			var s := 1.0 if ee < 0.4 else (0.75 if ee < 0.75 else 0.5)
			var old := int(inst.old)
			var ic := KitArt.tex_of("ws_icon|%s|%d" % [iid, old], func() -> KitBuf: return icon_buf(iid, old))
			var at := Vector2(roundf(sx + (CX - 13 - sx) * ee), roundf(sy0 + (PADC - 30 - sy0) * ee))
			draw_texture_rect(ic, Rect2(at, ic.get_size() * s), false)
		if p > 0.2 and p < 0.62:
			var q2 := fmod((p - 0.2) / 0.42 * 2.0, 1.0)
			_r(CX - 12, rr.y - 1 + roundf(q2 * 18.0), 24, 1, _c("cyan", 4))
		if p >= APPLY and p < 0.9:
			var pf := 0 if p < 0.78 else 1
			_sprite("fx_poof", pf, rr + Vector2(-10, 0))
			_sprite("fx_poof", pf, rr + Vector2(15, 3), 1.0, false, true)
	# The top bar's counter.
	var bs := "%03d" % bytes
	_t(bs, 618 - _tw(bs), 4, _c("cyan", 4), 1, false)
	# The card and SYSOP.
	var cid: String = CardUpgrades.IDS[sel]
	var clv := int(levels[cid])
	var blink := 0 if calm else int(t * 3.0) % 2
	if clv != 2 or CardUpgrades.single(cid):
		blink = 0
	draw_texture(KitArt.tex_of("ws_card|%s|%d|%d|%d|%s" % [cid, clv, bytes, blink, playtest_free(cid)], func() -> KitBuf: return card_buf(cid, clv, bytes, blink)), Vector2(CARD_AT))
	_draw_say(cid, clv, bytes)


func _draw_holo(i: int, on: bool, levels: Dictionary, bytes: int) -> void:
	var id: String = CardUpgrades.IDS[i]
	var hc := HC[i]
	var bob := 0 if on or calm else roundi(sin(t * 1.7 + hc))
	var x := float(hc - HW / 2)
	var y := HY + bob
	draw_texture(KitArt.tex_of("ws_cone|%d|%d|%s" % [i, y, on], func() -> KitBuf: return cone_buf(i, y, on)),
			Vector2(hc - HW / 2 - 6, HY + HH - 4))
	var lv := int(levels[id])
	var can := bytes >= CardUpgrades.price(id, lv)
	var phase := 0 if on or calm else int(t * 8.0) % 4
	var pic := KitArt.tex_of("ws_holo|%s|%d|%s|%s|%d|%s" % [id, lv, can, on, phase, playtest_free(id)], func() -> KitBuf: return holo_buf(id, lv, can, on, phase))
	var glitch := not on and not calm and int(t * 4.0 + hc) % 13 == 0
	if glitch:
		var gy := 20 + (int(t * 4.0) * 37 + hc) % 60
		draw_texture_rect_region(pic, Rect2(x, y, HW, gy), Rect2(0, 0, HW, gy))
		draw_texture_rect_region(pic, Rect2(x + 3, y + gy, HW, 8), Rect2(0, gy, HW, 8))
		draw_texture_rect_region(pic, Rect2(x, y + gy + 8, HW, HH - gy - 8), Rect2(0, gy + 8, HW, HH - gy - 8))
	else:
		draw_texture(pic, Vector2(x, y))
	var r := "gold" if on else "cyan"
	var fc := _c(r, 2)
	_r(x + 2, y - 1, HW - 4, 1, fc)
	_r(x + 2, y + HH, HW - 4, 1, fc)
	_r(x - 1, y + 2, 1, HH - 4, fc)
	_r(x + HW, y + 2, 1, HH - 4, fc)
	for ab: Array in [[0, 0], [HW - 1, 0], [0, HH - 1], [HW - 1, HH - 1]]:
		_r(x + int(ab[0]), y + int(ab[1]), 1, 1, _c(r, 3))
	if on:
		_brackets(x - 4, y - 4, HW + 8, HH + 8, _c("gold", 4), 7)


func _draw_say(id: String, lv: int, bytes: int) -> void:
	var x := float(SAY.position.x)
	var y := float(SAY.position.y)
	var w := float(SAY.size.x)
	var talk := not calm and int(t * 4.0) % 2 == 1
	var face := "talk" if talk else "happy"
	draw_texture(KitArt.tex_of("ws_sysop|" + face, func() -> KitBuf: return KitSysop.body(face, "", 3, 0, true, 1 if face == "talk" else 0)),
			Vector2(x + 8, y + 8))
	var tx := x + 42
	var d := CardUpgrades.def(id)
	var nx := lv + 1
	var l1 := String(d.get("say", ""))
	var l2 := ""
	var col := _c("mint", 1)
	if installing():
		l1 = "HOLD STILL. THIS DOES NOT HURT. MUCH."
		l2 = Mobile.copy("ENTER: SKIP", "TAP: SKIP")
	elif nx >= CardUpgrades.steps(id):
		if playtest_free(id):
			l2 = "INSTALLED FOR THE PLAYTEST. ON THE HOUSE."   # M146
		else:
			l2 = "INSTALLED. IT IS ON YOU FOR GOOD." if CardUpgrades.single(id) else "FULLY OVERCLOCKED."
	else:
		var pr := CardUpgrades.price(id, lv)
		var can := bytes >= pr
		l2 = Mobile.copy("ENTER / CLICK: INSTALL FOR %d BYTES.", "TAP: INSTALL FOR %d BYTES.") % pr if can else "%d BYTES SHORT." % (pr - bytes)
		col = _c("gold", 3) if can else _c("red", 3)
	_t("INSTALLING..." if installing() else String(d.get("name", "")), tx, y + 8, _c("gold", 3), 2)
	var ls := wrap_text(l1, int(w) - 52)
	for i in ls.size():
		_t(ls[i], tx, y + 28 + i * 10, _c("mint", 3))
	_t(l2, tx, y + 54, col)


static func wrap_text(s: String, maxw: int) -> Array[String]:
	var out: Array[String] = []
	var line := ""
	for word in s.split(" "):
		var q := line + " " + word if line != "" else word
		if _tw(q) > maxw and line != "":
			out.append(line)
			line = word
		else:
			line = q
	if line != "":
		out.append(line)
	return out
