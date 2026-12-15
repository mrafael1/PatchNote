class_name CardIntro
extends RefCounted
## M139 (mockup v47c, owner 2026-12-15: "ok perfect"): the intro on SYSOP's desktop, the first boot of
## a fresh save. SYSOP opens WEBSPIDER, searches FREE BITS GENERATOR, takes the first result (an AD),
## downloads FREE_BITS.EXE and runs it: a freeze, the browser tears out, the exe cracks and 9 bugs
## burst into the drives (exactly the hub's), the drives turn red; SYSOP panics and wakes the robot,
## the antivirus, which walks to TUTORIAL: it ends on today's fresh-save hub. About 23 s; Esc, Enter,
## Space or a click skips to that end. The mockup's script (intro.html) ported as it is: script
## times in seconds, HOLDS pauses for reading (the world idles, SYSOP's line keeps typing).
## The hub owns one while it plays (CardHub.intro) and calls these from its _draw. Looks only: no
## RNG (KitArt.hash3), nothing of the run is touched.

const END_S := 17.0                       ## the script's length
## [script time, hold]: at that script time the scene waits `hold` real seconds.
const HOLDS := [[0.6, 0.7], [3.0, 0.6], [5.15, 0.9], [6.2, 0.6], [7.8, 0.6], [8.9, 0.7], [10.3, 0.3], [13.19, 0.5],
	[13.85, 0.35], [14.95, 0.45], [16.95, 0.4]]
const TYPE0 := 3.0                        ## the search starts typing
const TYPE_CPS := 12.0
const BOX_CPS := 30.0                     ## the text box types this many letters a real second
## SYSOP's lines: [from (script s), text, face]; "panic": SYSOP and the box shake, the tab goes red.
const LINES := [
	[0.15, "ALL SECTORS CLEAN. TIME FOR A BREAK!", "happy"],
	[2.9, "LET ME SEARCH SOMETHING REAL QUICK...", "thinking"],
	[5.0, "FIRST RESULT. MUST BE THE BEST ONE.", "happy"],
	[6.0, "FREE BITS? DON'T MIND IF I DO!", "happy"],
	[7.75, "HUH. AN .EXE? SEEMS A BIT WEIRD...", "worried"],
	[8.85, "IS IT SAFE? IT SAYS \"NOT A VIRUS\"... OKAY.", "worried"],
	[10.0, "...?", "surprised"],
	[11.1, "NO NO NO NO! THOSE ARE BUGS!", "panic"],
	[12.35, "THEY ARE IN THE SECTORS! ANTIVIRUS, WAKE UP!", "panic"],
	[14.5, "PHEW. THAT'S YOU: THE ANTIVIRUS.", "happy"],
	[15.6, "CLEAN UP MY MESS. START WITH THE TUTORIAL.", "happy"],
]
## SYSOP's pointer: [script s, where] (eased between). Where: a layout point or a named spot.
const PTR := [[0.0, Vector2(277, 166)], [0.6, Vector2(277, 166)], [1.5, "web"], [2.45, "web"], [2.95, Vector2(209, 103)],
	[5.2, Vector2(209, 103)], [5.6, "res1"], [5.8, "res1"], [6.2, Vector2(237, 120)], [6.9, "btn"], [7.8, "btn"], [8.6, "exe"],
	[99.0, "exe"]]
const CLICKS := [1.6, 1.76, 2.97, 5.7, 7.0, 9.8, 9.96]
const FREEZE := Vector2(10.0, 10.6)
const TEAR := 10.65                       ## the browser tears out
const BURST := 11.0                       ## the exe cracks
const WAKE := 13.2                        ## the antivirus is launched
const BRACKETS := Vector2(14.5, 15.55)
const WALK := Vector2(15.6, 16.9)         ## then it walks to its folder
const WAKE_AT := Vector2(209, 240)        ## the empty floor it wakes on (its feet), in the layout
const BROWSER_AT := Vector2(97, 10)       ## the browser's corner, in the layout
const EXE_AT := Vector2(146, 198)         ## FREE_BITS.EXE's icon box, in the layout (CardHub.FILES)
const WEB_AT := Vector2(494, 40)
const EXE_SHOWS := 7.7                    ## the download drops the exe on the desktop
const ORDER := [4, 1, 6, 0, 2, 7, 3, 8, 5] ## the bugs' launch order (the hub's bug indexes)
const BOX := Rect2(40, 62, 360, 32)       ## the text box: x, y up from the frame's foot, w, h
const HOP := [0, -2, -3, -2, 0, -2, -3, -2, 0]

var hub: CardHub
var real := 0.0                           ## real seconds since it started
var calm := false                         ## reduce_flashing: no tears, no blinks, steady brackets
var go: Array[float] = []                 ## each bug's launch, flight, landing (script s)
var fly: Array[float] = []
var land: Array[float] = []
var hit := {}                             ## icon index -> its first bug's landing
var _btex: ImageTexture
var _bkey := ""


func _init(h: CardHub) -> void:
	hub = h
	calm = h.calm
	for b in h.bugs.size():
		go.append(0.0)
		fly.append(0.0)
		land.append(0.0)
	for k in ORDER.size():
		var b: int = ORDER[k]
		if b >= h.bugs.size():
			continue
		go[b] = 11.05 + k * 0.06
		fly[b] = 1.0 + (KitArt.hash3(b, 3, 9) % 50) / 100.0
		land[b] = go[b] + fly[b]
	for b in h.bugs.size():
		var i := int(h.bugs[b].icon)
		hit[i] = minf(float(hit.get(i, 99.0)), land[b])


## The whole intro in real seconds.
static func length() -> float:
	var n := END_S
	for hd: Array in HOLDS:
		n += float(hd[1])
	return n


## Real seconds `dt` pass; true once it is over.
func advance(dt: float) -> bool:
	var c0 := ct()
	real += dt
	var c1 := ct()
	for cue: Array in cues():   # M140 (mockup v48): the intro's sounds, on the script's clock
		if float(cue[0]) > c0 and float(cue[0]) <= c1:
			Sound.ui(StringName(cue[1]))
	return real >= length()


## M140: the intro's sounds, [script s, key], in order (the handoff's table, .check/handoff/sound_v48.md).
func cues() -> Array:
	var out := []
	for c: float in CLICKS:
		out.append([c, "in_click"])
	out.append([1.9, "in_open"])
	for i in KitIntro.SEARCH.length():
		out.append([TYPE0 + (i + 0.5) / TYPE_CPS, "desk_key"])
	out.append_array([[4.75, "in_load"], [5.75, "in_load"], [7.1, "in_download"], [EXE_SHOWS + 0.05, "in_pop"],
		[FREEZE.x, "in_freeze"], [TEAR, "in_tear"], [TEAR + 0.1, "in_tear"], [TEAR + 0.2, "in_tear"], [BURST, "in_burst"]])
	for l: float in land:
		out.append([l, "in_infect"])
	for ln: Array in LINES:
		if String(ln[2]) == "panic":
			out.append([float(ln[0]), "in_panic"])
	out.append_array([[WAKE, "in_launch"], [WAKE + 0.35, "in_boot"]])
	return out


## Script time now (the holds stop it).
func ct() -> float:
	return script_of(real)


static func script_of(r: float) -> float:
	var acc := 0.0
	for hd: Array in HOLDS:
		var at := float(hd[0])
		if r <= at + acc:
			return r - acc
		if r < at + acc + float(hd[1]):
			return at
		acc += float(hd[1])
	return minf(END_S, r - acc)


static func real_of(s: float) -> float:
	var acc := 0.0
	for hd: Array in HOLDS:
		if float(hd[0]) < s:
			acc += float(hd[1])
	return s + acc


func frozen() -> bool:
	var c := ct()
	return c >= FREEZE.x and c < FREEZE.y


## The blink clock: real time, stopped by the freeze.
func anim() -> float:
	return FREEZE.x if frozen() else real


func line_now() -> Array:
	var cur: Array = LINES[0]
	var c := ct()
	for l: Array in LINES:
		if c >= float(l[0]):
			cur = l
	return cur


func panic() -> bool:
	return String(line_now()[2]) == "panic"


func _o() -> Vector2:
	return hub.offset()


func _idx(id: String) -> int:
	for i in CardHub.ICONS.size():
		if String(CardHub.ICONS[i].id) == id:
			return i
	return 0


# --- what the hub asks -------------------------------------------------------------------------

## A RUN drive is clean until its first bug lands (+0.35 s: the folder swaps under a poof).
func drive_clean(i: int) -> bool:
	return ct() < float(hit.get(i, 0.0)) + 0.35


## Icon `i`'s tag while it plays ([] : the hub's own).
func tag(i: int) -> Array:
	var id := String(CardHub.ICONS[i].id)
	match id:
		CardHub.RUN, CardHub.RUN_QUICK:
			return ["CLEAN", "mint"] if ct() < float(hit.get(i, 0.0)) else ["INFECTED", "red"]
		CardHub.TUTORIAL:
			if hub.tutorial_due:
				return ["NEW", "gold"] if ct() >= float(hit.get(i, 99.0)) else ["", ""]
	return []


## The folder chosen while it plays (-1: none; TUTORIAL as the robot gets there).
func sel() -> int:
	return hub.first_sel() if ct() >= WALK.y else -1


## File `id` is on the desktop now / cracked / its label lit.
func file_shown(id: String) -> bool:
	return id != "exe" or ct() >= EXE_SHOWS


func exe_cracked() -> bool:
	return ct() >= BURST


func file_lit(id: String) -> bool:
	var c := ct()
	return (id == "web" and c >= 1.6 and c < 2.6) or (id == "exe" and c >= 9.8 and c < BURST)


func sticker_bob() -> bool:
	return not calm and int(anim() * 4.0) % 2 == 1 and ct() < FREEZE.x


## SYSOP's face and whether its mouth moves.
func face() -> String:
	var l := line_now()
	var f := String(l[2])
	if f == "panic":
		return "surprised" if calm or int(anim() * 6.0) % 2 == 1 else "worried"
	var said := String(l[1])
	var talking := said != "" and ct() - float(l[0]) < maxf(1.2, said.length() / BOX_CPS) and int(anim() * 8.0) % 2 == 0 and not frozen()
	return "talk" if talking else f


## SYSOP's (and the box's) shake in a panic.
func jolt() -> Vector2:
	if not panic() or calm:
		return Vector2.ZERO
	var a := anim()
	return Vector2(1 if int(a * 20.0) % 2 == 1 else -1, int(a * 14.0) % 2)


# --- the pointer -------------------------------------------------------------------------------

func _spot(w: Variant) -> Vector2:
	var o := _o()
	match w:
		"web":
			return o + WEB_AT + Vector2(12, 11)
		"exe":
			return o + EXE_AT + Vector2(11, 11)
		"btn":
			var b := KitIntro.BTN
			return o + BROWSER_AT + Vector2(b.position.x + b.size.x / 2.0 + 14.0, b.position.y + 12.0)
		"res1":
			return o + BROWSER_AT + Vector2(70, 72)
	return o + (w as Vector2)


func pointer_at() -> Vector2:
	var c := ct()
	for i in PTR.size() - 1:
		if c < float(PTR[i + 1][0]):
			var q := _ease((c - float(PTR[i][0])) / (float(PTR[i + 1][0]) - float(PTR[i][0])))
			return _spot(PTR[i][1]).lerp(_spot(PTR[i + 1][1]), q)
	return _spot(PTR[PTR.size() - 1][1])


static func _ease(q: float) -> float:
	q = clampf(q, 0.0, 1.0)
	return q * q * (3.0 - 2.0 * q)


# --- the browser's state -----------------------------------------------------------------------

func browser_state() -> Dictionary:
	var c := ct()
	var a := anim()
	var page := "scam" if c >= 5.95 else ("load" if c >= 5.75 else ("results" if c >= 4.95 else ("load" if c >= 4.75 else "home")))
	var typed := clampi(floori((c - TYPE0) * TYPE_CPS), 0, KitIntro.SEARCH.length())
	var st := {"page": page, "scam_load": c >= 5.75, "typed": typed,
		"caret": int(a * 3.0) % 2 == 0 or (c > TYPE0 and typed < KitIntro.SEARCH.length()),
		"search_down": c > 4.6 and c < 4.75, "load_n": int((c - (4.75 if c < 5.0 else 5.75)) * 40.0) % 8,
		"shown": mini(3, 1 + floori((c - 4.95) / 0.1)), "hot": c >= 5.5 and c < 5.75, "visited": c >= 5.7,
		"bands": mini(3, 1 + floori((c - 5.95) / 0.12)), "flash": not calm and int(a * 5.0) % 2 == 1,
		"bit_f": int(a * 8.0) % 4, "pulse": not calm and int(a * 4.0) % 2 == 0 and c < 7.0, "down": c >= 7.0 and c < 7.15,
		"dl": clampf((c - 7.1) / 0.55, 0.0, 1.0) if c >= 7.1 and c < 7.75 else -1.0,
		"status": "DONE. 1 FILE." if c >= 7.75 else ("CONNECTING..." if page == "load" else "DONE")}
	if page != "home":   # only what the page shows goes in the key
		st.caret = false
		st.typed = 0
	if page != "results":
		st.shown = 0
		st.hot = false
		st.visited = false
	if page != "scam":
		st.bands = 0
		st.flash = false
		st.bit_f = 0
		st.pulse = false
	if page != "load":
		st.load_n = 0
	return st


func _browser_tex() -> ImageTexture:
	var st := browser_state()
	var key := str(st)
	if key != _bkey or _btex == null:
		_bkey = key
		var img := KitIntro.browser(st).img
		if _btex == null:
			_btex = ImageTexture.create_from_image(img)
		else:
			_btex.update(img)
	return _btex


# --- drawing (from the hub's _draw) -------------------------------------------------------------

func _frame(r: Rect2, col: Color) -> void:
	r = Rect2(r.position.round(), r.size.round())
	hub.draw_rect(Rect2(r.position, Vector2(r.size.x + 1, 1)), col)
	hub.draw_rect(Rect2(r.position + Vector2(0, r.size.y), Vector2(r.size.x + 1, 1)), col)
	hub.draw_rect(Rect2(r.position, Vector2(1, r.size.y)), col)
	hub.draw_rect(Rect2(r.position + Vector2(r.size.x, 0), Vector2(1, r.size.y)), col)


## A RUN drive while it plays: a clean blue window until its bug lands, then the bar wipes red,
## the rot blooms out from the folder, the pips go red one by one.
func draw_window(o: Vector2, win: Rect2i, title: String, pips: int, icon: int) -> void:
	var h := hub
	var w := Rect2(o + Vector2(win.position), Vector2(win.size))
	var mid := Vector2(win.position) + Vector2(79, 60)
	var since := ct() - float(hit.get(icon, 99.0))
	var a := anim()
	h.draw_rect(Rect2(w.position + Vector2(3, 3), w.size), KitHub.col("black"))
	h.draw_rect(w, KitHub.col("screen"))
	var red := 0 if since < 0.0 else mini(14, floori(since / 0.25 * 14.0))
	h.draw_rect(Rect2(w.position, Vector2(w.size.x, 14)), KitHub.col("bar_hi"))
	h.draw_rect(Rect2(w.position + Vector2(0, 1), Vector2(w.size.x, 13)), KitHub.col("bar"))
	if red > 0:
		h.draw_rect(Rect2(w.position, Vector2(w.size.x, red)), KitHub.col("run_bar"))
		h.draw_rect(Rect2(w.position, Vector2(w.size.x, 1)), KitHub.col("run_bar_hi"))
	_frame(Rect2(w.position, w.size - Vector2.ONE), KitHub.col("black"))
	h.draw_texture(h._txt(title, "bone", 4) if red >= 14 else h._txt(title, "mint", 3), w.position + Vector2(5, 2))
	h.draw_rect(Rect2(w.position + Vector2(w.size.x - 13, 3), Vector2(9, 9)), KitHub.col("black"))
	h.draw_rect(Rect2(w.position + Vector2(w.size.x - 11, 7), Vector2(5, 1)), KitHub.col("white"))
	if since > 0.0:
		var reach := 8.0 + since / 0.9 * 90.0
		var n := mini(40 if pips == 4 else 70, h.rot.size())
		for k in n:
			var r := h.rot[k]
			if Vector2(r.x, r.y).length() > reach:
				continue
			if not calm and sin(a * 1.3 + float(KitArt.hash3(r.x, r.y + int(mid.x), 3) % 628) / 100.0) < -0.2:
				continue
			var s := 2 if r.z == 1 else 4
			h.draw_rect(Rect2(o + mid + Vector2(r.x, r.y), Vector2(s, s)), KitHub.col("rot%d" % r.z))
	var x0 := mid.x - (pips * 14 - 2) / 2.0
	for i in pips:
		h.draw_rect(Rect2(o + Vector2(x0 + i * 14, 139), Vector2(12, 7)), KitHub.col("black"))
		var turned := since > 0.3 + i * 0.07
		var lit := turned and i == 0 and not calm and int(a * 2.0) % 2 == 1
		h.draw_rect(Rect2(o + Vector2(x0 + 1 + i * 14, 140), Vector2(10, 5)),
				KitArt.c("gold", 3) if lit else (KitHub.col("sector") if turned else KitArt.c("mint", 2)))
	var done := since > 0.3 + pips * 0.07
	h._draw_c(h._txt("SECTOR 1/%d: %s" % [pips, "BOOT SECTOR" if done else "CLEAN"], "bone" if done else "mint", 3), o.x + mid.x, o.y + 152)


## The poof on a drive's folder swap, the exe's poof as it lands.
func draw_poofs() -> void:
	var h := hub
	var c := ct()
	var psz := h._sprite_size("fx_poof")
	for i in CardHub.ICONS.size():
		var id := String(CardHub.ICONS[i].id)
		if id != CardHub.RUN and id != CardHub.RUN_QUICK:
			continue
		var hh := float(hit.get(i, 99.0))
		if c >= hh + 0.35 and c < hh + 0.59:
			var r := h.icon_rect(i)
			h._sprite("fx_poof", 0 if c < hh + 0.47 else 1, Vector2(r.get_center().x - psz.x / 2.0, r.position.y + 10), false)
	if c >= EXE_SHOWS and c < EXE_SHOWS + 0.24:
		h._sprite("fx_poof", 0 if c < EXE_SHOWS + 0.12 else 1, _o() + EXE_AT + Vector2(3, 3), false)


## The bugs: out of the exe on an arc (out fast, land soft), then their orbits.
func draw_bugs() -> void:
	var h := hub
	var c := ct()
	var bt := FREEZE.x if frozen() else c
	var from := _o() + EXE_AT + Vector2(10, 8)
	for b in h.bugs.size():
		var bug: Dictionary = h.bugs[b]
		if c < go[b]:
			continue
		if String(CardHub.ICONS[int(bug.icon)].id) == CardHub.TUTORIAL and not h.tutorial_due:
			continue   # a replay after the tutorial: its virus is gone
		var sz := h._sprite_size(String(bug.name))
		var p: Vector2
		var flip: bool
		if c < land[b]:
			var to := h._bug_at(bug, land[b])
			var q0 := clampf((c - go[b]) / fly[b], 0.0, 1.0)
			var q := 1.0 - (1.0 - q0) * (1.0 - q0)
			var out := float(KitArt.hash3(int(bug.icon), int(bug.r), 11) % 60) - 30.0
			var c1 := from + Vector2(out * 1.6, -40.0 - float(KitArt.hash3(int(bug.r), 2, 5) % 30))
			p = from * (1.0 - q) * (1.0 - q) + c1 * 2.0 * (1.0 - q) * q + to * q * q
			flip = to.x < from.x
			if c - go[b] < 0.1:
				h._sprite("fx_poof", 0, from - Vector2(h._sprite_size("fx_poof").x / 2.0, 6), false)
		else:
			p = h._bug_at(bug, bt)
			flip = sin(float(bug.ph) + bt * float(bug.sp)) * float(bug.sp) > 0.0
		h._sprite(String(bug.name), int(bt * 4.0 + float(bug.ph)) % 2, p - sz / 2.0, flip)


## Where the robot stands at script time `c`: the wake spot, then an L (along the floor to the
## folders' column, then up it) to its folder.
func robot_at(c: float) -> Vector2:
	var start := _o() + WAKE_AT
	var home := hub.stand(hub.first_sel())
	var wq := clampf((c - WALK.x) / (WALK.y - WALK.x), 0.0, 1.0)
	var l1 := absf(home.x - start.x)
	var l2 := absf(home.y - start.y)
	var d := wq * (l1 + l2)
	if d < l1:
		return Vector2(lerpf(start.x, home.x, d / l1), start.y)
	return Vector2(home.x, lerpf(start.y, home.y, (d - l1) / maxf(l2, 0.001)))


## The antivirus: SYSOP's mint trace to the floor, the robot lands powered off, the colour fills it
## bottom-up behind a scan line, it hops twice with sparks, looks round; brackets and YOU.
func draw_robot() -> void:
	var h := hub
	var c := ct()
	var a := anim()
	var w0 := c - WAKE
	if w0 < 0.0:
		return
	var rs := h._sprite_size("player")
	var stand := robot_at(c)
	var walking := c > WALK.x and c < WALK.y
	if w0 < 0.45:   # the launch trace: SYSOP's head to the spot, in mint dashes
		var src := Vector2(19, h.frame.y - 40)
		var dst := stand - Vector2(0, rs.y / 2.0)
		var reach := clampf(w0 / 0.35, 0.0, 1.0)
		var crawl := int(w0 * 60.0)
		var pts := KitBuf.points(src.x, src.y, dst.x, dst.y)
		var n := int(pts.size() * reach)
		for i in n:
			if (i + crawl) % 4 >= 2:
				continue
			h.draw_rect(Rect2(Vector2(pts[i]), Vector2.ONE), KitArt.c("mint", 4) if (i + crawl) % 8 < 2 else KitArt.c("mint", 3))
	if w0 < 0.4:
		return
	var f := 2 + int(a * 10.0) % 4 if walking else int(a * 2.0) % 2
	var flip := false
	if walking:
		flip = h.stand(h.first_sel()).x < (_o() + WAKE_AT).x
	var hop := 0
	if w0 >= 1.25 and w0 < 1.7:
		hop = HOP[mini(8, int((w0 - 1.25) * 20.0))]
	if w0 >= 1.85 and w0 < 2.2:
		flip = true   # it looks round: left, then back
	var at := (stand - Vector2(rs.x / 2.0, rs.y - hop)).round()
	var shell := h._tex("intro_shell|%d|%s" % [f, flip], func() -> KitBuf: return KitIntro.shell(f, flip))
	if w0 < 0.8:
		h.draw_texture(shell, at)   # powered off
	elif w0 < 1.2:
		var rows := int((w0 - 0.8) / 0.4 * rs.y)
		h.draw_texture_rect_region(shell, Rect2(at, Vector2(rs.x, rs.y - rows)), Rect2(Vector2.ZERO, Vector2(rs.x, rs.y - rows)))
		var tex := KitArt.tex_of("title_spr|player|%d|%s" % [f, flip], func() -> KitBuf: return KitArt.sprite("player", f, false, flip))
		h.draw_texture_rect_region(tex, Rect2(at + Vector2(0, rs.y - rows), Vector2(rs.x, rows)), Rect2(Vector2(0, rs.y - rows), Vector2(rs.x, rows)))
		h.draw_rect(Rect2(at + Vector2(-2, rs.y - rows - 1), Vector2(rs.x + 4, 1)), KitArt.c("mint", 4))
	else:
		h._sprite("player", f, at, flip)
	if w0 < 0.64:
		var psz := h._sprite_size("fx_poof")
		h._sprite("fx_poof", 0 if w0 < 0.52 else 1, Vector2(stand.x - psz.x / 2.0, stand.y - rs.y + 2), false)
	if w0 >= 1.25 and w0 < 1.5:
		for k in 4:
			h._sprite("fx_spark", int((w0 - 1.25) * 15.0) % 3, Vector2(stand.x - 10 + (k % 2) * 14, stand.y - rs.y - 2 + (k / 2) * 12), k % 2 == 1)
	if w0 >= 0.8 and w0 < 1.25 and int(w0 * 10.0) % 2 == 0 and not calm:
		h.draw_rect(Rect2(at + Vector2(roundf(rs.x / 2.0), -4), Vector2(1, 2)), KitArt.c("gold", 4))   # a boot blink
	if c >= BRACKETS.x and c < BRACKETS.y:
		var pulse := 0 if calm else int(a * 4.0) % 2
		_brackets(Rect2(stand.x - rs.x / 2.0 - 4 - pulse, stand.y - rs.y - 4 - pulse, rs.x + 8 + pulse * 2, rs.y + 8 + pulse * 2),
				KitArt.c("gold", 4 if pulse == 1 else 3))
		h._draw_c(h._txt("YOU", "gold", 3), stand.x, stand.y - rs.y - 16)


## Four gold corner brackets (ink-backed), `l` px arms.
func _brackets(r: Rect2, col: Color, l := 5) -> void:
	var h := hub
	var x := roundf(r.position.x)
	var y := roundf(r.position.y)
	var w := roundf(r.size.x)
	var ht := roundf(r.size.y)
	var cs := [[x, y, 1, 1], [x + w - 1, y, -1, 1], [x, y + ht - 1, 1, -1], [x + w - 1, y + ht - 1, -1, -1]]
	for pass_i in 2:
		for cr: Array in cs:
			var bx: float = cr[0]
			var by: float = cr[1]
			var dx: int = cr[2]
			var dy: int = cr[3]
			var hx := minf(bx, bx + dx * (l - 1))
			var vy := minf(by, by + dy * (l - 1))
			if pass_i == 0:
				h.draw_rect(Rect2(hx - 1, by - 1, l + 2, 3), KitArt.ink())
				h.draw_rect(Rect2(bx - 1, vy - 1, 3, l + 2), KitArt.ink())
			else:
				h.draw_rect(Rect2(hx, by, l, 1), col)
				h.draw_rect(Rect2(bx, vy, 1, l), col)


## The browser: the zoom out of its icon, the pages, the tear-out in strips.
func draw_browser() -> void:
	var h := hub
	var c := ct()
	var at := _o() + BROWSER_AT
	var size := Vector2(KitIntro.BROWSER)
	if c >= 1.9 and c < 2.4:   # four stepped outlines, an old OS zoom
		var ic := Rect2(_o() + WEB_AT, Vector2(KitIntro.FILE, KitIntro.FILE))
		var n := mini(4, 1 + int((c - 1.9) / 0.1))
		for k in n:
			var q := (k + 1) / 4.0
			_frame(Rect2(ic.position.lerp(at, q), ic.size.lerp(size, q)), KitArt.c("bone", 4) if k == n - 1 else KitArt.c("grey", 2))
	if c < 2.4 or c >= TEAR + 0.4:
		return
	var tex := _browser_tex()
	if c < TEAR:
		h.draw_texture(tex, at)
		return
	var q := (c - TEAR) / 0.4   # ten strips slide apart, alternate sides, in steps of 8 px
	var n := 10
	var sh := ceilf(tex.get_height() / float(n))
	for i in n:
		var d := roundf(q * q * 260.0 / 8.0) * 8.0 * (1.0 if i % 2 == 1 else -1.0)
		if (i * 7 + int(q * 10.0)) % 5 == 0 and q > 0.4:
			continue
		var y0 := i * sh
		var hh := minf(sh, tex.get_height() - y0)
		if hh > 0.0:
			h.draw_texture_rect_region(tex, Rect2(at + Vector2(d, y0), Vector2(tex.get_width(), hh)), Rect2(0, y0, tex.get_width(), hh))


## SYSOP's own OS arrow (a click pushes it 1 px), the hourglass in the freeze; gone with the browser.
func draw_pointer() -> void:
	var h := hub
	var c := ct()
	if c >= TEAR + 0.25:
		return
	var p := pointer_at().round()
	if c >= FREEZE.x - 0.04:
		h.draw_texture(h._tex("intro_hourglass", func() -> KitBuf: return KitIntro.hourglass()), p - Vector2(4, 5))
		return
	var down := false
	for k: float in CLICKS:
		if c >= k and c < k + 0.08:
			down = true
	h.draw_texture(h._tex("os_pointer", func() -> KitBuf: return KitHub.pointer()), p + Vector2(0, 1 if down else 0))


## Wraps `s` into lines of at most `w` px.
static func wrap_text(s: String, w: int) -> Array[String]:
	var out: Array[String] = [""]
	for word in s.split(" "):
		var cur := out[out.size() - 1]
		var t := word if cur == "" else cur + " " + word
		if KitArt.text_width(t) > w and cur != "":
			out.append(word)
		else:
			out[out.size() - 1] = t
	return out


## SYSOP's text box for the scene: over the taskbar's left, a tail to SYSOP, its name on a tab. The
## line types at BOX_CPS (real time: it types on through a hold); a gold arrow when it is all out.
## In a panic it shakes with SYSOP and the tab goes red.
func draw_box(bars: Rect2) -> void:
	var h := hub
	var l := line_now()
	var pn := panic() and not calm
	var b := Rect2(bars.position + Vector2(BOX.position.x + (jolt().x if pn else 0.0), bars.size.y - BOX.position.y), BOX.size)
	var k := KitArt.ink()
	var scr := KitHub.col("screen")
	for j in 7:   # the tail to SYSOP's screen
		h.draw_rect(Rect2(b.position.x - 7 + j, b.position.y + 14 + j, 8 - j, 1), k)
	for j in range(1, 6):
		h.draw_rect(Rect2(b.position.x - 6 + j, b.position.y + 14 + j, 7 - j, 1), scr)
	h.draw_rect(b, k)
	h.draw_rect(b.grow(-1), scr)
	h.draw_rect(Rect2(b.position + Vector2(2, 2), Vector2(b.size.x - 4, 1)), KitHub.col("bar_hi"))
	h.draw_rect(Rect2(b.position + Vector2(2, b.size.y - 3), Vector2(b.size.x - 4, 1)), KitHub.col("bar"))
	for j in range(1, 6):
		h.draw_rect(Rect2(b.position.x, b.position.y + 14 + j, 1, 1), scr)
	var nw := KitArt.text_width("SYSOP") + 10
	h.draw_rect(Rect2(b.position + Vector2(8, -9), Vector2(nw, 11)), k)
	h.draw_rect(Rect2(b.position + Vector2(9, -8), Vector2(nw - 2, 10)), KitHub.col("run_bar") if pn else KitHub.col("bar"))
	h.draw_rect(Rect2(b.position + Vector2(9, -8), Vector2(nw - 2, 1)), KitHub.col("run_bar_hi") if pn else KitHub.col("bar_hi"))
	h.draw_texture(h._txt("SYSOP", "bone", 4) if pn else h._txt("SYSOP", "mint", 3), b.position + Vector2(13, -8))
	var s := String(l[1])
	if s == "":
		return
	var n := mini(s.length(), floori((real - real_of(float(l[0]))) * BOX_CPS))
	var ramp := ["red", 4] if String(l[2]) == "panic" else (["gold", 3] if String(l[2]) == "worried" else ["bone", 4])
	var left := n
	var lines := wrap_text(s, int(b.size.x) - 24)
	for i in lines.size():
		var part := lines[i].substr(0, maxi(0, left))
		left -= lines[i].length() + 1
		if part == "":
			continue
		var tex := h._txt(lines[i], String(ramp[0]), int(ramp[1]))
		var pw := minf(tex.get_width(), KitArt.text_width(part) + 1.0)   # its last letter and its shadow
		h.draw_texture_rect_region(tex, Rect2(b.position + Vector2(10, 11 + i * 12), Vector2(pw, tex.get_height())), Rect2(0, 0, pw, tex.get_height()))
	if n >= s.length() and (calm or int(anim() * 3.0) % 2 == 0):
		var more := h._tex("intro_more", func() -> KitBuf:
			var m := KitBuf.new(7, 5)
			KitIntro.inked(m, ["ggggg", ".ggg.", "..g.."], {"g": KitArt.c("gold", 3)}, 1, 1)
			return m)
		h.draw_texture(more, b.position + Vector2(b.size.x - 15, b.size.y - 11))


## The freeze's tears: three short ones, bands of the wallpaper shifted in 8 px steps with a
## magenta / cyan seam (not under reduce_flashing).
func draw_tears(wall: Texture2D) -> void:
	if calm or not frozen():
		return
	var h := hub
	var c := ct()
	var fw := float(h.frame.x)
	for t0: float in [10.18, 10.33, 10.48]:
		if c < t0 or c >= t0 + 0.06:
			continue
		for k in 5:
			var h0 := KitArt.hash3(roundi(t0 * 100.0), k, 21)
			var yy := 16.0 + float(h0 % maxi(1, h.frame.y - 60))
			var hh := 3.0 + float((h0 >> 9) % 14)
			var dx := float(((h0 >> 4) % 5 - 2) * 8)
			if dx == 0.0:
				dx = 8.0
			h.draw_texture_rect_region(wall, Rect2(dx, yy, fw, hh), Rect2(0, yy, fw, hh))
			h.draw_rect(Rect2(0, yy, fw, 1), KitArt.ink())
			if k == 2:
				h.draw_rect(Rect2(0, yy, fw, 1), KitArt.c("magenta", 3))
				h.draw_rect(Rect2(0, yy + hh - 1, fw, 1), KitArt.c("cyan", 3))
