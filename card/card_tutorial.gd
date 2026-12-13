class_name CardTutorial
extends Node2D
## M117 (mockup v35; replaces M86's three rooms): the first-run tutorial, six hand-built rooms in
## a row (no generation: stage() is a fixed layout), taught by SYSOP from the bezel edge, one short
## line at a time, with the player's own keys (M114). Each lesson room starts powered down and the
## lesson is the power: doing what SYSOP asks lights the room (RoomLight.lesson) and a lit door is
## open, the run's rule ("light is current") learned in the first minute.
##   1 POWER ON      walk (the steps power the room), then dash: a FIREWALL beam across the room
##                   lets a dash through (its invulnerability) and bounces a walk back.
##   2 FIRST MODULE  GRAPPLE through the usual offer (E takes it); a GAP across the floor is
##                   crossed by grappling to the far wall. A bridge lights up behind the player.
##   3 LINKS         three more modules (MODULES_3: Infinite ammo, Crates, Auto-fire), so no
##                   touching pair snaps; the swap is shown, the first snap is told (M89.4).
##   4 FIRST FIGHT   three stage-1 commons with the four modules.
##   5 WORKSHOP      no fight: a free core (a module goes up to V1.0), then SYSOP's antenna: drop
##                   a module on SYSOP, it is recompiled into 3; taking one opens the door.
##   6 MINI-BOSS     INSTALLER.EXE (InstallerBoss), slow and loudly telegraphed. The tutorial's
##                   run keeps the player at one heart (WorldRules.hp_floor): it cannot kill.
## Its east wall is the way out: into the real run (a first PLAY), or back to the hub (its
## TUTORIAL folder), fresh either way: CardGame leaves the tutorial by reloading the scene.
## Hold Enter to skip, from any room. Ending or skipping marks the save (CardProfile).
## The host (CardGame) calls on_room / on_cleared / doors / bump / tick / allows_recompile; this
## node draws the skip hint, and its Marks child (in the world) the firewall and the gap.

signal finished(skipped: bool)

## Steps, in order.
enum { WALK, DASH, TO_ROOM2, GRAPPLE, GAP, TO_ROOM3, AUTO, SWAP, SNAP, TO_ROOM4, FIGHT, TO_ROOM5,
	CORE, RECOMPILE, TAKE, TO_ROOM6, BOSS, OUT, DONE }

## The rooms (StageRoom.index).
const POWER := 0
const MODULE := 1
const LINKS := 2
const FIGHT_ROOM := 3
const WORKSHOP := 4
const BOSS_ROOM := 5
const ROOMS := 6

const MODULE_1 := "grapple"
const MODULE_2 := "auto_fire"           ## the last of room 3's three (the one SYSOP tells to move)
## M89.4: room 3's modules, in the order given (each fills the first free bay).
const MODULES_3: Array[String] = ["infinite_ammo", "crates", "auto_fire"]
const WALK_TILES := 4.0                  ## tiles walked before the dash is taught
const HOLD_SKIP := 1.0                   ## real seconds Enter is held to skip
const SNAP_WAIT := 1.5                   ## real seconds after the slot: the lines come even if no snap was heard
const FOES: Array[String] = ["beetle", "beetle", "spy"]
const BOSS_ID := "installer"
const BEAM_AT := 0.68                    ## the firewall: this share across room 1's floor
const BEAM_HALF := 9.0                   ## world px either side of its line a body counts as in it
const GAP_HALF := 1.5                    ## room 2's gap: tiles either side of the floor's middle
const BRIDGE_HALF := 1.0                 ## the bridge's half height, tiles, on the door row
const POWER_RATE := 1.4                  ## the room's light eases to its lesson this fast (1/s)
const LIT_FLOOR := 0.25                  ## a lesson room's power before its lesson
const BUMP_MS := 2500                    ## a barrier's line again no sooner than this
## M117.1 (owner 2026-12-13: "mascot text could be on the screen ... somewhere you see it directly"):
## SYSOP's line is also shown on the room, top middle, at twice the pixel size on a dark plate.
const BANNER_SCALE := 2.0
const CHART_TOP := 100                   ## art px: the link chart, right side, under the banner
const HINT_IDLE := 1.5                   ## M117.2: s without a move or a click before the hint shows
const FACE_GAP := 4                      ## art px between SYSOP and the banner's plate
const BANNER_W := 200                    ## art px a banner line may take (before the scale)
const BANNER_TOP := 36                   ## art px under the room's top edge (just under the north wall)
const BANNER_LOW := 40                   ## the boss room: its bottom this far over the room's bottom (the boss walks the top)
const BANNER_FADE := 0.15                ## s it fades in

## The lines (SYSOP's voice: short, upper case).
const L_WALK := "%s TO MOVE. YOUR STEPS POWER THE ROOM."   ## M87: the move keys as printed on the player's layout (walk_line)
## M114: a "{key:<action>}" token is the player's own key (InputSetup.expand_caps), read as said.
const L_DASH := "A FIREWALL. DASH THROUGH IT: {key:dash}."
const L_BEAM := "WALKING WON'T DO. DASH: {key:dash} OR RIGHT CLICK."
const L_BEAM_OK := "MID-DASH, NOTHING HITS YOU."
const L_DOOR := "DOOR'S OPEN. NEXT ROOM."
const L_GRAPPLE := "A MODULE! WALK TO IT, PRESS {key:interact}."
const L_GRAPPLE_IN := "GRAPPLE TOOK THE DASH KEY. CROSS THE GAP."
const L_GAP := L_GAP_POST
const L_GAP_FIRST := "A GAP. TAKE THE MODULE FIRST."
const L_AUTO := "THREE MODULES. GRAB THEM ALL."
const L_MORE := "NEXT ONE. {key:interact} AGAIN."
## M117.2 (owner: "modules have edges ... matching colour creates a passive link", with a chart).
const L_SWAP_1 := "MODULES HAVE EDGES. WHEN TWO EDGES MATCH IN COLOUR, THEY LINK."
const L_SWAP_2 := "DRAG AUTO-FIRE UNDER INFINITE AMMO: CYAN MEETS CYAN."
const L_SNAP_1 := "LINKED! A LINK IS A PASSIVE BOOST: ITS COLOUR IS ITS POWER."
const L_SNAP_2 := "CYAN IS FIRE RATE, RED IS DAMAGE... SEE THE CHART."
const L_GAP_POST := "HOOK THAT POST: AIM AT IT, {key:dash}."
const L_REROLL := "SEE ME GLOW GOLD? A REROLL IS READY: DROP A MODULE ON ME."
const L_FIGHT := "BUGS. LET THE MODULES WORK."
const L_CLEAN := "CLEAN. EVERY KILL POWERS SOMETHING."
const L_CORE := "A FREE CORE. WALK ONTO IT."
const L_CORE_IN := "V0.1 TO V1.0. STRONGER, SAME JOB."
const L_RECOMPILE := L_REROLL
const L_TAKE := "ONE NEW MODULE. THE DOOR'S OPEN."
const L_BOSS_1 := "SOMETHING BIG. WATCH IT FIRST."
const L_BOSS_2 := "ITS BAR FILLS, THEN IT FIRES."
const L_OUT := "INSTALL FAILED. NICE WORK."
const L_TO_RUN := "THE REAL RUN IS THROUGH THERE."
const L_TO_HUB := "THAT DOOR GOES BACK TO MY DESK."
const L_EMPTY := "THE REAL BUILD STARTS EMPTY."
const L_SHUT := "NOT YET. BUGS FIRST."
const HINT := "HOLD ENTER: SKIP TUTORIAL"

var game: CardGame
var step := WALK
var walked := 0.0                        ## world px walked in room 1
var beam_crossed := false
var gap_crossed := false
var done := false
var skipped := false
var to_hub := false                      ## the way out leads back to the hub (CardGame sets it)
var _wait_release := false   ## M87: Enter closed the controls card; the skip waits until it is let go
var said: Array[String] = []             ## every line said, in order (tests)
var marks: Node2D                        ## the firewall and the gap, in the world
var banner: Node2D                       ## M117.1: SYSOP's line on the room
var banner_line := ""                    ## what the banner shows ("" none)
var guide: Node2D                        ## M117.2: the hints (an arrow, a dashed aim, the card's bays) and the link chart
var idle := 0.0                          ## s since the player last moved or clicked (or the step changed)
var _idle_step := -1
var _idle_at := Vector2.INF
var _banner_t := 0.0
var _queue: Array[String] = []
var _last := Vector2.INF
var _hold := 0.0
var _snap_heard := false
var _slot_at := -1
var _bump_at := -BUMP_MS
var _cores := 0
var _recompiles := 0
var _power := 0.0


## The tutorial's map: six rooms in a row on a 6 x 1 grid, the start (room 1) in the west. Room 4
## holds FOES on fixed tiles, room 6 the boss; room 6's east wall is the way out (its exit_side, a
## door to no room). Built for the run's room size (StageRoom.cols / rows).
static func stage() -> Stage:
	var s := Stage.new()
	s.grid = Vector2i(ROOMS, 1)
	s.stage_no = 0
	for i in ROOMS:
		var r := StageRoom.new()
		r.index = i
		r.stage_no = 0
		r.cell = Vector2i(i, 0)
		r.kind = StageRoom.START if i == 0 else StageRoom.NORMAL
		r.salt = 1201 + i * 77
		r.depth = i
		s.rooms.append(r)
	for i in ROOMS - 1:
		s.rooms[i].doors["e"] = i + 1
		s.rooms[i + 1].doors["w"] = i
		s.links.append([i, i + 1])
	var cols := StageRoom.cols
	var rows := StageRoom.rows
	var mid := StageRoom.door_row()
	# M117.2 (owner: "no wall to grab on the other side"): a post past the gap for the hook.
	s.rooms[MODULE].blocks.append([post_col(), mid - 1, 2, 3])
	var fight := s.rooms[FIGHT_ROOM]
	fight.blocks.append([cols / 2 - 2, 4, 3, 2])   # one block for cover, off the lanes
	var spots: Array[Vector2i] = [Vector2i(cols / 2 + 3, 5), Vector2i(cols / 2 + 3, rows - 5), Vector2i(cols - 9, mid)]
	for i in FOES.size():
		fight.spawns.append([FOES[i], spots[i].x, spots[i].y])
	var arena := s.rooms[BOSS_ROOM]
	arena.spawns.append([BOSS_ID, cols / 2, 5])
	arena.exit_side = "e"
	for i: int in [POWER, LINKS, WORKSHOP]:
		s.rooms[i].props = StageGen.cluster("tl")   # clear of the skip hint (bottom right) and the ledge (bottom left)
	s.start = 0
	s.exit = BOSS_ROOM
	return s


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	process_mode = Node.PROCESS_MODE_ALWAYS
	EventBus.player_dashed.connect(_on_dashed)
	if game != null:
		game.card.slotted.connect(_on_slotted)
		game.tower.snapped.connect(_on_snapped)
		RunState.rules.hp_floor = 1   # the tutorial cannot end a first run (RunState.reset makes new rules)
		marks = Node2D.new()
		marks.name = "TutorialMarks"
		marks.z_index = -5
		marks.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		marks.draw.connect(_draw_marks)
		game.world.add_child(marks)
		banner = Node2D.new()
		banner.name = "TutorialBanner"
		banner.z_index = 46
		banner.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		banner.position = Vector2(game.room_at.x + StageRoom.art_size().x / 2.0, game.room_at.y + BANNER_TOP)
		banner.draw.connect(_draw_banner)
		game._ui.add_child(banner)
		guide = Node2D.new()
		guide.name = "TutorialGuide"
		guide.z_index = 46
		guide.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		guide.position = Vector2(game.room_at)
		guide.draw.connect(_draw_guide)
		game._ui.add_child(guide)


func _exit_tree() -> void:
	if is_instance_valid(marks):
		marks.queue_free()
	if is_instance_valid(banner):
		banner.queue_free()
	if is_instance_valid(guide):
		guide.queue_free()


## Queues a line: SYSOP says it once the line before it is gone. M114: its key tokens as the
## player's keys.
func say(line: String) -> void:
	_queue.append(InputSetup.expand_caps(line))
	_pump()


func _pump() -> void:
	if _queue.is_empty() or game == null or game.perch.line != "":
		return
	var line: String = _queue.pop_front()
	said.append(line)
	game.perch.say(line, KitArt.BLOB_HAPPY)


## Now and nothing queued before it.
func _say_now(line: String) -> void:
	_queue.clear()
	game.perch.line = ""
	say(line)


## M87 review: the walk line names the move keys printed on the player's keyboard (ZQSD on AZERTY, as
## the controls card), "WASD" on QWERTY and headless.
static func walk_line() -> String:
	var keys := ""
	for pair: Array in [[&"move_up", "W"], [&"move_left", "A"], [&"move_down", "S"], [&"move_right", "D"]]:
		var k := InputSetup.key_label(pair[0])
		keys += (k if k.length() == 1 else String(pair[1])).to_upper()
	return L_WALK % keys


## The firewall's line (world px x) and room 2's gap (world px, its west and east edges).
static func beam_x() -> float:
	var f := StageRoom.floor_rect()
	return roundf(f.position.x + f.size.x * BEAM_AT)


static func gap_span() -> Vector2:
	var mid := StageRoom.floor_rect().get_center().x
	return Vector2(mid - GAP_HALF * Tuning.TILE, mid + GAP_HALF * Tuning.TILE)


static func bridge_span() -> Vector2:
	var y := StageRoom.tile_center(0, StageRoom.door_row()).y
	return Vector2(y - BRIDGE_HALF * Tuning.TILE, y + BRIDGE_HALF * Tuning.TILE)


## The doors of room `r` as the tutorial stands: the way on stays shut until its step is done.
func doors(r: StageRoom) -> void:
	if _shut(r.index):
		game.room_view.set_door("e", "locked")


func _shut(index: int) -> bool:
	match index:
		POWER:
			return step < TO_ROOM2
		MODULE:
			return step < TO_ROOM3
		LINKS:
			return step < TO_ROOM4
		FIGHT_ROOM:
			return step < TO_ROOM5
		WORKSHOP:
			return step < TO_ROOM6
		BOSS_ROOM:
			return step < OUT
	return false


## A shut door was pushed: true when it is the tutorial's (its line).
func bump(_side: String) -> bool:
	var line := L_SHUT
	match step:
		WALK:
			line = walk_line()
		DASH:
			line = L_DASH
		GRAPPLE:
			line = L_GRAPPLE
		GAP:
			line = L_GAP
		AUTO:
			line = L_MORE
		SWAP:
			line = L_SWAP_2
		SNAP:
			return true   # the lines are on their way
		CORE:
			line = L_CORE
		RECOMPILE:
			line = L_RECOMPILE
		TAKE:
			return true   # the game said "TAKE ONE"
	line = InputSetup.expand_caps(line)
	if game.perch.line != line and not line in _queue:
		say(line)
	return true


func _open() -> void:
	game.room_view.set_door("e", "open", true)


## A room was entered.
func on_room(r: StageRoom) -> void:
	_queue.clear()
	_power = _target(r.index)
	_light()
	match r.index:
		POWER:
			if step == WALK:
				say(walk_line())
		MODULE:
			if step < GRAPPLE:
				step = GRAPPLE
				game.call(&"_show_offer", {"id": MODULE_1, "flavour": "plain", "line": ""})
				say(L_GRAPPLE)
			elif step == GAP:
				say(L_GAP)
		LINKS:
			if step <= AUTO and _next_module() != "":
				var first := step < AUTO
				step = AUTO
				_offer_next()
				say(L_AUTO if first else L_MORE)
		FIGHT_ROOM:
			if step < FIGHT:
				step = FIGHT
				say(L_FIGHT)
		WORKSHOP:
			if step < CORE:
				step = CORE
				_cores = game.cores_taken
				game.drop_core(StageRoom.middle() + Vector2(0, -Tuning.TILE))
				say(L_CORE)
			elif step == RECOMPILE:
				say(L_RECOMPILE)
		BOSS_ROOM:
			if step < BOSS:
				step = BOSS
				say(L_BOSS_1)
				say(L_BOSS_2)
			elif step >= OUT:
				say(L_TO_HUB if to_hub else L_EMPTY)


## Room `r`'s fight is over (the host offers nothing in the tutorial).
func on_cleared(r: StageRoom) -> void:
	if r.index == FIGHT_ROOM and step == FIGHT:
		step = TO_ROOM5
		_open()
		_say_now(L_CLEAN)
		say(L_DOOR)
	elif r.index == BOSS_ROOM and step == BOSS:
		step = OUT
		_open()
		_say_now(L_OUT)
		if to_hub:
			say(L_TO_HUB)
		else:
			say(L_TO_RUN)
			say(L_EMPTY)


## SYSOP recompiles in the workshop only, once its core is in.
func allows_recompile() -> bool:
	return step == RECOMPILE and game != null and game.current == WORKSHOP


func _on_dashed() -> void:
	pass   # the dash is taught by the firewall (tick)


## M89.4: the next of room 3's modules not on the card yet ("" all are).
func _next_module() -> String:
	for id in MODULES_3:
		if not game.card.has(id):
			return id
	return ""


func _offer_next() -> void:
	var id := _next_module()
	if id != "":
		game.call(&"_show_offer", {"id": id, "flavour": "plain", "line": ""})


func _on_slotted(_index: int, id: String) -> void:
	if id == MODULE_1 and step == GRAPPLE:
		step = GAP
		_say_now(L_GRAPPLE_IN)
		say(L_GAP)
	elif id in MODULES_3 and step == AUTO:
		_queue.clear()
		if _next_module() != "":
			_offer_next.call_deferred()   # after take_offer clears the one just taken
			say(L_MORE)
			return
		step = SWAP
		if game.card.combos().is_empty():
			say(L_SWAP_1)
			say(L_SWAP_2)
	elif (step == TAKE or (step == RECOMPILE and game.recompiles > _recompiles)) and game.current == WORKSHOP:
		step = TO_ROOM6
		_open()
		_say_now(L_TAKE)


func _on_snapped(_gap: int) -> void:
	if step == SWAP or step == SNAP:
		_snap_heard = true


## The snap is told: the two lines, then the door.
func _after_snap() -> void:
	step = TO_ROOM4
	say(L_SNAP_1)
	say(L_SNAP_2)
	if game.current == LINKS:
		_open()


## The run's frame (the host's physics step, while the tutorial's room plays).
func tick() -> void:
	if done or game == null or not is_instance_valid(game.player):
		return
	var p := game.player.global_position
	match game.current:
		POWER:
			if step == WALK and _last != Vector2.INF:
				walked += p.distance_to(_last)
				if walked >= WALK_TILES * Tuning.TILE:
					step = DASH
					say(L_DASH)
			if not beam_crossed:
				_firewall(p)
		MODULE:
			if not gap_crossed:
				_gap(p)
			else:
				_bridge(p)
		WORKSHOP:
			if step == CORE and game.cores_taken > _cores:
				step = RECOMPILE
				_say_now(L_CORE_IN)
				say(L_RECOMPILE)
				_recompiles = game.recompiles
			elif step == RECOMPILE and game.recompiles > _recompiles:
				step = TAKE
				_queue.clear()   # the game says "RECOMPILED! TAKE ONE."
	_last = game.player.global_position
	# M89.4: a pair touches (the player swapped one in): the snap is told once it was heard (or after
	# SNAP_WAIT if no sound came).
	if step == SWAP and not game.card.combos().is_empty():
		step = SNAP
		_queue.clear()
		game.perch.line = ""
		_slot_at = Time.get_ticks_msec()
	if step == SNAP and (_snap_heard or Time.get_ticks_msec() - _slot_at >= int(SNAP_WAIT * 1000.0)):
		_after_snap()
	_light()
	if is_instance_valid(marks):
		marks.queue_redraw()


## The firewall: a dash goes through it (and opens the door); a walk is put back on its side.
func _firewall(p: Vector2) -> void:
	var x := beam_x()
	var dashing := _dashing()
	if dashing and p.x > x + BEAM_HALF:
		beam_crossed = true
		step = TO_ROOM2
		_open()
		_say_now(L_BEAM_OK)
		say(L_DOOR)
		return
	if p.x > x - BEAM_HALF and not dashing:
		_hold_back(x - BEAM_HALF - 1.0, L_BEAM)


## Room 2's gap: the grapple's zip to a wall crosses it; anything else is put back on the west side.
func _gap(p: Vector2) -> void:
	var span := gap_span()
	var zip := _zipping()
	if p.x > span.y and (zip or _last.x >= span.y):
		gap_crossed = true
		step = TO_ROOM3
		_open()
		say(L_DOOR)
		return
	if p.x > span.x and not zip:
		_hold_back(span.x - 1.0, L_GAP if game.card.has(MODULE_1) else L_GAP_FIRST)


## Once crossed, the gap has a bridge on the door row: off it the gap still holds the player back.
func _bridge(p: Vector2) -> void:
	var span := gap_span()
	var b := bridge_span()
	if p.x <= span.x or p.x >= span.y or (p.y >= b.x and p.y <= b.y) or _zipping():
		return
	var back := _last if _last != Vector2.INF else Vector2(span.x - 1.0, p.y)
	game.player.global_position = back
	game.player.velocity = Vector2.ZERO


func _hold_back(x: float, line: String) -> void:
	game.player.global_position.x = x
	game.player.velocity.x = minf(0.0, game.player.velocity.x)
	var now := Time.get_ticks_msec()
	if now - _bump_at >= BUMP_MS:
		_bump_at = now
		var l := InputSetup.expand_caps(line)
		if game.perch.line != l and not l in _queue:
			say(l)


func _dashing() -> bool:
	var m := Component.find(game.player, Mover) as Mover
	return m != null and m.is_dashing()


func _zipping() -> bool:
	var m := game.card.module(MODULE_1)
	if m == null:
		return false
	var h: Variant = m.get(&"hook")
	return h != null and is_instance_valid(h) and h is GrappleHook and (h as GrappleHook).phase == "zip"


## 0..1: how far the lesson of room `index` is done (-1: not a lesson room; it lights as the run's).
func _target(index: int) -> float:
	match index:
		POWER:
			if beam_crossed:
				return 1.0
			return lerpf(LIT_FLOOR, 0.7, clampf(walked / (WALK_TILES * Tuning.TILE), 0.0, 1.0))
		MODULE:
			return 1.0 if gap_crossed else (0.5 if step >= GAP else LIT_FLOOR)
		LINKS:
			if step >= TO_ROOM4:
				return 1.0
			var held := 0
			for id in MODULES_3:
				held += int(game.card.has(id))
			return LIT_FLOOR + (0.7 - LIT_FLOOR) * held / MODULES_3.size()
		WORKSHOP:
			return 1.0 if step >= TO_ROOM6 else (0.65 if step >= RECOMPILE else LIT_FLOOR)
	return -1.0


func _light() -> void:
	var light := game.room_view.light if game != null and game.room_view != null else null
	if light == null:
		return
	var want := _target(game.current)
	if want < 0.0:
		light.lesson = -1.0
		return
	_power = move_toward(_power, want, POWER_RATE / Engine.physics_ticks_per_second)
	light.lesson = _power


## The way out was taken (or the skip held): the save is marked and the host leaves.
func finish(skip := false) -> void:
	if done:
		return
	done = true
	skipped = skip
	step = DONE
	CardProfile.mark_tutorial_done()
	finished.emit(skip)


func _process(delta: float) -> void:
	if done:
		return
	_pump()
	_banner_tick(delta)
	_guide_tick(delta)
	var held := Input.is_physical_key_pressed(KEY_ENTER) or Input.is_physical_key_pressed(KEY_KP_ENTER)
	# M87: Enter closes the controls card over room 1: no skip while it is up, nor until Enter is let go.
	if game != null and is_instance_valid(game.controls):
		_wait_release = true
	if _wait_release:
		_wait_release = held
		held = false
	var was := _hold
	_hold = minf(HOLD_SKIP, _hold + delta) if held and not Input.is_key_pressed(KEY_ALT) else 0.0
	if _hold != was:
		queue_redraw()
	if _hold >= HOLD_SKIP:
		finish(true)


## The skip hint at the floor's bottom right (the node's origin is its top-right corner), a bar filling while Enter is held (no blink).
func _draw() -> void:
	var fill := int(roundf(_hold / HOLD_SKIP * 10.0))
	var tex := KitArt.tex_of("tut_hint|%d" % fill, func() -> KitBuf: return hint_art(fill))
	draw_texture(tex, Vector2(-tex.get_width(), 0))


static func hint_art(fill: int) -> KitBuf:
	var w := KitArt.text_width(HINT) + 10
	var b := KitBuf.new(w, 15)
	b.tint(0, 0, w, 15, KitArt.SHADE)
	KitArt.text(b, HINT, 5, 3, KitArt.c("bone", 4))
	if fill > 0:
		b.rect(5, 12, (w - 10) * fill / 10, 1, KitArt.c("gold", 4))
	return b


# --- the marks: room 1's firewall, room 2's gap (world px, whole art px) --------------------------

func _draw_marks() -> void:
	if game == null:
		return
	var f := StageRoom.floor_rect()
	var px := CardGame.WORLD_PX
	var calm := SaveGame.reduce_flashing()
	var k := 0 if calm else int(RunState.real_time() * 8.0)
	match game.current:
		POWER:
			var x := beam_x()
			var grey := KitArt.ramp("grey")
			# The two emitters, top and bottom, stay; the beam goes dark once crossed.
			for y: float in [f.position.y, f.end.y - 3.0 * px]:
				marks.draw_rect(Rect2(x - 2.0 * px, y, 4.0 * px, 3.0 * px), KitArt.ink())
				marks.draw_rect(Rect2(x - px, y + px, 2.0 * px, px), grey[2] if beam_crossed else KitArt.c("red", 3))
			if beam_crossed:
				return
			var red := KitArt.ramp("red")
			var top := f.position.y + 3.0 * px
			var h := f.size.y - 6.0 * px
			marks.draw_rect(Rect2(x - 6.0 * px, top, 12.0 * px, h), red[2] * Color(1, 1, 1, 0.14))
			marks.draw_rect(Rect2(x - 3.0 * px, top, 6.0 * px, h), red[3] * Color(1, 1, 1, 0.28))
			marks.draw_rect(Rect2(x - px, top, 2.0 * px, h), red[4] if k % 2 == 0 else red[3])
			# Scan lines running down it: the curtain is live.
			for j in 6:
				var yy := top + fmod(float(k * 3 + j * 37) * px, h)
				marks.draw_rect(Rect2(x - 3.0 * px, roundf(yy / px) * px, 6.0 * px, px), red[3] * Color(1, 1, 1, 0.55))
			# Sparks climbing the beam.
			for i in 4:
				var y2 := top + fmod(float(k * 7 + i * 61) * px, h)
				marks.draw_rect(Rect2(x - px, roundf(y2 / px) * px, 2.0 * px, px), KitArt.WHITE)
		MODULE:
			var span := gap_span()
			var ink := KitArt.ink()
			var edge := KitArt.c("grey", 1)
			marks.draw_rect(Rect2(span.x, f.position.y, span.y - span.x, f.size.y), ink)
			marks.draw_rect(Rect2(span.x, f.position.y, px, f.size.y), edge)
			marks.draw_rect(Rect2(span.y - px, f.position.y, px, f.size.y), edge)
			if gap_crossed:
				var b := bridge_span()
				var cy := KitArt.ramp("cyan")
				marks.draw_rect(Rect2(span.x, b.x, span.y - span.x, b.y - b.x), KitArt.c("grey", 2))
				marks.draw_rect(Rect2(span.x, b.x, span.y - span.x, px), cy[3])
				marks.draw_rect(Rect2(span.x, b.y - px, span.y - span.x, px), cy[3])


# --- M117.1: the banner, SYSOP's line on the room ---------------------------------------------------

func _banner_tick(delta: float) -> void:
	if not is_instance_valid(banner) or game == null or game.perch == null:
		return
	var now := game.perch.spoken()
	if now != banner_line:
		banner_line = now
		_banner_t = 0.0
		banner.queue_redraw()
	elif banner_line != "" and _banner_t < BANNER_FADE:
		_banner_t = minf(BANNER_FADE, _banner_t + delta)
		banner.queue_redraw()


func _draw_banner() -> void:
	if banner_line == "":
		return
	var line := banner_line
	var tex := KitArt.tex_of("tut_banner|" + line, func() -> KitBuf: return banner_art(line))
	var size := tex.get_size() * BANNER_SCALE
	var face := face_shown()
	var lead := (KitSysop.W + FACE_GAP) if face else 0
	var y := 0.0
	if banner_low():
		y = StageRoom.art_size().y - BANNER_LOW - BANNER_TOP - maxf(size.y, KitSysop.H)
	var a := 1.0 if SaveGame.reduce_flashing() else clampf(_banner_t / BANNER_FADE, 0.0, 1.0)
	var x := -roundf((size.x + lead) / 2.0 / BANNER_SCALE) * BANNER_SCALE + lead
	banner.draw_texture_rect(tex, Rect2(Vector2(x, y), size), false, Color(1, 1, 1, a))
	if face:
		# M117.2 (owner: "mascot icon could be next to big text"): SYSOP talks beside its line.
		var f := int(RunState.real_time() * 8.0) % 4
		var calm := SaveGame.reduce_flashing()
		var mood := "happy" if calm or f % 2 == 0 else "surprised"
		var body := KitArt.tex_of("tut_sysop|%s|%d|%d" % [mood, f, int(calm)], func() -> KitBuf: return KitSysop.body(mood, "", 0, f, calm, 0))
		banner.draw_texture(body, Vector2(x - lead, y + roundf((size.y - KitSysop.H) / 2.0)), Color(1, 1, 1, a))


## SYSOP sits beside the banner while it is hidden from its spot (every room but the workshop).
func face_shown() -> bool:
	return game == null or game.current != WORKSHOP


## The banner sits low in the boss room (it walks the top) and while a combo's plate shows at the top.
func banner_low() -> bool:
	if game == null:
		return false
	return game.current == BOSS_ROOM or (game.combo_banner != null and game.combo_banner.visible)


## The banner's art at 1x: the line in mint, wrapped to BANNER_W, an ink outline, on a dark plate with
## a mint rim.
static func banner_art(line: String) -> KitBuf:
	var rows := Perch.pages(line, BANNER_W)
	if rows.size() > 1:
		# Balanced rows: no lone word on the last one.
		var even := ceili(float(KitArt.text_width(line)) / rows.size()) + 6
		while even < BANNER_W:
			var tried := Perch.pages(line, even)
			if tried.size() == rows.size():
				rows = tried
				break
			even += 4
	var text_w := 0
	for r in rows:
		text_w = maxi(text_w, KitArt.text_width(r))
	var w := text_w + 10
	var h := rows.size() * 10 + 6
	var b := KitBuf.new(w, h)
	var mint := KitArt.ramp("mint")
	b.rect(1, 0, w - 2, h, KitArt.ink()).rect(0, 1, w, h - 2, KitArt.ink())
	b.rect(1, 1, w - 2, 1, mint[1]).rect(1, h - 2, w - 2, 1, mint[1])
	for i in rows.size():
		var r: String = rows[i]
		KitArt.text(b, r, (w - KitArt.text_width(r)) / 2, 3 + i * 10, mint[4])
	return b


# --- M117.2: the hints and the link chart -----------------------------------------------------------

func _guide_tick(delta: float) -> void:
	if not is_instance_valid(guide) or game == null or not is_instance_valid(game.player):
		return
	# SYSOP keeps its spot only in the workshop (its reroll); elsewhere it talks beside the banner.
	game.perch.visible = game.current == WORKSHOP
	var p := game.player.global_position
	var moved := _idle_at != Vector2.INF and p.distance_to(_idle_at) > 1.5
	var clicked := Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) or Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)
	if moved or clicked or step != _idle_step:
		idle = 0.0
		_idle_step = step
	else:
		idle += delta
	_idle_at = p
	guide.queue_redraw()


## What the hint points at now (art px from the room's top-left), or {} for nothing:
## {"at": Vector2} an arrow down onto a spot; {"aim": [from, to]} a dashed aim line too;
## {"drag": [from, to]} (frame px from the room) a chip's drag on the card; {"door": true}.
func hint() -> Dictionary:
	if game == null or idle < HINT_IDLE or done:
		return {}
	var w := func(v: Vector2) -> Vector2: return (v / CardGame.WORLD_PX).round()
	var room_open := not _shut(game.current) and game.current != BOSS_ROOM
	if room_open and step != OUT:
		return {"at": w.call(StageRoom.door_gap("e").get_center()) + Vector2(-14, -6)}
	match step:
		DASH:
			return {"at": Vector2(w.call(Vector2(beam_x(), game.player.global_position.y)))}
		GRAPPLE, AUTO:
			if not game.offer.is_empty():
				return {"at": w.call(game.offer_spot) + Vector2(0, -12)}
		GAP:
			if game.card.has(MODULE_1):
				var post: Vector2 = w.call(post_center())
				return {"at": post + Vector2(0, -26), "aim": [w.call(game.player.global_position), post]}
		SWAP:
			var from := _bay_mid(3)
			var to := _bay_mid(2)
			return {"drag": [from, to]}
		CORE:
			if not game.core.is_empty():
				return {"at": w.call(Vector2(game.core["spot"])) + Vector2(0, -14)}
		RECOMPILE:
			var r := game.perch_rect()
			return {"drag": [_bay_mid(0), r.get_center() - Vector2(game.room_at)]}
		TAKE:
			if not game.dropped.is_empty():
				return {"at": w.call(Vector2(game.dropped[0]["spot"])) + Vector2(0, -16)}
	return {}


## Bay `i`'s chip on the card, its middle (art px from the room's top-left).
func _bay_mid(i: int) -> Vector2:
	return game.tower.position + Tower.chip_rect(i).get_center() - Vector2(game.room_at)


## Room 2's hook post (2 x 3 tiles on the door row): its first column, one tile past the gap (the
## gap is the floor's middle, so it moves with the room's size).
static func post_col() -> int:
	return ceili(gap_span().y / Tuning.TILE) + 1


## Its middle (world px).
static func post_center() -> Vector2:
	var mid := StageRoom.door_row()
	return Vector2((post_col() + 1) * Tuning.TILE, (mid - 1 + 1.5) * Tuning.TILE)


func _draw_guide() -> void:
	if game == null:
		return
	if game.current == LINKS and step >= SWAP and step <= TO_ROOM4:
		_draw_chart()
	var h := hint()
	if h.is_empty():
		return
	var calm := SaveGame.reduce_flashing()
	var t := RunState.real_time()
	var gold := KitArt.ramp("gold")
	if h.has("aim"):
		var a: Vector2 = h["aim"][0]
		var b: Vector2 = h["aim"][1]
		var n := int(a.distance_to(b) / 6.0)
		var shift := 0.0 if calm else fmod(t * 3.0, 1.0)
		for i in n:
			var q := a.lerp(b, (i + shift) / maxf(n, 1))
			guide.draw_rect(Rect2(q.round() - Vector2(1, 1), Vector2(2, 2)), gold[3])
		_ring(b, 9.0 + (0.0 if calm else sin(t * TAU) * 1.5), gold[4])
	if h.has("drag"):
		var from: Vector2 = h["drag"][0]
		var to: Vector2 = h["drag"][1]
		var pulse: Color = KitArt.WHITE if calm or int(t * 4.0) % 2 == 0 else gold[4]
		for c: Vector2 in [from, to]:
			_brackets(c.round(), Vector2(18, 20), pulse)
		var n2 := int(from.distance_to(to) / 5.0)
		var sh := 0.0 if calm else fmod(t * 3.0, 1.0)
		for i in n2:
			var q2 := from.lerp(to, (i + sh) / maxf(n2, 1)) + Vector2(-14, 0)   # beside the chips, not over them
			guide.draw_rect(Rect2(q2.round() + Vector2(-6, 0), Vector2(3, 3)), KitArt.WHITE)
		var u := 0.6 if calm else fmod(t * 0.8, 1.0)
		var hand := from.lerp(to, ease(u, -2.0)).round()
		_arrow(hand + Vector2(0, -6), calm, t)
		return
	if h.has("at"):
		_arrow(h["at"], calm, t)


func _arrow(at: Vector2, calm: bool, t: float) -> void:
	var dip := 0.0 if calm else roundf(sin(t * TAU * 1.6) * 2.0)
	var tex := KitArt.tex_of("sysop_arrow|1", func() -> KitBuf: return KitSysop.arrow(true))
	var size := tex.get_size() * 2.0
	guide.draw_texture_rect(tex, Rect2((at - Vector2(size.x / 2.0, size.y) + Vector2(0, dip)).round(), size), false)


## Four corners, 2 px thick and 6 long, round a spot (`r` art px out each way).
func _brackets(c: Vector2, r: Vector2, col: Color) -> void:
	for sx: int in [-1, 1]:
		for sy: int in [-1, 1]:
			var k := c + Vector2(sx * r.x, sy * r.y)
			guide.draw_rect(Rect2(Vector2(k.x - (6 if sx > 0 else 0), k.y - (2 if sy > 0 else 0)), Vector2(6, 2)), col)
			guide.draw_rect(Rect2(Vector2(k.x - (2 if sx > 0 else 0), k.y - (6 if sy > 0 else 0)), Vector2(2, 6)), col)


func _ring(at: Vector2, r: float, col: Color) -> void:
	for i in 24:
		var q := at + Vector2.from_angle(TAU * i / 24.0) * r
		guide.draw_rect(Rect2(q.round(), Vector2(1, 1)), col)


## The link chart (room 3, from the swap on): two chips whose edges meet in one colour, and each
## colour's power (CardCombos.LINKS).
func _draw_chart() -> void:
	var tex := KitArt.tex_of("tut_chart", func() -> KitBuf: return chart_art())
	guide.draw_texture(tex, Vector2(StageRoom.art_size().x - tex.get_width() - 22, CHART_TOP))   # under the banner


static func chart_art() -> KitBuf:
	var rows: Array = CardCombos.LINKS
	var w := 118
	var h := 46 + rows.size() * 11
	var b := KitBuf.new(w, h)
	var ink := KitArt.ink()
	var bone := KitArt.ramp("bone")
	b.rect(1, 0, w - 2, h, ink).rect(0, 1, w, h - 2, ink)
	b.rect(1, 1, w - 2, 1, KitArt.c("mint", 1)).rect(1, h - 2, w - 2, 1, KitArt.c("mint", 1))
	KitArt.text(b, "LINKS", 6, 3, KitArt.c("mint", 4))
	# Two chips: the upper one's bottom edge and the lower one's top edge both cyan: a link.
	var cy := KitArt.ramp("cyan")
	var gr := KitArt.ramp("grey")
	for k in 2:
		var y := 14 + k * 15
		b.rect(8, y, 22, 11, gr[1]).rect(9, y + 1, 20, 9, gr[2])
		var top_c: Color = KitArt.c("red", 3) if k == 0 else cy[3]
		var bot_c: Color = cy[3] if k == 0 else KitArt.c("red", 3)
		for tx in 5:
			b.rect(10 + tx * 4, y - 1, 2, 2, top_c).rect(10 + tx * 4, y + 10, 2, 2, bot_c)
	b.rect(8, 26, 22, 2, cy[4])
	KitArt.text(b, "SAME COLOUR", 36, 14, bone[4])
	KitArt.text(b, "= A LINK", 36, 24, cy[4])
	for i in rows.size():
		var row: Array = rows[i]
		var y2 := 44 + i * 11
		var col := KitArt.c(String(row[5]), 3)
		b.rect(8, y2 + 1, 7, 7, ink).rect(9, y2 + 2, 5, 5, col)
		KitArt.text(b, String(row[4]), 20, y2, bone[4])
	return b
