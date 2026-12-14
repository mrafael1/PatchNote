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
		elif age < CardStrategy.FX_TRAIL_MS:
			for i in range(1, 4):
				_ghost("player", 6, a3.lerp(b3, i / 4.0), b3.x < a3.x)
			keep.append(e)
	s.fx = keep


# --- the frame ----------------------------------------------------------------------------------------

func _draw_ui() -> void:
	var s := strategy
	var game := s.game
	if not s.fighting():
		return
	var room := Rect2(Vector2(game.room_at), Vector2(StageRoom.art_size()))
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
	var boss := game.stage != null and game.room().kind == StageRoom.BOSS
	var pr := Rect2(roundf(room.get_center().x - lw / 2.0), room.position.y + (40 if boss else 6), lw, 15)
	_plate(pr, KitArt.ramp("cyan" if mine else "red"))
	_text_c(label, pr.get_center().x, pr.position.y + 3, KitArt.ink(), true)
	if not mine:
		return
	var ink := KitArt.ink()
	var grey := KitArt.ramp("grey")
	var inkr := KitArt.ramp("ink")
	var gold := KitArt.ramp("gold")
	var bs := s.buttons()
	if not bs.is_empty():
		# The bar sits on the bezel band: an ink strip under it.
		var r0: Rect2 = bs[0]["rect"]
		var r1: Rect2 = bs[bs.size() - 1]["rect"]
		_px(r0.position.x - 6, r1.position.y - 2, r1.end.x - r0.position.x + 12, 24, inkr[0])
	for b: Dictionary in bs:
		var r: Rect2 = b["rect"]
		if b.has("card"):
			_card(b, r)
			continue
		var id := String(b["id"])
		var is_end := id == CardStrategy.END
		var sel := s.mode == id
		var off := s.off(id)
		var done := s.moved and s.shots < 1
		var ramp: Array = inkr if off else (gold if (is_end and done) or (not is_end and sel) else grey)
		_plate(r, ramp)
		if off:
			_px(r.position.x + 1, r.position.y + 1, r.size.x - 2, r.size.y - 2, inkr[2])
		_text(String(b["label"]), r.position + Vector2(6, 6), grey[1] if off else ink)
		if id == CardStrategy.SHOT:
			for i in Tuning.card_strategy_shots:
				_px(r.position.x + 35 + i * 9, r.position.y + 6, 7, 7, ink)
				_px(r.position.x + 36 + i * 9, r.position.y + 7, 5, 5, gold[4] if i < s.shots else inkr[3])
		if sel:
			_brackets(r.grow(2), Color.WHITE)
	var hint := "PLAY UP TO %d (%d/%d)" % [Tuning.card_strategy_play, s.played, Tuning.card_strategy_play] if s.deck_on() else "KEYS 1 2 3, SPACE"
	if Time.get_ticks_msec() - s.said_at < 1200:
		hint = s.said
	var last: Rect2 = bs[bs.size() - 1]["rect"]
	if last.end.x + 8 + KitArt.text_width(hint) < room.end.x - 4:
		_text(hint, Vector2(last.end.x + 10, last.position.y + 6), grey[2])


## M128.1: a card of the hand: cream with its colour band, label and readout; PLAYED or locked
## greyed; the selected one lifted 5 px in white brackets.
func _card(b: Dictionary, r: Rect2) -> void:
	var s := strategy
	var c: Dictionary = b["card"]
	var label := String(b["label"])
	var i := int(b["id"])
	var used := bool(c["used"])
	var picked := s.sel == i
	var lock := not used and not picked and not s.card_open(i)
	var grey := used or lock
	var ink := KitArt.ink()
	var inkr := KitArt.ramp("ink")
	var bone := KitArt.ramp("bone")
	var band := KitArt.ramp(String(CardStrategy.CARD_RAMP.get(label, "gold")))
	var y := r.position.y + 8 - (5 if picked else 0)
	var x := r.position.x
	var w := r.size.x
	var h := 30.0
	_px(x + 1, y, w - 2, h, ink)
	_px(x, y + 1, w, h - 2, ink)
	_px(x + 1, y + 1, w - 2, h - 2, inkr[2] if grey else bone[3])
	_px(x + 1, y + 1, w - 2, 9, inkr[3] if grey else band[2])
	_px(x + 1, y + 1, w - 2, 1, inkr[4] if grey else band[4])
	var tc: Color = KitArt.c("grey", 1) if grey else ink
	_text_c(label, x + w / 2.0, y + 1, tc)
	var read := "PLAYED" if used else String({CardStrategy.MOVE: "5 TILES", CardStrategy.DASH: "8 TILES", CardStrategy.SHOT: "SHOT"}.get(label, CardStrategy.CARD_MOD.get(label, "")))
	_text_c(read, x + w / 2.0, y + 16, KitArt.c("grey", 1) if grey else KitArt.c("ink", 1))
	if picked:
		_brackets(Rect2(x - 2, y - 2, w + 4, h + 4), Color.WHITE)
