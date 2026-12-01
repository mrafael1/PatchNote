class_name CountVisual
extends Node2D
## M65a (PLAN 0.13): THE COUNT's drawing, a child of its body (CountBoss). It reads the fight
## (CountFight: the phase and its clock) and the body (its radius, attacks, hits) and draws the
## skull with CountArt in the look that is on: the morph out of the kill plate, the slam's ring and
## blast, the path attack's beam, the piece it eats, the frame closing in (FLAT: desktop windows),
## the fake death (thrown apart, the number 0 / -1 / 99, back together) and, on a layer of its own,
## the boss bar and the last word. Presentation only: nothing here feeds the sim. No RNG.

const FLAT_PLATE := Vector2(70, 22)   ## FLAT: the HUD line's "Kills" (game viewport px)
const BLAST_S := 0.45
const FLASH_S := 0.05
const THROW: Dictionary = {&"horn_l": Vector2(-150, -120), &"horn_r": Vector2(150, -120), &"arm_l": Vector2(-190, 40),
		&"arm_r": Vector2(190, 40), &"jaw": Vector2(0, 150), &"head": Vector2(-30, -120), &"crown": Vector2(40, -170)}

var fight: CountFight
var boss: CountBoss
var _void: Node2D
var _layer: CanvasLayer
var _over: Control
var _blast_at := -10.0
var _blast_pos := Vector2.ZERO
var _squeeze_at := -1.0
var _plate_world := Vector2.ZERO
var _dock_world := Vector2.ZERO


func _ready() -> void:
	boss = get_parent() as CountBoss
	z_index = 1
	CountShow.reset()
	CountShow.live = true
	if boss != null:
		boss.landed.connect(_on_landed)
	_void = Node2D.new()
	_void.name = "Void"
	_void.z_as_relative = false
	_void.z_index = -5
	_void.draw.connect(_draw_void)
	add_child(_void)
	_layer = CanvasLayer.new()
	_layer.layer = 40
	add_child(_layer)
	_over = Control.new()
	_over.name = "CountOverlay"
	_over.set_anchors_preset(Control.PRESET_FULL_RECT)
	_over.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_over.draw.connect(_draw_over)
	_over.gui_input.connect(_on_over_input)
	_layer.add_child(_over)


func _exit_tree() -> void:
	CountShow.reset()


func _on_landed(at: Vector2) -> void:
	_blast_at = RunState.game_time
	_blast_pos = at


func look() -> StringName:
	return CountArt.look_of(Skins.current_name())


func _vp_to_world(p: Vector2) -> Vector2:
	return get_canvas_transform().affine_inverse() * p


func _process(_delta: float) -> void:
	if fight == null or boss == null:
		return
	var step := fight.defeat_step()
	CountShow.eaten = fight.eaten
	CountShow.cut = 3 if step >= 10 else (2 if step >= 9 else (1 if step >= 8 else 0))
	if fight.phase == CountFight.MORPH2 and fight.clock() < CountFight.EAT_AT:
		CountShow.eat_k = fight.clock() / CountFight.EAT_AT
	else:
		CountShow.eat_k = -1.0
	if fight.phase == CountFight.MORPH1 and fight.clock() < 2.0 or fight.phase in [CountFight.DOOR, CountFight.INTRO]:
		var p := CountShow.plate_vp
		if p == CountShow.NOWHERE:
			var player: Node2D = fight.genre.player
			_plate_world = _vp_to_world(FLAT_PLATE) if look() == CountArt.OFF or player == null \
					else player.global_position + Vector2(30, -14)
		else:
			_plate_world = _vp_to_world(p)
	if not fight.eaten:
		_dock_world = _vp_to_world(CountShow.dock_vp) if CountShow.dock_vp != CountShow.NOWHERE \
				else _vp_to_world(Vector2(get_viewport_rect().size.x * 0.5, get_viewport_rect().size.y - 30.0))
	CountShow.mouth_vp = get_canvas_transform() * (boss.global_position + Vector2(0, boss.radius * 0.6))
	var pl: Node2D = fight.genre.player
	if pl != null and is_instance_valid(pl):
		pl.visible = step < 11   # the floor goes: the turns have no body to walk
	_over.mouse_filter = Control.MOUSE_FILTER_STOP if fight.phase == CountFight.TURNS else Control.MOUSE_FILTER_IGNORE
	if fight.squeezed and _squeeze_at < 0.0:
		_squeeze_at = RunState.game_time
	queue_redraw()
	_void.queue_redraw()
	_over.queue_redraw()


## The skull's state now: CountArt.draw_skull's dictionary, plus "at" (local px).
func state() -> Dictionary:
	var c := fight.clock()
	var t := RunState.game_time
	var calm := SaveGame.reduce_flashing()
	var s := {"R": boss.radius, "jaw": 1.0, "horns": 1.0, "arms": 1.0, "eyes": 1.0, "cracks": 1.0, "crown": 0.0,
			"eaten": &"", "open": boss.is_open(), "num": "", "at": Vector2.ZERO,
			"flash": not calm and t - boss.hit_at < FLASH_S,
			"chomp": clampf(1.0 - (t - boss.chomp_at) / 0.25, 0.0, 1.0),
			"wob": 0.0 if calm else sin(t * 3.0) * boss.radius * 0.06, "spin": t * 1.5}
	s.num = fight.forehead()
	var b := fight.battle
	if b != null:   # the turns: it stands still; a guard closes it, off balance opens it
		s.wob = 0.0
		s.open = bool(b.intent().get("weak", false)) and b.has.has(&"bars") and not b.over()
		s.up = 1.0 if b.intent().id == &"crunch" and b.state != TurnBattle.WIN else 0.0
		s.chomp = clampf(1.0 - b.t / 0.4, 0.0, 1.0) if b.state == TurnBattle.PICK and b.turn > 0 else 0.0
		s.flash = not calm and b.state == TurnBattle.ENEMY and b.t < 0.12 and b.last_text.begins_with("-")
		if b.state == TurnBattle.WIN:
			s.eyes = 0.0
	if boss.slam_telling():
		s["up"] = clampf(boss.st / 0.3, 0.0, 1.0)
	match fight.phase:
		CountFight.MORPH1:
			var from := to_local(_plate_world)
			if c < 2.0:
				s.R = lerpf(4.0, 16.0, clampf((c - 1.2) / 0.8, 0.0, 1.0)) if c >= 1.2 else 0.0
				s.at = from + Vector2(0, -6.0 * clampf((c - 1.2) / 0.8, 0.0, 1.0))
				s.num = ""
			else:
				var k := smoothstep(0.0, 1.0, clampf((c - 2.0) / 1.6, 0.0, 1.0))
				s.R = lerpf(16.0, CountBoss.R_SMALL, k)
				s.at = (from + Vector2(0, -6)).lerp(Vector2.ZERO, k)
			s.cracks = clampf((c - 3.6) / 1.0, 0.0, 1.0)
			s.jaw = clampf((c - 4.6) / 0.4, 0.0, 1.0)
			s.horns = clampf((c - 4.9) / 0.4, 0.0, 1.0)
			s.arms = clampf((c - 5.2) / 0.4, 0.0, 1.0)
			s.eyes = clampf((c - 5.6) / 0.3, 0.0, 1.0)
		CountFight.MORPH2:
			var g := fight.grow_k()
			s.horns = 1.0 + 0.6 * g
			s.crown = g
			if fight.eaten:
				s.eaten = fight.path
			else:
				s.chomp = 1.0   # its mouth is open for the piece
		CountFight.P2, CountFight.DEFEAT, CountFight.TURNS, CountFight.DONE:
			s.horns = 1.6
			s.crown = 1.0
			s.eaten = fight.path
	return s


func _draw() -> void:
	if fight == null or boss == null or fight.phase in [&"", CountFight.DOOR, CountFight.INTRO]:
		return
	var lk := look()
	var t := RunState.game_time
	var calm := SaveGame.reduce_flashing()
	_draw_squeeze(lk)
	# The slam: where it lands, then the blast.
	if boss.slam_telling():
		var k := clampf(boss.st / (CountBoss.SLAM_TELL * boss.tele_mult), 0.0, 1.0)
		var at := to_local(boss.target)
		var red := CountArt.col(lk, "eye")
		draw_circle(at, CountBoss.SLAM_R, Color(red, 0.12 + 0.18 * k))
		draw_circle(at, CountBoss.SLAM_R * k, Color(red, 0.22))
		draw_arc(at, CountBoss.SLAM_R, 0.0, TAU, 48, red, 4.0)
	if t - _blast_at < BLAST_S:
		var k := (t - _blast_at) / BLAST_S
		var at := to_local(_blast_pos)
		draw_arc(at, CountBoss.SLAM_R * (0.5 + 0.7 * k), 0.0, TAU, 48, Color(CountArt.col(lk, "gold"), 1.0 - k), 3.0 if calm else 8.0 * (1.0 - k) + 2.0)
	# The XP bar as a beam.
	var beam := boss.beam_state()
	if beam >= 0:
		var d := Vector2.from_angle(boss.beam_angle)
		var xp := CountArt.col(lk, "xp")
		if beam == 0:
			draw_line(d * boss.radius, d * CountBoss.BEAM_REACH, Color(xp, 0.55), 3.0)
		else:
			draw_line(d * boss.radius, d * CountBoss.BEAM_REACH, Color(xp, 0.45), CountBoss.BEAM_HALF * 2.0 + 10.0)
			draw_line(d * boss.radius, d * CountBoss.BEAM_REACH, xp, CountBoss.BEAM_HALF * 2.0)
			draw_line(d * boss.radius, d * CountBoss.BEAM_REACH, CountArt.col(lk, "white"), CountBoss.BEAM_HALF * 0.6)
	var s := state()
	var c := fight.clock()
	if fight.phase == CountFight.DEFEAT and c < CountFight.D_REFORMED:
		# Thrown apart, then back together.
		var k := clampf(c / 0.6, 0.0, 1.0) if c < CountFight.D_REFORM \
				else 1.0 - smoothstep(0.0, 1.0, (c - CountFight.D_REFORM) / (CountFight.D_REFORMED - CountFight.D_REFORM))
		s.num = ""
		s.eyes = 0.0 if c < CountFight.D_REFORM else 1.0 - k
		s.open = false
		for part: StringName in CountArt.PARTS:
			var off: Vector2 = THROW[part]
			CountArt.draw_skull(self, off * k + Vector2(0, 60.0 * k * k), s, lk, part)
		if c >= CountFight.D_ZERO:
			var txt := "0" if c < CountFight.D_MINUS else ("-1" if c < CountFight.D_99 else "99")
			var jit := Vector2.ZERO if calm or c < CountFight.D_MINUS else Vector2(sin(t * 61.0), cos(t * 47.0)) * 3.0
			CountArt.number(self, Vector2(0, 50) + jit, txt, 96, CountArt.col(lk, "eye"), CountArt.col(lk, "ink"))
	else:
		var at: Vector2 = s.at
		var bt := fight.battle
		if bt != null and (bt.last or bt.state == TurnBattle.SPLIT) and not bt.state == TurnBattle.WIN:
			# The last form: the top of the skull lifts off and the BUG shows inside.
			var k := clampf(bt.t / TurnBattle.SPLIT_S, 0.0, 1.0) if bt.state == TurnBattle.SPLIT else 1.0
			CountArt.draw_skull(self, at, s, lk)
			CountArt.draw_bug(self, at, float(s.R), k, 0 if calm else int(t * 8.0), lk)
			s.num = ""
			CountArt.draw_skull(self, at + Vector2(0, -float(s.R) * 0.5 * k), s, lk, &"crown")
		elif bt != null and bt.state == TurnBattle.WIN:
			var k := clampf(bt.t / 1.2, 0.0, 1.0)
			s.num = "0"
			for part: StringName in CountArt.PARTS:
				var off: Vector2 = THROW[part]
				CountArt.draw_skull(self, at + off * k * 0.8 + Vector2(0, 900.0 * k * k), s, lk, part)
		elif float(s.R) > 0.0:
			CountArt.draw_skull(self, at, s, lk)
		if bt != null and bt.last_text != "" and bt.t < 0.9 and bt.state in [TurnBattle.ENEMY, TurnBattle.SPLIT, TurnBattle.WIN]:
			CountArt.number(self, at + Vector2(float(s.R) * 1.5, -20.0 - 30.0 * bt.t), bt.last_text, 34,
					CountArt.col(lk, "gold"), CountArt.col(lk, "ink"))
	# The piece it eats flies to its mouth.
	if CountShow.eat_k >= 0.0:
		var k := smoothstep(0.0, 1.0, CountShow.eat_k)
		var p := to_local(_dock_world).lerp(Vector2(0, boss.radius * 0.6), k) + Vector2(0, -80.0 * sin(k * PI))
		var sz := lerpf(1.0, 0.45, k)
		draw_set_transform(p, k * 2.4, Vector2(sz, sz))
		var ink := CountArt.col(lk, "ink")
		match fight.path:
			&"auto":
				draw_rect(Rect2(-64, -9, 128, 18), ink)
				draw_rect(Rect2(-60, -5, 76, 10), CountArt.col(lk, "xp"))
			&"survival":
				draw_circle(Vector2.ZERO, 26.0, ink)
				for i in 6:
					draw_circle(Vector2.from_angle(TAU * i / 6.0) * 15.0, 5.5, CountArt.col(lk, "gold"))
			_:
				for i in 2:
					draw_rect(Rect2(-40 + i * 34, -28, 44, 56), ink)
					draw_rect(Rect2(-36 + i * 34, -24, 36, 48), CountArt.col(lk, "paper"))
					draw_rect(Rect2(-26 + i * 34, -10, 16, 20), CountArt.col(lk, "suit"))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## The frame over the tiles that closed in (the arena grew the walls; this is what they look like).
func _draw_squeeze(lk: StringName) -> void:
	if _squeeze_at < 0.0 or fight.walls_gone:
		return
	var k := clampf((RunState.game_time - _squeeze_at) / CountFight.SQUEEZE_S, 0.0, 1.0)
	var titles := ["notes.txt - untitled", "boss_final_v2.gd", "todo", "kills.log", "untitled (2)", "help"]
	var strips := CountFight.squeeze_px()
	for i in strips.size():
		var r := Rect2(to_local(strips[i].position), strips[i].size)
		if lk == CountArt.OFF:
			var slide := (1.0 - k) * 60.0
			var dir := Vector2(0, -1) if i == 0 else (Vector2(0, 1) if i == 1 else (Vector2(-1, 0) if i % 2 == 0 else Vector2(1, 0)))
			CountArt.draw_window(self, Rect2(r.position + dir * slide, r.size), titles[i])
		else:
			if k > 0.0:
				CountArt.draw_frame_strip(self, r, lk)


## The floor goes (the fake death's last removal): the look's void under everything that is left.
func _draw_void() -> void:
	if fight == null or fight.defeat_step() < 11:
		return
	var r := get_viewport_rect()
	var inv := get_canvas_transform().affine_inverse()
	_void.draw_rect(Rect2(_void.to_local(inv * r.position) - Vector2(200, 200), r.size + Vector2(400, 400)), CountArt.col(look(), "void"))


## The game view's own layer: the boss bar (its HP a second time), the last word, the skip hint.
func _draw_over() -> void:
	if fight == null or boss == null:
		return
	var lk := look()
	var size := _over.size
	var step := fight.defeat_step()
	if fight.phase in [CountFight.P1, CountFight.MORPH2, CountFight.P2] or (fight.phase == CountFight.DEFEAT and step < 9):
		var w := minf(640.0, size.x - 40.0)
		# A side column puts the AI's bubble over the view's top: the bar goes to the bottom there.
		var by := size.y - 58.0 if HudStyle.layout() in [HudStyle.SIDE, HudStyle.LEFT] else 12.0
		CountArt.draw_bar(_over, Rect2((size.x - w) * 0.5, by, w, 46.0), "THE COUNT", boss.hp_ratio(), CountFight.P2_AT, lk)
	if fight.battle != null:
		_draw_turns(lk, size)
		return
	if step >= 12:
		var blink := SaveGame.reduce_flashing() or fmod(RunState.game_time, 1.0) < 0.6 or fight.phase == CountFight.DONE
		CountArt.number(_over, Vector2(size.x * 0.5, size.y - 90.0), "> ATTACK" if blink else "  ATTACK", 40,
				CountArt.col(lk, "text"), CountArt.col(lk, "ink"))
	if fight.skippable and fight.phase != CountFight.DONE and step < 12:
		CountArt.number(_over, Vector2(size.x - 110.0, size.y - 18.0), "space: skip", 20, CountArt.col(lk, "text"), CountArt.col(lk, "ink"))


# --- The turns (M65b) ----------------------------------------------------------------------------

var _cmd_rects: Array[Rect2] = []


func _on_over_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		for i in _cmd_rects.size():
			if _cmd_rects[i].has_point(event.position):
				fight.pick_turn(i)
				_over.accept_event()
				return


## The battle screen, as much of it as exists: turn 1 is one word. Then the numbers and its next
## move, the dodge, the kit, the items and the frame; each new piece wears a NEW ring for a moment.
func _draw_turns(lk: StringName, size: Vector2) -> void:
	var b := fight.battle
	var ink := CountArt.col(lk, "ink")
	var txt := CountArt.col(lk, "text")
	var gold := CountArt.col(lk, "gold")
	var red := CountArt.col(lk, "eye")
	var mint := CountArt.col(lk, "mint")
	var framed := b.has.has(&"items")
	var calm := SaveGame.reduce_flashing()
	var fresh := b.new_for > 0.0
	if b.state == TurnBattle.WIN and fight.won:   # it is over: only the notes
		var np := Rect2(size.x * 0.5 - 330.0, size.y * 0.3, 660.0, 220.0)
		CountArt.panel(_over, np, lk)
		CountArt.number(_over, Vector2(size.x * 0.5, np.position.y + 70.0), "v1.0.0 shipped", 54, gold, ink)
		var notes := ["- the boss: THE COUNT (it counted every kill)", "- turns: enabled. not by me.", "- kept: the battle screen. for later."]
		for i in notes.size():
			CountArt.text(_over, np.position + Vector2(60.0, 118.0 + i * 32.0), notes[i], 22, red if i == 1 else txt)
		_cmd_rects.clear()
		return
	# Its bar and its next move.
	if b.has.has(&"bars"):
		var w := minf(640.0, size.x - 40.0)
		CountArt.draw_bar(_over, Rect2((size.x - w) * 0.5, 12.0, w, 46.0), "THE COUNT", float(b.b_hp) / b.b_max,
				float(TurnBattle.LAST_HP) / b.b_max, lk)
		if not b.over():
			var say := "next: " + String(b.intent().say)
			CountArt.number(_over, Vector2(size.x * 0.5, 90.0), say, 26, gold if b.intent().id == &"crunch" else txt, ink)
		if fresh and b.newest == &"bars":
			_new_ring(Rect2((size.x - w) * 0.5 - 8.0, 6.0, w + 16.0, 94.0), lk)
	# The menu.
	var cs := b.commands()
	var row := 46.0
	var mw := 470.0 if b.has.has(&"bars") else 260.0
	# Right of the AI's bubble (bottom left on BOTTOM, the default), left of the player's box.
	var m := Rect2(size.x * 0.33, size.y - 40.0 - row * cs.size() - 20.0, mw, row * cs.size() + 20.0)
	if framed:
		CountArt.panel(_over, m, lk)
	_cmd_rects.clear()
	for i in cs.size():
		var c := cs[i]
		var r := Rect2(m.position.x + 10.0, m.position.y + 10.0 + i * row, m.size.x - 20.0, row)
		_cmd_rects.append(r)
		var ok := b.usable(c) or b.state != TurnBattle.PICK
		var col := txt if ok else Color(txt, 0.4)
		var label := ("> " if cs.size() == 1 else "%d  " % (i + 1)) + String(c.name).to_upper()
		if cs.size() == 1 and not calm and fmod(RunState.game_time, 1.0) > 0.6 and b.state == TurnBattle.PICK:
			label = "  " + String(c.name).to_upper()
		CountArt.text(_over, r.position + Vector2(8, 34), label, 34, col, true)
		if b.has.has(&"bars"):
			CountArt.text(_over, r.position + Vector2(215, 32), String(c.info), 22, Color(col, 0.75 * col.a))
		if fresh and c.key == b.newest and b.newest != &"attack":
			_new_ring(r.grow(2.0), lk)
	# Yours: the HP, and the kit's resource.
	if b.has.has(&"bars"):
		var p := Rect2(size.x - 368.0, size.y - 132.0, 320.0, 92.0)
		if framed:
			CountArt.panel(_over, p, lk)
		CountArt.text(_over, p.position + Vector2(14, 32), "YOU  %d / %d" % [b.p_hp, b.p_max], 28, txt, true)
		CountArt.meter(_over, Rect2(p.position + Vector2(14, 42), Vector2(p.size.x - 28.0, 14.0)), float(b.p_hp) / b.p_max, "mint", lk)
		if b.has.has(&"kit"):
			match b.path:
				&"auto":
					CountArt.text(_over, p.position + Vector2(14, 80), "XP", 16, txt)
					CountArt.meter(_over, Rect2(p.position + Vector2(48, 68), Vector2(p.size.x - 62.0, 12.0)), b.xp, "xp", lk)
				&"survival":
					for i in 6:
						_over.draw_circle(p.position + Vector2(24 + i * 22, 74), 7.0, gold if i < b.rounds else Color(txt, 0.25))
				_:
					CountArt.text(_over, p.position + Vector2(14, 80), "next card: " + String(TurnBattle.DECK[b.drawn % TurnBattle.DECK.size()]), 20, txt)
		if b.state == TurnBattle.PICK and b.last_text != "" and b.t < 0.9 and b.turn > 0:
			CountArt.number(_over, p.position + Vector2(p.size.x - 50.0, -12.0 - 20.0 * b.t), b.last_text, 30, red, ink)
	if framed:   # the battle frame
		_over.draw_rect(Rect2(14.0, 68.0 if not b.has.has(&"bars") else 104.0, size.x - 28.0, size.y - 82.0 - (36.0 if b.has.has(&"bars") else 0.0)).grow(-2.0),
				CountArt.col(lk, "frame"), false, 3.0)
	# The version, and the patch slip while a piece lands.
	CountArt.text(_over, Vector2(size.x - 16.0 - CountArt.text_w(fight.rc_version(), 24), size.y - 14.0), fight.rc_version(), 24, mint)
	if b.state == TurnBattle.UNLOCK:
		var slip := "PATCH t%d  " % b.pieces() + _patch_text(b)
		var sw := CountArt.text_w(slip, 26, true) + 36.0
		var k := clampf(b.t / 0.3, 0.0, 1.0)
		var sr := Rect2((size.x - sw) * 0.5, size.y * 0.5 + 40.0 - 20.0 * k, sw, 46.0)
		CountArt.panel(_over, sr, lk)
		CountArt.text(_over, sr.position + Vector2(18, 33), slip, 26, gold, true)
	if fight.asking:
		CountArt.number(_over, Vector2(size.x * 0.5, size.y * 0.5), "answer in the chat", 22, txt, ink)


func _patch_text(b: TurnBattle) -> String:
	match b.newest:
		&"bars":
			return "+ hp bars, + its next move"
		&"dodge":
			return "+ dodge"
		&"kit":
			return {&"auto": "+ nova and evolve (xp as a resource)", &"survival": "+ fire and reload (6 rounds as a resource)"}.get(b.path,
					"+ your hand as commands (play a card, draw the next)")
		&"items":
			return "+ items (hotfix x2), + the battle screen"
	return ""


func _new_ring(r: Rect2, lk: StringName) -> void:
	var gold := CountArt.col(lk, "gold")
	var pulse := 0.0 if SaveGame.reduce_flashing() else 3.0 * absf(sin(RunState.game_time * 5.0))
	_over.draw_rect(r.grow(pulse), gold, false, 3.0)
	CountArt.number(_over, Vector2(r.end.x - 34.0, r.position.y + 4.0), "NEW", 16, gold, CountArt.col(lk, "ink"))
