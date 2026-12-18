class_name BinRestore
extends Node2D
## M159d RESTORE (mockup v60, owner 2026-12-18): RECYCLE BIN's hazard. In a RECYCLE BIN stage's
## normal fight a common enemy killed leaves its deleted file where it fell (a page with a red cross;
## at most Tuning.bin_files_max at once). A lime ring fills round it over Tuning.bin_restore_s; when it
## closes the enemy comes back there (the same kind, a moment asleep), and a restored enemy leaves no
## file. Walk over a file first to shred it: it drops Tuning.bin_shred_bits bits. The room is not
## clear while a file waits (CardGame._physics_process asks pending()).
## No draws: the kind comes from the spawn's id (CardGame sets it), the respawn goes through
## CardFoes.spawn as the room's own did. The game makes one for a RECYCLE BIN stage
## (CardGame._swap_in), shows it each room (enter) and passes it the kills (on_kill).

const PX := 3.0
const ID_META := &"bin_id"            ## the spawn's id, set by CardGame on a RECYCLE BIN stage's spawns
const RESTORED := &"bin_restored"     ## a restored enemy (it leaves no file)

var game: CardGame
var active := false
var files: Array[Dictionary] = []     ## {"at": Vector2, "id": String, "left": float}
var shreds: Array[Dictionary] = []    ## {"at": Vector2, "t": float} (the strips a shred leaves, a while)
var restored := 0                     ## enemies restored (tests)
var shredded := 0                     ## files shredded (tests)


func _ready() -> void:
	z_index = -3
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_to_group(&"bin_restore")   # M162: UNDELETE finds it


## Room `r` is shown: no file carries over; its fight (a normal room not cleared) runs RESTORE.
func enter(r: StageRoom) -> void:
	files.clear()
	shreds.clear()
	active = not r.cleared and (r.kind == StageRoom.NORMAL or r.kind == StageRoom.ELITE)   # M162: UNDELETE's room too
	queue_redraw()


func stop() -> void:
	active = false
	files.clear()
	queue_redraw()


## M163: a CRUMPLE rolls over the files within `r` of `at`: shredded (no bits: it was not the player). How many.
func shred_near(at: Vector2, r: float) -> int:
	var n := 0
	var i := files.size() - 1
	while i >= 0:
		if (files[i]["at"] as Vector2).distance_to(at) <= r:
			shreds.append({"at": files[i]["at"], "t": 1.5})
			files.remove_at(i)
			shredded += 1
			n += 1
		i -= 1
	if n > 0:
		queue_redraw()
	return n


## M162: UNDELETE's attack: every waiting file restores on the next tick. The files it hurried.
func restore_all() -> int:
	for f in files:
		f["left"] = 0.0
	return files.size()


## Files still waiting (the room is not clear while one does).
func pending() -> int:
	return files.size()


## An enemy died at `at`: a common one of this fight leaves its file.
func on_kill(enemy: Node, at: Vector2) -> void:
	if not active or enemy == null or not enemy.has_meta(ID_META) or enemy.has_meta(RESTORED):
		return
	if enemy.get(&"card_elite") == true or enemy.get(&"card_boss") == true or enemy.has_meta(&"card_champion"):
		return
	if files.size() >= Tuning.bin_files_max:
		return
	var inside := StageRoom.floor_rect().grow(-20.0)
	files.append({"at": at.clamp(inside.position, inside.end), "id": String(enemy.get_meta(ID_META)), "left": Tuning.bin_restore_s})
	queue_redraw()


func _physics_process(delta: float) -> void:
	for s in shreds:
		s["t"] = float(s["t"]) - delta
	shreds = shreds.filter(func(s: Dictionary) -> bool: return float(s["t"]) > 0.0)
	if not active or game == null or files.is_empty() or _held():
		return
	var p := game.player
	var i := files.size() - 1
	while i >= 0:
		var f := files[i]
		var at: Vector2 = f["at"]
		if is_instance_valid(p) and p.global_position.distance_to(at) <= Tuning.bin_shred_reach:
			files.remove_at(i)
			_shred(at)
		else:
			f["left"] = float(f["left"]) - delta
			if float(f["left"]) <= 0.0:
				files.remove_at(i)
				_restore(at, String(f["id"]))
		i -= 1


func _held() -> bool:
	if game.card == null:
		return false
	var slow := game.card.module("slow_motion")
	return slow != null and not (slow.call(&"frozen") as Array).is_empty()


func _shred(at: Vector2) -> void:
	shredded += 1
	shreds.append({"at": at, "t": 1.5})
	game.drop_bits(at, Tuning.bin_shred_bits, 18.0)
	if game.sound != null:
		game.sound.play(&"prop_break")


func _restore(at: Vector2, id: String) -> void:
	var foe := CardFoes.spawn(id, at, game.stage.stage_no)
	if foe == null:
		return
	restored += 1
	foe.set_meta(RESTORED, true)
	foe.set_meta(ID_META, id)
	foe.set_meta(EnemyCommon.SLEEP_META, RunState.game_time + Tuning.bin_restore_nap)
	KitFx.play(game.world, "fx_poof", at, 10.0)
	if not SaveGame.reduce_flashing():
		KitFx.ring(game.world, at, 10, "lime")


func _process(_delta: float) -> void:
	if not files.is_empty() or not shreds.is_empty():
		queue_redraw()


func _draw() -> void:
	var page := KitArt.tex_of("bin_file", func() -> KitBuf: return KitBin.file())
	var strip := KitArt.tex_of("bin_strips", func() -> KitBuf: return KitBin.strips())
	var lime := KitArt.c("lime", 4)
	var dim := KitArt.c("lime", 1)
	for s in shreds:
		var at: Vector2 = s["at"]
		draw_texture_rect(strip, Rect2((at / PX).floor() * PX - Vector2(6.0, 4.0) * PX, strip.get_size() * PX), false, Color(1, 1, 1, clampf(float(s["t"]), 0.0, 1.0)))
	for f in files:
		var at: Vector2 = f["at"]
		var base := (at / PX).floor() * PX
		draw_texture_rect(page, Rect2(base - Vector2(5.0, 12.0) * PX, page.get_size() * PX), false)
		# The ring: 25 dots round the page, lit as the restore fills.
		var k := 1.0 - clampf(float(f["left"]) / Tuning.bin_restore_s, 0.0, 1.0)
		var n := 25
		for d in n:
			var a := TAU * d / n - PI / 2.0
			var dot := base + Vector2(0, -5.0 * PX) + Vector2(cos(a), sin(a)) * 12.0 * PX
			draw_rect(Rect2((dot / PX).floor() * PX, Vector2(PX, PX)), lime if float(d) / n < k else dim)
