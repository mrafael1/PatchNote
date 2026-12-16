class_name StatusBar
extends Node2D
## M92 (a mockup), M92.2 (owner 2026-12-07: built into the game; ViewHud makes it and writes its
## counts): hearts, bits and keys on one board (KitReadout), in
## the look of the module rack and the minimap, the icons about a fifth bigger than the HUD's.
## Art px, its origin the bar's top-left. The caller writes the counts; the bar sees them change:
## - a heart lost: it flashes white and shakes, then lies as an empty socket;
## - bits gained: the bit hops and flashes, the count goes white for a moment, the window's rim lights;
## - a key gained: it hops and flashes with a glint.
## Real time, no RNG. reduce_flashing: the counts just change.

signal heart_lost             ## M94: the USB plug sparks
signal picked                 ## M94: bits or a key came in: the lead's surge

const LOSS_MS := 420
const LOSS_FLASH_MS := 90
const PULSE_MS := 260

var hearts_max := 3
var hearts := 3
var bits := 0
var key := false             ## the key card (when keys_needed is 0)
var keys := 0
var keys_needed := 0
var want := false            ## a locked door was tried without the key: the keys window's rim goes gold
var backup := false          ## M145: BACKUP SAVE waits: a small floppy right of the hearts
var _seen := {}
var _lost_at := -100000
var _lost_from := 0
var _lost_n := 0
var _bits_at := -100000
var _key_at := -100000
var _key_i := 0
var _flash_at := -100000


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	process_mode = Node.PROCESS_MODE_ALWAYS


func size() -> Vector2i:
	return KitReadout.status_size(hearts_max, bits, keys_needed)


## The key landed (or left for the door): its pulse, whatever the count did.
func pop_key() -> void:
	_key_at = Time.get_ticks_msec()
	_key_i = maxi(0, keys_held() - 1)


## M93 (mockup): a buff chip docked beside the bar: its rim and rivets flash.
func flash() -> void:
	_flash_at = Time.get_ticks_msec()


func keys_held() -> int:
	return keys if keys_needed > 0 else int(key)


func _process(_delta: float) -> void:
	var now := Time.get_ticks_msec()
	if _seen.is_empty():
		_seen = {"hearts": hearts, "bits": bits, "keys": keys_held()}
	if hearts < int(_seen["hearts"]):
		_lost_from = maxi(0, hearts)
		_lost_n = int(_seen["hearts"]) - _lost_from
		_lost_at = now
		heart_lost.emit()
	if bits > int(_seen["bits"]):
		_bits_at = now
		picked.emit()
	if keys_held() > int(_seen["keys"]):
		_key_at = now
		picked.emit()
		_key_i = keys_held() - 1
	_seen = {"hearts": hearts, "bits": bits, "keys": keys_held()}
	queue_redraw()


## Heart `i`'s loss at `now`: [dx, dy, white], or [] when it is not being lost.
func heart_loss(i: int, now: int) -> Array:
	var age := now - _lost_at
	if i < _lost_from or i >= _lost_from + _lost_n or age < 0 or age >= LOSS_MS or SaveGame.reduce_flashing():
		return []
	var amp := 2 if age < 140 else (1 if age < 300 else 0)
	var step := age / 35
	var dx: int = [1, -1, 1, -1][step % 4] * amp
	var dy: int = [0, 1, -1, 0][step % 4] * (amp / 2)
	return [dx, dy, age < LOSS_FLASH_MS]


## A pickup pulse that began at `at`: [hop px, white], [0, false] when over.
func pulse(at: int, now: int) -> Array:
	var age := now - at
	if age < 0 or age >= PULSE_MS or SaveGame.reduce_flashing():
		return [0, false]
	return [-2 if age < 80 else (1 if age < 160 else 0), age < 110]


func _draw() -> void:
	var now := Time.get_ticks_msec()
	var hm := hearts_max
	var b := bits
	var need := keys_needed
	draw_texture(KitArt.tex_of("status_case|%d|%d|%d" % [hm, str(b).length(), need], func() -> KitBuf:
		return KitReadout.status_case(hm, b, need)), Vector2.ZERO)
	if not SaveGame.reduce_flashing() and now - _flash_at < 150:
		var sz := Vector2(KitReadout.status_size(hm, b, need))
		draw_rect(Rect2(Vector2(0.5, 0.5), sz - Vector2.ONE), KitArt.c("gold", 4), false, 1.0)
		for q: Vector2 in [Vector2(3, 3), Vector2(3, sz.y - 6), Vector2(sz.x - 6, 3), Vector2(sz.x - 6, sz.y - 6)]:
			draw_rect(Rect2(q, Vector2(2, 2)), Color.WHITE)
	var lay := KitReadout.status_layout(hm, b, need)
	var full := KitArt.tex_of("status_heart|1", func() -> KitBuf: return KitReadout.heart(true))
	var white := KitArt.tex_of("status_heart|w", func() -> KitBuf: return KitReadout.heart(true, true))
	var empty := KitArt.tex_of("status_heart|0", func() -> KitBuf: return KitReadout.heart(false))
	var h0 := Vector2(lay["hearts"] as Vector2i)
	for i in hm:
		var at := h0 + Vector2(i * KitReadout.HEART_STEP, 0)
		var loss := heart_loss(i, now)
		if not loss.is_empty():
			draw_texture(white if bool(loss[2]) else empty, at + Vector2(int(loss[0]), int(loss[1])))
		else:
			draw_texture(full if i < hearts else empty, at)
	if backup:
		# Polish (owner 2026-12-16): on the first heart's centre (the gap after the last heart before),
		# 1 px over the middle: a heart's bulk sits high.
		_pip(h0 + ((full.get_size() - Vector2(6, 6)) / 2.0).floor() - Vector2(0, 1))
	# Bits: the bit, then the count.
	var br := lay["bits"] as Rect2i
	var bp := pulse(_bits_at, now)
	var lit := bool(bp[1])
	draw_texture(KitArt.tex_of("status_bit|%d" % int(lit), func() -> KitBuf: return KitReadout.bit(lit)),
			Vector2(br.position) + Vector2(3, 3 + int(bp[0])))
	var digits := maxi(3, str(b).length())
	draw_texture(KitArt.tex_of("status_count|%d|%d" % [b, int(lit)], func() -> KitBuf: return KitReadout.count(b, digits, lit)),
			Vector2(br.position) + Vector2(13, 3))
	if lit:
		draw_rect(Rect2(Vector2(br.position), Vector2(br.size)), KitArt.c("mint", 4), false, 1.0)
	# Keys: one per key wanted and "have/need", or the one key card.
	var kr := lay["keys"] as Rect2i
	var kp := pulse(_key_at, now)
	var held := keys_held()
	for i in maxi(1, need):
		var on := i < held
		var hot := on and i == _key_i and bool(kp[1])
		var hop := int(kp[0]) if on and i == _key_i else 0
		draw_texture(KitArt.tex_of("status_key|%d|%d" % [int(on), int(hot)], func() -> KitBuf: return KitReadout.key(on, hot)),
				Vector2(kr.position) + Vector2(3 + i * 13, 4 + hop))
		if hot:
			draw_texture(KitArt.tex("fx_glint", mini(2, (now - _key_at) / 40)), Vector2(kr.position) + Vector2(10 + i * 13, 0))
	if need > 0:
		var label := "%d/%d" % [mini(held, need), need]
		var done := held >= need
		draw_texture(KitArt.tex_of("status_keys|%s|%d" % [label, int(done)], func() -> KitBuf:
			return KitArt.text_buf(label, KitArt.c("gold", 4) if done else KitArt.c("bone", 4))),
				Vector2(kr.position) + Vector2(4 + need * 13, 3))
	if bool(kp[1]) or want:
		draw_rect(Rect2(Vector2(kr.position), Vector2(kr.size)), KitArt.c("gold", 4), false, 1.0)


## M145 (mockup v50): BACKUP SAVE's pip, a 6 x 6 floppy (Polish 2026-12-16: on the first heart).
const PIP: Array[String] = ["kkkkkk", "kgsskk", "kggggk", "kwwwwk", "kwkkwk", "kkkkkk"]


func _pip(at: Vector2) -> void:
	var cols := {"k": KitArt.ink(), "g": KitArt.c("gold", 2), "s": KitArt.c("ink", 4), "w": KitArt.c("bone", 3)}
	for r in PIP.size():
		for c in PIP[r].length():
			draw_rect(Rect2(at + Vector2(c, r), Vector2.ONE), cols[PIP[r][c]])
