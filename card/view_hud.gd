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

var map_shift := 0                     ## a phone: art px the minimap moves left, off the pause button (MobileLayout)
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
var dps := {}                          ## M120.3: the training ground's DPS meter in the minimap's place ({}: the map)
var _dps_key := ""
var _dps_tex: Texture2D
var map_ripped := false               ## M81b: ROOT tore the minimap into the arena (not drawn)
var _map: Texture2D
var _tick := -1
## M92: the minimap goes see-through while something plays behind it. The game says so every
## frame (`map_covered`); the alpha moves toward MAP_DIM or 1 over MAP_FADE real seconds.
const MAP_DIM := 0.35
const MAP_FADE := 0.12
const MAP_PAD := 6.0                  ## art px around the map that count as "behind it" (a sprite's half)
var map_covered := false
var map_alpha := 1.0
var full_clear_at := -1   ## M160: msec FULL STAGE CLEAR fired this stage (-1: not yet)
var _fade_msec := -1
## M92: a heart was just lost: it flashes white and shakes, then lies empty (LOSS_MS in all).
const LOSS_MS := 420
const LOSS_FLASH_MS := 90
var _hearts_seen := -1
var _lost_at := -100000
var _lost_from := 0                   ## the first lost heart's index
var _lost_n := 0
## M92.2 (owner 2026-12-07: "status bar is perfect ... build it into game"): hearts, bits and keys
## are one board now (StatusBar, a child made in _ready). `status_at`: its top-left in this node's
## art px (the game puts it 3 px under the frame's top edge).
var status: StatusBar
## M94: the run's buff bar shows the Crates buffs as timed chips; the wall rail's row is not drawn
## (it would sit under the bar on the smallest frame). False without a buff bar (a bare HUD).
var buffs_in_bar := false
var backup := false                   ## M145: BACKUP SAVE waits this run (the status bar's floppy pip)
var status_at := Vector2i(5, 3)


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	status = StatusBar.new()
	status.name = "Status"
	add_child(status)
	_sync_status()


## M92.2: the status bar shows what this HUD reads (the refill's hearts one by one, the key wanted).
func _sync_status() -> void:
	if status == null:
		return
	status.position = Vector2(status_at)
	status.hearts_max = hearts_max()
	status.hearts = hearts_drawn()
	status.bits = bits
	status.key = key
	status.keys = keys
	status.keys_needed = keys_needed
	status.want = key_wanted() and (SaveGame.reduce_flashing() or _tick % 2 == 0)
	status.backup = backup


func _layout() -> Dictionary:
	return KitReadout.status_layout(hearts_max(), bits, keys_needed)


## M92.2: heart `i`'s top-left on the status bar (this node's art px).
func heart_at(i: int) -> Vector2i:
	return status_at + (_layout()["hearts"] as Vector2i) + Vector2i(i * KitReadout.HEART_STEP, 0)


## M73: a new stage: the minimap is drawn again.
func forget_map() -> void:
	_map_key = ""
	queue_redraw()


func hearts_max() -> int:
	return roundi(health.max_hp()) if health != null else 0


func hearts() -> int:
	return ceili(health.hp() - 0.001) if health != null else 0


## M115 (owner 2026-12-10): the kind room `r` shows on the minimap: its own, but the BOOT SECTOR's
## pit stop shows the fountain once it is clear (its restore point stands).
func map_kind(r: StageRoom) -> String:
	if stage != null and stage.biome == "boot" and r.wing == "s" and r.cleared:
		return StageRoom.FOUNTAIN
	return r.kind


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
	return status_at + (_layout()["bits"] as Rect2i).position


## M117.4: the bits' whole box (art px from the HUD's top-left; the tutorial points at it).
func bits_box() -> Rect2i:
	var r: Rect2i = _layout()["bits"]
	return Rect2i(status_at + r.position, r.size)


func key_at() -> Vector2i:
	return status_at + (_layout()["keys"] as Rect2i).position


## A locked door was tried without the card: the slot asks for it.
func want_key() -> void:
	_want_until = Time.get_ticks_msec() + 1200


func key_wanted() -> bool:
	return not key and Time.get_ticks_msec() < _want_until


## The card landed in the slot (or left it for the boss door): a pop.
func pop_key() -> void:
	_key_pop = Time.get_ticks_msec()
	if status != null:
		status.pop_key()


## The restore station: the hearts from `from` on fill one by one. M145: `delay_ms` later
## (BACKUP SAVE's reboot: the hearts from `from` lie empty until then).
func refill(from: int, delay_ms := 0.0) -> void:
	_refill_from = from
	_refill_at = Time.get_ticks_msec() + int(delay_ms)


## Hearts drawn full now (the refill shows them one at a time).
func hearts_drawn() -> int:
	var have := hearts()
	var since := Time.get_ticks_msec() - _refill_at
	if SaveGame.reduce_flashing() or since > 2000:
		return have
	return mini(have, _refill_from + int(maxi(0, since) / 110.0) if since >= 0 else _refill_from)


## M74f: where buff `i`'s icon sits (art px, its top-left). M77d review: on the hearts row (its
## plate as tall as the bits box), right of the north door: clear of the hearts (Level-up can
## add many), the Timer's par clock (x 165) and the minimap; not under the hearts over the trim.
func buff_at(i: int) -> Vector2i:
	return Vector2i(view_w / 2 + BUFF_DOOR + i * BUFF_STEP, HEARTS_AT.y + 1)


func boss_bar_shown() -> bool:
	return boss_frac >= 0.0


## M160.1 (owner 2026-12-18: the boss bar was under the passives bar): the boss bar sits under the
## top row (the status bar, the passives, the map's top), on the room's north wall.
func boss_bar_at() -> Vector2i:
	return Vector2i((view_w - KitStage.BAR_W - 22) / 2, status_at.y + KitReadout.BAR_H + 1)


func map_origin() -> Vector2i:
	var grid := stage.grid if stage != null else Stage.GRID   # M79a: stage 2's map is 5 x 3 (M81a: stage 3's 5 x 4)
	var sz := KitProps.minimap_size(grid.x, grid.y)
	return Vector2i(view_w - MAP_MARGIN.x - sz.x - map_shift, MAP_MARGIN.y)


## M92: the minimap's box in this node's art px, grown by MAP_PAD: what is "behind the map".
func map_rect() -> Rect2:
	var grid := stage.grid if stage != null else Stage.GRID
	return Rect2(Vector2(map_origin()), Vector2(KitProps.minimap_size(grid.x, grid.y))).grow(MAP_PAD)


## M92: moves the map's alpha by `real` seconds toward what `map_covered` asks. True if it moved.
func fade_map(real: float) -> bool:
	var want := MAP_DIM if map_covered else 1.0
	if is_equal_approx(map_alpha, want):
		return false
	map_alpha = move_toward(map_alpha, want, real * (1.0 - MAP_DIM) / MAP_FADE)
	return true


## M92: hearts went from `was` to `have`: the lost ones flash and shake.
func lose_hearts(was: int, have: int) -> void:
	_lost_from = maxi(0, have)
	_lost_n = was - _lost_from
	_lost_at = Time.get_ticks_msec()


## M92: heart `i`'s loss animation at `now`: [dx, dy, white] (art px; white: its flash frame), or
## [] when it is not being lost. reduce_flashing: no flash and no shake.
func heart_loss(i: int, now: int) -> Array:
	var age := now - _lost_at
	if i < _lost_from or i >= _lost_from + _lost_n or age < 0 or age >= LOSS_MS or SaveGame.reduce_flashing():
		return []
	# A damped shake on a fixed pattern (no RNG): 2 px, then 1, then still.
	var amp := 2 if age < 140 else (1 if age < 300 else 0)
	var step := age / 35
	var dx: int = [1, -1, 1, -1][step % 4] * amp
	var dy: int = [0, 1, -1, 0][step % 4] * (amp / 2)
	return [dx, dy, age < LOSS_FLASH_MS]


func _process(_delta: float) -> void:
	var t := int(RunState.real_time() * 8.0)
	var now := Time.get_ticks_msec()
	var moved := _fade_msec >= 0 and fade_map(mini(now - _fade_msec, 50) / 1000.0)
	_fade_msec = now
	var have := hearts()
	if _hearts_seen >= 0 and have < _hearts_seen:
		lose_hearts(_hearts_seen, have)
	_hearts_seen = have
	_sync_status()
	if boss_frac >= 0.0 and boss_frac < _boss_shown - 0.0005:
		_boss_hit_at = now
	if full_clear_at >= 0 and now - full_clear_at < 700:
		moved = true   # M160: the map lights gold
	if moved or now - _lost_at < LOSS_MS + 60 or t != _tick or absf(boss_frac - _boss_shown) > 0.0005 or now - _key_pop < 300 or now - _refill_at < 2200 or now - _boss_hit_at < 120:
		_tick = t
		_boss_shown = boss_frac
		queue_redraw()


func _draw() -> void:
	# M92.2: the hearts, the bits and the keys are the status bar's (StatusBar, a child node).
	var now := Time.get_ticks_msec()
	var calm := SaveGame.reduce_flashing()
	_draw_rest(calm, now)


## The buffs, the boss's bar and the minimap (everything but the hearts, the bits and the keys).
func _draw_rest(calm: bool, now: int) -> void:
	if not buffs.is_empty() and not buffs_in_bar:
		# M77b: one dark plate under the buffs, as the bits count has (M77d review: now on the
		# hearts row, in line with the bits box and the key slot).
		var p0 := Vector2(buff_at(0)) - Vector2(2, 2)
		draw_rect(Rect2(p0, Vector2(buffs.size() * BUFF_STEP + 2, 11)), KitArt.ink())
	for i in (0 if buffs_in_bar else buffs.size()):
		_draw_buff(i, buffs[i] as Array, calm)
	if boss_frac >= 0.0:
		var filled := clampi(ceili(boss_frac * 224.0), 0, 224)
		var mark := roundi(boss_mark * 224.0) if boss_frac > boss_mark else 0
		var flash := not calm and now - _boss_hit_at < 70
		var bar := KitArt.tex_of("bossbar|%d|%d|%d" % [filled, mark, int(flash)], func() -> KitBuf: return KitStage.boss_bar(filled, mark, flash))
		draw_texture(bar, Vector2(boss_bar_at()))
		var sn := stage.stage_no if stage != null else 1
		var vt := VariantBosses.title(stage.variant) if stage != null else ""   # M164: a variant's own boss
		var name_tex := KitArt.tex_of("bossname|%d|%s" % [sn, vt], func() -> KitBuf: return KitStage.boss_name(sn, vt))
		draw_texture(name_tex, Vector2(boss_bar_at()) + Vector2(18 + (KitStage.BAR_W - name_tex.get_width()) / 2, 16))
	if not dps.is_empty():
		var dv := [snappedf(float(dps.get("dps", 0.0)), 0.1), roundi(float(dps.get("peak", 0.0)) * 10.0) / 10.0, roundi(float(dps.get("total", 0.0)))]
		if str(dv) != _dps_key or _dps_tex == null:   # its own texture, not KitArt's cache (a new number every hit)
			_dps_key = str(dv)
			_dps_tex = KitProps.dps_meter(dv[0], dv[1], dv[2]).texture()
		draw_texture(_dps_tex, Vector2(view_w - MAP_MARGIN.x - KitProps.DPS_W - map_shift, MAP_MARGIN.y))
		return
	if stage == null or map_ripped:
		return
	var grav: Array = []   # M81a: the GRAVITY BUG rooms whose fight is not over
	for i in stage.gravity_rooms():
		if not stage.rooms[i].cleared:
			grav.append(i)
	var events := {}   # M110a: the map-event rooms whose fight is not over (room index -> event)
	for i in stage.event_rooms():
		if not stage.rooms[i].cleared:
			events[i] = stage.rooms[i].event
	var pits: Array = []   # M115: the pit stops showing the fountain (a redraw when one comes on)
	for r in stage.rooms:
		if map_kind(r) != r.kind:
			pits.append(r.index)
	var map_key := "%d|%s|%d|%d|%s|%s|%s" % [current, str(stage.visited()), int(stage.boss_open), int(key), str(grav), str(events), str(pits)]
	if map_key != _map_key:
		_map_key = map_key
		var cells: Array = []
		var kinds: Array = []
		var seen: Array = []
		for r in stage.rooms:
			cells.append(r.cell)
			kinds.append(map_kind(r))
			if stage.seen(r.index):
				seen.append(r.index)
		var gate := stage.gate()
		_map = KitProps.minimap(stage.grid.x, stage.grid.y, cells, kinds, stage.links, current, stage.visited(), stage.stage_no, seen,
				[gate[0], stage.boss] if gate.size() == 2 else [], stage.boss_open, key, grav, events).texture()
	var at := Vector2(map_origin())
	draw_texture(_map, at, Color(1, 1, 1, map_alpha))   # M92: see-through while something plays behind it
	if stage.variant != "":
		# M159 (mockup v60): a variant stage's name under the map, right-aligned to it.
		var vn := StageVariants.title(stage.variant)
		var tag := KitArt.tex_of("variant_tag|" + vn, func() -> KitBuf:
			return KitArt.text_buf(vn, KitArt.c("gold", 3), false, null, KitArt.ink()))
		var msz := Vector2(KitProps.minimap_size(stage.grid.x, stage.grid.y))
		draw_texture(tag, at + Vector2(msz.x - tag.get_size().x, msz.y + 2), Color(1, 1, 1, map_alpha))
	if full_clear_at >= 0:
		_draw_full_clear(at, calm, now)
	# M106: an offer room seen on the map shows the default module pip (which module: Anticipation's
	# door sign) until its carrier dropped the chip.
	for r in stage.rooms:
		if r.offer and not r.carry_done and not r.cleared and stage.seen(r.index):
			var c := Vector2(KitProps.minimap_cell(r.cell)) + at + Vector2(KitProps.MAP_CW / 2 - 2, KitProps.MAP_CH / 2 - 2)
			draw_rect(Rect2(c, Vector2(5, 5)), KitArt.alpha(KitArt.ink(), map_alpha))
			draw_rect(Rect2(c + Vector2.ONE, Vector2(3, 3)), KitArt.alpha(KitArt.c("bone", 4), map_alpha))
			draw_rect(Rect2(c + Vector2(2, 2), Vector2.ONE), KitArt.alpha(KitArt.ink(), map_alpha))
	if ring_on(_tick, calm):   # the current room's ring blinks gold / white
		var p := Vector2(KitProps.minimap_cell(stage.rooms[current].cell)) + at
		draw_rect(Rect2(p - Vector2.ONE, Vector2(KitProps.MAP_CW + 2, KitProps.MAP_CH + 2)), Color(1, 1, 1, map_alpha), false, 1.0)


## M145.2: the current room's map ring at 8 Hz tick `tick`: on 2 ticks, off 2; steady under
## reduce_flashing (`calm`).
static func ring_on(tick: int, calm: bool) -> bool:
	return calm or tick % 4 >= 2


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


## M160 FULL STAGE CLEAR on the map: the fight rooms' pips light gold by depth (0-0.45 s), then a
## gold frame closes round the map with a "100%" tag on it (kept for the stage). Under
## reduce_flashing: all of it at once.
const CLEAR_PIPS_S := 0.45
func _draw_full_clear(at: Vector2, calm: bool, now: int) -> void:
	var k := 9.0 if calm else (now - full_clear_at) / 1000.0
	var deep := 1
	for r in stage.rooms:
		deep = maxi(deep, r.depth)
	var gd := KitArt.ramp("gold")
	for r in stage.rooms:
		if r.kind == StageRoom.BOSS or r.spawns.is_empty() or not stage.seen(r.index):
			continue
		if k < CLEAR_PIPS_S * float(r.depth) / float(deep):
			continue
		var c := Vector2(KitProps.minimap_cell(r.cell)) + at + Vector2(KitProps.MAP_CW / 2 - 2, KitProps.MAP_CH / 2 - 2)
		draw_rect(Rect2(c, Vector2(5, 5)), KitArt.alpha(KitArt.ink(), map_alpha))
		draw_rect(Rect2(c + Vector2.ONE, Vector2(3, 3)), KitArt.alpha(gd[3], map_alpha))
		draw_rect(Rect2(c + Vector2.ONE, Vector2.ONE), KitArt.alpha(gd[4], map_alpha))
	if k < CLEAR_PIPS_S:
		return
	var msz := Vector2(KitProps.minimap_size(stage.grid.x, stage.grid.y))
	var fr := Rect2(at - Vector2(2, 2), msz + Vector2(4, 4))
	draw_rect(fr, KitArt.alpha(gd[2], map_alpha), false, 1.0)
	draw_rect(fr.grow(1.0), KitArt.alpha(KitArt.ink(), map_alpha), false, 1.0)
	var tag := KitArt.tex_of("full_clear_tag", func() -> KitBuf:
		var b := KitBuf.new(KitArt.text_width("100%") + 6, 12)
		b.rect(0, 0, b.w, b.h, KitArt.ink()).rect(1, 1, b.w - 2, b.h - 2, gd[2]).rect(1, 1, b.w - 2, 1, gd[4])
		KitArt.text(b, "100%", 3, 2, KitArt.ink())
		return b)
	draw_texture(tag, fr.position + Vector2(-1, msz.y + 3), Color(1, 1, 1, map_alpha))
