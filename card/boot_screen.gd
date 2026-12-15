class_name BootScreen
extends Node2D
## M142 (owner 2026-12-15: "change godot loading screen to a personnal one"; then "remove borders, and
## make mascot move a bit"): the game's first scene. Godot's boot splash (boot/splash.png, this art
## at frame 0, written by tools/make_splash.gd) is a still image shown while the engine starts; this
## scene then draws the same picture in the same place, so the hand-over shows nothing, and while the
## card run loads on a thread SYSOP bobs and the boot bar fills with the load's real progress. Loaded,
## it hands over to the card run (CardGame reads its own command line, as before).
## Reads no save (the card run decides the inert save), draws no RNG; the bob is a 1 px step, not a
## flash (nothing for reduce_flashing, which lives in the save it does not read).

const GAME := "res://card/card_game.tscn"
const SW := 320
const SH := 180
const STUDIO := "AN ALONE LAB GAME"
const LOADING := "BOOTING THE PATCH..."
const CELLS := 12               ## the boot bar's cells
const BOB_S := 0.4              ## s a bob step lasts (down, then up)

var _t := 0.0
var _progress := 0.0
var _started := false


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	RenderingServer.set_default_clear_color(KitArt.ink())
	var err := ResourceLoader.load_threaded_request(GAME, "", true)
	_started = err == OK
	if not _started:
		push_warning("boot: threaded load refused (%s), loading inline" % error_string(err))


func _process(delta: float) -> void:
	_t += delta
	var done := false
	if _started:
		var p: Array = []
		var st := ResourceLoader.load_threaded_get_status(GAME, p)
		if not p.is_empty():
			_progress = maxf(_progress, float(p[0]))
		done = st == ResourceLoader.THREAD_LOAD_LOADED or st == ResourceLoader.THREAD_LOAD_FAILED \
				or st == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE
	else:
		done = true
	queue_redraw()
	if done:
		set_process(false)
		_progress = 1.0
		_hand_over.call_deferred()


func _hand_over() -> void:
	var scene: PackedScene = ResourceLoader.load_threaded_get(GAME) if _started else null
	if scene == null:
		scene = load(GAME)
	print("[boot] the run loaded in %d ms (engine start to hand-over)" % Time.get_ticks_msec())
	get_tree().change_scene_to_packed(scene)


func _draw() -> void:
	var cells := clampi(int(_progress * CELLS), 0, CELLS)
	var bob := int(_t / BOB_S) % 2
	var tex := KitArt.tex_of("boot|%d|%d" % [cells, bob], func() -> KitBuf: return art(cells, bob))
	var r := placed(get_viewport_rect().size)
	draw_texture_rect(tex, r, false)


## Where the SW x SH picture sits on a `view` px screen: as Godot's splash puts it (stretch Keep:
## the biggest fit, centred).
static func placed(view: Vector2) -> Rect2:
	var s := minf(view.x / SW, view.y / SH)
	var size := Vector2(SW, SH) * s
	return Rect2(((view - size) / 2.0).round(), size.round())


## The picture, 1 art px a pixel: the title's PATCH NOTES, SYSOP beside the boot line (its head
## `bob` px lower), the boot bar with `cells` of CELLS lit, the studio's line. The game's ink round it.
static func art(cells: int, bob: int) -> KitBuf:
	var b := KitBuf.new(SW, SH)
	b.rect(0, 0, SW, SH, KitArt.ink())
	var logo := KitDesk.logo()
	b.blit(logo, (SW - logo.w) / 2, 58 - logo.h / 2)
	var sysop := KitSysop.body("happy", "", 0, 0, true, bob)
	var tw := KitArt.text_width(LOADING)
	var x0 := (SW - (sysop.w + 6 + tw)) / 2
	var sy := 112
	b.blit(sysop, x0, sy)
	var tx := x0 + sysop.w + 6
	var ty := sy + sysop.h / 2 - 5
	KitArt.text(b, LOADING, tx, ty, KitArt.c("mint", 3), false, null, KitArt.ink())
	var cw := (tw - (CELLS - 1)) / CELLS
	for i in CELLS:
		b.rect(tx + i * (cw + 1), ty + 12, cw, 3, KitArt.c("mint", 3) if i < cells else KitArt.c("ink", 2))
	KitArt.text(b, STUDIO, (SW - KitArt.text_width(STUDIO)) / 2, SH - 18, KitArt.c("bone", 2))
	return b
