class_name KitTerm
extends RefCounted
## M71c (PLAN 0.16.6): the diagnostic terminal's art. M74b (owner 2026-12-03, the v14 mockup's
## armory, scenes 5a-5d): the terminal is a room the player walks in. A wall of machines along
## the top (the computer with the two weapon offers and the heart, each with its price; the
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

const WALL_H := 132        ## the wall of machines; the floor starts under it
const REF_W := 432         ## the mockup's view width
const MACHINE := Vector2i(154, 108)
const LANE := 40           ## M74d: the walkway between the wall and the machine's top (M74e: 40, the hatch's chip lands in it)
const MACHINE_PAD := Vector2i(10, 9)   ## the machine buffer's margin (its chute on the left, its mark on top)
const STATION := Vector2i(92, 92)
const WALLET := Rect2i(8, 95, 104, 26)
const HEARTS_AT := Vector2i(120, 103)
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


static func heal_rect() -> Rect2i:
	var c := crt_rect()
	return Rect2i(c.position.x + 124, c.position.y + 1, 56, 72)


## The module socket on the wall (its box; the hatch hangs under it).
static func station_at(w: int) -> Vector2i:
	return Vector2i(314 + _dw(w), 2)   # M74e: in the old plate's place (the door is left of it)


static func module_rect(w: int) -> Rect2i:
	return Rect2i(station_at(w), Vector2i(STATION.x, STATION.y + 34))


static func hatch_rect(w: int) -> Rect2i:
	return Rect2i(station_at(w) + Vector2i(28, 96), Vector2i(36, 30))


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


## The upgrade machine's body (its top-left; MACHINE big). M74d: it stands LANE under the wall,
## so the player walks between the two to the DEPLOY plate (the plate is above the machine).
static func machine_at(w: int) -> Vector2i:
	return Vector2i(w - 156, WALL_H + LANE)


static func machine_rect(w: int) -> Rect2i:
	return Rect2i(machine_at(w), MACHINE)


## The socket (44 x 44), the CONFIRM button, the RANDOM dice block.
static func socket_rect(w: int) -> Rect2i:
	return Rect2i(machine_at(w) + Vector2i(5, 55), Vector2i(44, 44))


static func confirm_rect(w: int) -> Rect2i:
	return Rect2i(machine_at(w) + Vector2i(53, 80), Vector2i(60, 19))


static func dice_rect(w: int) -> Rect2i:
	return Rect2i(machine_at(w) + Vector2i(116, 55), Vector2i(36, 44))


## Where an upgraded chip lands (the ground point beside the chute) and the chute's mouth.
static func pop_at(w: int) -> Vector2i:
	return machine_at(w) + Vector2i(-28, 92)


static func chute_at(w: int) -> Vector2i:
	return machine_at(w) + Vector2i(-6, 88)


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
	KitProps.zone(g, 80, WALL_H + 58, 128, 64, 2)
	KitProps.trace(g, [[48, WALL_H + 18], [48, WALL_H + 88], [78, WALL_H + 88]])
	var m := machine_at(w)
	KitProps.trace(g, [[210, WALL_H + 90], [238, WALL_H + 90], [254, WALL_H + 74], [m.x - 4, WALL_H + 74]])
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
	KitProps.conduit(g, w - 10, 14, 120)
	return g


# --- the wall of machines --------------------------------------------------------------------------

## The wall's machines as the armory stands now (one buffer, w x WALL_H). `st` (plain values):
## bits, deny (the count flashes red), minus (bits being spent, shown beside the count), hearts,
## max, weapons [{gun, price, can, sold, rank, pips, mag}], heal {price, can, full}, module
## {id, tag, title, price, can, sold} ({}: none), near (the item the player stands at: "weapon0",
## "weapon1", "heal", "module" or ""). M74e: the door is not on it (exit_door: it moves).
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
	var weapons: Array = st.get("weapons", [])
	for i in weapons.size():
		var wp: Dictionary = weapons[i]
		var r := weapon_rect(i)
		var sold := bool(wp.get("sold", false))
		var mag := int(wp.get("mag", 6))
		var card := KitTower.weapon_card(String(wp.get("gun", "")), not sold, 0, int(wp.get("rank", 1)), mag, mag, false, int(wp.get("pips", 5)), false, false, int(wp.get("open", 99)),
				false, CardGuns.tier(String(wp.get("gun", ""))))   # M77: the plate shows the rarity
		g.blit(card, r.position.x + 3 - KitTower.CARD_PAD.x, r.position.y + 1 - KitTower.CARD_PAD.y)
		if sold:
			label_pill(g, r.position.x + 3, r.position.y + 57, 44, "SOLD")
		else:
			pill(g, r.position.x + 3, r.position.y + 57, 44, int(wp.get("price", 0)), bool(wp.get("can", false)))
	g.rect(sx + 59, sy + 6, 1, 62, m[1]).rect(sx + 117, sy + 6, 1, 62, m[1])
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
	for i in weapons.size():
		if near == "weapon%d" % i:
			brackets(g, weapon_rect(i).grow(1), Color.WHITE)
	if near == "heal":
		brackets(g, heal_rect().grow(1), Color.WHITE)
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
	var have := int(st.get("hearts", 0))
	for i in int(st.get("max", 0)):
		if i < have:
			g.blit(KitArt.sprite("heart"), HEARTS_AT.x + i * 12, HEARTS_AT.y + 2)
		else:
			g.blit(KitProps.heart_empty(), HEARTS_AT.x + i * 12 - 2, HEARTS_AT.y)
	# The module socket and its hatch (the chip on sale floats over the well: the node draws it).
	var sa := station_at(w)
	var x := sa.x
	var y := sa.y
	g.rect(x, y, 92, 92, k).rect(x + 1, y + 1, 90, 90, gy[1]).rect(x + 1, y + 1, 90, 1, gy[3]).rect(x + 1, y + 1, 1, 90, gy[3]).rect(x + 1, y + 89, 90, 2, gy[0])
	for q: Array in [[4, 4], [86, 4], [4, 86], [86, 86]]:
		g.rect(x + int(q[0]), y + int(q[1]), 2, 2, k).put(x + int(q[0]), y + int(q[1]), gy[4])
	g.rect(x + 10, y + 7, 72, 9, k).rect(x + 11, y + 8, 70, 7, KitArt.c("ink", 1))
	for i in 10:
		g.rect(x + 12 + i * 7, y + 9, 6, 5, KitArt.c("ink", 2))
	well(g, x + 24, y + 22, false, 0)
	var mod: Dictionary = st.get("module", {})
	var has_mod := not mod.is_empty() and not bool(mod.get("sold", false))
	for i in 3:
		_led(g, x + 10, y + 30 + i * 10, m, has_mod and i == 0)
		_led(g, x + 80, y + 30 + i * 10, m, false)
	if has_mod:
		var tr := KitCard.tag_ramp(String(mod.get("tag", "")))
		var title := String(mod.get("title", "")).to_upper()
		g.rect(x + 6, y + 68, 80, 11, k).rect(x + 7, y + 69, 78, 9, tr[1]).rect(x + 7, y + 69, 78, 1, tr[3])
		KitArt.text(g, title, x + 46 - KitArt.text_width(title) / 2, y + 69, Color.WHITE, false, null, k)
		pill(g, x + 24, y + 80, 44, int(mod.get("price", 0)), bool(mod.get("can", false)))
	else:
		g.rect(x + 20, y + 70, 52, 8, k)
		for i in 8:
			g.rect(x + 22 + i * 6, y + 72, 4, 4, KitArt.c("ink", 2))
	var hx := hatch_rect(w).position.x
	var hy := hatch_rect(w).position.y
	g.rect(hx, hy, 36, 30, k).rect(hx + 1, hy + 1, 34, 28, gy[2]).rect(hx + 1, hy + 1, 34, 1, gy[4]).rect(hx + 4, hy + 5, 28, 21, k).rect(hx + 5, hy + 6, 26, 19, KitArt.c("ink", 1))
	for i in 3:
		KitProps.chevron(g, hx + 17, hy + 10 + i * 6, 2, KitArt.c("gold", 1), 1)
	if near == "module" and has_mod:
		brackets(g, Rect2i(x - 1, y - 1, 94, 94), Color.WHITE)
	return g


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
	# The passage: dark, the floor running in at its foot.
	g.rect(x, y, w, h, k)
	var fh := 16
	g.rect(x + DOOR_POST, y + h - fh, w - DOOR_POST * 2, fh, f[0]).rect(x + DOOR_POST, y + h - 9, w - DOOR_POST * 2, 9, f[1])
	g.rect(x + DOOR_POST, y + h - 4, w - DOOR_POST * 2, 4, f[2]).rect(x + DOOR_POST, y + h - 4, w - DOOR_POST * 2, 1, f[3])
	# Mint chevrons pointing in (up), one lit at a time; red while a chip is still on the floor.
	var ch := r if ask == 1 else m
	for i in 3:
		var lit := step >= 0 and (2 - i) == step
		var col: Color = Color.WHITE if lit and ask != 1 else (ch[3] if lit or step < 0 else ch[1])
		KitProps.chevron(g, x + w / 2, y + 14 + i * 11, 0, col, 2)
	# The posts and the lintel, gold like the rooms' doors, a light on each post.
	for sx: int in [x, x + w - DOOR_POST]:
		g.rect(sx, y, DOOR_POST, h, gd[1]).rect(sx, y, 1, h, gd[3]).rect(sx + DOOR_POST - 1, y, 1, h, gd[0])
		g.rect(sx, y + h - 5, DOOR_POST, 5, gd[2]).rect(sx, y + h - 5, DOOR_POST, 1, gd[4]).rect(sx, y + h - 1, DOOR_POST, 1, gd[0])
		var led: Color = r[3] if ask == 1 else m[3]
		g.rect(sx + 1, y + 22, 3, 3, k).rect(sx + 2, y + 23, 1, 1, led)
	g.rect(x, y, w, 6, gd[2]).rect(x, y, w, 1, gd[4]).rect(x, y + 5, w, 1, gd[0])
	for q: int in [x + 3, x + w - 5]:
		g.rect(q, y + 2, 2, 2, gd[3]).put(q, y + 2, gd[4])
	if ask >= 0:
		brackets(g, Rect2i(x - 3, y - 2, w + 6, h + 2), r[3])
	elif bool(o.get("near", false)):
		brackets(g, Rect2i(x - 3, y - 2, w + 6, h + 2), Color.WHITE)
	return g


## A chip socket (44 x 44). `lit`: a drop target (mint, dashed, two arrows; `k` the blink).
static func well(g: KitBuf, wx: int, wy: int, lit: bool, k: int) -> void:
	var gd := KitArt.ramp("gold")
	var m := KitArt.ramp("mint")
	g.rect(wx, wy, 44, 44, KitArt.ink()).rect(wx + 2, wy + 2, 40, 40, m[0] if lit else KitArt.c("ink", 1))
	g.rect(wx + 2, wy + 2, 40, 2, KitArt.c("ink", 0)).rect(wx + 2, wy + 2, 2, 40, KitArt.c("ink", 0))
	for i in 5:
		g.rect(wx + 5 + i * 8, wy + 1, 3, 3, gd[2]).rect(wx + 5 + i * 8, wy + 40, 3, 3, gd[2]).rect(wx + 5 + i * 8, wy + 40, 3, 1, gd[4])
	g.rect(wx + 9, wy + 34, 26, 5, KitArt.ink())
	for i in 5:
		g.rect(wx + 11 + i * 5, wy + 35, 3, 3, Color.WHITE if lit and (k + i) % 5 == 0 else gd[3]).put(wx + 11 + i * 5, wy + 35, gd[4])
	if lit:
		for i in range(0, 24, 4):
			g.rect(wx + 10 + i, wy + 5, 2, 1, m[3]).rect(wx + 10 + i, wy + 32, 2, 1, m[3])
		for i in range(0, 28, 4):
			g.rect(wx + 9, wy + 5 + i, 1, 2, m[3]).rect(wx + 34, wy + 5 + i, 1, 2, m[3])
		var dy := 0 if k % 4 < 2 else 2
		KitProps.chevron(g, wx + 22, wy + 14 + dy, 2, m[4], 2)
		KitProps.chevron(g, wx + 22, wy + 22 + dy, 2, m[2], 2)


## THE UPGRADE MACHINE, in a buffer MACHINE + MACHINE_PAD * (1, 1) on the top-left (its chute
## sticks out left, its mark out of its top). `o` (plain values): mode "idle" | "target" (a chip
## is being dragged) | "loaded" (a chip waits: CONFIRM is lit) | "flash" (it upgrades) | "done"
## (it just popped out); title (the chip's module), from (its state) and from_name / to_name (the
## state's names), progress (0..1, the flash),
## can_pick (the bits for CONFIRM), can_random (a random upgrade can be bought now), k (8 fps).
## No widget preview: the screen shows the chip's name and its state going up.
static func machine(o: Dictionary) -> KitBuf:
	var g := KitBuf.new(MACHINE.x + MACHINE_PAD.x, MACHINE.y + MACHINE_PAD.y + 4)
	var mx := MACHINE_PAD.x
	var my := MACHINE_PAD.y
	var k := KitArt.ink()
	var gy := KitArt.ramp("grey")
	var gd := KitArt.ramp("gold")
	var m := KitArt.ramp("mint")
	var lime := KitArt.ramp("lime")
	var mode := String(o.get("mode", "idle"))
	var tick := int(o.get("k", 0))
	var loaded := mode == "loaded"
	var busy := mode == "flash"
	var done := mode == "done"
	g.tint(mx + 4, my + 108, 150, 4, KitArt.SHADE)
	g.rect(mx + 1, my, 152, 108, k).rect(mx, my + 1, 154, 106, k)
	g.rect(mx + 1, my + 1, 152, 106, gy[1]).rect(mx + 1, my + 1, 152, 1, gy[3]).rect(mx + 1, my + 1, 1, 106, gy[3]).rect(mx + 152, my + 1, 1, 106, gy[0])
	g.rect(mx + 1, my + 100, 152, 1, k).rect(mx + 1, my + 101, 152, 6, gy[0])
	for i in 19:
		g.rect(mx + 4 + i * 8, my + 103, 4, 2, gd[2])
	# The upgrade mark on top: three chevrons pointing up.
	g.rect(mx + 58, my - 8, 38, 9, k).rect(mx + 59, my - 7, 36, 8, gy[2]).rect(mx + 59, my - 7, 36, 1, gy[4]).rect(mx + 62, my - 5, 30, 5, k)
	for i in 3:
		KitProps.chevron(g, mx + 68 + i * 9, my - 3, 0, Color.WHITE if mode != "idle" and (tick + i) % 3 == 0 else gd[3], 1)
	# The output chute on its left side.
	g.rect(mx - 9, my + 76, 10, 24, k).rect(mx - 8, my + 77, 9, 22, gy[2]).rect(mx - 8, my + 77, 9, 1, gy[4]).rect(mx - 6, my + 81, 6, 15, k)
	for i in 2:
		KitProps.chevron(g, mx - 3, my + 85 + i * 6, 3, gd[4] if done and (tick + i) % 2 else gd[1], 1)
	# The screen.
	var sx := mx + 3
	var sy := my + 4
	g.rect(sx, sy, 148, 50, k).rect(sx + 1, sy + 1, 146, 48, SCREEN).rect(sx + 1, sy + 1, 146, 1, m[0])
	var title := String(o.get("title", "")).to_upper()
	var from := int(o.get("from", 0))
	if loaded or busy or done:
		KitArt.text(g, title, sx + 74 - KitArt.text_width(title) / 2, sy + 6, Color.WHITE)
		var a := String(o.get("from_name", ""))
		var b := String(o.get("to_name", ""))
		var line_w := KitArt.text_width(a) + 16 + KitArt.text_width(b)
		var lx := sx + 74 - line_w / 2
		KitArt.text(g, a, lx, sy + 19, m[2] if not done else gy[3])
		chev2(g, lx + KitArt.text_width(a) + 3, sy + 21, gd[4] if tick % 4 < 2 else gd[2])
		KitArt.text(g, b, lx + KitArt.text_width(a) + 16, sy + 19, gd[4] if done else m[4])
		if busy or done:
			# The flash's ten-cell progress strip.
			var n := roundi(clampf(float(o.get("progress", 0.0)), 0.0, 1.0) * 10.0)
			g.rect(sx + 38, sy + 34, 72, 9, k).rect(sx + 39, sy + 35, 70, 7, KitArt.c("ink", 1))
			for i in 10:
				var on := i < n
				g.rect(sx + 40 + i * 7, sy + 36, 6, 5, m[2] if on else KitArt.c("ink", 2))
				if on:
					g.rect(sx + 40 + i * 7, sy + 36, 6, 1, Color.WHITE if i == n - 1 and not done else m[4])
			if done:
				g.grid(CHECK, {"X": m[3]}, sx + 16, sy + 22).grid(CHECK, {"X": m[3]}, sx + 124, sy + 22)
	else:
		# Idle: "drag a chip here", in pictures: a dashed chip, three arrows, the socket.
		var col: Color = m[3] if mode == "target" else m[1]
		var hx := sx + 36
		for i in range(0, 24, 4):
			g.rect(hx + i, sy + 11, 2, 1, col).rect(hx + i, sy + 38, 2, 1, col)
		for i in range(0, 28, 4):
			g.rect(hx, sy + 11 + i, 1, 2, col).rect(hx + 23, sy + 11 + i, 1, 2, col)
		g.rect(hx + 6, sy + 17, 12, 10, col).rect(hx + 7, sy + 18, 10, 8, SCREEN)
		for i in 4:
			g.rect(hx + 4 + i * 5, sy + 32, 2, 3, col)
		for i in 3:
			KitProps.chevron(g, sx + 68 + i * 7, sy + 25, 1, m[4] if (tick >> 1) % 3 == i else col, 1)
		g.rect(sx + 90, sy + 13, 24, 24, col).rect(sx + 92, sy + 15, 20, 20, SCREEN)
		for i in 4:
			g.rect(sx + 94 + i * 5, sy + 13, 2, 2, SCREEN).rect(sx + 94 + i * 5, sy + 35, 2, 2, SCREEN)
		KitProps.chevron(g, sx + 102, sy + 24, 2, col, 1)
	for y in range(sy + 1 + tick % 2, sy + 49, 2):
		g.tint(sx + 1, y, 146, 1, KitArt.alpha(m[3], 0.05))
	# The socket (the chip in it is the node's: it moves).
	var wx := mx + 5
	var wy := my + 55
	well(g, wx, wy, mode == "target", tick)
	if mode == "target":
		brackets(g, Rect2i(wx - 2, wy - 2, 48, 48), Color.WHITE if tick % 4 < 2 else m[3])
	# The state pips before -> after, the price, CONFIRM.
	var px := mx + 53
	g.rect(px, wy, 60, 9, k).rect(px + 1, wy + 1, 58, 7, KitArt.c("ink", 1))
	if loaded or busy or done:
		g.blit(KitCard.state_pips(from + (1 if done else 0), done and tick % 2 == 0), px + 4, wy + 3)
		if not done:
			chev2(g, px + 23, wy + 2, gd[4] if tick % 4 < 2 else gd[2])
			g.blit(KitCard.state_pips(from + 1), px + 40, wy + 3)
	else:
		for i in 3:
			g.rect(px + 6 + i * 4, wy + 3, 3, 3, KitArt.c("ink", 2)).rect(px + 39 + i * 4, wy + 3, 3, 3, KitArt.c("ink", 2))
	pill(g, px, wy + 11, 60, int(o.get("pick_price", 250)), not loaded or bool(o.get("can_pick", false)), loaded)
	var by := wy + 25
	var hot := loaded and tick % 4 < 2
	g.rect(px + 1, by, 58, 19, k).rect(px, by + 1, 60, 17, k)
	g.rect(px + 1, by + 1, 58, 17, (lime[3] if hot else lime[2]) if loaded else gy[2])
	g.rect(px + 1, by + 1, 58, 1, lime[4] if loaded else gy[3]).rect(px + 1, by + 16, 58, 2, lime[1] if loaded else gy[1])
	g.grid(CHECK, {"X": k if loaded else gy[1]}, px + 4, by + 6)
	KitArt.text(g, "CONFIRM", px + 14, by + 5, k if loaded else gy[1])
	if bool(o.get("near_pick", false)):
		brackets(g, Rect2i(px - 2, wy - 2, 64, 48), Color.WHITE)
	# RANDOM: the dice, 100 bits.
	var rx := mx + 116
	var ry := wy
	g.rect(rx + 1, ry, 34, 44, k).rect(rx, ry + 1, 36, 42, k)
	g.rect(rx + 1, ry + 1, 34, 42, gd[2]).rect(rx + 1, ry + 1, 34, 1, gd[4]).rect(rx + 1, ry + 1, 1, 42, gd[3]).rect(rx + 1, ry + 41, 34, 2, gd[1])
	g.rect(rx + 3, ry + 3, 30, 24, k).rect(rx + 4, ry + 4, 28, 22, KitArt.c("ink", 1))
	dice(g, rx + 12, ry + 9 + (0 if loaded or busy or done else (tick >> 2) % 2))
	var n2 := 0
	for q: Array in [[6, 8], [27, 10], [7, 20], [28, 21]]:
		g.rect(rx + int(q[0]), ry + int(q[1]), 1, 2, gd[4] if (tick + n2) % 4 < 2 else gy[2])
		n2 += 1
	pill(g, rx + 2, ry + 29, 32, int(o.get("random_price", 100)), bool(o.get("can_random", false)))
	if bool(o.get("near_random", false)):
		brackets(g, Rect2i(rx - 2, ry - 2, 40, 48), Color.WHITE)
	for q: Array in [[2, 2], [150, 2]]:
		g.rect(mx + int(q[0]), my + int(q[1]), 2, 2, k).put(mx + int(q[0]), my + int(q[1]), gy[4])
	return g


## Two clamps either side of the socket's chip (the node draws them over the chip).
static func clamps() -> KitBuf:
	var g := KitBuf.new(44, 12)
	var gy := KitArt.ramp("grey")
	for x: int in [1, 35]:
		g.rect(x, 1, 8, 10, KitArt.ink()).rect(x + 1, 2, 6, 8, gy[3]).rect(x + 1, 2, 6, 1, gy[4])
	return g
