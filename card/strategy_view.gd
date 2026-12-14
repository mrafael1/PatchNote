class_name StrategyView
extends Node2D
## M128 (mockup v43): STRATEGY MODE's looks. Two of these, made the first time a turn fight runs:
## - `ui` false: in the world (scale WORLD_PX, so one unit is one art px): on your turn the move or
##   dash ring around the player (Path draws it), the dotted line to the dithered ghost at the
##   target, Anticipation's forecast (red dotted shot paths ending in a ring, walker paths, aim
##   lines, a red "!" on the ghost when that spot gets hit), the gold aim line while a SHOT is
##   picked; any time, the shots' tracers and the dash's afterimages.
## - `ui` true: on the art frame: the violet dither along the floor's edge (time is stopped), the
##   turn plate top-centre ("YOUR TURN n" cyan, "ENEMY TURN" red) and, on your turn, the action bar
##   under the room (MOVE / DASH / SHOT with its pips / END TURN; M128.1 the hand of cards).
##   M128.2: the turn panel instead (the actions left, T's cap; MOVE / DASH / SHOT / RELOAD / END
##   TURN with their key caps), the T tag by the plate, the grey "STRATEGY OFF" plate while T has it
##   off in a fight. M132.3: the plate and the panel on top lower, T's cap clear of the tag's rim
##   and its text centred (CardStrategy.tag_text_at); the hand of cards is gone.
## M132.3 STRATEGY SQUAD: in the room the selected monster in white brackets, its MOVE ring (mint)
## with the dotted line to where it would stand, or its ATTACK reach (red) with the enemies it can hit
## bracketed (the one under the pointer gold); a mint chevron over each other monster with something
## left; a monster's move leaves mint dots. On the panel the monster's buttons (MOVE, ATTACK, NEXT,
## END TURN) and its name, level and pips; the player's top row says TAB for the team.
## Runs while the tree is paused. Looks only: it reads CardStrategy and draws; no RNG, no rules.

var strategy: CardStrategy
var ui := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	z_index = 30 if ui else 20


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	if strategy == null or strategy.game == null:
		return
	if ui:
		_draw_ui()
	else:
		_draw_world()


# --- helpers (art px) -------------------------------------------------------------------------------

func _px(x: float, y: float, w: float, h: float, col: Color) -> void:
	draw_rect(Rect2(roundf(x), roundf(y), w, h), col)


func _dots(a: Vector2, b: Vector2, col: Color, gap := 4.0, w := 1.0) -> void:
	var d := a.distance_to(b)
	var n := maxi(1, floori(d / gap))
	for i in n + 1:
		var p := a.lerp(b, float(i) / n)
		_px(p.x, p.y, w, w, col)


func _ring(c: Vector2, r: float, col: Color, col2: Color) -> void:
	var n := floori(r * 2.2)
	for i in n:
		if i % 3 == 2:
			continue
		var a := float(i) / n * TAU
		_px(c.x + cos(a) * r, c.y + sin(a) * r, 1, 1, col if i % 3 != 0 else col2)


func _text(s: String, at: Vector2, col: Color, big := false) -> float:
	var key := "strat|%s|%s|%d" % [s, col.to_html(), int(big)]
	var tex := KitArt.tex_of(key, func() -> KitBuf: return KitArt.text_buf(s, col, big))
	draw_texture(tex, at.round())
	return KitArt.text_width(s, big)


func _text_c(s: String, cx: float, y: float, col: Color, big := false) -> void:
	_text(s, Vector2(roundf(cx - KitArt.text_width(s, big) / 2.0), y), col, big)


## The mockup's plate: an ink rim with cut corners, the ramp's dark fill, a light top and left edge.
func _plate(r: Rect2, ramp: Array) -> void:
	var x := r.position.x
	var y := r.position.y
	var w := r.size.x
	var h := r.size.y
	var ink := KitArt.ink()
	_px(x + 1, y, w - 2, h, ink)
	_px(x, y + 1, w, h - 2, ink)
	_px(x + 1, y + 1, w - 2, h - 2, ramp[1])
	_px(x + 1, y + 1, w - 2, 1, ramp[3])
	_px(x + 1, y + 1, 1, h - 2, ramp[2])
	_px(x + 1, y + h - 2, w - 2, 1, ramp[0])
	_px(x + w - 2, y + 1, 1, h - 2, ramp[0])


func _brackets(r: Rect2, col: Color, l := 4) -> void:
	var ink := KitArt.ink()
	var x0 := r.position.x
	var y0 := r.position.y
	var x1 := r.end.x - 1
	var y1 := r.end.y - 1
	for pass_i in 2:
		var c := ink if pass_i == 0 else col
		var g := 1.0 if pass_i == 0 else 0.0
		for corner: Array in [[x0, y0, 1, 1], [x1, y0, -1, 1], [x0, y1, 1, -1], [x1, y1, -1, -1]]:
			var bx := float(corner[0])
			var by := float(corner[1])
			var dx := float(corner[2])
			var dy := float(corner[3])
			_px(minf(bx, bx + dx * (l - 1)) - g, by - g, l + 2 * g, 1 + 2 * g, c)
			_px(bx - g, minf(by, by + dy * (l - 1)) - g, 1 + 2 * g, l + 2 * g, c)


## The player's sprite with every other row left out (a ghost), its centre at `c`.
func _ghost(name: String, frame: int, c: Vector2, flip: bool) -> void:
	var key := "strat_ghost|%s|%d|%d" % [name, frame, int(flip)]
	var tex := KitArt.tex_of(key, func() -> KitBuf:
		var src := KitArt.sprite(name, frame, false, flip)
		var b := KitBuf.new(src.w, src.h)
		for y in range(0, src.h, 2):
			for x in src.w:
				if src.filled(x, y):
					b.put(x, y, src.at(x, y))
		return b)
	var sz := tex.get_size()
	draw_texture(tex, Vector2(c.x - roundf(sz.x / 2.0), c.y + 6.0 - sz.y).round())


# --- the room ----------------------------------------------------------------------------------------

func _draw_world() -> void:
	var s := strategy
	var game := s.game
	var k := CardGame.WORLD_PX
	var now := Time.get_ticks_msec()
	if s.your_turn() and s.squad_on():
		_draw_squad()
	if s.your_turn() and is_instance_valid(game.player):
		var me: Vector2 = game.player.global_position / k
		var moving := (s.mode == CardStrategy.MOVE or s.mode == CardStrategy.DASH) and s.can_move(s.mode == CardStrategy.DASH)
		var ghost := s.ghost_at() / k
		var fc := s.forecast(s.ghost_at())
		if moving:
			var dash := s.mode == CardStrategy.DASH
			var rp := KitArt.ramp("violet" if dash else "cyan")
			var r := s.reach() / k
			_ring(me, r, rp[2], rp[4])
			_ring(me, r - 2.0, rp[1], rp[1])
			_dots(me, ghost, rp[3], 3.0)
		var red := KitArt.ramp("red")
		for sh: Array in fc["shots"]:
			var a: Vector2 = sh[0] / k
			var b: Vector2 = sh[1] / k
			_dots(a, b, red[3] if bool(sh[2]) else red[1], 4.0)
			_ring(b, 4.0, red[2], red[3])
		for f: Vector2 in fc["aims"]:
			_dots(f / k, ghost, red[1], 6.0)
		for wk: Array in fc["walkers"]:
			var a2: Vector2 = wk[0] / k
			var b2: Vector2 = wk[1] / k
			_dots(a2, b2, red[2], 3.0, 2.0)
			if bool(wk[2]):
				_px(b2.x - 4, b2.y - 1, 9, 3, red[3])
				_px(b2.x - 1, b2.y - 4, 3, 9, red[3])
			else:
				_ring(b2, 5.0, red[2], red[3])
		if moving:
			_ghost("player", 0, ghost, ghost.x < me.x)
			if bool(fc["hit"]):
				var ink := KitArt.ink()
				_px(ghost.x - 2, ghost.y - 22, 5, 9, ink)
				_px(ghost.x - 1, ghost.y - 21, 3, 5, red[3])
				_px(ghost.x - 1, ghost.y - 15, 3, 1, red[3])
		elif s.can_shoot() and s.mode != "":
			_dots(me, s.pointer_world() / k, KitArt.c("gold", 2), 5.0)
			if bool(fc["hit"]):
				var ink2 := KitArt.ink()
				_px(me.x - 2, me.y - 26, 5, 9, ink2)
				_px(me.x - 1, me.y - 25, 3, 5, red[3])
				_px(me.x - 1, me.y - 19, 3, 1, red[3])
	var keep: Array = []
	for e: Dictionary in s.fx:
		var age := now - int(e["at"])
		var a3: Vector2 = Vector2(e["from"]) / k
		var b3: Vector2 = Vector2(e["to"]) / k
		if String(e["k"]) == "tracer":
			if age < CardStrategy.FX_TRACER_MS:
				_dots(a3, b3, KitArt.c("gold", 4), 2.0, 2.0)
				keep.append(e)
		elif String(e["k"]) == "step":
			if age < CardStrategy.FX_TRAIL_MS:
				_dots(a3, b3, KitArt.c("mint", 3), 3.0, 2.0)
				keep.append(e)
		elif age < CardStrategy.FX_TRAIL_MS:
			for i in range(1, 4):
				_ghost("player", 6, a3.lerp(b3, i / 4.0), b3.x < a3.x)
			keep.append(e)
	s.fx = keep


# --- the frame ----------------------------------------------------------------------------------------

var _turn_seen := -1
var _turn_at := 0


## M128.2: a key cap (cream, ink rim, a dark lip), its text in the small font; returns its width.
func _cap(t: String, at: Vector2, dim := false) -> float:
	var w := CardStrategy.cap_w(t)
	var bone := KitArt.ramp("bone")
	var x := roundf(at.x)
	var y := roundf(at.y)
	_px(x + 1, y, w - 2, 12, KitArt.ink())
	_px(x, y + 1, w, 10, KitArt.ink())
	_px(x + 1, y + 1, w - 2, 10, bone[1] if dim else bone[2])
	_px(x + 1, y + 1, w - 2, 8, bone[2] if dim else bone[4])
	_text(t, Vector2(x + 4, y + 1), KitArt.ink())
	return w


## A flat button face: ink rim with cut corners, its fill, a light top and a dark bottom row.
func _face(r: Rect2, fill: Color, hi: Color, lo: Color) -> void:
	var ink := KitArt.ink()
	_px(r.position.x + 1, r.position.y, r.size.x - 2, r.size.y, ink)
	_px(r.position.x, r.position.y + 1, r.size.x, r.size.y - 2, ink)
	_px(r.position.x + 1, r.position.y + 1, r.size.x - 2, r.size.y - 2, fill)
	_px(r.position.x + 1, r.position.y + 1, r.size.x - 2, 1, hi)
	_px(r.position.x + 1, r.position.y + r.size.y - 3, r.size.x - 2, 2, lo)


## Pips in a row (n lit of `of`): ink-rimmed 5 x 5 squares.
func _pips(at: Vector2, n: int, of: int, lit: Color) -> float:
	var dark := KitArt.c("ink", 3)
	for i in of:
		_px(at.x + i * 7, at.y, 6, 6, KitArt.ink())
		_px(at.x + i * 7 + 1, at.y + 1, 4, 4, lit if i < n else dark)
	return of * 7.0


func _draw_ui() -> void:
	var s := strategy
	var game := s.game
	var room := Rect2(Vector2(game.room_at), Vector2(StageRoom.art_size()))
	var plate_y := s.plate_y()   # M132.3: lower (CardStrategy.PLATE_Y)
	var tip_open := game.buff_bar != null and game.buff_bar.visible and game.buff_bar.hovered() >= 0   # its tags hang over the plate
	if s.idle_off() and not tip_open:
		# M128.2: T turned it off: a grey plate says so, and how to turn it back on.
		var off_label := "STRATEGY OFF"
		var ow := KitArt.text_width(off_label, true) + 16
		var opr := Rect2(roundf(room.get_center().x - ow / 2.0), plate_y, ow, CardStrategy.PLATE_H)
		_plate(opr, KitArt.ramp("grey"))
		_text_c(off_label, opr.get_center().x, opr.position.y + 3, KitArt.ink(), true)
		_toggle_tag(_tag_at(opr, "TURNS"), "TURNS")
		return
	if not s.fighting():
		return
	var mine := s.your_turn()
	if mine:
		# Time is stopped: a violet dither just inside the floor's top and bottom edges.
		var vi := KitArt.c("violet", 2)
		var x := room.position.x + 16
		while x < room.end.x - 16:
			for yy: float in [room.position.y + 33, room.position.y + 35, room.end.y - 18, room.end.y - 16]:
				if (int(x) + int(yy)) % 4 == 0:
					_px(x, yy, 1, 1, vi)
			x += 2
	var label := "YOUR TURN %d" % s.turn if mine else "ENEMY TURN"
	var lw := KitArt.text_width(label, true) + 16
	# In the boss's room its health bar sits on the room's top edge: the plate goes under it.
	var pr := Rect2(roundf(room.get_center().x - lw / 2.0), plate_y, lw, CardStrategy.PLATE_H)
	if is_instance_valid(game.player):
		# M128.2: never over the player (the boss's room puts the plate where its door lets you in).
		var me: Vector2 = room.position + game.player.global_position / CardGame.WORLD_PX
		if pr.grow_individual(4, 4, 70, 22).has_point(me):
			var tag_w := CardStrategy.tag_w("REAL TIME")
			pr.position.x = maxf(room.position.x + 4, roundf(me.x - 16 - tag_w - 4 - lw))   # left of the player, its tag too
	if not tip_open and not s.plate_in_panel():
		_plate(pr, KitArt.ramp("cyan" if mine else "red"))
		_text_c(label, pr.get_center().x, pr.position.y + 3, KitArt.ink(), true)
		_toggle_tag(_tag_at(pr, "REAL TIME"), "REAL TIME")
	if not mine:
		_turn_seen = -1
		return
	_panel()


## Where T's tag goes: right of plate `pr`, or left of it when the minimap is there.
func _tag_at(pr: Rect2, what: String) -> Vector2:
	var w := CardStrategy.tag_w(what)
	var at := Vector2(pr.end.x + 4, pr.position.y)
	var hud := strategy.game.hud
	if hud != null and not hud.map_ripped:
		var m: Rect2 = hud.map_rect()
		m.position += hud.position
		if Rect2(at, Vector2(w, CardStrategy.TAG_H)).grow(2).intersects(m):
			at.x = pr.position.x - 4 - w
	return at


## The toggle's tag beside the turn plate: T's cap on a dark plate and what it does. M132.3: the cap
## 2 px under the top rim, the text centred between the cap and the right rim.
func _toggle_tag(at: Vector2, what: String) -> void:
	_plate(Rect2(at.x, at.y, CardStrategy.tag_w(what), CardStrategy.TAG_H), KitArt.ramp("ink"))
	_cap(CardStrategy.toggle_cap(), at + CardStrategy.TAG_CAP)
	_text(what, at + CardStrategy.tag_text_at(what), KitArt.c("bone", 3))


## M128.2: the turn panel: it rises over the room's bottom (or sits under the plate when the player
## stands there): the actions left, T, then the buttons with their key caps. M132.3: a monster
## selected, its name, level and pips and its buttons; the player's row says TAB for the team.
func _panel() -> void:
	var s := strategy
	var now := Time.get_ticks_msec()
	if _turn_seen != s.turn:
		_turn_seen = s.turn
		_turn_at = now
	var pr := s.panel_rect()
	var rise := 0.0
	if not SaveGame.reduce_flashing() and not s.on_top():
		var u := clampf((now - _turn_at) / 160.0, 0.0, 1.0)
		rise = roundf((1.0 - u) * (1.0 - u) * (pr.size.y + 4.0))
	var off := Vector2(0, rise)
	var inkr := KitArt.ramp("ink")
	var p2 := Rect2(pr.position + off, pr.size)
	_plate(p2, inkr)
	var vi := KitArt.c("violet", 2)
	# The top row: what is left this turn, a refusal.
	var hx := p2.position.x + 6
	var dx := hx - 3
	while dx < p2.end.x - 3:
		_px(dx, p2.position.y + 13, 1, 1, vi)
		dx += 2
	var hy := p2.position.y + 3
	var bone3 := KitArt.c("bone", 3)
	if s.unit >= 0:
		hx += _text("%s LV %d" % [s.unit_name(s.unit), s.unit_lv(s.unit)], Vector2(hx, hy), KitArt.c("mint", 3)) + 8
		hx += _text("MOVE", Vector2(hx, hy), bone3) + 4
		hx += _pips(Vector2(hx, hy + 2), 1 if s.can_unit_move(s.unit) else 0, 1, KitArt.c("mint", 3)) + 8
		hx += _text("ACTION", Vector2(hx, hy), bone3) + 4
		hx += _pips(Vector2(hx, hy + 2), 1 if s.can_unit_act(s.unit) else 0, 1, KitArt.c("red", 3))
	else:
		hx += _text("MOVE", Vector2(hx, hy), bone3) + 4
		hx += _pips(Vector2(hx, hy + 2), 0 if s.moved else 1, 1, KitArt.c("cyan", 3)) + 8
		hx += _text("SHOTS", Vector2(hx, hy), bone3) + 4
		hx += _pips(Vector2(hx, hy + 2), s.shots, Tuning.card_strategy_shots, KitArt.c("gold", 3))
		var team := s.squad_units().filter(func(i: int) -> bool: return s.unit_left(i)).size()
		if s.squad_on() and team > 0:
			hx += 8
			hx += _text("TAB", Vector2(hx, hy), KitArt.c("mint", 3)) + 4
			hx += _text("TEAM %d" % team, Vector2(hx, hy), bone3)
	if s.plate_in_panel():
		# The panel took the plate's place: "YOUR TURN n" and T's cap and text in its top row (M132.3:
		# the cap 2 px under the panel's rim, the texts on its middle).
		var tl := "YOUR TURN %d" % s.turn
		var cw := CardStrategy.cap_w(CardStrategy.toggle_cap())
		var tx := p2.end.x - 6 - (cw + CardStrategy.TAG_GAP + KitArt.text_width("REAL TIME"))
		_text(tl, Vector2(tx - 10 - KitArt.text_width(tl, true), p2.position.y + 3), KitArt.c("cyan", 3), true)
		_cap(CardStrategy.toggle_cap(), Vector2(tx, p2.position.y + CardStrategy.TAG_CAP.y))
		_text("REAL TIME", Vector2(tx + cw + CardStrategy.TAG_GAP, p2.position.y + CardStrategy.tag_text_at("REAL TIME").y), bone3)
	if now - s.said_at < 1200:
		var sx := hx + 8 if s.plate_in_panel() else p2.end.x - 6 - KitArt.text_width(s.said)
		_text(s.said, Vector2(sx, hy), KitArt.c("red", 3))
	for b: Dictionary in s.buttons():
		_button(b, off)


## A button: its key cap and label, the readout under them; the picked one gold in white brackets,
## RELOAD gold while the magazine is empty, END TURN gold when nothing is left, the ones that cannot
## act dark.
func _button(b: Dictionary, off: Vector2) -> void:
	var s := strategy
	var r: Rect2 = b["rect"]
	r.position += off
	var id := String(b["id"])
	var is_end := id == CardStrategy.END
	var dark := s.off(id)
	var picked := not dark and s.mode == id and id in [CardStrategy.MOVE, CardStrategy.DASH, CardStrategy.SHOT, CardStrategy.ATTACK]
	var spent := not s.player_left() and not s.squad_units().any(func(i: int) -> bool: return s.unit_left(i))
	var hot := (id == CardStrategy.RELOAD and s.empty() and s.can_reload()) or (is_end and spent)
	var grey := KitArt.ramp("grey")
	var gold := KitArt.ramp("gold")
	if dark:
		_face(r, KitArt.ramp("ink")[2], KitArt.ramp("ink")[3], KitArt.ramp("ink")[1])
	elif picked or hot:
		_face(r, gold[3], gold[4], gold[1])
	elif id == CardStrategy.NEXT:
		var mint := KitArt.ramp("mint")
		_face(r, mint[3], mint[4], mint[2])
	else:
		_face(r, grey[3], grey[4], grey[2])
	var cw := _cap(String(b["key"]), r.position + Vector2(4, 3), dark)
	_text(String(b["label"]), r.position + Vector2(4 + cw + 3, 4), grey[1] if dark else KitArt.ink(), true)
	var read := s.readout(id)
	var rc: Color = grey[1] if dark else KitArt.c("ink", 2)
	if id == CardStrategy.SHOT and s.empty():
		rc = KitArt.c("red", 2)
	_text(read, r.position + Vector2(5, 16), rc)
	if picked:
		_brackets(r.grow(2), Color.WHITE)
	elif hot and id == CardStrategy.RELOAD:
		_brackets(r.grow(2), KitArt.c("gold", 4))


## M132.3: monster `n`'s sprite in mint with every other row left out (a ghost), its feet at `c`.
func _monster_ghost(n: TeamMonster, c: Vector2, flip: bool) -> void:
	if n == null:
		return
	var look := n.look
	var tex := KitArt.tex_of("strat_mghost|%s|%d" % [look, int(flip)], func() -> KitBuf:
		var src := KitMods4.recolour(KitArt.sprite(look, 0, false, flip), "mint")
		var b := KitBuf.new(src.w, src.h)
		for y in range(0, src.h, 2):
			for x in src.w:
				if src.filled(x, y):
					b.put(x, y, src.at(x, y))
		return b)
	var sz := tex.get_size()
	draw_texture(tex, Vector2(c.x - roundf(sz.x / 2.0), c.y + TeamMonster.GROUND / CardGame.WORLD_PX + 1.0 - sz.y).round())


# --- M132.3 STRATEGY SQUAD in the room ------------------------------------------------------------------

func _draw_squad() -> void:
	var s := strategy
	var k := CardGame.WORLD_PX
	var mint := KitArt.ramp("mint")
	var red := KitArt.ramp("red")
	for i in s.squad_units():
		var n := s.unit_body(i)
		if n == null:
			continue
		var c := n.global_position / k
		if i == s.unit:
			continue
		if s.unit_left(i):
			# A chevron over a monster that still has something to do (Tab or a click selects it).
			var y := c.y - 24.0   # over its level bar
			var ink := KitArt.ink()
			_px(c.x - 3, y - 1, 7, 2, ink)
			_px(c.x - 2, y + 1, 5, 2, ink)
			_px(c.x - 1, y + 3, 3, 1, ink)
			_px(c.x - 2, y, 5, 1, mint[4])
			_px(c.x - 1, y + 1, 3, 1, mint[3])
			_px(c.x, y + 2, 1, 1, mint[3])
	if s.unit < 0:
		return
	var body := s.unit_body(s.unit)
	if body == null:
		return
	var me := body.global_position / k
	_brackets(Rect2(me.x - 11, me.y - 11, 22, 18), Color.WHITE, 5)
	if s.mode == CardStrategy.MOVE and s.can_unit_move(s.unit):
		var r := Tuning.card_squad_move / k
		_ring(me, r, mint[2], mint[4])
		_ring(me, r - 2.0, mint[1], mint[1])
		var to := s.target_of(s.pointer_world(), Tuning.card_squad_move, body.global_position) / k
		_dots(me, to, mint[4], 4.0, 2.0)
		_monster_ghost(body as TeamMonster, to, to.x < me.x)
	elif s.mode == CardStrategy.ATTACK and s.can_unit_act(s.unit):
		_ring(me, s.unit_reach(s.unit) / k, red[2], red[3])
		var aim := s.unit_target(s.unit, s.pointer_world())
		for foe in s.unit_targets(s.unit):
			var f := foe.global_position / k
			_brackets(Rect2(f.x - 10, f.y - 12, 20, 18), KitArt.c("gold", 4) if foe == aim else red[3], 4)
		if aim != null:
			_dots(me, aim.global_position / k, KitArt.c("gold", 3), 4.0)
