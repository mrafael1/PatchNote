class_name OverheatFx
extends Node2D
## M132: what the Overheat module (mod_overheat.gd) shows in the room: the heat bar under the
## player's feet (only while there is heat; it blinks past 75%, steady under reduce_flashing), a
## burning shot's flame (RED HOT), the signs of a full bar ("OVERHEAT" when it costs a heart, "VENT"
## when it vents, "COOLING" else, "COOLED" on COOLANT's drink).
## M132.2: through the cooling delay (the module's cooling()) the player is tinted red (its Kit's
## self_modulate: a slow two-step pulse, ONE steady red under reduce_flashing) and smoke rises off
## it (grey puffs growing as they climb; fewer and slower under reduce_flashing: not a flash), and
## the bar under the feet drains red. Looks only: it reads the module and draws pixels (KitMods6);
## it changes no rule.

var overheat: CardModule
const BAR_Y := 40.0   ## world px under the player's middle (under the ring at its feet)
const PUFFS := 6      ## smoke puffs in the air at once (reduce_flashing: half)
const PUFF_X: Array[float] = [-9.0, 7.0, -2.0, 11.0, -12.0, 3.0]   ## where each leaves the body (world px)
var _tinted: CanvasItem   ## the player's Kit while it is tinted


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	process_mode = Node.PROCESS_MODE_PAUSABLE
	z_index = 4


func _process(_delta: float) -> void:
	_tint()
	queue_redraw()


func _exit_tree() -> void:
	_untint()


func _cooling() -> bool:
	return overheat != null and overheat.game != null and bool(overheat.call(&"cooling"))


## The cooling player is red: its Kit's self_modulate (given back when the delay ends).
func _tint() -> void:
	var kit: CanvasItem = null
	if _cooling() and is_instance_valid(overheat.game.player):
		kit = overheat.game.player.get_node_or_null(^"Kit") as CanvasItem
	if kit == null:
		_untint()
		return
	if _tinted != kit:
		_untint()
		_tinted = kit
	var f := 0 if SaveGame.reduce_flashing() else int(RunState.real_time() * 3.0) % 2
	kit.self_modulate = KitMods6.hot_tint(f)


func _untint() -> void:
	if is_instance_valid(_tinted):
		_tinted.self_modulate = Color.WHITE
	_tinted = null


func _snap(at: Vector2, sz: Vector2) -> Rect2:
	var px := CardGame.WORLD_PX
	return Rect2((at / px).round() * px - (sz / 2.0 / px).round() * px, sz)


func _draw() -> void:
	if overheat == null or overheat.game == null:
		return
	var game := overheat.game
	var px := CardGame.WORLD_PX
	var calm := SaveGame.reduce_flashing()
	var now := RunState.real_time()
	var h := float(overheat.get(&"heat"))
	if h > 0.005 and is_instance_valid(game.player):
		var flash := h > 0.75 and not calm and int(now * 7.0) % 2 == 0
		var draining := _cooling()
		flash = flash and not draining
		var tex := KitArt.tex_of("m132bar|%d|%s|%s" % [roundi(h * 14.0), draining, flash],
				func() -> KitBuf: return KitMods6.heat_bar(h, draining, flash))
		draw_texture_rect(tex, _snap(game.player.global_position + Vector2(0, BAR_Y), tex.get_size() * px), false)
	var f := 0 if calm else int(now * 12.0) % 2
	var fl := KitArt.tex_of("m132flame|%d" % f, func() -> KitBuf: return KitMods6.flame(f))
	var fs := fl.get_size() * px
	for s: Variant in overheat.get(&"shots"):
		if not is_instance_valid(s):
			continue
		var shot := s as Node2D
		var v: Variant = shot.get(&"velocity")
		var dir := (v as Vector2).normalized() if v is Vector2 and (v as Vector2) != Vector2.ZERO else Vector2.RIGHT
		draw_set_transform(shot.global_position - dir * 12.0, dir.angle())
		draw_texture_rect(fl, Rect2(-fs / 2.0, fs), false)
	draw_set_transform(Vector2.ZERO, 0.0)
	if _cooling() and is_instance_valid(game.player):
		_draw_smoke(game.player.global_position, now, calm)


## The smoke off the cooling player: each puff leaves the body, climbs 46 px growing and thinning,
## then starts again (the clock places them: no RNG).
func _draw_smoke(me: Vector2, now: float, calm: bool) -> void:
	var px := CardGame.WORLD_PX
	var n := PUFFS / 2 if calm else PUFFS
	var rate := 0.45 if calm else 0.9
	for i in n:
		var u := fposmod(now * rate + float(i) / float(n), 1.0)
		var f := clampi(int(u * 3.0), 0, 2)
		var tex := KitArt.tex_of("m132smoke|%d" % f, func() -> KitBuf: return KitMods6.smoke(f))
		var sway := 0.0 if calm else sin((now + i) * 3.0) * 3.0
		var at := me + Vector2(PUFF_X[i % PUFF_X.size()] + sway, -18.0 - u * 46.0)
		draw_texture_rect(tex, _snap(at, tex.get_size() * px), false, Color(1, 1, 1, 1.0 - u * 0.7))


func _sign(text: String, ramp: String) -> void:
	var game := overheat.game if overheat != null else null
	if game == null or not is_instance_valid(game.world) or not is_instance_valid(game.player):
		return
	KitFx.rise(game.world, KitArt.tex_of("m109sign|%s|%s" % [text, ramp], func() -> KitBuf: return KitMods4.sign(text, ramp)),
			game.player.global_position + Vector2(0, -44), 0.8)


## A full bar vented (OVERCLOCKED): its sign.
func vent(_at: Vector2) -> void:
	_sign("VENT", "orange")


## M138.2 BLOWBACK: the bar vented at `at` (the spot a rewind left): the VENT sign rises there, with an
## the bomb's blast frames the blast's size (none under reduce_flashing: the blast's own fading ring stays).
func blowback(at: Vector2, radius: float) -> void:
	var game := overheat.game if overheat != null else null
	if game == null or not is_instance_valid(game.world):
		return
	if not SaveGame.reduce_flashing():
		KitFx.blast(game.world, at, radius)
	# The sign over the blast's top edge, added after it (the blast's frames never cover it).
	var sign := KitFx.rise(game.world, KitArt.tex_of("m109sign|BLOWBACK|orange", func() -> KitBuf: return KitMods4.sign("BLOWBACK", "orange")),
			at + Vector2(0, -minf(radius, 120.0) - 14.0), 0.8)
	sign.z_index = 21


## A full bar cost a heart.
func burnt(_at: Vector2) -> void:
	_sign("OVERHEAT", "red")


## A full bar started the cooling delay (no heart, no vent).
func cooling(_at: Vector2) -> void:
	_sign("COOLING", "red")


## COOLANT's drink emptied the bar: its sign and a cyan ring (no ring under reduce_flashing).
func steam() -> void:
	_sign("COOLED", "cyan")
	var game := overheat.game if overheat != null else null
	if game != null and not SaveGame.reduce_flashing() and is_instance_valid(game.world) and is_instance_valid(game.player):
		KitFx.ring(game.world, game.player.global_position, 12, "cyan")
