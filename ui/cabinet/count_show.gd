class_name CountShow
extends RefCounted
## M65a (PLAN 0.13, the boss is the kill plate): what the boss's drawing and the HUD tell each
## other, in the game viewport's px. Presentation only: the sim never reads it. The cabinet's frame
## writes where the kill count and the genre's dock sit (`plate_vp`, `dock_vp`); CountVisual writes
## what the boss is doing to them (`live`, `eaten`, `eat_k`, `mouth_vp`, `cut`).

const NOWHERE := Vector2(INF, INF)

static var live := false            ## a boss session is on screen
static var plate_vp := NOWHERE      ## the kill count's centre (NOWHERE: no cabinet tells; the flat HUD's corner)
static var dock_vp := NOWHERE       ## the genre piece's centre (the hand, the XP bar, the cylinder)
static var dock_size := Vector2.ZERO   ## its size, in the game viewport's px
static var eaten := false           ## the genre piece is gone from the HUD (in its mouth)
static var eat_k := -1.0            ## 0..1: the piece flies to its mouth (-1: no flight)
static var mouth_vp := NOWHERE      ## its mouth
static var cut := 0                 ## the fake death took: 1 the hearts, 2 the bar, 3 the genre HUD


static func reset() -> void:
	live = false
	plate_vp = NOWHERE
	dock_vp = NOWHERE
	dock_size = Vector2.ZERO
	eaten = false
	eat_k = -1.0
	mouth_vp = NOWHERE
	cut = 0
