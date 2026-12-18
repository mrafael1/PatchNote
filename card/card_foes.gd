class_name CardFoes
extends RefCounted
## M71a (PLAN 0.16): the six common enemies of the Game Card run, each an existing behaviour
## under a new look:
##   beetle -> the chaser (runs at you, hurts on contact)
##   worm   -> the lancer (telegraphs a line, then lunges along it)
##   trojan -> the tank (slow, tough)
##   glitch -> the splitter variant of the chaser (breaks into two small ones)
##   spy    -> the shooter (keeps its distance, telegraphs each aimed shot)
##   bomb   -> the bomber (lights its fuse close to you, then blows)
## Nothing here is a new behaviour: the scenes, their Tuning and their hit rules are untouched.

const IDS: Array[String] = ["beetle", "worm", "trojan", "glitch", "spy", "bomb"]
const BASE := {"beetle": &"chaser", "worm": &"lancer", "trojan": &"tank", "glitch": &"chaser", "spy": &"shooter", "bomb": &"bomber"}
const SPLITTER := &"splitter"
## M71c: the virus elite (a walker with a bullet ring, card/card_elite.gd) and the stage's boss
## (card/card_boss.gd). Not common enemies: IDS stays the six.
const ELITE_SCENE := preload("res://card/elite.tscn")
const BOSS_SCENE := preload("res://card/boss.tscn")
## Enemies also stop at the doors (a plug the player and the shots pass): this body layer.
const PLUG_LAYER := 1 << 5
## M112b (owner review 2026-12-10, "elite pairs in stage 7"): the earlier stages' elites that may
## stand beside THE LINTER in stage 6's elite room (SourcePlan draws one into the room's spawn
## list). THE THROTTLER is not one: its HEAT PULSE needs its four floor fans baked into the room,
## and standing by a fan is what THE LINTER's first rule forbids. A pair elite carries no key card
## (NO_KEY; its sprite's card is greyed: "nokey_<look>").
const PAIR_ELITES: Array[String] = ["warden", "keylogger", "mitm"]
## M162: a Rect2 meta on an enemy shot: it passes walls and ends outside the rect (entities/projectile.gd).
const NOCLIP := &"noclip"
const NO_KEY := &"card_no_key"
## M84 (PLAN 0.18, Normal): a common enemy of a crowded room carries its share of the room's bits
## (a float, base commons / all commons); CardGame pays per_kill times it, the fractions carried.
const SHARE := &"card_bits_share"
## M85 (owner playtest of M84: the extras beside their originals read as cloned pairs): a crowd's
## extra is spread over the room (spread_spot), no longer on the first free tile beside its original.
## No tile closer than this (euclidean, in tiles) to a door's front: the player comes in there.
const DOOR_CLEAR := 6.0


## M84: how many enemies `mult` adds to `n` commons (rounded half away from zero; 0 when mult <= 1).
static func extra_for(n: int, mult: float) -> int:
	return maxi(0, roundi(n * (mult - 1.0)))


## M84 (Normal): the extra spawns a fight room gets on top of its own, [[id, col, row]], for the
## difficulty's RunState.rules.enemy_count_mult. Each copies one of the room's common enemies
## (CardFoes.IDS: never an elite, a boss or a stage 2-3 kind with its own placement rules), in
## spawn order. M85: it stands on the floor tile spread_spot gives (away from the doors, from its
## original and from every other enemy). No draw: the same room gives the same extras. [] on Easy
## (mult 1.0), in a cleared room and in the boss's.
static func crowd(room: StageRoom, mult: float) -> Array:
	var out: Array = []
	if mult <= 1.0 or room == null or room.cleared or room.kind == StageRoom.BOSS:
		return out
	var commons: Array = []
	var taken: Array[Vector2i] = []
	for s: Array in room.spawns:
		taken.append(Vector2i(int(s[1]), int(s[2])))
		if String(s[0]) in IDS:
			commons.append(s)
	if not room.loose.is_empty():
		taken.append(Vector2i(int(room.loose.get("col", -1)), int(room.loose.get("row", -1))))
	if commons.is_empty():
		return out
	for i in extra_for(commons.size(), mult):
		var src: Array = commons[i % commons.size()]
		var c := spread_spot(room, Vector2i(int(src[1]), int(src[2])), taken)
		if c.x < 0:
			continue
		taken.append(c)
		out.append([String(src[0]), c.x, c.y])
	return out


## M85: where the extra copying the enemy at `from` stands (tiles; (-1, -1): no room left). Every
## floor tile where stage 1's own spawns may stand (off the blocks and their rim, DOOR_CLEAR from
## every door's front, the player's way in) is scored by its gap: its Manhattan distance to the
## nearest enemy already placed (`taken`), capped at Tuning.card_crowd_gap. The highest gap wins,
## then the tile nearest `from` (the extra keeps to its original's part of the room), then the
## first in reading order. Never a tile touching another enemy (a diagonal neighbour included).
## No draw.
static func spread_spot(room: StageRoom, from: Vector2i, taken: Array[Vector2i]) -> Vector2i:
	var best := Vector2i(-1, -1)
	var best_gap := -1
	var best_d := 1 << 20
	var cap := maxi(2, Tuning.card_crowd_gap)
	var fronts := door_fronts(room)
	for row in range(4, StageRoom.rows - 3):
		for col in range(3, StageRoom.cols - 3):
			var c := Vector2i(col, row)
			if not _open(room, c, fronts):
				continue
			var gap := cap
			var touching := false
			for t in taken:
				gap = mini(gap, absi(t.x - c.x) + absi(t.y - c.y))
				if absi(t.x - c.x) <= 1 and absi(t.y - c.y) <= 1:
					touching = true
					break
			if touching:
				continue
			var d := absi(from.x - c.x) + absi(from.y - c.y)
			if gap > best_gap or (gap == best_gap and d < best_d):
				best = c
				best_gap = gap
				best_d = d
	return best


## M85: the tile in front of each of the room's doors (the boss room's and the key stage's way out
## too): where the player stands as they come in.
static func door_fronts(room: StageRoom) -> Array[Vector2i]:
	var all := {"n": Vector2i(StageRoom.door_col(), 2), "s": Vector2i(StageRoom.door_col(), StageRoom.rows - 2),
		"w": Vector2i(1, StageRoom.door_row()), "e": Vector2i(StageRoom.cols - 2, StageRoom.door_row())}
	var out: Array[Vector2i] = []
	for side: String in room.sides():
		out.append(all[side])
	return out


## M85: a tile an extra may stand on: on the floor, off every block and its one-tile rim, clear of
## the doors.
static func _open(room: StageRoom, c: Vector2i, fronts: Array[Vector2i]) -> bool:
	if not _floor(room, c):
		return false
	for b: Array in room.blocks:
		if Rect2i(int(b[0]) - 1, int(b[1]) - 1, int(b[2]) + 2, int(b[3]) + 2).has_point(c):
			return false
	for f in fronts:
		if Vector2(c - f).length() < DOOR_CLEAR:
			return false
	return true


## M84: the bits share of a common enemy in a room whose `commons` get `extras` more (1.0: none).
static func share_of(commons: int, extras: int) -> float:
	if extras <= 0 or commons <= 0:
		return 1.0
	return float(commons) / float(commons + extras)


## The room's common enemies (CardFoes.IDS) in its own spawn list.
static func commons_in(room: StageRoom) -> int:
	var n := 0
	for s: Array in room.spawns:
		if String(s[0]) in IDS:
			n += 1
	return n


static func _floor(room: StageRoom, c: Vector2i) -> bool:
	if c.x < 2 or c.x > StageRoom.cols - 3 or c.y < 3 or c.y > StageRoom.rows - 3:
		return false
	for b: Array in room.blocks:
		if Rect2i(b[0], b[1], b[2], b[3]).has_point(c):
			return false
	return true


## Spawns one enemy of the stage's id at a world point (through RunState.spawn, under the caps).
## M79a: stage 2's kinds (HeapFoes); `stage_no` 2 gives stage 1's kinds Tuning.card_s2_hp HP.
static func spawn(id: String, at: Vector2, stage_no := 1, variant := "") -> Node:
	if id in PAIR_ELITES:
		return pair_elite(id, at)
	if id == KitStage.ELITE:
		if VariantElites.has(variant):
			return VariantElites.spawn(variant, at)   # M162 (mockup v61): an M159 stage's own elite
		if stage_no == 2:
			return HeapFoes.spawn("warden", at)   # M79b: stage 2's elite
		if stage_no == 3:
			return KernelFoes.spawn("keylogger", at)   # M81b: stage 3's elite
		if stage_no == 4:
			return RasterFoes.spawn("throttler", at)   # M110b: stage 4's elite, THE THROTTLER
		if stage_no == 5:
			return NetworkFoes.spawn("mitm", at)   # M111b: stage 5's elite, MAN-IN-THE-MIDDLE
		if stage_no == 6:
			return SourceFoes.spawn("linter", at)   # M112b: stage 6's elite, THE LINTER
		# M120: the KEY STAGE's and THE BOARD's epic holds the spot it spawns on (its room's centre).
		var elite_params := {&"from_spawner": true}
		if epic_anchored(stage_no):
			elite_params[&"anchor_at"] = at
		return RunState.spawn(ELITE_SCENE, at, elite_params)
	if id == "installer":
		return InstallerBoss.spawn(at)   # M117: the tutorial's mini-boss
	if id == "boss":
		if VariantBosses.has(variant):
			return VariantBosses.spawn(variant, at)   # M164 (mockup v61): an M159 stage's own boss
		if stage_no == 2:
			return HeapFoes.spawn("defrag", at)   # M79b: stage 2's boss
		if stage_no == 3:
			return KernelFoes.spawn("root", at)   # M81b: stage 3's boss (M110b: a mid-run boss)
		if stage_no == 4:
			return RasterFoes.spawn("vsync", at)   # M110b: stage 4's boss, VSYNC.SYS
		if stage_no == 5:
			return NetworkFoes.spawn("ddos", at)   # M111b: stage 5's boss, DDOS.EXE
		if stage_no == 6:
			return SourceFoes.spawn("compiler", at)   # M112b: stage 6's boss, THE COMPILER
		return RunState.spawn(BOSS_SCENE, at, {&"from_spawner": true})
	id = VariantFoes.swap(variant, id)   # M163: a variant stage's own two kinds stand in for some of its slot's
	var ramp := 1.0 if id == "trojan" else common_hp(stage_no)   # M103: every common enemy, by stage (M103.1 owner: not the trojan, it had plenty)
	if VariantFoes.has(id):
		return VariantFoes.spawn(id, at, {&"hp_mult": ramp})   # M163 (mockup v61)
	if SourceFoes.has(id):
		# M112a: stage 6's kinds. A DEPRECATED is a stage 1 kind with the stage's HP (SourceFoes.deprecated);
		# the TODO's wireframe and the loop's bugs keep their own HP (their scripts say).
		if id == SourceFoes.DEPRECATED:
			return SourceFoes.deprecated(at, stage_no)
		return SourceFoes.spawn(id, at, {&"hp_mult": ramp})
	if NetworkFoes.has(id):
		# M111a: stage 5's kinds. The PING is a shot with HP: it keeps Tuning.network_ping_hp as it is.
		if stage_no == 6 and id != "ping":
			return NetworkFoes.spawn(id, at, {&"hp_mult": Tuning.card_s6_hp_network * ramp})   # M112a: stage 5's kinds in stage 6
		return NetworkFoes.spawn(id, at, {&"hp_mult": 1.0 if id == "ping" else ramp})
	if RasterFoes.has(id):
		if stage_no == 6:
			return RasterFoes.spawn(id, at, {&"hp_mult": Tuning.card_s6_hp_raster * ramp})   # M112a: stage 4's kinds in stage 6
		if stage_no == 5:
			return RasterFoes.spawn(id, at, {&"hp_mult": Tuning.card_s5_hp_raster * ramp})   # M111a: stage 4's kinds in stage 5
		return RasterFoes.spawn(id, at, {&"hp_mult": ramp})   # M110a: stage 4's kinds
	if KernelFoes.has(id):
		if stage_no == 6:
			return KernelFoes.spawn(id, at, {&"hp_mult": Tuning.card_s6_hp_kernel * ramp})   # M112a: stage 3's kinds in stage 6
		if stage_no == 5:
			return KernelFoes.spawn(id, at, {&"hp_mult": Tuning.card_s5_hp_kernel * ramp})   # M111a: stage 3's kinds in stage 5
		if stage_no == 4:
			return KernelFoes.spawn(id, at, {&"hp_mult": Tuning.card_s4_hp_kernel * ramp})   # M110a: stage 3's kinds in stage 4
		return KernelFoes.spawn(id, at, {&"hp_mult": ramp})   # M81a: stage 3's kinds
	if HeapFoes.has(id):
		if stage_no == 6:
			return HeapFoes.spawn(id, at, {&"hp_mult": Tuning.card_s6_hp_heap * ramp})   # M112a: stage 2's kinds in stage 6
		if stage_no == 5:
			return HeapFoes.spawn(id, at, {&"hp_mult": Tuning.card_s5_hp_heap * ramp})   # M111a: stage 2's kinds in stage 5
		if stage_no == 4:
			return HeapFoes.spawn(id, at, {&"hp_mult": Tuning.card_s4_hp_heap * ramp})   # M110a: stage 2's kinds in stage 4
		if stage_no == 3:
			return HeapFoes.spawn(id, at, {&"hp_mult": Tuning.card_s3_hp_heap * ramp})   # M81a: stage 2's kinds in stage 3
		return HeapFoes.spawn(id, at, {&"hp_mult": ramp})
	if not BASE.has(id):
		return null
	var kind_hp := Tuning.card_s6_hp if stage_no == 6 else Tuning.card_s5_hp if stage_no == 5 else Tuning.card_s4_hp if stage_no == 4 else Tuning.card_s3_hp if stage_no == 3 else Tuning.card_s2_hp if stage_no == 2 else 1.0
	if id == "glitch":
		# M102.1: the glitch takes the stage's HP as the other stage 1 kinds do (it skipped it).
		var gp := Spawner.variant_params(EnemyDB.variant(SPLITTER))
		gp[&"hp_mult"] = float(gp[&"hp_mult"]) * kind_hp * ramp
		return RunState.spawn(Spawner.SCENES[BASE[id]], at, gp)
	var params := {&"from_spawner": true, &"hp_mult": kind_hp * ramp}
	if id == "beetle":
		params[&"hp_mult"] = kind_hp * ramp * Tuning.card_beetle_hp   # M120: the Ladybug's base HP
	elif id == "spy":
		params[&"can_run"] = ranged_runs(stage_no)   # M120: no evasive run in shown STAGE 1-2
	return RunState.spawn(Spawner.SCENES[BASE[id]], at, params)


## M120 (owner balance pass 2026-12-13): a ranged enemy (the spy, the pointer) runs from a player who
## closes in (card_run_*) only from stage_no Tuning.card_ranged_run_stage on: never in the KEY STAGE
## or THE BOARD (shown STAGE 1-2), so their shots come from where they stood.
static func ranged_runs(stage_no: int) -> bool:
	return stage_no >= Tuning.card_ranged_run_stage


## M120: what every ranged common's attack cooldown is multiplied by (all stages; the tells keep
## their length).
static func ranged_cd() -> float:
	return Tuning.card_ranged_cd_mult


## M120 (owner 2026-12-13: "epic from stage 1 & 2 should stay in the center of their room"): true
## when stage `stage_no`'s virus elite spawns on its room's centre and holds it (card_elite.gd anchor_at).
static func epic_anchored(stage_no: int) -> bool:
	return stage_no <= Tuning.card_epic_anchor_stage


## M112b: an earlier stage's elite as it stands beside THE LINTER: its own HP times
## Tuning.source_pair_hp, no key card (the run reads NO_KEY), its key card greyed out.
static func pair_elite(id: String, at: Vector2) -> Node:
	var params := {&"hp_mult": Tuning.source_pair_hp}
	if id == "keylogger":
		# Its own numbers (Tuning.kernel_keylogger_*). In stage 3 the kernel kinds read the
		# chaser's instead (their _init never reaches KernelFoe's: see PLAN "Still open").
		params[&"tune_root"] = "kernel"
	var foe: Node = HeapFoes.spawn(id, at, params) if id == "warden" else (KernelFoes.spawn(id, at, params) if id == "keylogger" else NetworkFoes.spawn(id, at, params))
	if foe != null:
		foe.set_meta(NO_KEY, true)
		foe.set_meta(&"card_look", "nokey_" + look_of(foe))
	return foe


## M103 (owner 2026-12-09: "monsters die too fast", the later stages too easy): a common enemy's
## HP times Tuning.card_hp_all, then times its stage's Tuning.card_stage_hp (inside numbers 0-3;
## the KEY STAGE and THE BOARD's first rooms stay gentle). Elites, bosses and the trojan (M103.1,
## owner: "it already had plenty") keep their own HP.
static func common_hp(stage_no: int) -> float:
	var ramp: Array[float] = Tuning.card_stage_hp
	return Tuning.card_hp_all * ramp[clampi(stage_no, 0, ramp.size() - 1)]


## M110a (owner 2026-12-10: "enemy shots faster by stage"): what every enemy shot's travel speed
## is multiplied by in stage `stage_no` (Tuning.card_shot_speed; exactly 1.0 up to THE KERNEL, the
## last value past the list). CardGame._on_shot applies it as the shot is fired.
static func shot_speed(stage_no: int) -> float:
	var by: Array[float] = Tuning.card_shot_speed
	return by[clampi(stage_no, 0, by.size() - 1)] if not by.is_empty() else 1.0


## The look an enemy body wears (the kit's sprite name).
static func look_of(enemy: Node) -> String:
	if enemy.has_meta(&"card_look"):
		return String(enemy.get_meta(&"card_look"))   # M112a: a DEPRECATED stage 1 kind ("dep_beetle", ...)
	if enemy.get(&"card_look") != null:
		return String(enemy.get(&"card_look"))   # M71c: the elite, the boss
	if enemy.get(&"archetype") == null:
		return "spy"
	match StringName(enemy.get(&"archetype")):
		&"tank":
			return "trojan"
		&"bomber":
			return "bomb"
		&"lancer":
			return "worm"
	if StringName(enemy.get(&"variant")) == SPLITTER or int(enemy.get(&"generation")) > 0:
		return "glitch"
	return "beetle"


## M149: the meta a boss's shot carries (`heavy` below): KitActor draws it as the big orb. A look
## only: nothing reads it for play.
const HEAVY := &"card_heavy"


## M71c: one enemy bullet from `from` along `dir` (the shooter's projectile, through RunState.spawn
## and under its caps), `out` px ahead of the point. Returns it (null at the cap). M149: `heavy` (a
## boss's slow ring) marks it HEAVY for its look; its play is the same.
static func shoot(from: Vector2, dir: Vector2, speed: float, out := 0.0, heavy := false) -> Node:
	if dir == Vector2.ZERO:
		return null
	var aim := dir.normalized()
	var shot := RunState.spawn(Shooter.PROJECTILE, from + aim * out, {&"kind": &"enemy_projectile", &"faction": &"enemy",
		&"velocity": aim * speed, &"damage": 1.0})
	if shot != null:
		if heavy:
			shot.set_meta(HEAVY, true)
		EventBus.projectile_fired.emit(shot)
	return shot
