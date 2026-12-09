class_name CardRankSix
extends RefCounted
## M74f (owner 2026-12-03): rank 6 is only reached with Level-up overclocked, and it unlocks a new
## mechanic for the gun. Four guns already had one on the deep rank curve (WeaponCurve: ranks 2,
## 4 and 6 unlock the def's mechanics A, B, C), so rank 6 gives them their C, a trait the Weapon
## builds by itself: the pistol's CHAIN (a kill sends the shot on to the nearest enemy), the
## shotgun's CALTROPS (a pellet that hits nothing leaves a caltrop), the laser's OVERCHARGE (every
## 4th shot also throws a beam across the room), the launcher's MINES (every 3rd shell drops a
## mine). The revolver's def has two mechanics only, so its C is the card run's own and lives
## here: DEAD-EYE, the cylinder's last round is a big round that pierces every enemy and hits
## Tuning.card_deadeye_mult harder. Pure: no stream, nothing but the shot it is handed.

const RANK := 6
const NAMES := {"pistol": "CHAIN", "shotgun": "CALTROPS", "laser": "OVERCHARGE", "launcher": "MINES", "revolver": "DEAD-EYE",
	"packet_smg": "RETRANSMIT", "overflow_rail": "OVERFLOW", "firewall": "FIRE WALL"}   # M77: the epics' (CardGuns)
const PIERCE_ALL := 99


## True when `w` has its rank-6 mechanic. M77: or a fused gun that kept a parent's (Fusion overclocked).
## M104 (owner 2026-12-09: Level-up too strong, "remove the effect level 6 adds"): rank 6 no longer
## unlocks it; only Fusion's kept mechanics (Weapon.card_six) do.
static func has(w: Weapon) -> bool:
	return w != null and not w.card_six.is_empty()


## M77: true when `w` has gun `id`'s rank-6 mechanic: it is that gun at rank 6, or a fused gun
## that kept it (Weapon.card_six).
static func mech(w: Weapon, id: String) -> bool:
	if w == null:
		return false
	return StringName(id) in w.card_six   # M104: no longer by rank


## The mechanic's short name for gun `id` ("" none).
static func name_of(id: String) -> String:
	return String(NAMES.get(id, ""))


## The shot `p` of `w` just left the gun (CardGame._on_shot): the revolver's dead-eye.
static func on_shot(game: CardGame, w: Weapon, p: Node2D) -> void:
	if not mech(w, "revolver") or not last_round(w):
		return
	p.set(&"pierce_left", PIERCE_ALL)
	p.set_meta(&"card_deadeye", true)
	game.big_shot(p, Tuning.card_big_round_scale, Tuning.card_deadeye_mult)


## The shot leaving `w` now is the cylinder's last round (before the round is spent). Without a
## magazine to count (Infinite ammo), every magazine's worth of shots.
static func last_round(w: Weapon) -> bool:
	if w.card_endless or not w.has_magazine():
		return (w.shots + 1) % maxi(1, w.magazine()) == 0
	return w.mag_left == 1
