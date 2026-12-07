class_name LuckyPop
extends Node2D
## M74f (owner 2026-12-03): the Lucky Charm (was Lucky 7) made a draw better: a small pop where it
## happened (a crate, the cache, the pack over the player; a gold kill's reel shows its two rolls
## itself, ReelPop).
## M90 (owner 2026-12-07: "roll twice, keep best" must read at once; the red "7" said nothing):
## TWO small reels pop side by side showing dice faces, both tumbling for ROLL seconds; they stop
## on a low face (left) and a six (right); the low one is struck out and sinks, the six takes a
## white rim, rises and fades. LIFE seconds in all. Art px of the frame, real time, never blocks;
## under reduce_flashing nothing tumbles (the faces show at once). Presentation only: the game
## makes one (CardGame.lucky_pop).

const LIFE := 0.7
const ROLL := 0.25           ## seconds both dice tumble
const RISE := 8.0            ## art px the kept die climbs after the roll
const FACES := [
	[".....", ".....", "..#..", ".....", "....."],
	["#....", ".....", ".....", ".....", "....#"],
	["#....", ".....", "..#..", ".....", "....#"],
	["#...#", ".....", ".....", ".....", "#...#"],
	["#...#", ".....", "..#..", ".....", "#...#"],
	["#...#", ".....", "#...#", ".....", "#...#"],
]

var time_shift := 0          ## msec (tests)
var _t0 := 0


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	process_mode = Node.PROCESS_MODE_ALWAYS
	z_index = 9
	_t0 = Time.get_ticks_msec()


func since() -> float:
	return (Time.get_ticks_msec() + time_shift - _t0) / 1000.0


## True while the two dice still tumble (never under reduce_flashing).
func rolling() -> bool:
	return since() < ROLL and not SaveGame.reduce_flashing()


## The face (0..5) die `i` (0 the low one, 1 the kept one) shows now.
func face(i: int) -> int:
	if rolling():
		return posmod(int(since() / ROLL * 6.0) * (2 + i) + 3 * i, 6)
	return 5 if i == 1 else 1


func alpha() -> float:
	return clampf((LIFE - since()) / 0.2, 0.0, 1.0)


func _process(_delta: float) -> void:
	if since() >= LIFE:
		queue_free()
		return
	queue_redraw()


## A die (9 x 9): an ink rim (white: the kept one), a bone face (gold: the kept one), its pips.
static func die(f: int, kept: bool, struck: bool) -> KitBuf:
	var g := KitBuf.new(9, 9)
	g.rect(0, 0, 9, 9, Color.WHITE if kept else KitArt.ink())
	g.rect(1, 1, 7, 7, KitArt.c("gold", 4) if kept else KitArt.c("bone", 2 if struck else 4))
	g.grid(FACES[clampi(f, 0, 5)], {"#": KitArt.c("ink", 3) if struck else KitArt.ink()}, 2, 2)
	if struck:
		for i in 7:
			g.put(1 + i, 7 - i, KitArt.c("red", 3))
	return g


func _draw() -> void:
	var done := not rolling()
	var u := clampf((since() - ROLL) / (LIFE - ROLL), 0.0, 1.0) if done else 0.0
	for i in 2:
		var f := face(i)
		var kept := done and i == 1
		var struck := done and i == 0
		var tex := KitArt.tex_of("luckydie|%d|%d|%d" % [f, int(kept), int(struck)], func() -> KitBuf: return LuckyPop.die(f, kept, struck))
		var y := -34.0 + (roundf(4.0 * u) if struck else -roundf(RISE * u) if kept else 0.0)
		var a := alpha() * (0.6 if struck else 1.0)
		draw_texture(tex, Vector2(-10.0 + 11.0 * i, y), Color(1, 1, 1, a))
