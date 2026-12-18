extends VariantElite
## M162 NOCLIP (mockup v61): SANDBOX's elite, the editor's camera. It floats through the room's
## blocks and boxes (no collision with the world; it is kept on the floor). Every
## Tuning.sandbox_noclip_every it stops, shows a cone at the player for sandbox_noclip_tell, then
## fires sandbox_noclip_fan shots down it that pass through cover (CardFoes.NOCLIP): against it
## you dodge in the open. Its ring is the virus elite's (those shots stop on walls).

var aim := Vector2.LEFT            ## the fan's middle (fixed when the tell starts)
var kit_flip: bool:                ## KitActor: the art's viewfinder is on its left
	get:
		return aim.x > 0.0


func _init() -> void:
	card_look = "noclip"
	kit_ground = 45.0
	kit_hit = Rect2(-48, -42, 96, 84)


func _ready() -> void:
	special_every = Tuning.sandbox_noclip_every
	special_tell = Tuning.sandbox_noclip_tell
	super()
	collision_mask = 0


func _physics_process(delta: float) -> void:
	super(delta)
	var fr := StageRoom.floor_rect().grow(-BOX_PAD)
	global_position = global_position.clamp(fr.position, fr.end)


const BOX_PAD := 30.0


func _special_begin(to_player: Vector2) -> void:
	if to_player != Vector2.ZERO:
		aim = to_player.normalized()


func _special_fire() -> void:
	var n := maxi(1, Tuning.sandbox_noclip_fan)
	var arc := deg_to_rad(Tuning.sandbox_noclip_arc)
	var keep := StageRoom.floor_rect().grow(6.0)
	for i in n:
		var a := 0.0 if n == 1 else -arc * 0.5 + arc * i / float(n - 1)
		var shot := CardFoes.shoot(global_position, aim.rotated(a), Tuning.sandbox_noclip_speed, 30.0)
		if shot != null:
			shot.set_meta(CardFoes.NOCLIP, keep)


## For HeapMarks (the floor, everybody): the fan's cone while it is told.
func heap_marks() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if special:
		out.append({"kind": "cone", "at": global_position, "dir": aim, "reach": 330.0, "arc": Tuning.sandbox_noclip_arc + 8.0, "u": special_u()})
	return out
