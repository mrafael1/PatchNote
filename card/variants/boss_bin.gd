extends VariantBoss
## M164 THE BIN (mockup v61): RECYCLE BIN's boss, the bin itself. It stays where it stands.
## THROW: rubbish lands on five marked rings round the player (SkyStrike); one landing brings
## enemies (two TEMPs or a CRUMPLE, while fewer than Tuning.bin_boss_adds stand). An add killed
## leaves a file, as in the stage: walk over it to shred it (bits). PULL (when a file waits):
## green lines to the files for the tell, then it swallows them: Tuning.bin_boss_heal HP back a
## file. Shredding is how you stop it healing. Phase 2 adds LID: its lid slams shut for
## bin_boss_lid seconds (nothing lands on it) while what it holds comes out (TEMPs, a CRUMPLE,
## rings of shots), then it opens again.

const THROW := &"throw"
const PULL := &"pull"
const LID := &"lid"
const SPOTS := [Vector2.ZERO, Vector2(120, 45), Vector2(-100, 90), Vector2(65, -120), Vector2(-130, -65)]

var files: Array[Vector2] = []         ## the deleted files on the floor
var shreds: Array[Dictionary] = []     ## {at, t}: strips fading where a file was shredded
var swallowed := 0                     ## files it ate (tests)
var shredded := 0                      ## files the player shredded (tests)
var throws := 0
var _later: Array = []                 ## [[seconds left, at, id]]: adds a landing brings
var _lid := 0.0
var _lid_ring := 0.0


func _init() -> void:
	card_look = "thebin"
	kit_ground = 120.0
	kit_hit = Rect2(-84, -96, 168, 216)
	touch = Vector2(84, 96)


func sound_of(what: StringName) -> String:
	return "bugs" if what == THROW else "corrupt" if what == PULL else "charge"


func _hp() -> float:
	return Tuning.bin_boss_hp


func _cycle() -> Array[StringName]:
	var one: Array[StringName] = [THROW, THROW, PULL]
	var two: Array[StringName] = [LID, THROW, PULL, THROW]
	return one if phase == 1 else two


func _can(what: StringName) -> bool:
	return what != PULL or not files.is_empty()


func _tell_s(what: StringName) -> float:
	return Tuning.bin_boss_pull_tell if what == PULL else super(what)


func adds() -> int:
	var n := 0
	for e in get_tree().get_nodes_in_group(&"enemy"):
		if e != self and not e.is_queued_for_deletion():
			n += 1
	return n


func _begin(what: StringName, to_player: Vector2) -> void:
	if what == THROW:
		throws += 1
		var p := global_position + to_player
		var t := _tell_s(what) * RunState.rules.enemy_pause_mult
		for i in SPOTS.size():
			var at := HeapFoe.inside(p + (SPOTS[i] as Vector2).rotated(deg_to_rad(37.0 * throws)), 30.0)
			SkyStrike.at(get_parent(), at, Tuning.bin_boss_throw_r, t, "red")
			if i == 1 and adds() < Tuning.bin_boss_adds:
				_later.append([t, at, "crumple" if throws % 3 == 0 else "temp1"])
				if throws % 3 != 0:
					_later.append([t, HeapFoe.inside(at + Vector2(34, 0)), "temp1"])


func _fire(what: StringName) -> void:
	match what:
		PULL:
			var hp := health.max_hp()
			for f in files:
				swallowed += 1
				if hp > 0.0:
					health.hp_ratio = minf(1.0, health.hp_ratio + Tuning.bin_boss_heal / hp)
				if not SaveGame.reduce_flashing():
					KitFx.ring(get_parent(), f, 8, "lime")
			files.clear()
		LID:
			shut = true
			look("thebin_shut")
			_lid = Tuning.bin_boss_lid
			_lid_ring = 0.1
			for i in 4:
				var at := HeapFoe.inside(global_position + Vector2(-150 + 100 * i, 150), 30.0)
				if adds() + i < Tuning.bin_boss_adds + 2:
					_add("crumple" if i == 3 else "temp1", at)


func _add(id: String, at: Vector2) -> void:
	var foe := VariantFoes.spawn(id, at) as Node2D
	if foe == null:
		return
	foe.set_meta(EnemyCommon.SLEEP_META, RunState.game_time + 0.4)
	var hp := Component.find(foe, Health) as Health
	if hp != null:
		hp.died.connect(func(_info: DamageInfo) -> void:
			if is_instance_valid(self) and not dead and files.size() < Tuning.bin_files_max and is_instance_valid(foe):
				files.append(HeapFoe.inside(foe.global_position, 20.0)))


func _tick(delta: float, player: Node2D, _to_player: Vector2) -> void:
	for l: Array in _later.duplicate():
		l[0] = float(l[0]) - delta
		if float(l[0]) <= 0.0:
			_later.erase(l)
			_add(String(l[2]), l[1])
	for s in shreds:
		s["t"] = float(s["t"]) - delta
	shreds = shreds.filter(func(s: Dictionary) -> bool: return float(s["t"]) > 0.0)
	var body := player_body()
	if body != null:
		var i := files.size() - 1
		while i >= 0:
			if body.global_position.distance_to(files[i]) <= Tuning.bin_shred_reach:
				shredded += 1
				shreds.append({"at": files[i], "t": 1.5})
				var g := KernelFoe.game_of()
				if g != null:
					g.drop_bits(files[i], Tuning.bin_shred_bits, 18.0)
				files.remove_at(i)
			i -= 1
	if shut:
		_lid -= delta
		_lid_ring -= delta
		if _lid_ring <= 0.0:
			_lid_ring = 1.0
			ring_shots(Tuning.bin_boss_ring, 2, 2, _lid, Tuning.card_boss_bullet_speed * 0.85)
		if _lid <= 0.0:
			shut = false
			look("thebin")
	if player == null:
		return


func _draw_marks(on: CanvasItem) -> void:
	var page := KitArt.tex_of("bin_file", func() -> KitBuf: return KitBin.file())
	var strip := KitArt.tex_of("bin_strips", func() -> KitBuf: return KitBin.strips())
	for s in shreds:
		var at: Vector2 = s["at"]
		on.draw_texture_rect(strip, Rect2((at / PX).floor() * PX - Vector2(6.0, 4.0) * PX, strip.get_size() * PX), false, Color(1, 1, 1, clampf(float(s["t"]), 0.0, 1.0)))
	var pulling := tell_on and doing == PULL
	for f in files:
		if pulling:
			# The tell: a dotted lime line from the file to the bin, filling as the tell runs.
			var n := int(f.distance_to(global_position) / (2.0 * PX))
			for k in int(n * tell_u()):
				if k % 2 == 0:
					var at := (f.lerp(global_position, float(k) / float(maxi(n, 1))) / PX).floor() * PX
					on.draw_rect(Rect2(at, Vector2(PX, PX) * 2.0), KitArt.c("lime", 3))
		on.draw_texture_rect(page, Rect2((f / PX).floor() * PX - Vector2(5.0, 12.0) * PX, page.get_size() * PX), false)


func card_tells() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for s in get_tree().get_nodes_in_group(&"sky_strike"):
		out.append({"kind": "zone", "attack": THROW, "at": (s as Node2D).global_position, "r": float(s.get(&"r"))})
	return out
