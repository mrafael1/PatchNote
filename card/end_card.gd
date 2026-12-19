class_name EndCard
extends Node2D
## M144 (mockup v49e, owner 2026-12-16: "perfect build it"): the run's end as a SYSOP OS report window
## (KitEnd draws it). The beats, in real time (the run's slow-downs do not slow it), about 4 s:
## - 0.00 the window is there: title, stage line, stage strip, empty numbers ("-");
## - ROW0, then every STEP: a row lights (the desktop's pick blue) and counts 0 -> its value in COUNT s,
##   easing out, a soft tick per step; BEST lands with its row when a record fell;
## - then the BYTES box lights gold and counts in big digits;
## - the chips drop into their sockets 0.1 s apart, the tags clip on, SYSOP types his line, NEW IN
##   CODEX pops each combo found for the first time;
## - the buttons: RUN AGAIN (ENTER) lit, HUB (SPACE); left / right (the pad's d-pad and stick, through
##   PadCursor's arrows) moves the pick, Enter / the pad's confirm takes it, a click takes a button.
## Any key, button or click before the end skips to the finished card (and does nothing else).
## reduce_flashing: no lit row, no gold box, no drops or pops (things just appear); the count stays.
## Looks only: no RNG (SYSOP's line is picked by a hash of the run), nothing of the run's play.

signal chosen(which: StringName)   ## &"again" or &"hub"

const ROW0 := 0.35       ## the first row starts counting
const STEP := 0.5        ## ...the next one this much later
const COUNT := 0.4       ## a count's length
const CHIP_GAP := 0.1    ## between two chips dropping in
const TAG_GAP := 0.12    ## between two tags clipping on
const TYPE := 0.7        ## a line of SYSOP's typing
const POP := 0.15        ## between two codex icons
const FALL := 0.12       ## a chip's drop, a codex icon's pop
const TICK := 0.06       ## s between two count ticks
const MODES := {"run": "RUN 1-7", "quick": "RUN 1-4"}
## The stages as SYSOP names them (the BOOT SECTOR is its BIOS screen: the short name fits his line).
const STAGE_NAMES: Array[String] = ["THE BIOS", "THE BOARD", "THE HEAP", "THE KERNEL", "THE RASTER", "THE NETWORK", "THE SOURCE"]
## SYSOP's closing lines, two rows each, per ending (%s: the stage's number or name where asked).
const LINES := {
	"clean": [["STAGE %s IS GREEN. THE BUGS", "ARE TAKING NOTES."], ["SECTOR CLEAN. I LOGGED IT", "UNDER MY OWN NAME."],
		["CLEAN BUILD. NOBODY", "BELIEVES IT EITHER."]],
	"crash": [["SEGFAULT IN %s.", "I SAW NOTHING. REBOOT?"], ["CORE DUMPED. I WILL SWEEP", "IT UNDER THE DESK."],
		["THE UNIT IS DOWN. HAVE", "YOU TRIED AGAIN?"]],
	"shipped": [["SHIPPED. NOBODY READS THE", "PATCH NOTES ANYWAY."], ["V1.0 IS OUT. QUICK,", "BEFORE THE BUG REPORTS."],
		["IT COMPILES. IT RUNS.", "DO NOT TOUCH IT."]],
}

var data := {}
var age := 0.0
var manual := false             ## tests and captures drive the clock with advance()
var sel := 0                    ## the lit button: 0 RUN AGAIN, 1 HUB
var taken := &""                ## what was taken (tests)
var ticks := 0                  ## count ticks played (tests)
var _last := -1
var _tick_at := -1.0
var _typed := 0
var _hint := ""


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	process_mode = Node.PROCESS_MODE_ALWAYS


# --- the card's data -------------------------------------------------------------------------------

## The card for `g`'s run as it ended. `beat`: the records it beat (CardProfile.record_run).
static func data_of(g: CardGame, beat: Array = []) -> Dictionary:
	var how := "shipped" if g.shipped and g.ended == &"clean" else ("clean" if g.ended == &"clean" else "crash")
	var sum := g.summary()
	var diff := String(sum["difficulty"]).to_upper()
	var n := CardGame.shown_stage(g.last_stage())
	var s := CardGame.shown_stage(g.stage_no)
	var run := "RUN 1-%d" % n
	var d := {"how": how, "crash": how == "crash", "stages": n, "run": run}
	match how:
		"clean":
			d.merge({"title": "STAGE CLEAN", "ramp": "gold", "bar": "bar", "path": "C:/%s/REPORT.LOG" % run,
				"sub": "STAGE %d . %s PATCHED . %s" % [s, KitStage.boss_title(g.stage_no), diff], "done": s, "at": s,
				"pane": "THE RUN", "status": "LOG SAVED.", "face": "happy"})
		"crash":
			d.merge({"title": "CRASHED", "ramp": "red", "bar": "run_bar", "path": "FATAL ERROR - REPORT.LOG",
				"sub": "STAGE %d . ROOM %d . %s" % [s, g.current + 1, diff], "done": s - 1, "at": s,
				"pane": "CRASH LOG", "status": "CORE DUMPED.", "face": "worried"})
		_:
			d.merge({"title": "V1.0 SHIPPED", "ramp": "gold", "bar": "gold", "path": "C:/%s/RELEASE.LOG" % run,
				"sub": "%s . %s PATCHED . %s" % [run, KitStage.boss_title(g.stage_no), diff], "done": n, "at": n,
				"pane": "THE RUN", "status": "BUILD OK.", "face": "happy"})
	d["sockets"] = g.card.size() if g.card != null else 4
	var chips: Array = []
	if g.card != null:
		var ids := g.card.ids()
		var states := g.card.states()
		for i in ids.size():
			if ids[i] != "":
				chips.append([ids[i], maxi(0, states[i])])
	d["chips"] = chips
	d["tags"] = tags_of(g.end_passives())
	var codex: Array = []
	codex.append_array(g.codex_new)
	d["codex"] = codex
	d["vals"] = [int(sum["rooms"]), int(sum["kills"]), int(sum["bits"]), g.combos_run.size(), int(sum["seconds"])]
	d["bytes"] = g.bytes_run
	var best: Array = []
	for key: String in beat:
		best.append({"bugs": 1, "bits": 2, "ship_s": 4}.get(key, -1))
	d["best"] = best
	d["line"] = line_of(how, s, g.run_seed, int(sum["kills"]), int(sum["bits"]))
	return d


## The passives' name tags, [name, ramp], in the buff bar's order (one per name): a secret combo
## lime, a legendary gold, a snap in its link's colour (CardCombos.LINKS; orange when unknown).
static func tags_of(passives: Array) -> Array:
	var out: Array = []
	var seen := {}
	for p: Dictionary in passives:
		var name := String(p["name"])
		if seen.has(name):
			continue
		seen[name] = true
		var ramp := "orange"
		if String(p["kind"]) == "secret":
			ramp = "gold" if CardCombos.legendary(name) else "lime"
		else:
			for row: Array in CardCombos.LINKS:
				if String(row[0]) == name:
					ramp = String(row[5])
		out.append([name, ramp])
	return out


## SYSOP's two lines for ending `how`: one of LINES' by a hash of the run (never a RunState stream).
static func line_of(how: String, stage_shown: int, seed_n: int, kills: int, bits: int) -> Array:
	var pool: Array = LINES[how]
	var l: Array = pool[KitArt.hash3(seed_n, kills, bits) % pool.size()]
	var out: Array = []
	for row: String in l:
		var said := row
		if row.contains("%s"):
			said = row % (str(stage_shown) if how == "clean" else STAGE_NAMES[clampi(stage_shown - 1, 0, STAGE_NAMES.size() - 1)])
		out.append(said)
	return out


# --- the beats --------------------------------------------------------------------------------------

static func ease_out(u: float) -> float:
	u = clampf(u, 0.0, 1.0)
	return 1.0 - pow(1.0 - u, 3.0)


## When each beat starts (s): bytes, chips, tags, line, codex, btns, and the end.
static func beats(d: Dictionary) -> Dictionary:
	var bytes := ROW0 + KitEnd.ROWS.size() * STEP
	var chips := bytes + COUNT + 0.15
	var tags := chips + (d.get("chips", []) as Array).size() * CHIP_GAP
	var codex := tags + (d.get("tags", []) as Array).size() * TAG_GAP
	var btns := codex + 0.75
	var icons := mini((d.get("codex", []) as Array).size(), KitEnd.CODEX_MAX)
	var end := maxf(btns, maxf(chips + 2.0 * TYPE, codex + POP + icons * POP + FALL))
	return {"bytes": bytes, "chips": chips, "tags": tags, "line": chips, "codex": codex, "btns": btns, "end": end}


func finished() -> bool:
	return age >= float(beats(data)["end"])


## Straight to the finished card. False when it already was.
func skip() -> bool:
	if finished():
		return false
	age = float(beats(data)["end"])
	queue_redraw()
	return true


## Row `i` (KitEnd.ROWS.size(): the BYTES box) is lit at `t` (-1 under reduce_flashing).
func lit_at(t: float) -> int:
	if SaveGame.reduce_flashing():
		return -1
	var lit := -1
	for i in KitEnd.ROWS.size():
		if t >= ROW0 + i * STEP and t < ROW0 + i * STEP + COUNT + 0.06:
			lit = i
	var b := float(beats(data)["bytes"])
	if t >= b and t < b + COUNT + 0.3:
		lit = KitEnd.ROWS.size()
	return lit


## Row `i`'s figure at `t` ("-" before it counts).
func row_text(i: int, t: float) -> String:
	var st := ROW0 + i * STEP
	if t < st:
		return "-"
	var v := int((data.get("vals", [0, 0, 0, 0, 0]) as Array)[i])
	var n := roundi(v * ease_out((t - st) / COUNT))
	return "%d:%02d" % [n / 60, n % 60] if i == 4 else str(n)


func bytes_text(t: float) -> String:
	var b := float(beats(data)["bytes"])
	return "" if t < b else "+%d" % roundi(int(data.get("bytes", 0)) * ease_out((t - b) / COUNT))


## The controls hint on the status line, in the pad's names while the pad is played.
static func hint() -> String:
	if Mobile.is_mobile():
		return "TAP A BUTTON."
	if InputSetup.pad_used:
		return "D-PAD + %s. %s: HUB." % [InputSetup.button_name(InputSetup.confirm_button()), InputSetup.button_name(InputSetup.back_button())]
	return "ARROWS + ENTER. SPACE: HUB."


## Moves the card's clock by `real` seconds (its ticks and typing sound as it goes).
func advance(real: float) -> void:
	if finished():
		return
	age += real
	var b := beats(data)
	var counting := false
	for i in KitEnd.ROWS.size() + 1:
		var st := ROW0 + i * STEP if i < KitEnd.ROWS.size() else float(b["bytes"])
		if age >= st and age < st + COUNT:
			counting = true
	if counting and age - _tick_at >= TICK:
		_tick_at = age
		ticks += 1
		Sound.ui(&"hub_hover", 1.0 + 0.04 * float(ticks % 8))   # M140's drive-head tick, set B HARDWARE
	var typed := 0
	var line: Array = data.get("line", [])
	for k in line.size():
		typed += int(String(line[k]).length() * clampf((age - float(b["line"]) - k * TYPE) / TYPE, 0.0, 1.0))
	if typed / 3 > _typed / 3:
		Sound.ui(&"hub_type")
	_typed = typed
	queue_redraw()


func _process(_delta: float) -> void:
	var now := Time.get_ticks_msec()
	var dt := mini(now - _last, 50) / 1000.0 if _last >= 0 else 0.0
	_last = now
	if not manual:
		advance(dt)
	var h := hint()
	if h != _hint:
		_hint = h   # the pad was picked up or put down: the status line follows
		queue_redraw()


# --- input ------------------------------------------------------------------------------------------

## The button under `at` (the window's art px), -1 none.
func button_at(at: Vector2) -> int:
	if at == Vector2.INF or not finished():
		return -1
	for i in 2:
		if Rect2(KitEnd.button_rect(i)).has_point(at):
			return i
	return -1


## The run's input while the card is up; `at`: a mouse event's point on the window (art px). Before
## the end any press skips (and is spent); then the arrows pick, Enter takes the pick, Space / Esc
## the hub, R runs again, a click takes the button under it. True: taken.
func handle(event: InputEvent, at := Vector2.INF) -> bool:
	if event is InputEventMouseMotion:
		var hb := button_at(at)
		if hb >= 0 and hb != sel:
			_pick(hb)
		return true
	if not finished():
		if event.is_pressed() and not event.is_echo():   # a key, a mouse or pad button, an action
			skip()
		return true
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			var b := button_at(at)
			if b >= 0:
				take(b)
		return true
	var ke := event as InputEventKey
	if ke != null and ke.pressed and not ke.echo:
		match ke.keycode:
			KEY_LEFT:
				_pick(0)
				return true
			KEY_RIGHT:
				_pick(1)
				return true
			KEY_ENTER, KEY_KP_ENTER:
				take(sel)
				return true
			KEY_ESCAPE:
				take(1)
				return true
	if event.is_action_pressed(&"jump"):
		take(1)   # M88: Space, the hub
	elif event.is_action_pressed(&"reload"):
		take(0)   # R, again
	return true


func _pick(i: int) -> void:
	if i == sel:
		return
	sel = i
	Sound.ui(&"ui_hover")
	queue_redraw()


func take(i: int) -> void:
	if taken != &"":
		return
	taken = &"again" if i == 0 else &"hub"
	Sound.ui(&"ui_click")
	chosen.emit(taken)


# --- the drawing ------------------------------------------------------------------------------------

## The board's own dictionary (what KitEnd.board draws), with the hint as it stands.
func board_data() -> Dictionary:
	var d := {}
	for key: String in ["title", "ramp", "path", "bar", "sub", "stages", "done", "at", "crash", "pane", "status", "sockets"]:
		d[key] = data.get(key)
	d["hint"] = hint()
	return d


func _tex(key: String, make: Callable) -> Texture2D:
	return KitArt.tex_of("end|" + key, make)


func _draw() -> void:
	if data.is_empty():
		return
	var calm := SaveGame.reduce_flashing()
	var t := age
	var b := beats(data)
	var lit := lit_at(t)
	var bd := board_data()
	draw_texture(_tex("board|%s|%d" % [str(bd), lit], func() -> KitBuf: return KitEnd.board(bd, lit)), Vector2.ZERO)
	# THE RUN's figures, BEST where a record fell.
	var best: Array = data.get("best", [])
	for i in KitEnd.ROWS.size():
		var p := KitEnd.row_at(i)
		var s := row_text(i, t)
		var on := i == lit
		var w := KitArt.text_width(s)
		draw_texture(_tex("num|%s|%s" % [s, on], func() -> KitBuf: return KitEnd.number(s, on)), Vector2(p.x - w - 2, p.y - 1))
		if i in best and t >= ROW0 + i * STEP + COUNT:
			var bt := _tex("best", func() -> KitBuf: return KitEnd.best())
			draw_texture(bt, Vector2(p.x - w - bt.get_width() - 3, p.y - 1))
	var bs := bytes_text(t)
	if bs != "":
		var bp := KitEnd.bytes_at()
		draw_texture(_tex("bytes|" + bs, func() -> KitBuf: return KitEnd.bytes(bs)), Vector2(bp.x - KitArt.text_width(bs, true), bp.y))
	# The chips drop into their sockets.
	var chips: Array = data.get("chips", [])
	var n := int(data.get("sockets", 4))
	for i in mini(chips.size(), n):
		var st := float(b["chips"]) + i * CHIP_GAP
		if t < st:
			continue
		var fall := 0 if calm else roundi(4.0 * (1.0 - minf(1.0, (t - st) / FALL)))
		var c: Array = chips[i]
		var sp := KitEnd.sock_at(i, n)
		draw_texture(_tex("chip|%s|%d" % [c[0], c[1]], func() -> KitBuf: return KitEnd.chip(String(c[0]), int(c[1]))), Vector2(sp.x, sp.y - fall))
	# The tags clip on.
	var tags: Array = data.get("tags", [])
	var widths: Array = []
	for tg: Array in tags:
		widths.append(KitEnd.tag_width(String(tg[0])))
	var at := KitEnd.tag_layout(widths)
	for i in tags.size():
		if t >= float(b["tags"]) + i * TAG_GAP:
			var tg: Array = tags[i]
			draw_texture(_tex("tag|%s|%s" % [tg[0], tg[1]], func() -> KitBuf: return KitEnd.tag(String(tg[0]), String(tg[1]))), Vector2(at[i]))
	# SYSOP: his face, his line typed out.
	var face := String(data.get("face", "happy"))
	draw_texture(_tex("sysop|" + face, func() -> KitBuf: return KitEnd.sysop(face)), Vector2(KitEnd.sysop_at()))
	var line: Array = data.get("line", [])
	for k in line.size():
		var frac := clampf((t - float(b["line"]) - k * TYPE) / TYPE, 0.0, 1.0)
		if frac <= 0.0:
			continue
		var ls := String(line[k])
		var lt := _tex("line|" + ls, func() -> KitBuf: return KitEnd.line(ls))
		var cut := ceili(lt.get_width() * frac)
		draw_texture_rect_region(lt, Rect2(Vector2(KitEnd.line_at(k)), Vector2(cut, lt.get_height())), Rect2(0, 0, cut, lt.get_height()))
	# NEW IN CODEX: the label, then each combo found for the first time pops in.
	var codex: Array = data.get("codex", [])
	var c0 := float(b["codex"])
	if not codex.is_empty() and t >= c0:
		var lab := _tex("codex_label", func() -> KitBuf: return KitEnd.codex_label())
		var cp := KitEnd.codex_at()
		draw_texture(lab, Vector2(cp.x - lab.get_width() + 2, cp.y))
		var shown := mini(codex.size(), KitEnd.CODEX_MAX)
		for i in shown:
			var st := c0 + POP + i * POP
			if t < st:
				continue
			var pop := 0 if calm else roundi(3.0 * (1.0 - minf(1.0, (t - st) / FALL)))
			var nm := String(codex[i])
			draw_texture(_tex("codex|" + nm, func() -> KitBuf: return KitEnd.codex_icon(nm)), Vector2(KitEnd.codex_icon_at(i, shown)) - Vector2(0, pop))
		if codex.size() > shown and t >= c0 + POP + shown * POP:
			var extra := codex.size() - shown
			var mt := _tex("more|%d" % extra, func() -> KitBuf: return KitEnd.more(extra))
			var first := KitEnd.codex_icon_at(0, shown)
			draw_texture(mt, Vector2(first.x - mt.get_width() - 2, first.y + 7))
	# The buttons.
	if t >= float(b["btns"]):
		var s2 := sel
		var caps: Array = ["", ""] if Mobile.is_mobile() else ["ENTER", "SPACE"]   # a phone: the buttons, no keycap
		draw_texture(_tex("btns|%d|%s" % [s2, caps[0]], func() -> KitBuf: return KitEnd.buttons(s2, caps)), Vector2(KitEnd.PX, KitEnd.BTN_Y))
