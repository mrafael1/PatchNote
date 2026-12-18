extends GutTest
## M160.1 polish (owner 2026-12-18): a perfect reload's hot round keeps its gun's pierce (it blasted
## on the first body and stopped: a laser lost two thirds of its damage on a line), and the boss bar
## sits clear of the passives bar. Both fail before M160.1.

const TEST_LOG := "user://test_m160_1_card.jsonl"

var game: CardGame


func before_each() -> void:
	Telemetry.log_path = TEST_LOG
	RunState.reset(1)
	StageRoom.set_size(StageRoom.BASE_COLS, StageRoom.BASE_ROWS)
	CardGame.force_art = CardGame.ART_MIN
	CardGame.next_room = ""
	CardGame.next_stage_no = 0
	CardGame.next_variant = ""


func after_each() -> void:
	if is_instance_valid(game):
		await wait_physics_frames(2)
		game.free()
	game = null
	RunState.clear_pauses()
	RunState.reset(0)
	RunState.world = null


func _boot() -> void:
	CardGame.next_seed = 7
	game = (load("res://card/card_game.tscn") as PackedScene).instantiate()
	add_child(game)
	await wait_physics_frames(3)
	RunState.invincible = true


## Damage gun `id` deals to three sturdy beetles in a line, a normal round or a hot one.
func _line(id: String, hot: bool) -> Array:
	var lo := game.loadout()
	lo.clear()
	lo.replace_slot(0, StringName(id), 1)
	lo.active = 0
	await wait_physics_frames(30)
	for e in get_tree().get_nodes_in_group(&"enemy"):
		e.free()
	var hps: Array[Health] = []
	for i in 3:
		var foe := CardFoes.spawn("beetle", game.player.global_position + Vector2(160 + i * 90, 0), 1) as Node2D
		await wait_physics_frames(2)
		var hp := Component.find(foe, Health) as Health
		hp.scales_with_enemy_rule = false
		hp.base_max_hp = 9999.0
		hp.hp_ratio = 1.0
		foe.set_physics_process(false)
		hps.append(hp)
	if hot:
		lo.current().hot_left = 2
	assert_true(lo.try_fire(Vector2.RIGHT))
	await wait_physics_frames(60)
	var out: Array = []
	for hp in hps:
		out.append(9999.0 - hp.hp())
	return out


func test_a_hot_round_keeps_its_guns_pierce() -> void:
	await _boot()
	var cold := await _line("laser", false)
	var hot := await _line("laser", true)
	for i in 3:
		assert_gt(cold[i], 0.0, "the laser pierces the line")
		assert_gte(hot[i], cold[i] * Tuning.hot_round_damage_mult - 0.01, "the hot round reaches body %d too, harder" % i)


func test_a_hot_round_without_pierce_still_ends_on_its_blast() -> void:
	await _boot()
	var hot := await _line("pistol", true)
	assert_gt(hot[0], 0.0)
	assert_eq(hot[2], 0.0, "it stops at the first body")
	assert_eq(get_tree().get_nodes_in_group(&"player_projectile").size(), 0)


func test_the_boss_bar_is_clear_of_the_passives_bar() -> void:
	await _boot()
	await wait_physics_frames(2)
	var bar := Rect2(game.hud.position + Vector2(game.hud.boss_bar_at()), Vector2(KitStage.BAR_W + 22, 21))
	var buffs := Rect2(game.buff_bar.position, Vector2(game.buff_bar.size()))
	assert_false(bar.intersects(buffs), "the boss bar %s is not under the passives bar %s" % [bar, buffs])
	var status := Rect2(game.hud.position + Vector2(game.hud.status_at), Vector2(1, KitReadout.BAR_H))
	assert_gte(bar.position.y, status.end.y, "under the top row")
