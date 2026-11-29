class_name Tape
extends Resource
## M61 (PLAN v10 0.10.3, "Choice cards and tapes"): a recorded bot run, the preview a choice card
## plays. Data only (no image file): tools/record_tape.gd writes it into campaign/tapes/<id>.tres
## from a seeded, invincible bot run, sampling the live entities at `rate` frames a second.
## TapePlayer draws it with a look's own drawing code (the flat rects, or the Pixel sprites).
## A tape is illustration: nothing reads it in the sim, and reading it draws no RNG.
##
## A frame is `cams[f]` (the camera's centre, world px) and the entity records from
## `offsets[f]` to `offsets[f + 1]` in `data`, STRIDE floats each: kind index, x, y (world
## px), rotation (radians), flash (1: the body's hit flash is on). `kinds[k]` is the sprite id
## the look draws (Skins.id_for at record time: player, chaser, shot_dot_player, gem...),
## `sizes[k]` and `colors[k]` the flat look's rect for it (the RectVisual's own, as recorded).

const DIR := "res://campaign/tapes/"
const STRIDE := 5
## M62b (the HUD cards): a tape may also hold the HUD's reading per frame, `vitals[f *
## VITALS_STRIDE]`: hp, max hp, the dash's cooldown done (0..1; -1: no dash), dash ready (1/0),
## the count left (-1: none). Empty on a tape recorded without it (the HUD overlay then draws no
## vitals). Additive: the older tapes load as they were.
const VITALS_STRIDE := 5

@export var id: StringName
## What it was recorded from ("s1_04_level seed 3, 2.0-8.0 s"), for the curious.
@export var source := ""
@export var rate := 10.0
## The game view the camera showed (the 2D rect, px).
@export var view := Vector2(1280, 720)
@export var tile := 48.0
@export var bounds := Rect2()
@export var blocks: Array[Rect2] = []
@export var kinds: PackedStringArray = []
@export var sizes: PackedVector2Array = []
@export var colors: PackedColorArray = []
@export var cams: PackedVector2Array = []
@export var offsets: PackedInt32Array = []
@export var data: PackedFloat32Array = []
## M62b: the HUD's reading per frame (VITALS_STRIDE floats each), or empty.
@export var vitals: PackedFloat32Array = []
## M63a (PLAN v10 0.10.2 G1, the genre cards): a genre tape also holds the genre's own UI, so its
## moments read over the bodies (TapePlayer draws them). `genre` names the path (&"arsenal",
## &"auto", &"survival"; &"": none). `meters[f * METER_STRIDE]` is its gauge per frame: Arcade the
## kills toward the next pack, the pack size, the packs stacked; Auto the level, the XP toward the
## next one; Survival the revolver's rounds left, its cylinder, the reload's fill (-1: not
## reloading), or, holding a found gun, its ammo left, minus its full ammo, -1. `moment_frames[i]` / `moment_kinds[i]` / `moment_texts[i]` are its UI moments (a
## kind of MOMENTS, from that frame on): a pack opened (its cards' names, "|"-joined), a level-up
## (its choices), a fuse or an evolve (the weapon made), a reload, a pickup (its kind). Additive:
## the older tapes load as they were (no genre, nothing drawn over them).
const METER_STRIDE := 3
const MOMENTS: Array[StringName] = [&"pack", &"level", &"fuse", &"evolve", &"reload", &"pickup"]
const GENRES: Array[StringName] = [&"", &"arsenal", &"auto", &"survival"]
@export var genre: StringName = &""
@export var meters: PackedFloat32Array = []
@export var moment_frames: PackedInt32Array = []
@export var moment_kinds: PackedStringArray = []
@export var moment_texts: PackedStringArray = []


func frame_count() -> int:
	return cams.size()


## Seconds of play the tape holds.
func length() -> float:
	return frame_count() / maxf(rate, 0.001)


## The frame shown `t` seconds in (looping).
func frame_at(t: float) -> int:
	var n := frame_count()
	if n <= 0:
		return -1
	return posmod(floori(t * rate), n)


## Frame f's entities: [{kind: StringName, pos: Vector2, rot: float, flash: bool}, ...].
func entities(f: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if f < 0 or f + 1 >= offsets.size():
		return out
	var i := offsets[f]
	while i + STRIDE <= offsets[f + 1]:
		var k := int(data[i])
		out.append({"kind": StringName(kinds[k]) if k >= 0 and k < kinds.size() else &"",
				"k": k, "pos": Vector2(data[i + 1], data[i + 2]), "rot": data[i + 3], "flash": data[i + 4] > 0.5})
		i += STRIDE
	return out


## M62b: frame f's HUD reading, as RailState gives it (hp, dash, count), or {} when the tape has
## none. The HUD overlay (HudKit over a TapePlayer) draws it.
func vitals_at(f: int) -> Dictionary:
	if not has_vitals() or f < 0 or f >= frame_count():
		return {}
	var i := f * VITALS_STRIDE
	var dash := vitals[i + 2]
	var count := vitals[i + 4]
	return {"hp": {"on": true, "hp": int(vitals[i]), "max": int(vitals[i + 1])},
			"dash": {"on": dash >= 0.0, "frac": maxf(0.0, dash), "ready": vitals[i + 3] > 0.5},
			"count": {"on": count >= 0.0, "kind": &"bugs", "n": int(count)}, "path": {}}


func has_vitals() -> bool:
	return not vitals.is_empty()


## M63a: frame f's genre gauge (METER_STRIDE floats), or empty when the tape has none.
func meter_at(f: int) -> PackedFloat32Array:
	if meters.is_empty() or f < 0 or f >= frame_count():
		return PackedFloat32Array()
	return meters.slice(f * METER_STRIDE, f * METER_STRIDE + METER_STRIDE)


## M63a: the moments showing at frame f, each {kind, text, age (frames since it began)}: those that
## began at most `span` frames before f (newest last). Pure data: TapePlayer draws them.
func moments_at(f: int, span: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for i in moment_frames.size():
		var age := f - moment_frames[i]
		if age >= 0 and age < span:
			out.append({"kind": StringName(moment_kinds[i]), "text": moment_texts[i], "age": age})
	return out


## M63a: how many moments of `kind` the tape holds.
func moment_count(kind: StringName) -> int:
	var n := 0
	for k in moment_kinds:
		if StringName(k) == kind:
			n += 1
	return n


## What is wrong with this tape (empty = it loads and plays).
func problems() -> Array[String]:
	var out: Array[String] = []
	var where := "tape %s" % id
	if id == &"":
		out.append("a tape has no id")
	if rate <= 0.0:
		out.append("%s: rate %.2f" % [where, rate])
	if frame_count() == 0:
		out.append("%s: no frames" % where)
	if offsets.size() != frame_count() + 1:
		out.append("%s: %d offsets for %d frames" % [where, offsets.size(), frame_count()])
	elif offsets[offsets.size() - 1] != data.size():
		out.append("%s: the last offset %d is not the data's size %d" % [where, offsets[offsets.size() - 1], data.size()])
	if sizes.size() != kinds.size() or colors.size() != kinds.size():
		out.append("%s: %d kinds, %d sizes, %d colours" % [where, kinds.size(), sizes.size(), colors.size()])
	if data.size() % STRIDE != 0:
		out.append("%s: data is not whole records" % where)
	for j in range(0, data.size() - STRIDE + 1, STRIDE):
		var k := int(data[j])
		if k < 0 or k >= kinds.size():
			out.append("%s: record %d names kind %d of %d" % [where, j / STRIDE, k, kinds.size()])
			break
	if not kinds.has("player"):
		out.append("%s: no player" % where)
	if has_vitals() and vitals.size() != frame_count() * VITALS_STRIDE:
		out.append("%s: %d vitals floats for %d frames" % [where, vitals.size(), frame_count()])
	# M63a: the genre's gauge and moments.
	if not genre in GENRES:
		out.append("%s: unknown genre %s (%s)" % [where, genre, GENRES])
	if not meters.is_empty() and meters.size() != frame_count() * METER_STRIDE:
		out.append("%s: %d meter floats for %d frames" % [where, meters.size(), frame_count()])
	if not meters.is_empty() and genre == &"":
		out.append("%s: a gauge needs a genre" % where)
	if moment_kinds.size() != moment_frames.size() or moment_texts.size() != moment_frames.size():
		out.append("%s: %d moment frames, %d kinds, %d texts" % [where, moment_frames.size(),
				moment_kinds.size(), moment_texts.size()])
	else:
		for i in moment_frames.size():
			if not StringName(moment_kinds[i]) in MOMENTS:
				out.append("%s: moment %d has an unknown kind %s" % [where, i, moment_kinds[i]])
			if moment_frames[i] < 0 or moment_frames[i] >= frame_count():
				out.append("%s: moment %d is at frame %d of %d" % [where, i, moment_frames[i], frame_count()])
	return out


static func named(tape_id: StringName) -> Tape:
	if tape_id == &"":
		return null
	var path := DIR + "%s.tres" % tape_id
	return load(path) as Tape if ResourceLoader.exists(path) else null


## Every tape on disk, sorted by id.
static func all() -> Array[Tape]:
	var out: Array[Tape] = []
	if not DirAccess.dir_exists_absolute(DIR):
		return out
	var names := Array(ResourceLoader.list_directory(DIR))
	names.sort()
	for entry: String in names:
		if entry.ends_with(".tres"):
			var t := load(DIR + entry) as Tape
			if t != null:
				out.append(t)
	return out
