class_name KitTerm
extends RefCounted
## M71c (PLAN 0.16.6): the diagnostic terminal's art. M74b (owner 2026-12-03, the v14 mockup's
## armory, scenes 5a-5d): the terminal is a room the player walks in. A wall of machines along
## the top (the computer with the gun bench (M155; two weapon offers before) and the heart, each with its price; the
## bits count and the hearts under it; the module socket with its hatch; the STAGE n / DEPLOY
## plate), a free floor under it, and the upgrade machine standing on the floor's right (one
## socket, a CONFIRM button at 250 bits, a RANDOM dice at 100). Art px of the room (the game
## view right of the tower), w x h; the mockup's view is 432 wide and everything right of the
## computer keeps to the right edge on a wider one. Presentation only: plain values in, pixels
## out. The machine shows no widget preview (owner: only the chip's upgrade animation).
## M74e (owner playtest): the STAGE n / DEPLOY plate is gone. The way on is a DOOR in the wall
## between the computer and the module socket (the socket moved right into the plate's place),
## styled like the rooms' doors (gold posts, the dark passage, the floor running in, mint
## chevrons) with a "STAGE n" (or "EXIT") sign over it; the player walks up into it to leave.
## The machine stands LANE under the wall: the bought module drops out of the hatch into that
## walkway.
## The upgrade machine is gone. In its corner, on the floor: a compact low server pedestal
## (pedestal()) with the cable serpent (KitSerpent) nested on it. Its upgrades are bought in the
## Rewire overlay (KitRewire), opened at the serpent: the socket, CONFIRM and the dice live there.
## Over the door, a PASSIVES display: the run's buff chips (the HUD's buff bar, hidden in the
## armory) at twice their size.

const WALL_H := 164        ## the wall of machines; the floor starts under it (two floor squares taller than it was)
const REF_W := 432         ## the mockup's view width
const MACHINE := Vector2i(76, 34)   ## the serpent's pedestal: a low server on the floor
const LANE := 78          ## the floor between the wall and the pedestal's top
const PED_TOP := 12        ## the pedestal's top face (the serpent's nest rests on it); its front is under it
const STATION := Vector2i(92, 92)
const WALLET := Rect2i(8, 112, 104, 26)
const HEARTS_AT := Vector2i(120, 120)
const HEARTS_BOX := Rect2i(114, 112, 106, 26)   ## the hearts' readout: the bits count's twin
const HEARTS_END := 216    ## M74e: the hearts' row ends here at its cap (8): the door stays right of it
const DOOR := Vector2i(48, 64)   ## M74e: the exit door's frame (posts and lintel), its foot on the floor line
const SIGN_H := 16         ## ...the sign over it
const DOOR_POST := 5       ## ...a post's width: the passage is between them
const DOOR_IN := 22        ## ...how deep the passage goes into the wall (art px; the player walks in)
const DOOR_GO := 8         ## ...the player's middle this far inside the wall line: the door takes them
const SCREEN := KitArt.DEEP            ## the glass (#07262e)


static func _dw(w: int) -> int:
	return maxi(0, w - REF_W)


## The computer's glass.
static func crt_rect(_w := REF_W, _h := 288) -> Rect2i:
	return Rect2i(16, 8, 184, 74)


## Weapon offer `slot` (its card and its price), the heart.
static func weapon_rect(slot: int) -> Rect2i:
	var c := crt_rect()
	return Rect2i(c.position.x + 6 + slot * 58, c.position.y + 1, 50, 72)


## M155: the gun bench: the two weapon cards' place (the gun in hand, its +N, the next step, its price).
static func bench_rect() -> Rect2i:
	var c := crt_rect()
	return Rect2i(c.position.x + 6, c.position.y + 1, 108, 72)


static func heal_rect() -> Rect2i:
	var c := crt_rect()
	return Rect2i(c.position.x + 124, c.position.y + 1, 56, 72)


## The module socket on the wall (its box; the hatch hangs under it).
static func station_at(w: int) -> Vector2i:
	return Vector2i(314 + _dw(w), 2)   # M74e: in the old plate's place (the door is left of it)


static func module_rect(w: int) -> Rect2i:
	return Rect2i(station_at(w), Vector2i(STATION.x, WALL_H - 4 - station_at(w).y))


static func hatch_rect(w: int) -> Rect2i:
	return Rect2i(Vector2i(station_at(w).x + 28, WALL_H - 34), Vector2i(36, 30))


## Where a bought module lands on the floor (the ground point under the hatch, in the walkway
## between the wall and the machine).
static func land_at(w: int) -> Vector2i:
	return Vector2i(station_at(w).x + 46, WALL_H + 20)


## M74e: the exit door's frame (its top-left; DOOR big, its foot on the wall's bottom line),
## centred between the hearts' row and the module socket.
static func door_at(w: int) -> Vector2i:
	return Vector2i((HEARTS_END + station_at(w).x) / 2 - DOOR.x / 2, WALL_H - DOOR.y)


static func door_rect(w: int) -> Rect2i:
	return Rect2i(door_at(w), DOOR)


## The passage between the posts (the player walks into it; its foot is the wall's line).
static func passage_rect(w: int) -> Rect2i:
	var d := door_at(w)
	return Rect2i(d.x + DOOR_POST, d.y + 6, DOOR.x - DOOR_POST * 2, DOOR.y - 6)


## The door with its sign (what a click deploys, what the door's buffer covers).
static func deploy_rect(w: int) -> Rect2i:
	var d := door_at(w)
	return Rect2i(d.x - 6, d.y - SIGN_H, DOOR.x + 12, DOOR.y + SIGN_H)


## The serpent's pedestal (its top-left; MACHINE big): the floor's bottom-right corner, the old
## upgrade machine's spot, floor all round it.
static func machine_at(w: int) -> Vector2i:
	return Vector2i(w - 106, WALL_H + LANE)


static func machine_rect(w: int) -> Rect2i:
	return Rect2i(machine_at(w), MACHINE)


## The socket (44 x 44), the CONFIRM button, the RANDOM dice block: in the Rewire overlay now.
static func socket_rect(w: int) -> Rect2i:
	return KitRewire.socket_rect(w)


static func confirm_rect(w: int) -> Rect2i:
	return KitRewire.confirm_rect(w)


static func dice_rect(w: int) -> Rect2i:
	return KitRewire.dice_rect(w)


## The serpent on its pedestal, as a click sees it (the nest and the head over the pedestal).
static func serpent_rect(w: int) -> Rect2i:
	return Rect2i(machine_at(w) + Vector2i(-14, -46), Vector2i(MACHINE.x + 28, MACHINE.y + 46))


## Where an upgraded chip lands when the overlay was shut meanwhile (the ground point left of the
## pedestal) and where it comes from (the serpent's mouth).
static func pop_at(w: int) -> Vector2i:
	return machine_at(w) + Vector2i(-40, 30)


static func chute_at(w: int) -> Vector2i:
	return machine_at(w) + Vector2i(8, -30)


## Where the player stands as the armory opens (the floor's left).
static func entry_at(w: int, h: int) -> Vector2i:
	return Vector2i(w / 4, WALL_H + (h - WALL_H) / 2)


## The bits' count (the spent bits fly from there).
static func bits_at() -> Vector2i:
	return WALLET.position + Vector2i(14, 12)


# --- small parts -------------------------------------------------------------------------------

## A price pill, 12 tall: the bit and the price in LCD digits; `can` false: a red line, red digits.
static func pill(g: KitBuf, x: int, y: int, w: int, n: int, can: bool, lit := false) -> void:
	var gd := KitArt.ramp("gold")
	var k := KitArt.ink()
	g.rect(x + 1, y, w - 2, 12, k).rect(x, y + 1, w, 10, k).rect(x + 1, y + 1, w - 2, 10, gd[1] if lit else gd[0])
	g.rect(x + 1, y + 1, w - 2, 1, (gd[4] if lit else gd[2]) if can else KitArt.c("red", 2))
	var s := str(n)
	var tw := 8 + s.length() * 4
	var x0 := x + ((w - tw) >> 1)
	g.blit(KitArt.sprite("bit", 0), x0 - 1, y + 3)
	KitArt.digits(g, s, x0 + 8, y + 4, gd[4] if can else KitArt.c("red", 3))


## A label pill instead of a price ("SOLD", "FULL").
static func label_pill(g: KitBuf, x: int, y: int, w: int, s: String) -> void:
	g.rect(x + 1, y, w - 2, 12, KitArt.ink()).rect(x, y + 1, w, 10, KitArt.ink()).rect(x + 1, y + 1, w - 2, 10, KitArt.c("ink", 1))
	KitArt.text(g, s, x + (w - KitArt.text_width(s)) / 2, y + 2, KitArt.c("mint", 2))


static func _blit_s(g: KitBuf, b: KitBuf, x: int, y: int, s: int) -> void:
	for j in b.h:
		for i in b.w:
			if b.filled(i, j):
				g.rect(x + i * s, y + j * s, s, s, b.at(i, j))


static func _led(g: KitBuf, x: int, y: int, r: Array, on: bool) -> void:
	g.rect(x - 1, y - 1, 4, 4, KitArt.ink()).rect(x, y, 2, 2, r[3] if on else r[0])
	if on:
		g.put(x, y, r[4])


## White corner brackets round a rect (the thing the player stands at).
static func brackets(g: KitBuf, r: Rect2i, col: Color) -> void:
	var x := r.position.x
	var y := r.position.y
	var w := r.size.x
	var h := r.size.y
	g.rect(x, y, 6, 2, col).rect(x, y, 2, 6, col).rect(x + w - 6, y, 6, 2, col).rect(x + w - 2, y, 2, 6, col)
	g.rect(x, y + h - 2, 6, 2, col).rect(x, y + h - 6, 2, 6, col).rect(x + w - 6, y + h - 2, 6, 2, col).rect(x + w - 2, y + h - 6, 2, 6, col)


## The dice (12 x 12): five red pips on white.
static func dice(g: KitBuf, x: int, y: int) -> void:
	var k := KitArt.ink()
	g.rect(x + 1, y - 1, 10, 14, k).rect(x - 1, y + 1, 14, 10, k).rect(x, y, 12, 12, k)
	g.rect(x + 1, y, 10, 12, Color.WHITE).rect(x, y + 1, 12, 10, Color.WHITE).rect(x + 1, y + 11, 10, 1, KitArt.c("grey", 3)).rect(x + 11, y + 1, 1, 10, KitArt.c("grey", 3))
	for q: Array in [[2, 2], [8, 2], [5, 5], [2, 8], [8, 8]]:
		g.rect(x + int(q[0]), y + int(q[1]), 2, 2, KitArt.c("red", 2))


static func chev2(g: KitBuf, x: int, y: int, col: Color) -> void:
	for q in 2:
		g.grid(["X..", "XX.", "XXX", "XX.", "X.."], {"X": col}, x + q * 5, y)


const CHECK := ["......X", ".....XX", "X...XX.", "XX.XX..", ".XXX...", "..X...."]


# --- the room behind everything ------------------------------------------------------------------

## The wall's plates, the floor's tiles, the hazard tape between them, the floor's traces and
## zone, the landing mark under the hatch, a crate and a canister. Nothing here moves.
static func room_bg(w: int, h: int) -> KitBuf:
	var g := KitBuf.new(w, h)
	var k := KitArt.ink()
	var gd := KitArt.ramp("gold")
	g.rect(0, 0, w, h, k)
	g.rect(0, 0, w, WALL_H, KitArt.c("grey", 0))
	for j in range(0, WALL_H, 46):
		var x0 := -((j / 46) % 2) * 30
		for i in range(x0, w, 60):
			g.rect(i, j, 60, 1, k).rect(i, j, 1, 46, k).rect(i + 1, j + 1, 58, 1, KitArt.c("ink", 2))
			g.put(i + 3, j + 3, KitArt.c("ink", 3)).put(i + 56, j + 3, KitArt.c("ink", 3))
	for y in range(WALL_H, h, 16):
		for x in range(0, w, 16):
			g.blit(KitArt.tile(KitArt._floor_name(x / 16, y / 16, 7)), x, y)
	g.rect(0, WALL_H - 4, w, 4, k)
	KitProps.tape(g, 0, WALL_H - 8, w, 4, gd[2], k)
	g.tint(0, WALL_H, w, 5, KitArt.SHADE)
	KitProps.zone(g, 80, WALL_H + 36, 128, 64, 2)
	KitProps.trace(g, [[48, WALL_H + 18], [48, WALL_H + 66], [78, WALL_H + 66]])
	var m := machine_at(w)
	KitProps.trace(g, [[210, WALL_H + 68], [238, WALL_H + 68], [254, WALL_H + 52], [m.x - 4, WALL_H + 52]])
	KitProps.drain(g, 30, h - 44)
	# The landing mark under the hatch: four gold corners.
	var l := land_at(w)
	for n in 4:
		var cx := l.x - 18 + (30 if n % 2 else 0)
		var cy := l.y - 20 + (24 if n > 1 else 0)
		g.rect(cx, cy, 6, 2, gd[1]).rect(cx + (4 if n % 2 else 0), cy - (4 if n > 1 else 0), 2, 6, gd[1])
	KitProps.crate(g, 10, h - 22, KitArt.c("cyan", 2))
	KitProps.canister(g, 52, h - 17, "orange")   # M77c: 22 px right, off the mascot's ledge
	KitProps.pipe_h(g, station_at(w).x + STATION.x + 2, w, 102, KitArt.c("cyan", 2))
	KitProps.pipe_h(g, 0, w, WALL_H - 22, KitArt.c("orange", 2))
	KitProps.conduit(g, w - 10, 14, WALL_H - 26)
	return g


# --- the wall of machines --------------------------------------------------------------------------

## The wall's machines as the armory stands now (one buffer, w x WALL_H). `st` (plain values):
## bits, deny (the count flashes red), minus (bits being spent, shown beside the count), hearts,
## max, bench {gun (its look), tier, plus, max, price, can, rank, pips, open, mag, step, blink} ({}: no gun
## in hand; M155, it replaced the two weapon cards), heal {price, can, full}, module {id, tag, title, price,
## can, sold} ({}: none), near (the item the player stands at: "bench", "heal", "module" or ""). M74e: the
## door is not on it (exit_door: it moves).
static func wall(w: int, st: Dictionary) -> KitBuf:
	var g := KitBuf.new(w, WALL_H)
	var k := KitArt.ink()
	var gy := KitArt.ramp("grey")
	var m := KitArt.ramp("mint")
	var near := String(st.get("near", ""))
	# The computer: a bezel, the glass, two weapon cards (their level as rank cells) and the heart.
	var c := crt_rect()
	var sx := c.position.x
	var sy := c.position.y
	var sw := c.size.x
	var sh := c.size.y
	var b := 9
	g.rect(sx - b, sy - b, sw + b * 2, sh + b * 2, k).rect(sx - b + 1, sy - b + 1, sw + b * 2 - 2, sh + b * 2 - 2, gy[1])
	g.rect(sx - b + 1, sy - b + 1, sw + b * 2 - 2, 1, gy[3]).rect(sx - b + 1, sy - b + 1, 1, sh + b * 2 - 2, gy[3])
	g.rect(sx - b + 1, sy + sh + b - 3, sw + b * 2 - 2, 2, gy[0]).rect(sx + sw + b - 3, sy - b + 1, 2, sh + b * 2 - 2, gy[0])
	g.rect(sx - 6, sy - 6, sw + 12, sh + 12, gy[2]).rect(sx - 3, sy - 3, sw + 6, sh + 6, gy[0]).rect(sx - 2, sy - 2, sw + 4, sh + 4, k)
	g.rect(sx, sy, sw, sh, SCREEN)
	for q: Array in [[sx - 7, sy - 7], [sx + sw + 5, sy - 7], [sx - 7, sy + sh + 5], [sx + sw + 5, sy + sh + 5]]:
		g.rect(q[0], q[1], 2, 2, k).put(q[0], q[1], gy[4])
	bench(g, st.get("bench", {}))
	g.rect(sx + 117, sy + 6, 1, 62, m[1])
	var hr := heal_rect()
	var heal: Dictionary = st.get("heal", {})
	_blit_s(g, KitArt.sprite("heart"), hr.position.x + 14, hr.position.y + 10, 3)
	g.rect(hr.position.x + 40, hr.position.y + 34, 11, 11, k).rect(hr.position.x + 41, hr.position.y + 35, 9, 9, m[2]).rect(hr.position.x + 41, hr.position.y + 35, 9, 1, m[4])
	g.rect(hr.position.x + 43, hr.position.y + 39, 5, 1, k).rect(hr.position.x + 45, hr.position.y + 37, 1, 5, k)
	if bool(heal.get("full", false)):
		label_pill(g, hr.position.x + 6, hr.position.y + 57, 44, "FULL")
	else:
		pill(g, hr.position.x + 6, hr.position.y + 57, 44, int(heal.get("price", 0)), bool(heal.get("can", false)))
	for y in range(sy + 1, sy + sh, 2):
		g.tint(sx, y, sw, 1, KitArt.alpha(m[3], 0.05))
	if near == "bench":
		brackets(g, bench_rect().grow(1), Color.WHITE)
	if near == "heal":
		brackets(g, heal_rect().grow(1), Color.WHITE)
	# The wiring between the wall's readouts (nothing floats: the computer feeds the bits count
	# through a ribbon, the hearts through a fused line; the PASSIVES display plugs into its side).
	var pa := passives_at(w)
	links(g, w)
	# The bits, big, and the hearts under the computer.
	var deny := bool(st.get("deny", false))
	var wl := WALLET
	KitArt.panel(g, wl.position.x, wl.position.y, wl.size.x, wl.size.y, "plum")
	g.rect(wl.position.x + 5, wl.position.y + 4, 94, 18, k).rect(wl.position.x + 6, wl.position.y + 5, 92, 16, SCREEN)
	_blit_s(g, KitArt.sprite("bit", 0), wl.position.x + 9, wl.position.y + 6, 2)
	var bits := str(int(st.get("bits", 0)))
	var minus := int(st.get("minus", 0))
	for i in bits.length():
		KitArt.seg(g, wl.position.x + 32 + i * 13, wl.position.y + 6, bits[i], KitArt.c("red", 3) if deny else (Color.WHITE if minus > 0 else m[3]), 10, 13, 3)
	if minus > 0:
		var ms := "-%d" % minus
		KitArt.text(g, ms, wl.position.x + 96 - KitArt.text_width(ms), wl.position.y + 8, KitArt.c("red", 3))
	var hbx := HEARTS_BOX
	KitArt.panel(g, hbx.position.x, hbx.position.y, hbx.size.x, hbx.size.y, "plum")
	g.rect(hbx.position.x + 3, hbx.position.y + 4, hbx.size.x - 6, 18, k).rect(hbx.position.x + 4, hbx.position.y + 5, hbx.size.x - 8, 16, SCREEN)
	for yy in range(hbx.position.y + 6, hbx.position.y + 21, 2):
		g.tint(hbx.position.x + 4, yy, hbx.size.x - 8, 1, KitArt.alpha(m[3], 0.05))
	var have := int(st.get("hearts", 0))
	for i in int(st.get("max", 0)):
		if i < have:
			g.blit(KitArt.sprite("heart"), HEARTS_AT.x + i * 12, HEARTS_AT.y + 2)
		else:
			g.blit(KitProps.heart_empty(), HEARTS_AT.x + i * 12 - 2, HEARTS_AT.y)
	# The module socket, its chute and its hatch (the chip on sale floats over the well: the node
	# draws it, with its teeth's colours on its borders).
	var mod: Dictionary = st.get("module", {})
	station(g, w, mod, near == "module")
	# The PASSIVES display over the door (its lit slots are the node's: they change every frame).
	passives_frame(g, pa.x, pa.y)
	return g


## M155 (mockup v56b): the gun bench on the computer's glass. Left, the gun in hand as the HUD's card
## (its rarity plate); right, UPGRADE, a recessed gauge of three bars climbing in height (gold: bought;
## the newest blinks white while `blink` is 1; the next one outlined in mint when it is affordable,
## static), +N, the next step's damage in gold (at +3 the total instead) and what the gun has now in
## bone with an ink shadow. M155.1 (owner review): the bottom row is a socket for the E key cap
## (inside the bench, clear of the brackets) and one price plate across the rest; MAX shows there
## only. No gun: EMPTY HAND.
static func bench(g: KitBuf, b: Dictionary) -> void:
	var r := bench_rect()
	var x0 := r.position.x
	var y0 := r.position.y
	var k := KitArt.ink()
	var gd := KitArt.ramp("gold")
	var m := KitArt.ramp("mint")
	var bone := KitArt.ramp("bone")
	if b.is_empty():
		KitArt.text(g, "EMPTY HAND", x0 + (r.size.x - KitArt.text_width("EMPTY HAND")) / 2, y0 + 30, m[2])
		return
	var plus := int(b.get("plus", 0))
	var top := int(b.get("max", 3))
	var step := int(b.get("step", 15))
	var mag := int(b.get("mag", 6))
	var can := bool(b.get("can", false))
	var card := KitTower.weapon_card(String(b.get("gun", "")), true, 0, int(b.get("rank", 1)), mag, mag, false, int(b.get("pips", 5)), false, false,
			int(b.get("open", 99)), false, int(b.get("tier", 0)))
	g.blit(card, x0 + 3 - KitTower.CARD_PAD.x, y0 + 1 - KitTower.CARD_PAD.y)
	# The bottom row: the key cap's socket, then the price plate to the bench's right edge.
	var row := bench_row()
	g.rect(x0 + 3, row.y, KitCard.KEY.x, KitCard.KEY.y, k).rect(x0 + 4, row.y + 1, KitCard.KEY.x - 2, KitCard.KEY.y - 2, KitArt.c("ink", 1))
	if plus >= top:
		label_pill(g, row.x, row.y, x0 + r.size.x - 3 - row.x, "MAX")
	else:
		pill(g, row.x, row.y, x0 + r.size.x - 3 - row.x, int(b.get("price", 0)), can)
	var x1 := x0 + 54
	KitArt.text(g, "UPGRADE", x1, y0 + 3, m[3])
	# The gauge: a recessed bezel, bars 5 / 8 / 11 px tall on one floor.
	var blink := int(b.get("blink", -1))
	var gx := x1 - 1
	var gy := y0 + 14
	var gw := top * 9 + 3
	g.rect(gx, gy, gw, 15, k).rect(gx + 1, gy + 1, gw - 2, 13, KitArt.c("ink", 0)).rect(gx + 1, gy + 1, gw - 2, 1, KitArt.c("ink", 1))
	g.rect(gx + 1, gy + 13, gw - 2, 1, KitArt.c("grey", 1))
	var floor_y := gy + 12
	for i in top:
		var bh := 5 + i * 3
		var bx := gx + 2 + i * 9
		var by := floor_y - bh + 1
		if i < plus:
			var white := blink == 1 and i == plus - 1
			g.rect(bx, by, 7, bh, Color.WHITE if white else gd[3]).rect(bx, by, 7, 1, Color.WHITE if white else gd[4]).rect(bx + 6, by + 1, 1, bh - 1, Color.WHITE if white else gd[2])
		elif i == plus and can:
			g.rect(bx, by, 7, bh, m[3]).rect(bx + 1, by + 1, 5, bh - 2, KitArt.c("ink", 1))
		else:
			g.rect(bx, by, 7, bh, KitArt.c("grey", 0)).rect(bx, by, 7, 1, KitArt.c("grey", 1))
	KitArt.text(g, "+%d" % plus, gx + gw + 3, y0 + 17, gd[4] if plus > 0 else bone[3])
	if plus < top:
		KitArt.text(g, "+%d%% DMG" % step, x1, y0 + 32, gd[4])
		var now := "NOW +%d%%" % (step * plus)
		KitArt.text(g, now, x1, y0 + 43, bone[4] if plus > 0 else bone[3], false, null, k)
	else:
		KitArt.text(g, "+%d%% DMG" % (step * plus), x1, y0 + 32, gd[4], false, null, k)


## M155.1: the bench's bottom row: where the price plate starts and its top (the E key cap's socket
## sits at the bench's left, `KitCard.KEY` wide, 3 px in).
static func bench_row() -> Vector2i:
	var r := bench_rect()
	return Vector2i(r.position.x + 3 + KitCard.KEY.x + 3, r.position.y + 57)


# --- the wall's electronics --------------------------------------------------------------------------

## A bare board: dark green, an ink line, a lit top edge, a mounting hole in each corner.
static func pcb(g: KitBuf, x: int, y: int, w: int, h: int) -> void:
	var gn := KitArt.ramp("mint")
	g.rect(x, y, w, h, KitArt.ink()).rect(x + 1, y + 1, w - 2, h - 2, gn[0]).rect(x + 1, y + 1, w - 2, 1, gn[1])
	for q: Array in [[2, 2], [w - 4, 2], [2, h - 4], [w - 4, h - 4]]:
		g.rect(x + int(q[0]), y + int(q[1]), 2, 2, KitArt.ink()).put(x + int(q[0]), y + int(q[1]), KitArt.c("gold", 2))


## A copper trace through `list` ([[x, y], ...]), a solder pad at each end.
static func copper(g: KitBuf, list: Array, pads := true) -> void:
	var gd := KitArt.ramp("gold")
	for p in KitProps._poly(list):
		g.put(p.x, p.y, gd[2])
	if pads:
		for q: Array in [list[0], list[-1]]:
			g.rect(int(q[0]) - 1, int(q[1]) - 1, 3, 3, gd[3]).put(int(q[0]), int(q[1]), KitArt.ink())


## A resistor lying along x (9 x 3): its two legs, a bone body, three colour bands.
static func resistor(g: KitBuf, x: int, y: int, band := "red") -> void:
	g.rect(x, y + 1, 9, 1, KitArt.c("grey", 3))
	g.rect(x + 1, y - 1, 7, 5, KitArt.ink()).rect(x + 2, y, 5, 3, KitArt.c("bone", 3)).rect(x + 2, y, 5, 1, KitArt.c("bone", 4))
	g.rect(x + 3, y, 1, 3, KitArt.c(band, 2)).rect(x + 5, y, 1, 3, KitArt.c("gold", 2))


## A capacitor seen from the wall (6 x 9): a can in `ramp`, its lit side, its grey cap.
static func capacitor(g: KitBuf, x: int, y: int, ramp := "cyan") -> void:
	var r := KitArt.ramp(ramp)
	g.rect(x, y, 6, 9, KitArt.ink()).rect(x + 1, y + 1, 4, 7, r[2]).rect(x + 1, y + 1, 1, 7, r[4]).rect(x + 4, y + 1, 1, 7, r[1])
	g.rect(x + 1, y + 1, 4, 2, KitArt.c("grey", 3)).put(x + 1, y + 1, KitArt.c("grey", 4))


## A chip on a board (w x 8): the black package, a notch, legs along its top and bottom.
static func ic(g: KitBuf, x: int, y: int, w: int) -> void:
	for i in range(1, w - 1, 3):
		g.rect(x + i, y - 1, 2, 10, KitArt.c("grey", 3))
	g.rect(x, y + 1, w, 6, KitArt.ink()).rect(x + 1, y + 2, w - 2, 1, KitArt.c("ink", 3)).put(x + 2, y + 4, KitArt.c("grey", 2))


## An edge connector lying along x (w x h): a steel shell, gold fingers in a dark slot.
static func plug(g: KitBuf, x: int, y: int, w: int, h := 7) -> void:
	var gy := KitArt.ramp("grey")
	g.rect(x, y, w, h, KitArt.ink()).rect(x + 1, y + 1, w - 2, h - 2, gy[2]).rect(x + 1, y + 1, w - 2, 1, gy[4]).rect(x + 1, y + h - 2, w - 2, 1, gy[1])
	g.rect(x + 2, y + 3, w - 4, h - 6, KitArt.ink())
	for j in range(3, h - 4, 2):
		g.rect(x + 2, y + j, w - 4, 1, KitArt.c("gold", 3)).put(x + 2, y + j, KitArt.c("gold", 4))


## A flat ribbon cable running down from (x, y0) to y1 (w wide), a header at each end.
static func ribbon(g: KitBuf, x: int, y0: int, y1: int, w := 14) -> void:
	var gy := KitArt.ramp("grey")
	g.rect(x + 1, y0, w - 2, y1 - y0, KitArt.ink())
	for i in range(2, w - 2):
		g.rect(x + i, y0, 1, y1 - y0, gy[3] if i % 2 == 0 else gy[1])
	g.rect(x + 2, y0, 1, y1 - y0, KitArt.c("red", 2))
	for y: int in [y0, y1 - 5]:
		g.rect(x, y, w, 5, KitArt.ink()).rect(x + 1, y + 1, w - 2, 3, KitArt.c("ink", 2)).rect(x + 1, y + 1, w - 2, 1, KitArt.c("ink", 4))
		for i in range(2, w - 2, 3):
			g.put(x + i, y + 3, KitArt.c("gold", 3))


## What ties the wall's readouts to the computer (drawn under them), one connector each: a
## ribbon down to the bits count, one down to the hearts' readout, one edge connector from its
## side into the PASSIVES display.
static func links(g: KitBuf, w: int) -> void:
	var c := crt_rect()
	var foot := c.end.y + 9          # the bezel's bottom line
	var side := c.end.x + 9          # the bezel's right line
	var pa := passives_at(w)
	ribbon(g, WALLET.get_center().x - 9, foot - 1, WALLET.position.y + 2, 18)
	ribbon(g, HEARTS_BOX.get_center().x - 9, foot - 1, HEARTS_BOX.position.y + 2, 18)
	plug(g, side - 3, pa.y + PASSIVES.y / 2 - 6, PASSIVE_GAP + 6, 12)


## THE MODULE STATION (the random module on sale): a steel cabinet with a marquee (MODULE while one
## is on sale), the chip's well between two colour lamps, the module's name and price, and under
## it a ribbed chute with a window down to the hatch the bought chip drops out of. The lamps and
## the well's two contact rows wear the chip's teeth colours (top row and lamps' upper halves: its
## top teeth; bottom: its bottom teeth), as a chip on the floor shows them.
## `mod`: {id, tag, title, price, can, sold, edges [top, bottom] (KitArt ramps' names)} ({}: none).
static func station(g: KitBuf, w: int, mod: Dictionary, near: bool) -> void:
	var k := KitArt.ink()
	var gy := KitArt.ramp("grey")
	var gd := KitArt.ramp("gold")
	var m := KitArt.ramp("mint")
	var sa := station_at(w)
	var x := sa.x
	var y := sa.y
	var has_mod := not mod.is_empty() and not bool(mod.get("sold", false))
	var edges: Array = mod.get("edges", ["", ""]) if has_mod else ["", ""]
	# The chute, behind the cabinet's foot: a ribbed duct with a window, two bolted flanges.
	var hr := hatch_rect(w)
	var cx := hr.position.x + 3
	var cy := y + STATION.y - 2
	var ch := hr.position.y - cy + 2
	g.rect(cx, cy, 30, ch, k).rect(cx + 1, cy, 28, ch, gy[1]).rect(cx + 1, cy, 2, ch, gy[3]).rect(cx + 26, cy, 3, ch, gy[0])
	for yy in range(cy + 5, cy + ch - 4, 9):
		g.rect(cx - 2, yy, 34, 4, k).rect(cx - 1, yy + 1, 32, 2, gy[2]).rect(cx - 1, yy + 1, 32, 1, gy[4])
	g.rect(cx + 8, cy + 9, 14, ch - 18, k).rect(cx + 9, cy + 10, 12, ch - 20, KitArt.c("ink", 1))
	for i in 2:
		KitProps.chevron(g, cx + 15, cy + 13 + i * 7, 2, gd[2] if has_mod else gd[0], 1)
	# Either side of the chute: a vent, a pressure dial.
	KitProps.vent(g, x + 6, cy + 10)
	g.rect(x + 70, cy + 8, 13, 13, k).rect(x + 71, cy + 9, 11, 11, gy[3]).rect(x + 72, cy + 10, 9, 9, KitArt.c("bone", 4))
	g.rect(x + 76, cy + 14, 1, 1, k).rect(x + 77, cy + 13, 1, 1, KitArt.c("red", 2)).rect(x + 78, cy + 12, 1, 1, KitArt.c("red", 2))
	KitProps.cable(g, [[x + 19, cy + 14], [x + 24, cy + 14], [x + 24, cy + 26], [cx, cy + 26]])
	KitProps.cable(g, [[x + 70, cy + 22], [x + 66, cy + 26], [cx + 30, cy + 26]], KitArt.c("orange", 2))
	# The cabinet.
	g.rect(x, y, 92, 92, k).rect(x + 1, y + 1, 90, 90, gy[1]).rect(x + 1, y + 1, 90, 1, gy[3]).rect(x + 1, y + 1, 1, 90, gy[3]).rect(x + 1, y + 89, 90, 2, gy[0]).rect(x + 90, y + 1, 1, 90, gy[0])
	g.rect(x + 4, y + 18, 84, 48, gy[0]).rect(x + 5, y + 19, 82, 46, gy[2]).rect(x + 5, y + 19, 82, 1, gy[3])   # the well's raised plate
	for q: Array in [[4, 4], [86, 4], [4, 86], [86, 86]]:
		g.rect(x + int(q[0]), y + int(q[1]), 2, 2, k).put(x + int(q[0]), y + int(q[1]), gy[4])
	# The marquee.
	g.rect(x + 10, y + 5, 72, 11, k).rect(x + 11, y + 6, 70, 9, KitArt.DEEP if has_mod else KitArt.c("ink", 1))
	if has_mod:
		var label := "MODULE"
		KitArt.text(g, label, x + 46 - KitArt.text_width(label) / 2, y + 6, m[3], false, null, k)
	else:
		for i in 10:
			g.rect(x + 12 + i * 7, y + 8, 6, 5, KitArt.c("ink", 2))
	# The well; with a chip on sale its contact rows are the chip's teeth colours.
	well(g, x + 24, y + 21, false, 0, false)
	for e in 2:
		if String(edges[e]) == "":
			continue
		var r: Array = KitArt.ramp(String(edges[e]))
		for i in 5:
			g.rect(x + 29 + i * 8, y + 22 + e * 39, 3, 3, r[3]).rect(x + 29 + i * 8, y + 22 + e * 39, 3, 1, r[4])
	# The two colour lamps (a glass tube each side: its upper half the top teeth's colour, its
	# lower half the bottom teeth's; dark with nothing on sale).
	for lx: int in [x + 9, x + 75]:
		g.rect(lx, y + 23, 8, 40, k).rect(lx + 1, y + 24, 6, 38, KitArt.c("ink", 1))
		g.rect(lx - 1, y + 22, 10, 3, k).rect(lx, y + 23, 8, 1, gy[4]).rect(lx - 1, y + 61, 10, 3, k).rect(lx, y + 62, 8, 1, gy[2])
		g.rect(lx - 1, y + 41, 10, 3, k).rect(lx, y + 42, 8, 1, gy[3])
		for e in 2:
			if String(edges[e]) == "":
				continue
			var r: Array = KitArt.ramp(String(edges[e]))
			g.rect(lx + 1, y + 25 + e * 19, 6, 16, r[2]).rect(lx + 2, y + 26 + e * 19, 2, 14, r[3]).rect(lx + 2, y + 27 + e * 19, 1, 5, r[4])
	if has_mod:
		var tr := KitCard.tag_ramp(String(mod.get("tag", "")))
		var title := String(mod.get("title", "")).to_upper()
		g.rect(x + 6, y + 66, 80, 13, k).rect(x + 7, y + 67, 78, 11, tr[1]).rect(x + 7, y + 67, 78, 1, tr[3])
		KitArt.text(g, title, x + 46 - KitArt.text_width(title) / 2, y + 69, Color.WHITE, false, null, k)
		pill(g, x + 24, y + 78, 44, int(mod.get("price", 0)), bool(mod.get("can", false)))
	else:
		g.rect(x + 20, y + 70, 52, 8, k)
		for i in 8:
			g.rect(x + 22 + i * 6, y + 72, 4, 4, KitArt.c("ink", 2))
	# The hatch.
	var hx := hr.position.x
	var hy := hr.position.y
	g.rect(hx, hy, 36, 30, k).rect(hx + 1, hy + 1, 34, 28, gy[2]).rect(hx + 1, hy + 1, 34, 1, gy[4]).rect(hx + 4, hy + 5, 28, 21, k).rect(hx + 5, hy + 6, 26, 19, KitArt.c("ink", 1))
	for i in 3:
		KitProps.chevron(g, hx + 17, hy + 10 + i * 6, 2, gd[1], 1)
	if near and has_mod:
		brackets(g, Rect2i(x - 1, y - 1, 94, 94), Color.WHITE)


## M74e: the exit door with its sign, in a buffer of deploy_rect's size (the frame at (6,
## SIGN_H)). `o` (plain values): stage_no, last (the run's last stage: "EXIT"), k (the
## chevrons' step, 0..2; -1: still), ask (-1 none; 0 / 1 the blink's phases: a chip is still on
## the floor: red brackets, phase 1 red lights and chevrons), near (white brackets).
static func exit_door(o: Dictionary) -> KitBuf:
	var bw := DOOR.x + 12
	var g := KitBuf.new(bw, DOOR.y + SIGN_H)
	var k := KitArt.ink()
	var gd := KitArt.ramp("gold")
	var f := KitArt.ramp("floor")
	var m := KitArt.ramp("mint")
	var r := KitArt.ramp("red")
	var ask := int(o.get("ask", -1))
	var step := int(o.get("k", -1))
	var x := 6
	var y := SIGN_H
	var w := DOOR.x
	var h := DOOR.y
	# The sign: a plum plate on two brackets, the next stage's name in gold.
	var last := bool(o.get("last", false))
	# M85: the stage past this armory, as the player sees it (stage n is shown as n + 1, so the next
	# one, n + 1, as n + 2: the KEY STAGE's armory says STAGE 2).
	var label := "EXIT" if last else "STAGE %d" % (int(o.get("stage_no", 1)) + 2)
	var big := KitArt.text_width(label, true) <= bw - 8
	KitArt.panel(g, 0, 0, bw, SIGN_H - 3, "plum")
	g.rect(x + 8, SIGN_H - 3, 2, 3, k).rect(x + w - 10, SIGN_H - 3, 2, 3, k)
	KitArt.text(g, label, (bw - KitArt.text_width(label, big)) / 2, 1 if big else 2, gd[3], big, gd[4], gd[0])
	# M116 (owner 2026-12-10): a teleporter booth, not a door up into another room: a dark alcove
	# with circuit traces on its back, the floor running in at its foot (the pad stands on it: a
	# Teleporter node, CardTerminal's), a cyan emitter under the lintel, copper posts.
	var cu := KitArt.ramp("orange")
	var cy := KitArt.ramp("cyan")
	g.rect(x, y, w, h, k)
	g.rect(x + DOOR_POST, y + 6, w - DOOR_POST * 2, h - 6, KitArt.c("ink", 1))
	for tx: int in [x + DOOR_POST + 5, x + w - DOOR_POST - 7]:
		g.rect(tx, y + 12, 1, h - 34, KitArt.c("ink", 3)).rect(tx - 1, y + 20, 3, 3, KitArt.c("ink", 3)).put(tx, y + 21, cy[1])
	g.rect(x + DOOR_POST + 5, y + 12, w - DOOR_POST * 2 - 11, 1, KitArt.c("ink", 3))
	var fh := 20
	g.rect(x + DOOR_POST, y + h - fh, w - DOOR_POST * 2, fh, f[0]).rect(x + DOOR_POST, y + h - 12, w - DOOR_POST * 2, 12, f[1])
	g.rect(x + DOOR_POST, y + h - 4, w - DOOR_POST * 2, 4, f[2]).rect(x + DOOR_POST, y + h - 4, w - DOOR_POST * 2, 1, f[3])
	# The emitter: a row of lenses under the lintel, one lit at a time; red while a chip is on the floor.
	var ch := r if ask == 1 else cy
	for i in 5:
		var lit := step < 0 or i % 3 == step
		g.rect(x + DOOR_POST + 3 + i * 6, y + 6, 4, 3, k).rect(x + DOOR_POST + 4 + i * 6, y + 7, 2, 1, ch[4] if lit else ch[1])
	# The posts and the lintel in copper, a light on each post.
	for sx: int in [x, x + w - DOOR_POST]:
		g.rect(sx, y, DOOR_POST, h, cu[1]).rect(sx, y, 1, h, cu[3]).rect(sx + DOOR_POST - 1, y, 1, h, cu[0])
		g.rect(sx, y + h - 5, DOOR_POST, 5, cu[2]).rect(sx, y + h - 5, DOOR_POST, 1, cu[4]).rect(sx, y + h - 1, DOOR_POST, 1, cu[0])
		for ly: int in [y + 16, y + 30, y + 44]:
			g.rect(sx + 1, ly, 3, 1, cu[0])
		var led: Color = r[3] if ask == 1 else m[3]
		g.rect(sx + 1, y + 22, 3, 3, k).rect(sx + 2, y + 23, 1, 1, led)
	g.rect(x, y, w, 6, cu[2]).rect(x, y, w, 1, cu[4]).rect(x, y + 5, w, 1, cu[0])
	for q: int in [x + 3, x + w - 5]:
		g.rect(q, y + 2, 2, 2, cu[3]).put(q, y + 2, cu[4])
	if ask >= 0:
		brackets(g, Rect2i(x - 3, y - 2, w + 6, h + 2), r[3])
	elif bool(o.get("near", false)):
		brackets(g, Rect2i(x - 3, y - 2, w + 6, h + 2), Color.WHITE)
	return g


## M116: the armory's entry airlock, on the floor's bottom edge (the player walked up into the
## room through it): a buffer AIRLOCK big, a gold frame round a dark threshold and two hazard-
## striped leaves that meet in the middle. `shut` 0 (open) .. AIRLOCK_STEPS (closed: a red light,
## the seam locked); `sealed`: never opened this visit (a teleport's arrival), its light off.
const AIRLOCK := Vector2i(52, 16)
const AIRLOCK_STEPS := 6
static func airlock(shut: int, sealed := false) -> KitBuf:
	var g := KitBuf.new(AIRLOCK.x, AIRLOCK.y)
	var k := KitArt.ink()
	var gd := KitArt.ramp("gold")
	var gy := KitArt.ramp("grey")
	var w := AIRLOCK.x
	var h := AIRLOCK.y
	g.rect(0, 0, w, h, k)
	g.rect(1, 1, w - 2, 3, gd[2]).rect(1, 1, w - 2, 1, gd[4]).rect(1, 3, w - 2, 1, gd[0])
	for sx: int in [1, w - 5]:
		g.rect(sx, 1, 4, h - 1, gd[1]).rect(sx, 1, 1, h - 1, gd[3]).rect(sx + 3, 1, 1, h - 1, gd[0])
	# The threshold: the corridor's dark, a strip of its floor lit from the room.
	var ix := 5
	var iw := w - 10
	g.rect(ix, 4, iw, h - 4, KitArt.c("ink", 0)).rect(ix, 4, iw, 2, KitArt.c("ink", 2))
	# The leaves, from each post toward the middle.
	var half := iw / 2
	var lw := half * clampi(shut, 0, AIRLOCK_STEPS) / AIRLOCK_STEPS
	for side in 2:
		var lx := ix if side == 0 else ix + iw - lw
		if lw <= 0:
			continue
		g.rect(lx, 4, lw, h - 4, gy[1]).rect(lx, 4, lw, 1, gy[3]).rect(lx, h - 1, lw, 1, gy[0])
		for i in range(0, lw, 6):
			var sxx := lx + i if side == 0 else lx + lw - i - 3
			if sxx >= lx and sxx + 3 <= lx + lw:
				g.rect(sxx, 7, 3, h - 10, gd[2]).rect(sxx, 7, 3, 1, gd[3])
		var edge := lx + lw - 1 if side == 0 else lx
		g.rect(edge, 4, 1, h - 4, gy[4] if shut < AIRLOCK_STEPS else k)
	var closed := shut >= AIRLOCK_STEPS
	var led: Color = gy[1] if sealed else (KitArt.c("red", 3) if closed else KitArt.c("mint", 3))
	g.rect(w / 2 - 2, 0, 4, 4, k).rect(w / 2 - 1, 1, 2, 2, led)
	return g


## Where the airlock stands (its top-left): the floor's bottom edge under the door entry.
static func airlock_at(w: int, h: int) -> Vector2i:
	return Vector2i(door_entry_at(w, h).x - AIRLOCK.x / 2, h - AIRLOCK.y)


## M116: where the player stands when they came in by a door (the KEY STAGE's): just inside the airlock.
static func door_entry_at(w: int, h: int) -> Vector2i:
	return Vector2i(w / 4, h - AIRLOCK.y - 14)


## Where the exit pad stands (its middle): on the booth's floor.
static func pad_at(w: int) -> Vector2i:
	var d := door_at(w)
	return Vector2i(d.x + DOOR.x / 2, WALL_H - 9)


## A chip socket (44 x 44). `lit`: a drop target (mint, dashed, two arrows; `k` the blink).
static func well(g: KitBuf, wx: int, wy: int, lit: bool, k: int, pins := true) -> void:
	var gd := KitArt.ramp("gold")
	var m := KitArt.ramp("mint")
	g.rect(wx, wy, 44, 44, KitArt.ink()).rect(wx + 2, wy + 2, 40, 40, m[0] if lit else KitArt.c("ink", 1))
	g.rect(wx + 2, wy + 2, 40, 2, KitArt.c("ink", 0))   # the top's shade only: the sides stay even
	for i in 5:
		g.rect(wx + 5 + i * 8, wy + 1, 3, 3, gd[2]).rect(wx + 5 + i * 8, wy + 40, 3, 3, gd[2]).rect(wx + 5 + i * 8, wy + 40, 3, 1, gd[4])
	if pins:
		g.rect(wx + 9, wy + 34, 26, 5, KitArt.ink())
		for i in 5:
			g.rect(wx + 11 + i * 5, wy + 35, 3, 3, Color.WHITE if lit and (k + i) % 5 == 0 else gd[3]).put(wx + 11 + i * 5, wy + 35, gd[4])
	if lit:
		var oy := wy + (0 if pins else 3)   # no pin row under it: the mark sits in the well's middle
		for i in range(0, 24, 4):
			g.rect(wx + 10 + i, oy + 5, 2, 1, m[3]).rect(wx + 10 + i, oy + 32, 2, 1, m[3])
		for i in range(0, 28, 4):
			g.rect(wx + 9, oy + 5 + i, 1, 2, m[3]).rect(wx + 34, oy + 5 + i, 1, 2, m[3])
		var dy := 0 if k % 4 < 2 else 2
		KitProps.chevron(g, wx + 22, oy + 14 + dy, 2, m[4], 2)
		KitProps.chevron(g, wx + 22, oy + 22 + dy, 2, m[2], 2)


## THE SERPENT'S PEDESTAL: a compact low dark server standing on the floor (MACHINE big, plus its
## 3 px contact shadow under it). A top face PED_TOP deep (the nest rests on it; KitSerpent draws
## the creature and the plugs in its two front ports), then the front: an upper unit with three
## status lights, vent slats and the ports, a lower unit with four drive bays, a skirt with feet.
## `o` (plain values): mode "idle" | "target" | "loaded" | "flash" | "done" (the Rewire overlay's
## state: the lights follow it), k (8 fps; -1: still).
static func pedestal(o: Dictionary) -> KitBuf:
	var w := MACHINE.x
	var h := MACHINE.y
	var g := KitBuf.new(w, h + 3)
	var k := KitArt.ink()
	var gy := KitArt.ramp("grey")
	var m := KitArt.ramp("mint")
	var mode := String(o.get("mode", "idle"))
	var tick := int(o.get("k", -1))
	g.tint(2, h, w - 2, 3, KitArt.SHADE)
	g.rect(1, 0, w - 2, h, k).rect(0, 1, w, h - 2, k)
	# The top face: a steel slab, a lit lip where it meets the front.
	g.rect(1, 1, w - 2, PED_TOP - 1, gy[1]).rect(1, 1, w - 2, 1, gy[2]).rect(1, 1, 1, PED_TOP - 1, gy[2]).rect(w - 2, 1, 1, PED_TOP - 1, gy[0])
	g.rect(1, PED_TOP, w - 2, 1, gy[3]).put(1, PED_TOP, gy[4])
	# The front: dark, two units.
	var fy := PED_TOP + 1
	g.rect(1, fy, w - 2, h - fy - 1, gy[0]).rect(1, fy, 1, h - fy - 1, gy[1]).rect(w - 2, fy, 1, h - fy - 1, KitArt.c("ink", 1))
	g.rect(1, fy + 10, w - 2, 1, k)
	# The upper unit: three lights, the vents; its two ports are under the serpent's plugs
	# (KitSerpent.body), a spare one between them.
	var busy := mode == "flash"
	var cols: Array = [m, KitArt.ramp("gold"), KitArt.ramp("red")]
	for i in 3:
		var on := (i == 0) or (i == 1 and mode != "idle") or (i == 2 and busy)
		if busy and tick >= 0:
			on = (tick + i) % 2 == 0
		elif i == 0 and tick >= 0 and mode == "idle":
			on = (tick >> 2) % 4 != 0
		var r: Array = cols[i]
		g.rect(4 + i * 5, fy + 2, 4, 4, k).rect(5 + i * 5, fy + 3, 2, 2, r[3] if on else r[0])
		if on:
			g.put(5 + i * 5, fy + 3, r[4])
	for i in 5:
		g.rect(26 + i * 4, fy + 2, 2, 6, k).put(26 + i * 4, fy + 2, KitArt.c("ink", 2))
	g.rect(50, fy + 3, 7, 5, k).rect(51, fy + 4, 5, 3, KitArt.c("ink", 2)).rect(52, fy + 5, 3, 1, KitArt.c("gold", 1))
	# The lower unit: four drive bays, a light on each.
	for i in 4:
		var x := 4 + i * 17
		g.rect(x, fy + 12, 15, 5, k).rect(x + 1, fy + 13, 13, 3, KitArt.c("ink", 2)).rect(x + 1, fy + 13, 13, 1, KitArt.c("ink", 3))
		g.put(x + 12, fy + 15, m[3] if tick < 0 or (tick + i * 3) % 8 < 6 else m[1])
	# The skirt and its feet.
	g.rect(1, h - 3, w - 2, 1, k).rect(1, h - 2, w - 2, 1, gy[0])
	g.rect(3, h - 1, 6, 1, k).rect(w - 9, h - 1, 6, 1, k)
	return g


# --- the PASSIVES display over the exit door -------------------------------------------------------

const PASSIVES := Vector2i(92, 45)   ## the display's frame
const PASSIVE_SLOTS := 4
const PASSIVE_SLOT := 20             ## a slot's width: the bar's chip with its glyph at 2x (14 px), its frame at 1x
const PASSIVE_SLOT_H := 22           ## ...its height: the 16 x 16 seat over a 3 px foot strip
const PASSIVE_LEVEL_H := 7           ## M98.1: the level plate under a slot ("LV4")
const PASSIVE_ZOOM := 2
const PASSIVE_GAP := 6             ## between the computer's bezel and the display: one edge connector bridges it


## The display's top-left on the wall: right against the computer (PASSIVE_GAP from its bezel, two
## edge connectors across the gap), over the exit door, its top the module socket's.
static func passives_at(w: int) -> Vector2i:
	return Vector2i(crt_rect().end.x + 9 + PASSIVE_GAP, station_at(w).y)


## Slot `i`'s top-left, art px of the room.
static func passive_slot_at(w: int, i: int) -> Vector2i:
	return passives_at(w) + Vector2i(3 + i * (PASSIVE_SLOT + 2), 12)


## The display's frame, drawn into the wall at (x, y): the computer's steel (ink line, the bevel,
## corner rivets), a dark header plate reading PASSIVES, four recessed slots with dim brackets.
static func passives_frame(g: KitBuf, x: int, y: int) -> void:
	var k := KitArt.ink()
	var gy := KitArt.ramp("grey")
	var w := PASSIVES.x
	var h := PASSIVES.y
	g.rect(x, y, w, h, k).rect(x + 1, y + 1, w - 2, h - 2, gy[1])
	g.rect(x + 1, y + 1, w - 2, 1, gy[3]).rect(x + 1, y + 1, 1, h - 2, gy[3])
	g.rect(x + 1, y + h - 3, w - 2, 2, gy[0]).rect(x + w - 2, y + 1, 1, h - 2, gy[0])
	for q: Array in [[3, 5], [w - 5, 5]]:
		g.rect(x + int(q[0]), y + int(q[1]), 2, 2, k).put(x + int(q[0]), y + int(q[1]), gy[4])
	# The header plate (M98.1: lower, so a level plate fits under each slot).
	g.rect(x + 8, y + 1, w - 16, 10, k).rect(x + 9, y + 2, w - 18, 8, KitArt.c("ink", 1))
	var label := "PASSIVES"
	KitArt.text(g, label, x + (w - KitArt.text_width(label)) / 2, y + 2, KitArt.c("mint", 3), false, null, k)
	for i in PASSIVE_SLOTS:
		g.blit(passive_slot([], [], []), x + 3 + i * (PASSIVE_SLOT + 2), y + 12)
		g.blit(passive_level(0), x + 3 + i * (PASSIVE_SLOT + 2), y + 12 + PASSIVE_SLOT_H + 1)


## M98.1 (owner 2026-12-09): the level plate under a slot (PASSIVE_SLOT x PASSIVE_LEVEL_H): the
## LINK BOOSTs bought for its link, "LV4" in the upgrade's gold (99 at most); `lv` 0: a dim dash.
static func passive_level(lv: int) -> KitBuf:
	var s := PASSIVE_SLOT
	var g := KitBuf.new(s, PASSIVE_LEVEL_H)
	g.rect(0, 0, s, PASSIVE_LEVEL_H, KitArt.ink()).rect(1, 1, s - 2, PASSIVE_LEVEL_H - 2, KitArt.SLOT_DARK)
	if lv <= 0:
		g.rect(s / 2 - 2, 3, 4, 1, KitArt.c("grey", 1))
		return g
	var num := str(mini(lv, 99))
	var x := (s - (8 + num.length() * 4 - 1)) / 2
	var gd := KitArt.c("gold", 3)
	g.grid(["#...#.#", "#...#.#", "#...#.#", "#....#.", "###..#."], {"#": gd}, x, 1)
	KitArt.digits(g, num, x + 8, 1, gd)
	return g


## One slot of the display (PASSIVE_SLOT x PASSIVE_SLOT_H): a dark screen in a 1 px ink line.
## `rows` empty: an empty slot, dim corner brackets. Else the buff bar's chip (KitRoute.buff_chip,
## M98: the same presentation), larger: its 1 px rim in `rim`, its glyph (`rows`,
## KitRoute.GLYPHS) at PASSIVE_ZOOM in `tones` with a 1 px gutter round it, and a 3 px foot strip:
## a snap's (`kind` "snap") three pips, `n` lit; a timed buff's (`frac` >= 0) time left; solid
## for the rest. A secret combo (`kind` "secret") has cut corners; `boosted` (the LINK BOOST
## raised it) a gold corner. `white`: it just docked.
static func passive_slot(rows: Array, tones: Array, rim: Array, frac := -1.0, white := false, kind := "", n := 1, boosted := false) -> KitBuf:
	var s := PASSIVE_SLOT
	var sh := PASSIVE_SLOT_H
	var z := PASSIVE_ZOOM
	var g := KitBuf.new(s, sh)
	var k := KitArt.ink()
	g.rect(1, 0, s - 2, sh, k).rect(0, 1, s, sh - 2, k)
	g.rect(1, 1, s - 2, sh - 2, KitArt.SLOT_DARK)
	if rows.is_empty():
		var br: Color = KitArt.c("grey", 1)
		for q: Array in [[1, 1, 1, 1], [s - 2, 1, -1, 1], [1, sh - 2, 1, -1], [s - 2, sh - 2, -1, -1]]:
			for d in 3:
				g.put(int(q[0]) + d * int(q[2]), int(q[1]), br).put(int(q[0]), int(q[1]) + d * int(q[3]), br)
		return g
	var hot := kind == "snap" and n >= 3
	g.rect(1, 1, s - 2, sh - 2, rim[3] if hot else rim[2]).rect(1, 1, s - 2, 1, rim[4] if hot else rim[3])
	g.rect(2, 2, s - 4, s - 4, KitArt.SLOT_DARK)
	var at := KitRoute.glyph_origin(rows)
	var map := {"#": tones[3], "+": tones[4], "-": tones[2]}
	for j in mini(rows.size(), KitRoute.GLYPH):
		var line := String(rows[j])
		for i in mini(line.length(), KitRoute.GLYPH):
			if map.has(line[i]):
				g.rect(3 + (at.x + i) * z, 3 + (at.y + j) * z, z, z, map[line[i]])
	var fy := sh - 4
	if kind == "snap":
		var segs: Array = [[1, 5], [7, 6], [14, 5]]
		for i in 3:
			g.rect(int(segs[i][0]), fy, int(segs[i][1]), 3, rim[4] if i < n else rim[0])
			if i < n:
				g.rect(int(segs[i][0]), fy + 2, int(segs[i][1]), 1, rim[3])
		g.rect(6, fy, 1, 3, k).rect(13, fy, 1, 3, k)
	elif frac >= 0.0:
		var lit := clampi(ceili(frac * (s - 2)), 0, s - 2)
		g.rect(1, fy, s - 2, 3, k).rect(1, fy, lit, 3, rim[4]).rect(1, fy + 2, lit, 1, rim[3])
	else:
		g.rect(1, fy + 2, s - 2, 1, rim[1])
	if kind == "secret":
		KitRoute.cut_corners(g)
	if boosted:
		var gd := KitArt.ramp("gold")
		g.put(s - 6, 1, gd[2]).rect(s - 5, 1, 3, 1, gd[3]).put(s - 2, 1, gd[4]).rect(s - 2, 2, 1, 3, gd[3]).put(s - 2, 5, gd[2])
	return g.flashed() if white else g


## Two clamps either side of the socket's chip (the node draws them over the chip).
static func clamps() -> KitBuf:
	var g := KitBuf.new(44, 12)
	var gy := KitArt.ramp("grey")
	for x: int in [1, 35]:
		g.rect(x, 1, 8, 10, KitArt.ink()).rect(x + 1, 2, 6, 8, gy[3]).rect(x + 1, 2, 6, 1, gy[4])
	return g
