extends RasterFoe
## M158a RAYTRACER (`raytracer`; mockup v58, owner 2026-12-18: snipers, "I like the 3"): a lens on
## a tripod that never moves. Its ray follows the player Tuning.raster_raytracer_lag behind; with
## the player in sight (walls, blocks and props break it) its charge fills, and empties twice as
## fast out of sight. Full (raster_raytracer_charge s): LOCK, the ray turns red and stops on where
## the player stood for raster_raytracer_lock (x kernel_tell), then one fast fragment runs down it
## (Sniper.SNIPE: it breaks the prop it stops on). Side-step after the lock. Then it cools.
## Fixed cycles on the player's own path: no draws.

enum Ray { AIM, LOCK, COOL }
const LENS := Vector2(0, -18)         ## the lens, from the body (world px): the ray and the shot leave it

var ray: Ray = Ray.AIM
var charge := 0.0                    ## s of sight gathered (0..raster_raytracer_charge)
var shots := 0                       ## shots fired (tests)
var lock_dir := Vector2.DOWN         ## the locked ray's way
var _trail: Array[Vector2] = []      ## the player's spots, one a physics frame, newest last
var _left := 0.0


func lens() -> Vector2:
	return global_position + LENS


func _init() -> void:
	super()
	heap_kind = "raytracer"
	card_look = "raytracer"


## Where the ray points now: the locked way, else where the player stood a lag ago.
func aim_dir() -> Vector2:
	if ray == Ray.LOCK:
		return lock_dir
	var at := _trail[0] if not _trail.is_empty() else global_position + Vector2.DOWN
	var d := at - lens()
	return d.normalized() if d.length() > 1.0 else lock_dir


func _attack_step(delta: float, _to_player: Vector2, distance: float) -> bool:
	mover.wish = Vector2.ZERO
	var p := body()
	if p != null:
		_trail.append(p.global_position)
		var keep := maxi(1, ceili(Tuning.raster_raytracer_lag * Engine.physics_ticks_per_second))
		while _trail.size() > keep:
			_trail.pop_front()
	match ray:
		Ray.AIM:
			var seen := p != null and distance <= Tuning.raster_raytracer_range and in_sight(lens(), p.global_position)
			charge = minf(Tuning.raster_raytracer_charge, charge + delta) if seen else maxf(0.0, charge - 2.0 * delta)
			lock_dir = aim_dir()
			if seen and charge >= Tuning.raster_raytracer_charge:
				ray = Ray.LOCK
				lock_dir = (p.global_position - lens()).normalized()
				_left = ktell(Tuning.raster_raytracer_lock)
		Ray.LOCK:
			_left -= delta
			if _left <= 0.0:
				var shot := frag_at(lens(), lock_dir, Tuning.raster_raytracer_shot, 12.0)
				if shot != null:
					shot.set_meta(Sniper.SNIPE, true)
				shots += 1
				charge = 0.0
				ray = Ray.COOL
				_left = Tuning.raster_raytracer_cool * RunState.rules.enemy_cooldown_mult * CardFoes.ranged_cd()
		Ray.COOL:
			_left -= delta
			if _left <= 0.0:
				ray = Ray.AIM
	visual.telegraph = 1.0 if ray == Ray.LOCK else 0.0
	visual.rim = 0.0
	return true


## What SniperMarks draws: the ray (dim and dashed while it charges, red once locked; none while it
## cools) and its charge bar.
func sniper_marks() -> Array[Dictionary]:
	if ray == Ray.COOL:
		return []
	var to := Sniper.ray_end(self, lens(), aim_dir(), Tuning.raster_raytracer_range)
	return [{"kind": "ray", "from": lens(), "to": to, "ramp": "magenta", "lock": ray == Ray.LOCK,
		"u": charge / maxf(Tuning.raster_raytracer_charge, 0.001)},
		{"kind": "bar", "at": global_position + Sniper.BAR, "u": charge / maxf(Tuning.raster_raytracer_charge, 0.001),
		"ramp": "magenta", "lock": ray == Ray.LOCK}]


func card_tells() -> Array[Dictionary]:
	if ray != Ray.LOCK:
		return []
	return [{"kind": "lane", "from": lens(), "to": Sniper.ray_end(self, lens(), lock_dir, Tuning.raster_raytracer_range)}]
