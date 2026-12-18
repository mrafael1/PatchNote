extends KernelFoe
## M163 GIZMO (mockup v61): SANDBOX's support, the editor's move handle. It keeps away from the
## player. Every Tuning.sandbox_gizmo_every it grabs the room's box nearest to it (none yet: it
## brings one in) and drags it: the free spot nearest the player is marked for sandbox_gizmo_tell
## (SandboxDrops draws the dotted outline), then the box lands there and crushes like a dropped box
## (SandboxDrops.relocate). Kill it first and the box stays where it is. Only where GREYBOX runs.

var target := Rect2i()       ## the marked spot (tiles; size zero: none)
var from := Rect2i()         ## the box it drags (size zero: a new one)
var drag_left := 0.0
var drags := 0               ## boxes it landed (tests)
var _next := 0.0


func _init() -> void:
	tune_root = "sandbox"
	heap_kind = "gizmo"
	card_look = "gizmo"


func _ready() -> void:
	super()
	add_to_group(&"sandbox_gizmo")
	_next = Tuning.sandbox_gizmo_every * 0.5


func _shows_rim() -> bool:
	return false


func contact_reach() -> float:
	return -1000.0


func _drops() -> SandboxDrops:
	var g := KernelFoe.game_of()
	return g.greybox if g != null else null


func _attack_step(delta: float, to_player: Vector2, distance: float) -> bool:
	visual.rim = 0.0
	keep_off(to_player, distance, Tuning.shooter_near + Tuning.TILE, _tuned("speed"))
	var d := _drops()
	if d == null or not is_instance_valid(d) or d.room_index < 0:
		return true
	if target.size != Vector2i.ZERO:
		mover.wish = Vector2.ZERO
		drag_left -= delta
		visual.telegraph = 0.6
		if drag_left <= 0.0:
			d.relocate(from, target)
			drags += 1
			target = Rect2i()
			_next = Tuning.sandbox_gizmo_every * RunState.rules.enemy_cooldown_mult
		return true
	visual.telegraph = 0.0
	_next -= delta
	if _next <= 0.0:
		var p := body()
		target = d.spot_near(p.global_position) if p != null else Rect2i()
		if target.size == Vector2i.ZERO:
			_next = 1.0
			return true
		from = Rect2i()
		var best := 1e9
		for q: Rect2i in d.room_boxes():
			var dist := SandboxDrops.world_rect(q).get_center().distance_to(global_position)
			if dist < best:
				best = dist
				from = q
		drag_left = KernelFoe.ktell(Tuning.sandbox_gizmo_tell)
	return true
