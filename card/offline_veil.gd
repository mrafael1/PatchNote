class_name OfflineVeil
extends Node2D
## M79a (v15 stages_design.md 4.3, the shared "bay offline N s, restore" look): over the tower (its
## own art px), an offline module's widget fills with magenta static, its frame turns red and a
## red countdown bar runs under its bay; when it comes back a mint frame pops once ("reconnect").
## Under reduce_flashing the static is a steady magenta tint and nothing pops. Presentation only:
## it reads GameCard.offline; it never writes the card. Kept apart from tower.gd on purpose.

const POP_MS := 260

var card: GameCard
var tower: Tower   ## M83: a meshed widget is drawn off its mount: the veil follows it
var _was := {}                       ## bay -> true while it was offline last frame
var _pops := {}                      ## bay -> msec it came back


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	z_index = 4


func _process(_delta: float) -> void:
	if card == null:
		return
	var now := Time.get_ticks_msec()
	var changed := false
	for i in card.size():
		var off := card.is_offline(i)
		if _was.has(i) and not off:
			changed = true
			if not SaveGame.reduce_flashing():
				_pops[i] = now
		if off:
			_was[i] = true
		else:
			_was.erase(i)
	for i: int in _pops.keys():
		if now - int(_pops[i]) > POP_MS:
			_pops.erase(i)
			changed = true
	if changed or not _was.is_empty() or not _pops.is_empty() or card.jam_target >= 0 or _jam_shown or scan_u >= 0.0 or copy_bay >= 0 or build_bay >= 0 or _root_shown:
		queue_redraw()
	_jam_shown = card.jam_target >= 0
	_root_shown = scan_u >= 0.0 or copy_bay >= 0 or build_bay >= 0


var _jam_shown := false
var _root_shown := false
## M81c (ROOT's phase 2): SCAN's red scanline down the tower (0..1; -1: none) and the bay whose
## module ROOT is copying this moment (red static over it; the module keeps working).
var scan_u := -1.0
var copy_bay := -1
## M112b (THE COMPILER's entrance): the bay whose module's line the build log prints now (a cyan
## frame round its widget, steady; -1: none).
var build_bay := -1


## M81c: the mint frame of a bay that came back (a broken copy's spark lands here).
func pop(bay: int) -> void:
	_pops[bay] = Time.get_ticks_msec()
	queue_redraw()


## What is drawn now: the offline bays (tests).
func shown() -> Array[int]:
	var out: Array[int] = []
	for i: int in _was.keys():
		out.append(i)
	out.sort()
	return out


func _draw() -> void:
	if card == null:
		return
	var calm := SaveGame.reduce_flashing()
	var k := 0 if calm else int(Time.get_ticks_msec() / 90.0)
	for i in mini(card.size(), KitTower.UNITS):
		var mount := tower.widget_rect(i) if tower != null else Rect2(KitTower.mount_rect(i))
		var bay := Rect2(KitTower.bay_rect(i))
		if card.is_offline(i):
			var left := card.offline_left(i)
			var full := maxf(Tuning.card_offline_s, 0.001)
			var tex := KitArt.tex_of("offline|%d|%d|%d" % [int(mount.size.x), int(mount.size.y), k % 4 if not calm else -1],
					func() -> KitBuf: return KitHeap.static_veil(int(mount.size.x), int(mount.size.y), k % 4 if not calm else -1))
			draw_texture(tex, mount.position)
			var w := int(bay.size.x) - 2
			var fill := clampi(ceili(w * left / full), 0, w)
			var at := bay.position + Vector2(1, bay.size.y + 1)
			draw_rect(Rect2(at - Vector2.ONE, Vector2(w + 2, 4)), KitArt.ink())
			draw_rect(Rect2(at, Vector2(fill, 2)), KitArt.c("red", 3))
			draw_rect(Rect2(at, Vector2(fill, 1)), KitArt.c("red", 4))
		elif _pops.has(i):
			draw_rect(mount.grow(1.0), KitArt.c("mint", 4), false, 1.0)
		if card.jam_target == i and not card.is_offline(i) and (calm or k % 4 < 2):
			# M81a: a jammer's beam reaches for this bay: it flashes red, a small antenna in its
			# corner (steady under reduce_flashing).
			draw_rect(mount.grow(1.0), KitArt.c("red", 3), false, 1.0)
			var ant := KitArt.tex_of("jam_antenna", func() -> KitBuf: return KitKernel.antenna())
			draw_texture(ant, mount.position + Vector2(mount.size.x - 10, 1))
		if build_bay == i:
			draw_rect(mount.grow(1.0), KitArt.c("cyan", 3), false, 1.0)
			draw_rect(mount.grow(2.0), KitArt.c("cyan", 1), false, 1.0)
		if copy_bay == i and not card.is_offline(i):
			# M81c: ROOT uses its copy of this module: red static over the widget for that moment.
			var ct := KitArt.tex_of("copy_static|%d|%d|%d" % [int(mount.size.x), int(mount.size.y), k % 4 if not calm else -1],
					func() -> KitBuf: return KitHeap.static_veil(int(mount.size.x), int(mount.size.y), k % 4 if not calm else -1))
			draw_texture(ct, mount.position, KitArt.alpha(Color.WHITE, 0.6))
			draw_rect(mount.grow(1.0), KitArt.c("red", 3), false, 1.0)
	if scan_u >= 0.0:
		# M81c: SCAN, a red line running down the tower.
		var top := Rect2(KitTower.mount_rect(0)).position.y - 6.0
		var bottom := Rect2(KitTower.mount_rect(mini(card.size(), KitTower.UNITS) - 1)).end.y + 6.0
		var y := lerpf(top, bottom, clampf(scan_u, 0.0, 1.0))
		var x0 := Rect2(KitTower.mount_rect(0)).position.x - 4.0
		var x1 := Rect2(KitTower.bay_rect(0)).end.x + 4.0
		draw_rect(Rect2(x0, y, x1 - x0, 1.0), KitArt.c("red", 4))
		draw_rect(Rect2(x0, y + 1.0, x1 - x0, 1.0), KitArt.alpha(KitArt.c("red", 2), 0.6))
