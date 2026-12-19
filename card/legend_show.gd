class_name LegendShow
extends Node2D
## M127 (owner 2026-12-14, mockup v44 approved): a LEGENDARY combo's showcase (CardCombos.legendary:
## a row of three chips or more), instead of the SECRET COMBO plate, the first time it forms in a
## run. 3.3 s, skippable (Enter, Space, Esc or a click jump to the dock):
## - 0.0 STOP: the game stops (RunState pause PAUSE: the world freezes, nothing plays under it), the
##   room drops into a dark dither (two steps), the member widgets on the rack flash once and get
##   gold blinking brackets;
## - 0.25 PULL: a dark board band opens across the room (gold double edges, dot rows); each member
##   chip leaves its bay and rides a dotted cable in its tag's colour to an IC socket in the band's
##   middle, one every STEP s, FLIGHT s each, x1 -> x2, landing with a click (2 px bounce, one
##   white frame);
## - 1.0 LOCK: gold traces join the sockets (white current dots run along them), gold corner
##   brackets close in, one white frame on the band;
## - 1.25 NAME: "LEGENDARY COMBO" between two growing traces, the combo's name typed in at x3
##   (cream, gold drop shadow), its rule line (x2, gold), its sub line (cream-lo);
## - 2.9 DOCK: the band folds, the dither lifts, a gold chip flies to the buff bar; play resumes at
##   3.3 s and the chip lands (docked).
## M137.2 (owner 2026-12-15): every cable comes out of a socket's GOLD PINS: a member's cable ends on
## a pin of its socket's left side (cable_end), the lock's gold traces run from a right-side pin of one
## socket to the same pin of the next (trace_rects), each the pin's own height.
## No rays, no halos. reduce_flashing: no white frame, no flight; the band shows complete, holds
## and goes. Real time (the node runs while the tree is paused); its clock waits while anything
## else pauses the game (the pause menu, a panel). Art px: this node sits at the art frame's
## origin; `room` is the room view, `tower_at` the rack's top-left. Looks only: no RNG, no rules.

signal docked(name: String, mods: Array)

const PAUSE := &"card_legend"
const T_PULL := 0.25
const T_LOCK := 1.0
const T_NAME := 1.25
const T_DOCK := 2.9
const T_END := 3.3
const STEP := 0.2        ## a chip leaves its bay every STEP s...
const FLIGHT := 0.3      ## ...and flies this long
const FLASH := 0.07      ## the member widgets' white frame at the stop
const CLICK := 0.05      ## a landing chip's white socket frame
const BOUNCE := 0.06     ## ...its 2 px bounce
const LOCK_IN := 0.2     ## the traces and the brackets closing
const FOLD := 0.3        ## the band folding at the dock
const LINGER := 1.2      ## the rack's gold brackets stay this long after play resumes
const HALF := 86         ## the band's half height, open
const PITCH := 62        ## from one socket to the next
const SOCK := Vector2(44, 52)   ## a socket's inside: a chip at x2
const PINS := 6          ## M137.2: a socket's gold pins on each side...
const PIN_TOP := 4       ## ...the first this far under the socket's inside top...
const PIN_GAP := 8       ## ...one every PIN_GAP px...
const PIN := Vector2(4, 3)   ## ...each this big, outside the socket's rim (2 px off its inside)
const TRACE_PINS: Array[int] = [1, 2, 3, 4]   ## the pins the lock's traces join (the middle four)

var room := Rect2()
var tower_at := Vector2.ZERO
var dock_fn := Callable()       ## -> Vector2: where the gold chip lands (art px, its top-left)
var gate := Callable()          ## -> bool: may a showcase start now (the run is on)
var banner: ComboBanner         ## held while a showcase plays or waits
## Waiting and playing: [{name, mods, bays, states, line, sub}], the first one plays when `on`.
var queue: Array = []
var on := false
var age := 0.0
var manual := false             ## tests and captures drive the clock with advance()
var _after := -1.0              ## seconds since the last showcase ended (its brackets linger)
var _after_bays: Array = []
var _last := -1


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	process_mode = Node.PROCESS_MODE_ALWAYS
	z_index = 40   # over the combo banner (31), under the pause menu (48)


## A legendary formed: its showcase plays as soon as nothing else holds the game. `mods` its
## chips, `bays` their bays, `states` their states (the chips' art), all in bay order.
func play(name: String, mods: Array, bays: Array, states: Array = []) -> void:
	for e: Dictionary in queue:
		if String(e["name"]) == name:
			return
	var lines := CardCombos.legend_lines(name)
	queue.append({"name": name, "mods": mods.duplicate(), "bays": bays.duplicate(), "states": states.duplicate(),
		"line": lines[0], "sub": lines[1]})
	if banner != null:
		banner.hold = true
	queue_redraw()


## A showcase plays or waits to.
func busy() -> bool:
	return not queue.is_empty()


func showing() -> Dictionary:
	return queue[0] if on else {}


## Enter / click: straight to the dock. False when nothing plays or it is already docking.
func skip() -> bool:
	if not on or age >= T_DOCK:
		return false
	age = T_DOCK
	queue_redraw()
	return true


## The run's input while a showcase plays: a press of Enter, Space, Esc or a mouse button skips;
## every other key and button is swallowed (nothing reaches the game under it). True: taken.
func handle(event: InputEvent) -> bool:
	if not on:
		return false
	if event is InputEventKey:
		var ke := event as InputEventKey
		if ke.pressed and not ke.echo and ke.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_ESCAPE]:
			skip()
		return true
	if event is InputEventMouseButton:
		if (event as InputEventMouseButton).pressed:
			skip()
		return true
	return false


func _try_start() -> void:
	if on or queue.is_empty():
		return
	if gate.is_valid() and not bool(gate.call()):
		return
	if RunState.is_paused_except(PAUSE):
		return
	on = true
	age = 0.0
	_after = -1.0
	RunState.set_pause(PAUSE, true)
	queue_redraw()


## Moves the showcase by `real` seconds (it starts here when it can).
func advance(real: float) -> void:
	if _after >= 0.0:
		_after += real
		if _after >= LINGER:
			_after = -1.0
	if not on:
		_try_start()
		queue_redraw()
		return
	age += real
	if age >= T_END:
		_finish()
	queue_redraw()


func _finish() -> void:
	var e: Dictionary = queue.pop_front()
	on = false
	age = 0.0
	_after = 0.0
	_after_bays = e["bays"]
	RunState.set_pause(PAUSE, false)
	if queue.is_empty() and banner != null:
		banner.hold = false
	docked.emit(String(e["name"]), e["mods"])


## The run ended or restarts under a showcase: everything goes, the pause too.
func clear() -> void:
	queue.clear()
	if on:
		RunState.set_pause(PAUSE, false)
	on = false
	_after = -1.0
	if banner != null:
		banner.hold = false
	queue_redraw()


func _process(_delta: float) -> void:
	var now := Time.get_ticks_msec()
	if manual:
		_last = now
		queue_redraw()
		return
	var dt := mini(now - _last, 50) / 1000.0 if _last >= 0 else 0.0
	_last = now
	if on and RunState.is_paused_except(PAUSE):
		return   # the pause menu (or a panel) is over it: its clock waits
	if on or not queue.is_empty() or _after >= 0.0:
		advance(dt)


# --- the beats (the drawing reads these; tests too) ----------------------------------------------

static func _ease(u: float) -> float:
	u = clampf(u, 0.0, 1.0)
	return 1.0 - (1.0 - u) * (1.0 - u)


## A white frame shows at `t` (the widgets' flash, a landing's click, the lock's band frame).
static func white_at(t: float, n: int) -> bool:
	if SaveGame.reduce_flashing():
		return false
	if t >= 0.0 and t < FLASH:
		return true
	for k in n:
		var land := T_PULL + k * STEP + FLIGHT
		if t >= land and t < land + CLICK:
			return true
	return t >= T_LOCK + LOCK_IN and t < T_LOCK + LOCK_IN + CLICK


## A chip is in the air at `t` (a member on its way to its socket, or the gold chip to the bar).
static func flying_at(t: float, n: int) -> bool:
	if SaveGame.reduce_flashing():
		return false
	for k in n:
		var go := T_PULL + k * STEP
		if t > go and t < go + FLIGHT:
			return true
	return t > T_DOCK + 0.1 and t < T_END


## How dark the room is at `t`: 0 clear, 1 the light dither, 2 the dark one.
static func dark_at(t: float) -> int:
	if SaveGame.reduce_flashing():
		return 2 if t < T_DOCK + FOLD else 0
	var down := 0 if t < 0.1 else (1 if t < 0.2 else 2)
	var up := 2 if t < T_DOCK + 0.2 else (1 if t < T_DOCK + FOLD else 0)
	return mini(down, up)


## The band's opening, 0 (shut) .. 1 (open).
static func open_at(t: float) -> float:
	if SaveGame.reduce_flashing():
		return 1.0
	return _ease((t - T_PULL + 0.1) / 0.2) if t < T_DOCK else 1.0 - _ease((t - T_DOCK) / FOLD)


# --- drawing -------------------------------------------------------------------------------------

func _half() -> int:
	return mini(HALF, int(room.size.y / 2.0) - 2)


func _mid() -> Vector2:
	return (room.position + room.size / 2.0).round()


## Socket `k`'s top-left of `n`.
func socket_at(k: int, n: int) -> Vector2:
	var c := _mid()
	return Vector2(roundf(c.x - (n * PITCH - (PITCH - SOCK.x)) / 2.0 + k * PITCH), c.y - 78.0)


## Bay `i`'s chip middle on the rack (the frame's art px).
func bay_mid(i: int) -> Vector2:
	return tower_at + Tower.seat_at(i) + Vector2(11, 13)


static func _rect(ci: CanvasItem, x: float, y: float, w: float, h: float, col: Color) -> void:
	ci.draw_rect(Rect2(roundf(x), roundf(y), roundf(w), roundf(h)), col)


static func _brackets(ci: CanvasItem, x: float, y: float, w: float, h: float, col: Color, l := 6) -> void:
	var k := KitArt.ink()
	var cs := [[x, y, 1, 1], [x + w - 1, y, -1, 1], [x, y + h - 1, 1, -1], [x + w - 1, y + h - 1, -1, -1]]
	for pass_i in 2:
		for q: Array in cs:
			var bx: float = q[0]
			var by: float = q[1]
			var dx: int = q[2]
			var dy: int = q[3]
			if pass_i == 0:
				_rect(ci, minf(bx, bx + dx * (l - 1)) - 1, by - 1, l + 2, 3, k)
				_rect(ci, bx - 1, minf(by, by + dy * (l - 1)) - 1, 3, l + 2, k)
			else:
				_rect(ci, minf(bx, bx + dx * (l - 1)), by, l, 1, col)
				_rect(ci, bx, minf(by, by + dy * (l - 1)), 1, l, col)


func _dots(a: Vector2, b: Vector2, col: Color, gap := 2.0) -> void:
	var n := floori(a.distance_to(b) / gap)
	for i in n + 1:
		var p := a.lerp(b, float(i) / maxi(1, n)).round()
		draw_rect(Rect2(p, Vector2.ONE), col)


static func _text_tex(s: String, col: Color) -> Texture2D:
	return KitArt.tex_of("legend_txt|%s|%s" % [s, col.to_html()], func() -> KitBuf: return KitArt.text_buf(s, col))


## Text at `sc` times the font, its left at x (the glyphs' top at y).
func _text(s: String, x: float, y: float, col: Color, sc := 1) -> void:
	if s == "":
		return
	var tex := _text_tex(s, col)
	draw_texture_rect(tex, Rect2(roundf(x), roundf(y), tex.get_width() * sc, tex.get_height() * sc), false)


func _text_c(s: String, cx: float, y: float, col: Color, sc := 1) -> void:
	_text(s, cx - roundf(KitArt.text_width(s) * sc / 2.0), y, col, sc)


static func _dither_tex(level: int) -> Texture2D:
	return KitArt.tex_of("legend_dither|%d" % level, func() -> KitBuf:
		var b := KitBuf.new(4, 4)
		var cells: Array = [[0, 0], [2, 2]] if level == 1 else \
				[[0, 0], [2, 0], [1, 1], [3, 1], [0, 2], [2, 2], [1, 3], [3, 3], [1, 0], [3, 2]]
		for c: Array in cells:
			b.put(int(c[0]), int(c[1]), KitArt.ink())
		return b)


static func _chip_tex(id: String, state: int) -> Texture2D:
	return KitArt.tex_of("legend_chip|%s|%d" % [id, state], func() -> KitBuf: return KitCard.chip(id, CardModules.tag_of(id), state))


## M137.2: pin `i` (0 at the top) of the socket whose inside starts at `at`, on its right side or its left.
static func pin_rect(at: Vector2, i: int, right: bool) -> Rect2:
	return Rect2(at.x + (SOCK.x + 2.0 if right else -2.0 - PIN.x), at.y + PIN_TOP + i * PIN_GAP, PIN.x, PIN.y)


## M137.2: where member `k`'s cable (of `n`) ends: the outer end of its socket's left pin 1 + k (a pin
## of its own, so the cables come in on rows apart), at the pin's middle row.
func cable_end(k: int, n: int) -> Vector2:
	var pin := pin_rect(socket_at(k, n), clampi(1 + k, 0, PINS - 1), false)
	return Vector2(pin.position.x - 1.0, pin.position.y + floorf(PIN.y / 2.0))


## M137.2: the lock's gold traces from socket `k` to socket `k + 1` (of `n`), fully drawn: one per
## TRACE_PINS pin, from the right pin's outer end to the next socket's left pin's, the pin's height.
func trace_rects(k: int, n: int) -> Array[Rect2]:
	var out: Array[Rect2] = []
	for i: int in TRACE_PINS:
		var a := pin_rect(socket_at(k, n), i, true)
		var b := pin_rect(socket_at(k + 1, n), i, false)
		out.append(Rect2(a.end.x, a.position.y, b.position.x - a.end.x, PIN.y))
	return out


func _socket(at: Vector2, lit: bool) -> void:
	var gold := KitArt.ramp("gold")
	var k := KitArt.ink()
	_rect(self, at.x - 3, at.y - 3, SOCK.x + 6, SOCK.y + 6, k)
	_rect(self, at.x - 2, at.y - 2, SOCK.x + 4, SOCK.y + 4, gold[1] if lit else KitArt.c("ink", 2))
	_rect(self, at.x, at.y, SOCK.x, SOCK.y, KitArt.c("ink", 1))
	for i in PINS:
		var pin: Color = gold[3] if lit else KitArt.c("grey", 1)
		for right: bool in [false, true]:
			var r := pin_rect(at, i, right)
			draw_rect(r, pin)


func _draw() -> void:
	var gold := KitArt.ramp("gold")
	var calm := SaveGame.reduce_flashing()
	# The rack: the members' widgets flash once and wear blinking gold brackets (and keep them a
	# moment after play resumes).
	var bays: Array = []
	var bt := age
	if on:
		bays = (queue[0] as Dictionary)["bays"]
	elif _after >= 0.0:
		bays = _after_bays
		bt = T_END + _after
	for i: int in bays:
		var m := Rect2(tower_at + Vector2(KitTower.mount_rect(i).position), Vector2(KitTower.WW, KitTower.WH))
		if on and white_at(age, 0) and age < FLASH:
			draw_rect(m, Color.WHITE)
		var col: Color = gold[4] if calm or int(bt * 6.0) % 2 == 1 else gold[2]
		_brackets(self, m.position.x - 2, m.position.y - 2, m.size.x + 4, m.size.y + 4, col, 5)
	if not on:
		return
	var e: Dictionary = queue[0]
	var t := age
	# reduce_flashing: the band shows complete from the start, holds and goes.
	var ct := maxf(t, T_DOCK - 0.01) if calm else t
	var mods: Array = e["mods"]
	var n := mods.size()
	var lvl := dark_at(t)
	if lvl > 0:
		draw_texture_rect(_dither_tex(lvl), room, true)
	var c := _mid()
	var half := _half()
	var bh := roundi(open_at(t) * half) * 2
	var bx := room.position.x + 8.0
	var bw := room.size.x - 16.0
	if bh > 4:
		var by := c.y - bh / 2.0
		_rect(self, bx, by, bw, bh, KitArt.ink())
		_rect(self, bx, by + 1, bw, 1, gold[3])
		_rect(self, bx, by + bh - 2, bw, 1, gold[3])
		_rect(self, bx, by + 3, bw, 1, gold[0])
		_rect(self, bx, by + bh - 4, bw, 1, gold[0])
		var x := bx + 6.0
		while x < bx + bw - 6.0:
			_rect(self, x, by + 6, 2, 2, KitArt.c("ink", 3))
			_rect(self, x, by + bh - 8, 2, 2, KitArt.c("ink", 3))
			x += 12.0
	if bh >= half * 2 - 12:
		_draw_inside(e, ct, n, mods)
		if t < T_DOCK:
			var hint := Mobile.copy("ENTER / CLICK: SKIP", "TAP: SKIP")
			_text(hint, bx + bw - 10.0 - KitArt.text_width(hint), c.y + half - 20.0, KitArt.c("grey", 2))
	# The chips that left their bays: the bays show empty until the band folds.
	if t < T_DOCK + 0.2:
		for k in n:
			if calm or t >= T_PULL + k * STEP:
				var i := int((e["bays"] as Array)[k])
				draw_texture(Tower._bay_tex("", "", i, 0, "", false), tower_at + Vector2(KitTower.bay_rect(i).position - KitCard.BAY_PAD))
	# The dock: the gold chip flies from the band's middle to the buff bar.
	if not calm and t > T_DOCK + 0.1 and dock_fn.is_valid():
		var u := _ease((t - T_DOCK - 0.1) / FLIGHT)
		var to: Vector2 = dock_fn.call()
		var from := c - Vector2(6, 7)
		var name := String(e["name"])
		draw_texture(BuffBar.chip_tex("secret", name, CardCombos.source(name), -1.0, false, 3), from.lerp(to, u).round())


func _draw_inside(e: Dictionary, t: float, n: int, mods: Array) -> void:
	var gold := KitArt.ramp("gold")
	var calm := SaveGame.reduce_flashing()
	var c := _mid()
	var sy := c.y - 78.0
	var bays: Array = e["bays"]
	var states: Array = e["states"]
	# The cables: out of the bay, along the room's left edge, into the socket; lit in the chip's
	# tag colour as it leaves.
	if not calm and t < T_LOCK + 0.5:
		for k in n:
			var id := String(mods[k])
			var from := tower_at + Vector2(KitTower.bay_rect(int(bays[k])).end.x, 0) + Vector2(0, bay_mid(int(bays[k])).y - tower_at.y)
			var end := cable_end(k, n)   # M137.2: on a gold pin of its socket's left side
			var midx := room.position.x + 30.0 + k * 6.0
			var col: Color = KitCard.tag_ramp(CardModules.tag_of(id))[3] if t >= T_PULL + k * STEP else KitArt.c("ink", 3)
			var pts := [from, Vector2(midx, from.y), Vector2(midx, end.y), end]
			for q in 3:
				_dots(pts[q], pts[q + 1], col)
	# The sockets, then the chips flying to them (x1 -> x2) and landing with a click.
	for k in n:
		var sk := socket_at(k, n)
		var go := T_PULL + k * STEP
		var u := 1.0 if calm else clampf((t - go) / FLIGHT, 0.0, 1.0)
		var landed := u >= 1.0
		_socket(sk, landed and t >= T_LOCK)
		if t < go and not calm:
			continue
		var from := bay_mid(int(bays[k]))
		var to := sk + SOCK / 2.0
		var eu := _ease(u)
		var at := from.lerp(to, eu)
		var sc := 1.0 + eu
		var tex := _chip_tex(String(mods[k]), int(states[k]) if k < states.size() else 1)
		var sz := (Vector2(tex.get_size()) * sc).round()
		var dy := 2.0 if not calm and landed and t - go - FLIGHT < BOUNCE else 0.0
		draw_texture_rect(tex, Rect2((at - sz / 2.0).round() + Vector2(0, dy), sz), false)
		if not calm and landed and t - go - FLIGHT < CLICK:
			draw_rect(Rect2(sk, SOCK), Color.WHITE)
	# The lock: gold traces between the sockets with current running along them, the corner
	# brackets closing in, one white frame on the band.
	if t >= T_LOCK:
		var u := 1.0 if calm else _ease((t - T_LOCK) / LOCK_IN)
		for k in n - 1:
			for r: Rect2 in trace_rects(k, n):   # M137.2: pin to pin (the pins' rows, their height)
				_rect(self, r.position.x, r.position.y, roundf(r.size.x * u), r.size.y, gold[2])
				_rect(self, r.position.x, r.position.y + r.size.y - 1.0, roundf(r.size.x * u), 1, gold[1])
				if u >= 1.0 and not calm:
					_rect(self, r.position.x + fposmod(t * 40.0 + r.position.y * 3.0, r.size.x - 2.0), r.position.y, 2, 2, Color.WHITE)
		var pad := roundf((1.0 - u) * 14.0)
		var x0 := socket_at(0, n).x
		var x1 := socket_at(n - 1, n).x + SOCK.x
		_brackets(self, x0 - 10.0 - pad, sy - 8.0 - pad, x1 - x0 + 20.0 + pad * 2.0, 68.0 + pad * 2.0, gold[4], 8)
		if not calm and t >= T_LOCK + LOCK_IN and t < T_LOCK + LOCK_IN + CLICK:
			var half := _half()
			draw_rect(Rect2(room.position.x + 8.0, c.y - half, room.size.x - 16.0, half * 2.0), Color.WHITE)
	# The name: LEGENDARY COMBO between two growing traces, the name typed in at x3, the rule.
	if t >= T_NAME:
		var a := t - T_NAME
		var ty := sy + 68.0
		var head := "LEGENDARY COMBO"
		var tw := float(KitArt.text_width(head))
		_text_c(head, c.x, ty, gold[4])
		var lw := roundf(_ease(a / 0.25) * minf(150.0, room.size.x / 2.0 - tw / 2.0 - 30.0))
		_rect(self, c.x - tw / 2.0 - 8.0 - lw, ty + 3, lw, 1, gold[3])
		_rect(self, c.x + tw / 2.0 + 8.0, ty + 3, lw, 1, gold[3])
		_rect(self, c.x - tw / 2.0 - 10.0 - lw, ty + 2, 3, 3, gold[4])
		_rect(self, c.x + tw / 2.0 + 7.0 + lw, ty + 2, 3, 3, gold[4])
		var name := String(e["name"])
		var shown := name if calm else name.substr(0, ceili(clampf(a / 0.3, 0.0, 1.0) * name.length()))
		var nx := c.x - roundf(KitArt.text_width(name) * 3 / 2.0)
		_text(shown, nx + 2.0, ty + 14.0, gold[0], 3)
		_text(shown, nx, ty + 12.0, KitArt.c("bone", 4), 3)
		if a > 0.45:
			_text_c(String(e["line"]), c.x, ty + 42.0, gold[4], 2)
		if a > 0.75:
			_text_c(String(e["sub"]), c.x, ty + 62.0, KitArt.c("bone", 2))
