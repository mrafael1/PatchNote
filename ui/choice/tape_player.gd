class_name TapePlayer
extends Control
## M61 (PLAN v10 0.10.3, "Choice cards and tapes"): plays a Tape as drawings inside its rect (the
## tape's 16:9 view letterboxed, clipped), looping, in real time (it runs while the sim is paused
## under an expanded card). It draws with a look's own drawing code: `flat` is today's tier 0
## (the arena's BG, grid and wall rects, each body the rect its RectVisual draws, white on a hit
## flash, a pickup's diamond), `pixel` is the Pixel art (ArtSkin: the floor and wall tiles with the
## wall rim, every sprite at the RectVisual's scale, its white silhouette on a flash). `look` &""
## follows the game: Pixel while Skins.current is on, else flat. Presentation only: it reads no
## RNG, never touches the sim, and a tape never changes while it plays.
##
## M62b (the HUD cards, PLAN v10 0.10.2 A4): hud names a HUD style (HudStyle.STYLES) to draw over
## the tape, in Pixel's kit (HudKit), from the tape's recorded vitals: ON THE PLAYER rides the
## recorded player at the tape's zoom, CORNER PLATE puts the count, the hearts and the dash on the
## view's corners, PANEL draws a strip of deck under the view with the vitals panel in it (the view
## clean). Every card of the row plays the same tape; only the style over it differs.

const FLAT := &"flat"
const PIXEL := &"pixel"
const MINIMAL := &"minimal"   ## M66
const SPLAT := &"splat"   ## M67
const PICKUPS: Array[StringName] = [&"gem", &"weapon", &"ammo", &"heal", &"battery"]

var tape: Tape:
	set(value):
		tape = value
		t = 0.0
		_born.clear()
		queue_redraw()
var look: StringName = &""
## M62b: the HUD style drawn over the tape (&"": none).
var hud: StringName = &"":
	set(value):
		hud = value
		queue_redraw()
## Closer than the game's camera (the tape's view / zoom around the recorded camera): a card is
## smaller than the game view, so the bodies stay readable.
var zoom := 1.5
var playing := true
var t := 0.0              ## seconds into the tape (real time)
var drawn_frames := 0     ## frames drawn so far (tests: it plays)
var last_frame := -1
var _born := {}           ## M67: entity k -> the tape time it first showed (Splat's 0.9 s gather)


func _init() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


## The look this player draws now: its own, or the game's.
func drawn_look() -> StringName:
	var want := look
	if want == &"":
		want = MINIMAL if Skins.current is MinimalSkin else (SPLAT if Skins.current is SplatSkin else (PIXEL if Skins.current != null else FLAT))
	if (want == PIXEL or want == MINIMAL or want == SPLAT) and Skins.disabled:
		return FLAT   # `--skins=off`: no look in this process
	return want


func _process(delta: float) -> void:
	if not playing or tape == null or not is_visible_in_tree():
		return
	t += delta
	if tape.frame_at(t) != last_frame or drawn_look() == SPLAT:   # M67: Splat's film and gathers move
		queue_redraw()


## The skin a pixel tape draws with (baked on first use), null for flat. M66: or Minimal's.
func _skin() -> ArtSkin:
	return Skins.look(drawn_look())


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Palette.CURTAIN)
	if tape == null or tape.frame_count() == 0 or size.x < 2.0 or size.y < 2.0:
		return
	var f := tape.frame_at(t)
	if f < last_frame:
		_born.clear()   # M67: the tape looped: its bodies gather again
	last_frame = f
	drawn_frames += 1
	var view := tape.view / maxf(zoom, 0.1)
	var k := minf(size.x / view.x, size.y / view.y)
	var origin := ((size - view * k) * 0.5).round()
	var ents := tape.entities(f)
	var cam := follow(tape.cams[f], ents, view)
	var shift := origin + (view * 0.5 - cam) * k
	var skin := _skin()
	draw_set_transform(shift, 0.0, Vector2(k, k))
	if skin != null and skin.has(&"floor_a") and skin.has(&"wall"):
		_floor_pixel(skin)
	else:
		_floor_flat()
	ents.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return _layer(a.kind) < _layer(b.kind))
	for e in ents:
		var at: Vector2 = shift + (e.pos as Vector2) * k
		if skin != null and skin.has(e.kind):
			_body_pixel(skin, e, at, k)
		else:
			_body_flat(e, at, k)
	draw_set_transform(Vector2.ZERO)
	if hud != &"":
		_draw_hud(f, ents, shift, k, Rect2(origin, view * k))
	if tape.genre != &"":
		_draw_genre(f, ents, shift, k, Rect2(origin, view * k))


## M63a: the centre the card draws around: the recorded camera, moved just enough to keep the
## recorded player inside the middle of the closer view (x 18-82 %, y 25-70 %: clear of the moment
## row on top and the gauges at the bottom). The game's camera shows the whole 1280x720; a card at
## `zoom` shows less, and a bot pinned to an arena corner left the card's view (the S11 tapes).
static func follow(cam: Vector2, ents: Array[Dictionary], view: Vector2) -> Vector2:
	for e in ents:
		if e.kind == &"player":
			var p: Vector2 = e.pos
			var lo := p - view * Vector2(0.32, 0.20)   # the player at 82 % across, 70 % down
			var hi := p + view * Vector2(0.32, 0.25)   # at 18 % across, 25 % down
			return Vector2(clampf(cam.x, lo.x, hi.x), clampf(cam.y, lo.y, hi.y))
	return cam


## M62b: one art px over the tape's view (the game view is 384 art px across), at least 1 px.
func hud_art(view_rect: Rect2) -> float:
	return maxf(1.0, floorf(view_rect.size.x / 384.0 * 2.0) / 2.0)


## M62b: the overlay's measures on this card: {art: one art px, panel: PANEL's deck strip (else
## empty)} (tests read it).
func hud_parts(view_rect: Rect2) -> Dictionary:
	var a := hud_art(view_rect)
	var out := {"art": a, "panel": Rect2()}
	if hud == HudStyle.PANEL:
		var h := roundf(36.0 * a)
		out.panel = Rect2(view_rect.position.x, view_rect.end.y - h, view_rect.size.x, h)
	return out


## M62b: the style's vitals over frame f (the tape's recorded hp, dash and count).
func _draw_hud(f: int, ents: Array[Dictionary], shift: Vector2, k: float, view_rect: Rect2) -> void:
	var v := tape.vitals_at(f)
	if v.is_empty():
		return
	var a := hud_art(view_rect)
	var hp: Dictionary = v.hp
	var dash: Dictionary = v.dash
	var count: Dictionary = v.count
	var pad := 6.0 * a
	match hud:
		HudStyle.PLAYER:
			var me: Dictionary = {}
			for e in ents:
				if e.kind == &"player":
					me = e
			if not me.is_empty():
				var cell := (720.0 / 216.0) * k   # one game art px, at the tape's zoom
				var at: Vector2 = shift + (me.pos as Vector2) * k
				if bool(dash.on):
					HudKit.draw_ring(self, at - Vector2(0.5, 0.5) * cell, HudKit.RING_R, float(dash.frac), bool(dash.ready), cell)
				var n := mini(int(hp.max), HudKit.MAX_HEARTS)
				HudKit.draw_hearts(self, at + Vector2(-((n * HudKit.HEART_STEP - 1) / 2) - 0.5, -20.5) * cell,
						int(hp.hp), int(hp.max), cell)
			_hud_count(view_rect.position + Vector2(pad, pad), count, a)
		HudStyle.PLATE:
			_hud_count(view_rect.position + Vector2(pad, pad), count, a)
			var hw := HudKit.hearts_w(int(hp.max)) + 8
			var ht := Vector2(view_rect.end.x - pad - hw * a, view_rect.position.y + pad)
			HudKit.draw_plate(self, ht, hw, a)
			HudKit.draw_hearts(self, ht + Vector2(4, 6) * a, int(hp.hp), int(hp.max), a)
			if bool(dash.on):
				var dw := 4 + 13 + 4
				var dt := Vector2(view_rect.end.x - pad - dw * a, view_rect.end.y - pad - HudKit.PLATE_H * a)
				HudKit.draw_plate(self, dt, dw, a)
				HudKit.draw_ring(self, dt + Vector2(10, 9) * a, 5, float(dash.frac), bool(dash.ready), a)
		HudStyle.PANEL:
			var band: Rect2 = hud_parts(view_rect).panel
			draw_rect(band, CabinetArt.c(&"deck"))
			draw_rect(Rect2(band.position, Vector2(band.size.x, a)), CabinetArt.c(&"hi"))
			var box := Rect2(band.position + Vector2(pad, 3.0 * a), Vector2(110.0 * a, band.size.y - 6.0 * a))
			CabinetArt.draw9_rect(self, &"kill_plate", box, a)
			var o := box.position + Vector2(4, 0) * a
			var mid := o.y + (box.size.y - 7.0 * a) * 0.5
			HudKit.draw_hearts(self, Vector2(o.x, mid), int(hp.hp), int(hp.max), a)
			var x := o.x + (HudKit.hearts_w(int(hp.max)) + 6) * a
			if bool(dash.on):
				HudKit.draw_ring(self, Vector2(x + 5.0 * a, mid + 3.0 * a), 4, float(dash.frac), bool(dash.ready), a)
				x += 15.0 * a
			if bool(count.on):
				HudKit.draw_count_icon(self, Vector2(x, mid - 0.5 * a), false, a)
				CabinetArt.draw_digits(self, str(int(count.n)), Vector2(x + 10.0 * a, mid + a), a, HudKit.count_color(int(count.n) <= 0, false))


## M62b: the count's plate (the skull and the bugs left) with its top-left at `at`.
func _hud_count(at: Vector2, count: Dictionary, a: float) -> void:
	if not bool(count.on):
		return
	var text := str(int(count.n))
	var w := 1 + 8 + 3 + text.length() * 4 + 4
	HudKit.draw_plate(self, at, w, a)
	HudKit.draw_count_icon(self, at + Vector2(1, 5) * a, false, a)
	CabinetArt.draw_digits(self, text, at + Vector2(12, 8) * a, a, HudKit.count_color(int(count.n) <= 0, false))


## M63a (the genre cards, G1): how long a moment shows after its frame (tape seconds).
const MOMENT_S := 1.6
## M63a: a level-up's, a fuse's and an evolve's flash, its first frames (none under reduce flashing).
const FLASH_FRAMES := 3
const PICKUP_WORDS := {"weapon": "+GUN", "ammo": "+AMMO", "heal": "+HEAL", "battery": "+BATTERY", "crate": "+CRATE"}


## M63a: the genre's own UI over frame f (the tape's gauge and its moments), drawn the same in every
## look apart from the card frames (the Pixel kit's plate in Pixel, flat panels otherwise).
## Arcade: the pack gauge, a pack's cards as they open, FUSE. Auto: the XP bar and the level, a
## level-up's choices, EVOLVE. Survival: the revolver's cylinder and its reload (or a found gun's ammo
## running dry), RELOAD and the pickups over the square.
func _draw_genre(f: int, ents: Array[Dictionary], shift: Vector2, k: float, view_rect: Rect2) -> void:
	var a := hud_art(view_rect)
	var font := get_theme_default_font()
	var px := int(roundf(8.0 * a))
	var pad := 6.0 * a
	var me := Vector2(-1, -1)
	for e in ents:
		if e.kind == &"player":
			me = shift + (e.pos as Vector2) * k
	var m := tape.meter_at(f)
	if m.size() == Tape.METER_STRIDE:
		match tape.genre:
			&"arsenal":
				_gauge_pack(view_rect, m, a, font, px, pad)
			&"auto":
				_gauge_xp(view_rect, m, a, font, px, pad)
			&"survival":
				_gauge_ammo(view_rect, m, a, font, px, pad)
	var span := maxi(1, roundi(MOMENT_S * tape.rate))
	var row_y := view_rect.position.y + pad + 14.0 * a
	for mo in tape.moments_at(f, span):
		var kind: StringName = mo.kind
		var age: int = mo.age
		match kind:
			&"pack", &"level":
				_moment_row(view_rect, row_y, "PACK" if kind == &"pack" else "LEVEL UP", String(mo.text).split("|", false), a, font, px)
			&"fuse", &"evolve":
				var word := ("FUSE: %s" if kind == &"fuse" else "EVOLVE: %s") % String(mo.text)
				var col := Palette.CARD_EPIC if kind == &"fuse" else Palette.CARD_EVOLVE
				_banner(Vector2(view_rect.get_center().x, view_rect.position.y + view_rect.size.y * 0.8), word, col, a, font, px * 2)   # below the kept player (follow)
			&"reload":
				if me.x >= 0.0:
					_word(me + Vector2(0, -26.0 * a), "RELOAD", Palette.ACCENT, font, px)
			&"pickup":
				if me.x >= 0.0:
					_word(me + Vector2(0, -38.0 * a), String(PICKUP_WORDS.get(String(mo.text), "+" + String(mo.text).to_upper())),
							Palette.GEM, font, px)
		if kind in [&"level", &"fuse", &"evolve"] and age < FLASH_FRAMES and not SaveGame.reduce_flashing():
			draw_rect(view_rect, Color(1, 1, 1, 0.16 * (1.0 - float(age) / FLASH_FRAMES)))


## Arcade's gauge, bottom left: PACK, the kills toward the next one in segments, the packs stacked.
func _gauge_pack(view_rect: Rect2, m: PackedFloat32Array, a: float, font: Font, px: int, pad: float) -> void:
	var every := maxi(1, int(m[1]))
	var seg := Vector2(7.0, 5.0) * a
	var box := Rect2(view_rect.position + Vector2(pad, view_rect.size.y - pad - 16.0 * a),
			Vector2(34.0 * a + every * (seg.x + a) + 22.0 * a, 16.0 * a))
	_panel(box, Palette.ACCENT, a)
	draw_string(font, box.position + Vector2(4.0 * a, 11.5 * a), "PACK", HORIZONTAL_ALIGNMENT_LEFT, -1, px, Palette.UI_TEXT)
	for i in every:
		var r := Rect2(box.position + Vector2(32.0 * a + i * (seg.x + a), 5.5 * a), seg)
		draw_rect(r, Palette.GAUGE if i < int(m[0]) else Palette.PIP_BACK)
	if int(m[2]) > 0:
		draw_string(font, Vector2(box.end.x - 18.0 * a, box.position.y + 11.5 * a), "x%d" % int(m[2]),
				HORIZONTAL_ALIGNMENT_LEFT, -1, px, Palette.ACCENT)


## Auto's gauge: the XP bar across the top of the view, the level at its left.
func _gauge_xp(view_rect: Rect2, m: PackedFloat32Array, a: float, font: Font, px: int, pad: float) -> void:
	var bar := Rect2(view_rect.position + Vector2(pad + 30.0 * a, pad), Vector2(view_rect.size.x - pad * 2.0 - 30.0 * a, 5.0 * a))
	draw_string(font, view_rect.position + Vector2(pad, pad + 6.0 * a), "LV %d" % int(m[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, px, Palette.UI_TEXT)
	draw_rect(bar.grow(a), Palette.OUTLINE)
	draw_rect(bar, Palette.PIP_BACK)
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * clampf(m[1], 0.0, 1.0), bar.size.y)), Palette.GEM)


## Survival's gauge, bottom left: the revolver's cylinder (rounds left, the reload filling under
## it), or a found gun's ammo bar running dry.
func _gauge_ammo(view_rect: Rect2, m: PackedFloat32Array, a: float, font: Font, px: int, pad: float) -> void:
	var box := Rect2(view_rect.position + Vector2(pad, view_rect.size.y - pad - 18.0 * a), Vector2(76.0 * a, 18.0 * a))
	_panel(box, Palette.ACCENT, a)
	if m[1] < 0.0:   # a found gun: left of total
		var bar := Rect2(box.position + Vector2(4.0 * a, 7.0 * a), Vector2(box.size.x - 8.0 * a, 4.0 * a))
		draw_rect(bar, Palette.PIP_BACK)
		draw_rect(Rect2(bar.position, Vector2(bar.size.x * clampf(m[0] / maxf(1.0, -m[1]), 0.0, 1.0), bar.size.y)), Palette.PICKUP)
		return
	var n := clampi(int(m[1]), 0, 8)
	for i in n:
		var c := box.position + Vector2(8.0 * a + i * 10.0 * a, 7.0 * a)
		draw_circle(c, 3.5 * a, Palette.OUTLINE)
		draw_circle(c, 2.5 * a, Palette.ACCENT if i < int(m[0]) else Palette.PIP_BACK)
	if m[2] >= 0.0:
		var bar := Rect2(box.position + Vector2(4.0 * a, 13.0 * a), Vector2((box.size.x - 8.0 * a) * clampf(m[2], 0.0, 1.0), 2.0 * a))
		draw_rect(bar, Palette.ACCENT)
	draw_string(font, box.position + Vector2(box.size.x + 4.0 * a, 12.0 * a), "REVOLVER", HORIZONTAL_ALIGNMENT_LEFT, -1, px, Palette.UI_TEXT)


## A pack's or a level-up's cards in a row near the top of the view, under its word.
func _moment_row(view_rect: Rect2, y: float, word: String, names: PackedStringArray, a: float, font: Font, px: int) -> void:
	var n := mini(names.size(), 4)
	if n <= 0:
		return
	var card := Vector2(70.0, 26.0) * a
	var gap := 6.0 * a
	var w := n * card.x + (n - 1) * gap
	var x0 := view_rect.get_center().x - w * 0.5
	_word(Vector2(view_rect.get_center().x, y), word, Palette.ACCENT, font, px)
	for i in n:
		var r := Rect2(Vector2(x0 + i * (card.x + gap), y + 6.0 * a), card)
		var name := names[i]
		var special := name == "FUSE" or name == "EVOLVE"
		var col := (Palette.CARD_EPIC if name == "FUSE" else Palette.CARD_EVOLVE) if special else Palette.CARD_LIT
		_panel(r, col, a)
		var lines := name.split(" ", false, 1)
		draw_string(font, r.position + Vector2(4.0 * a, 10.5 * a), lines[0] if not lines.is_empty() else name,
				HORIZONTAL_ALIGNMENT_LEFT, card.x - 8.0 * a, px, col if special else Palette.UI_TEXT)
		if lines.size() > 1:
			draw_string(font, r.position + Vector2(4.0 * a, 21.0 * a), lines[1], HORIZONTAL_ALIGNMENT_LEFT,
					card.x - 8.0 * a, maxi(6, px - 2), Palette.UI_SOFT)


## A word centred on `at`, with an outline.
func _word(at: Vector2, text: String, col: Color, font: Font, px: int) -> void:
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var p := at - Vector2(w * 0.5, 0)
	draw_string_outline(font, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, maxi(2, px / 4), Palette.OUTLINE)
	draw_string(font, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, col)


## A banner across the view: the word on a band (the fuse, the evolve).
func _banner(at: Vector2, text: String, col: Color, a: float, font: Font, px: int) -> void:
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var band := Rect2(at - Vector2(w * 0.5 + 10.0 * a, px * 0.9), Vector2(w + 20.0 * a, px * 1.25))
	_panel(band, col, a)
	_word(at, text, col, font, px)


## A card or plate frame: the Pixel kit's plate in Pixel, a flat panel otherwise, its edge `edge`.
func _panel(r: Rect2, edge: Color, a: float) -> void:
	if drawn_look() == MINIMAL:   # M66: a hairline paper card with an accent rule
		MinimalArt.panel(self, r, 6.0, Color(MinimalArt.CARD, a))
		draw_rect(Rect2(r.position + Vector2(4, 0), Vector2(r.size.x - 8, maxf(1.0, r.size.y * 0.06))), Color(edge, 0.7 * a))
		return
	if drawn_look() == SPLAT:   # M67: dark glass with a foil hairline and an accent rule
		SplatArt.panel(self, r, 6.0, Color(SplatArt.GLASS, a))
		draw_rect(Rect2(r.position + Vector2(4, 0), Vector2(r.size.x - 8, maxf(1.0, r.size.y * 0.06))), Color(edge, 0.7 * a))
		return
	if drawn_look() == PIXEL:
		CabinetArt.draw9_rect(self, &"kill_plate", r, a)
		draw_rect(Rect2(r.position, Vector2(r.size.x, maxf(1.0, r.size.y * 0.08))), Color(edge, 0.7))
		return
	draw_rect(r, Color(Palette.UI_PANEL, 0.92))
	draw_rect(r, edge, false, 1.0)


## Draw order: pickups, enemies, shots, the player on top.
static func _layer(kind: StringName) -> int:
	if kind == &"player":
		return 3
	if String(kind).begins_with("shot_"):
		return 2
	if kind in PICKUPS or kind == &"crate":
		return 0
	return 1


## Today's arena (Arena._draw_tier_0 with no gravity): BG, the grid, the blocks.
func _floor_flat() -> void:
	var b := tape.bounds
	draw_rect(b, Palette.BG)
	var tile := maxf(tape.tile, 8.0)
	var x := b.position.x + tile
	while x < b.end.x:
		draw_line(Vector2(x, b.position.y), Vector2(x, b.end.y), Palette.GRID)
		x += tile
	var y := b.position.y + tile
	while y < b.end.y:
		draw_line(Vector2(b.position.x, y), Vector2(b.end.x, y), Palette.GRID)
		y += tile
	for r in tape.blocks:
		draw_rect(r, Palette.WALL)


## The Pixel arena (Arena._draw_skin with no gravity): floor_a, floor_b by the cell hash, the wall
## tiles and the wall rim.
func _floor_pixel(skin: ArtSkin) -> void:
	var b := tape.bounds
	var tile := maxf(tape.tile, 8.0)
	skin.draw_tile(self, &"floor_a", b)
	if skin.has(&"floor_b"):
		var cols := ceili(b.size.x / tile)
		var rows := ceili(b.size.y / tile)
		for r in rows:
			for c in cols:
				if Skins.cell_hash(c, r) == 0:
					skin.draw_tile(self, &"floor_b", Rect2(b.position + Vector2(c, r) * tile, Vector2(tile, tile)))
	for r in tape.blocks:
		skin.draw_tile(self, &"wall", r)
	var rim := skin.wall_rim()
	if rim.is_empty():
		return
	var cells := {}
	for r in tape.blocks:
		for cy in range(floori((r.position.y - b.position.y) / tile), ceili((r.end.y - b.position.y) / tile)):
			for cx in range(floori((r.position.x - b.position.x) / tile), ceili((r.end.x - b.position.x) / tile)):
				cells[Vector2i(cx, cy)] = true
	var outline: Color = rim["outline"]
	var lit: Color = rim["lit"]
	for c: Vector2i in cells:
		var p := b.position + Vector2(c) * tile
		if not cells.has(c + Vector2i.UP):
			draw_rect(Rect2(p, Vector2(tile, 2)), outline)
			draw_rect(Rect2(p + Vector2(0, 2), Vector2(tile, 2)), lit)
		if not cells.has(c + Vector2i.DOWN):
			draw_rect(Rect2(p + Vector2(0, tile - 2), Vector2(tile, 2)), outline)
		if not cells.has(c + Vector2i.LEFT):
			draw_rect(Rect2(p, Vector2(2, tile)), outline)
		if not cells.has(c + Vector2i.RIGHT):
			draw_rect(Rect2(p + Vector2(tile - 2, 0), Vector2(2, tile)), outline)


## A body as RectVisual's tier 0 draws it (white on a flash), a pickup as its diamond, a crate
## as its box.
func _body_flat(e: Dictionary, at: Vector2, k: float) -> void:
	var i: int = e.k
	var sz: Vector2 = tape.sizes[i] if i < tape.sizes.size() else Vector2(20, 20)
	var col: Color = tape.colors[i] if i < tape.colors.size() else Color.WHITE
	var kind: StringName = e.kind
	if kind in PICKUPS:
		draw_set_transform(at, 0.0, Vector2(k, k))
		var w := sz.x * 0.5
		var h := sz.y * 0.5
		draw_colored_polygon(PackedVector2Array([Vector2(0, -h), Vector2(w, 0), Vector2(0, h), Vector2(-w, 0)]), col)
		return
	draw_set_transform(at, 0.0 if kind == &"crate" else float(e.rot), Vector2(k, k))
	draw_rect(Rect2(-sz * 0.5, sz), Color.WHITE if bool(e.flash) else col)
	if kind == &"crate":
		draw_rect(Rect2(-sz * 0.5, sz), Palette.OUTLINE, false, 2.0)


## A sprite as RectVisual._draw_skin draws it: upright for a body, turned for a shot (its tail
## behind it), at the rect's scale; a pickup at BODY_SCALE (Pickup._draw); the flash's silhouette.
func _body_pixel(skin: ArtSkin, e: Dictionary, at: Vector2, k: float) -> void:
	var kind: StringName = e.kind
	var i: int = e.k
	var sz: Vector2 = tape.sizes[i] if i < tape.sizes.size() else Vector2(20, 20)
	var now := t
	var frame := skin.idle_frame(kind, now)
	if kind in PICKUPS or kind == &"crate":
		draw_set_transform(at, 0.0, Vector2(k, k))
		skin.draw(self, kind, Vector2.ZERO, float(ArtSkin.BODY_SCALE), frame)
		return
	var s := skin.scale_for(kind, sz.x)
	var upright := Skins.upright(kind)
	draw_set_transform(at, 0.0 if upright else float(e.rot), Vector2(k, k))
	var off := Vector2(-skin.tail_of(kind) * s * 0.5, 0.0)
	if skin is MinimalSkin:   # M66: vectors face the recorded heading (there is no node to read)
		(skin as MinimalSkin).heading = float(e.rot) if upright else 0.0
	if skin is SplatSkin:   # M67: a body's age from its first frame on the tape (there is no node)
		if not _born.has(i):
			_born[i] = now
		(skin as SplatSkin).age = now - float(_born[i])
	skin.draw(self, kind, off, s, frame)
	if bool(e.flash):
		skin.draw_silhouette(self, kind, off, s, frame, Color(1, 1, 1, 0.9))
	if skin is MinimalSkin:
		(skin as MinimalSkin).heading = NAN
	if skin is SplatSkin:
		(skin as SplatSkin).age = NAN
