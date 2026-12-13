class_name CardTraining
extends Node2D
## M120.2 (owner 2026-12-13: "debug room should be a real simulation. real assets, real training
## ground => open a room with the bug not moving"): the hub's DEBUG ROOM is a real room of the run.
## CardGame boots it as the tutorial is booted (a reload on a fixed map, no generation): one BOOT
## SECTOR room, the player with the run's start (the pistol, an empty card), and the six stage-1
## commons in two rows on the room's right side. They are the run's own enemies (scenes, looks, HP,
## hits, deaths, drops) held still: EnemyCommon.TRAINING_META keeps them asleep for good, so they
## never target the player, walk or attack (a splitter's halves too: every enemy in the room gets
## the meta). A killed one comes back on its spot after RESPAWN seconds. The player cannot drop
## below its HP (WorldRules.hp_floor), nothing is logged, and the pause menu's QUIT TO HUB leaves.
## Lives under the world (pausable): the pause menu stops the respawns.
## M120.3 (owner 2026-12-13): a TELEPORTER (bottom left, tagged HUB) warps the player back to the
## hub; the CABLE (the armory serpent's USB tail, the Shop room's look) stands top left: E opens
## TrainingPanel, free stock of every module and gun discovered (CardProfile.found; the pistol
## always) and a LV UP of each link; a module lands as a chip, a gun as a floor gun. A DPS meter
## takes the minimap's place (ViewHud.dps): live DPS over DPS_WINDOW, the peak of this visit, the
## damage of the current burst (it resets after IDLE_RESET without a hit).

const FOES: Array[String] = ["beetle", "worm", "trojan", "glitch", "spy", "bomb"]
const RESPAWN := 1.5                 ## seconds (game time) before a killed target is back
const SALT := 1999                   ## the room's look
const CABLE_TILE := Vector2i(8, 5)   ## the tail's foot (tile)
const TELE_TILE := Vector2i(3, 14)   ## the teleporter's middle (tile)
const DPS_WINDOW := 3.0              ## seconds (game time) the live DPS averages over
const IDLE_RESET := 5.0              ## seconds without a hit: the live DPS and the burst's total reset
const PISTOL := "pistol"             ## always in the GUNS tab (every run starts with it)

var game: CardGame
## One per target: {id, at, foe, wait}.
var slots: Array[Dictionary] = []
var panel: TrainingPanel
var tele: Teleporter
var leaving := false
var hits: Array = []                 ## [game time, damage] of the last DPS_WINDOW
var total := 0.0                     ## the current burst's damage
var peak := 0.0                      ## the best live DPS of this visit
var last_hit := -1000.0
var burst_from := 0.0


## The training ground's map: one room, no doors, no generation (no RNG drawn).
static func stage() -> Stage:
	var s := Stage.new()
	s.grid = Vector2i(1, 1)
	s.stage_no = 0
	var r := StageRoom.new()
	r.index = 0
	r.stage_no = 0
	r.cell = Vector2i.ZERO
	r.kind = StageRoom.START
	r.salt = SALT
	r.depth = 0
	s.rooms.append(r)
	s.start = 0
	s.exit = 0
	return s


## The targets' spots (world px): two rows of three on the room's right side.
static func spots() -> Array[Vector2]:
	var out: Array[Vector2] = []
	var cols := StageRoom.cols
	var mid := StageRoom.door_row()
	for row: int in [mid - 2, mid + 2]:
		for f: float in [0.55, 0.7, 0.85]:
			out.append(StageRoom.tile_center(roundi(cols * f), row))
	return out


## Where the player starts (world px): the left side, on the door row.
static func start_at() -> Vector2:
	return StageRoom.tile_center(roundi(StageRoom.cols * 0.2), StageRoom.door_row())


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	z_index = -5   # on the floor, under the bodies (the Shop room's tail's layer)
	if game == null:
		return
	EventBus.entity_damaged.connect(_on_damaged)
	tele = Teleporter.new()
	tele.name = "Teleporter"
	tele.tag = "HUB"
	tele.position = (tele_at() / CardGame.WORLD_PX).round() * CardGame.WORLD_PX
	tele.scale = Vector2(CardGame.WORLD_PX, CardGame.WORLD_PX)
	tele.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	game.world.add_child(tele)
	tele.z_index = -1
	RunState.rules.hp_floor = 1 << 20   # no hit lowers the player's HP (RunState.reset makes new rules)
	if is_instance_valid(game.player):
		game.player.global_position = start_at()
	var at := spots()
	for i in FOES.size():
		slots.append({"id": FOES[i], "at": at[i], "foe": null, "wait": 0.0})
		_spawn(slots[i])


## SYSOP's line once the room is shown (CardGame calls it after entering the room).
func greet() -> void:
	if game != null and game.perch != null:
		game.perch.say("TRAINING GROUND. THE BUGS STAND STILL.\nE AT THE CABLE: FREE GEAR. THE PAD: BACK TO THE HUB.")


func _physics_process(delta: float) -> void:
	_tele_tick()
	_dps_tick()
	queue_redraw()
	for s: Dictionary in slots:
		if _alive(s.foe):
			continue
		s.wait = float(s.wait) + delta
		if float(s.wait) >= RESPAWN:
			_spawn(s)
	hold_all()


## Every enemy in the room stands still (the targets, and what they leave: a splitter's halves).
func hold_all() -> void:
	for e in get_tree().get_nodes_in_group(&"enemy"):
		if not e.has_meta(EnemyCommon.TRAINING_META):
			e.set_meta(EnemyCommon.TRAINING_META, true)


func _spawn(s: Dictionary) -> void:
	s.wait = 0.0
	var foe := CardFoes.spawn(String(s.id), s.at as Vector2, 0)
	s.foe = foe
	if foe != null:
		foe.set_meta(EnemyCommon.TRAINING_META, true)


static func _alive(n: Variant) -> bool:
	if n == null or not is_instance_valid(n) or (n as Node).is_queued_for_deletion():
		return false
	var h := Component.find(n as Node, Health) as Health
	return h == null or h.hp_ratio > 0.0


# --- M120.3: the teleporter ------------------------------------------------------------------------

## The teleporter's middle (world px).
static func tele_at() -> Vector2:
	return StageRoom.tile_center(TELE_TILE.x, TELE_TILE.y)


func _tele_tick() -> void:
	if leaving or not is_instance_valid(game.player):
		return
	if game.player.global_position.distance_to(tele_at()) <= Tuning.card_core_reach:
		leaving = true
		game._warp_out(game.to_hub)


# --- M120.3: the cable -------------------------------------------------------------------------------

## The tail's foot (art px of the room).
static func cable_foot() -> Vector2:
	return (StageRoom.tile_center(CABLE_TILE.x, CABLE_TILE.y) / CardGame.WORLD_PX).round()


func near_cable() -> bool:
	if not is_instance_valid(game.player):
		return false
	return (game.player.global_position / CardGame.WORLD_PX).distance_to(cable_foot()) <= Tuning.card_shop_reach


func panel_open() -> bool:
	return is_instance_valid(panel) and not panel.done


## E at the tail: the dialogue over the waiting room.
func open_panel() -> bool:
	if panel_open():
		return false
	panel = TrainingPanel.new()
	panel.name = "TrainingPanel"
	panel.training = self
	var room := Vector2(StageRoom.art_size())
	panel.position = (Vector2(game.room_at) + Vector2((room.x - KitShop.PANEL.x) / 2.0, room.y - KitShop.PANEL.y - 18.0)).round()
	panel.z_index = 54
	panel.closed.connect(close_panel)
	game._ui.add_child(panel)
	RunState.set_pause(TrainingPanel.PAUSE, true)
	return true


func close_panel() -> void:
	if is_instance_valid(panel):
		panel.queue_free()
	panel = null
	RunState.set_pause(TrainingPanel.PAUSE, false)


## The MODULES tab: every module discovered that the game still has, sorted.
func modules() -> Array[String]:
	var out: Array[String] = []
	for id: String in CardProfile.found("modules"):
		if CardModules.has(id):
			out.append(id)
	return out


## The GUNS tab: the pistol, then every card-run gun or fusion discovered (never the Katana's blade).
func guns() -> Array[String]:
	var out: Array[String] = [PISTOL]
	for id: String in CardProfile.found("guns"):
		if not id in out and (id in CardGuns.POOL or id in CardGuns.FUSED):
			out.append(id)   # the card run's guns and fusions (never the Katana's blade)
	return out


## A link's level now (its LV UPs: BuffBar's reading of the card's link_extra).
func link_lv(name: String) -> int:
	return roundi(float(game.card.link_extra.get(name, 0.0)) / maxf(0.0001, Tuning.card_term_link_step))


## The panel's E: `id` of tab `page` (a module in `state`). Free. True when it went through.
func take(page: String, id: String, state: int) -> bool:
	var spot := game.free_spot(StageRoom.tile_center(CABLE_TILE.x + 2, CABLE_TILE.y + 2))
	match page:
		"modules":
			if not CardModules.has(id):
				return false
			game.drop_at(id, game.here(), clampi(state, CardModule.PROTOTYPE, CardModule.OVERCLOCKED), spot)
			return true
		"guns":
			if not id in guns():
				return false
			game.floor_guns.place(id, game.current, spot)
			return true
		"links":
			game.card.link_extra[id] = float(game.card.link_extra.get(id, 0.0)) + Tuning.card_term_link_step
			game.buff_bar.extras = game.card.link_extra
			game.buff_bar.refresh(id)
			return true
	return false


func _draw() -> void:
	var px := CardGame.WORLD_PX
	var foot := cable_foot()
	var gl := KitArt.tex_of("shop_gland", func() -> KitBuf: return KitShop.gland())
	draw_texture_rect(gl, Rect2((foot - KitShop.GLAND_C) * px, gl.get_size() * px), false)
	var sway := 0 if SaveGame.reduce_flashing() else roundi(sin(Time.get_ticks_msec() / ShopStalls.SWAY_MS * TAU))
	var lean := 0
	if game != null and is_instance_valid(game.player):
		var d := game.player.global_position / px - foot
		if d.length() < ShopStalls.LEAN_NEAR:
			lean = clampi(roundi(d.x / 10.0), -3, 3)
	var tl := KitArt.tex_of("shop_tail|%d|%d|%d" % [sway, lean, 0], func() -> KitBuf: return KitShop.tail(sway, lean, 0))
	draw_texture_rect(tl, Rect2((foot - Vector2(KitShop.FOOT)) * px, tl.get_size() * px), false)
	if game != null and near_cable() and not panel_open():
		var cap := KitArt.tex_of("train_ecap|%s" % KitCard.use_key, func() -> KitBuf:
			var g := KitBuf.new(12, 12)
			KitCard.key(g, 0, 0, KitCard.use_key, true)
			return g)
		draw_texture_rect(cap, Rect2((foot + Vector2(12, -KitShop.FOOT.y + 4)) * px, cap.get_size() * px), false)   # beside the plug


# --- M120.3: the DPS meter ---------------------------------------------------------------------------

func _on_damaged(target: Node, info: RefCounted) -> void:
	var d := info as DamageInfo
	if d == null or d.faction != &"player" or not is_instance_valid(target) or not target.is_in_group(&"enemy"):
		return
	var h := Component.find(target, Health) as Health
	var amount := minf(d.amount, h.max_hp()) if h != null else d.amount
	var now := RunState.game_time
	if now - last_hit > IDLE_RESET:
		total = 0.0
		burst_from = now
	last_hit = now
	hits.append([now, amount])
	total += amount


## The live DPS: the damage of the last DPS_WINDOW over the window (or the burst so far, if shorter).
func dps() -> float:
	var now := RunState.game_time
	if now - last_hit > IDLE_RESET:
		return 0.0
	var sum := 0.0
	for h: Array in hits:
		if now - float(h[0]) <= DPS_WINDOW:
			sum += float(h[1])
	return sum / clampf(now - burst_from, 1.0, DPS_WINDOW)


func _dps_tick() -> void:
	var now := RunState.game_time
	while not hits.is_empty() and now - float(hits[0][0]) > DPS_WINDOW:
		hits.pop_front()
	var live := dps()
	peak = maxf(peak, live)
	if now - last_hit > IDLE_RESET:
		total = 0.0
	if game.hud != null:
		var v := {"dps": live, "peak": peak, "total": total}
		if str(v) != str(game.hud.dps):
			game.hud.dps = v
			game.hud.queue_redraw()
