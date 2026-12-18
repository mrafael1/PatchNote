extends VariantElite
## M162 THUNDERHEAD (mockup v61): THE CLOUD's elite, a storm cloud. The bank nearest to it is its
## own: it turns storm grey and hurts the player standing in it (CloudDrift.storm). Every
## Tuning.cloud_thunder_every it marks two spots for cloud_thunder_tell (where the player stands,
## and where the player's run leads in cloud_thunder_lead seconds), then lightning strikes both:
## the player within cloud_thunder_r of one takes a heart. A bank does not hide you from it.

var marks: Array[Vector2] = []     ## the spots told now (world px)
var strikes := 0                   ## strikes that hurt the player (tests)


func _init() -> void:
	card_look = "thunder"
	kit_ground = 60.0
	kit_hit = Rect2(-60, -51, 120, 78)


func _ready() -> void:
	special_every = Tuning.cloud_thunder_every
	special_tell = Tuning.cloud_thunder_tell
	super()


func _physics_process(delta: float) -> void:
	super(delta)
	var d := CloudDrift.of(get_tree())
	if d != null and not d.banks.is_empty():
		d.storm = d.nearest(global_position)
		d.storm_until = RunState.game_time + 0.25


func _special_begin(to_player: Vector2) -> void:
	var at := global_position + to_player
	var p := EnemyCommon.find_player(self)
	var lead := at
	if p != null and p is CharacterBody2D:
		lead = at + (p as CharacterBody2D).velocity * Tuning.cloud_thunder_lead
	var fr := StageRoom.floor_rect().grow(-12.0)
	marks = [at.clamp(fr.position, fr.end)]
	lead = lead.clamp(fr.position, fr.end)
	if lead.distance_to(marks[0]) > Tuning.cloud_thunder_r:
		marks.append(lead)


func _special_fire() -> void:
	var p := EnemyCommon.find_player(self)
	for at in marks:
		KitFx.play(get_parent(), "fx_spark", at, 20.0)
		if not SaveGame.reduce_flashing():
			KitFx.ring(get_parent(), at, 12, "gold")
		if p != null and p.global_position.distance_to(at) <= Tuning.cloud_thunder_r:
			var hp := Component.find(p, Health) as Health
			if hp != null and hp.take(DamageInfo.make(1.0, &"slam", &"enemy", at)):
				strikes += 1
	marks.clear()


## For HeapMarks (the floor, everybody): the two spots while they are told.
func heap_marks() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if special:
		for at in marks:
			out.append({"kind": "zone", "at": at, "r": Tuning.cloud_thunder_r})
	return out
