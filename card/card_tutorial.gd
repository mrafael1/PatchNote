class_name CardTutorial
extends Node2D
## M86 (PLAN 0.18, the friends playtest; owner 2026-12-05/06): the tutorial, three hand-built rooms
## in a row (no generation, no RNG: stage() is a fixed layout), taught by Blob from the ledge, one
## short line at a time.
##   Room 1  movement only: walk, then dash (the run's base action). It then gives GRAPPLE through
##           the usual offer (E takes it), so the player learns to slot a module. The door opens.
##   Room 2  M89.4 (owner 2026-12-06): it gives three modules, one after another (MODULES_2:
##           Infinite ammo, Crates, Auto-fire), so the card reads Grapple, Infinite ammo, Crates,
##           Auto-fire: no touching pair snaps, but Auto-fire snaps with Infinite ammo (or Grapple)
##           and Crates with Grapple. Blob shows the swap (drag a chip on the card) and names one
##           pair; the first snap made is told (a touching pair gets a boost, apart they still work
##           together) and the door opens.
##   Room 3  a short fight (three stage-1 commons) with the two modules; once clean, the door out
##           is the way into the real run, which starts fresh (pistol, empty card): CardGame leaves
##           the tutorial by reloading the scene, so nothing of it carries over.
## Hold Enter to skip (the hint sits at the floor's bottom right). Ending or skipping marks the save
## (CardProfile.mark_tutorial_done). The host (CardGame) calls on_room / on_cleared / doors /
## bump / tick; this node draws only the skip hint.

signal finished(skipped: bool)

## Steps, in order.
enum { WALK, DASH, GRAPPLE, TO_ROOM2, AUTO, SWAP, SNAP, TO_ROOM3, FIGHT, OUT, DONE }

const MODULE_1 := "grapple"
const MODULE_2 := "auto_fire"           ## the last of room 2's three (the one Blob tells to move)
## M89.4: room 2's modules, in the order given (each fills the first free bay).
const MODULES_2: Array[String] = ["infinite_ammo", "crates", "auto_fire"]
const WALK_TILES := 4.0                  ## tiles walked before the dash is taught
const HOLD_SKIP := 1.0                   ## real seconds Enter is held to skip
const SNAP_WAIT := 1.5                   ## real seconds after the slot: the lines come even if no snap was heard
const FOES: Array[String] = ["beetle", "beetle", "spy"]

## The lines (Blob's voice: short, upper case).
const L_WALK := "%s TO MOVE. GO ON, STRETCH."   ## M87: the move keys as printed on the player's layout (walk_line)
## M114: a "{key:<action>}" token is the player's own key (InputSetup.expand_caps), read as said.
const L_DASH := "NOW DASH: {key:dash} OR RIGHT CLICK."
const L_GRAPPLE := "A MODULE! WALK TO IT, PRESS {key:interact}."
const L_GRAPPLE_IN := "GRAPPLE TOOK THE DASH KEY. TRY IT."
const L_DOOR := "DOOR'S OPEN. NEXT ROOM."
const L_AUTO := "THREE MODULES. GRAB THEM ALL."
const L_MORE := "NEXT ONE. {key:interact} AGAIN."
const L_SWAP_1 := "YOUR CARD: DRAG A CHIP TO SWAP."
const L_SWAP_2 := "AUTO-FIRE + AMMO: MAKE THEM TOUCH."
const L_SNAP_1 := "SNAP! TOUCHING PAIRS GET A BOOST."
const L_SNAP_2 := "APART, THEY STILL WORK TOGETHER."
const L_FIGHT := "BUGS. LET THE MODULES WORK."
const L_OUT := "CLEAN. THE REAL RUN IS THROUGH THERE."
const L_EMPTY := "THE REAL BUILD STARTS EMPTY."
const L_SHUT := "NOT YET. BUGS FIRST."
const HINT := "HOLD ENTER: SKIP TUTORIAL"

var game: CardGame
var step := WALK
var walked := 0.0                        ## world px walked in room 1
var done := false
var skipped := false
var _wait_release := false   ## M87: Enter closed the controls card; the skip waits until it is let go
var said: Array[String] = []             ## every line said, in order (tests)
var _queue: Array[String] = []
var _last := Vector2.INF
var _hold := 0.0
var _snap_heard := false
var _slot_at := -1


## The tutorial's map: three rooms in a row on a 3 x 1 grid, the start (room 1) in the west. No
## enemies in rooms 1 and 2; room 3 holds FOES on fixed tiles; its east wall is the way out (its
## exit_side, a door to no room). Built for the run's room size (StageRoom.cols / rows).
static func stage() -> Stage:
	var s := Stage.new()
	s.grid = Vector2i(3, 1)
	s.stage_no = 0
	for i in 3:
		var r := StageRoom.new()
		r.index = i
		r.stage_no = 0
		r.cell = Vector2i(i, 0)
		r.kind = StageRoom.START if i == 0 else StageRoom.NORMAL
		r.salt = 1201 + i * 77
		r.depth = i
		s.rooms.append(r)
	for i in 2:
		s.rooms[i].doors["e"] = i + 1
		s.rooms[i + 1].doors["w"] = i
		s.links.append([i, i + 1])
	var fight := s.rooms[2]
	fight.exit_side = "e"
	var cols := StageRoom.cols
	var rows := StageRoom.rows
	var mid := StageRoom.door_row()
	fight.blocks.append([cols / 2 - 2, 4, 3, 2])   # one block for cover, off the lanes
	var spots: Array[Vector2i] = [Vector2i(cols / 2 + 3, 5), Vector2i(cols / 2 + 3, rows - 5), Vector2i(cols - 9, mid)]
	for i in FOES.size():
		fight.spawns.append([FOES[i], spots[i].x, spots[i].y])
	s.rooms[0].props = StageGen.cluster("tl")
	s.rooms[1].props = StageGen.cluster("tl")   # clear of the skip hint (bottom right) and the ledge (bottom left)
	s.start = 0
	s.exit = 2
	return s


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	process_mode = Node.PROCESS_MODE_ALWAYS
	EventBus.player_dashed.connect(_on_dashed)
	if game != null:
		game.card.slotted.connect(_on_slotted)
		game.tower.snapped.connect(_on_snapped)


## Queues a line: Blob says it once the bubble before it is gone. M114: its key tokens as the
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


## M87 review: the walk line names the move keys printed on the player's keyboard (ZQSD on AZERTY, as
## the controls card), "WASD" on QWERTY and headless.
static func walk_line() -> String:
	var keys := ""
	for pair: Array in [[&"move_up", "W"], [&"move_left", "A"], [&"move_down", "S"], [&"move_right", "D"]]:
		var k := InputSetup.key_label(pair[0])
		keys += (k if k.length() == 1 else String(pair[1])).to_upper()
	return L_WALK % keys


## The doors of room `r` as the tutorial stands: the way on stays shut until its step is done.
func doors(r: StageRoom) -> void:
	var side := _shut_side(r)
	if side != "":
		game.room_view.set_door(side, "locked")


func _shut_side(r: StageRoom) -> String:
	match r.index:
		0:
			return "e" if step < TO_ROOM2 else ""
		1:
			return "e" if step < TO_ROOM3 else ""
		2:
			return "e" if step < OUT else ""
	return ""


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
		AUTO:
			line = L_MORE
		SWAP:
			line = L_SWAP_2
		SNAP:
			return true   # the lines are on their way
	line = InputSetup.expand_caps(line)
	if game.perch.line != line and not line in _queue:
		say(line)
	return true


func _open(side: String) -> void:
	game.room_view.set_door(side, "open", true)


## A room was entered.
func on_room(r: StageRoom) -> void:
	_queue.clear()
	match r.index:
		0:
			if step == WALK:
				say(walk_line())
		1:
			if step <= AUTO and _next_module() != "":
				var first := step < AUTO
				step = AUTO
				_offer_next()
				say(L_AUTO if first else L_MORE)
		2:
			if step < FIGHT:
				step = FIGHT
				say(L_FIGHT)
			elif step >= OUT:
				say(L_EMPTY)


## Room `r`'s fight is over (the host offers nothing in the tutorial).
func on_cleared(r: StageRoom) -> void:
	if r.index == 2 and step == FIGHT:
		step = OUT
		_open("e")
		_queue.clear()
		game.perch.line = ""
		say(L_OUT)
		say(L_EMPTY)


func _on_dashed() -> void:
	if step == DASH:
		_give_grapple()


func _give_grapple() -> void:
	step = GRAPPLE
	game.call(&"_show_offer", {"id": MODULE_1, "flavour": "plain", "line": ""})
	say(L_GRAPPLE)


## M89.4: the next of room 2's modules not on the card yet ("" all are).
func _next_module() -> String:
	for id in MODULES_2:
		if not game.card.has(id):
			return id
	return ""


func _offer_next() -> void:
	var id := _next_module()
	if id != "":
		game.call(&"_show_offer", {"id": id, "flavour": "plain", "line": ""})


func _on_slotted(_index: int, id: String) -> void:
	if id == MODULE_1 and step <= GRAPPLE:
		step = TO_ROOM2
		_queue.clear()
		say(L_GRAPPLE_IN)
		say(L_DOOR)
		if game.current == 0:
			_open("e")
	elif id in MODULES_2 and step == AUTO:
		_queue.clear()
		if _next_module() != "":
			_offer_next.call_deferred()   # after take_offer clears the one just taken
			say(L_MORE)
			return
		step = SWAP
		if game.card.combos().is_empty():
			say(L_SWAP_1)
			say(L_SWAP_2)


func _on_snapped(_gap: int) -> void:
	if step == SWAP or step == SNAP:
		_snap_heard = true


## The snap is told: the two lines, then the door.
func _after_snap() -> void:
	step = TO_ROOM3
	say(L_SNAP_1)
	say(L_SNAP_2)
	if game.current == 1:
		_open("e")


## The run's frame (the host's physics step, while the tutorial's room plays).
func tick() -> void:
	if done or game == null or not is_instance_valid(game.player):
		return
	var p := game.player.global_position
	if step == WALK and game.current == 0:
		if _last != Vector2.INF:
			walked += p.distance_to(_last)
		if walked >= WALK_TILES * Tuning.TILE:
			step = DASH
			say(L_DASH)
	_last = p
	# M89.4: a pair touches (the player swapped one in): the snap is told once it was heard (or after
	# SNAP_WAIT if no sound came).
	if step == SWAP and not game.card.combos().is_empty():
		step = SNAP
		_queue.clear()
		game.perch.line = ""
		_slot_at = Time.get_ticks_msec()
	if step == SNAP and (_snap_heard or Time.get_ticks_msec() - _slot_at >= int(SNAP_WAIT * 1000.0)):
		_after_snap()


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
