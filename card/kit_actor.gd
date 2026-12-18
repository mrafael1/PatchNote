class_name KitActor
extends Node2D
## M71a (PLAN 0.16): the kit's sprite on a body. A child of the player, an enemy, a shot or a
## pickup: it hides the body's placeholder and draws the kit's frames, three world px to the art
## px, feet on the body's ground line, a flat shadow under it. Presentation only: it reads the
## body (its facing, its telegraph, its dash) and never writes it.

const PX := 3.0
const HIT_TIME := 0.25      ## the player's hit frame
const FLASH_TIME := 0.09    ## an enemy's white hit frame
const HURT_FLASH := 0.1     ## M92: the player's white hit frame
const BLINK_STEP := 80      ## M92: msec per blink half while the hit's invulnerability runs
const BLINK_DIM := 0.35     ## M92: the dim half's alpha (reduce_flashing: a steady CALM_DIM)
const CALM_DIM := 0.6
const TRAIL_STEP := 30      ## M102.3: msec between two afterimages of a dash
const TRAIL_LIFE := 260     ## ...msec one stays, fading
const TRAIL_ALPHA := 0.55   ## ...its alpha when it is left
const FACING: Array[String] = ["worm", "trojan", "spy"]

var look := "beetle"
var mode := &"enemy"        ## &"player", &"enemy", &"shot", &"pickup"
var ground := 15.0          ## the feet line below the body's centre, world px
var px := PX                ## world px per art px (a half-size body draws at 2)
var lift := 0.0             ## a floating body's height above its shadow, art px
var gold := false           ## M71b (the Gold module): the sprite in the gold ramp
var ghost := false          ## M81b: ROOT's echo: the sprite in the grey ramp
var rush := false           ## M108: Parry's Overdrive: the dash's afterimages while the player moves
## M71b: what the ring under the player is: &"dash" (ready / cooling), or &"cells" (Slow
## motion's meter, set by the game each frame with ring_v and ring_active).
var ring := &"dash"
var ring_v := 1.0
var ring_active := false
## M71b.1: the rounds row over the player's head (the game sets it each frame; ammo_max 0: none).
var ammo := 0
var ammo_max := 0
var ammo_hot := 0
var ammo_frac := -1.0
## M71b.2: the weapon in hand (its rounds' shape), the timing window on the reload ring (Time-
## reload: ammo_to > ammo_from, ammo_pos the marker), a jam.
var ammo_kind := "pistol"
var ammo_from := 0.0
var ammo_to := 0.0
var ammo_pos := 0.0
var ammo_beats: Array = []   ## M138.1 IN TIME: the Clock's beat windows on the reload bar ([Vector2(u0, u1)])
var ammo_jam := false
## M71c: a body that tears (the boss reads 0..1 from its `glitch`); what a shot hits when it is
## not the whole sprite (the elite's ball, the boss's body); a small health bar under an elite.
var glitch := 0.0
var hit := Rect2()
var bar := false
## M71c.1: the weapon in hand, drawn apart from the body (KitGuns): its id ("" none), the exact
## aim (the art snaps to 16 directions; the shot does not), the recoil of the last shot.
const KICK_TIME := 0.09
const SWING_TIME := 0.11    ## M108.1: the Katana's blade sweeps its cut in this long...
const SWING_HOLD := 0.36    ## ...then goes back to the hip until this long after the swing began
const SWING_OVER := 1.15    ## M108.2: the sweep ends this far past the cone's far edge
const REST_DEG := 165.0     ## M108.3 / M108.5 (owner: "same position, low on hips but behind player"); M108.7 (owner: "held a bit more horizontally", three references): at rest the sheathed blade trails behind, this far round from straight ahead (15 degrees under level)...
const REST_GRIP := Vector2(2.0, 2.0)   ## ...the hand on the handle at the hip, the handle out in front: art px from the body's middle (facing right; mirrored facing left)
const READY_SHINE := 0.22   ## M108.7: the slash is ready again: a white shine runs down the sheath in this long...
const READY_TIME := 0.4     ## ...and a white star shows at the guard this long (none under reduce_flashing)
const SWING_THRUST := 2.0   ## ...and the hand goes this many art px forward at its middle
const JOLT_TIME := 0.16     ## M108.2: a cut enemy's sprite is knocked this long...
const JOLT_PX := 3.0        ## ...this many art px along the cut, easing back
const CUT_FLASH := 0.14     ## ...and its white hit frame lasts this long
var gun := ""
var aim := Vector2.RIGHT
## M73: Auto-fire holds the aim (the body faces the gun's target, not the mouse); a champion
## wears a crown.
var aim_locked := false
var crown := false
var horde := false          ## M102: a Swarm horde enemy: a small mint mark over its head
## M106: a carrier: the chip it stole over its head ("upgrade": the upgrade chip), the sprite
## outlined in the chip's tag colour, and motion lines behind it for a speed boost.
var carry := ""
var carry_tag := ""
var carry_speed := false
## M75: the Flask's shield round the player (overclocked); a stunned enemy (the Grapple, 1.0):
## stars over its head.
var shield := false
var stunned := false
## M77d: a Swarm extra fighting for the player (Swarm evolved): a lime ring at its feet.
var ally := false
## M109 (the Transform module): the player drawn as the beast ("beast"; ALPHA: a monster's look, in the
## beast's cyan), its pose (0 idle, 1 swipe, 2 slam) and the form's bar over it (0..1; -1: none).
var beast := ""
var beast_pose := 0
var beast_bar := -1.0
var beast_gold := false
## M109 (the Trainer module): an enemy that can be captured wears a dashed ring (1 mint, 2 grey: the
## team is full); the one in reach shows the capture key.
var capture := 0:
	set(v):
		if v != capture:
			capture = v
			queue_redraw()   # a stopped body (stunned, hooked) has no clock of its own
var capture_key := false:
	set(v):
		if v != capture_key:
			capture_key = v
			queue_redraw()
var _kick_at := -100000
var _jolt_t := 100.0
var _jolt_dir := Vector2.ZERO
var _swing_t := 100.0       ## seconds since the swing began (frame time, as the cut's effect plays)
var _swing_dir := Vector2.RIGHT
var _swing_half := 0.0      ## half the cut's cone, radians
var _swing_from := 0.0      ## the angle the cut starts from (the hip) and ends on, unwrapped: the blade travels from one to the other
var _swing_to := 0.0
var blade_ready := true     ## M108.7: the Katana's edge has recovered (CardGame writes it): the sheath shines when it turns true
var _ready_was := true
var _ready_t := 100.0       ## seconds since the sheath's shine began
var dash_cool := 0.0        ## M108.3: the dash's cooldown the ring is drawn against (0: Tuning.dash_cooldown)
var _ammo_was := -1
var _ammo_kind_was := ""
var _shot_at := -1000        ## msec: a round left the row
var charge := 0.0            ## M77: the Overflow railgun's charge, 0..1 (CardGame writes it)
var _full_at := -1000        ## msec: the row came back full
var _row_flash_at := -1000
## M117.6: a perfect reload's beat: the "PERFECT" pop over the head, the bar flashing white and the
## body's squash (msec; CardGame.perfect_reload_fx calls pop_perfect). `perfects` counts them.
const PERFECT_MS := 700
const PERFECT_FLASH_MS := 180
const SQUASH_MS := 140
var _perfect_at := -100000
var _bar_flash_at := -100000
var _bar_last := {}
var perfects := 0
var _ring_tag := ""
var _ring_at := -1000
## Polish (owner 2026-12-15): the mobility ring under the player (the dash's, the Grapple's and the
## Teleport's blink ring, Slow motion's cells) just filled: a RING_CUE_MS white/cyan flash, 1 px wider,
## and a glint. Real time, no RNG; none under reduce_flashing.
const RING_CUE_MS := 200
var _ring_full_was := true
var _ring_cue_at := -100000
var _flash := 0.0
var _hit := 0.0
var stepping := false        ## Polish (owner 2026-12-15): a QUANTIZE step or hop glides now (the run frames)
## M149 (mockup v53 section 1): a shot's flight on its present heading (world px; a bounce or a
## stop starts it again), where it was last frame (INF until its first), its velocity then, the
## heading it flies (kept while a mod holds it) and the trail cells it has grown (0..6: one more
## each 2 art px of that flight).
var _flown := 0.0
var _last_at := Vector2.INF
var _vel_was := Vector2.ZERO
var _heading := 0.0
var _shot_trail := 0
## M149: the meta a boss's heavy shot carries (CardFoes.HEAVY's value: KitActor stays free of CardFoes).
const HEAVY := &"card_heavy"
const ORBS: Array[String] = ["orb", "orb_heavy"]
## M149: the metas of the later stages' own enemy shot shapes (no orb on them).
const STAGED: Array[StringName] = [&"card_shard", &"card_frag", &"card_ring", &"card_glyph", &"card_warn", &"card_packet"]
var _trail: Array[Dictionary] = []   ## M102.3: the dash's afterimages: {at (world), tex, t (msec)}
var _trail_node: Node2D
var _trail_at := -100000
var _blink_from := -100000   ## M92: msec the last hit landed (the blink's clock)
var _flip := false
var _frame := 0
var _shadow: Node2D
var _key := ""


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if mode != &"shot":
		_shadow = Node2D.new()
		_shadow.name = "Ground"
		_shadow.z_index = -1
		_shadow.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_shadow.draw.connect(_draw_ground)
		add_child(_shadow)
	if mode == &"player":
		# M102.3: the dash's afterimages, drawn in the world (they stay where they were left).
		_trail_node = Node2D.new()
		_trail_node.name = "Trail"
		_trail_node.top_level = true
		_trail_node.z_index = -1
		_trail_node.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_trail_node.draw.connect(_draw_trail)
		add_child(_trail_node)
	EventBus.entity_damaged.connect(_on_damaged)


func _on_damaged(target: Node, _info: RefCounted) -> void:
	if target != get_parent():
		return
	if mode == &"player":
		_hit = HIT_TIME
		# M92: the player's white hit frame too, then the blink while the hit's invulnerability runs.
		if not SaveGame.reduce_flashing():
			_flash = HURT_FLASH
		_blink_from = Time.get_ticks_msec()
	elif not SaveGame.reduce_flashing():
		_flash = FLASH_TIME


## 8 ticks a second of unpaused real time: the kit's animation clock.
static func tick() -> int:
	return int(RunState.real_time() * 8.0)


func _process(delta: float) -> void:
	animate(delta)


## The kit's frame: its clocks, its animation frame, its redraw; `place` puts it on its body.
## Polish (owner 2026-12-15: "the robot should still be animated instead of frozen", "enemies should
## also have their hit effect"): a QUANTIZE room holds the world between its beats, so the bodies (and
## this kit under them) do not process; CardQuantize.frame() calls this on real time instead, with
## `place` false (its glides move the kit off its body). Looks only.
func animate(delta: float, place := true) -> void:
	_flash = maxf(0.0, _flash - delta)
	_hit = maxf(0.0, _hit - delta)
	_swing_t += delta
	_jolt_t += delta
	# M108.7: the shine starts when the edge is ready and the blade is back in its sheath.
	var set_now := blade_ready and blade_held() and not swinging()
	if set_now and not _ready_was:
		_ready_t = 0.0
	_ready_was = set_now
	_ready_t += delta
	var body := get_parent() as Node2D
	if body == null:
		return
	if mode != &"shot" and place:
		# Whole world px: the art never lands between two screen pixels at the design size.
		global_position = body.global_position.round()
		global_rotation = 0.0
	var k := tick()
	match mode:
		&"player":
			_player_frame(body, k)
			_tick_trail(body)
			_tick_ring_cue()
		&"enemy":
			var worn: Variant = body.get(&"card_look")   # M71c: the boss changes its sprite at phase 2
			if worn != null and String(worn) != "":
				look = String(worn)
			_enemy_frame(body, k)
		&"pickup":
			_frame = k % _frames()
			lift = [0.0, 2.0, 3.0, 1.0][k % 4] if look != "heart" else 1.0
		_:
			# M149: the orb's 2-frame pulse; none under reduce_flashing.
			_frame = 0 if SaveGame.reduce_flashing() and look in ORBS else k % 2
			_track_shot(body, place)
	var torn: Variant = body.get(&"glitch") if mode == &"enemy" else null
	glitch = float(torn) if torn != null and not SaveGame.reduce_flashing() else 0.0
	var key := "%s|%d|%d|%d|%d|%d" % [look, _frame, int(_flash > 0.0), int(_flip), int(_dash_ready() * 44.0), int(gold) + 2 * int(ghost) + 4 * int(horde)]
	if mode == &"shot":
		# M149: the trail grows, the bolt turns; the body's own turn is undone in the draw (redrawn when it turns).
		key += "|%d|%d|%d" % [_shot_trail, KitArt.bolt_step(_heading), roundi(body.global_rotation * 100.0)]
	if mode == &"enemy" and body.get(&"kit_badge") != null:
		key += "|" + String(body.get(&"kit_badge"))   # M79a: a badge over its head
	if key != _key or mode == &"player" or glitch > 0.0 or _jolt_t < JOLT_TIME + 0.05 or bar or look == "keycard" or look == KitStage.STAGE_KEY:
		_key = key
		queue_redraw()
		if _shadow != null:
			_shadow.queue_redraw()
	if capture > 0:
		queue_redraw()   # M109: the capture ring turns


func _player_frame(body: Node2D, k: int) -> void:
	var input: Variant = body.get(&"input")
	if aim_locked:
		if absf(aim.x) > 0.15:
			_flip = aim.x < 0.0
	elif input is PlayerInput and absf((input as PlayerInput).aim_dir.x) > 0.15:
		_flip = (input as PlayerInput).aim_dir.x < 0.0
	var mover := Component.find(body, Mover) as Mover
	var vel := (body as CharacterBody2D).velocity if body is CharacterBody2D else Vector2.ZERO
	if _hit > 0.0:
		_frame = KitArt.ANIM_PLAYER["hit"][0]
	elif mover != null and float(mover.get(&"_dash_left")) > 0.0:
		_frame = KitArt.ANIM_PLAYER["dash"][0]
		if absf(vel.x) > 10.0:
			_flip = vel.x < 0.0
	elif vel.length() > 30.0 or stepping:   # Polish (owner 2026-12-15): QUANTIZE's step glides run too
		_frame = KitArt.ANIM_PLAYER["run"][k % 4]
	else:
		_frame = KitArt.ANIM_PLAYER["idle"][(k >> 2) % 2]


## M102.3: while the dash runs, the sprite as it is now is left behind every TRAIL_STEP msec and
## fades over TRAIL_LIFE (a fade, no flash: the same under reduce_flashing). Looks only.
func _tick_trail(body: Node2D) -> void:
	var now := Time.get_ticks_msec()
	var mover := Component.find(body, Mover) as Mover
	var trailing := mover != null and float(mover.get(&"_dash_left")) > 0.0
	if rush and not trailing and (_trail.is_empty() or (_trail[-1]["at"] as Vector2).distance_to(global_position) > 6.0):
		trailing = now - _trail_at >= TRAIL_STEP * 2   # M108: a sparser trail than the dash's, only while moving
	if trailing and now - _trail_at >= TRAIL_STEP:
		var tex := _tex()
		if tex != null:
			_trail_at = now
			_trail.append({"at": global_position, "tex": tex, "t": now})
	while not _trail.is_empty() and now - int(_trail[0]["t"]) > TRAIL_LIFE:
		_trail.pop_front()
	if _trail_node != null:
		_trail_node.global_position = Vector2.ZERO
		_trail_node.queue_redraw()


## M132.5: the sprite as it is drawn now (BLADE DANCE's afterimages leave it where the player was).
func sprite_tex() -> Texture2D:
	return _tex()


func _draw_trail() -> void:
	var now := Time.get_ticks_msec()
	for g in _trail:
		var tex: Texture2D = g["tex"]
		var size := tex.get_size() * px
		var at: Vector2 = (g["at"] as Vector2) + Vector2(-roundf(size.x / 2.0), ground - size.y + px)
		var u := clampf(1.0 - float(now - int(g["t"])) / TRAIL_LIFE, 0.0, 1.0)
		_trail_node.draw_texture_rect(tex, Rect2(at, size), false, Color(1, 1, 1, TRAIL_ALPHA * u))


func _enemy_frame(body: Node2D, k: int) -> void:
	# The side-view bodies face the player; the others are lit from the left and never mirror.
	if look in FACING or KitHeap.FACING.has(look) or look in KitSource.FACING:
		var p := get_tree().get_first_node_in_group(&"player") as Node2D
		if p != null and absf(p.global_position.x - body.global_position.x) > 4.0:
			_flip = p.global_position.x < body.global_position.x
	if body.get(&"kit_flip") != null:
		_flip = bool(body.get(&"kit_flip"))   # M111b: a body that says which way it faces (MAN-IN-THE-MIDDLE's funnel)
	var visual := body.get_node_or_null(^"Visual") as RectVisual
	var tell := visual != null and (visual.telegraph > 0.02 or visual.rim > 0.75)
	_frame = 2 if tell else (k + int(body.get_index())) % 2


## 0..1: how far the dash has cooled (1: ready). 1 for anything that has none.
func _dash_ready() -> float:
	if mode != &"player":
		return 1.0
	var dasher := Component.find(get_parent(), Dasher) as Dasher
	if dasher == null:
		return 1.0
	var left := float(dasher.get(&"_cooldown_left"))
	return clampf(1.0 - left / maxf(dash_cool if dash_cool > 0.0 else Tuning.dash_cooldown, 0.001), 0.0, 1.0)


## Polish (owner 2026-12-15): 0..1, how full the ring under the player is (whichever mobility owns it).
func _ring_fill() -> float:
	return ring_v if ring == &"cells" or ring == &"blink" else _dash_ready()


## Polish (owner 2026-12-15): the frame the ring goes from not full to full starts its cue.
func _tick_ring_cue() -> void:
	var full := _ring_fill() >= 1.0
	if full and not _ring_full_was:
		_ring_cue_at = Time.get_ticks_msec()
	_ring_full_was = full


## Polish (owner 2026-12-15): the full ring of this kind, as a KitBuf (the cue's shape).
static func _full_ring(kind: StringName) -> KitBuf:
	if kind == &"cells":
		return KitCard.cell_ring(1.0, 0, false)
	if kind == &"blink":
		return KitMods.blink_ring(1.0, 0)
	return KitProps.dash_ring(1.0, 0)


## Polish (owner 2026-12-15): the ring just filled: it flashes white with a cyan rim 1 px out
## (fading over RING_CUE_MS) and a glint sparkles on its top-right. Nothing under reduce_flashing.
func _draw_ring_cue(ring_at: Vector2, rs: Vector2) -> void:
	var a := Time.get_ticks_msec() - _ring_cue_at
	if a < 0 or a >= RING_CUE_MS or SaveGame.reduce_flashing():
		return
	var u := float(a) / RING_CUE_MS
	var kind := ring
	var cue := KitArt.tex_of("ring_cue|" + String(kind), func() -> KitBuf: return _full_ring(kind).flashed().outlined(KitArt.c("cyan", 4)))
	_shadow.draw_texture_rect(cue, Rect2(ring_at - Vector2(PX, PX), cue.get_size() * PX), false, Color(1, 1, 1, 0.85 * (1.0 - u)))
	var gk := mini(int(u * 3.0), 2)
	_shadow.draw_texture_rect(KitArt.tex("fx_glint", gk), Rect2(ring_at + Vector2(rs.x - 3.0 * PX, -3.0 * PX), Vector2(5, 5) * PX), false)


func _frames() -> int:
	return 2 if look == "xp" else KitArt.frames(look)


func _size() -> Vector2i:
	return Vector2i(9, 9) if look == "xp" else KitArt.size(look)


## M92: the player's alpha at `now` (msec): 1, or the blink while a hit's invulnerability runs
## (Health.is_invulnerable; a grant with no hit, the dash's, does not blink). reduce_flashing: a
## steady dim, no blink.
func hurt_alpha(now: int) -> float:
	if mode != &"player" or now - _blink_from > 3000:
		return 1.0
	var h := Component.find(get_parent(), Health) as Health
	if h == null or not h.is_invulnerable() or _flash > 0.0:
		return 1.0
	if SaveGame.reduce_flashing():
		return CALM_DIM
	return BLINK_DIM if ((now - _blink_from) / BLINK_STEP) % 2 == 1 else 1.0


## The frame to draw: the kit's, a Level-up gem, or the frame gilded.
func _tex() -> Texture2D:
	if beast != "" and mode == &"player":
		# M109: the beast form (ALPHA: the team's best monster, in the beast's colours).
		var bl := beast
		var bp := beast_pose
		var bf := (tick() >> 1) % 2
		var bw := _flash > 0.0
		var bx := _flip
		if bl == "beast":
			return KitArt.tex_of("beast|%d|%d|%d|%d" % [bp, bf, int(bw), int(bx)], func() -> KitBuf: return KitMods4.beast(bp, bf, bw, bx))
		return KitArt.tex_of("alpha|%s|%d|%d|%d" % [bl, bf, int(bw), int(bx)], func() -> KitBuf: return KitMods4.alpha(bl, bf, bw, bx))
	if look == "xp":
		var f := _frame % 2
		return KitArt.tex_of("xp|%d" % f, func() -> KitBuf: return KitCard.xp_gem(f))
	if ghost and _flash <= 0.0 and KitArt.frames(look) > 0:
		var gname := look
		var gframe := _frame
		var gflip := _flip
		return KitArt.tex_of("ghost|%s|%d|%d" % [gname, gframe, int(gflip)], func() -> KitBuf:
			return KitKernel.ghosted(KitArt.sprite(gname, gframe, false, gflip)))
	if gold and _flash <= 0.0:
		var name := look
		var frame := _frame
		var flip := _flip
		return KitArt.tex_of("gold|%s|%d|%d" % [name, frame, int(flip)], func() -> KitBuf:
			return KitCard.gilded(KitArt.sprite(name, frame, false, flip)))
	return KitArt.tex(look, _frame, _flash > 0.0, _flip)


## M106: the carrier's outline: its sprite's frame grown by 1 art px in the tag's colour (white for
## an upgrade), drawn under the sprite; motion lines behind it for a speed boost.
func _carry_col() -> Color:
	if carry == "upgrade" or not KitCard.TAGS.has(carry_tag):
		return Color.WHITE
	return KitArt.ramp(String(KitCard.TAGS[carry_tag]))[3]


func _draw_carry_outline(at: Vector2) -> void:
	var name := look
	var frame := _frame
	var flip := _flip
	var col := _carry_col()
	var ot := KitArt.tex_of("carry|%s|%d|%d|%s" % [name, frame, int(flip), col.to_html()], func() -> KitBuf:
		return KitArt.sprite(name, frame, false, flip).outlined(col))
	var os := ot.get_size() * px
	draw_texture_rect(ot, Rect2(at - Vector2(px, px), os), false)
	if carry_speed:
		var back := px * (4.0 if _flip else -4.0)
		var x0 := (at.x + os.x - px) if _flip else at.x - px
		for k in 2:
			var y := at.y + os.y * (0.45 + 0.2 * k)
			var w := px * (5.0 - k)
			draw_rect(Rect2(Vector2(x0 + (0.0 if _flip else -w) + back * 0.25, y), Vector2(w, px)), col)


## M106: the stolen chip over the carrier's head (above a crown), bobbing with the kit's clock.
func _draw_carry_chip(at: Vector2, size: Vector2, crowned: bool) -> void:
	var id := carry
	var tag := carry_tag
	var ct: Texture2D
	if carry == "upgrade":
		# M106.1 (owner): the upgrade is shown as what drops, the boss's core (not the "+1" chip).
		ct = KitArt.tex_of("core|0", func() -> KitBuf: return KitMods.core_item(0).outlined(KitArt.ink()))
	else:
		ct = KitArt.tex_of("carry_chip|%s" % id, func() -> KitBuf: return KitCard.chip(id, tag, 0, -1).outlined(KitArt.ink()))
	var s := 2.0   # world px per art px: smaller than the body's
	var cs := ct.get_size() * s
	var y := at.y - cs.y - px * (2 + (tick() >> 1) % 2) - (8.0 * PX if crowned else 0.0)
	draw_texture_rect(ct, Rect2(Vector2(-roundf(cs.x / 2.0), y), cs), false)


func _draw() -> void:
	if mode == &"shot":
		_draw_shot()
		return
	var tex := _tex()
	if tex == null:
		return
	var size := tex.get_size() * px
	var at := Vector2(-roundf(size.x / 2.0), ground - size.y + px - lift * px) + _jolt()
	var armed := mode == &"player" and gun != "" and beast == ""   # M109: the beast holds no gun
	if armed and gun_behind():
		_draw_gun()
	if carry != "" and mode == &"enemy" and glitch <= 0.0:
		_draw_carry_outline(at)
	if glitch > 0.0:
		_draw_torn(tex, at)
	else:
		draw_texture_rect(tex, _squashed(Rect2(at, size)), false, Color(1, 1, 1, hurt_alpha(Time.get_ticks_msec())))
	if armed and not gun_behind():
		_draw_gun()
	var top := at.y
	if crown and mode == &"player":
		# M80 IDENTITY THEFT: the stolen crown sits on the player's head (2 art px down over the
		# hair, a px toward the facing side); the rounds row and the charge bar ride above it.
		var ct := KitArt.tex("crown", 0)
		var cs := ct.get_size() * PX
		top = at.y - cs.y + 2.0 * PX
		draw_texture_rect(ct, Rect2(Vector2(-roundf(cs.x / 2.0) + (-PX if _flip else PX), top), cs), false)
	elif crown:
		# M73: a champion's crown over its head, bobbing with the kit's clock.
		var ct := KitArt.tex("crown", 0)
		var cs := ct.get_size() * PX
		draw_texture_rect(ct, Rect2(Vector2(-roundf(cs.x / 2.0), at.y - cs.y - PX * (1 + (tick() >> 1) % 2)), cs), false)
	if carry != "" and mode == &"enemy":
		_draw_carry_chip(at, size, crown)
	if stunned:
		var st := KitArt.tex_of("stun_stars", func() -> KitBuf: return KitMods2.stun_stars())
		var ss := st.get_size() * PX
		draw_texture_rect(st, Rect2(Vector2(-roundf(ss.x / 2.0), at.y - ss.y - PX), ss), false)
	if stunned:
		var st := KitArt.tex_of("stun_stars", func() -> KitBuf: return KitMods2.stun_stars())
		var ss := st.get_size() * PX
		draw_texture_rect(st, Rect2(Vector2(-roundf(ss.x / 2.0), at.y - ss.y - PX), ss), false)
	if horde and mode == &"enemy" and not crown:
		# M102: the Swarm's horde mark, a small mint chevron over the head.
		var ht := KitArt.tex_of("horde_mark", func() -> KitBuf: return KitArt._g(["3...3", "43.34", ".444."], ["mint"], 5, 3))
		var hs := ht.get_size() * PX
		draw_texture_rect(ht, Rect2(Vector2(-roundf(hs.x / 2.0), at.y - hs.y - 2.0 * PX), hs), false)
	var badge: Variant = get_parent().get(&"kit_badge") if mode == &"enemy" else null
	if badge != null and String(badge) != "":
		# M79a: a deadlocked racer's hourglass, a collector's LCD count, over its head.
		var bk := String(badge)
		var bt := KitArt.tex_of("badge|%s" % bk, func() -> KitBuf: return KitHeap.badge(bk))
		var bs := bt.get_size() * PX
		draw_texture_rect(bt, Rect2(Vector2(-roundf(bs.x / 2.0), at.y - bs.y - 2.0 * PX), bs), false)
	if ally:
		var rt := KitArt.tex_of("ally_ring", func() -> KitBuf: return KitMods.ring_burst(9, 1, "lime"))
		var rs := rt.get_size() * PX
		draw_texture_rect(rt, Rect2(Vector2(-roundf(rs.x / 2.0), ground - roundf(rs.y / 2.0)), rs), false)
	if bar:
		var h := Component.find(get_parent(), Health) as Health
		if h != null and h.hp_ratio < 1.0:
			var filled := clampi(roundi(h.hp_ratio * 44.0), 0, 44)
			var bt := KitArt.tex_of("smallbar|%d" % filled, func() -> KitBuf: return KitStage.small_bar(filled))
			draw_texture_rect(bt, Rect2(Vector2(-roundf(bt.get_width() * PX / 2.0), ground + 2.0 * PX), bt.get_size() * PX), false)
	if look == "keycard" or look == KitStage.STAGE_KEY:
		# The key card on the floor: gold brackets around it, a glint now and then. No halo.
		# M85: the KEY STAGE's key too.
		var br := KitArt.tex_of("keybrackets", func() -> KitBuf: return KitStage.key_brackets())
		var bs := br.get_size() * PX
		draw_texture_rect(br, Rect2(Vector2(-roundf(bs.x / 2.0), at.y - 4.0 * PX), bs), false)
		var gk := tick() % 12
		if gk < 3 and not SaveGame.reduce_flashing():
			draw_texture_rect(KitArt.tex("fx_glint", gk), Rect2(at + Vector2(size.x - 2.0 * PX, -3.0 * PX), Vector2(5, 5) * PX), false)
	if capture > 0 and mode == &"enemy":
		# M109: it can be captured: a dashed ring round it, turning (still under reduce_flashing).
		var crx := maxi(8, roundi(size.x / PX * 0.5) + 3)
		var cgrey := capture >= 2
		var cf := 0 if SaveGame.reduce_flashing() else tick() % 4
		var crt := KitArt.tex_of("capring|%d|%d|%d" % [crx, cf, int(cgrey)], func() -> KitBuf: return KitMods4.dash_ring(crx, crx, cf, cgrey, true))
		var crs := crt.get_size() * PX
		draw_texture_rect(crt, Rect2(Vector2(-roundf(crs.x / 2.0), at.y + size.y / 2.0 - roundf(crs.y / 2.0)), crs), false)
		if capture_key:
			var kt := KitArt.tex_of("capkey|" + KitCard.use_key, func() -> KitBuf: return KitMods4.key_e())
			var ks := kt.get_size() * 2.0
			draw_texture_rect(kt, Rect2(Vector2(-roundf(ks.x / 2.0), at.y + size.y / 2.0 - crs.y / 2.0 - ks.y - PX), ks), false)
	if beast != "" and mode == &"player":
		# M109: the form's time left, a bar over the beast.
		if beast_bar >= 0.0:
			var bn := clampi(roundi(beast_bar * 22.0), 0, 22)
			var bg := beast_gold
			var fb := KitArt.tex_of("formbar|%d|%d" % [bn, int(bg)], func() -> KitBuf: return KitMods4.form_bar(bn, bg))
			var fs := fb.get_size() * PX
			draw_texture_rect(fb, Rect2(Vector2(-roundf(fs.x / 2.0), top - fs.y - 2.0 * PX), fs), false)
		return
	if mode == &"player" and ammo_max > 0:
		_draw_ammo(top)
	if mode == &"player":
		_draw_perfect(top)
	if mode == &"player" and charge > 0.0:
		_draw_charge(top - (9.0 * PX if ammo_max > 0 else 0.0))


## M149: a shot's flight (see _flown) and, with `place`, the kit on the middle of the art cell its
## body is in, every frame: the shot glides on the art grid (cell by cell, never between two).
func _track_shot(body: Node2D, place: bool) -> void:
	var v: Variant = body.get(&"velocity")
	var at := body.global_position
	var vel: Vector2 = v if v is Vector2 else (at - _last_at if _last_at != Vector2.INF else Vector2.ZERO)
	if _last_at == Vector2.INF:
		_last_at = at
		_heading = vel.angle() if vel != Vector2.ZERO else body.global_rotation
	if vel == Vector2.ZERO:
		_flown = 0.0   # held where it is (a sticky shot): no flight, no trail; it keeps its heading
	elif _vel_was != Vector2.ZERO and vel.normalized().dot(_vel_was.normalized()) < 0.95:
		_flown = 0.0   # a bounce: the trail grows again from the wall
		_heading = vel.angle()
	else:
		_flown += at.distance_to(_last_at)
		_heading = vel.angle()
	_vel_was = vel
	_last_at = at
	_shot_trail = mini(KitArt.BOLT_TRAIL.size(), floori(_flown / px / 2.0))
	if place:
		global_position = ((at / px).floor() + Vector2(0.5, 0.5)) * px


## A shot's look. M149 (owner 2026-12-17, mockup v53 section 1: "the distinction between enemy and
## player shots is much clearer now"): an enemy's plain shot is a ringed orb (a boss's heavy shot
## the bigger one, HEAVY), upright and on the art grid; the player's plain shot is a gold
## bolt turned on the art grid with a stepped gold-to-mint trail; every other player shot (the new
## guns' looks) keeps its look and gains the same trail. The later stages' enemy shapes (packets,
## shards, frags, rings, glyphs) stay as they are: red, inked, no trail. The kit sits on the middle
## of an art cell (_track_shot): the upright looks and the trail are drawn cell for cell round it; a
## big round (`card_big`) is its sprite scaled on the art grid (KitArt.scaled), not bigger cells.
func _draw_shot() -> void:
	var body := get_parent() as Node2D
	if body == null:
		return
	var big := float(body.get_meta(&"card_big", 1.0))
	var bk := "%.2f" % big
	var look2 := CardGuns.shot_look(body) if look == "bolt" else ""   # M77: the new guns' shots
	if look2 != "" and look2 != "bullet":
		var lf := _frame % 2
		var st := KitArt.tex_of("gunshot|%s|%d|%s" % [look2, lf, bk], func() -> KitBuf: return KitArt.scaled(KitGuns.shot(look2, lf), big))
		var ss := st.get_size() * px
		if look2 != "wave":   # the Katana's sword wave is a cut, not a round: no trail
			_draw_trail_cells(ceili(st.get_size().x / 2.0))
		draw_texture_rect(st, Rect2(-ss / 2.0, ss), false)   # it turns with its flight
		return
	if look == "bolt":
		# M156 (mockup v57): the shotgun, revolver, laser and launcher fire their own round.
		var kind := CardGuns.round_of(body)
		_draw_trail_cells(KitArt.shot_trail_from(kind, big), kind)
		var step := KitArt.bolt_step(_heading)
		var rf := _frame % 2 if kind == "rocket" and not SaveGame.reduce_flashing() else 0
		_draw_upright(KitArt.tex_of("bolt|%s|%d|%s|%d" % [kind, step, bk, rf], func() -> KitBuf: return KitArt.shot_round(kind, step, big, rf)))
		return
	if look in ORBS and not _staged(body):
		var name := "orb_heavy" if look == "orb_heavy" or body.has_meta(HEAVY) else "orb"
		var of := _frame % 2
		_draw_upright(KitArt.tex(name, of) if big == 1.0 else KitArt.tex_of("orb|%s|%d|%s" % [name, of, bk], func() -> KitBuf: return KitArt.scaled(KitArt.sprite(name, of), big)))
		return
	var tex := _tex()
	if tex == null:
		return
	var size := tex.get_size() * px
	# M74f: a big round (Time-reload overclocked, the revolver's dead-eye) is drawn bigger.
	if body.has_meta(&"card_big"):
		size = (size * big).round()
	if body.has_meta(&"card_shard"):
		# M81a: stage 3's enemies fire diamond shards.
		var sh := KitArt.tex("shard", _frame % 2)
		var shs := sh.get_size() * px
		draw_texture_rect(sh, Rect2(-shs / 2.0, shs), false)
		return
	if body.has_meta(&"card_frag"):
		# M110a: stage 4's enemies fire triangle fragments.
		var fg := KitArt.tex("frag", _frame % 2)
		var fgs := fg.get_size() * px
		draw_set_transform(Vector2.ZERO, PI / 2.0)   # the sprite points up; the shot turns with its way
		draw_texture_rect(fg, Rect2(-fgs / 2.0, fgs), false)
		draw_set_transform(Vector2.ZERO)
		return
	if body.has_meta(&"card_ring"):
		# M111a: stage 5's enemies fire hollow rings.
		var rg := KitArt.tex("pingring", _frame % 2)
		var rgs := rg.get_size() * px
		draw_texture_rect(rg, Rect2(-rgs / 2.0, rgs), false)
		return
	if body.has_meta(&"card_glyph") or body.has_meta(&"card_warn"):
		# M112a: stage 6's enemies fire glyph key-caps; a DEPRECATED bursts into warning
		# triangles. Both stand upright whatever way they fly.
		var gname: String = KitSource.GLYPHS.get(String(body.get_meta(&"card_glyph", ";")), "glyph_semi") if body.has_meta(&"card_glyph") else "warntri"
		var gl := KitArt.tex(gname, _frame % 2)
		var gls := gl.get_size() * px
		draw_set_transform(Vector2.ZERO, -global_rotation)
		draw_texture_rect(gl, Rect2(-gls / 2.0, gls), false)
		draw_set_transform(Vector2.ZERO)
		return
	if body.has_meta(&"card_packet"):
		# M79a: stage 2's enemies fire square packets (the shape says which stage fired).
		var pk := KitArt.tex("packet", _frame % 2)
		var ps := pk.get_size() * px
		draw_texture_rect(pk, Rect2(-ps / 2.0, ps), false)
		return
	draw_texture_rect(tex, Rect2(-size / 2.0, size), false)


## M149: a shot drawn upright cell for cell: the body's turn undone, its middle cell (the sprite's
## floor(size / 2)) on the kit, which sits on the middle of an art cell.
func _draw_upright(t: Texture2D) -> void:
	var s := t.get_size()
	draw_set_transform(Vector2.ZERO, -global_rotation)
	draw_texture_rect(t, Rect2(-((s / 2.0).floor() + Vector2(0.5, 0.5)) * px, s * px), false)
	draw_set_transform(Vector2.ZERO)


## M149: the stepped trail behind a player's shot (KitArt.bolt_trail along its heading), `from` art
## px behind its middle cell, upright, cell for cell.
func _draw_trail_cells(from: int, kind := "bolt") -> void:
	if _shot_trail <= 0:
		return
	draw_set_transform(Vector2.ZERO, -global_rotation)
	for c: Array in KitArt.bolt_trail(_heading, _shot_trail, from, kind):
		draw_rect(Rect2((Vector2(c[0]) - Vector2(0.5, 0.5)) * px, Vector2(px, px)), c[1])
	draw_set_transform(Vector2.ZERO)


## M149: an enemy shot a later stage dresses in its own shape (no orb).
static func _staged(body: Node) -> bool:
	for m: StringName in STAGED:
		if body.has_meta(m):
			return true
	return false


## M117.6: the reload bar's texture (cached by the marker's cell).
func _bar_tex(kind: String, f: float, from: float, to: float, jam: bool, beats: Array = []) -> Texture2D:
	var bk := ""
	for b: Vector2 in beats:
		bk += "|%d-%d" % [KitCard.bar_x(b.x), KitCard.bar_x(b.y)]   # M138.1: cached by the beats' cells
	return KitArt.tex_of("reloadbar|%s|%d|%d|%d|%d%s" % [kind, KitCard.bar_x(f), roundi(from * 100.0), roundi(to * 100.0), int(jam), bk],
			func() -> KitBuf: return KitCard.reload_bar(kind, f, from, to, jam, beats))


## M77: the Overflow railgun's charge over the player's head: a bar filling in cyan, magenta
## when full (a white blink, none under reduce_flashing).
func _draw_charge(top: float) -> void:
	var n := clampi(roundi(charge * 20.0), 0, 20)
	var lit := n >= 20 and not SaveGame.reduce_flashing() and tick() % 2 == 0
	var t := KitArt.tex_of("railcharge|%d|%d" % [n, int(lit)], func() -> KitBuf:
		var g := KitBuf.new(22, 4).rect(0, 0, 22, 4, KitArt.ink())
		g.rect(1, 1, 20, 2, KitArt.c("ink", 3))
		var col := (Color.WHITE if lit else KitArt.c("magenta", 3)) if n >= 20 else KitArt.c("cyan", 3)
		return g.rect(1, 1, n, 2, col).rect(1, 1, n, 1, KitArt.c("cyan", 4) if n < 20 else col))
	var sz := t.get_size() * PX
	draw_texture_rect(t, Rect2(Vector2(-roundf(sz.x / 2.0), top - sz.y - PX), sz), false)


## M71c.1: a shot left: the gun kicks back for a moment.
func kick() -> void:
	_kick_at = Time.get_ticks_msec()


## True when the weapon in hand is the Katana's blade (carried at the hip, never aimed like a gun).
func blade_held() -> bool:
	return gun.trim_suffix(KitGuns.EVO) == "katana"


## The player faces left (the blade's rest is mirrored): the side the body's sprite faces, so an
## aim almost straight up or down never moves it.
func blade_flip() -> bool:
	return aim.x < 0.0 if absf(aim.x) > 0.15 else _flip


## M108.5: where the blade points at rest: trailing behind the player and a little down, on the
## side away from where they face. Only the facing mirrors it.
func rest_angle() -> float:
	return deg_to_rad(180.0 - REST_DEG if blade_flip() else REST_DEG)


## ...and where its handle is (world px from the body's middle): at the hip, a little behind.
func rest_grip() -> Vector2:
	return Vector2(-REST_GRIP.x if blade_flip() else REST_GRIP.x, REST_GRIP.y) * px


## True when the weapon is drawn behind the body: a gun pointing up. M108.6 (owner 2026-12-10:
## "katana in front is better"): the blade at the hip is drawn in front of the body, always.
func gun_behind() -> bool:
	if blade_held():
		return false
	return KitGuns.behind(gun_index())


## M108.1: the Katana slashes: a draw-cut. The blade leaves the hip, sweeps under and across the
## cone toward `dir` (`span_deg` wide) and ends past its far edge (M108.3), then goes back to the
## hip. `flip`: the player faces left (the cut turns the other way round).
func swing(dir: Vector2, span_deg: float, flip: bool) -> void:
	_swing_t = 0.0
	_swing_dir = dir.normalized()
	_swing_half = deg_to_rad(span_deg) / 2.0
	_swing_from = deg_to_rad(180.0 - REST_DEG if flip else REST_DEG)
	var end := _swing_dir.angle() + _swing_half * SWING_OVER * (1.0 if flip else -1.0)
	# Unwrapped, so the blade passes under the player (down), never over the head.
	_swing_to = _swing_from + fposmod(end - _swing_from, TAU) if flip else _swing_from - fposmod(_swing_from - end, TAU)
	queue_redraw()


## M108.2: the blade cut this enemy along `dir`: its sprite jolts that way and eases back, and its
## white hit frame lasts a little longer than a shot's (no white frame under reduce_flashing).
func cut_hit(dir: Vector2) -> void:
	_jolt_t = 0.0
	_jolt_dir = dir.normalized()
	if not SaveGame.reduce_flashing():
		_flash = maxf(_flash, CUT_FLASH)
	queue_redraw()


func _jolt() -> Vector2:
	if _jolt_t >= JOLT_TIME:
		return Vector2.ZERO
	var u := 1.0 - _jolt_t / JOLT_TIME
	return (_jolt_dir * JOLT_PX * u * u).round() * px


## True while a cut's sweep or its way back plays.
func swinging() -> bool:
	return _swing_t < SWING_HOLD


## M108.7: the blade is in its sheath (only its handle and guard show): always, but through a cut.
func sheathed() -> bool:
	return blade_held() and not swinging()


## M108.7: 0..1 through the ready shine (the sheath's glint, the star at the guard); -1: none
## (not sheathed, long over, or reduce_flashing).
func ready_glint() -> float:
	if not sheathed() or _ready_t >= READY_TIME or SaveGame.reduce_flashing():
		return -1.0
	return _ready_t / READY_TIME


## The blade's angle `t` seconds into a swing: from the hip across the cut to past its far edge
## (fast, easing out), then back to the hip the short way (easing both ways).
func swing_angle(t: float) -> float:
	if t < SWING_TIME:
		var u := 1.0 - t / SWING_TIME
		return lerpf(_swing_from, _swing_to, 1.0 - u * u * u)
	var back := smoothstep(0.0, 1.0, (t - SWING_TIME) / (SWING_HOLD - SWING_TIME))
	return lerp_angle(_swing_to, rest_angle(), back)


## Where the held weapon points as drawn: a gun along the aim; the blade at the hip, or along its
## sweep while a cut plays.
func hold_dir() -> Vector2:
	if swinging():
		return Vector2.from_angle(swing_angle(_swing_t))
	return Vector2.from_angle(rest_angle()) if blade_held() else aim


## The direction the gun is drawn in (0..15, KitGuns.dir_index).
func gun_index() -> int:
	return KitGuns.dir_index(hold_dir())


## From the body's middle to the barrel's tip (world px): the hand held out, then the gun.
func gun_out() -> float:
	return KitGuns.reach(gun) * px


## Where the barrel's tip is drawn, from the body's middle (world px), without the recoil. It
## sits on the exact aim line (to the art pixel): the drawing snaps to 16 directions around
## that point, so a shot leaves the barrel with no sideways step. The shot itself is born on
## the same line a little inside the barrel (Shooter.muzzle_offset, unchanged).
func gun_tip() -> Vector2:
	return (hold_dir().normalized() * KitGuns.reach(gun)).round() * px


## The gun's top-left (world px from the body's middle) as it is drawn now.
func gun_at() -> Vector2:
	var idx := gun_index()
	var h := KitGuns.held(gun, idx)
	var back := Vector2.ZERO
	var since := (Time.get_ticks_msec() - _kick_at) / 1000.0
	if since < KICK_TIME and not SaveGame.reduce_flashing():
		back = (KitGuns.dir_of(idx) * (2.0 if since < KICK_TIME / 2.0 else 1.0)).round()
	return gun_tip() - (Vector2(h["tip"] as Vector2i) + back) * px


func _draw_gun() -> void:
	if swinging() or blade_held():
		_draw_blade()
		return
	var tex := KitGuns.held_tex(gun, gun_index())
	draw_texture_rect(tex, Rect2(gun_at(), tex.get_size() * px), false)


## M108.2 / M108.3: the blade: the weapon's level drawing turned freely about the hand (the 16 held
## directions step too coarsely for a 0.1 s sweep, and a carried blade is never aimed). At rest it
## hangs from the hip; mid-cut the hand goes out and a little forward, and two fainter blades show
## where it just was (the smear; none under reduce_flashing). Its back stays up whichever way it points.
func _draw_blade() -> void:
	var h := KitGuns.held(gun, 0)
	var tex := KitGuns.held_tex(gun, 0)
	var grip := Vector2(h["grip"] as Vector2i) * px
	var live := swinging()
	_draw_sheath(tex, grip, live)
	if not live:
		return
	var steps: Array = [[0.0, 1.0]] if not live or SaveGame.reduce_flashing() or _swing_t >= SWING_TIME else [[0.036, 0.22], [0.018, 0.45], [0.0, 1.0]]
	for row: Array in steps:
		var t := maxf(0.0, _swing_t - float(row[0]))
		var a := swing_angle(t) if live else rest_angle()
		var at := rest_grip()
		if live:
			var back := smoothstep(0.0, 1.0, clampf((t - SWING_TIME) / (SWING_HOLD - SWING_TIME), 0.0, 1.0))
			var out := KitGuns.HAND + SWING_THRUST * sin(clampf(t / SWING_TIME, 0.0, 1.0) * PI)
			at = ((Vector2.from_angle(a) * out).round() * px).lerp(rest_grip(), back).round()
		draw_set_transform(at, a, Vector2(1.0, -1.0 if cos(a) < 0.0 else 1.0))
		draw_texture_rect(tex, Rect2(-grip, tex.get_size() * px), false, Color(1, 1, 1, float(row[1])))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## M108.7 (owner 2026-12-10: "katana should be sheathed by default", "a little white shine
## animation on sheath + white 4px star light when slash is ready"): the scabbard at the hip, at
## the rest angle, with the blade's own turn. Sheathed (`out` false), the blade's handle and guard
## show at its mouth; through a cut the scabbard stays at the hip, empty. When the edge has
## recovered a white glint runs from its mouth to its cap and a four-point star shows at the guard.
func _draw_sheath(tex: Texture2D, grip: Vector2, out: bool) -> void:
	var a := rest_angle()
	var at := rest_grip()
	var st := KitArt.tex_of("katana_sheath", func() -> KitBuf: return KitMods3.sheath())
	draw_set_transform(at, a, Vector2(1.0, -1.0 if cos(a) < 0.0 else 1.0))
	draw_texture_rect(st, Rect2(Vector2(KitMods3.SHEATH_AT - Vector2i.ONE) * px, st.get_size() * px), false)
	if not out:
		# The handle and the guard: the blade's drawing up to the scabbard's mouth.
		var cut := grip.x / px + KitMods3.SHEATH_AT.x
		draw_texture_rect_region(tex, Rect2(-grip, Vector2(cut, tex.get_height()) * px), Rect2(0, 0, cut, tex.get_height()))
	var u := ready_glint()
	if u >= 0.0 and _ready_t < READY_SHINE:
		# The glint: two px of white running down the scabbard (the far half is one px up).
		var i := floori(_ready_t / READY_SHINE * (KitMods3.SHEATH_LEN - 1))
		var top := KitMods3.SHEATH_AT.y + (0 if i >= 7 else 1)
		draw_rect(Rect2(Vector2(KitMods3.SHEATH_AT.x + i, top) * px, Vector2(2, 2) * px), Color.WHITE)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if u >= 0.0:
		var f := mini(3, int(u * 4.0))
		var star := KitArt.tex_of("katana_star|%d" % f, func() -> KitBuf: return KitMods3.ready_star(f))
		var mid := (at + Vector2.from_angle(a) * 2.0 * px).round()
		draw_texture_rect(star, Rect2(mid - Vector2(2, 2) * px, star.get_size() * px), false)


## M71c: the sprite torn (the boss's glitch): strips of it slide sideways by whole art pixels,
## and from a strong tear on, a cyan and a magenta ghost stand either side of it. What tears
## is picked by KitArt.hash3 on the clock: no stream. Never under reduce_flashing (glitch is 0).
func _draw_torn(tex: Texture2D, at: Vector2) -> void:
	var size := tex.get_size()
	var k := int(RunState.real_time() * 20.0)
	var strip := 4
	var split := KitStage.split_colors()
	for j in ceili(size.y / strip):
		var h := KitArt.hash3(j, k, 81)
		var dx := 0.0
		if h % 100 < int(glitch * 70.0):
			dx = float((h >> 8) % 7 - 3) * px * (2.0 if glitch > 0.8 else 1.0)
		var src := Rect2(0, j * strip, size.x, minf(strip, size.y - j * strip))
		var dst := Rect2(at + Vector2(dx, j * strip * px), src.size * px)
		if glitch >= 0.5 and dx != 0.0:
			draw_texture_rect_region(tex, Rect2(dst.position + Vector2(-2.0 * px, 0), dst.size), src, split[0])
			draw_texture_rect_region(tex, Rect2(dst.position + Vector2(2.0 * px, 0), dst.size), src, split[1])
		draw_texture_rect_region(tex, dst, src)


## M71b.2: a module seated: a ring in its tag's colour opens under the feet once (0.3 s).
func flash_ring(tag: String) -> void:
	_ring_tag = tag
	_ring_at = Time.get_ticks_msec()


## The rounds row blinks once (Time-reload seated).
func flash_row() -> void:
	_row_flash_at = Time.get_ticks_msec()


## True while the reload bar (M117.6; the ring before) is shown in place of the rounds.
func reload_bar_shown() -> bool:
	return mode == &"player" and ammo_max > 0 and ammo_frac >= 0.0


## M117.6: a perfect reload landed: the "PERFECT" pop, the bar's white flash, the squash.
func pop_perfect() -> void:
	_perfect_at = Time.get_ticks_msec()
	_bar_flash_at = _perfect_at
	perfects += 1


## M117.6: the bar flashes white once (HOT LOOP's turn).
func flash_bar() -> void:
	_bar_flash_at = Time.get_ticks_msec()


## True while the "PERFECT" pop shows over the head.
func perfect_shown() -> bool:
	return Time.get_ticks_msec() - _perfect_at < PERFECT_MS


## M117.6: the body's rect squashed for a moment after a perfect reload (wider and shorter, feet
## kept). None under reduce_flashing.
func _squashed(r: Rect2) -> Rect2:
	var a := Time.get_ticks_msec() - _perfect_at
	if mode != &"player" or a < 0 or a >= SQUASH_MS or SaveGame.reduce_flashing():
		return r
	var k := sin(float(a) / SQUASH_MS * PI) * 0.14
	var sz := Vector2(roundf(r.size.x * (1.0 + k)), roundf(r.size.y * (1.0 - k)))
	return Rect2(Vector2(roundf(r.position.x - (sz.x - r.size.x) / 2.0), r.end.y - sz.y), sz)


## M117.6: "PERFECT" over the reload bar's place: it pops in big, settles and rises as it fades.
## Under reduce_flashing it stands still at full size and only fades.
func _draw_perfect(top: float) -> void:
	var a := Time.get_ticks_msec() - _perfect_at
	if a < 0 or a >= PERFECT_MS:
		return
	var calm := SaveGame.reduce_flashing()
	var u := float(a) / PERFECT_MS
	var word := KitArt.tex_of("perfect_pop", func() -> KitBuf: return KitCard.perfect_word())
	var grow := 1.0 if calm or a >= 90 else lerpf(1.5, 1.0, a / 90.0)
	var ws := (word.get_size() * PX * grow).round()
	var rise := 0.0 if calm else roundf(u * 6.0) * PX
	var fade := clampf((1.0 - u) / 0.3, 0.0, 1.0)
	draw_texture_rect(word, Rect2(Vector2(-roundf(ws.x / 2.0), top - ws.y - (KitCard.BAR_H + 2) * PX - rise), ws), false, Color(1, 1, 1, fade))


func _draw_ammo(top: float) -> void:
	var now := Time.get_ticks_msec()
	var calm := SaveGame.reduce_flashing()
	if ammo_kind == _ammo_kind_was and _ammo_was >= 0:
		if ammo < _ammo_was and ammo_frac < 0.0:
			_shot_at = now
		elif ammo > _ammo_was and ammo == ammo_max:
			_full_at = now
	_ammo_was = ammo
	_ammo_kind_was = ammo_kind
	var kind := ammo_kind
	if ammo_frac >= 0.0:
		# Reloading: the bar in the row's place (M117.6; the ring before).
		var window := ammo_to > ammo_from
		var f := ammo_pos if window else ammo_frac
		var from := ammo_from
		var to := ammo_to
		var jam := ammo_jam
		_bar_last = {"kind": kind, "f": f, "from": from, "to": to, "beats": ammo_beats} if window and not jam else {}
		var bar_tex := _bar_tex(kind, f, from, to, jam, ammo_beats if window else [])
		var bs := bar_tex.get_size() * PX
		var stutter := PX * ([1, 0, -1, 0][int(now / 50.0) % 4] as int) if jam and not calm else 0.0
		var origin := Vector2(-roundf(bs.x / 2.0) + stutter, top - bs.y - PX)
		draw_texture_rect(bar_tex, Rect2(origin, bs), false)
		if not calm and now - _bar_flash_at < PERFECT_FLASH_MS:
			draw_rect(Rect2(origin + Vector2(0, PX), bs - Vector2(0, 2.0 * PX)), Color(1, 1, 1, 0.8 * (1.0 - (now - _bar_flash_at) / float(PERFECT_FLASH_MS))))
		return
	if not calm and now - _perfect_at < PERFECT_FLASH_MS and not _bar_last.is_empty():
		# M117.6: the perfect reload ended the reload: its bar stays a moment, flashing white.
		var lt := _bar_tex(String(_bar_last["kind"]), float(_bar_last["f"]), float(_bar_last["from"]), float(_bar_last["to"]), false, _bar_last.get("beats", []))
		var ls := lt.get_size() * PX
		var lo := Vector2(-roundf(ls.x / 2.0), top - ls.y - PX)
		draw_texture_rect(lt, Rect2(lo, ls), false)
		draw_rect(Rect2(lo + Vector2(0, PX), ls - Vector2(0, 2.0 * PX)), Color(1, 1, 1, 0.9 * (1.0 - (now - _perfect_at) / float(PERFECT_FLASH_MS))))
		return
	var a := ammo
	var m := ammo_max
	var h := ammo_hot
	if m > 12:   # M77: a big magazine (the Packet SMG, the Firewall) shows as 12 rounds, each a share
		a = ceili(a * 12.0 / m)
		h = ceili(h * 12.0 / m)
		m = 12
	var row := KitArt.tex_of("ammo|%s|%d|%d|%d" % [kind, a, m, h], func() -> KitBuf: return KitCard.ammo_row(kind, a, m, h))
	var size := row.get_size() * PX
	var pop := -PX if not calm and now - _full_at < 100 else 0.0
	var origin := Vector2(-roundf(size.x / 2.0), top - size.y - PX + pop)
	var blink := not calm and now - _row_flash_at < 300 and int((now - _row_flash_at) / 60.0) % 2 == 0
	draw_texture_rect(row, Rect2(origin, size), false)
	if blink:
		draw_rect(Rect2(origin, size - Vector2(PX, 0)), Color(1, 1, 1, 0.7))
	if not calm and now - _shot_at < 150 and a < m:
		# The round just fired pops off the row.
		var u := (now - _shot_at) / 150.0
		var one := KitArt.tex_of("round|%s" % kind, func() -> KitBuf: return KitCard.round_buf(kind))
		var w := KitCard.round_width(kind) * PX
		var p := origin + Vector2(a * w + roundf(u * 4.0) * PX, -roundf(sin(u * PI) * 5.0) * PX)
		draw_texture_rect(one, Rect2(p, one.get_size() * PX), false, Color(1, 1, 1, 1.0 - u * 0.6))


## The drawn body around the parent's position (world px; the sprite's box, the float left out):
## what a shot should hit.
func body_rect() -> Rect2:
	if hit.has_area():
		return hit
	var size := Vector2(_size()) * px
	return Rect2(Vector2(-roundf(size.x / 2.0), ground - size.y + px), size)


func _draw_ground() -> void:
	var w := _size().x
	if mode == &"player":
		var under := KitArt.shadow_tex(roundi(w * 0.8), maxi(3, roundi(w / 5.0)))
		var us := under.get_size() * PX
		_shadow.draw_texture_rect(under, Rect2(Vector2(-roundf(us.x / 2.0), ground - roundf(us.y / 2.0)), us), false)
		var ring_tex: Texture2D
		if ring == &"cells":
			var v := ring_v
			var on := ring_active
			var kk := tick() % 3
			ring_tex = KitArt.tex_of("cells|%d|%d|%d" % [roundi(v * 5.0), int(on), kk], func() -> KitBuf: return KitCard.cell_ring(v, kk, on))
		elif ring == &"blink":
			var bv := ring_v
			var bk := tick() % 15 if bv >= 1.0 else 0
			ring_tex = KitArt.tex_of("blink|%d|%d" % [int(bv * 44.0), bk], func() -> KitBuf: return KitMods.blink_ring(bv, bk))
		else:
			ring_tex = KitArt.tex_of("ring|%d|%d" % [int(_dash_ready() * 44.0), tick() % 15 if _dash_ready() >= 1.0 else 0],
					func() -> KitBuf: return KitProps.dash_ring(_dash_ready(), tick() % 15))
		if _ring_tag != "" and not SaveGame.reduce_flashing() and Time.get_ticks_msec() - _ring_at < 300:
			var r := 8 + int((Time.get_ticks_msec() - _ring_at) / 300.0 * 14.0)
			var tag := _ring_tag
			var burst := KitArt.tex_of("tagring|%s|%d" % [tag, r], func() -> KitBuf: return KitCard.tag_ring(tag, r))
			var bs := burst.get_size() * PX
			_shadow.draw_texture_rect(burst, Rect2(Vector2(-roundf(bs.x / 2.0), ground - roundf(bs.y / 2.0)), bs), false)
		var rs := ring_tex.get_size() * PX
		_shadow.draw_texture_rect(ring_tex, Rect2(Vector2(-roundf(rs.x / 2.0), ground - roundf(rs.y / 2.0) - PX), rs), false)
		_draw_ring_cue(Vector2(-roundf(rs.x / 2.0), ground - roundf(rs.y / 2.0) - PX), rs)   # Polish (owner 2026-12-15)
		if shield:
			# M75 (Flask overclocked): a dotted violet ring round the whole body; it turns (still
			# under reduce_flashing).
			var turn := 0 if SaveGame.reduce_flashing() else tick() % 4
			var sh := KitArt.tex_of("flask_shield|%d" % turn, func() -> KitBuf: return KitMods2.shield_ring(turn))
			var sz := sh.get_size() * PX
			_shadow.draw_texture_rect(sh, Rect2(Vector2(-roundf(sz.x / 2.0), ground - sz.y + 3.0 * PX), sz), false)
		return
	if mode == &"enemy" and get_parent().get(&"kit_flat") == true:
		return   # M112a: a hole in the floor (the NULL) casts no shadow
	var sw := roundi(w * 0.8) if mode == &"enemy" else w
	var sh := maxi(3, roundi(w / 5.0)) if mode == &"enemy" else 3
	var tex := KitArt.shadow_tex(sw, sh)
	var size := tex.get_size() * px
	_shadow.draw_texture_rect(tex, Rect2(Vector2(-roundf(size.x / 2.0), ground - roundf(size.y / 2.0)), size), false)
