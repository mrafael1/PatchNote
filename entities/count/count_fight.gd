class_name CountFight
extends Node
## M65a (PLAN 0.13, the finale's boss): the fight with THE COUNT, in a session whose `boss` is
## `count`. The sim's part: the phases, the checkpoints, the frame squeeze, the lines. CountBoss is
## its body; CountVisual and CountOverlay draw (this file reads no Palette and no Skins).
##
## The phases, on the sim's clock (game seconds), so a seed replays:
##   door    the room's one open doorway is the boss door (a DoorGate): walking in is the entry
##   intro   the empty room ("i made a boss. i know i made a boss.")
##   morph1  the kill plate becomes THE COUNT (MORPH1_S; the player moves, it does not attack)
##   p1      100 to 70%: bone volleys and the telegraphed slam (open x3 after it)
##   morph2  at 70% it eats the genre's HUD piece and grows; the frame closes in (MORPH2_S)
##   p2      70 to 0%: + the path attack, 10% faster
##   defeat  the defeat that isn't: it shatters, the number goes 0, -1, 99, it reforms, and the
##           walls, the hearts, the bar, the genre HUD and the floor go one at a time (DEFEAT_S)
##   done    one word is left; the session ends won (the turns are M65b's)
##
## Checkpoints (decision 7; SaveGame.boss, an additive key): a death restarts the chapter, and the
## fight resumes at its phase: P1 at full HP with the first morph done, P2 at 70% with the second
## morph done and the frame where it was. The fake death is a checkpoint too: once seen, the
## shooter half is never fought again. Help from the second death in a phase, asked as two chat
## buttons: +2 hearts, then its number x0.8, then the frame held open.

signal phase_changed(phase: StringName)

const ID := &"count"
const DOOR := &"door"
const INTRO := &"intro"
const MORPH1 := &"morph1"
const P1 := &"p1"
const MORPH2 := &"morph2"
const P2 := &"p2"
const DEFEAT := &"defeat"
const TURNS := &"turns"
const DONE := &"done"

const DOOR_AT := 1.2          ## game seconds: the boss door opens
const INTRO_S := 4.0
const MORPH1_S := 6.0
const MORPH2_S := 3.2
const EAT_AT := 1.2           ## into the second morph: the piece is in its mouth
const DEFEAT_S := 9.5
const RESUME_S := 1.6         ## a checkpoint start: it waits this long before it fights
const P2_AT := 0.7            ## its HP share where P1 ends
const KILLS_DEFAULT := 87
const BOT_THINK := 3.0        ## game seconds a turn bot waits before its pick (a human reads the menu)
const WIN_S := 5.0            ## after the last hit: the AI keeps the turns, v1.0 ships
const TURN_SPOT := Vector2(0.5, 0.36)   ## where it stands in the turns, as a share of the room
const HELP_FROM := 2          ## deaths in a phase before help is offered
const HELP_HEARTS := 2.0
const HELP_HP := 0.8
const HOME := Vector2(0.64, 0.46)   ## where it forms, as a share of the room
## The speed and telegraph multipliers per path (PLAN 1.18; the HP one is PathDef.boss_hp_mult).
const PATH_MULT := {&"arsenal": [0.85, 1.2], &"auto": [1.0, 1.0], &"survival": [0.8, 1.3]}
## The room's doorways (arena_room's notches, tiles): the boss door is the middle one.
const NOTCHES: Array[Rect2] = [Rect2(47, 6, 1, 2), Rect2(47, 14, 1, 2), Rect2(47, 10, 1, 2)]
## The frame closes in (tiles, in grow order): 1 row top and bottom, 2 columns each side.
const SQUEEZE: Array[Rect2] = [Rect2(19, 4, 28, 1), Rect2(19, 17, 28, 1), Rect2(19, 5, 1, 12),
		Rect2(46, 5, 1, 12), Rect2(20, 5, 1, 12), Rect2(45, 5, 1, 12)]
const SQUEEZE_INSET := Vector2(2.0, 1.0)   ## tiles
const SQUEEZE_S := 2.0
## The fake death's steps (game seconds into DEFEAT).
const D_ZERO := 1.0
const D_MINUS := 2.6
const D_99 := 3.0
const D_REFORM := 3.4
const D_REFORMED := 5.0
const D_WALLS := 5.4
const D_HEARTS := 6.0
const D_BAR := 6.6
const D_GENRE := 7.2
const D_FLOOR := 7.8
const D_WORD := 8.4

const LINES := {
	&"door": "worried: the last door. the boss is behind it. i think.",
	&"intro": "worried: the last door. the boss room. it has... no boss.",
	&"intro2": "thinking: i made a boss. i know i made a boss.",
	&"shake": "surprised: the kill counter is... shaking?",
	&"count_up": "worried: it's counting up. every kill you made. that's its hp.",
	&"jaw": "surprised: it has a jaw. i didn't draw a jaw.",
	&"p1": "thinking: after it slams, it is open. hit it then.",
	&"eat_arsenal": "panic: it ate your hand!",
	&"eat_auto": "panic: it ate the xp bar!",
	&"eat_survival": "panic: it took your cylinder!",
	&"squeeze": "worried: the frame is closing in. your guns still work!",
	&"down": "happy: it's down! that's it! shipping v1.0, here we-",
	&"wrong": "worried: ...wait. the number's going the wrong way.",
	&"not_mine": "guilty: i didn't do that. that's not mine.",
	&"word": "thinking: one word left. 'attack'. ...it wants turns? press it?",
	&"turn_bars": "worried: i can't see anything. here: numbers. yours, its, and what it does next.",
	&"turn_dodge": "worried: it's winding up. the next one is big. i'm adding a dodge. ...in.",
	&"turn_kit_arsenal": "thinking: your hand. i put your cards in the menu. play one, draw one.",
	&"turn_kit_auto": "thinking: your guns level here too. nova fills the bar, evolve spends it.",
	&"turn_kit_survival": "thinking: your revolver. six rounds. reload costs a turn. count them.",
	&"turn_items": "happy: items: two hotfixes. and a frame. it looked like a spreadsheet.",
	&"turn_last": "panic: its head opened. that's the bug. it hits harder now.",
	&"turn_win": "thinking: i didn't write turns. ...i'm keeping them.",
	&"turn_ship": "happy: v1.0. shipped. for real this time.",
	&"turn_again": "guilty: it got you. every piece is still in. again.",
	&"turn_help": "happy: +15 hp. don't tell it.",
	&"again_p1": "guilty: ow. my fault. it hits hard. again.",
	&"again_p2": "guilty: again? again. it kept what it ate.",
	&"hint_p1": "thinking: the red ring is where it lands. step out, then shoot it while it's open.",
	&"hint_p2": "thinking: same as before, plus the thing it ate. watch the red ring first.",
	&"help_1": "happy: +2 hearts. it can keep the corner.",
	&"help_2": "happy: i trimmed its number.",
	&"help_3": "happy: i hold the frame open for you.",
}

var genre: Node
var boss: CountBoss
var phase: StringName = &""
var path: StringName = &""
var hp_max := 180.0
var help := 0                 ## help steps taken (0-3)
var deaths := 0               ## deaths in the phase the save stands in
var resumed := false          ## this attempt started from a checkpoint (no door, no morph)
var squeezed := false
var eaten := false            ## the genre's HUD piece is in its mouth (P2 on)
var walls_gone := false
var asking := false           ## the help offer is open (the fight waits)
var kills_from := 0           ## the number its HP counts up from (display only)
var skippable := false        ## this beat may be skipped (the fake death; a replay's morphs)
var _clock := 0.0
var _said := {}
var _answer := -1
var _door: DoorGate
var _ended := false
var battle: TurnBattle        ## M65b: the turns (null before them)
var turn_help := 0            ## +15 max HP helps taken in the turns
var won := false
var _think := 0.0
var _win_clock := 0.0
var _resume_phase: StringName = &""   ## the phase a checkpoint start stands in (it waits RESUME_S there)


func setup(p_genre: Node, _session: SessionDef) -> void:
	genre = p_genre
	process_physics_priority = 10
	var def := RunState.path_def()
	path = RunState.live_path()
	var saved := SaveGame.boss()
	help = int(saved.help)
	deaths = int(saved.deaths)
	hp_max = roundf(Tuning.count_hp * (def.boss_hp_mult if def != null else 1.0) * (HELP_HP if help >= 2 else 1.0))
	kills_from = SaveGame.campaign_kills()
	if kills_from <= 0:
		kills_from = KILLS_DEFAULT   # a save from before M65a counted none: the road's usual sum
	EventBus.player_died.connect(_on_player_died)
	var arena: Arena = genre.arena
	if arena.stripped():
		arena.grow_layout(0.0)
	if help >= 1:
		_more_hearts()
	match String(saved.phase):
		"p1":
			resumed = true
			_close_room()
			_make_boss()
			_to(P1)
		"p2":
			resumed = true
			_close_room()
			_make_boss()
			boss.set_hp_ratio(P2_AT)
			if not (deaths >= HELP_FROM and help < 3):
				_squeeze(0.0)   # the frame where it was (an open help offer may hold it open: P2 closes it)
			eaten = true
			_to(P2)
		"turns":
			resumed = true
			_close_room()
			_make_boss()
			boss.set_hp_ratio(0.0)
			_squeeze(0.0)
			eaten = true
			turn_help = int(saved.thp)
			for id in ["down", "wrong", "word"]:   # seen once already: no lines again
				_said["%s/%s" % [DEFEAT, id]] = true
			_to(DEFEAT)
			_clock = D_FLOOR   # seen once already: only the last word plays
			_strip()
		_:
			arena.grow_blocks(NOTCHES.slice(0, 2), 0.0)   # two doorways shut: one door is left
			_to(DOOR)
	if resumed and phase != DEFEAT:
		_resume_phase = phase
		RunState.start_grace(RESUME_S)
		asking = deaths >= HELP_FROM and help < 3
		_say(&"again_p2" if phase == P2 else &"again_p1")
		if deaths >= HELP_FROM:
			_say(&"hint_p2" if phase == P2 else &"hint_p1")
		if asking:
			_offer_help()


func active() -> bool:
	return phase != &"" and phase != DONE


## The strips the frame closes over, in world px (the drawing reads them).
static func squeeze_px() -> Array[Rect2]:
	var out: Array[Rect2] = []
	for r in SQUEEZE:
		out.append(Rect2(r.position * Tuning.TILE, r.size * Tuning.TILE))
	return out


## The room in px (the arena's `room`).
func room_px() -> Rect2:
	var r: Rect2 = genre.arena.def.room
	if r.size.x <= 0.0:
		return genre.arena.bounds
	return Rect2(r.position * Tuning.TILE, r.size * Tuning.TILE)


func home() -> Vector2:
	var r := room_px()
	return r.position + HOME * r.size


## Seconds into the phase.
func clock() -> float:
	return _clock


## 0..1 through the first morph (1 outside it, once it is done; 0 before).
func morph_k() -> float:
	if phase == MORPH1:
		return clampf(_clock / MORPH1_S, 0.0, 1.0)
	return 0.0 if phase in [&"", DOOR, INTRO] else 1.0


## 0..1 through the second morph's growth (after the bite).
func grow_k() -> float:
	if phase == MORPH2:
		return clampf((_clock - EAT_AT) / (MORPH2_S - EAT_AT), 0.0, 1.0)
	return 1.0 if phase in [P2, DEFEAT, TURNS, DONE] else 0.0


## The number on its forehead: the player's kills, counting up to its HP during the morph, then its
## HP. -1: nothing to show (the plate still has it).
func number() -> int:
	if phase == MORPH1:
		var f := smoothstep(0.0, 1.0, clampf((_clock - 2.0) / 1.6, 0.0, 1.0))
		return roundi(lerpf(float(kills_from), hp_max, f))
	if boss == null or phase in [&"", DOOR, INTRO]:
		return -1
	return ceili(boss.hp() - 0.001)


## The kill plate still shows its count (it has not left its corner yet).
func plate_shown() -> bool:
	return phase in [DOOR, INTRO] or (phase == MORPH1 and _clock < 2.0)


## The plate rattles (the first 1.2 s of the morph).
func plate_rattles() -> bool:
	return phase == MORPH1 and _clock < 1.2


func _to(p: StringName) -> void:
	phase = p
	_clock = 0.0
	skippable = p == DEFEAT or (p in [MORPH1, MORPH2] and SaveGame.in_replay())
	RunState.log_event(&"count_phase", {"phase": String(p)})
	phase_changed.emit(p)


func _say(id: StringName) -> void:
	var runner: Variant = genre.shell.get(&"session_runner") if genre != null and genre.shell != null else null
	if runner != null and is_instance_valid(runner) and LINES.has(id):
		(runner as Node).call(&"say", Line.parse(LINES[id]))


func _say_at(id: StringName, at: float) -> void:
	var key := "%s/%s" % [phase, id]
	if _clock >= at and not _said.has(key):
		_said[key] = true
		_say(id)


func _physics_process(delta: float) -> void:
	if genre == null or phase == &"" or phase == DONE or genre.run_loop.is_over():
		return
	if asking:
		if _answer >= 0:
			_take_help(_answer)
		else:
			return   # the offer waits for its answer; nothing attacks
	_clock += delta
	match phase:
		DOOR:
			if _door == null and _clock >= DOOR_AT:
				_open_door()
		INTRO:
			_say_at(&"intro2", 0.6)
			if _clock >= INTRO_S:
				_make_boss()
				_to(MORPH1)
		MORPH1:
			_say_at(&"shake", 0.0)
			_say_at(&"count_up", 2.4)
			if _clock >= MORPH1_S:
				_checkpoint("p1")
				_to(P1)
		P1:
			if not boss.active and not boss.down and _clock >= (RESUME_S if _resume_phase == P1 else 0.0) and boss.hp_ratio() > P2_AT:
				boss.floor_ratio = P2_AT
				boss.enter_fight()
				boss.active = true
				boss.rest(1.2)
			if not resumed:
				_say_at(&"p1", 2.0)
		MORPH2:
			_say_at(StringName("eat_%s" % path) if LINES.has(StringName("eat_%s" % path)) else &"eat_arsenal", 0.0)
			if not eaten and _clock >= EAT_AT:
				eaten = true
				boss.chomp_at = RunState.game_time
			if _clock >= EAT_AT:
				boss.set_radius(lerpf(CountBoss.R_SMALL, CountBoss.R_BIG, grow_k()))
			_say_at(&"squeeze", 1.6)
			if _clock >= MORPH2_S:
				_checkpoint("p2")
				_to(P2)
		P2:
			if not boss.active and not boss.down and _clock >= (RESUME_S if _resume_phase == P2 else 0.0):
				_squeeze(0.0)
				boss.grow_up()
				boss.floor_ratio = 0.0
				boss.enter_fight()
				boss.active = true
				boss.rest(1.2)
		DEFEAT:
			_defeat_step()
		TURNS:
			_turns_step(delta)


func _open_door() -> void:
	var r := room_px()
	var t := float(Tuning.TILE)
	_door = DoorGate.new()
	_door.name = "BossDoor"
	_door.kind = DoorRoad.HARD
	_door.title = "BOSS"
	_door.risk = 3
	_door.bot_pick = true
	genre.world.add_child(_door)
	_door.reach_tiles = DoorRoad.DOOR_REACH
	_door.setup_at(genre.arena, genre.player, Vector2(r.end.x + 0.5 * t, r.position.y + DoorRoad.DOOR_ROWS[1] * t), true)
	_door.reached.connect(_on_door)
	_say(&"door")


## Skip (the page's "skip"): the door is taken, or a skippable beat jumps to its end. False when
## there is nothing to skip.
func skip() -> bool:
	if phase == DOOR and _door != null:
		_on_door()
		return true
	if not skippable:
		return false
	match phase:
		MORPH1:
			_clock = MORPH1_S
		MORPH2:
			_clock = MORPH2_S
		DEFEAT:
			_clock = maxf(_clock, D_WORD)
		_:
			return false
	return true


## Space skips a skippable beat (the fake death once seen; a replay's morphs). In the turns the
## number keys pick a command (Space or Enter: the first one, "press it?").
func _unhandled_input(event: InputEvent) -> void:
	if phase == TURNS and battle != null:
		if event is InputEventKey and event.pressed and not event.echo:
			var k: int = (event as InputEventKey).physical_keycode
			if k >= KEY_1 and k <= KEY_9:
				pick_turn(k - KEY_1)
				get_viewport().set_input_as_handled()
			elif event.is_action_pressed(&"ui_accept"):
				pick_turn(0)
		return
	if skippable and phase in [MORPH1, MORPH2, DEFEAT] and event.is_action_pressed(&"ui_accept"):
		skip()


func _on_door() -> void:
	if phase != DOOR:
		return
	RunState.log_event(&"door", {"room": 1, "offer": ["boss"], "pick": "boss"})
	if is_instance_valid(_door):
		_door.remove_from_group(ExitGate.GROUP)
		_door.queue_free()
	_door = null
	_close_room()
	var r := room_px()
	genre.place_player(Vector2(r.position.x + 2.5 * Tuning.TILE, r.get_center().y))
	RunState.start_grace(Tuning.stage_start_grace)
	_to(INTRO)


## Every doorway is a wall now: the room is shut.
func _close_room() -> void:
	(genre.arena as Arena).grow_blocks(NOTCHES, 0.0)


func _make_boss() -> void:
	if boss != null:
		return
	boss = CountBoss.new()
	boss.name = "TheCount"
	boss.path = path
	boss.hp_max = hp_max
	var m: Array = PATH_MULT.get(path, [1.0, 1.0])
	boss.speed_mult = float(m[0])
	boss.tele_mult = float(m[1])
	boss.room = room_px()
	boss.position = home()
	boss.floored.connect(_on_floored)
	genre.world.add_child(boss)
	var visual := CountVisual.new()
	visual.name = "Skull"
	visual.fight = self
	boss.add_child(visual)


func _on_floored() -> void:
	if phase == P1:
		_clear_shots()
		boss.rest(1.2)
		if help < 3:
			_squeeze(SQUEEZE_S)
		_to(MORPH2)
	elif phase == P2:
		_begin_defeat()


## The frame closes in: border walls grow onto the room (help 3 holds it open).
func _squeeze(seconds: float) -> void:
	if squeezed or help >= 3:
		return
	squeezed = true
	(genre.arena as Arena).grow_blocks(SQUEEZE, seconds)
	if boss != null:
		boss.inset = SQUEEZE_INSET * Tuning.TILE
	RunState.log_event(&"count_squeeze")


func _clear_shots() -> void:
	for n in get_tree().get_nodes_in_group(&"enemy_projectile"):
		if is_instance_valid(n) and not n.is_queued_for_deletion():
			n.queue_free()


func _begin_defeat() -> void:
	_checkpoint("turns")
	boss.leave_fight()
	_clear_shots()
	RunState.start_grace(DEFEAT_S + 30.0)   # nothing hurts in the fake death
	_to(DEFEAT)


func _defeat_step() -> void:
	_say_at(&"down", 0.0)
	_say_at(&"wrong", D_MINUS)
	if _clock >= D_WALLS:
		_strip()
	_say_at(&"word", D_HEARTS)
	if _clock >= DEFEAT_S and battle == null:
		_begin_turns()


# --- The turns (M65b, decisions 4-5) -------------------------------------------------------------

func _begin_turns() -> void:
	var saved := SaveGame.boss()
	battle = TurnBattle.new()
	battle.path = path
	battle.p_max += TurnBattle.HELP_HP * turn_help
	battle.p_hp = battle.p_max
	if int(saved.pieces) > 1:
		battle.restore(int(saved.pieces), bool(saved.last))   # a retry keeps every piece
	battle.unlocked.connect(_on_unlocked)
	battle.acted.connect(func(c: Dictionary, dmg: int) -> void:
		RunState.log_event(&"count_turn", {"turn": battle.turn, "cmd": String(c.id), "dmg": dmg, "hp": battle.b_hp}))
	battle.ended.connect(_on_battle_ended)
	var r := room_px()
	boss.global_position = r.position + TURN_SPOT * r.size
	_to(TURNS)
	skippable = false
	_think = 0.0
	if int(saved.deaths) > 0 and resumed:
		_say(&"turn_again")
		if int(saved.deaths) >= HELP_FROM and turn_help < 3:
			asking = true
			_offer_help()


## The pick for command `i` (a key, a click, the bot). False: not now.
func pick_turn(i: int) -> bool:
	return battle != null and phase == TURNS and not asking and battle.pick(i)


func _turns_step(delta: float) -> void:
	if won:
		_win_clock += delta
		battle.t += delta   # the drawing's clock for the win
		_say_at(&"turn_ship", 2.4)
		if _win_clock >= WIN_S and not _ended:
			_ended = true
			_to(DONE)
			genre.run_loop.end_reason = &"boss"
			genre.run_loop.end(&"win")
		return
	var was_last := battle.last
	battle.step(delta)
	if battle.last and not was_last:
		SaveGame.set_boss_turns(battle.pieces(), true, turn_help)
		_say(&"turn_last")
	if battle.state == TurnBattle.PICK and genre.player != null and genre.player.is_bot():
		_think += delta
		if _think >= BOT_THINK:
			_think = 0.0
			battle.pick(battle.bot_pick())
	else:
		_think = 0.0


func _on_unlocked(f: StringName) -> void:
	SaveGame.set_boss_turns(battle.pieces(), battle.last, turn_help)
	RunState.log_event(&"count_piece", {"piece": String(f), "turn": battle.turn})
	var id := StringName("turn_%s" % f)
	if f == &"kit":
		id = StringName("turn_kit_%s" % path) if LINES.has(StringName("turn_kit_%s" % path)) else &"turn_kit_arsenal"
	_say(id)


func _on_battle_ended(win: bool) -> void:
	if win:
		won = true
		_win_clock = 0.0
		_clock = 0.0
		_said.clear()
		SaveGame.set_boss_turns(battle.pieces(), true, turn_help)
		RunState.log_event(&"count_won", {"turns": battle.turn})
		_say(&"turn_win")
	else:
		var saved := SaveGame.boss()
		SaveGame.set_boss("turns", int(saved.deaths) + 1, help)
		RunState.log_event(&"count_death", {"phase": "turns", "turn": battle.turn})
		genre.run_loop.end(&"lose")


## What its forehead reads: its HP as the kill number; "??" in the turns until the bars are in.
func forehead() -> String:
	if battle != null:
		return str(battle.b_hp) if battle.has.has(&"bars") else "??"
	if phase == DEFEAT:
		return "99"
	var n := number()
	return str(n) if n >= 0 else ""


## The version the turns stand at ("v1.0.0-rc.t3"; "v1.0.0" once won; "" outside the turns).
func rc_version() -> String:
	if battle == null:
		return ""
	return "v1.0.0" if won else "v1.0.0-rc.t%d" % maxi(1, battle.pieces())


## The walls are removed (the first of the things the bugs take).
func _strip() -> void:
	if walls_gone:
		return
	walls_gone = true
	(genre.arena as Arena).drop_walls()
	if genre.player != null:   # real time goes with the walls: nobody walks off the screen
		genre.player.process_mode = Node.PROCESS_MODE_DISABLED


## The fake death's step now: 0 fighting, 1 shattered, 2 the number is 0, 3 it is -1, 4 it is 99,
## 5 it reforms, 6 reformed, 7 walls gone, 8 hearts gone, 9 the bar gone, 10 the genre HUD gone,
## 11 the floor gone, 12 one word is left.
func defeat_step() -> int:
	if phase == DONE or phase == TURNS:
		return 12
	if phase != DEFEAT:
		return 0
	var marks: Array[float] = [0.0, D_ZERO, D_MINUS, D_99, D_REFORM, D_REFORMED, D_WALLS, D_HEARTS, D_BAR, D_GENRE,
			D_FLOOR, D_WORD]
	var step := 0
	for i in marks.size():
		if _clock >= marks[i]:
			step = i + 1
	return step


func _checkpoint(p: String) -> void:
	deaths = 0
	SaveGame.set_boss(p, 0, help)


func _on_player_died() -> void:
	if phase in [P1, P2, MORPH1, MORPH2]:
		var saved := SaveGame.boss()
		SaveGame.set_boss(String(saved.phase), int(saved.deaths) + 1, help)
		RunState.log_event(&"count_death", {"phase": String(phase)})


func _more_hearts() -> void:
	var h := Component.find(genre.player, Health) as Health
	if h != null:
		h.base_max_hp += HELP_HEARTS


# --- Help (decision 7) -------------------------------------------------------------------------

func _offer_help() -> void:
	var shell: Node = genre.shell
	if shell != null and shell.has_method(&"ask_count_help"):
		shell.call(&"ask_count_help", ["go again", "go again, with help"], answer_help)
	else:
		_answer = 0   # no chat (a tool, a bot): go again


## The offer's answer (0 go again, 1 with help), applied on the next sim tick.
func answer_help(i: int) -> void:
	if asking:
		_answer = clampi(i, 0, 1)


func _take_help(i: int) -> void:
	asking = false
	_answer = -1
	var ask: Variant = genre.shell.get(&"count_ask") if genre.shell != null else null
	if ask != null and is_instance_valid(ask) and ask.is_open():
		ask.close(i)   # answered from elsewhere (a tool, a key): the chat's buttons go
	if i != 1:
		return
	if phase == TURNS:   # in the turns help is +15 max HP (decision 7)
		turn_help = mini(3, turn_help + 1)
		battle.p_max += TurnBattle.HELP_HP
		battle.p_hp = battle.p_max
		SaveGame.set_boss("turns", 0, help)
		SaveGame.set_boss_turns(battle.pieces(), battle.last, turn_help)
		RunState.log_event(&"count_help", {"turns": turn_help})
		_say(&"turn_help")
		return
	help = mini(3, help + 1)
	SaveGame.set_boss(String(SaveGame.boss().phase), 0, help)
	deaths = 0
	RunState.log_event(&"count_help", {"help": help})
	match help:
		1:
			_more_hearts()
			var h := Component.find(genre.player, Health) as Health
			if h != null:
				h.heal(HELP_HEARTS)
		2:
			var share := boss.hp_ratio()
			hp_max = roundf(hp_max * HELP_HP)
			boss.hp_max = hp_max
			boss.health.base_max_hp = hp_max
			boss.set_hp_ratio(share)
		3:
			pass   # the frame is held open from the next second morph (a P2 start keeps the closed frame)
	_say(StringName("help_%d" % help))
