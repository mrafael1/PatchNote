class_name QuantizeView
extends Node2D
## M138 (mockup v46): QUANTIZE's looks. Three of these, made the first time a room snaps (or a boss
## fight runs with QUANTIZE on the card): never in a run without it.
## - FLOOR (world, under the bodies): the floor's own tile seams lit violet, a step brighter on each tick
##   (the Clock's pulse: violet 1 for 150 ms on the tick, then 0); the snap-in, the seams lit row by row
##   in violet brackets over SWEEP_MS; at x2 / x3 every other tile near you in a violet (x3: and gold)
##   dither that flips on the beat. Under reduce_flashing: the seams faintly lit and steady, no sweep,
##   the dither still.
## - MARKS (world, over the bodies): the red marks one beat ahead (a chaser's next tile bracketed, a red
##   X when it is yours; a shooter's aim dotted down its lane, its shot's tile; a charger's tell dotting
##   the whole lane, then its charge's tiles), the grid shots stepping a tile a beat with their next tile
##   marked, a charger's dizzy stars, your beat's tracers and the rising signs (MISS, -1, x2).
## - UI (on the art frame): the "x2  COMBO n" plate top middle (grey, violet at x2, gold at x3); the beat
##   bar on the floor's bottom edge (the top when you stand in its band): beats slide in from both sides
##   to the metronome, the gold blocks the window (bright while it is open), the centre red on a MISS;
##   "KEYS: STEP + SHOOT  DASH: HOP" (Polish 2026-12-15: the hop; an acted beat fires) and Timer's "PAR n BEATS" (then "E: USE", Polish 2026-12-15) left of it, "100 BPM" and "WIN 150 MS" right
##   (M138.1: each pair on a dark plate of its own on the floor, off the walls).
##   In a boss fight the grey "BOSS: REAL TIME" plate instead.
## Runs while the tree is held. Looks only: it reads CardQuantize and draws; no RNG, no rules.

const FLOOR := 0
const MARKS := 1
const UI := 2
const BAR_H := 22.0
const BAR_SP := 36.0          ## art px between two beats on the bar
const PLATE_Y := 6.0          ## the combo plate's top under the room's top

var q: CardQuantize
var layer := FLOOR


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	z_index = [-5, 20, 30][layer]


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	if q == null or q.game == null or q.game.stage == null:
		return
	match layer:
		FLOOR:
			if q.snapped:
				_draw_floor()
		MARKS:
			_draw_marks()
		UI:
			_draw_ui()


# --- helpers (art px) ------------------------------------------------------------------------------

func _px(x: float, y: float, w: float, h: float, col: Color) -> void:
	draw_rect(Rect2(roundf(x), roundf(y), w, h), col)


func _dots(a: Vector2, b: Vector2, col: Color, gap := 4.0, w := 1.0) -> void:
	var n := maxi(1, floori(a.distance_to(b) / gap))
	for i in n + 1:
		var p := a.lerp(b, float(i) / n)
		_px(p.x, p.y, w, w, col)


func _text(s: String, at: Vector2, col: Color, big := false) -> float:
	var key := "quant|%s|%s|%d" % [s, col.to_html(), int(big)]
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


## Corner brackets round `r` (an ink rim under them), `l` px long.
func _brackets(r: Rect2, col: Color, l := 4, rim := true) -> void:
	var ink := KitArt.ink()
	var x0 := r.position.x
	var y0 := r.position.y
	var x1 := r.end.x - 1
	var y1 := r.end.y - 1
	for pass_i in 2:
		if pass_i == 0 and not rim:
			continue
		var c := ink if pass_i == 0 else col
		var g := 1.0 if pass_i == 0 else 0.0
		for corner: Array in [[x0, y0, 1, 1], [x1, y0, -1, 1], [x0, y1, 1, -1], [x1, y1, -1, -1]]:
			var bx := float(corner[0])
			var by := float(corner[1])
			var dx := float(corner[2])
			var dy := float(corner[3])
			_px(minf(bx, bx + dx * (l - 1)) - g, by - g, l + 2 * g, 1 + 2 * g, c)
			_px(bx - g, minf(by, by + dy * (l - 1)) - g, 1 + 2 * g, l + 2 * g, c)


static func _tile_px(c: Vector2i) -> Vector2:
	return Vector2(c) * 16.0


func _tile_mark(c: Vector2i, col: Color, l := 4) -> void:
	_brackets(Rect2(_tile_px(c) + Vector2(1, 1), Vector2(14, 14)), col, l)


func _tile_cross(c: Vector2i, col: Color) -> void:
	var m := _tile_px(c) + Vector2(8, 8)
	var ink := KitArt.ink()
	for i in range(-4, 5):
		_px(m.x + i - 1, m.y + i - 1, 3, 3, ink)
		_px(m.x + i - 1, m.y - i - 1, 3, 3, ink)
	for i in range(-4, 5):
		_px(m.x + i, m.y + i, 1, 1, col)
		_px(m.x + i, m.y - i, 1, 1, col)


## A tile's mark: the red X on your tile, brackets elsewhere.
func _mark(c: Vector2i, col: Color, l := 4) -> void:
	if c == q.tile:
		_tile_cross(c, KitArt.c("red", 3))
	else:
		_tile_mark(c, col, l)


# --- the floor -------------------------------------------------------------------------------------

func _draw_floor() -> void:
	var ms := Time.get_ticks_msec()
	var calm := SaveGame.reduce_flashing()
	var since := ms - q.beat_ms
	var vi := KitArt.ramp("violet")
	var lvl := 0
	if not calm:
		lvl = 1 if since < 150 else 0   # a pulse, not a flash: violet 2 over the whole floor read as a strobe
	var seam: Color = vi[lvl]
	for c: Vector2i in q.floor_tiles():
		var p := _tile_px(c)
		_px(p.x + 15, p.y, 1, 16, seam)
		_px(p.x, p.y + 15, 16, 1, seam)
	# The combo: every other tile near you in dither, flipping on the beat (still under reduce_flashing).
	var m := q.mult()
	if m > 1:
		var flip := 0 if calm else posmod(q.ticked, 2)
		var reach := 6 if m == 3 else 4
		var gold := KitArt.c("gold", 2)
		for c: Vector2i in q.floor_tiles():
			if (c.x + c.y + flip) % 2 != 0 or absi(c.x - q.tile.x) + absi(c.y - q.tile.y) > reach:
				continue
			var col: Color = gold if m == 3 and (c.x + c.y) % 4 == flip * 2 else vi[2]
			var p2 := _tile_px(c) + Vector2(1, 1)
			for yy in range(0, 14, 2):
				for xx in range(((yy >> 1) & 1) * 2, 14, 4):
					_px(p2.x + xx, p2.y + yy, 1, 1, col)
	# The snap: the seams light row by row in violet brackets.
	var age := ms - q.snap_ms
	if not calm and age < CardQuantize.SWEEP_MS:
		var rows := StageRoom.rows
		var lit := floori(float(age) / CardQuantize.SWEEP_MS * rows) + 1
		for c: Vector2i in q.floor_tiles():
			if c.y < lit:
				_brackets(Rect2(_tile_px(c), Vector2(16, 16)), vi[4] if c.y == lit - 1 else vi[2], 2, false)


# --- the marks -------------------------------------------------------------------------------------

func _draw_marks() -> void:
	var ms := Time.get_ticks_msec()
	var red := KitArt.ramp("red")
	var calm := SaveGame.reduce_flashing()
	if q.snapped:
		for f: Dictionary in q.foes:
			if not CardQuantize._alive(f):
				continue
			var p: Dictionary = f["plan"]
			var at := Vector2i(f["tile"])
			match String(p.get("k", "")):
				"step":
					if String(f["pat"]) == CardQuantize.CHASE:
						_mark(Vector2i(p["at"]), red[2])
				"aim":
					var l := q.lane(f, Vector2i(p["d"]), 4)
					if not l.is_empty():
						var o := _tile_px(at) + Vector2(8, 8) + Vector2(Vector2i(p["d"])) * 9.0
						_dots(o, _tile_px(l[l.size() - 1]) + Vector2(8, 8), red[2], 3.0)
				"fire":
					var c := at + Vector2i(p["d"])
					if q.walkable(c):
						_mark(c, red[3])
				"tell":
					for c: Vector2i in p["lane"]:
						_px(c.x * 16 + 7, c.y * 16 + 7, 2, 2, red[2])
				"charge":
					for c: Vector2i in p["lane"]:
						_mark(c, red[3])
			if int(f["dizzy"]) > 0:
				var head := _tile_px(at) + Vector2(8, -6)
				for i in 3:
					var a := (0.0 if calm else ms / 1000.0 * 6.0) + i * 2.1
					_px(head.x + cos(a) * 7.0, head.y + sin(a) * 2.0, 2, 2, KitArt.c("gold", 4))
		var bullet := _bullet()
		for b: Dictionary in q.shots:
			var nx := Vector2i(b["at"]) + Vector2i(b["d"])
			if q.walkable(nx):
				_mark(nx, red[1], 3)
			var u := clampf(float(ms - int(b["ms"])) / CardQuantize.GLIDE_MS, 0.0, 1.0)
			var at2 := _tile_px(Vector2i(b["prev"])).lerp(_tile_px(Vector2i(b["at"])), u) + Vector2(8, 8)
			draw_texture(bullet, (at2 - Vector2(3, 3)).round())
	# Your beat's shots: a gold tracer a moment.
	var keep: Array = []
	for e: Dictionary in q.fx:
		if ms - int(e["at"]) < CardQuantize.FX_MS:
			_dots(Vector2(e["from"]) / CardGame.WORLD_PX, Vector2(e["to"]) / CardGame.WORLD_PX, KitArt.c("gold", 4), 3.0, 2.0)
			keep.append(e)
	q.fx = keep
	var signs: Array = []
	for s: Dictionary in q.signs:
		var age := ms - int(s["ms"])
		if age >= int(s.get("life", CardQuantize.SIGN_MS)):   # M138.1: a MISS lives a beat
			continue
		signs.append(s)
		var at3: Vector2 = Vector2(s["at"]) / CardGame.WORLD_PX - Vector2(0, minf(8.0, age * 0.03))
		_text_c(String(s["s"]), at3.x, at3.y, KitArt.c(String(s["ramp"]), int(s["i"])))
	q.signs = signs


## An enemy's grid shot (the mockup's: a red ball, a white core, ink rim).
static func _bullet() -> Texture2D:
	return KitArt.tex_of("quant_bullet", func() -> KitBuf:
		var b := KitBuf.new(5, 5)
		var rows := [".ccc.", "ccdcc", "cdwdc", "ccdcc", ".ccc."]
		var map := {"c": KitArt.c("red", 2), "d": KitArt.c("red", 3), "w": Color.WHITE}
		for y in 5:
			for x in 5:
				var ch := String(rows[y])[x]
				if map.has(ch):
					b.put(x, y, map[ch])
		return b.outlined(KitArt.ink()))


# --- the frame -------------------------------------------------------------------------------------

func _draw_ui() -> void:
	var game := q.game
	var room := Rect2(Vector2(game.room_at), Vector2(StageRoom.art_size()))
	var ink := KitArt.ink()
	if q.boss_real_time():
		var lab := "BOSS: REAL TIME"
		var bw := KitArt.text_width(lab) + 14
		var br := Rect2(roundf(room.get_center().x - bw / 2.0), room.position.y + 40.0, bw, 14)
		_plate(br, KitArt.ramp("grey"))
		_text_c(lab, br.get_center().x, br.position.y + 4, ink)
		return
	if not q.snapped:
		return
	var m := q.mult()
	# The combo plate, top middle.
	var label := "x%d  COMBO %d" % [m, q.combo]
	var lw := KitArt.text_width(label) + 14
	var pr := Rect2(roundf(room.get_center().x - lw / 2.0), room.position.y + PLATE_Y, lw, 14)
	_plate(pr, KitArt.ramp("gold" if m == 3 else ("violet" if m == 2 else "grey")))
	_text_c(label, pr.get_center().x, pr.position.y + 4, ink)
	_beat_bar(room)


## The beat bar: a plate on the floor's bottom edge (the top when you stand in its band).
func _beat_bar(room: Rect2) -> void:
	var game := q.game
	var ink := KitArt.ink()
	var ms := Time.get_ticks_msec()
	var left := "KEYS: STEP + SHOOT  DASH: HOP"   # Polish (owner 2026-12-15): the dash key hops; only a beat you act on fires
	var par := q.par_beats()
	var par_txt := "PAR %d BEATS" % par if par >= 0 else ""
	# Polish (owner 2026-12-15): E works in the snap (takes, opens, uses: free, not a beat action); its cap
	# on the second line, after the par.
	var use_txt := "%s: USE" % KitCard.use_key
	var use_x := float(KitArt.text_width(par_txt + "  ")) if par >= 0 else 0.0
	var left_w := float(maxi(KitArt.text_width(left), roundi(use_x) + KitArt.text_width(use_txt)))
	# M138.1 (review of M138: the keys line sat on the room's left wall): the side texts stand on the
	# floor (clear of the room's bottom-left corner sign), each on a dark plate of its own like the bar's.
	var lx := roundf(room.position.x + StageRoom.floor_rect().position.x / CardGame.WORLD_PX + 18.0)
	var cx := roundf(room.get_center().x)
	var w := clampf(2.0 * (cx - (lx + left_w + 10.0)), 96.0, 232.0)
	w = roundf(w / 2.0) * 2.0
	var y := room.end.y - 16.0 - BAR_H
	if is_instance_valid(game.player):
		var py: float = room.position.y + game.player.global_position.y / CardGame.WORLD_PX
		if py > y - 20.0:
			y = room.position.y + PLATE_Y + 18.0
	_plate(Rect2(cx - w / 2.0, y, w, BAR_H), KitArt.ramp("ink"))
	_px(cx - w / 2.0 + 3, y + 3, w - 6, BAR_H - 6, ink)
	var p := CardQuantize.period()
	var wpx := maxf(2.0, roundf(CardQuantize.window() / p * BAR_SP))
	var win := q.in_window()
	var gd := KitArt.ramp("gold")
	for s: float in [-1.0, 1.0]:
		var bx := cx - 8.0 - wpx if s < 0.0 else cx + 8.0
		_px(bx, y + 5, wpx, BAR_H - 10, gd[3] if win else gd[1])
	var t := q.now() / p
	var frac := t - floorf(t)
	var vi := KitArt.ramp("violet")
	for k in 4:
		var d := (k + 1 - frac) * BAR_SP
		for s: float in [-1.0, 1.0]:
			var mx := roundf(cx + s * d)
			if absf(mx - cx) > w / 2.0 - 6.0:
				continue
			_px(mx - 2, y + 4, 4, BAR_H - 8, ink)
			_px(mx - 1, y + 5, 2, BAR_H - 10, vi[4] if k == 0 else vi[2])
	var miss := ms - q.miss_ms < 250
	_px(cx - 9, y - 1, 18, BAR_H + 2, ink)
	_px(cx - 8, y, 16, BAR_H, KitArt.c("red", 2) if miss else (gd[3] if win else vi[1]))
	var icon := KitArt.tex_of("quant_clock_icon", func() -> KitBuf: return KitCard.icon("clock", CardModules.tag_of("clock")))
	var isz := icon.get_size()
	draw_texture(icon, Vector2(cx - roundf(isz.x / 2.0), y + roundf((BAR_H - isz.y) / 2.0)))
	var bpm := "%d BPM" % roundi(60.0 / p)
	var win_txt := "WIN %d MS" % roundi(CardQuantize.window() * 1000.0)
	var rx := cx + w / 2.0 + 8.0
	var rw := float(maxi(KitArt.text_width(bpm), KitArt.text_width(win_txt)))
	_plate(Rect2(rx - 4.0, y, rw + 8.0, BAR_H), KitArt.ramp("ink"))
	_text(bpm, Vector2(rx, y + 3), KitArt.c("grey", 3))
	_text(win_txt, Vector2(rx, y + 12), KitArt.c("grey", 2))
	_plate(Rect2(lx - 4.0, y, left_w + 8.0, BAR_H), KitArt.ramp("ink"))
	_text(left, Vector2(lx, y + 3), KitArt.c("grey", 3))
	if par >= 0:
		_text(par_txt, Vector2(lx, y + 12), KitArt.c("red", 3) if par <= 5 else KitArt.c("violet", 4))
	_text(use_txt, Vector2(lx + use_x, y + 12), KitArt.c("grey", 2))   # Polish (owner 2026-12-15)
