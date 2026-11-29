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

const FLAT := &"flat"
const PIXEL := &"pixel"
const PICKUPS: Array[StringName] = [&"gem", &"weapon", &"ammo", &"heal", &"battery"]

var tape: Tape:
	set(value):
		tape = value
		t = 0.0
		queue_redraw()
var look: StringName = &""
## Closer than the game's camera (the tape's view / zoom around the recorded camera): a card is
## smaller than the game view, so the bodies stay readable.
var zoom := 1.5
var playing := true
var t := 0.0              ## seconds into the tape (real time)
var drawn_frames := 0     ## frames drawn so far (tests: it plays)
var last_frame := -1


func _init() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


## The look this player draws now: its own, or the game's.
func drawn_look() -> StringName:
	var want := look
	if want == &"":
		want = PIXEL if Skins.current != null else FLAT
	if want == PIXEL and Skins.disabled:
		return FLAT   # `--skins=off`: no look in this process
	return want


func _process(delta: float) -> void:
	if not playing or tape == null or not is_visible_in_tree():
		return
	t += delta
	if tape.frame_at(t) != last_frame:
		queue_redraw()


## The skin a pixel tape draws with (baked on first use), null for flat.
func _skin() -> ArtSkin:
	return Skins.pixel() if drawn_look() == PIXEL else null


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Palette.CURTAIN)
	if tape == null or tape.frame_count() == 0 or size.x < 2.0 or size.y < 2.0:
		return
	var f := tape.frame_at(t)
	last_frame = f
	drawn_frames += 1
	var view := tape.view / maxf(zoom, 0.1)
	var k := minf(size.x / view.x, size.y / view.y)
	var origin := ((size - view * k) * 0.5).round()
	var cam := tape.cams[f]
	var shift := origin + (view * 0.5 - cam) * k
	var skin := _skin()
	draw_set_transform(shift, 0.0, Vector2(k, k))
	if skin != null and skin.has(&"floor_a") and skin.has(&"wall"):
		_floor_pixel(skin)
	else:
		_floor_flat()
	var ents := tape.entities(f)
	ents.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return _layer(a.kind) < _layer(b.kind))
	for e in ents:
		var at: Vector2 = shift + (e.pos as Vector2) * k
		if skin != null and skin.has(e.kind):
			_body_pixel(skin, e, at, k)
		else:
			_body_flat(e, at, k)
	draw_set_transform(Vector2.ZERO)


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
	skin.draw(self, kind, off, s, frame)
	if bool(e.flash):
		skin.draw_silhouette(self, kind, off, s, frame, Color(1, 1, 1, 0.9))
