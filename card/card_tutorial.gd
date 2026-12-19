class_name CardTutorial
extends Node2D
## M146 (PLAN 0.21, owner 2026-12-16, mockup v51b/v51c; replaces M117's six rooms): the first run's
## corridor, four hand-built rooms in a row in front of BOOT SECTOR (no generation: stage() is a
## fixed layout), taught by SYSOP one short line a room (two at most), no NEXT stop, with the
## player's own keys (M114). Each lesson room starts powered down and the lesson is the power:
## doing what SYSOP asks lights the room (RoomLight.lesson) and a lit door is open.
##   1 POWER ON      walk (the steps power the room), then dash: a FIREWALL beam across the room
##                   lets a dash through (its invulnerability) and bounces a walk back.
##   2 FIRST BLOOD   three sleeping bugs: click to shoot, the mouse aims; the R line only if the
##                   magazine empties; once two are down the third wakes.
##   3 FIRST MODULE  a carrier holds the PARRY chip (a preset carry: no draw); kill it, E takes it;
##                   then one shooter wakes and fires slow shots (tick's cooldown, slow()): the
##                   module key as one arrives sends it back. The first shot sent back opens the door.
##   4 MINI-BOSS     INSTALLER.EXE (InstallerBoss), slow and loudly telegraphed; its ring shots can
##                   be parried. The corridor keeps the player at one heart (WorldRules.hp_floor).
## Its east wall is the way out: on a first run straight into BOOT SECTOR's start room, no reload
## (CardGame._corridor_to_run: this node goes, the run goes on with the gun, Parry and the wallet);
## from the hub's TUTORIAL folder back to the hub (a reload).
## Hold Enter to skip, from any room (never on a new player's first corridor). Ending or skipping
## marks the save (CardProfile); the 20 BYTES are paid once a save, when it is played through.
## The host (CardGame) calls on_room / on_cleared / doors / bump / tick / sleep_for / slow; this
## node draws the skip hint, and its Marks child (in the world) the firewall.

signal finished(skipped: bool)

## Steps, in order.
enum { WALK, DASH, TO_ROOM2, SHOOT, TO_ROOM3, CARRIER, TAKE, PARRY, TO_ROOM4, BOSS, OUT, DONE }

## The rooms (StageRoom.index).
const POWER := 0
const FIGHT_ROOM := 1
const MODULE := 2
const BOSS_ROOM := 3
const ROOMS := 4

const PARRY_ID := "parry"                ## room 3's module (owner: no Grapple, no Auto-fire in the corridor)
const WALK_TILES := 4.0                  ## tiles walked before the dash is taught
const HOLD_SKIP := 1.0                   ## real seconds Enter is held to skip
const FOES: Array[String] = ["beetle", "beetle", "beetle"]   ## room 2: three walkers (no shooter yet)
const CARRIER_FOE := "beetle"            ## room 3's spawn s0: the carrier (CardGame._pick_carrier takes the lowest key)
const SHOOTER_FOE := "spy"               ## room 3's spawn s1: the slow shooter
const SHOOTER_KEY := "s1"
const ASLEEP := 1.0e6                    ## s a corridor sleeper sleeps past its room's entry (a hit wakes it)
const FIRST_SHOT := 1.2                  ## s room 3's shooter waits once woken (the parry line first)
const BOSS_ID := "installer"
const BEAM_AT := 0.68                    ## the firewall: this share across room 1's floor
const BEAM_HALF := 9.0                   ## world px either side of its line a body counts as in it
const POWER_RATE := 1.4                  ## the room's light eases to its lesson this fast (1/s)
const LIT_FLOOR := 0.25                  ## a lesson room's power before its lesson
const FIGHT_FLOOR := 0.45                ## room 3's power before its lesson (a fight: the bugs stay readable)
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
## M146 review (PLAN 0.21.2): each room says two lines at most on its way through; a line the
## player triggers (L_BEAM, L_RELOAD, a shut door's) is aside.
const L_DASH := "A FIREWALL. DASH THROUGH IT: {key:dash}. MID-DASH, NOTHING HITS YOU."
const L_BEAM := "WALKING WON'T DO. DASH: {key:dash} OR RIGHT CLICK."
const L_DOOR := "DOOR'S OPEN. NEXT ROOM."
const L_BLOOD := "SLEEPING BUGS. CLICK TO SHOOT: THE MOUSE AIMS."
const PAD_BLOOD := "SLEEPING BUGS. %s TO SHOOT: THE RIGHT STICK AIMS."   ## M141-style: the pad's trigger
const L_RELOAD := "EMPTY. {key:reload} RELOADS."
const L_CHIP := "A MODULE! WALK TO IT, PRESS {key:interact}."
const L_PARRY := "PARRY: %s AS A SHOT ARRIVES. IT FLIES BACK AT THE POINTER."   ## the module key (CardGame.module_key_label)
const L_BOSS := "SOMETHING BIG. WATCH IT: ITS BAR FILLS, THEN IT FIRES."
const L_TO_RUN := "INSTALL FAILED. BOOT SECTOR IS THROUGH THERE."
const L_TO_HUB := "INSTALL FAILED. THAT DOOR GOES BACK TO MY DESK."
## Polish (owner 2026-12-16): the corridor's last line, after the boss's exit line. CardGame says it at
## the handoff into the run only if the corridor never got to it.
const L_TAB := "PRESS {key:patch_history} ANY TIME: SEE HOW YOUR MODULES LINK."
const L_SHUT := "NOT YET. BUGS FIRST."
const HINT := "HOLD ENTER: SKIP TUTORIAL"
const PAD_HINT := "HOLD %s: SKIP TUTORIAL"   ## M141
## Mobile: the corridor's lines for thumbs (touch()): no key, no mouse. The skip hint is a plate to tap.
const TOUCH_WALK := "LEFT STICK"
const TOUCH_HINT := "SKIP TUTORIAL"
const TOUCH := {
	L_DASH: "A FIREWALL. DASH THROUGH IT: THE DASH BUTTON. MID-DASH, NOTHING HITS YOU.",
	L_BEAM: "WALKING WON'T DO. PRESS THE DASH BUTTON.",
	L_BLOOD: "SLEEPING BUGS. RIGHT STICK: AIM AND SHOOT.",
	L_RELOAD: "EMPTY. THE RELOAD BUTTON RELOADS.",
	L_CHIP: "A MODULE! WALK TO IT, TAP THE RIGHT STICK.",
	L_PARRY: "PARRY: ITS MODULE BUTTON AS A SHOT ARRIVES. IT FLIES BACK WHERE YOU AIM.",
	L_TAB: "PAUSE MENU, THEN LINKS: SEE HOW YOUR MODULES LINK.",
}

var game: CardGame
var step := WALK
var walked := 0.0                        ## world px walked in room 1
var beam_crossed := false
var done := false
var skipped := false
var _tap_was := false                    ## Mobile: a finger was already down last frame (the SKIP plate takes a fresh tap)
var paid := false                        ## M146: finish() paid the corridor's BYTES (CardGame adds them to the run's)
var to_hub := false                      ## the way out leads back to the hub (CardGame sets it)
var can_skip := true                     ## M126.2: false on a new player's first tutorial (no hold-to-skip, no hint)
var _wait_release := false   ## M87: Enter closed the controls card; the skip waits until it is let go
var said: Array[String] = []             ## every line said, in order (tests)
var marks: Node2D                        ## the firewall, in the world
var banner: Node2D                       ## M117.1: SYSOP's line on the room
var banner_line := ""                    ## what the banner shows ("" none)
var guide: Node2D                        ## M117.2: the hints (an arrow, a dashed aim)
var idle := 0.0                          ## s since the player last moved or clicked (or the step changed)
var _idle_step := -1
var _idle_at := Vector2.INF
var _banner_t := 0.0
var _queue: Array[String] = []
var _last := Vector2.INF
var _hold := 0.0
var _bump_at := -BUMP_MS
var _power := 0.0
var _woke := false                       ## room 2's last bug was woken
var _reload_said := false
var _returned0 := 0                      ## Parry's `returned` when it was slotted


## The corridor's map: four rooms in a row on a 4 x 1 grid, the start (room 1) in the west. Room 2
## holds FOES on fixed tiles, room 3 the Parry carrier and the shooter, room 4 the boss; room 4's
## east wall is the way out (its exit_side, a door to no room). Built for the run's room size
## (StageRoom.cols / rows). Draws nothing.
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
	var fight := s.rooms[FIGHT_ROOM]
	fight.blocks.append([cols / 2 - 2, 4, 3, 2])   # one block for cover, off the lanes
	var spots: Array[Vector2i] = [Vector2i(cols / 2 + 3, 5), Vector2i(cols / 2 + 3, rows - 5), Vector2i(cols - 9, mid)]
	for i in FOES.size():
		fight.spawns.append([FOES[i], spots[i].x, spots[i].y])
	var module := s.rooms[MODULE]
	module.blocks.append([cols / 2 + 1, 3, 2, 2])   # one block for cover, over the door row
	module.spawns.append([CARRIER_FOE, cols / 2 - 4, mid])   # s0: the carrier
	module.spawns.append([SHOOTER_FOE, cols - 7, mid])        # s1: the shooter
	# The carrier's chip, preset (CardOffers.make's shape): CardGame._make_carry draws nothing for it.
	module.offer = true
	module.carry = {"id": PARRY_ID, "flavour": "plain", "line": ""}
	var arena := s.rooms[BOSS_ROOM]
	arena.spawns.append([BOSS_ID, cols / 2, 5])
	arena.exit_side = "e"
	s.rooms[POWER].props = StageGen.cluster("tl")   # clear of the skip hint (bottom right) and the ledge (bottom left)
	s.start = 0
	s.exit = BOSS_ROOM
	return s


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	process_mode = Node.PROCESS_MODE_ALWAYS
	if game != null:
		game.card.slotted.connect(_on_slotted)
		RunState.rules.hp_floor = 1   # the corridor cannot end a first run (RunState.reset makes new rules)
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
	_queue.append(InputSetup.expand_caps(touch(line)))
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
	if Mobile.is_mobile():
		return L_WALK % TOUCH_WALK
	var keys := ""
	for pair: Array in [[&"move_up", "W"], [&"move_left", "A"], [&"move_down", "S"], [&"move_right", "D"]]:
		var k := InputSetup.key_label(pair[0])
		keys += (k if k.length() == 1 else String(pair[1])).to_upper()
	return L_WALK % keys


## Mobile: line `tpl` as a phone says it (TOUCH), itself anywhere else.
static func touch(tpl: String) -> String:
	return String(TOUCH.get(tpl, tpl)) if Mobile.is_mobile() else tpl


## Room 2's line: the mouse, or the pad's trigger and stick while the pad is played (M141).
static func blood_line() -> String:
	if Mobile.is_mobile():
		return TOUCH[L_BLOOD]
	return PAD_BLOOD % InputSetup.pad_name("RT") if InputSetup.pad_used else L_BLOOD


## Room 3's parry line, with Parry's module key as the card holds it now.
func parry_line() -> String:
	if Mobile.is_mobile():
		return TOUCH[L_PARRY]
	var k := game.module_key_label(PARRY_ID) if game != null else ""
	return L_PARRY % (k if k != "" else "SPACE")


## The firewall's line (world px x).
static func beam_x() -> float:
	var f := StageRoom.floor_rect()
	return roundf(f.position.x + f.size.x * BEAM_AT)


## The doors of room `r` as the corridor stands: the way on stays shut until its step is done.
func doors(r: StageRoom) -> void:
	if _shut(r.index):
		game.room_view.set_door("e", "locked")


func _shut(index: int) -> bool:
	match index:
		POWER:
			return step < TO_ROOM2
		FIGHT_ROOM:
			return step < TO_ROOM3
		MODULE:
			return step < TO_ROOM4
		BOSS_ROOM:
			return step < OUT
	return false


## A shut door was pushed: true when it is the corridor's (its line).
func bump(_side: String) -> bool:
	var line := L_SHUT
	match step:
		WALK:
			line = walk_line()
		DASH:
			line = L_DASH
		SHOOT:
			line = blood_line()
		TAKE:
			line = L_CHIP
		PARRY:
			line = parry_line()
	line = InputSetup.expand_caps(touch(line))
	if game.perch.line != line and not line in _queue:
		say(line)
	return true


func _open() -> void:
	game.room_view.set_door("e", "open", true)


## M146: how long a foe of room `r` (its spawn key `foe_key`) sleeps after the room's entry
## (CardGame's spawn loop asks before the foe is in the tree; `normal` is the run's). Room 2's
## bugs sleep until shot (or woken); room 3's shooter until Parry is on the card.
func sleep_for(r: StageRoom, foe_key: String, normal: float) -> float:
	if r.index == FIGHT_ROOM and not _woke:
		return ASLEEP
	if r.index == MODULE and foe_key == SHOOTER_KEY and step < PARRY:
		return ASLEEP
	return normal


## M146: room 3's enemy shots fly at this share of their speed (CardGame._on_shot); 1.0 elsewhere
## (room 4's ring keeps its own).
func slow() -> float:
	return Tuning.tut_parry_shot if game != null and game.current == MODULE else 1.0


## A room was entered (CardGame calls it last in enter_room: its foes are not in the tree yet).
func on_room(r: StageRoom) -> void:
	_queue.clear()
	_power = _target(r.index)
	_light()
	match r.index:
		POWER:
			if step == WALK:
				say(walk_line())
		FIGHT_ROOM:
			if step < SHOOT:
				step = SHOOT
				say(blood_line())
		MODULE:
			if step < CARRIER:
				step = CARRIER   # the game names the carrier ("THAT BEETLE ATE MY PARRY!")
			elif step == TAKE:
				say(L_CHIP)
			elif step == PARRY:
				say(parry_line())
		BOSS_ROOM:
			if step < BOSS:
				step = BOSS
				say(L_BOSS)
			elif step >= OUT:
				say(L_TO_HUB if to_hub else L_TO_RUN)


## Room `r`'s fight is over (the host offers nothing in the corridor).
func on_cleared(r: StageRoom) -> void:
	if r.index == FIGHT_ROOM and step == SHOOT:
		step = TO_ROOM3
		_open()
		say(L_DOOR)
	elif r.index == MODULE and game.card.has(PARRY_ID):
		_open_parry()   # a shooter down before any parry still opens it (room 4 teaches it again)
	elif r.index == BOSS_ROOM and step == BOSS:
		step = OUT
		_open()
		_say_now(L_TO_HUB if to_hub else L_TO_RUN)
		say(L_TAB)   # Polish (owner 2026-12-16): the last line, the links chart's key


## Room 3 is done: Parry sent a shot back (or the room is clear with Parry held).
func _open_parry() -> void:
	if step >= TO_ROOM4 or game.current != MODULE:
		return
	step = TO_ROOM4
	_open()   # no line: the open door says it (two a room)


func _on_slotted(_index: int, id: String) -> void:
	if id != PARRY_ID or step > TAKE or step < CARRIER:
		return
	step = PARRY
	var m := game.card.module(PARRY_ID)
	_returned0 = int(m.get(&"returned")) if m != null else 0
	_say_now(parry_line())
	if game.room().cleared:
		_open_parry()   # the shooter is already down
		return
	for e in _room_foes():
		if String(e.get_meta(CardGame.SPAWN_KEY, "")) == SHOOTER_KEY:
			e.remove_meta(EnemyCommon.SLEEP_META)   # it wakes, its first shot after the line
			var sh: Variant = e.get(&"shooter")
			if sh is Shooter:
				(sh as Shooter).hold(FIRST_SHOT)


## The room's enemies in the tree (not on their way out).
func _room_foes() -> Array[Node]:
	var out: Array[Node] = []
	for e in game.get_tree().get_nodes_in_group(&"enemy"):
		if not e.is_queued_for_deletion() and e.is_inside_tree():
			out.append(e)
	return out


## The run's frame (the host's physics step, while the corridor's room plays).
func tick() -> void:
	if done or game == null or not is_instance_valid(game.player):
		return
	if RunState.rules.hp_floor < 1:
		RunState.rules.hp_floor = 1   # RunState.recompute() (a difficulty flip) makes new rules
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
		FIGHT_ROOM:
			_fight_tick()
		MODULE:
			_module_tick()
	_last = game.player.global_position
	_light()
	if is_instance_valid(marks):
		marks.queue_redraw()


## Room 2: two down, the third wakes (once); an empty magazine gets the R line (once).
func _fight_tick() -> void:
	if step == SHOOT and not _woke and game.enemies_left() == 1:
		_woke = true
		for e in _room_foes():
			e.remove_meta(EnemyCommon.SLEEP_META)   # no line: it walks (two a room)
	if not _reload_said:
		var w := game.loadout().current() if game.loadout() != null else null
		if w != null and w.has_magazine() and w.mag_left == 0:
			_reload_said = true
			say(L_RELOAD)


## Room 3: the carrier down (its chip on the floor), the shooter's slow cooldown, the first shot
## sent back.
func _module_tick() -> void:
	if step == CARRIER and game.room().carry_done:
		step = TAKE
		say(L_CHIP)   # the game's carrier lines are off in the corridor
	for e in _room_foes():
		if String(e.get_meta(CardGame.SPAWN_KEY, "")) == SHOOTER_KEY and e.is_node_ready() and not e.has_meta(&"tut_slow"):
			e.set_meta(&"tut_slow", true)
			var sh: Variant = e.get(&"shooter")
			if sh is Shooter:
				(sh as Shooter).cooldown = Tuning.tut_parry_cd   # after its _ready set the run's
	if step == PARRY:
		var m := game.card.module(PARRY_ID)
		if m != null and int(m.get(&"returned")) > _returned0:
			_open_parry()


## The firewall: a dash goes through it (and opens the door); a walk is put back on its side.
func _firewall(p: Vector2) -> void:
	var x := beam_x()
	var dashing := _dashing()
	if dashing and p.x > x + BEAM_HALF:
		beam_crossed = true
		step = TO_ROOM2
		_open()   # no line: L_DASH said it (two a room)
		_queue.clear()
		return
	if p.x > x - BEAM_HALF and not dashing:
		_hold_back(x - BEAM_HALF - 1.0, L_BEAM)


func _hold_back(x: float, line: String) -> void:
	game.player.global_position.x = x
	game.player.velocity.x = minf(0.0, game.player.velocity.x)
	var now := Time.get_ticks_msec()
	if now - _bump_at >= BUMP_MS:
		_bump_at = now
		var l := InputSetup.expand_caps(touch(line))
		if game.perch.line != l and not l in _queue:
			say(l)


func _dashing() -> bool:
	var m := Component.find(game.player, Mover) as Mover
	return m != null and m.is_dashing()


## 0..1: how far the lesson of room `index` is done (-1: not a lesson room; it lights as the run's).
func _target(index: int) -> float:
	match index:
		POWER:
			if beam_crossed:
				return 1.0
			return lerpf(LIT_FLOOR, 0.7, clampf(walked / (WALK_TILES * Tuning.TILE), 0.0, 1.0))
		MODULE:
			return 1.0 if step >= TO_ROOM4 else (0.7 if step >= PARRY else FIGHT_FLOOR)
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


## The way out was taken (or the skip held): the save is marked and the host goes on (the run, or
## the hub). The BYTES are paid once a save, when the corridor is played through.
func finish(skip := false) -> void:
	if done:
		return
	done = true
	skipped = skip
	step = DONE
	if not skip and CardProfile.tutorial_due():
		CardProfile.earn(CardUpgrades.BYTES_TUTORIAL)   # M126: the tutorial's BYTES, the first time it is done
		paid = true
	CardProfile.mark_tutorial_done()
	finished.emit(skip)


func _process(delta: float) -> void:
	if done:
		return
	_pump()
	_pin_phone()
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
	elif Mobile.is_mobile():
		# A phone: one tap on the SKIP plate (no key to hold).
		var down := Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
		var on := down and skip_rect().has_point(get_local_mouse_position())
		if on and not _tap_was and not (game != null and is_instance_valid(game.controls)):
			finish(true)
			return
		_tap_was = down
		held = false
	var was := _hold
	_hold = minf(HOLD_SKIP, _hold + delta) if held and not Input.is_key_pressed(KEY_ALT) else 0.0
	if _hold != was:
		queue_redraw()
	if _hold >= HOLD_SKIP:
		finish(true)


## Mobile: the room is zoomed and follows the body, so the line and the SKIP plate are pinned to the
## screen (the line under the status bar, the plate at the bottom middle, between the thumbs).
func _pin_phone() -> void:
	if not Mobile.is_mobile() or not is_inside_tree() or not (get_parent() is CanvasItem):
		return
	var view := Vector2(Mobile.view(get_tree().root))
	var inv := (get_parent() as CanvasItem).get_global_transform().affine_inverse()
	var k := 1.0 / maxf(inv.get_scale().x, 0.001)   # screen px per art px
	var w := skip_rect().size.x - 12.0
	position = (inv * Vector2(view.x / 2.0 + w * k / 2.0, view.y - 22.0 * k)).round()
	if is_instance_valid(banner):
		banner.position = (inv * Vector2(view.x / 2.0, 30.0 * k)).round()


## The skip hint at the floor's bottom right (the node's origin is its top-right corner), a bar filling while Enter is held (no blink).
func _draw() -> void:
	if not can_skip:
		return
	var fill := int(roundf(_hold / HOLD_SKIP * 10.0))
	var pad := InputSetup.pad_used
	var phone := Mobile.is_mobile()
	var tex := KitArt.tex_of("tut_hint|%d|%d|%s|%d" % [fill, int(pad), InputSetup.pad_kind, int(phone)], func() -> KitBuf: return hint_art(fill, pad))
	draw_texture(tex, Vector2(-tex.get_width(), 0))


## Mobile: the SKIP plate's box (this node's px; its origin is the plate's top-right corner), a thumb wide.
static func skip_rect() -> Rect2:
	var w := KitArt.text_width(TOUCH_HINT) + 10
	return Rect2(-w, 0, w, 15).grow(6.0)


static func hint_text(pad := false) -> String:
	if Mobile.is_mobile():
		return TOUCH_HINT
	return PAD_HINT % InputSetup.pad_name("Y") if pad else HINT


static func hint_art(fill: int, pad := false) -> KitBuf:
	var hint := hint_text(pad)
	var w := KitArt.text_width(hint) + 10
	var b := KitBuf.new(w, 15)
	b.tint(0, 0, w, 15, KitArt.SHADE)
	KitArt.text(b, hint, 5, 3, KitArt.c("bone", 4))
	if Mobile.is_mobile():   # a plate to tap: a gold rule under its word
		b.rect(5, 12, w - 10, 1, KitArt.c("gold", 3))
	if fill > 0:
		b.rect(5, 12, (w - 10) * fill / 10, 1, KitArt.c("gold", 4))
	return b


# --- the marks: room 1's firewall (world px, whole art px) -----------------------------------------

func _draw_marks() -> void:
	if game == null or game.current != POWER:
		return
	var f := StageRoom.floor_rect()
	var px := CardGame.WORLD_PX
	var calm := SaveGame.reduce_flashing()
	var k := 0 if calm else int(RunState.real_time() * 8.0)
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
	# Polish (owner 2026-12-16): every key in the line shows as a key cap, not its word.
	var caps := banner_caps(line)
	var tex := KitArt.tex_of("tut_banner|%s|%s" % [line, str(caps)], func() -> KitBuf: return banner_art(line, BANNER_W, caps))
	var size := tex.get_size() * BANNER_SCALE
	var lead := KitSysop.W + FACE_GAP
	var y := 0.0
	if banner_low() and not Mobile.is_mobile():   # a phone pins it top centre (_pin_phone)
		y = StageRoom.art_size().y - BANNER_LOW - BANNER_TOP - maxf(size.y, KitSysop.H)
	var a := 1.0 if SaveGame.reduce_flashing() else clampf(_banner_t / BANNER_FADE, 0.0, 1.0)
	var x := -roundf((size.x + lead) / 2.0 / BANNER_SCALE) * BANNER_SCALE + lead
	banner.draw_texture_rect(tex, Rect2(Vector2(x, y), size), false, Color(1, 1, 1, a))
	# M117.2 (owner: "mascot icon could be next to big text"): SYSOP talks beside its line.
	var f := int(RunState.real_time() * 8.0) % 4
	var calm := SaveGame.reduce_flashing()
	var mood := "happy" if calm or f % 2 == 0 else "surprised"
	var body := KitArt.tex_of("tut_sysop|%s|%d|%d" % [mood, f, int(calm)], func() -> KitBuf: return KitSysop.body(mood, "", 0, f, calm, 0))
	banner.draw_texture(body, Vector2(x - lead, y + roundf((size.y - KitSysop.H) / 2.0)), Color(1, 1, 1, a))


## SYSOP sits beside the banner in every corridor room (its spot on the bezel is hidden there).
func face_shown() -> bool:
	return true


## The banner sits low in the boss room (it walks the top) and while a combo's plate shows at the top.
func banner_low() -> bool:
	if game == null:
		return false
	return game.current == BOSS_ROOM or (game.combo_banner != null and game.combo_banner.visible)


## The banner's art at 1x: the line in mint, wrapped to BANNER_W, an ink outline, on a dark plate with
## a mint rim.
## Polish (owner 2026-12-16): `wrap` narrower for the hub's plate beside a folder. `caps`: word index
## (in the line) -> the key caps drawn in place of that word (its punctuation after them); the plate
## 2 px taller above and below for the caps' 12 px.
static func banner_art(line: String, wrap := BANNER_W, caps := {}) -> KitBuf:
	var rows := Perch.pages(line, wrap)
	if rows.size() > 1:
		# Balanced rows: no lone word on the last one.
		var even := ceili(float(KitArt.text_width(line)) / rows.size()) + 6
		while even < wrap:
			var tried := Perch.pages(line, even)
			if tried.size() == rows.size():
				rows = tried
				break
			even += 4
	var pad := 2 if not caps.is_empty() else 0
	# Each row's words, with their index in the line.
	var row_words: Array = []
	var n := 0
	for r: String in rows:
		var ws: Array = []
		for word in r.split(" ", false):
			ws.append([n, word])
			n += 1
		row_words.append(ws)
	var widths: Array[int] = []
	var text_w := 0
	for ws: Array in row_words:
		var rw := 0
		for i in ws.size():
			rw += _word_w(ws[i][1], caps.get(ws[i][0], []))
			if i < ws.size() - 1:
				rw += _space_w()
		widths.append(rw)
		text_w = maxi(text_w, rw)
	var w := text_w + 10
	var h := rows.size() * 10 + 6 + pad * 2
	var b := KitBuf.new(w, h)
	var mint := KitArt.ramp("mint")
	b.rect(1, 0, w - 2, h, KitArt.ink()).rect(0, 1, w, h - 2, KitArt.ink())
	b.rect(1, 1, w - 2, 1, mint[1]).rect(1, h - 2, w - 2, 1, mint[1])
	for ri in row_words.size():
		var ws: Array = row_words[ri]
		var x := (w - widths[ri]) / 2
		var y := 3 + pad + ri * 10
		for i in ws.size():
			var word: String = ws[i][1]
			var kc: Array = caps.get(ws[i][0], [])
			if kc.is_empty():
				KitArt.text(b, word, x, y, mint[4])
			else:
				var cx := x
				for c: String in kc:
					b.blit(cap_buf(c), cx, y - 2)
					cx += cap_w(c) + 1
				var tail := _cap_tail(word)
				if tail != "":
					KitArt.text(b, tail, cx, y, mint[4])
			x += _word_w(word, kc) + _space_w()
	return b


## A space between words, with its gaps (KitArt's small font).
static func _space_w() -> int:
	return KitArt.text_width(" ") + 2


## A word's width: its text, or its caps (1 px apart) then its punctuation.
static func _word_w(word: String, kc: Array) -> int:
	if kc.is_empty():
		return KitArt.text_width(word)
	var w := 0
	for c: String in kc:
		w += cap_w(c) + 1
	var tail := _cap_tail(word)
	return w + (KitArt.text_width(tail) if tail != "" else -1)


## The punctuation a key word ends with ("SHIFT." -> ".").
static func _cap_tail(word: String) -> String:
	var core := word.rstrip(".,:!?")
	return word.substr(core.length())


## A key cap's width: the module widgets' 9 px cap for one letter and the space bar; a wider cap for a
## longer name (TAB, SHIFT).
static func cap_w(label: String) -> int:
	return KitCard.KEY.x if label.length() <= 1 or label == "SPACE" else KitArt.text_width(label) + 6


static func cap_buf(label: String) -> KitBuf:
	if label.length() <= 1 or label == "SPACE":
		return KitCard.key_buf(label, false)
	var w := cap_w(label)
	var g := KitBuf.new(w, KitCard.KEY.y)
	g.rect(0, 0, w, KitCard.KEY.y, KitArt.ink()).rect(1, 1, w - 2, 9, KitArt.c("bone", 3)).rect(1, 1, w - 2, 1, Color.WHITE)
	g.rect(1, 10, w - 2, 1, KitArt.c("bone", 1)).rect(1, 9, w - 2, 1, KitArt.c("bone", 2))
	KitArt.text(g, label, 3, 2, KitArt.ink())
	return g


## Which words of a corridor line are keys (banner_art's `caps`): the lines with a {key:...} token,
## Parry's line (its module key), the walk line (one cap per move key). {} for any other line.
func banner_caps(line: String) -> Dictionary:
	var out := {}
	if line == "" or Mobile.is_mobile():   # a phone's lines name no key: no cap
		return out
	if line == walk_line():
		var keys := line.split(" ")[0]
		var each: Array = []
		for ch in keys:
			each.append(ch)
		out[0] = each
		return out
	if line == parry_line():
		out[1] = [_cap_tail_core(line.split(" ")[1])]
		return out
	for tpl: String in [L_DASH, L_BEAM, L_RELOAD, L_CHIP, L_TAB]:
		if InputSetup.expand_caps(tpl) != line:
			continue
		var tw := tpl.split(" ")
		var lw := line.split(" ")
		if tw.size() != lw.size():
			return out   # a key name with a space in it: words, as before
		for i in tw.size():
			if tw[i].contains("{key:"):
				out[i] = [_cap_tail_core(lw[i])]
		return out
	return out


static func _cap_tail_core(word: String) -> String:
	return word.rstrip(".,:!?")


# --- M117.2: the hints ------------------------------------------------------------------------------

func _guide_tick(delta: float) -> void:
	if not is_instance_valid(guide) or game == null or not is_instance_valid(game.player):
		return
	# SYSOP talks beside the banner in the corridor; CardGame shows its spot again at the handoff.
	game.perch.visible = false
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
## {"at": Vector2} an arrow down onto a spot; {"aim": [from, to]} a dashed aim line too.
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
		SHOOT:
			var best: Node2D = null
			for e in _room_foes():
				var n := e as Node2D
				if n != null and (best == null or game.player.global_position.distance_to(n.global_position) < game.player.global_position.distance_to(best.global_position)):
					best = n
			if best != null:
				var at: Vector2 = w.call(best.global_position)
				return {"at": at + Vector2(0, -14), "aim": [w.call(game.player.global_position), at]}
		TAKE:
			for d: Dictionary in game.drops_in(MODULE):
				if String(d["id"]) == PARRY_ID:
					return {"at": w.call(Vector2(d["spot"])) + Vector2(0, -16)}
	return {}


func _draw_guide() -> void:
	if game == null:
		return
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
	if h.has("at"):
		_arrow(h["at"], calm, t)


func _arrow(at: Vector2, calm: bool, t: float) -> void:
	var dip := 0.0 if calm else roundf(sin(t * TAU * 1.6) * 2.0)
	var tex := KitArt.tex_of("sysop_arrow|1", func() -> KitBuf: return KitSysop.arrow(true))
	var size := tex.get_size() * 2.0
	guide.draw_texture_rect(tex, Rect2((at - Vector2(size.x / 2.0, size.y) + Vector2(0, dip)).round(), size), false)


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
