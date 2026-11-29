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
