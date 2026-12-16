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
##   3 LINKS         three more modules (MODULES_3: Infinite ammo, Crates, Auto-fire) thrown on
##                   the floor together, locked until SYSOP has told their top and bottom colours
##                   (M117.3); the first snap is told (or the swap shown), then the passives bar
##                   (LV, X2) and the secret combos, then the door.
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
## M117.3: EDGES (room 3's chips lie locked while their edges are told), PASSIVES (the bar and the
## secret combos are told; the door opens on the last line).
enum { WALK, DASH, TO_ROOM2, GRAPPLE, GAP, TO_ROOM3, EDGES, AUTO, SWAP, SNAP, PASSIVES, TO_ROOM4, FIGHT,
	BITS, TO_ROOM5, CORE, RECOMPILE, TAKE, TO_ROOM6, BOSS, OUT, DONE }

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
const THROW_STEP := 130.0                ## M117.3: world px between room 3's thrown chips
const LOCKED := 1 << 60                  ## M117.3: a thrown chip's lock (msec) until its edges are told
const WALK_TILES := 4.0                  ## tiles walked before the dash is taught
const HOLD_SKIP := 1.0                   ## real seconds Enter is held to skip
const SNAP_WAIT := 1.5                   ## real seconds after the slot: the lines come even if no snap was heard
const FOES: Array[String] = ["beetle", "beetle", "spy"]
const BOSS_ID := "installer"
const BEAM_AT := 0.68                    ## the firewall: this share across room 1's floor
const BEAM_HALF := 9.0                   ## world px either side of its line a body counts as in it
const GAP_HALF := 1.5                    ## room 2's gap: tiles either side of the floor's middle
const BRIDGE_HALF := 1.0                 ## the bridge's half height, tiles, on the door row
## M117.3 (owner: "at the bottom of the bridge it appears as if player was floating above void"):
## the player's body reaches this far under its middle (world px; its box is 34 x 34): on the
## bridge means its bottom on the bridge too. Its top may stand this far over the bridge's top.
const BODY_HALF := 17.0
const BRIDGE_TOP_SLACK := 4.0
const POWER_RATE := 1.4                  ## the room's light eases to its lesson this fast (1/s)
const LIT_FLOOR := 0.25                  ## a lesson room's power before its lesson
const BUMP_MS := 2500                    ## a barrier's line again no sooner than this
## M117.1 (owner 2026-12-13: "mascot text could be on the screen ... somewhere you see it directly"):
## SYSOP's line is also shown on the room, top middle, at twice the pixel size on a dark plate.
const BANNER_SCALE := 2.0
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
## M117.3 (owner 2026-12-13: "throw the 3 modules together", "explain resting module top & bottom
## color, prevent user from taking one before explanation"): the chips lie locked until L_GRAB.
## M117.3 (owner, after the first pass: "going too fast", "too much explanation & little visual"):
## each line is a beat that waits for NEXT (Enter or a click), the bar it names pointed at on a chip.
const L_THROW := "THREE MODULES. LOOK FIRST."
const L_EDGE_TOP := "THIS BAR: THE COLOUR OF ITS TOP EDGE."
const L_EDGE_BOTTOM := "THIS ONE: ITS BOTTOM EDGE."
const L_EDGE_MATCH := "BOTTOM ON TOP, SAME COLOUR: A LINK."
const L_GRAB := "NOW GRAB ALL THREE: {key:interact}."
const L_AUTO := L_THROW
const NEXT_HINT := "ENTER / CLICK: NEXT"
const PAD_NEXT_HINT := "%s: NEXT"         ## M141: the pad's (InputSetup.pad_used; the top button's name)
const BEAT_MIN := 0.35                   ## s a beat shows before NEXT takes (no double step)
## [line, focus]: what each beat points at ("chips" all three, "top" / "bottom" the middle chip's
## bar, "match" Infinite ammo's bottom and Auto-fire's top, "bar" the passives bar, "secret" its
## first secret chip, "" nothing).
const EDGE_BEATS := [[L_THROW, "chips"], [L_EDGE_TOP, "top"], [L_EDGE_BOTTOM, "bottom"], [L_EDGE_MATCH, "match"]]
const L_MORE := "NEXT ONE. {key:interact} AGAIN."
## M117.2 (owner: "modules have edges ... matching colour creates a passive link", with a chart).
const L_SWAP_1 := "NO EDGES MATCH YET. MOVE ONE."
const L_SWAP_2 := "DRAG AUTO-FIRE UNDER INFINITE AMMO: CYAN MEETS CYAN."
## M117.4 (mockup v37f) then owner 2026-12-13 ("instead of explaining links after creating it, showing
## the chart could be better"): the first link sends the player straight to the LINKS chart
## (LinksChart): the bar, Tab, Enter or a click open it, and closing it ends the beat. Then the secret
## combo on the bar, then where the chart lives; the door opens on the last NEXT.
const L_CHART := "LINKED! SEE HOW LINKS WORK: CLICK THE BAR OR TAB."
const L_SECRET := "GREEN RIM: A SECRET COMBO. GRAPPLE + CRATES = YEET."
## M126.2 (owner 2026-12-13, playtest: "add codex tab inside it"): the secret combo is then shown in
## the chart's CODEX section (opened on it; closing it ends the beat, as the chart beat).
const L_CODEX := "YEET IS IN YOUR CODEX: EVERY SECRET COMBO YOU FIND. TAB, THEN CODEX."
const L_ANYTIME := "LINKS AND CODEX ARE ALWAYS THERE: TAB OR CLICK THE BAR."
const PASSIVE_BEATS := [[L_CHART, "chart"], [L_SECRET, "secret"], [L_CODEX, "codex"], [L_ANYTIME, "bar"]]
const L_GAP_POST := "HOOK THAT POST: AIM AT IT, {key:dash}."
const L_REROLL := "SEE ME TURN GOLD? A REROLL IS READY: DROP A MODULE ON ME."
const L_FIGHT := "BUGS. LET THE MODULES WORK."
## M117.4 (owner 2026-12-13: "room 4, show where bits are going in status bar and quick explain
## that it's a currency"): after the fight, two beats point at the status bar's bits.
const L_BITS_1 := "CLEAN! BUGS DROP BITS. GRAB THEM: THEY COUNT UP HERE."
const L_BITS_2 := "BITS ARE YOUR MONEY: SPEND THEM AT THE ARMORY."
const BITS_BEATS := [[L_BITS_1, "bits"], [L_BITS_2, "bits"]]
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
const PAD_HINT := "HOLD %s: SKIP TUTORIAL"   ## M141

var game: CardGame
var step := WALK
var walked := 0.0                        ## world px walked in room 1
var beam_crossed := false
var gap_crossed := false
var done := false
var skipped := false
var to_hub := false                      ## the way out leads back to the hub (CardGame sets it)
var can_skip := true                     ## M126.2: false on a new player's first tutorial (no hold-to-skip, no hint)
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
var beat := -1                           ## M117.3: the beat shown (an index of beats()), -1 none
var _beat_t := 0.0
var _beat_said := -1
var _safe := Vector2.INF                 ## M117.3: room 2's last spot not over the void (put back there)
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
	# M117.3: room 3's chips unlock once their edges are told.
	if line == InputSetup.expand_caps(L_GRAB) and step == EDGES:
		_unlock()


# --- M117.3: beats, lines that wait for NEXT --------------------------------------------------------

## The beats of the step now ([] none).
func beats() -> Array:
	if step == EDGES:
		return EDGE_BEATS
	if step == PASSIVES:
		return PASSIVE_BEATS
	if step == BITS:
		return BITS_BEATS
	return []


## True while a beat waits for NEXT.
func waiting_next() -> bool:
	return beat >= 0 and beat < beats().size() and game != null and game.current == (FIGHT_ROOM if step == BITS else LINKS)


func focus() -> String:
	return String(beats()[beat][1]) if waiting_next() else ""


## Starts the step's beats (again from where they were after a room change).
func _start_beats() -> void:
	_queue.clear()
	if beat < 0:
		beat = 0
	_beat_said = -1
	_show_beat()


func _show_beat() -> void:
	if not waiting_next():
		return
	var line := InputSetup.expand_caps(String(beats()[beat][0]))
	if _beat_said != beat:
		_beat_said = beat
		said.append(line)
		_beat_t = 0.0
	game.perch.line = ""
	game.perch.say(line, KitArt.BLOB_HAPPY)


## NEXT (Enter, a click; tests call it): the next beat, or the step's end.
func next() -> void:
	if not waiting_next():
		return
	beat += 1
	if beat < beats().size():
		_show_beat()
		return
	beat = -1
	if step == EDGES:
		_say_now(L_GRAB)   # unlocks the chips (_pump)
	elif step == PASSIVES:
		step = TO_ROOM4
		game.perch.line = ""
		_open()
		say(L_DOOR)
	elif step == BITS:
		step = TO_ROOM5
		game.perch.line = ""
		_open()
		say(L_DOOR)


## M117.4: the LINKS chart was opened and closed: the chart beat is done.
func chart_closed() -> void:
	if focus() in ["chart", "codex"]:
		next()


func _beat_tick(delta: float) -> void:
	if not waiting_next():
		return
	_beat_t += delta
	var line := InputSetup.expand_caps(String(beats()[beat][0]))
	if game.perch.line != line:
		_show_beat()   # the console's line timed out: a beat stays until NEXT


func _input(event: InputEvent) -> void:
	if done or not waiting_next() or _beat_t < BEAT_MIN or (game != null and (is_instance_valid(game.controls) or is_instance_valid(game.links_chart))):
		return
	if game != null and _menu_over():
		return   # M145.2: the pause menu's (or SETTINGS') Enter and clicks, not NEXT
	var key := event as InputEventKey
	var click := event as InputEventMouseButton
	var pad := event as InputEventJoypadButton   # M141: the pad's Y is Enter here
	if pad != null and pad.pressed and pad.button_index == JOY_BUTTON_Y:
		key = InputEventKey.new()
		key.physical_keycode = KEY_ENTER
		key.pressed = true
	if click != null and focus() in ["chart", "codex"] and game.bar_hit((click.position - game._ui.position) / game.k):
		return   # M117.4: the press on the bar opens the chart (CardGame), not NEXT
	if (key != null and key.pressed and not key.echo and (key.physical_keycode == KEY_ENTER or key.physical_keycode == KEY_KP_ENTER)) \
			or (click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT):
		if focus() in ["chart", "codex"] and game.links_ok():
			game.open_links()   # the chart beat's NEXT is the chart itself (chart_closed moves on)
		else:
			next()
		get_viewport().set_input_as_handled()


## M145.2: a menu is over the room (the pause menu, the SETTINGS board or menu, the feedback panel).
func _menu_over() -> bool:
	return is_instance_valid(game.menu) or is_instance_valid(game.settings) or is_instance_valid(game.setmenu) or is_instance_valid(game.feedback)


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
		EDGES, PASSIVES, BITS:
			return true   # the lines are on their way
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
	_safe = Vector2.INF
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
			if step < EDGES:
				step = EDGES
				beat = -1
				_throw_three()
				_start_beats()
			elif step == EDGES or step == PASSIVES:
				_start_beats()
			elif step == AUTO:
				say(L_MORE)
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
		step = BITS   # the door opens after the bits beats (next)
		beat = -1
		_start_beats()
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


## M117.3: room 3's three chips fly out of SYSOP (by the banner) and land on the floor together,
## in a row across the room's middle, locked until L_GRAB is said (_unlock).
func _throw_three() -> void:
	var from: Vector2 = banner.position if is_instance_valid(banner) else game.perch.position
	for i in MODULES_3.size():
		var id := MODULES_3[i]
		if game.card.has(id) or _drop_of(id) >= 0:
			continue
		var spot := game.free_spot(StageRoom.middle() + Vector2((i - 1) * THROW_STEP, Tuning.TILE * 0.5))
		game.drop_at(id, LINKS, 0, spot, from)
		game.dropped.back()["lock"] = LOCKED


## Room 3's dropped chip `id` (an index of game.dropped), -1 none.
func _drop_of(id: String) -> int:
	for i in game.dropped.size():
		if String(game.dropped[i]["id"]) == id and int(game.dropped[i]["room"]) == LINKS:
			return i
	return -1


## True while room 3's chips are still locked.
func chips_locked() -> bool:
	for d: Dictionary in game.dropped:
		if int(d["room"]) == LINKS and String(d["id"]) in MODULES_3 and int(d["lock"]) >= LOCKED:
			return true
	return false


func _unlock() -> void:
	for d: Dictionary in game.dropped:
		if int(d["room"]) == LINKS and String(d["id"]) in MODULES_3:
			d["lock"] = 0
	if step == EDGES:
		step = AUTO




func _on_slotted(_index: int, id: String) -> void:
	if id == MODULE_1 and step == GRAPPLE:
		step = GAP
		_say_now(L_GRAPPLE_IN)
		say(L_GAP)
	elif id in MODULES_3 and step == AUTO:
		_queue.clear()
		if _next_module() != "":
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
	if step == AUTO or step == SWAP or step == SNAP:   # M117.3: a pickup may snap on its own
		_snap_heard = true


## The snap is told: the two lines, then the passives bar and the secret combos (M117.3), each a
## beat waiting for NEXT, then the door.
func _after_snap() -> void:
	step = PASSIVES
	beat = -1
	if game.current == LINKS:
		_start_beats()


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
			var now_at := game.player.global_position
			if not over_void(now_at) and not _zipping():
				_safe = now_at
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
## M117.3 (owner: "you can grapple wall on the side & float above the void"): a zip that ends
## over the void puts the player back on the last solid spot (_safe), never where the zip ended.
func _bridge(p: Vector2) -> void:
	if _zipping() or not over_void(p):
		return
	var back := _safe if _safe != Vector2.INF else Vector2(gap_span().x - 1.0, p.y)
	game.player.global_position = back
	game.player.velocity = Vector2.ZERO


## True when a player standing at `p` is over room 2's gap and off its bridge (the bridge only
## once crossed). The body's bottom must be on the bridge too (BODY_HALF).
func over_void(p: Vector2) -> bool:
	var span := gap_span()
	if p.x <= span.x or p.x >= span.y:
		return false
	if not gap_crossed:
		return true
	var b := bridge_span()
	return not (p.y >= b.x - BRIDGE_TOP_SLACK and p.y + BODY_HALF <= b.y)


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
			if step >= PASSIVES:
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
	if not skip and CardProfile.tutorial_due():
		CardProfile.earn(CardUpgrades.BYTES_TUTORIAL)   # M126: the tutorial's BYTES, the first time it is done
	CardProfile.mark_tutorial_done()
	finished.emit(skip)


func _process(delta: float) -> void:
	if done:
		return
	_pump()
	_beat_tick(delta)
	_banner_tick(delta)
	_guide_tick(delta)
	var held := Input.is_physical_key_pressed(KEY_ENTER) or Input.is_physical_key_pressed(KEY_KP_ENTER) or pad_held(JOY_BUTTON_Y)
	# M87: Enter closes the controls card over room 1: no skip while it is up, nor until Enter is let go.
	if game != null and is_instance_valid(game.controls):
		_wait_release = true
	if _wait_release:
		_wait_release = held
		held = false
	if not can_skip:
		held = false   # M126.2: the first tutorial is played through
	var was := _hold
	_hold = minf(HOLD_SKIP, _hold + delta) if held and not Input.is_key_pressed(KEY_ALT) else 0.0
	if _hold != was:
		queue_redraw()
	if _hold >= HOLD_SKIP:
		finish(true)


## The skip hint at the floor's bottom right (the node's origin is its top-right corner), a bar filling while Enter is held (no blink).
func _draw() -> void:
	if not can_skip:
		return
	var fill := int(roundf(_hold / HOLD_SKIP * 10.0))
	var pad := InputSetup.pad_used
	var tex := KitArt.tex_of("tut_hint|%d|%d|%s" % [fill, int(pad), InputSetup.pad_kind], func() -> KitBuf: return hint_art(fill, pad))
	draw_texture(tex, Vector2(-tex.get_width(), 0))


static func hint_art(fill: int, pad := false) -> KitBuf:
	var hint := PAD_HINT % InputSetup.pad_name("Y") if pad else HINT
	var w := KitArt.text_width(hint) + 10
	var b := KitBuf.new(w, 15)
	b.tint(0, 0, w, 15, KitArt.SHADE)
	KitArt.text(b, hint, 5, 3, KitArt.c("bone", 4))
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
	if waiting_next():
		# M117.3: the beat waits: NEXT under the plate's right end, its arrow nudging (still when calm).
		var pad := InputSetup.pad_used
		var nt := KitArt.tex_of("tut_next|%d|%s" % [int(pad), InputSetup.pad_kind], func() -> KitBuf: return next_art(pad))
		var nudge := 0.0 if SaveGame.reduce_flashing() else float(int(RunState.real_time() * 3.0) % 2)
		var ny := y - nt.get_height() + 1.0 if banner_low() else y + size.y - 1.0   # low: over the plate, clear of the skip hint
		banner.draw_texture(nt, Vector2(x + size.x - nt.get_width() - 4.0 + nudge, ny), Color(1, 1, 1, a))
	if face:
		# M117.2 (owner: "mascot icon could be next to big text"): SYSOP talks beside its line.
		var f := int(RunState.real_time() * 8.0) % 4
		var calm := SaveGame.reduce_flashing()
		var mood := "happy" if calm or f % 2 == 0 else "surprised"
		var body := KitArt.tex_of("tut_sysop|%s|%d|%d" % [mood, f, int(calm)], func() -> KitBuf: return KitSysop.body(mood, "", 0, f, calm, 0))
		banner.draw_texture(body, Vector2(x - lead, y + roundf((size.y - KitSysop.H) / 2.0)), Color(1, 1, 1, a))


## M117.3: the NEXT tag: "ENTER / CLICK: NEXT" and a gold arrow, on an ink tab with a mint rim.
static func next_art(pad := false) -> KitBuf:
	var hint := PAD_NEXT_HINT % InputSetup.pad_name("Y") if pad else NEXT_HINT
	var tw := KitArt.text_width(hint)
	var b := KitBuf.new(tw + 16, 11)
	var mint := KitArt.ramp("mint")
	b.rect(1, 0, b.w - 2, b.h, KitArt.ink()).rect(0, 0, b.w, b.h - 1, KitArt.ink())
	b.rect(1, b.h - 2, b.w - 2, 1, mint[1])
	KitArt.text(b, hint, 4, 2, mint[3])
	var gold := KitArt.ramp("gold")
	b.grid(["#..", "##.", "###", "##.", "#.."], {"#": gold[3]}, tw + 8, 2)
	return b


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
		GRAPPLE:
			if not game.offer.is_empty():
				return {"at": w.call(game.offer_spot) + Vector2(0, -12)}
		AUTO:
			var best := Vector2.INF
			for d: Dictionary in game.drops_in(LINKS):
				var at := Vector2(d["spot"])
				if String(d["id"]) in MODULES_3 and (best == Vector2.INF or game.player.global_position.distance_to(at) < game.player.global_position.distance_to(best)):
					best = at
			if best != Vector2.INF:
				return {"at": w.call(best) + Vector2(0, -16)}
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
## M117.3 (owner: "room 2 wall should be a bit farther, currently you can land on void"): two
## tiles past the gap, so the zip's stop (Tuning.card_hook_wall_stop short of it) leaves the whole
## body (BODY_HALF) on the floor.
static func post_col() -> int:
	return ceili(gap_span().y / Tuning.TILE) + 2


## Its middle (world px).
static func post_center() -> Vector2:
	var mid := StageRoom.door_row()
	return Vector2((post_col() + 1) * Tuning.TILE, (mid - 1 + 1.5) * Tuning.TILE)


func _draw_guide() -> void:
	if game == null:
		return
	match focus():
		"chips", "top", "bottom", "match":
			_draw_edge_marks(focus())
		"bar", "chart", "codex":
			_draw_bar_marks()
		"secret":
			_draw_secret_marks()
		"bits":
			_draw_bits_marks()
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


## M117.3: a lying chip's box (art px from the room's top-left), as ChipDrop draws it now.
func chip_box(id: String) -> Rect2:
	var i := _drop_of(id)
	if i < 0:
		return Rect2()
	var at := (Vector2(game.dropped[i]["spot"]) / CardGame.WORLD_PX).round()
	var cs := Vector2(KitCard.CHIP) + Vector2(2, 2)   # outlined
	return Rect2(Vector2(at.x - cs.x / 2.0, at.y - cs.y - 6.0 - ChipDrop.bob_now()), cs)


## M117.3: chip `id`'s top or bottom colour bar (art px from the room's top-left).
func bar_box(id: String, bottom: bool) -> Rect2:
	return ChipDrop.pip_rect(chip_box(id), bottom)


## M117.3: the edge beats' pictures: brackets round the three chips ("chips"); the middle chip's top
## or bottom bar ringed and pointed at ("top", "bottom"); Infinite ammo's bottom bar and Auto-fire's
## top bar ringed in their shared colour, a dashed line between them ("match"). Steady under
## reduce_flashing.
func _draw_edge_marks(what: String) -> void:
	var calm := SaveGame.reduce_flashing()
	var t := RunState.real_time()
	var pulse: Color = KitArt.WHITE if calm or int(t * 3.0) % 2 == 0 else KitArt.ramp("gold")[4]
	match what:
		"chips":
			for id in MODULES_3:
				var r := chip_box(id)
				if r.size != Vector2.ZERO:
					_brackets(r.get_center().round(), (r.size / 2.0 + Vector2(3, 3)).round(), pulse)
		"top", "bottom":
			var bottom := what == "bottom"
			var r2 := bar_box(MODULES_3[1], bottom)
			if r2.size == Vector2.ZERO:
				return
			_bar_ring(r2, pulse)
			_arrow_at(r2, bottom, calm, t)
		"match":
			var col: Color = KitArt.ramp(CardCombos.edge_colours(MODULES_3[0])[1])[4]
			var a := bar_box(MODULES_3[0], true)
			var b := bar_box(MODULES_3[2], false)
			if a.size == Vector2.ZERO or b.size == Vector2.ZERO:
				return
			_bar_ring(a, col)
			_bar_ring(b, col)
			_arrow_at(a, true, calm, t)
			_arrow_at(b, false, calm, t)
			# A dashed path: down from the bottom bar, across under the middle chip, up past the far chip
			# to its top bar.
			var under := chip_box(MODULES_3[1]).end.y + 10.0
			var over := b.position.y - 6.0
			var side := chip_box(MODULES_3[2]).position.x - 6.0
			var pts := [a.get_center() + Vector2(0, 3), Vector2(a.get_center().x, under), Vector2(side, under), Vector2(side, over), b.get_center() + Vector2(-3, -3)]
			var shift := 0.0 if calm else fmod(t * 3.0, 1.0)
			for j in pts.size() - 1:
				var p: Vector2 = pts[j]
				var q: Vector2 = pts[j + 1]
				var n := maxi(1, int(p.distance_to(q) / 5.0))
				for k in n:
					var m := p.lerp(q, (k + shift) / n)
					guide.draw_rect(Rect2(m.round() - Vector2(1, 1), Vector2(2, 2)), col)


## A bar ringed: a 1 px frame 2 px out from it, in `col`.
func _bar_ring(r: Rect2, col: Color) -> void:
	guide.draw_rect(r.grow(2.0), col, false, 1.0)


## SYSOP's arrow at bar `r`: from above pointing down, or from below pointing up (`up`).
func _arrow_at(r: Rect2, up: bool, calm: bool, t: float) -> void:
	var dip := 0.0 if calm else roundf(sin(t * TAU * 1.6) * 1.5)
	var tex := KitArt.tex_of("sysop_arrow|1", func() -> KitBuf: return KitSysop.arrow(true))
	var size := tex.get_size()
	if up:
		var tip := Vector2(r.get_center().x, r.end.y + 3.0 + dip).round()
		guide.draw_texture_rect(tex, Rect2(tip + Vector2(-size.x / 2.0, size.y), Vector2(size.x, -size.y)), false)
	else:
		var tip2 := Vector2(r.get_center().x, r.position.y - 3.0 - dip).round()
		guide.draw_texture_rect(tex, Rect2(tip2 - Vector2(size.x / 2.0, size.y), size), false)


## M117.3: the first secret combo's chip on the passives bar, bracketed.
func _draw_secret_marks() -> void:
	if not is_instance_valid(game.buff_bar) or not game.buff_bar.visible:
		return
	var bar := game.buff_bar
	for i in bar.chips.size():
		if String(bar.chips[i]["kind"]) == "secret":
			var pos := bar.position + Vector2(KitRoute.slot_at(i)) - Vector2(game.room_at)
			var sz := Vector2(KitRoute.CHIP, KitRoute.CHIP_H)
			var calm := SaveGame.reduce_flashing()
			var col: Color = KitArt.WHITE if calm or int(RunState.real_time() * 4.0) % 2 == 0 else KitArt.ramp("gold")[4]
			_brackets((pos + sz / 2.0).round(), (sz / 2.0 + Vector2(3, 3)).round(), col)
			_arrow_at(Rect2(pos, sz), true, calm, RunState.real_time())
			return


## M117.3: while the passives are told, brackets round the passives bar (BuffBar, beside the
## status bar), blinking gold (white under reduce_flashing).
func _draw_bar_marks() -> void:
	if not is_instance_valid(game.buff_bar) or not game.buff_bar.visible:
		return
	var calm := SaveGame.reduce_flashing()
	var col: Color = KitArt.WHITE if calm or int(RunState.real_time() * 4.0) % 2 == 0 else KitArt.ramp("gold")[4]
	var sz := Vector2(game.buff_bar.size())
	var c := game.buff_bar.position - Vector2(game.room_at) + sz / 2.0
	_brackets(c.round(), (sz / 2.0 + Vector2(4, 4)).round(), col)
	# An arrow under it, pointing up (SYSOP's arrow flipped: a negative height).
	var tex := KitArt.tex_of("sysop_arrow|1", func() -> KitBuf: return KitSysop.arrow(true))
	var size := tex.get_size()
	var dip := 0.0 if calm else roundf(sin(RunState.real_time() * TAU * 1.6) * 1.0)
	var tip := Vector2(c.x, c.y + sz.y / 2.0 + 3.0 + dip).round()
	guide.draw_texture_rect(tex, Rect2(tip + Vector2(-size.x / 2.0, size.y), Vector2(size.x, -size.y)), false)


## M117.4: while bits are told, brackets round the status bar's bits count and an arrow under it,
## like the passives bar's.
func _draw_bits_marks() -> void:
	if game.hud == null or not game.hud.visible:
		return
	var calm := SaveGame.reduce_flashing()
	var col: Color = KitArt.WHITE if calm or int(RunState.real_time() * 4.0) % 2 == 0 else KitArt.ramp("gold")[4]
	var box := Rect2(game.hud.bits_box())
	box.position += game.hud.position - Vector2(game.room_at)
	var c := box.get_center()
	_brackets(c.round(), (box.size / 2.0 + Vector2(3, 3)).round(), col)
	var tex := KitArt.tex_of("sysop_arrow|1", func() -> KitBuf: return KitSysop.arrow(true))
	var size := tex.get_size()
	var dip := 0.0 if calm else roundf(sin(RunState.real_time() * TAU * 1.6) * 1.0)
	var tip := Vector2(c.x, c.y + box.size.y / 2.0 + 3.0 + dip).round()
	guide.draw_texture_rect(tex, Rect2(tip + Vector2(-size.x / 2.0, size.y), Vector2(size.x, -size.y)), false)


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


## M141: pad button `button` is held on any connected pad.
static func pad_held(button: JoyButton) -> bool:
	for d in Input.get_connected_joypads():
		if Input.is_joy_button_pressed(d, button):
			return true
	return false
