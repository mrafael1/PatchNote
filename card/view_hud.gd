class_name ViewHud
extends Node2D
## M71a (PLAN 0.16): what stays in the game view (art px, its origin the view's top-left):
## hearts and the bits counter top-left (over the wall, as the mockup), the minimap top-right (the current room, the visited
## ones, the ones not seen yet). Presentation only: it reads the player's Health, the run's
## bits and the stage.

const HEARTS_AT := Vector2i(9, 9)
const MAP_MARGIN := Vector2i(21, 9)   ## from the view's top-right, clear of the wall corner
const BUFF_STEP := 24                 ## M74f: art px from one buff's icon to the next
const BUFF_BAR := 12                  ## ...its timer bar's length (art px)
const BUFF_DOOR := 24                 ## M77d review: the first buff's x past the view's middle (the north door)

var view_w := 432                     ## the room's width in art px (the game sets it)
var health: Health
var stage: Stage
var current := 0
var bits := 0
## M71c: the key-card slot beside the bits (`key`: held; it blinks gold for a moment after a
## locked door was tried, pops when the card lands in it), the boss's bar at the top of the view
## (`boss_frac` < 0: no bar), the hearts filling one by one at the restore station.
var key := false
## M85: the KEY STAGE: stage keys held and the keys its armory door wants (0: not a key stage; the
## key-card slot shows the count instead, "0/2", "1/2", "2/2").
var keys := 0
var keys_needed := 0
## M74f: the Crates buffs running now, on the hearts row (M77d review: right of the north door, in
## the band over the wall; under the hearts their plate ran over the wall's trim and lamp):
## [[kind, seconds left, 0..1 left]].
var buffs: Array = []
var boss_frac := -1.0
var boss_mark := 0.5
var _want_until := 0
var _key_pop := -100000
var _boss_shown := -1.0
var _boss_hit_at := -100000
var _refill_at := -100000
var _refill_from := 0
var _map_key := ""
var map_ripped := false               ## M81b: ROOT tore the minimap into the arena (not drawn)
var _map: Texture2D
var _tick := -1


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


## M73: a new stage: the minimap is drawn again.
func forget_map() -> void:
	_map_key = ""
	queue_redraw()


func hearts_max() -> int:
	return roundi(health.max_hp()) if health != null else 0


func hearts() -> int:
	return ceili(health.hp() - 0.001) if health != null else 0


## A room's state on the minimap: "current", "visited" or "unseen".
func room_state(i: int) -> String:
	if stage == null or i < 0 or i >= stage.rooms.size():
		return ""
	if i == current:
		return "current"
	return "visited" if stage.rooms[i].visited else "unseen"


## Where the key-card slot sits (art px, its top-left).
## The bits' box (M71c.1: the Gold reel's coins fly there).
func bits_at() -> Vector2i:
	return Vector2i(HEARTS_AT.x + hearts_max() * 11 + 4, HEARTS_AT.y - 1)


func key_at() -> Vector2i:
	return Vector2i(HEARTS_AT.x + hearts_max() * 11 + 4 + 40, HEARTS_AT.y - 1)


## A locked door was tried without the card: the slot asks for it.
func want_key() -> void:
	_want_until = Time.get_ticks_msec() + 1200


func key_wanted() -> bool:
	return not key and Time.get_ticks_msec() < _want_until


## The card landed in the slot (or left it for the boss door): a pop.
func pop_key() -> void:
	_key_pop = Time.get_ticks_msec()


## The restore station: the hearts from `from` on fill one by one.
func refill(from: int) -> void:
	_refill_from = from
	_refill_at = Time.get_ticks_msec()


## Hearts drawn full now (the refill shows them one at a time).
func hearts_drawn() -> int:
	var have := hearts()
	var since := Time.get_ticks_msec() - _refill_at
	if SaveGame.reduce_flashing() or since > 2000:
		return have
	return mini(have, _refill_from + int(since / 110.0))


## M74f: where buff `i`'s icon sits (art px, its top-left). M77d review: on the hearts row (its
## plate as tall as the bits box), right of the north door: clear of the hearts (Level-up can
## add many), the Timer's par clock (x 165) and the minimap; not under the hearts over the trim.
func buff_at(i: int) -> Vector2i:
	return Vector2i(view_w / 2 + BUFF_DOOR + i * BUFF_STEP, HEARTS_AT.y + 1)


func boss_bar_shown() -> bool:
	return boss_frac >= 0.0


func boss_bar_at() -> Vector2i:
	return Vector2i((view_w - KitStage.BAR_W - 22) / 2, 4)


func map_origin() -> Vector2i:
	var grid := stage.grid if stage != null else Stage.GRID   # M79a: stage 2's map is 5 x 3 (M81a: stage 3's 5 x 4)
	var sz := KitProps.minimap_size(grid.x, grid.y)
	return Vector2i(view_w - MAP_MARGIN.x - sz.x, MAP_MARGIN.y)


func _process(_delta: float) -> void:
	var t := int(RunState.real_time() * 8.0)
	var now := Time.get_ticks_msec()
	if boss_frac >= 0.0 and boss_frac < _boss_shown - 0.0005:
		_boss_hit_at = now
	if t != _tick or absf(boss_frac - _boss_shown) > 0.0005 or now - _key_pop < 300 or now - _refill_at < 2200 or now - _boss_hit_at < 120:
		_tick = t
		_boss_shown = boss_frac
		queue_redraw()


func _draw() -> void:
	var full := KitArt.tex("heart")
	var empty := KitArt.tex_of("heart|empty", func() -> KitBuf: return KitProps.heart_empty())
	var have := hearts_drawn()
	var now := Time.get_ticks_msec()
	var calm := SaveGame.reduce_flashing()
	for i in hearts_max():
		var fresh := not calm and i >= _refill_from and i == have - 1 and now - _refill_at < 2000 and (now - _refill_at) % 110 < 70
		draw_texture(full if i < have else empty, Vector2(HEARTS_AT.x + i * 11 - (1 if i < have else 0), HEARTS_AT.y - (1 if i < have else 0) - (2 if fresh else 0)))
	var bx := HEARTS_AT.x + hearts_max() * 11 + 4
	draw_texture(KitArt.tex_of("bits|%d" % bits, func() -> KitBuf: return KitProps.bits_box(bits)), Vector2(bx, HEARTS_AT.y - 1))
	var held := key
	var want := key_wanted() and (calm or _tick % 2 == 0)
	var pop := 0
	if not calm and now - _key_pop < 240:
		pop = -2 if now - _key_pop < 80 else (1 if now - _key_pop < 160 else 0)
	if keys_needed > 0:
		var kh := keys
		var need := keys_needed
		draw_texture(KitArt.tex_of("keycount|%d|%d|%d" % [kh, need, int(want)], func() -> KitBuf: return KitStage.key_count(kh, need, want)), Vector2(key_at()) + Vector2(0, pop))
	else:
		draw_texture(KitArt.tex_of("keyslot|%d|%d" % [int(held), int(want)], func() -> KitBuf: return KitStage.key_slot(held, want)), Vector2(key_at()) + Vector2(0, pop))
	if not calm and now - _key_pop < 300:
		var gf := mini(2, int((now - _key_pop) / 100.0))
		draw_texture(KitArt.tex("fx_glint", gf), Vector2(key_at()) + Vector2(12, -2))
	if not buffs.is_empty():
		# M77b: one dark plate under the buffs, as the bits count has (M77d review: now on the
		# hearts row, in line with the bits box and the key slot).
		var p0 := Vector2(buff_at(0)) - Vector2(2, 2)
		draw_rect(Rect2(p0, Vector2(buffs.size() * BUFF_STEP + 2, 11)), KitArt.ink())
	for i in buffs.size():
		_draw_buff(i, buffs[i] as Array, calm)
	if boss_frac >= 0.0:
		var filled := clampi(ceili(boss_frac * 224.0), 0, 224)
		var mark := roundi(boss_mark * 224.0) if boss_frac > boss_mark else 0
		var flash := not calm and now - _boss_hit_at < 70
		var bar := KitArt.tex_of("bossbar|%d|%d|%d" % [filled, mark, int(flash)], func() -> KitBuf: return KitStage.boss_bar(filled, mark, flash))
		draw_texture(bar, Vector2(boss_bar_at()))
		var sn := stage.stage_no if stage != null else 1
		var name_tex := KitArt.tex_of("bossname|%d" % sn, func() -> KitBuf: return KitStage.boss_name(sn))
		draw_texture(name_tex, Vector2(boss_bar_at()) + Vector2(18 + (KitStage.BAR_W - name_tex.get_width()) / 2, 16))
	if stage == null or map_ripped:
		return
	var grav: Array = []   # M81a: the GRAVITY BUG rooms whose fight is not over
	for i in stage.gravity_rooms():
		if not stage.rooms[i].cleared:
			grav.append(i)
	var map_key := "%d|%s|%d|%d|%s" % [current, str(stage.visited()), int(stage.boss_open), int(key), str(grav)]
	if map_key != _map_key:
		_map_key = map_key
		var cells: Array = []
		var kinds: Array = []
		var seen: Array = []
		for r in stage.rooms:
			cells.append(r.cell)
			kinds.append(r.kind)
			if stage.seen(r.index):
				seen.append(r.index)
		var gate := stage.gate()
		_map = KitProps.minimap(stage.grid.x, stage.grid.y, cells, kinds, stage.links, current, stage.visited(), stage.stage_no, seen,
				[gate[0], stage.boss] if gate.size() == 2 else [], stage.boss_open, key, grav).texture()
	var at := Vector2(map_origin())
	draw_texture(_map, at)
	if _tick % 4 >= 2:   # the current room's ring blinks gold / white
		var p := Vector2(KitProps.minimap_cell(stage.rooms[current].cell)) + at
		draw_rect(Rect2(p - Vector2.ONE, Vector2(KitProps.MAP_CW + 2, KitProps.MAP_CH + 2)), Color.WHITE, false, 1.0)


## M74f: one Crates buff under the hearts: its icon and a bar of its time left (mint; red and
## blinking in its last 3 seconds, steady under reduce_flashing).
func _draw_buff(i: int, b: Array, calm: bool) -> void:
	var kind := String(b[0])
	var left := float(b[1])
	var frac := clampf(float(b[2]), 0.0, 1.0)
	var at := Vector2(buff_at(i))
	draw_texture(KitArt.tex_of("buff|%s" % kind, func() -> KitBuf: return KitMods.buff_buf(kind)), at)
	var low := left <= 3.0
	if low and not calm and _tick % 2 == 1:
		return
	var bar := Rect2(at + Vector2(10, 2), Vector2(BUFF_BAR + 2, 4))
	draw_rect(bar, KitArt.ink())
	draw_rect(Rect2(bar.position + Vector2.ONE, Vector2(BUFF_BAR, 2)), KitArt.c("ink", 1))
	var fill := maxf(1.0, roundf(frac * BUFF_BAR))
	draw_rect(Rect2(bar.position + Vector2.ONE, Vector2(fill, 2)), KitArt.c("red", 4) if low else KitArt.c("mint", 3))
	draw_rect(Rect2(bar.position + Vector2.ONE, Vector2(fill, 1)), KitArt.c("red", 4) if low else KitArt.c("mint", 4))
