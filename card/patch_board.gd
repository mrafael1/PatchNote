class_name PatchBoard
extends Node2D
## M118 (mockup v38d, owner 2026-12-13): the Patch Notes board, opened from the hub's PATCH NOTES
## folder (the robot walks in, the folder opens on the board). Every secret combo (CardCombos.TABLE,
## FOCUS's two rows in one cell) in its IC sockets: found ones (CardProfile.found("combos"), formed on
## the card in any run or the tutorial) seated and named, the ones found since the last visit
## flagged NEW (CardProfile.fresh_combos; the flags go when the board closes); unfound ones empty,
## hinted by their members' tag colours. SYSOP's readout says what the socket under the cursor is.
## One board holds KitBoard.PER pairs and a row of KitBoard.BIG_PER 3+ combos; more make more boards,
## flipped by the physical Q / E keys (its label follows the keyboard: A on AZERTY), LEFT / RIGHT
## past the board's edge, or a click on a side arrow. Esc (or Enter, or a right click) closes it.
## Drawn by KitBoard at the 640 x 360 art frame; CardGame scales it as the LINKS chart. Under
## reduce_flashing the NEW flags and the traces stand still and boards change without the slide.
## M151 (mockup v53 section 3, owner 2026-12-17: "perfect"): after a run that found new combos, HUB
## opens the board with reveal(): it grows out of the CODEX folder in whole steps, then links each new
## combo one by one (RV_EVERY apart): its cell waits locked ("???"), its sockets' legs light top to
## bottom, copper traces grow leg to leg on the grid and SNAP in the middle (a short white spark and a
## bright node; reduce_flashing: a steady node, no spark), the link floods gold, the chips' art comes
## in through a Bayer dither, the drop reaches the plate and the name types in, the header's light and
## counter tick, SYSOP's readout says it. Past RV_CAP the rest come in at once ("NEW: 3+k"). Any key,
## click or pad button skips to everything shown (a second one, once all are shown, closes now); after
## a hold the board shrinks back into the folder and `closed` goes (the host spends the NEW flags).

signal closed

## M151: the reveal's clock (s from the board's first frame; mockup v53's T3 and LK, from HUB's open).
const RV_OPEN := 0.32        ## the board grows out of the folder (4 whole steps)
const RV_FIRST := 0.85       ## the first combo starts linking
const RV_EVERY := 0.6        ## one combo after another
const RV_LINK := 0.48        ## one link, legs to the drop
const RV_TYPE := 0.03        ## a letter of the name
const RV_TAIL := 0.5         ## after the last link, before the hold
const RV_HOLD := 1.1         ## all shown, before the board closes
const RV_CLOSE := 0.28       ## back into the folder (4 whole steps)
const RV_CAP := 3            ## combos linked one by one; the rest come in at once
const LK_PINS := 0.09        ## the legs light top to bottom
const LK_STEP := 0.02        ## a trace grows 1 px
const LK_SNAP := 0.21        ## the traces meet
const LK_WHITE := 0.034      ## the node's white frame (2 frames)
const LK_SPARK := 0.05       ## the spark's rays
const LK_FLOOD := 0.016      ## the gold floods 1 px out from the node
const LK_NODE := 0.31        ## the node stays bright
const LK_DITH := 0.25        ## the chips' art starts coming in
const LK_DITH_LEN := 0.16    ## ...in DITHER_STEPS steps
const LK_STUB := 0.41        ## the drop to the plate
const LK_STUB_STEP := 0.02

const SLIDE_TIME := 0.28
const ARROW_EVERY := 1.6   ## seconds between two taps of the side arrows' chevrons
const ARROW_TAP := 0.25    ## how long a tap holds the chevron 1 px out
const HEADER_H := 36       ## the header band (title, lights, board plate, counter; its rule at y 35)
## What slides between boards: inside the copper border (6..634 x 6..354), under the header.
const INSIDE := Rect2(6, HEADER_H, KitBoard.W - 12, KitBoard.H - 6 - HEADER_H)

var entries: Array = []              ## KitBoard.layout's cells, table order
var pages := 1
var page := 0
var sel := 0                         ## the entry under the cursor
var found := {}                      ## name -> true
var fresh := {}                      ## name -> true (NEW)
var build := ""
var calm := false
var keyl := "Q"                      ## the physical Q key's label
var frame := Rect2()                 ## the art frame, this node's px (dimmed round the board)
var done := false
var sections := false                ## M118: in the Tab chart (LINKS | CODEX tabs, TAB: BACK)
var t := 0.0
var slide_from := -1                 ## the board sliding out (-1: none)
var slide_t := 0.0
var _data := {}
## M151: the reveal (none: rv_t < 0).
var reveal: Array[int] = []          ## the entries to link, board order
var rv_t := -1.0                     ## its clock
var rv_skip := -1.0                  ## when a skip showed them all (-1: none)
var zoom_from := Rect2()             ## the CODEX folder, board px (the board grows out of it)
var quiet := false                   ## setup plays no open sound (the reveal has its own)
var _before := {}                    ## _data with the reveal's combos not found yet
var _after := {}                     ## page -> the finished board's KitBuf (the dither's source)
var _rv_snd := -1                    ## the last link whose SNAP was heard
var _rv_chime := false               ## the all-shown chime was heard


## The combos as board cells: one per name (FOCUS's second row its "alt"), pairs first then the
## 3+ ones, each with "run" when its bays must touch. `table`: CardCombos.TABLE's shape.
static func entries_of(table: Array) -> Array:
	var by := {}
	var order: Array = []
	for row: Array in table:
		var name := String(row[0])
		var mem: Array[String] = []
		for m: Variant in row[1]:
			mem.append(String(m))
		if by.has(name):
			var e: Dictionary = by[name]
			for m: String in mem:
				if not m in (e["mem"] as Array):
					e["alt"] = m
			continue
		var e2 := {"name": name, "mem": mem, "alt": "", "run": mem.size() > 2 and not name in CardCombos.ANYWHERE}
		by[name] = e2
		order.append(e2)
	var pairs := order.filter(func(e: Dictionary) -> bool: return (e["mem"] as Array).size() == 2)
	var big := order.filter(func(e: Dictionary) -> bool: return (e["mem"] as Array).size() > 2)
	return pairs + big


## The modules the board names: {id: {tag, ramp, title}}.
static func mods_of(list: Array) -> Dictionary:
	var out := {}
	for e: Dictionary in list:
		for id: String in KitBoard.sockets(e):
			var tag := CardModules.tag_of(id)
			out[id] = {"tag": tag, "ramp": String(KitCard.TAGS.get(tag, "gold")), "title": CardModules.title_of(id).to_upper()}
	return out


## The label of the physical Q key on this keyboard (A on AZERTY; Q when the OS cannot say).
static func q_label() -> String:
	if DisplayServer.get_name() == "headless":
		return "Q"   # no keyboard layout to ask (it logs an ERROR: line)
	var k := DisplayServer.keyboard_get_label_from_physical(KEY_Q)
	var s := OS.get_keycode_string(k) if k != KEY_NONE else ""
	return s.to_upper() if s.length() == 1 else "Q"


## Fills the board from the save (`table` for tests and captures: CardCombos.TABLE by default).
func setup(p_build: String, table: Array = CardCombos.TABLE, p_found: Variant = null, p_fresh: Variant = null) -> void:
	build = p_build
	entries = entries_of(table)
	pages = KitBoard.layout(entries)
	found = {}
	fresh = {}
	for n: String in (CardProfile.found("combos") if p_found == null else p_found):
		found[n] = true
	for n: String in (CardProfile.fresh_combos() if p_fresh == null else p_fresh):
		if found.has(n):
			fresh[n] = true
	page = 0
	sel = _first_on(0)
	for i in entries.size():   # the cursor starts on a NEW one, else a found one, on board 1
		var n := String(entries[i]["name"])
		if int(entries[i]["page"]) == 0 and fresh.has(n):
			sel = i
			break
	if not quiet:
		Sound.ui(&"codex_new" if not fresh.is_empty() else &"ui_open")   # M140: a NEW combo shown, else the panel opens
	_data = {"entries": entries, "found": found, "fresh": fresh, "pages": pages, "build": build, "keyl": keyl,
		"mods": mods_of(entries), "desc": CardCombos.DESC, "sections": sections, "back": "TAB: BACK" if sections else "ESC: BACK"}
	if Mobile.is_mobile():   # a phone: no keys to name; BACK is a tap on that corner
		_data["back"] = "BACK"
		_data["touch"] = true
	queue_redraw()


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	process_mode = Node.PROCESS_MODE_ALWAYS


func _first_on(p: int) -> int:
	for i in entries.size():
		if int(entries[i]["page"]) == p:
			return i
	return 0


## Mobile: the big arrow toward board `dir`, outside the frame's left / right edge, at mid height (board px).
const OUT_GAP := 10


static func out_arrow_rect(dir: int) -> Rect2:
	var s := Vector2(KitBoard.OUT_ARROW)
	return Rect2(Vector2(-OUT_GAP - s.x if dir < 0 else KitBoard.W + OUT_GAP, (KitBoard.H - s.y) / 2.0), s)


## ...its tap area: a thumb's.
static func out_arrow_hit(dir: int) -> Rect2:
	return out_arrow_rect(dir).grow_individual(14, 30, 14, 30)


func _key() -> String:
	var f: Array = found.keys()
	f.sort()
	var n: Array = fresh.keys()
	n.sort()
	return "%s|%s|%s|%s|%d|%s|%d" % [build, keyl, ",".join(f), ",".join(n), entries.size(), sections, int(Mobile.is_mobile())]


func board_tex(p: int) -> Texture2D:
	var d := _data
	return KitArt.tex_of("pboard|%d|%s" % [p, _key()], func() -> KitBuf: return KitBoard.board(p, d))


func readout_tex(i: int) -> Texture2D:
	var d := _data
	var e: Dictionary = entries[i]
	return KitArt.tex_of("pboard_read|%d|%s" % [i, _key()], func() -> KitBuf: return KitBoard.readout(e, d))


# --- M151: the reveal -----------------------------------------------------------------------------

## Links `names` (found ones on this board; board order whatever the list's) after the board grows
## out of `from` (the CODEX folder, board px; empty: no zoom). False (nothing changes) when none is here.
func start_reveal(names: Array, from := Rect2()) -> bool:
	reveal = []
	for i in entries.size():
		if String(entries[i]["name"]) in names and found.has(String(entries[i]["name"])):
			reveal.append(i)
	if reveal.is_empty():
		return false
	zoom_from = from
	rv_t = 0.0
	rv_skip = -1.0
	_rv_snd = -1
	_rv_chime = false
	_before = _data.duplicate()
	var f := found.duplicate()
	var n := fresh.duplicate()
	for i: int in reveal:
		f.erase(String(entries[i]["name"]))
		n.erase(String(entries[i]["name"]))
	_before["found"] = f
	_before["fresh"] = n
	_after = {}
	page = int(entries[reveal[0]]["page"])
	sel = reveal[0]
	slide_from = -1
	Sound.ui(&"ui_open")
	queue_redraw()
	return true


func revealing() -> bool:
	return rv_t >= 0.0


## Links shown one by one (the rest come in at once with the last of them).
func rv_cap() -> int:
	return mini(RV_CAP, reveal.size())


## When reveal `k` starts (s on the reveal's clock).
func rv_at(k: int) -> float:
	return RV_FIRST + mini(k, rv_cap()) * RV_EVERY


## Reveal `k` comes in at once (past the cap).
func rv_instant(k: int) -> bool:
	return k >= rv_cap()


## Every link is done (the last name may still be typing).
func rv_done_t() -> float:
	return rv_at(reveal.size() - 1) + (0.0 if rv_instant(reveal.size() - 1) else RV_LINK)


## The board starts closing.
func rv_end() -> float:
	return (rv_skip if rv_skip >= 0.0 else rv_done_t() + RV_TAIL) + RV_HOLD


## Reveal `k` is shown (its link done: named, counted).
func rv_shown(k: int) -> bool:
	if rv_skip >= 0.0 and rv_t >= rv_skip:
		return true
	return rv_t >= rv_at(k) + (0.0 if rv_instant(k) else RV_LINK)


func rv_shown_count() -> int:
	var n := 0
	for k in reveal.size():
		n += 1 if rv_shown(k) else 0
	return n


## The latest reveal started (-1 none yet).
func rv_latest() -> int:
	var out := -1
	for k in reveal.size():
		if (rv_skip >= 0.0 and rv_t >= rv_skip) or rv_t >= rv_at(k):
			out = k
	return out


## Any key, click or pad button: while links run, everything at once; once all are shown (or on a
## second press), close now; while the board closes, nothing.
func skip_reveal() -> void:
	if not revealing() or rv_t > rv_end():
		return
	if rv_skip >= 0.0 or rv_t >= rv_done_t():
		rv_skip = rv_t - RV_HOLD   # all shown already: the close starts now
	else:
		rv_skip = rv_t
	if not _rv_chime:
		_rv_chime = true
		Sound.ui(&"codex_new")
	queue_redraw()


func _step_reveal(delta: float) -> void:
	var was := rv_t
	rv_t += delta
	var skipped := rv_skip >= 0.0
	if not skipped:
		for k in rv_cap():
			var at := rv_at(k) + LK_SNAP
			if was < at and rv_t >= at and _rv_snd < k:
				_rv_snd = k
				Sound.ui(&"codex_snap")
		if not _rv_chime and rv_t >= rv_done_t():
			_rv_chime = true
			Sound.ui(&"codex_new")   # M140's reveal chime: all of them are on the board
	var l := rv_latest()
	if l >= 0:
		var p := int(entries[reveal[l]]["page"])
		if p != page:
			page = p   # the next one is on another board: it shows at once
		sel = reveal[l]
	if rv_t >= rv_end() + RV_CLOSE:
		rv_t = -1.0
		close()


## The reveal's board under `d` (its combos unfound) and the finished one's buffer (the dither's).
func _before_tex(p: int) -> Texture2D:
	var d := _before
	return KitArt.tex_of("pboard_rv|%d|%s|%s" % [p, _key(), _rv_names()], func() -> KitBuf: return KitBoard.board(p, d))


func _after_buf(p: int) -> KitBuf:
	if not _after.has(p):
		_after[p] = KitBoard.board(p, _data)
	return _after[p]


func _rv_names() -> String:
	var out: Array[String] = []
	for i: int in reveal:
		out.append(String(entries[i]["name"]))
	return ",".join(out)


func _draw_reveal() -> void:
	var end := rv_end()
	if rv_t < RV_OPEN or rv_t > end:
		var u := rv_t / RV_OPEN if rv_t < RV_OPEN else 1.0 - (rv_t - end) / RV_CLOSE
		var q := ceilf(clampf(u, 0.0, 1.0) * 4.0) / 4.0
		if frame.size != Vector2.ZERO:
			draw_rect(frame, KitArt.alpha(KitArt.ink(), 0.85 * q))
		var from := zoom_from if zoom_from.size != Vector2.ZERO else Rect2(Vector2(KitBoard.W, KitBoard.H) / 2.0, Vector2.ONE)
		var to := Rect2(Vector2.ZERO, Vector2(KitBoard.W, KitBoard.H))
		var r := Rect2(from.position.lerp(to.position, q).round(), from.size.lerp(to.size, q).round())
		if q > 0.0:
			draw_texture_rect(_before_tex(page) if rv_t < RV_OPEN else board_tex(page), r, false)
		return
	if frame.size != Vector2.ZERO:
		draw_rect(frame, KitArt.alpha(KitArt.ink(), 0.85))
	draw_texture(_before_tex(page), Vector2.ZERO)
	var after := board_tex(page)
	var lock := KitArt.tex_of("pboard_lock", func() -> KitBuf: return KitBoard.locked_plate())
	var n_found := (_before["found"] as Dictionary).size()
	for k in reveal.size():
		var e: Dictionary = entries[reveal[k]]
		var s := rv_t - rv_at(k)
		var shown := rv_shown(k)
		if shown:
			n_found += 1
		if int(e["page"]) != page:
			continue
		var rr := KitBoard.reveal_rect(e)
		if shown:
			draw_texture_rect_region(after, Rect2(rr), Rect2(rr))
			var chars := 99 if rv_instant(k) or rv_skip >= 0.0 else int((s - RV_LINK) / RV_TYPE)
			_name_typed(e, chars)
		elif s < 0.0:
			draw_texture(lock, Vector2(KitBoard.locked_at(e)))
		else:
			draw_texture(lock, Vector2(KitBoard.locked_at(e)))
			_draw_link(k, e, s)
		if shown or s >= LK_SNAP:   # its header light comes on with the SNAP
			var lx := KitBoard.led_x(reveal[k], page, _data)
			draw_rect(Rect2(lx - 1, 21, 6, 6), KitArt.ink())
			draw_rect(Rect2(lx, 22, 4, 4), KitArt.c("gold", 2))
			draw_rect(Rect2(lx, 22, 4, 1), KitArt.c("gold", 4))
	var total := entries.size()
	draw_texture(KitArt.tex_of("pboard_count|%d|%d" % [n_found, total], func() -> KitBuf: return KitBoard.counter(n_found, total)), Vector2(KitBoard.COUNTER_AT))
	var plate := "NEW: %d" % reveal.size() if reveal.size() <= RV_CAP else "NEW: %d+%d" % [RV_CAP, reveal.size() - RV_CAP]
	draw_texture(KitArt.tex_of("pboard_newp|" + plate, func() -> KitBuf: return KitBoard.new_plate(plate)), Vector2(KitBoard.NEW_AT))
	# SYSOP names a combo once its plate types (no spoiler): while one links, the one before stays.
	var rd := KitBoard.READ
	var named := -1
	for k in reveal.size():
		if rv_shown(k):
			named = k
	if named >= 0:
		draw_texture(readout_tex(reveal[named]), Vector2(rd.position))
	else:
		draw_texture(KitArt.tex_of("pboard_linking", func() -> KitBuf: return KitBoard.linking_readout()), Vector2(rd.position))
	var face := "talk" if int(t * 4.0) % 2 == 1 and not calm else "happy"
	draw_texture(KitArt.tex_of("pboard_sysop|" + face, func() -> KitBuf: return KitSysop.body(face, "", 3, 0, true, 0)),
			Vector2(rd.position) + Vector2(8, 7))
	if skip_shown():
		draw_texture(KitArt.tex_of("pboard_skip", func() -> KitBuf: return KitBoard.skip_prompt()), Vector2(KitBoard.skip_at()))


## A link `s` s in: the SNAP's node is white (its first 2 frames; never under reduce_flashing).
func snap_white(s: float) -> bool:
	return not calm and s >= LK_SNAP and s < LK_SNAP + LK_WHITE


## ...and the spark's rays are out (never under reduce_flashing: a steady node).
func spark_on(s: float) -> bool:
	return not calm and s >= LK_SNAP and s < LK_SNAP + LK_SPARK


## "ANY KEY: SKIP" is drawn now: while some are still to show; it blinks (steady under reduce_flashing).
func skip_shown() -> bool:
	return rv_shown_count() < reveal.size() and (calm or int(rv_t * 2.5) % 2 == 0)


## A found cell's plate with only `chars` letters of its name typed (a caret after them).
func _name_typed(e: Dictionary, chars: int) -> void:
	var name := String(e["name"])
	if chars >= name.length():
		return
	var pl := KitBoard.plate_of(e)
	var x := pl.x + 9 + (KitArt.text_width(name.left(chars)) + 1 if chars > 0 else 0)
	var right := pl.x + pl.y - 1
	if x < right:
		draw_rect(Rect2(x, pl.z + 1, right - x, 7), KitArt.c("bone", 3))
	draw_rect(Rect2(x, pl.z + 1, 2, 7), KitArt.ink())


## Reveal `k`'s link `s` s in: the legs light, the traces grow and SNAP, the gold floods, the chips'
## art dithers in, the drop reaches the plate.
func _draw_link(k: int, e: Dictionary, s: float) -> void:
	var y := int(e["y"])
	var gold2 := KitArt.c("gold", 2)
	if s >= LK_DITH:
		var lv := clampi(ceili((s - LK_DITH) / LK_DITH_LEN * KitBoard.DITHER_STEPS), 1, KitBoard.DITHER_STEPS)
		var rr := KitBoard.reveal_rect(e)
		var art := Rect2i(rr.position, Vector2i(rr.size.x, KitBoard.ART_ROWS))
		var p := int(e["page"])
		var key := "pboard_dith|%s|%d|%d" % [_key(), reveal[k], lv]
		draw_texture(KitArt.tex_of(key, func() -> KitBuf: return KitBoard.dithered(_after_buf(p), art, lv)), Vector2(art.position))
	else:   # 1. the legs light top to bottom on every socket at once
		var lit := mini(KitBoard.LEG_ROWS, int(s / (LK_PINS / KitBoard.LEG_ROWS)) + 1)
		for lx: int in KitBoard.leg_cols(e):
			for r in lit:
				var c := KitArt.c("gold", 4) if r == lit - 1 and s < LK_PINS else KitArt.c("orange", 2 if s > LK_SNAP else 3)
				draw_rect(Rect2(lx, y + 3 + r * 3, 3, 1), c)
	if s >= LK_PINS:   # 2. copper traces grow from both legs, 1 px a step, and meet at m | m + 1
		var grown := int((s - LK_PINS) / LK_STEP) + 1
		var fl := int((s - LK_SNAP) / LK_FLOOD) if s >= LK_SNAP else -1
		for gx: int in KitBoard.link_gaps(e):
			var a := gx + 1
			var b := gx + KitBoard.GAP - 2
			var m := (a + b) / 2
			for row in 3:
				for i in range(a, b + 1):
					var left := i <= m
					var d := i - a if left else b - i
					if d >= grown:
						continue
					var from_meet := m - i if left else i - m - 1
					var c := KitArt.c("orange", 4) if d == grown - 1 and s < LK_SNAP else KitArt.c("orange", 2)
					if fl >= 0 and from_meet <= fl:
						c = gold2
					draw_rect(Rect2(i, y + 9 + row * 5, 1, 1), c)
			if s >= LK_SNAP and s < LK_NODE:   # 3. the SNAP: a bright node; a short white spark (none when calm)
				var white := snap_white(s)
				draw_rect(Rect2(m, y + 8, 1, 13), Color.WHITE if white else KitArt.c("gold", 3))
				draw_rect(Rect2(m + 1, y + 8, 1, 13), Color.WHITE if white else KitArt.c("gold", 4))
				if not white:
					for yy: int in [y + 8, y + 20]:
						draw_rect(Rect2(m, yy, 2, 1), KitArt.ink())
					for yy: int in [y + 9, y + 19]:
						draw_rect(Rect2(m, yy, 2, 1), gold2)
				if spark_on(s):
					var far := s >= LK_SNAP + LK_WHITE   # frame 2: only the rays' far ends
					for dx: int in [-1, 1]:
						for dy: int in [-1, 1]:
							var ox := m if dx < 0 else m + 1
							var oy := y + 8 if dy < 0 else y + 20
							if not far:
								draw_rect(Rect2(ox + dx, oy + dy, 1, 1), Color.WHITE)
							draw_rect(Rect2(ox + 2 * dx, oy + 2 * dy, 1, 1), KitArt.c("bone", 4) if far else Color.WHITE)
	if s >= LK_STUB:   # 4. the drop to the name plate, 1 px a step
		var n := mini(3, int((s - LK_STUB) / LK_STUB_STEP) + 1)
		draw_rect(Rect2(int(e["cx"]), y + KitBoard.SH, 1, n), gold2)


# --- moving round -------------------------------------------------------------------------------

func flip(dir: int) -> bool:
	var to := page + dir
	if to < 0 or to >= pages:
		return false
	if not calm:
		slide_from = page
		slide_t = 0.0
	page = to
	sel = _first_on(to)
	Sound.ui(&"codex_flip")   # M140 (mockup v48)
	queue_redraw()
	return true


## Arrow `d`: the nearest cell that way on this board; none past the edge: LEFT / RIGHT flip.
func move_dir(d: Vector2i) -> void:
	var cur: Dictionary = entries[sel]
	var best := -1
	var bd := INF
	for i in entries.size():
		var e: Dictionary = entries[i]
		if i == sel or int(e["page"]) != page:
			continue
		var dx := float(int(e["cx"]) - int(cur["cx"]))
		var dy := float(int(e["y"]) - int(cur["y"]))
		if dx * d.x + dy * d.y <= 0.0:
			continue
		var dist := absf(dx) * (1.0 if d.x != 0 else 3.0) + absf(dy) * (1.0 if d.y != 0 else 3.0)
		if dist < bd:
			bd = dist
			best = i
	if best >= 0:
		sel = best
		Sound.ui(&"ui_hover")   # M140
		queue_redraw()
	elif d.x != 0:
		flip(d.x)


## The cell under `at` (board px) on this board, -1 none.
func cell_at(at: Vector2) -> int:
	for i in entries.size():
		if int(entries[i]["page"]) == page and Rect2(entries[i]["box"]).has_point(at):
			return i
	return -1


func close() -> void:
	if done:
		return
	done = true
	Sound.ui(&"ui_back")   # M140 (mockup v48): the relay drops out
	closed.emit()


## One input event (`at`: the pointer in board px). Every key and click is the board's.
func handle(event: InputEvent, at := Vector2.INF) -> bool:
	if done:
		return false
	if revealing():   # M151: any key, click or pad button skips; the pointer moves nothing
		if (event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo) \
				or (event is InputEventMouseButton and (event as InputEventMouseButton).pressed) \
				or (event is InputEventJoypadButton and (event as InputEventJoypadButton).pressed):
			skip_reveal()
		return true
	var key := event as InputEventKey
	if key != null:
		if not key.pressed or key.echo:
			return true
		var k := key.physical_keycode if key.physical_keycode != KEY_NONE else key.keycode
		match k:
			KEY_ESCAPE, KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
				close()
			KEY_Q:
				flip(-1)
			KEY_E:
				flip(1)
			KEY_LEFT, KEY_A:
				move_dir(Vector2i.LEFT)
			KEY_RIGHT, KEY_D:
				move_dir(Vector2i.RIGHT)
			KEY_UP, KEY_W:
				move_dir(Vector2i.UP)
			KEY_DOWN, KEY_S:
				move_dir(Vector2i.DOWN)
		return true
	if event is InputEventMouseMotion and at != Vector2.INF:
		var i := cell_at(at)
		if i >= 0 and i != sel:
			sel = i
			queue_redraw()
		return true
	var click := event as InputEventMouseButton
	if click != null and click.pressed and at != Vector2.INF:
		if click.button_index == MOUSE_BUTTON_RIGHT:
			close()
		elif click.button_index == MOUSE_BUTTON_LEFT:
			for dir: int in [-1, 1]:
				var side := out_arrow_hit(dir) if Mobile.is_mobile() else Rect2(KitBoard.arrow_rect(dir)).grow(5)
				if side.has_point(at) and flip(dir):
					return true
				# Polish (owner 2026-12-15): the board plate's arrows turn the board too.
				if pages > 1 and Rect2(KitBoard.pager_rect(dir, page, pages)).grow(4).has_point(at) and flip(dir):
					return true
			if Rect2(KitBoard.READ.position + Vector2i(KitBoard.READ.size.x - 70, 0), Vector2i(70, 16)).has_point(at):
				close()   # ESC: BACK
		return true
	if event is InputEventJoypadButton and (event.is_action_pressed(&"pause") or event.is_action_pressed(&"dash")):
		close()
		return true
	return event is InputEventMouse or event is InputEventJoypadButton


func _process(delta: float) -> void:
	t += delta
	if revealing():
		_step_reveal(delta)
	if slide_from >= 0:
		slide_t += delta
		if slide_t >= SLIDE_TIME:
			slide_from = -1
	queue_redraw()


func _draw() -> void:
	if revealing():
		_draw_reveal()   # M151
		return
	if frame.size != Vector2.ZERO:
		draw_rect(frame, KitArt.alpha(KitArt.ink(), 0.85))
	if slide_from >= 0:
		var u := clampf(slide_t / SLIDE_TIME, 0.0, 1.0)
		u = 1.0 - (1.0 - u) * (1.0 - u)
		var d := signf(page - slide_from)
		var off := roundf(KitBoard.W * u)
		# Polish (owner 2026-12-15: "switching boards should switch the header" / "borders shouldn't
		# move"): the frame (copper border, corner holes) and the header band stay put and show the new
		# board at once; only the board's inside under the header slides, clipped to it.
		draw_texture(board_tex(page), Vector2.ZERO)
		_slide_inside(slide_from, -d * off)
		_slide_inside(page, d * (KitBoard.W - off))
		for hole: Vector2 in [Vector2(9, 342), Vector2(622, 342)]:   # the bottom corner holes sit inside: keep them
			draw_texture_rect_region(board_tex(page), Rect2(hole, Vector2(9, 9)), Rect2(hole, Vector2(9, 9)))
		return
	_draw_board(page, Vector2.ZERO, true)


## Board `p`'s inside (INSIDE) shifted `dx` px, clipped to INSIDE.
func _slide_inside(p: int, dx: float) -> void:
	var dest := INSIDE.intersection(Rect2(INSIDE.position + Vector2(dx, 0), INSIDE.size))
	if dest.size.x <= 0.0:
		return
	draw_texture_rect_region(board_tex(p), dest, Rect2(dest.position - Vector2(dx, 0), dest.size))


func _draw_board(p: int, o: Vector2, live: bool) -> void:
	draw_texture(board_tex(p), o)
	if not live or entries.is_empty():
		return
	# Polish (owner 2026-12-15): the side arrows' chevrons tap 1 px toward their board for 0.25 s every
	# 1.6 s (still under reduce_flashing: the board's baked arrows).
	if Mobile.is_mobile():
		if pages > 1:
			for dir: int in [-1, 1]:
				var way := (dir < 0 and p > 0) or (dir > 0 and p < pages - 1)
				draw_texture(KitArt.tex_of("pboard_out|%d" % dir, func() -> KitBuf: return KitBoard.out_arrow(dir)),
						o + out_arrow_rect(dir).position, Color(1, 1, 1, 1.0 if way else 0.22))
		if sections:
			KitLinks.breathe(self, 1, o, t, calm)
	elif not calm and fmod(t, ARROW_EVERY) < ARROW_TAP:
		for dir: int in [-1, 1]:
			if (dir < 0 and p > 0) or (dir > 0 and p < pages - 1):
				var ar := KitBoard.arrow_rect(dir)
				draw_texture(KitArt.tex_of("pboard_arrow|%d|1" % dir, func() -> KitBuf: return KitBoard.side_arrow(dir, 1)),
						o + Vector2(ar.position - Vector2i.ONE))
	# The live traces carry a pulse; the NEW flags blink (both still under reduce_flashing).
	if not calm:
		var g := KitArt.c("gold", 4)
		for e: Dictionary in entries:
			if int(e["page"]) != p or not found.has(String(e["name"])):
				continue
			for i in KitBoard.live_traces(e).size():
				var tr: Vector3i = KitBoard.live_traces(e)[i]
				var ph := int(t * 14.0 + (i % 3) * 4) % (tr.z + 8)
				if ph < tr.z - 1:
					draw_rect(Rect2(o + Vector2(tr.x + ph, tr.y), Vector2(2, 1)), g)
			if fresh.has(String(e["name"])) and int(t * 3.0) % 2 == 1:
				var at := KitBoard.new_at(e)
				draw_texture(KitArt.tex_of("pboard_new|0", func() -> KitBuf: return KitBoard.new_flag(false)), o + Vector2(at - Vector2i.ONE))
	var r := Rect2(entries[sel]["box"])
	_brackets(Rect2(r.position + o, r.size))
	var rd := KitBoard.READ
	draw_texture(readout_tex(sel), o + Vector2(rd.position))
	var face := "talk" if int(t * 4.0) % 2 == 1 and not calm else "happy"
	draw_texture(KitArt.tex_of("pboard_sysop|" + face, func() -> KitBuf: return KitSysop.body(face, "", 3, 0, true, 0)),
			o + Vector2(rd.position) + Vector2(8, 7))


## White corner brackets round `r`, ink-backed.
func _brackets(r: Rect2) -> void:
	var l := 5.0
	for pass_ink: bool in [true, false]:
		var c := KitArt.ink() if pass_ink else Color.WHITE
		var g := 1.0 if pass_ink else 0.0
		for cx: float in [0.0, 1.0]:
			for cy: float in [0.0, 1.0]:
				var x := r.position.x + cx * (r.size.x - 1.0)
				var y := r.position.y + cy * (r.size.y - 1.0)
				var hx := x - cx * (l - 1.0)
				var vy := y - cy * (l - 1.0)
				draw_rect(Rect2(hx - g, y - g, l + g * 2.0, 1.0 + g * 2.0), c)
				draw_rect(Rect2(x - g, vy - g, 1.0 + g * 2.0, l + g * 2.0), c)
