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
## Polish (owner 2026-12-15): "cap floor-spawned modules at 10 (automatically freeing the oldest via
## FIFO), add a purge"; "never spawn modules on top of the snake or overlapping existing modules".
const FLOOR_CAP := 10                ## the cable's chips and guns lying at once (the oldest goes first)
const CABLE_KEY := "cable"           ## a `dropped` / floor gun entry the cable made: its number (the order)
const ITEM := Vector2(28.0, 40.0)    ## art px: a chip's (or a floor gun's) footprint, the bob and shadow in
const ITEM_UP := 36.0                ## art px: the footprint's top above its spot (ChipDrop: chip + 6 + bob)
const ITEM_GAP := 4.0                ## art px between two footprints
const ITEM_RINGS := 8                ## rings of the spot search round the drop point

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
var _seq := 0                        ## Polish (owner 2026-12-15): the cable's things landed so far (CABLE_KEY)
var purged := 0                      ## Polish (owner 2026-12-15): things the purge and the cap took off (tests)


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
## Polish (owner 2026-12-15): what lands keeps FLOOR_CAP things of the cable's on the floor (the
## oldest goes first) and never lands on the tail or on another thing lying there (item_spot).
func take(page: String, id: String, state: int) -> bool:
	match page:
		"modules":
			if not CardModules.has(id):
				return false
			_make_room()
			game.drop_at(id, game.here(), clampi(state, CardModule.PROTOTYPE, CardModule.OVERCLOCKED), item_spot())
			var chip: Dictionary = game.dropped.back()
			chip[CABLE_KEY] = _next_seq()   # Polish (owner 2026-12-15): the cable's, in order
			return true
		"guns":
			if not id in guns():
				return false
			_make_room()
			game.floor_guns.place(id, game.current, item_spot())
			var gun: Dictionary = game.floor_guns.guns.back()
			gun[CABLE_KEY] = _next_seq()   # Polish (owner 2026-12-15): the cable's, in order
			return true
		"links":
			game.card.link_extra[id] = float(game.card.link_extra.get(id, 0.0)) + Tuning.card_term_link_step
			game.buff_bar.extras = game.card.link_extra
			game.buff_bar.refresh(id)
			return true
	return false


# --- Polish (owner 2026-12-15): the cable's things on the floor --------------------------------------

## The tail's rows drawn: those above the hole's centre line. The gland is drawn with its hole's
## centre (KitShop.GLAND_C) on the foot, and the tail's buffer starts FOOT.y rows above the foot.
static func tail_rows() -> int:
	return KitShop.FOOT.y


## The tail, its gland and its key cap (world px): nothing the cable gives lands on them.
static func snake_rect() -> Rect2:
	var foot := cable_foot()
	var r := Rect2(foot - Vector2(KitShop.FOOT), Vector2(KitShop.TAIL.x, tail_rows()))
	r = r.merge(Rect2(foot - KitShop.GLAND_C, Vector2(KitShop.GLAND)))
	r = r.merge(Rect2(foot + Vector2(12, -KitShop.FOOT.y + 4), Vector2(12, 12)))   # the E cap (_draw)
	return Rect2(r.position * CardGame.WORLD_PX, r.size * CardGame.WORLD_PX)


## The footprint (world px) of a chip or a gun lying at `spot` (world px): drawn above its spot.
static func item_rect(spot: Vector2) -> Rect2:
	var px := CardGame.WORLD_PX
	return Rect2((spot / px + Vector2(-ITEM.x / 2.0, -ITEM_UP)) * px, ITEM * px)


## Where the next thing lands (world px): the drop point beside the tail, else the nearest spot round
## it (rings of footprints outward, reading order in a ring: no draw) that keeps off the tail, off
## every chip and gun lying in the room, off the blocks, the walls and the teleporter. None: the
## game's own free_spot.
func item_spot() -> Vector2:
	var near := StageRoom.tile_center(CABLE_TILE.x + 2, CABLE_TILE.y + 2)
	var step := (ITEM + Vector2(ITEM_GAP, ITEM_GAP)) * CardGame.WORLD_PX
	for d in ITEM_RINGS + 1:
		var ring: Array[Vector2i] = []
		for y in range(-d, d + 1):
			for x in range(-d, d + 1):
				if maxi(absi(x), absi(y)) == d:
					ring.append(Vector2i(x, y))
		# The nearest of a ring first (its sides before its corners), then reading order.
		ring.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
			var la := Vector2(a.x * step.x, a.y * step.y).length_squared()
			var lb := Vector2(b.x * step.x, b.y * step.y).length_squared()
			if not is_equal_approx(la, lb):
				return la < lb
			return a.y < b.y or (a.y == b.y and a.x < b.x))
		for c: Vector2i in ring:
			var p := (near + Vector2(c.x * step.x, c.y * step.y)).round()
			if spot_free(p):
				return p
	return game.free_spot(near)


## A thing may land at `p` (world px): see item_spot.
func spot_free(p: Vector2) -> bool:
	var box := item_rect(p)
	if not StageRoom.floor_rect().grow(-12.0).encloses(box):
		return false
	var wide := box.grow(ITEM_GAP * CardGame.WORLD_PX)
	if wide.intersects(snake_rect()) or wide.has_point(tele_at()):
		return false
	for d: Dictionary in game.drops_in(game.here()):
		if wide.intersects(item_rect(Vector2(d["spot"]))):
			return false
	if game.floor_guns != null:
		for g: Dictionary in game.floor_guns.guns:
			if int(g["room"]) == game.here() and wide.intersects(item_rect(Vector2(g["spot"]))):
				return false
	for q: Array in game.room().blocks:
		var r := Rect2(StageRoom.tile_center(int(q[0]), int(q[1])) - Vector2(Tuning.TILE, Tuning.TILE) / 2.0, Vector2(int(q[2]), int(q[3])) * Tuning.TILE)
		if box.intersects(r):
			return false
	return true


func _next_seq() -> int:
	_seq += 1
	return _seq


## The cable's chips and guns lying on the floor now (their `dropped` / floor gun entries), oldest first.
func cable_items() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for d: Dictionary in game.dropped:
		if d.has(CABLE_KEY):
			out.append(d)
	if game.floor_guns != null:
		for g: Dictionary in game.floor_guns.guns:
			if g.has(CABLE_KEY):
				out.append(g)
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a[CABLE_KEY]) < int(b[CABLE_KEY]))
	return out


## Room for one more: the oldest of the cable's things go until FLOOR_CAP - 1 lie (FIFO).
func _make_room() -> void:
	var list := cable_items()
	var gone := {}
	for i in maxi(0, list.size() - (FLOOR_CAP - 1)):
		gone[int(list[i][CABLE_KEY])] = true
	_remove(gone)


## The purge: every chip and gun the cable put on the floor goes (never a module on the card, never a
## chip the player dropped from it). Returns how many went.
func purge() -> int:
	var gone := {}
	for d: Dictionary in cable_items():
		gone[int(d[CABLE_KEY])] = true
	_remove(gone)
	return gone.size()


## The cable's things numbered in `gone` leave the floor: their entries go from `dropped` and the floor
## guns, and their views are rebuilt (the old ones freed).
func _remove(gone: Dictionary) -> void:
	if gone.is_empty():
		return
	var calm := SaveGame.reduce_flashing()
	var kept := func(d: Dictionary) -> bool:
		if not gone.has(int(d.get(CABLE_KEY, -1))):
			return true
		if not calm and is_instance_valid(game.world):
			KitFx.play(game.world, "fx_poof", Vector2(d["spot"]), 10.0)
		return false
	game.dropped = game.dropped.filter(kept)
	game._show_drops()
	if game.floor_guns != null:
		game.floor_guns.guns = game.floor_guns.guns.filter(kept)
		game.floor_guns.show_room()
	purged += gone.size()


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
	# Polish (owner 2026-12-15): the tail comes out of the hole's dead centre. The buffer runs TAIL.y
	# rows, FOOT.y + 6 below its top, so the whole of it hung its cut end under the gland's lower lip;
	# only the rows above the hole's centre line are drawn (the gland's hole is centred on `foot`:
	# GLAND_C), as the Shop room's stall does.
	var rows := tail_rows()
	draw_texture_rect_region(tl, Rect2((foot - Vector2(KitShop.FOOT)) * px, Vector2(KitShop.TAIL.x, rows) * px), Rect2(0, 0, KitShop.TAIL.x, rows))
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
