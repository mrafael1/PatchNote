extends KernelFoe
## M81b KEYLOGGER (`keylogger`; v15 stages_design.md 4.4): stage 3's elite, a 34 x 34 keyboard
## beetle with the boss key card stuck on its back (it drops it). It records the player's last
## Tuning.kernel_keylogger_record s of movement, drawn as the player's own footprints fading with
## age (the trail never touches it). Every Tuning.kernel_keylogger_every s it replays the trail: a
## red LANE along the path (kernel_keylogger_lane x kernel_tell), then a line of diamond shards
## travels it and hurts on the line. Between replays it charges like a big beetle (the walker's
## own walk and contact). At or under Tuning.kernel_keylogger_rush HP the replay comes from its
## own position as a contact rush at x kernel_keylogger_rush_mult its speed.
##   - Standing still records nothing: the replay stalls with a "?" over it.
##   - A blink (a jump over kernel_keylogger_break in one tick) leaves a gap; the dash records
##     nothing for its length.
##   - Anticipation shows the path as LANEs during the last second before the tell.
## Fixed cycles: no draws.

enum Rec { CHASE, TELL, REPLAY, RUSH, STALL }

var card_elite := true                 ## the run reads it: this one drops the key card
var kit_ground := 48.0
var kit_hit := Rect2(-51, -51, 102, 102)
var kit_bar := true
var key: Rec = Rec.CHASE
var points: Array[Vector2] = []        ## the recording (Vector2.INF: a gap)
var stamps: Array[float] = []          ## ...when each was recorded (its own clock)
var path: Array[Vector2] = []          ## the replay's path (a snapshot, gaps kept)
var replays := 0                       ## replays run (tests)
var rushes := 0
var stalls := 0
var hits := 0                          ## hits the replay landed (tests)
var head := 0.0                        ## how far along the path the replay's front is (world px)
## For CardSound, as the virus elite's: 1 while it tells (its windup), its replays as rings.
var burst := 0
var rings := 0
var _clock := 0.0
var _next := 0.0
var _left := 0.0
var _last := Vector2.INF
var _origin := Vector2.ZERO            ## the rush: the path moved to start here


func _init() -> void:
	heap_kind = "keylogger"
	card_look = "keylogger"
	card_plain = true


func _ready() -> void:
	super()
	_next = Tuning.kernel_keylogger_every


func _physics_process(delta: float) -> void:
	_record(delta)
	super(delta)


## The recording: a footprint each kernel_keylogger_step px the player moves, the old ones drop.
func _record(delta: float) -> void:
	_clock += delta
	var p := body()
	while not stamps.is_empty() and _clock - stamps[0] > Tuning.kernel_keylogger_record:
		stamps.pop_front()
		points.pop_front()
	if p == null:
		return
	var at := p.global_position
	var pm := Component.find(p, Mover) as Mover
	if pm != null and pm.is_dashing():
		_gap()
		_last = at
		return
	if _last != Vector2.INF and at.distance_to(_last) >= Tuning.kernel_keylogger_break:
		_gap()
	if _last == Vector2.INF or at.distance_to(_last) >= Tuning.kernel_keylogger_step or points.is_empty():
		points.append(at)
		stamps.append(_clock)
		_last = at


func _gap() -> void:
	if not points.is_empty() and points[-1] != Vector2.INF:
		points.append(Vector2.INF)
		stamps.append(_clock)


## The recorded points that count (no gaps), oldest first.
func recorded() -> Array[Vector2]:
	var out: Array[Vector2] = []
	for p in points:
		if p != Vector2.INF:
			out.append(p)
	return out


func rushing() -> bool:
	return health.hp_ratio <= Tuning.kernel_keylogger_rush


func _attack_step(delta: float, _to_player: Vector2, _distance: float) -> bool:
	_left -= delta
	kit_badge = "q" if key == Rec.STALL else ""
	burst = 1 if key == Rec.TELL else 0
	rings = replays
	match key:
		Rec.CHASE:
			_next -= delta
			if _next <= 0.0:
				_next = Tuning.kernel_keylogger_every
				_start()
			return key != Rec.CHASE   # charging: the walker walks and bites
		Rec.TELL:
			mover.wish = Vector2.ZERO
			visual.telegraph = clampf(1.0 - _left / ktell(Tuning.kernel_keylogger_lane), 0.05, 1.0)
			if _left <= 0.0:
				visual.telegraph = 0.0
				head = 0.0
				key = Rec.RUSH if rushing() else Rec.REPLAY
				if key == Rec.RUSH:
					rushes += 1
		Rec.REPLAY:
			head += Tuning.kernel_keylogger_replay * delta
			for pt in _line():
				if hit_player(pt, Tuning.kernel_keylogger_width, &"projectile"):
					hits += 1
					break
			if head - Tuning.kernel_keylogger_gap * Tuning.kernel_keylogger_shards >= _length():
				key = Rec.CHASE
			return false
		Rec.RUSH:
			# It runs the path itself (moved to start where it stands), its contact hurts.
			head += mover.speed * Tuning.kernel_keylogger_rush_mult * delta
			var to := inside(_at(head) - path[0] + _origin, 30.0)
			var d := to - global_position
			mover.wish = d.normalized() if d.length() > 2.0 else Vector2.ZERO
			mover.speed = _tuned("speed") * Tuning.kernel_keylogger_rush_mult
			if hit_player(global_position, contact_reach()):
				hits += 1
			if head >= _length():
				mover.speed = _tuned("speed")
				key = Rec.CHASE
		Rec.STALL:
			mover.wish = Vector2.ZERO
			if _left <= 0.0:
				key = Rec.CHASE
	return true


## The replay begins: the path is the recording now; too short (it stood still): a stall.
func _start() -> void:
	path.assign(points)
	while not path.is_empty() and path[0] == Vector2.INF:
		path.pop_front()
	if recorded().size() < 2:
		key = Rec.STALL
		stalls += 1
		_left = Tuning.kernel_keylogger_stall
		return
	replays += 1
	_origin = global_position
	key = Rec.TELL
	_left = ktell(Tuning.kernel_keylogger_lane)


## The path's length (gaps count as nothing).
func _length() -> float:
	var n := 0.0
	for i in range(1, path.size()):
		if path[i] != Vector2.INF and path[i - 1] != Vector2.INF:
			n += path[i].distance_to(path[i - 1])
	return n


## The point `d` px along the path (the last point past its end; INF inside a gap).
func _at(d: float) -> Vector2:
	var walked := 0.0
	for i in range(1, path.size()):
		var a := path[i - 1]
		var b := path[i]
		if a == Vector2.INF or b == Vector2.INF:
			continue
		var seg := a.distance_to(b)
		if walked + seg >= d:
			return a.lerp(b, (d - walked) / maxf(seg, 0.001))
		walked += seg
	for i in range(path.size() - 1, -1, -1):
		if path[i] != Vector2.INF:
			return path[i]
	return global_position


## The replay's shards: kernel_keylogger_shards points behind its front, on the path.
func _line() -> Array[Vector2]:
	var out: Array[Vector2] = []
	var total := _length()
	for i in Tuning.kernel_keylogger_shards:
		var d := head - i * Tuning.kernel_keylogger_gap
		if d >= 0.0 and d <= total:
			out.append(_at(d))
	return out


## The path's segments as LANEs (gaps left out).
func _lanes(of: Array[Vector2], u: float) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var start := Vector2.INF
	var prev := Vector2.INF
	for p in of:
		if p == Vector2.INF:
			if start != Vector2.INF and prev != start:
				out.append({"kind": "lane", "from": start, "to": prev, "u": u})
			start = Vector2.INF
			prev = Vector2.INF
			continue
		if start == Vector2.INF:
			start = p
		elif prev != Vector2.INF and start.distance_to(p) > 4.0 * Tuning.TILE:
			out.append({"kind": "lane", "from": start, "to": prev, "u": u})
			start = prev
		prev = p
	if start != Vector2.INF and prev != Vector2.INF and prev != start:
		out.append({"kind": "lane", "from": start, "to": prev, "u": u})
	return out


func heap_marks() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var ages: Array[float] = []
	for s in stamps:
		ages.append(_clock - s)
	out.append({"kind": "prints", "points": points, "ages": ages, "max": Tuning.kernel_keylogger_record})
	if key == Rec.TELL:
		var shown: Array[Vector2] = []
		if rushing():
			for p in path:
				shown.append(Vector2.INF if p == Vector2.INF else inside(p - path[0] + _origin, 30.0))
		else:
			shown = path
		out.append_array(_lanes(shown, visual.telegraph))
	elif key == Rec.REPLAY:
		out.append({"kind": "shards", "points": _line()})
	return out


## Anticipation: the coming replay's path, from a second before its tell.
func card_tells() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if key == Rec.TELL or (key == Rec.CHASE and _next <= 1.0):
		var of: Array[Vector2] = path if key == Rec.TELL else points
		for m in _lanes(of, 0.5):
			out.append({"kind": "lane", "from": m["from"], "to": m["to"]})
	return out
