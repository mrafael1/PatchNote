class_name RoomView
extends Node2D
## M71a (PLAN 0.16): the room on screen and its walls. Draws the kit's baked room (floor, rim,
## posts, blocks, dressing) three world px to the art px, the door tiles on top, the mint light
## of a cleared room's doors and the racks' blinking LEDs; builds the wall bodies for the room
## it shows. The walls are the stage's data (StageRoom.wall_rects); everything drawn is the kit's.

const PX := 3.0   ## world px per art px (Tuning.TILE / KitArt.T)

var room: StageRoom
## M79a: the stage's look ("": THE BOARD; "heap": THE HEAP; "kernel": stage 3's monolith walls,
## drawn by KitHeap). The game sets it with each stage (the rooms are baked again).
var biome := ""
## What each door of the shown room looks like: side -> "open" (the default), "locked" or
## "boss". M71c: a door that is not open is a wall (the boss door until the key card, the boss
## room's doors while the boss lives); the game sets it with set_door.
var door_kinds := {}
## M85: the KEY STAGE's armory door: side -> [keys held, keys wanted]; its plate stands on the floor
## in front of it ({}: none). The game sets it as the room is shown and as a key is picked up.
var key_sign := {}
## M115: the BOOT SECTOR start room's key traces: wing side ("w", "e") -> the msec its key lit it
## (0: lit before this visit, no light-up); a side not in it is dim. The game sets it as the room
## is shown ({} elsewhere: no traces drawn).
var key_wires := {}
var key_paths := {}          ## M117.5: each trace drawn here, wing -> art px points (CardGame._doors)
var key_wires_on := false ## M115: draw the traces (the start room of the BOOT SECTOR)
## M147: the shown room's doors shut for good (a first run's corridor-wing west door): no Anticipation
## plate on them. The game sets it with the doors (CardGame._doors).
var sealed_sides: Array = []
const WIRE_MS := 700      ## M115: a lit trace runs from its door to the gate in this long
const SHAKE_MS := 320        ## a locked door tried: it shakes this long
const OPEN_MS := 480         ## the boss door slides away in this long
const GLITCH_MS := 170       ## the room's tiles tear this long at a boss attack
var flow := false            ## M71c: the fountain's coolant runs in its channels
var _shake := {}             ## side -> msec the shake ends
var _opening := {}           ## side -> [msec it began, the kind sliding away]
var _glitch_until := 0
## M71b (the Anticipation module): the stage whose rooms the door signs read (null: no signs).
var signs: Stage
var signs_at := -100000      ## M71b.2: msec the signs came on (they pop in one by one)
## M76: the Path module's test for a room not dealt yet (its plate shows a question mark;
## invalid: no Path).
var path_deals := Callable()
var _tex: Texture2D
var _racks: Array[int] = []
var _lamps: Array = []   ## M124.1: the shown room's lamps and monitors, [x, y, colour] (art px)
var _baked := {}      ## room index -> [Texture2D, racks]
var _walls: Node2D
var _tick := -1
var _hot := false     ## M74e: the door signs still pop in: the next frame redraws
## M75b (the 165 ms stage deploy): rooms waiting to be baked, a step a frame: [room, step, buf].
var _jobs: Array = []
const MOOD_BAND := 48 ## rows of a special floor's tint a step (~6 ms)
const BAKE_BUDGET_US := 6000
const BAKE_WAIT := 3  ## frames the queue waits first (the new room's own first frames are busy)
var _bake_wait := 0
## M124 (the "Living light" mockup): THE BOOT SECTOR's room lit by its own machine (RoomLight; null
## in the other stages). The baked room is drawn by the Floor child, through room_light.gdshader;
## the halos by the Glow child, added over the bodies.
var light: RoomLight
var _floor: Node2D
var _glow: Node2D
var _floor_mat: ShaderMaterial
var _lit_tex: Texture2D   ## M124: the shown room's buses, powered (built when it is shown)
const LIGHT_SHADER := preload("res://card/room_light.gdshader")
const APPLY_SHADER := preload("res://card/room_light_apply.gdshader")
## Mobile Port Phase 1 (the floor light's cost): the light's loops (up to 64 points, 24 segments, 48
## rects, 3 rings) ran for every SCREEN pixel of the floor, ~2M at 1080p. Now they run once per ART
## pixel (~100k): room_light.gdshader's level pass draws the room's light step into LitFloor (a
## SubViewport the room's art size) and the Floor child colours the baked room at screen size from it
## (room_light_apply.gdshader: one texel read, the same expression), so the pixels are the old path's
## (tools/card_light_diff.gd: 0 px differ). The floor props stay on the Props child through the full
## shader at screen size (their light reads their own UV). False: the old path (the pixel diff).
static var art_light := true
var _lit_vp: SubViewport
var _lit_draw: Node2D
var _level_mat: ShaderMaterial   ## the level pass's copy of the light (level_out)
var _apply_mat: ShaderMaterial   ## the Floor's: the steps into colours
var _props: Node2D
const GLOW_Z := 22        ## M124: the halos' layer, over the shots (KitFx at 20-21)
## M143: the fight's marks on the floor (kept per room for the stage), over the baked floor and
## under the doors, traces and every body.
var marks: FloorMarks
## M148 (owner 2026-12-17, mockup v52): THE BOOT SECTOR's contamination, over the marks, under the
## doors and every body (Contamination; the game turns it on for a fight room and cleanses it).
var contam: Contamination
## M148: the shown room's status plate, the x of its north-wall slot (-1: none; KitBoot.wall_bits).
var plate_x := -1
var _prop_hit := {}      ## M148: prop index -> msec its hit wobble ends
## M150 (owner 2026-12-17): every stage's rooms are live as THE BOOT SECTOR's (M148): contaminated
## fights, floor props that break, the north wall's details and status plate. False for the
## tutorial and the training ground (their rooms bake and show as before). The game sets it with
## the stage, before its rooms are baked.
var live := true
const PROP_WOBBLE_MS := 90


func _ready() -> void:
	z_index = -10
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	# M124: the baked room under everything this view draws (doors, traces, plates), so the light
	# shader touches the room alone; the halos added over the bodies.
	_floor = Node2D.new()
	_floor.name = "Floor"
	_floor.show_behind_parent = true
	_floor.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_floor.draw.connect(_draw_floor)
	add_child(_floor)
	_props = Node2D.new()
	_props.name = "Props"
	_props.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_props.draw.connect(_draw_props)
	_floor.add_child(_props)
	marks = FloorMarks.new()
	marks.name = "Marks"
	marks.show_behind_parent = true
	add_child(marks)
	contam = Contamination.new()
	contam.name = "Contam"
	contam.show_behind_parent = true
	add_child(contam)
	_glow = Node2D.new()
	_glow.name = "Glow"
	_glow.z_as_relative = false
	_glow.z_index = GLOW_Z
	_glow.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_glow.material = add
	_glow.draw.connect(_draw_glow)
	add_child(_glow)


func show_room(p_room: StageRoom) -> void:
	room = p_room
	visible = true
	door_kinds.clear()
	_shake.clear()
	_opening.clear()
	_glitch_until = 0
	flow = false
	bake(room)
	_tex = _baked[room.index][0]
	_racks = _baked[room.index][1]
	_lamps = _baked[room.index][2]
	plate_x = int(_baked[room.index][3]) if (_baked[room.index] as Array).size() > 3 else -1
	_prop_hit.clear()
	_build_walls()
	_light_room()
	if marks != null:
		marks.show_room(room.index)   # M143
	queue_redraw()


## M124: the shown room's light: on in THE BOOT SECTOR (its buses, asleep while it has a fight),
## off elsewhere (the floor drawn as baked).
func _light_room() -> void:
	_redraw_floor()   # the Floor child draws the room's baked art: a new room, a new picture
	if not biome in RoomLight.BIOMES:
		light = null
		_lit_tex = null
		_floor.material = null
		_props.material = null
		_lit_off()
		_redraw_floor()
		_glow.queue_redraw()
		return
	if light == null:
		light = RoomLight.new()
	if _floor_mat == null:
		_floor_mat = ShaderMaterial.new()
		_floor_mat.shader = LIGHT_SHADER
		_level_mat = ShaderMaterial.new()
		_level_mat.shader = LIGHT_SHADER
		_level_mat.set_shader_parameter("level_out", true)
		_apply_mat = ShaderMaterial.new()
		_apply_mat.shader = APPLY_SHADER
	var lift := KitArt.c({"boot": "bios", "heap": "heap", "kernel": "kernel", "raster": "raster", "network": "network", "source": "source"}.get(biome, "floor"), 4)
	_light_param("lift", Vector3(lift.r, lift.g, lift.b))
	_apply_mat.set_shader_parameter("lift", Vector3(lift.r, lift.g, lift.b))
	_props.material = _floor_mat
	light.show(room, biome)
	var size := _tex.get_size()
	if art_light:
		_lit_on(Vector2i(size))
	else:
		_floor.material = _floor_mat
		_lit_off()
	_light_param("art_size", size)
	var fr := StageRoom.floor_rect()
	_light_param("floor_rect", Vector4(fr.position.x / PX, fr.position.y / PX, fr.size.x / PX, fr.size.y / PX))
	_light_param("seg_r", RoomLight.SEG_R)
	_lit_tex = null
	if not light.buses.is_empty():
		var c := light.ramp
		var g := KitBuf.new(int(size.x), int(size.y))
		for b: Dictionary in light.buses:
			for k in 2:
				for p: Vector2i in b["px"]:
					g.rect(p.x + k * 3 - 1, p.y + k * 3 - 1, 3, 3, c[0])
		for b: Dictionary in light.buses:
			for k in 2:
				for p: Vector2i in b["px"]:
					g.put(p.x + k * 3, p.y + k * 3, c[1])
		_lit_tex = g.texture()
	_push_light()


## Mobile Port Phase 1: the lit room drawn once per art pixel into LitFloor (made the first time).
func _lit_on(size: Vector2i) -> void:
	if _lit_vp == null:
		_lit_vp = SubViewport.new()
		_lit_vp.name = "LitFloor"
		_lit_vp.transparent_bg = true
		_lit_vp.disable_3d = true
		_lit_vp.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
		_lit_draw = Node2D.new()
		_lit_draw.name = "Draw"
		_lit_draw.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_lit_draw.draw.connect(func() -> void:
			if _tex != null:
				_lit_draw.draw_texture(_tex, Vector2.ZERO))
		_lit_vp.add_child(_lit_draw)
		add_child(_lit_vp)
	_lit_vp.size = size
	_lit_draw.material = _level_mat
	_lit_draw.queue_redraw()
	_lit_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_apply_mat.set_shader_parameter("level_tex", _lit_vp.get_texture())
	_floor.material = _apply_mat


## ...and no longer (a room the light skips, or the old path).
func _lit_off() -> void:
	if _lit_vp != null:
		_lit_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED


## Switches the shown lit room between the two paths, its light as it is (the pixel diff tool).
func use_art_light(on: bool) -> void:
	art_light = on
	if light == null or _floor_mat == null or _tex == null:
		return
	if on:
		_lit_on(Vector2i(_tex.get_size()))
	else:
		_floor.material = _floor_mat
		_lit_off()
	_redraw_floor()


## The light's loops run once per art px now (the Floor colours from LitFloor's steps).
func lit_by_art() -> bool:
	return _lit_vp != null and _floor.material == _apply_mat and _lit_vp.render_target_update_mode != SubViewport.UPDATE_DISABLED


## A light uniform, on the full shader (the props, the old path) and the level pass alike.
func _light_param(key: String, v: Variant) -> void:
	_floor_mat.set_shader_parameter(key, v)
	_level_mat.set_shader_parameter(key, v)


func _redraw_floor() -> void:
	_floor.queue_redraw()
	_props.queue_redraw()


## M124: what RoomLight gathered, into the floor shader.
func _push_light() -> void:
	_light_param("ambient", light.ambient())
	_light_param("point_count", light.points.size())
	_light_param("seg_count", light.segs.size())
	if not light.points.is_empty():
		_light_param("points", light.points)
	if not light.segs.is_empty():
		_light_param("segs", light.segs)
		_light_param("seg_i", light.seg_i)
	_light_param("ring_count", light.rings.size())
	if not light.rings.is_empty():
		_light_param("rings", PackedVector4Array(light.rings))
		var ri := PackedFloat32Array()
		for k in light.ring_k:
			ri.append(k * RoomLight.RING_I)
		_light_param("ring_i", ri)
	_light_param("rect_count", light.rects.size())
	if not light.rects.is_empty():
		_light_param("rects", light.rects)
		_light_param("rect_i", light.rect_i)


## M143: a foe died at `at` (world px, its feet) in the shown room: its mark stays on the floor
## (FloorMarks: `kind` from FloorMarks.kind_for, `look` its sprite).
func mark_kill(at: Vector2, kind: String, look := "") -> void:
	if room != null and marks != null:
		marks.add(room.index, at, kind, look)


## M150: a broken floor prop's scraps at `at` (world px), in the stage's scrap ramp.
func mark_scrap(at: Vector2) -> void:
	if room != null and marks != null:
		marks.add_scrap(room.index, at, KitLive.scrap_ramp(biome))


## M124: a foe died at `at` (world px): its pulse runs to the nearest door.
func light_kill(at: Vector2) -> void:
	if light != null and visible:
		light.on_kill(at / PX)


## M124: the player fired from `at` (world px).
func light_shot(at: Vector2) -> void:
	if light != null and visible:
		light.on_shot(at / PX)


## M124: the shown room's racks (art px, their left edge on the north wall).
func rack_xs() -> Array[int]:
	return _racks


## M124.1: the shown room's lamps and monitors, [x, y, colour] (art px).
func lamps() -> Array:
	return _lamps


## M110a: the shown room's baked art (V-SYNC TEAR draws torn rows of it).
func art() -> Texture2D:
	return _tex


## M74e: a room's art is drawn once and kept (by index). The game bakes every room of a stage
## when the stage is made (the boss's and the elite's took ~50 ms each at their first entry: a
## freeze as the door opened). Returns true when it had to draw it.
## M75b: a room still queued is finished here, at once (its steps so far kept).
func bake(r: StageRoom) -> bool:
	if _baked.has(r.index):
		return false
	var job: Array = [r, 0, null]
	for j: Array in _jobs:
		if j[0] == r:
			job = j
			break
	_jobs.erase(job)
	while not _step(job):
		pass
	return true


## M75b: every room of `rooms` not baked yet is queued; _process bakes them a step at a time
## (the walls and floor, the special floor's tint in bands of MOOD_BAND rows, the dressing and
## the texture), within BAKE_BUDGET_US a frame (at least one step). Same pixels as bake().
func queue_bake(rooms: Array) -> void:
	for r: StageRoom in rooms:
		if not _baked.has(r.index):
			_jobs.append([r, 0, null])
	_bake_wait = BAKE_WAIT


func baking() -> int:
	return _jobs.size()


func _bake_some() -> void:
	if _bake_wait > 0:
		_bake_wait -= 1
		return
	var t0 := Time.get_ticks_usec()
	while not _jobs.is_empty():
		var job: Array = _jobs[0]
		var r: StageRoom = job[0]
		if _baked.has(r.index):
			_jobs.pop_front()
			continue
		if _step(job):
			_jobs.pop_front()
		if Time.get_ticks_usec() - t0 >= BAKE_BUDGET_US:
			break


## One step of `job` ([room, step, buf]); true when the room is baked.
func _step(job: Array) -> bool:
	var r: StageRoom = job[0]
	var sides: Array = r.sides()
	var mood := KitStage.mood_of(r.kind)
	var span := KitStage.mood_span(StageRoom.rows)
	var bands := ceili(float(span.y - span.x) / MOOD_BAND) if mood.a > 0.0 else 0
	var step: int = job[1]
	if step == 0:
		if biome == "boot":
			job[2] = KitBoot.room(StageRoom.cols, StageRoom.rows, sides, r.blocks, r.salt)   # M115
		else:
			job[2] = KitArt.room(StageRoom.cols, StageRoom.rows, sides, r.blocks, r.salt) if biome == "" 					else KitHeap.room(StageRoom.cols, StageRoom.rows, sides, r.blocks, r.salt, biome)
	elif step <= bands:
		var y0 := span.x + (step - 1) * MOOD_BAND
		KitStage.mood_rows(job[2], StageRoom.cols, StageRoom.rows, mood, y0, mini(y0 + MOOD_BAND, span.y))
	else:
		var buf: KitBuf = job[2]
		var racks: Array[int] = []
		var lamps: Array = []   # M124.1: the lamps and monitors the room's light comes from
		var plate: Array = []   # M148: the status plate's wall slot
		# M150: a live stage's floor props are not baked (RoomView draws the standing ones).
		var props: Array = [] if live else r.props
		if biome == "boot":
			racks = KitBoot.dress(buf, StageRoom.cols, StageRoom.rows, sides, r.blocks, r.props, r.salt, r.kind, bands == 0, r.wing, lamps, plate)   # M115
		elif biome == "":
			var bare: Array = []   # M150: THE BOARD's bare wall slots
			racks = KitProps.dress(buf, StageRoom.cols, StageRoom.rows, sides, r.blocks, props, r.salt, r.kind, bands == 0, true, lamps, bare)
			if live:
				KitLive.wall_bits(buf, biome, StageRoom.cols, bare, r.salt, plate)
		else:
			racks = KitHeap.dress(buf, StageRoom.cols, StageRoom.rows, sides, r.blocks, props, r.salt, r.kind, bands == 0, biome, r.depth)
			if live:   # M150: the later stages hang nothing on the north wall: every slot is bare
				var from := KitSource.tabs_end(StageRoom.cols, sides) + 4 if biome == "source" else 0
				KitLive.wall_bits(buf, biome, StageRoom.cols, KitLive.slots(StageRoom.cols, sides, r.kind, from), r.salt, plate)
		FloorMarks.details(buf, r, biome)   # M143: a few low-contrast details in the room's middle
		_baked[r.index] = [buf.texture(), racks, lamps, int(plate[0]) if not plate.is_empty() else -1]
		return true
	job[1] = step + 1
	return false


## M76 (the Path module): room `r` dressed as `kind` (no interior blocks) is baked in the
## background, ahead of the queue, under its own key while the route screen is up (an elite's or
## a restore room's floor took ~50 ms to bake at once). adopt_variant makes it the room's art.
func queue_variant(r: StageRoom, kind: String) -> void:
	var v := StageRoom.new()
	v.index = variant_key(r.index, kind)
	if _baked.has(v.index):
		return
	for j: Array in _jobs:
		if (j[0] as StageRoom).index == v.index:
			return
	v.cell = r.cell
	v.kind = kind
	v.doors = r.doors.duplicate()
	v.exit_side = r.exit_side
	v.props = r.props.duplicate()
	v.salt = r.salt
	_jobs.push_front([v, 0, null])


## How many variants became a room's art (tests).
var adopted := 0


static func variant_key(index: int, kind: String) -> int:
	return -1000 - index * 8 - maxi(0, [StageRoom.ELITE, "fountain", "cache"].find(kind))


## The variant baked for room `index` as `kind` becomes its art. False when it is not baked
## yet (the room is baked at once when it is shown).
func adopt_variant(index: int, kind: String) -> bool:
	var key := variant_key(index, kind)
	if not _baked.has(key):
		return false
	_baked[index] = _baked[key]
	_baked.erase(key)
	adopted += 1
	return true


func variant_ready(index: int, kind: String) -> bool:
	return _baked.has(variant_key(index, kind))


## Every variant not adopted is thrown away (baked or queued).
func drop_variants() -> void:
	for key: int in _baked.keys():
		if key <= -1000:
			_baked.erase(key)
	for j: Array in _jobs.duplicate():
		if (j[0] as StageRoom).index <= -1000:
			_jobs.erase(j)


## M76: the bake queue's step for a caller that runs while the world waits (the route screen).
func bake_tick() -> void:
	if not _jobs.is_empty():
		_bake_some()


## M75: room `index`'s art is drawn again at its next bake (the Shop module emptied it).
func unbake(index: int) -> void:
	_baked.erase(index)
	for j: Array in _jobs.duplicate():
		if (j[0] as StageRoom).index == index:
			_jobs.erase(j)


func baked(index: int) -> bool:
	return _baked.has(index)


## M74b: the armory takes the view: the room is hidden and its walls go (show_room brings both
## back).
func hide_room() -> void:
	visible = false
	if _walls != null:
		remove_child(_walls)
		_walls.queue_free()
		_walls = null


## M73: a new stage: the baked rooms of the last one are thrown away (they are kept by index).
func forget() -> void:
	_baked.clear()
	_jobs.clear()
	if marks != null:
		marks.clear()   # M143: the last stage's fights


## M71c: a door's state: "open", "locked" or "boss". Anything but open is a wall. `slide`: a
## door that opens slides away (the boss door taking the key card).
func set_door(side: String, kind: String, slide := false) -> void:
	var was: String = door_kinds.get(side, "open")
	if was == kind:
		return
	door_kinds[side] = kind
	if slide and kind == "open" and not SaveGame.reduce_flashing():
		_opening[side] = [Time.get_ticks_msec(), was]
	_build_walls()
	queue_redraw()


func door_kind(side: String) -> String:
	return door_kinds.get(side, "open")


## True while a door is shut: a body cannot pass.
func door_shut(side: String) -> bool:
	return door_kind(side) != "open"


## A locked door was tried: it shakes (nothing under reduce_flashing).
func shake_door(side: String) -> void:
	if not SaveGame.reduce_flashing():
		_shake[side] = Time.get_ticks_msec() + SHAKE_MS
		queue_redraw()


func shaking(side: String) -> bool:
	return int(_shake.get(side, 0)) > Time.get_ticks_msec()


## The room's tiles tear for a moment (a boss attack lands). Nothing under reduce_flashing.
func glitch() -> void:
	if not SaveGame.reduce_flashing():
		_glitch_until = Time.get_ticks_msec() + GLITCH_MS


func glitching() -> bool:
	return _glitch_until > Time.get_ticks_msec()


## True once the shown room's doors wear the cleared light.
func doors_lit() -> bool:
	return room != null and room.cleared


## M76 (the v13 map mockup's scene 7): a door's front (art px): the middle of its opening on
## the floor's edge. Its plate floats in front of it.
static func door_front(side: String) -> Vector2i:
	var gap := StageRoom.door_gap(side)
	var c := gap.get_center() / PX
	match side:
		"n":
			return Vector2i(roundi(c.x), roundi(gap.end.y / PX))
		"s":
			return Vector2i(roundi(c.x), roundi(gap.position.y / PX))
		"w":
			return Vector2i(roundi(gap.end.x / PX), roundi(c.y))
	return Vector2i(roundi(gap.position.x / PX), roundi(c.y))


## Where a door's plate hangs (art px, the plate's top-left): in front of the door.
static func sign_pos(side: String) -> Vector2:
	var dir: Vector2i = -Stage.DIRS[side]
	var c := door_front(side) + dir * (34 if dir.x != 0 else 22)
	return Vector2(c - KitPath.SIGN / 2)


## What a door's sign says: {count, safe, kind, danger, unknown} ({} without Anticipation).
## M76: `danger` 0..3 (StageRoom.danger); `unknown` a room the Path module has not dealt yet.
func sign_of(side: String) -> Dictionary:
	if signs == null or room == null or not room.doors.has(side):
		return {}
	var behind := signs.rooms[room.doors[side]]
	var unknown := path_deals.is_valid() and bool(path_deals.call(behind.index))
	return {"count": behind.spawns.size(), "safe": not unknown and (behind.cleared or behind.spawns.is_empty()), "kind": behind.kind,
		"danger": 0 if unknown else behind.danger(), "unknown": unknown, "gravity": behind.gravity and not behind.cleared and not unknown,
		"event": behind.event if not behind.cleared and not unknown else "",
		"carry": _carry_of(behind) if not unknown else ""}


## M106 (owner 2026-12-09: "the door does not show the chip; Anticipation will"): the module a
## carrier holds behind the door ("upgrade" for the core; "" none or not made yet).
static func _carry_of(r: StageRoom) -> String:
	if not r.offer or r.carry_done or r.cleared or r.carry.is_empty():
		return ""
	return "upgrade" if CardOffers.is_upgrade(r.carry) else String(r.carry["id"])


func _build_walls() -> void:
	if _walls != null:
		remove_child(_walls)
		_walls.queue_free()
	_walls = Node2D.new()
	_walls.name = "Walls"
	add_child(_walls)
	for r in room.wall_rects():
		_walls.add_child(_body(r, Tuning.LAYER_WORLD))
	var t := Tuning.TILE
	for side: String in room.sides():
		var gap := StageRoom.door_gap(side)
		_walls.add_child(_body(gap, CardFoes.PLUG_LAYER | (Tuning.LAYER_WORLD if door_shut(side) else 0)))
		# A stop behind the opening: a shot that leaves through a door ends there.
		var stop := Rect2(gap.position.x, -t, gap.size.x, t)
		match side:
			"s":
				stop = Rect2(gap.position.x, gap.end.y, gap.size.x, t)
			"w":
				stop = Rect2(-t, gap.position.y, t, gap.size.y)
			"e":
				stop = Rect2(gap.end.x, gap.position.y, t, gap.size.y)
		_walls.add_child(_body(stop, Tuning.LAYER_WORLD))


func _body(r: Rect2, layer: int) -> StaticBody2D:
	var body := StaticBody2D.new()
	body.collision_layer = layer
	body.collision_mask = 0
	body.position = r.get_center()
	var shape := RectangleShape2D.new()
	shape.size = r.size
	var cs := CollisionShape2D.new()
	cs.shape = shape
	body.add_child(cs)
	return body


func _process(delta: float) -> void:
	if not _jobs.is_empty():
		_bake_some()   # M75b: the stage's rooms, a few ms a frame
	if not _prop_hit.is_empty():
		_redraw_floor()   # M148: a prop's wobble
		var now := Time.get_ticks_msec()
		for i: int in _prop_hit.keys():
			if int(_prop_hit[i]) <= now:
				_prop_hit.erase(i)
	var t := int(RunState.real_time() * 8.0)
	if t != _tick or _hot or glitching() or not _shake.is_empty() or not _opening.is_empty():
		_tick = t
		_hot = false
		queue_redraw()
	if light != null and visible and room != null:
		light.tick(delta, self)
		_push_light()
		queue_redraw()   # the buses' power and the pulses
		_glow.queue_redraw()


func _draw() -> void:
	if room == null or _tex == null:
		return
	if light != null:
		_draw_buses()
	var k := maxi(_tick, 0)
	var now := Time.get_ticks_msec()
	if glitching():
		_draw_glitch(now)
	if flow:
		for q: Array in KitStage.flow_marks(StageRoom.cols, StageRoom.rows, k):
			draw_rect(Rect2(Vector2(q[0], q[1]) * PX, Vector2(q[2], q[3]) * PX), KitStage.flow_color())
	for x in _racks:
		for q: Array in KitProps.rack_leds(x, k):
			draw_rect(Rect2(Vector2(q[0], q[1]) * PX, Vector2(1, 2) * PX), q[2])
	if key_wires_on:
		_draw_key_wires(now)   # M117.5 (owner): under the doors and their arrows, never over them
	for side: String in room.sides():
		var kind: String = door_kinds.get(side, "open")
		var tex := KitArt.tex_of("door|%s|%s" % [side, kind], func() -> KitBuf: return KitArt.door(side, kind))
		var door_at := Vector2(KitArt.door_pos(side, StageRoom.cols, StageRoom.rows))
		if int(_shake.get(side, 0)) > now:
			var j := 1.0 if int(now / 40.0) % 2 == 0 else -1.0
			door_at += Vector2(j, 0) if side == "n" or side == "s" else Vector2(0, j)
		elif _shake.has(side):
			_shake.erase(side)
		draw_texture_rect(tex, Rect2(door_at * PX, tex.get_size() * PX), false)
		if biome != "" and biome != "boot":
			# M79a: the heap's doors wear two cyan latch clips on their posts.
			var clips := KitArt.tex_of("heap_clips|%s" % side, func() -> KitBuf: return KitHeap.latch_clips(side))
			draw_texture_rect(clips, Rect2(door_at * PX, clips.get_size() * PX), false)
		if _opening.has(side):
			_draw_opening(side, door_at, now)
		if not room.doors.has(side):
			continue   # the way out to the terminal: no room behind it, no sign
		var order := room.doors.keys().find(side)
		var sign_age := (Time.get_ticks_msec() - signs_at) / 1000.0 - 0.12 * order
		# M77c: a cleared door's chevron shows only while no plate stands in front of it (its tip
		# still showed above Anticipation's plate).
		if room.cleared and kind == "open" and not (signs != null and sign_age >= 0.0):
			var fl := (k / 2) % 3
			var lit := KitArt.tex_of("lit|%s|%d" % [side, fl], func() -> KitBuf:
				return KitProps.door_lit(side, StageRoom.cols, StageRoom.rows, fl))
			draw_texture_rect(lit, Rect2(Vector2(KitProps.door_lit_origin(side, StageRoom.cols, StageRoom.rows)) * PX, lit.get_size() * PX), false)
		if signs != null and sign_age < 0.3:
			_hot = true   # M74e: redrawn next frame (a deferred redraw from _draw stalled the frame)
		if signs != null and sign_age >= 0.0 and not sealed_sides.has(side):
			# M76: the scene-7 plate: the room's icon, then its danger bars or a tick; its scan
			# lines and beams step with the clock (still under reduce_flashing).
			var sg := sign_of(side)
			var icon := "unknown" if bool(sg["unknown"]) else String(sg["kind"])
			var f := 0 if SaveGame.reduce_flashing() else posmod(k, 4)
			var dir: Vector2i = -Stage.DIRS[side]
			var sign_tex := KitArt.tex_of("plate|%s|%s|%d|%d|%d" % [side, icon, int(sg["danger"]), int(sg["safe"]), f], func() -> KitBuf:
				return KitPath.door_plate(dir, icon, int(sg["danger"]), bool(sg["safe"]), f))
			var sign_pop := Vector2(0, -3 if sign_age < 0.06 else (1 if sign_age < 0.12 else 0))
			var at := Vector2(door_front(side) - KitPath.SIGN_FRONT) + sign_pop
			draw_texture_rect(sign_tex, Rect2(at * PX, sign_tex.get_size() * PX), false)
			if bool(sg.get("gravity", false)):
				# M81a: a GRAVITY BUG room behind: the red down-arrow on a striped wall line over
				# the danger bars.
				var gm := KitArt.tex_of("grav_plate", func() -> KitBuf: return KitKernel.grav_plate())
				var gat := sign_pos(side) + Vector2(21, 3) + sign_pop
				draw_texture_rect(gm, Rect2(gat * PX, gm.get_size() * PX), false)
			var ev := String(sg.get("event", ""))
			if ev != "":
				# M110a: a map-event room behind (stage 4's V-SYNC TEAR): its mark over the danger bars.
				var em := KitArt.tex_of("event_plate|%s" % ev, func() -> KitBuf: return KitRaster.event_plate(ev))
				var eat := sign_pos(side) + Vector2(21, 3) + sign_pop
				draw_texture_rect(em, Rect2(eat * PX, em.get_size() * PX), false)
			var cid := String(sg.get("carry", ""))
			if cid != "":
				# M106: the chip a carrier holds behind this door, beside the plate.
				var ctag := CardModules.tag_of(cid)
				var ct := KitArt.tex_of("signchip|%s" % cid, func() -> KitBuf:
					# M106.1 (owner): an upgrade shows the boss's core it drops, not the "+1" chip.
					return (KitMods.core_item(0) if cid == "upgrade" else KitCard.chip(cid, ctag, 0, -1)).outlined(KitArt.ink()))
				var cat := sign_pos(side) + Vector2(-ct.get_width() - 2, 0) + sign_pop
				draw_texture_rect(ct, Rect2(cat * PX, ct.get_size() * PX), false)
	for side: String in key_sign:
		var ks: Array = key_sign[side]
		var have := int(ks[0])
		var need := int(ks[1])
		var open := door_kind(side) == "open"
		var plate := KitArt.tex_of("keyplate|%d|%d|%d" % [have, need, int(open)], func() -> KitBuf: return KitStage.key_plate(have, need, open))
		draw_texture_rect(plate, Rect2(key_plate_at(side, Vector2i(plate.get_size())) * PX, plate.get_size() * PX), false)


## M124: the baked room (the Floor child, under this view's own drawing; lit by the shader in THE
## BOOT SECTOR).
func _draw_floor() -> void:
	if room == null or _tex == null:
		return
	_floor.draw_texture_rect(_tex, Rect2(Vector2.ZERO, _tex.get_size() * PX), false)


## M148: the standing floor props (Mobile Port Phase 1: their own child, still through the light).
func _draw_props() -> void:
	if room == null or _tex == null:
		return
	if props_break():
		# M148: the standing floor props (no longer baked: they break), lit like the floor.
		# M150: every stage's, in its own look (KitLive.prop_buf).
		var now := Time.get_ticks_msec()
		var look := biome
		for i in room.props.size():
			if i in room.broken:
				continue
			var q: Array = room.props[i]
			var kind := String(q[0])
			var wing := room.wing
			var tex := KitArt.tex_of("lprop|%s|%s|%s" % [look, kind, wing], func() -> KitBuf: return KitLive.prop_buf(look, kind, wing))
			var at := Vector2(int(q[1]), int(q[2])) - Vector2(KitLive.PAD)
			if int(_prop_hit.get(i, 0)) > now:
				at.x += 1.0 if int(now / 30.0) % 2 == 0 else -1.0
			_props.draw_texture_rect(tex, Rect2(at * PX, tex.get_size() * PX), false)


## M148: the shown room's contamination: `on` a fight still to win, `level` its depth in the stage
## (0..1). The status plate shows in every room that has a slot. M150: every stage's (was THE BOOT
## SECTOR's only); none in the tutorial or the training ground (`live` false).
func contaminate(on: bool, level: float) -> void:
	if contam == null or room == null:
		return
	contam.show_room(room, on and live, level, plate_x if live else -1, _tex, biome)


## M148: the shown room's floor props are cover that breaks. M150: in every stage (was THE BOOT
## SECTOR only); the tutorial's and the training ground's stay baked and solid.
func props_break() -> bool:
	return live and room != null


## M148: floor prop `i` took a shot: it wobbles a moment.
func prop_hit(i: int) -> void:
	_prop_hit[i] = Time.get_ticks_msec() + PROP_WOBBLE_MS
	_redraw_floor()


## M148: a floor prop broke: the walls are built again without it and the floor drawn again.
func prop_broken() -> void:
	_prop_hit.clear()
	_build_walls()
	_redraw_floor()


## M124: the powered part of the buses (from each door inward, RoomLight.power), then the pulses
## running on them (a bright head, a tail of the body colour, on both lines).
func _draw_buses() -> void:
	var c := light.ramp
	var pw := light.power()
	var dr := light.drain()   # M124.1: a boss's tell drains the buses from the doors toward it
	if _lit_tex != null and pw >= 1.0 and dr <= 0.0:
		draw_texture_rect(_lit_tex, Rect2(Vector2.ZERO, _lit_tex.get_size() * PX), false)
	elif pw > dr:
		for b: Dictionary in light.buses:
			var px: Array[Vector2i] = b["px"]
			var n0 := roundi(px.size() * dr)
			var n := roundi(px.size() * pw)
			for k in 2:
				var o := Vector2(k * 3, k * 3)
				for i in range(n0, n):
					draw_rect(Rect2((Vector2(px[i]) + o - Vector2.ONE) * PX, Vector2(3, 3) * PX), c[0])
				for i in range(n0, n):
					draw_rect(Rect2((Vector2(px[i]) + o) * PX, Vector2(PX, PX)), c[1])
	_draw_cells()
	_draw_rings()
	_draw_raster()
	_draw_packets()
	_draw_code()
	for p: Dictionary in light.pulses:
		var px: Array[Vector2i] = light.buses[int(p["bus"])]["px"]
		var head := roundi(float(p["pos"]))
		var d := 1 if float(p["v"]) < 0.0 else -1   # the tail trails behind the head
		for j in 8:
			var i := head + j * d
			if i < 0 or i >= px.size():
				continue
			for k in 2:
				var at := Vector2(px[i]) + Vector2(k * 3, k * 3)
				if j < 3:
					draw_rect(Rect2((at - Vector2.ONE) * PX, Vector2(3, 3) * PX), c[2])
				else:
					draw_rect(Rect2(at * PX, Vector2(PX, PX)), c[1])
				if j < 2:
					draw_rect(Rect2(at * PX, Vector2(PX, PX)), Color.WHITE)


## M124.2: THE HEAP's allocated blocks: a cyan rim on each and an LED in its corner; a block just
## freed by a kill flashes its whole rim bright.
func _draw_cells() -> void:
	if light.cells.is_empty():
		return
	var cy := KitArt.ramp("cyan")
	var rim := KitArt.alpha(cy[2], 0.4)
	for i in light.cells.size():
		var st := light.cell_state[i]
		if st == 0:
			continue
		var q := light.cells[i]
		var c: Color = rim if st == 1 else cy[4]
		var at := Vector2(q.position) * PX
		var sz := Vector2(q.size) * PX
		draw_rect(Rect2(at, Vector2(sz.x, PX)), c)
		draw_rect(Rect2(at, Vector2(PX, sz.y)), c)
		draw_rect(Rect2(at + Vector2(0, sz.y - PX), Vector2(sz.x, PX)), c)
		draw_rect(Rect2(at + Vector2(sz.x - PX, 0), Vector2(PX, sz.y)), c)
		draw_rect(Rect2(at + Vector2(2, 2) * PX, Vector2(2, 2) * PX), cy[4] if st == 1 else Color.WHITE)


## M124.3: THE KERNEL's lit privilege rings: their dots redrawn bright, by the ring's light.
func _draw_rings() -> void:
	var vi := KitArt.ramp("violet")
	for i in light.ring_dots.size():
		var k := light.ring_k[i]
		if k < 0.1:
			continue
		var c: Color = vi[4] if k > 1.0 else KitArt.alpha(vi[3], clampf(k, 0.0, 1.0))
		for p: Vector2 in light.ring_dots[i]:
			draw_rect(Rect2(p.floor() * PX, Vector2(PX, PX)), c)


## M124.4: RASTER: the refresh beam's line, and the triads it lit drawn bright (fading).
func _draw_raster() -> void:
	if light.biome != "raster":
		return
	var bottom := (StageRoom.rows - 1) * 16.0
	if light.beam_y <= bottom:
		draw_rect(Rect2(Vector2(16, floorf(light.beam_y)) * PX, Vector2((StageRoom.cols - 2) * 16, 1) * PX), Color(1, 1, 1, 0.12))
	var tri: Array[Color] = [KitArt.c("magenta", 4), KitArt.c("mint", 4), KitArt.c("cyan", 4)]
	for i in light.triads.size():
		var k := light.triad_k[i]
		if k < 0.05:
			continue
		var o := light.triads[i] - Vector2(4, 4)
		for n in 3:
			draw_rect(Rect2((o + Vector2(n * 3, 0)) * PX, Vector2(2, 8) * PX), KitArt.alpha(tri[n], k))


## M124.5: NETWORK's packets: a bright 4 x 2 streak on their tray, a dimmer tail behind.
## M157: in the tray's colour, not white (a white streak read as a shot).
func _draw_packets() -> void:
	for p: Dictionary in light.packets:
		var at: Variant = light.packet_at(p)
		if at == null:
			continue
		var horiz: bool = light.trays[int(p["tray"])][0]
		var back := Vector2(-signf(float(p["v"])), 0) if horiz else Vector2(0, -signf(float(p["v"])))
		var ramp: Array = KitArt.ramp("cyan" if horiz else "lime")
		var sz := Vector2(4, 2) if horiz else Vector2(2, 4)
		var o: Vector2 = (at as Vector2).floor() - sz / 2.0
		draw_rect(Rect2((o + back * 4.0) * PX, sz * PX), KitArt.alpha(ramp[2], 0.45))
		draw_rect(Rect2(o * PX, sz * PX), ramp[3])


## M124.6: SOURCE: the lines being run, their words redrawn bright by the line's light (not under
## a folded block), and the breakpoints' red gutter dots.
func _draw_code() -> void:
	if light.biome != "source":
		return
	for i in light.code.size():
		var k := minf(1.0, light.line_k[i])
		if k < 0.1:
			continue
		var l: Dictionary = light.code[i]
		var ly := float(l["y"])
		for q: Array in l["words"]:
			var at := Vector2(float(q[0]), ly)
			if light.under_block(at):
				continue
			var col: Array = KitArt.ramp(String(q[2]))
			draw_rect(Rect2(at * PX, Vector2(float(q[1]), 2) * PX), KitArt.alpha(col[3], k))
			draw_rect(Rect2(at * PX, Vector2(float(q[1]), 1) * PX), KitArt.alpha(col[4], k))
	var red := KitArt.ramp("red")
	for b: int in light.breaks:
		var y := float(light.code[b]["y"])
		draw_rect(Rect2(Vector2(19, y - 1) * PX, Vector2(4, 4) * PX), red[3])
		draw_rect(Rect2(Vector2(20, y - 1) * PX, Vector2(2, 1) * PX), red[4])


## M124: the halos RoomLight gathered: three flat rings each, added over what is there.
func _draw_glow() -> void:
	if light == null or not visible:
		return
	for h: Array in light.halos:
		var r := int(h[1])
		var col: Color = h[2]
		var hole := int(h[4]) if h.size() > 4 else 0   # M149: a shot's halo leaves its sprite alone
		var tex := KitArt.tex_of("halo|%d|%s|%d" % [r, col.to_html(), hole], func() -> KitBuf: return halo(r, col, hole))
		var at := (Vector2(h[0]) - Vector2(r, r)).round()
		_glow.draw_texture_rect(tex, Rect2(at * PX, tex.get_size() * PX), false, Color(1, 1, 1, clampf(float(h[3]), 0.0, 1.0)))


## M124: a halo of radius `r` in `col`: three flat discs (alpha 0.10, then 0.23, then 0.41 at the
## middle), to be added. M149: none within `hole` art px of the middle (a shot's sprite).
static func halo(r: int, col: Color, hole := 0) -> KitBuf:
	var g := KitBuf.new(2 * r + 1, 2 * r + 1)
	for y in 2 * r + 1:
		for x in 2 * r + 1:
			var d := Vector2(x - r, y - r).length()
			if d > r + 0.5 or (hole > 0 and d <= hole + 0.5):
				continue
			var a := 0.10
			if d <= r * 0.64 + 0.5:
				a += 0.13
			if d <= r * 0.34 + 0.5:
				a += 0.18
			g.put(x, y, KitArt.alpha(col, a))
	return g


## M115: the BOOT SECTOR's two key traces, under the KEYS plate: dim 1 px while its key is out; lit
## (KitBoot.trace_ramp: a 3 px body, a glow either side, a bright core) once it is taken, running
## from its wing's door to the gate over WIRE_MS, then a bright pulse runs along it every 1.6 s.
## Under reduce_flashing: lit at once, no pulse.
func _draw_key_wires(now: int) -> void:
	var plain := SaveGame.reduce_flashing()
	for side: String in ["w", "e"]:
		if not key_paths.has(side):
			continue
		var pts: Array[Vector2i] = key_paths[side]
		if not key_wires.has(side):
			var dim := KitBoot.trace_dim()
			for p in pts:
				draw_rect(Rect2(Vector2(p) * PX, Vector2(PX, PX)), dim)
			continue
		var at := int(key_wires[side])
		var u := 1.0 if at == 0 or plain else clampf((now - at) / float(WIRE_MS), 0.0, 1.0)
		if u < 1.0:
			_hot = true
		var n := roundi(pts.size() * u)
		var c := KitBoot.trace_ramp(side)
		for i in range(n, pts.size()):
			draw_rect(Rect2(Vector2(pts[i]) * PX, Vector2(PX, PX)), KitBoot.trace_dim())
		for i in n:
			draw_rect(Rect2((Vector2(pts[i]) - Vector2(2, 2)) * PX, Vector2(5, 5) * PX), c[0])
		for i in n:
			draw_rect(Rect2((Vector2(pts[i]) - Vector2(1, 1)) * PX, Vector2(3, 3) * PX), c[1])
		for i in n:
			draw_rect(Rect2(Vector2(pts[i]) * PX, Vector2(PX, PX)), c[2])
		if n > 0 and u < 1.0:
			draw_rect(Rect2((Vector2(pts[n - 1]) - Vector2(1, 1)) * PX, Vector2(3, 3) * PX), Color.WHITE)
		elif not plain:
			var ph := posmod(now, 1600) / 1600.0
			if ph < 0.6:
				var j := clampi(int(ph / 0.6 * pts.size()), 0, pts.size() - 1)
				draw_rect(Rect2((Vector2(pts[j]) - Vector2(1, 1)) * PX, Vector2(3, 3) * PX), Color.WHITE)
			_hot = true


## M85: where the armory door's key plate stands (art px, its top-left): on the floor, centred in
## front of the door.
func key_plate_at(side: String, plate: Vector2i) -> Vector2:
	var f := door_front(side)
	var dir: Vector2i = -Stage.DIRS[side]
	var c := f + dir * (8 if dir.y != 0 else 14)
	return Vector2(c.x - plate.x / 2, c.y - (0 if dir.y > 0 else plate.y))


## M71c: the door that just opened, its plate sliding into the wall over the open door.
func _draw_opening(side: String, door_at: Vector2, now: int) -> void:
	var began: int = _opening[side][0]
	var was: String = _opening[side][1]
	var u := (now - began) / float(OPEN_MS)
	if u >= 1.0:
		_opening.erase(side)
		return
	var tex := KitArt.tex_of("door|%s|%s" % [side, was], func() -> KitBuf: return KitArt.door(side, was))
	var size := tex.get_size()
	var cut := Vector2(roundf(size.x * u), roundf(size.y * u))
	var src := Rect2(Vector2.ZERO, size)
	var at := door_at
	match side:
		"n":
			src = Rect2(0, cut.y, size.x, size.y - cut.y)
		"s":
			src = Rect2(0, 0, size.x, size.y - cut.y)
			at.y += cut.y
		"w":
			src = Rect2(cut.x, 0, size.x - cut.x, size.y)
		_:
			src = Rect2(0, 0, size.x - cut.x, size.y)
			at.x += cut.x
	draw_texture_rect_region(tex, Rect2(at * PX, src.size * PX), src)


## M71c: the tiles torn: a few bands of the room slide sideways by whole art pixels and bad
## pixels crackle on the floor. KitArt.hash3 on the clock picks them: no stream.
func _draw_glitch(now: int) -> void:
	var size := _tex.get_size()
	var k := int(now / 45.0)
	for i in 7:
		var h := KitArt.hash3(i, k, 61)
		var y := 34 + h % int(size.y - 60)
		var bh := 3 + (h >> 8) % 8
		var dx := ((h >> 12) % 9 - 4) * 2
		if dx == 0:
			dx = 3
		draw_texture_rect_region(_tex, Rect2(Vector2(dx, y) * PX, Vector2(size.x, bh) * PX), Rect2(0, y, size.x, bh))
	for i in 22:
		var h2 := KitArt.hash3(i, k, 62)
		var p := Vector2(18 + h2 % int(size.x - 40), 36 + (h2 >> 10) % int(size.y - 60))
		draw_rect(Rect2(p * PX, Vector2(2 + (h2 >> 20) % 3, 1 + (h2 >> 24) % 2) * PX), KitStage.glitch_color(h2 >> 4))
