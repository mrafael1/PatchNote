extends RasterFoe
## M110a OVERHEAT (`overheat`; v21 stages_design.md 3): a walking chip under a heat sink, on a
## beetle's walk and contact (no lunge). Every Tuning.raster_overheat_every seconds it leaves a
## burning tile where it stands: the tile lights for raster_overheat_arm (a red ZONE filling: it
## hurts nobody yet), then burns raster_overheat_burn_s and hurts the player standing within
## raster_overheat_r of it (not while airborne). Its tiles go out with it. Fixed cycles: no draws.

var tiles: Array[Dictionary] = []    ## [{at, age}] oldest first (world px, seconds)
var dropped := 0                     ## tiles left (tests)
var burns := 0                       ## hits its tiles landed (tests)
var _drop := 0.0


func _init() -> void:
	super()
	heap_kind = "overheat"
	card_look = "overheat"


## A tile's whole life: lighting, then burning.
static func life() -> float:
	return Tuning.raster_overheat_arm + Tuning.raster_overheat_burn_s


## True while the tile hurts.
static func hot(tile: Dictionary) -> bool:
	return float(tile["age"]) >= Tuning.raster_overheat_arm


func _before_tick(delta: float) -> bool:
	for t in tiles:
		t["age"] = float(t["age"]) + delta
	while not tiles.is_empty() and float(tiles[0]["age"]) >= life():
		tiles.pop_front()
	for t in tiles:
		if hot(t) and hit_player(t["at"], Tuning.raster_overheat_r, &"contact"):
			burns += 1
			break
	return false


func _attack_step(delta: float, _to_player: Vector2, _distance: float) -> bool:
	_drop += delta
	if _drop >= Tuning.raster_overheat_every:
		_drop -= Tuning.raster_overheat_every
		drop()
	return false   # the walker's walk and contact


## A burning tile where it stands.
func drop() -> void:
	tiles.append({"at": inside(global_position + Vector2(0, half_width * 0.5), 24.0), "age": 0.0})
	dropped += 1


func heap_marks() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for t in tiles:
		var age := float(t["age"])
		var u := clampf(age / maxf(Tuning.raster_overheat_arm, 0.001), 0.0, 1.0)
		out.append({"kind": "burn", "at": t["at"], "r": Tuning.raster_overheat_r, "u": u, "cool": age >= life() - 0.5})
	return out


func card_tells() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for t in tiles:
		out.append({"kind": "zone", "at": t["at"], "r": Tuning.raster_overheat_r})
	return out
