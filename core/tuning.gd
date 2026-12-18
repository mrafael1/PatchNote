extends Node
## Autoload "Tuning". Every non-rule constant lives here (PLAN 12).
## Rule defaults live in core/base_rules.tres; per-mutation numbers on each mutation resource.

# --- World units ---
const TILE := 48.0

# --- Collision layers (bit values; names are set in project.godot) ---
const LAYER_WORLD := 1 << 0
const LAYER_PLAYER_BODY := 1 << 1
const LAYER_ENEMY_BODY := 1 << 2
const LAYER_PLAYER_HURTBOX := 1 << 3
const LAYER_ENEMY_HURTBOX := 1 << 4

# --- Player ---
var player_speed := 330.0
var player_accel := 3200.0
var player_friction := 3600.0
var handover_slide_mult := 3.0       ## M47.7b: the handover slide's speed, times the normal speed
var handover_slide_cap := 2.0        ## M47.7b: ... and a safety only, seconds of game time: a wall ends every slide
                                     ## from S1's start sooner (the longest, left or right, takes about 1.7 s)
var player_max_hp := 5
var player_hit_invuln := 0.5   # M102: 0.8
var shoot_cooldown := 0.18
var dash_distance := 3.5 * TILE
var dash_time := 0.2   # M102.3 (owner 2026-12-09): 0.15, a dash easier to see; the same distance, so also 0.2 s of invulnerability
var dash_cooldown := 0.8   # M102 tried 0.6; owner 2026-12-09: 0.8 was the sweet spot
# The campaign's other dashes (PLAN v8 6.8, fork_dash; owner G13). Classic is the three above.
var grapple_range := 7.0 * TILE       ## the hook's box cast reaches a wall this far
var grapple_cone_deg := 12.0          ## tried at 0, +-1x, +-2x this angle off the move direction
var grapple_speed := 1400.0           ## the pull, px/s; it lands 2 px short of the wall, at rest
var grapple_cooldown := 1.1
var grapple_miss_cooldown := 0.4
var grapple_latch := 0.3              ## under gravity, hangs this long on a side wall
var grapple_aims := false             ## true: the hook follows the aim, not the move direction
var teleport_distance := 4.0 * TILE   ## steps back by 8 px down to one tile to find a free spot
var teleport_cooldown := 1.3
var teleport_iframes := 0.25

# --- Enemies ---
# Walkers read "<archetype>_<name>": chaser_* and tank_*.
var chaser_speed := 240.0   # M102: 190
# M102.1: the beetle's lunge (a plain chaser, not a split's mini): close and in sight it stops, shows
# its lane, jumps along it, then rests. An attack to dash through, not only a body to kite.
var chaser_lunge_range := 2.6 * TILE
var chaser_lunge_tell := 0.4
var chaser_lunge_speed := 640.0
var chaser_lunge_distance := 3.4 * TILE
var chaser_lunge_rest := 0.6
var chaser_lunge_every := 1.4      # seconds of walking between two lunges
var chaser_lunge_first := 0.5      # the first one waits this long plus up to chaser_lunge_stagger (gameplay_rng), so a pack never jumps as one
var chaser_lunge_stagger := 0.9
var chaser_hp := 3.0
var chaser_contact_damage := 1.0
var chaser_hop_cooldown := 0.5
var chaser_knockback_scale := 1.0
var tank_speed := 125.0   # M102: 105
var tank_hp := 9.0   # M120 (owner balance pass: the Troy Horse, CardFoes' trojan, -25%): 12.0
var tank_contact_damage := 1.0
var tank_hop_cooldown := 2.0
var tank_knockback_scale := 0.2
# Bomber (PLAN v5 3): walks in, stops near the player, telegraphs, blows up (hurts
# everyone in range, enemies too) and dies. Shipped by the enemy_bomber change.
var bomber_speed := 200.0   # M102: 165
var bomber_hp := 2.0
var bomber_contact_damage := 0.0  # it hurts by its blast only
var bomber_hop_cooldown := 0.6
var bomber_knockback_scale := 0.8
# Centre distance at which it stops and lights its fuse. Inside the blast's reach (radius
# plus the 12 px body margin), so standing still gets hit; 0.6 s is time to step away.
var bomber_trigger_range := 1.3 * TILE
var bomber_windup := 0.45   # M102: 0.6
var bomber_blast_radius := 1.6 * TILE
var bomber_campaign_blast_radius := 2.0 * TILE   # (campaign, owner G13: a bit bigger)
var bomber_death_fuse := 0.3   # (campaign: a killed bomber blinks this long, then blows)
var bomber_blast_damage := 1.0
var bomber_blast_knockback := 360.0
# The lancer (PLAN v6 3): walks in, stops, telegraphs a line, then charges along it
# through everyone on it (enemies take its hit too, enemy faction, like the bomber).
var lancer_speed := 165.0   # M102: 140
var lancer_hp := 3.0
var lancer_contact_damage := 1.0
var lancer_hop_cooldown := 0.6
var lancer_knockback_scale := 0.6
var lancer_trigger_range := 5.5 * TILE
var lancer_windup := 0.52   # M102: 0.7
var lancer_charge_speed := 720.0
var lancer_charge_distance := 8.0 * TILE
var lancer_recover := 0.75   # M102: 1.0
var lancer_charge_damage := 1.0
var shooter_speed := 150.0
var shooter_hp := 2.0
var shooter_fire_interval := 1.5   # M102: 1.8 to 1.35; M102.1: 1.5 with the fan
var shooter_windup := 0.4   # M102.1: a readable tell (0.35 before M102, 0.27 in it)
var contact_warn_range := 1.5     # tiles beyond contact reach at which a walker shows its red rim
var shooter_projectile_speed := 380.0   # M102: 320 (a walking player, 330, outran it); M102.1: 380, the fan does the work
var shooter_fan := 3              # M102.1: bullets a shot (an even fan around the aim)...
var shooter_fan_deg := 32.0       # ...this wide
var shooter_first_shot := 0.9     # M102.1: no shot this long after it appears (the room's grace is 0.7)...
var shooter_stagger := 0.7        # ...plus up to this (gameplay_rng), so two spies never fire as one
var card_hold_strafe := 0.4         # M107: a ranged enemy holding its ground strafes at this share of its speed
var card_run_time := 0.45           # M107: the spy and the pointer run from a player inside shooter_near this long...
var card_run_mult := 2.0            # ...at this times their speed...
var card_run_cd := 1.5              # ...then not again for this long (you can catch them)
# M120 (owner balance pass, 2026-12-13): ranged enemies read fairer.
var card_ranged_run_stage := 2      # the spy and the pointer only run (card_run_*) from this stage_no on (0 KEY STAGE, 1 THE BOARD: shown STAGE 1-2 never)
var card_ranged_cd_mult := 1.25     # every ranged common's attack cooldown times this, all stages (spy, pointer, tear, dead pixel, lagspike, ping, merge); tells unchanged
# M120 (owner 2026-12-13: "epic from stage 1 & 2 should stay in the center of their room").
var card_epic_anchor_stage := 1     # the virus elite of stage_no 0-this (shown STAGE 1-2) spawns at its room's centre and stays there...
var card_epic_leash := 0.75 * TILE  # ...walking back once pushed further than this from it (knockback, the hook); it still turns, tells and throws its rings
var shooter_near := 5.0 * TILE    # closer than this: back off
var shooter_far := 8.0 * TILE     # M107: no longer read (a shooter holds while it sees the player in range)
var shooter_range := 13.0 * TILE
# M50.3c (PLAN v9 1.9): the three S10 enemies. Their HP, size and speed are variant data
# (enemies/variants/*.tres); these are the numbers their behaviour reads.
var shielder_turn_deg := 90.0     # degrees a second its shield turns toward the player
var sniper_band_tiles := 3.0      # it keeps keep_range .. keep_range + this many tiles away
var sniper_range_tiles := 18.0    # it aims from up to this far, with a clear line
var sniper_fire_interval := 2.7   # seconds between two shots (the telegraph is inside it)
var sniper_shot_speed := 1400.0   # px/s
var swarm_spread := 44.0          # px: a pack's members land this far around its marker
# M50.3c: edit_hot_edges. The band is this many tiles inside the arena's border.
var hot_edge_tiles := 2
var hot_edge_tick := 1.0          # game seconds stood in the band for one hit
var hot_edge_damage := 1.0
var enemy_accel := 1400.0         # low enough that knockback is visible
var contact_range := 40.0
var player_hit_knockback := 320.0
var enemy_separation_radius := 36.0
var avoid_probe := 1.5 * TILE     # how far ahead walkers look for walls without gravity

# --- Spawner ---
var spawn_interval_start := 1.6
var spawn_interval_end := 1.0
var spawn_ramp_time := 120.0
var spawn_min_distance := 8.0 * TILE
var spawn_shooter_chance := 0.25
var spawn_tank_chance := 0.08   # M30: 0.15 cut the all-shipped mortal median by 27% (PLAN v5 4.9)
var spawn_tank_delay := 30.0
var spawn_bomber_chance := 0.12
var spawn_bomber_delay := 40.0
var spawn_lancer_chance := 0.1
var spawn_lancer_delay := 35.0
## A new save spawns only these (PLAN v5 2.3, read through Unlocks.enemies from M28).
var starter_enemies: Array[StringName] = [&"chaser", &"shooter"]
var chaser_headroom := 3.7 * TILE  # free space a chaser needs above it to hop up
var stuck_time := 2.0
var wander_time := 1.5

# --- Gravity / jump (starting values, tuned at the gravity gate) ---
var jump_velocity := 790.0        # apex about 3.6 tiles; ledges are 3 tiles apart
var air_jump_factor := 0.85
var landing_min_speed := 250.0   # slower touchdowns do not count as a landing event
var fall_gravity_mult := 1.4
var terminal_fall_speed := 900.0
var jump_cut_factor := 0.4
var coyote_time := 0.10
var jump_buffer := 0.10

# --- Hop (jump on the height axis, used when there is no gravity) ---
var hop_time := 0.35
var hop_height := 44.0            # visual only: how far the sprite lifts at the apex
var hop_impact_speed := 400.0     # impact reported by player_landed after a hop

# --- Auto attack ---
var auto_attack_range := 12.0 * TILE

# --- Camera (presentation) ---
var camera_lookahead := 0.12      # share of the view the camera leads toward the aim
var camera_lookahead_lerp := 4.0

# --- Projectiles ---
var projectile_speed := 900.0
var projectile_lifetime := 3.0
var bounce_restitution := 0.8
var projectile_knockback := 240.0

# --- Hard caps (enforced by RunState.spawn) ---
var hard_max_enemies := 150
var hard_max_projectiles := 200
# PLAN v9 1.4 (M45b): path sessions only split it (their sum is hard_max_projectiles); Stage 1
# and the legacy loop keep the combined cap above.
var player_projectile_budget := 140
var enemy_projectile_budget := 60
var max_split_generation := 1   # enemies at this generation never split again
var hard_max_pickups := 60       # PLAN v9 1.6 (M45a): pickups' own cap (gems merge first)

# --- Booster packs (M50.6, Arsenal) ---
var pack_rare_weight := 0.5       # a rare weapon's card weighs this much of a common one's
var pack_held_weight := 2.0       # a held weapon's card weighs this much more (after card 1)
var pack_nudge_at := 3            # the AI says the path's pack_stack_line at this many stacked
var pack_stack_max := 99          # the stack never counts past this (the HUD's two digits)
# M64.7 (PLAN v10.3 0.15.1 item 8, owner 2026-11-30): this many stacked packs of one tier melt
# into one of the next (3 packs -> GOLD, 3 gold -> PLATINUM; platinum is the top and just stacks).
var pack_merge_at := 3
var pack_gold_gain := 3           # a gold pack's pick gives +3 ranks (a new card joins at rank 3)
var pack_plat_gain := 5           # a platinum pack's pick gives +5 (a new card joins at rank 5)
# A gold or platinum pack's rare weapon weighs this much of a common one's (each such pack also
# shows at least one rare; on the show's pool a card is rare about 0.45 of the time).
var pack_tier_rare_weight := 1.5
# M64.8 (PLAN v10.4 0.15.3 item 6): Arcade's "packs, still closed" nudge waits for a pack held
# unopened this long (game seconds, unbroken), so a pack just earned is never pointed at.
var pack_nudge_held_s := 10.0
# M64.4 (the flow review's D1): in a flow chapter (the genre's show) a pick panel (a pack, a
# level-up) opens at least this long after the last one closed (game seconds), so the show is not
# a stream of pauses. Sessions outside the flow (S8-S11, the v6 loop) never wait.
var flow_pick_gap := 2.5

# --- The hot reload (M69a, PLAN 0.14.1 item 3, Survival) ---
# While a magazine gun reloads, a sweep runs over its reload (the weapon's own reload_s: 1.2 s at
# rank 1, so no press is today's plain reload). The gold zone is a fixed tick window from the
# reload's start (no RNG): R inside it reloads at once and makes the next hot_rounds shots hot
# (each a small blast); R outside it jams the reload for hot_reload_jam_s more. One press a reload.
var hot_reload_gold_at_s := 0.5       # the gold zone starts this long into the reload (tick 30)
var hot_reload_gold_s := 0.2          # and lasts this long (12 ticks)
var hot_reload_jam_s := 0.45          # R outside the gold: the reload takes this much longer
var hot_rounds := 2                   # a perfect reload's hot shots
var hot_round_damage_mult := 1.5      # a hot round's blast damage, times the shot's damage
var hot_round_blast_tiles := 1.1      # its blast radius, in tiles
var hot_round_size_mult := 1.6        # visual only: a hot round reads bigger

# --- The draw shot (M69b, PLAN 0.14.1 item 1, Arcade) ---
# While the card in hand fires, the holstered card charges (a ring around its slot). Full, a switch to
# it (Q, 1, 2) makes its next shot its draw shot: a signature version of that card (DrawShot.SHAPES).
# A switch without a full ring is today's quick-draw only. No RNG.
var draw_charge_s := 3.0              # seconds of firing the other card to fill a holstered card's ring
var draw_shot_damage_mult := 2.0      # a draw shot's damage, times the shot's (in place of quick-draw's)

# --- Pickups (PLAN v9 1.6, M45a) ---
var pickup_pull_gem := 3.0 * TILE      # gems fly to the player from this close
var pickup_pull_other := 0.6 * TILE    # other pickups only from this close
var pickup_fly_speed := 600.0          # px/s while pulled
var pickup_take_radius := 0.5 * TILE   # the player takes it within this
var pickup_lifetime := 14.0            # seconds (gems never expire)
var pickup_blink := 3.0                # blinks for its last seconds

# --- Transition ---
var wall_bounce_kick := 240.0       # rule edit wall_bounce (PLAN v8 1.4): px/s pushed off the wall
var wall_bounce_restitution := 0.6  # share of the speed into the wall that comes back
var wall_bounce_cooldown := 0.3     # game seconds between two bounces of one body
var edit_gravity_grace := 1.5       # no contact damage this long after a gravity edit flips (M42 E2: 0.5 -> 1.5)
var health_added_grace := 2.5    # campaign: no bite this long after the AI adds `health` (M39.2)
var grace_time := 1.5             # enemies deal no damage for this long after a gravity change
var transition_long := 0.8        # mode switch; 0 applies instantly (tests)
var transition_short := 0.3
var toast_time := 2.2             # how long the AI line stays up after a patch

# --- Director ---
# Pacing for the ~3 min v0.0 run (PLAN v5 2.1), retuned at M28 from bot sweeps (16 seeds,
# --fresh): 3 small prompts, then the 45 s release-candidate wave.
# One meter since the owner's feedback after M34 (2026-11-22): time fills it in
# prompt_max_gap, each counted kill adds prompt_kill_seconds, and a prompt never opens
# sooner than the minimum gap. Bot sweeps (16 seeds): prompts at 37/83/129 s (the old
# schedule was 40/88/136), invincible runs 174 s, mortal fresh 104.5 s (was 108.9; a 65 s
# first meter gave 88 s: the first prompt's heal came too late). A player who kills
# faster than the bot gets the patches sooner.
var first_prompt_min_gap := 20.0  # game seconds before the first prompt may open
var prompt_min_gap := 20.0
var first_prompt_max_gap := 55.0  # the first meter: few enemies yet, so a shorter one
var prompt_max_gap := 80.0        # time alone fills the meter in this long
var prompt_kill_seconds := 1.0    # each counted kill is worth this much waiting
var prompt_incoming_at := 0.85    # the HUD announces the patch from this much meter
var prompts_per_run := 3
var offer_size := 3
var hotfix_heal := 1.0            # HP restored by every applied patch
var prompt_input_delay := 0.5     # the prompt ignores input for this long after opening
# Rollbacks (PLAN v4 1.3, option D): AI patches only. Parked in v5 (PLAN v5 1.3): the
# run starts with no charge; only tests grant charges.
var rollback_charges_start := 0
var rollback_charges_per_stage := 1

# --- Run loop ---
var stage_clear_time := 2.5       # PLAN v6 4: the beat between two stages (field cleared)
var stage_start_grace := 1.5      # enemies deal no damage this long into the next stage
var count_hp := 440.0             # M65a: THE COUNT's HP (its forehead number), before the path's boss_hp_mult
var rc_duration := 45.0           # the "release candidate" wave after the last prompt
var rc_spawn_rate := 1.6          # spawner phase multipliers during that wave
var rc_spawn_cap := 1.5
var report_delay := 1.0           # game time between the end of the run and the report
# The first builds miss a basic (PLAN v5 4.8): their run is a short smoke test with no
# prompts, survived when this much game time has passed.
var smoke_test_duration := 20.0
# Without movement the AI gives up early (owner, 2026-11-22): it says so at this much
# game time, with most of the countdown still on the clock, and the run ends once the
# line has had smoke_stop_read seconds on screen.
var smoke_stop_time := 5.0
var smoke_stop_read := 2.0

# --- Dev session (PLAN v5 4) ---
var session_cards := 3            # cards in a 3-changes session
var agenda_min_available := 2     # a session showing at least this many cards has one agenda card
# 0 since the owner feedback after M34: questions are the player's (big features only);
# the AI builds the in-run patches itself (DevSession IMPLEMENT).
var ai_own_ship_every := 0        # every Nth session the AI also answers a fork; 0 = never
# The AI answers a fork only when this many ready non-mockup forks are left after the
# pick, so it never takes the player's last question (PLAN v6 1.2, M31).
var ai_fork_min_ready := 2
# The Rework card shows once this many forks are answered and the shelf is not empty
# (PLAN v6 1.2).
var rework_after_forks := 2

# --- Taste (adaptive offers) ---
var agenda_cards := 1             # cards per offer the AI picks against the player's taste
var agenda_cards_unrated := 2     # after a run whose report was not rated: the AI takes free rein

# --- Big patches (PLAN v3) ---
var motion_smoothing := 0.1       # B1: real seconds for the motion factor to follow the player
var motion_pulse := 0.15          # B1: real seconds of full-speed time after a shot or dash
var grid_shot_tiles := 2          # B2: tiles an enemy shot moves per turn
var grid_shot_turns := 8          # B2: turns an enemy shot lives
# B2: turns a grid shooter waits after firing before it may aim again. It fires, waits
# these turns, aims for one: a shot every 7 turns, 1.75 s of game time at a 0.25 s turn,
# close to shooter_fire_interval (1.8 s) / turn_duration.
var grid_shooter_cooldown := 6

# --- The Game Card run (PLAN 0.16, M71a) ----------------------------------------------------
var card_hearts := 4                 # the raw start's hearts
var card_hearts_cap := 8             # M71c.1: a level's tile is +1 heart up to this many containers, then +damage
var card_rank_cap := 5               # M71c.1: the card run's top weapon rank, on the deep curve (2 and 4 unlock a mechanic, 3 and 5 are damage x1.5 and x2)
var card_rooms := 9                  # rooms in a stage: start, normals, one elite, one fountain, the boss (M71c: 7 left 3 fights)
var card_room_enemies := 3           # a normal room next to the start has this many...
var card_room_enemies_per_depth := 1 # ...plus this many per room further from it
var card_room_enemies_max := 7
# M103 (owner 2026-12-09: enemies die too fast; shown STAGE 2 and later still easy). Inside numbers.
var card_hp_all := 1.3               # every common enemy's HP times this (elites and bosses keep their own)
var card_stage_hp: Array[float] = [1.0, 1.15, 1.3, 1.5, 1.7, 2.05, 2.3]   # M155 (owner 2026-12-18, mockup v56b: the gun bench lifts damage, the late stages answer; was 1.45, 1.6, 1.75, 1.9 from stage 4). M120 (owner balance pass: the growth cut 25%, 0.2 to 0.15 a stage; was 1.0-2.2) ...then times this by stage (KEY STAGE, BOARD, HEAP, KERNEL; M110a: RASTER; M111a: NETWORK; M112a: SOURCE)
var card_beetle_hp := 0.7           # M120 (owner balance pass: the Ladybug, CardFoes' beetle, base HP -30%, every stage)
var card_s1_enemies := 1.15          # THE BOARD's fight rooms: enemies times this (its cap one more)
var card_aggro_delay := 0.4          # M105: a room's enemies go about their business this long after the player comes in (or until hurt)
var card_idle_rate := 1.6            # ...their sway's pace (radians a second)...
var card_idle_wish := 0.3            # ...and its share of their speed
var card_spawn_gap := 8.0            # M105: a spawn closer than this many tiles to the player moves to its mirror across the room
var card_carry_speed := 1.4         # M106 carrier boosts: MOVE / TIME: speed times this...
var card_carry_fire := 0.67          # ...CONTROL / FORGE: a shooter's cooldown times this...
var card_carry_fire_speed := 1.2     # ...(a walker: speed times this instead)...
var card_carry_fire_hp := 1.3        # ...and HP times this
var card_carry_hp := 2.0             # ...LOOT / MAP: HP times this
var card_carry_size := 1.3           # ...RISK / CHAOS: drawn and boxed this much bigger...
var card_carry_big_hp := 1.5         # ...with HP times this
var card_recompiles := 1             # M113.1: the mascot's recompiles a stage (its plate reads used/this)
var card_room_grace := 0.7           # seconds no enemy hurts after a room is entered
var card_bits_per_kill := 2          # bits an enemy drops
# M84 (PLAN 0.18, the friends playtest): the NORMAL difficulty, a set of multipliers on WorldRules
# (Difficulty.apply; EASY is the identity: the game as it was). Bosses read none of them.
var card_normal_enemies := 2.0       # ...a fight room's common enemies times this (M85, owner 2026-12-06: x2; M84 had 1.5)
var card_crowd_gap := 5              # M85: a crowd's extra stands at least this many tiles (Manhattan) from every other enemy, where the room has the space
var card_normal_cooldown := 0.8      # ...enemy attack / fire cooldowns times this (about -20%)
var card_normal_pause := 0.8         # ...enemy aim / wind-up pauses times this
var card_normal_speed := 1.1         # ...enemy move speed times this (about +10%)
var card_heart_chance := 0.08        # ...and its chance to drop a heart (loot_rng)
var card_door_swap := 0.32           # seconds a room transition takes (real time)
# The Game Card's modules (M71b)
var card_slots := 4
var card_backup_invuln := 1.5       # M126: seconds of i-frames after BACKUP SAVE's revive
var card_offer_first := 1            # an offer after this many cleared rooms...
var card_offer_every := 2            # ...then after every this many more
var card_mods_lead_until := 3        # M106.1: before this stage (internal; 3 = shown STAGE 4) a stage offers more modules than upgrades
var card_upgrade_offer_chance := 0.25  # M85: from stage 2 on (shown), an offer after the stage's first upgrade is an UPGRADE chip this often (pick_rng)
var card_offer_reach := 2.0 * TILE   # how close the player stands to take it
var card_hits_reactive := 2          # hits taken in a room that make the offer "see attacks coming"
var card_slow_clear_s := 25.0        # a clear slower than this makes the offer "more firepower"
var card_pack_every := 6             # Booster: kills a pack
var card_pack_stack := 3             # Booster: packs that wait at most
var card_mag_default := 6            # rounds in a magazine (M71b.1: every weapon of the card run)...
var card_mag_shotgun := 4            # ...and in the shotgun's
var card_mag_launcher := 2           # ...the launcher's
var card_mag_laser := 8              # ...the laser's
var card_reload_s := 1.3             # seconds a plain reload takes (a perfect one ends at the gold window)
var card_shot_grace := 4.0           # world px a player's shot is fatter than its ray, against the drawn enemy
var card_slow_factor := 0.4          # Slow motion: the time scale while held
var card_slow_player := 0.7          # M78c: ...and the player's own speed (move, fire rate, reload, his shots): classic bullet time (prototype and STEP MODE; M117.6: 1.0 and overclocked have their own below)
var card_slow_drain := 0.45          # ...meter spent per real second
var card_slow_refill := 0.22         # ...meter back per real second
var card_slow_min := 0.15            # ...meter needed to start
var card_gold_hp := 1.5              # Gold: enemy HP times this
var card_gold_bits := 3              # Gold: the reel's coin
var card_gold_gem_bits := 6          # ...its gem
var card_gold_spin_s := 0.4          # ...seconds the reel turns (presentation; M71c.1: the room's reel pop turns as long)
var card_combo_bullet_refund := 0.12 # M78a BULLET TIME (Slow motion touching Anticipation): meter back per kill made in slow motion (replaces TIME x2)
# M78b (PLAN 0.17): the design's other five combos.
var card_parry_reach := 1.0 * TILE    # PARRY BLINK (Teleport + Parry, M117.6; was Teleport + Anticipation): an enemy shot this near the blink's line is reflected...
var card_parry_speed := 1.25          # ...flying back at this times its speed...
var card_parry_damage := 2.0          # ...as the player's, this hard; a telling enemy this near the line takes it as a hit
var card_deadeye_targets := 3         # DEAD-EYE (Quick-draw touching Slow motion): a draw shot fired in slow motion splits to this many nearest enemies
var card_roulette_weights: Array[int] = [2, 3, 3, 2]   # ROULETTE ROUTE (Path touching Gold): the reel's odds for FIGHT / CACHE / ELITE / RESTORE (a luck draw on loot_rng)
# M128 (owner 2026-12-14, mockup v43): STRATEGY MODE (Slow motion + Anticipation + Path, anywhere): fights are turns.
var card_strategy_move := 5.0 * TILE   # a MOVE on your turn: a click inside this ring (80 art px)...
var card_strategy_dash := 130.0 * 3.0  # ...or a DASH inside this one (130 art px): it clears the enemy shots on its line...
var card_strategy_dash_clear := 27.0   # ...within this of it (world px, 9 art px)...
var card_strategy_actions := 3         # M132.4: your turn's actions, any mix: MOVE, DASH, SHOT (it lands at once), RELOAD cost 1 each
var card_strategy_enemy_s := 1.0       # END TURN: the world runs this many seconds of normal game time, then it is your turn again
var card_strategy_hit_r := 24.0        # Anticipation's forecast: a shot passing this near a spot hits it (world px)...
var card_strategy_bite_r := 42.0       # ...a walker ending this near it bites it
var card_strategy_big_dmg := 1.6        # M128.2: in a turn fight elites, champions and bosses take this much damage (their HP x0.625)
var card_squad_move := 4.0 * TILE      # M132.3 STRATEGY SQUAD: a monster's MOVE (M132.4: in the SQUAD phase), a ring this wide (world px; a monster
                                       # walks 300 px/s, so ~0.65 s of its walk: a tile under yours, the team keeps round you)
var card_squad_actions := 2            # M132.4: each monster's actions in the SQUAD phase (after your turn), any mix of MOVE / ATTACK
# M80 (PLAN 0.17, owner picks 2026-12-04): five more combos. First guesses, to tune by play.
var card_yeet_speed := 1100.0         # YEET (Grapple touching Crates): a hooked crate flies along the pull this fast (world px a second)...
var card_yeet_range := 8.0 * TILE     # ...this far at most (then it breaks where it is)...
var card_yeet_damage := 5.0           # ...and the first enemy it meets takes this (the crate breaks on it; M117.6 owner: 3 -> 5, the crate is thrown by a click now)
var card_credit_limit := 40           # PAY TO WIN (Bank touching Shop): the Shop sells on credit up to this many bits of debt
var card_noon_s := 3.0                # HIGH NOON (Quick-draw touching Timer): a fight room's first seconds, the holstered ring kept full...
var card_noon_par_s := 1.0            # ...and each draw-shot kill adds this many seconds to the par
var card_panic_packs := 1             # PANIC ROOM (Locked room touching Booster): packs the sealed room's cache adds to the Booster's stack
# M73: the second batch of modules (all first guesses, untuned) and the stage chain.
var card_stages := 6                 # the last stage's number (M79a: stage 2 is THE HEAP; M81a: 3 is THE KERNEL; M110b: 4 is THE RASTER; M111b: 5 is THE NETWORK; M112b: 6 is THE SOURCE). M85: the run starts at
                                     # stage 0, the KEY STAGE, so a run has card_stages + 1 stages, shown as STAGE 1-7
var card_quick_stages := 3           # M120.1 (owner 2026-12-13): the hub's RUN 1-4 drive ends after this stage (ROOT, THE KERNEL: the run before M110b)
var card_key_stage_keys := 2         # M85: the KEY STAGE's armory door needs this many stage keys (one per epic room)
# M79a (v15 stages_design.md 3, owner 2026-12-04): stage 2, THE HEAP. First guesses, to tune by play.
var card_stage_rooms: Array[int] = [9, 11, 13, 13, 13, 15]   # rooms in stages 1, 2, 3 (owner: 9 / 11 / 13; stage 1 keeps card_rooms); M110a: stage 4, 13; M111a: stage 5, 13; M112a: stage 6, 15
var card_s2_enemies := 1.45          # a stage 2 fight room's enemies times this (a pair of racers counts 2)
var card_s2_enemies_max := 10         # M103: 9 -> 10
var card_s2_hp := 1.25               # the stage 1 kinds' HP in stage 2 times this (the S2 kinds have their own)
var card_s2_bits_every := 4          # bits x1.25 in stage 2: every this many kills drop one more bit (a fixed cycle)
var card_s2_heap_share := 55         # a mixed room's draw, out of 100: a S2 kind (else beetle, trojan, bomb, spy)
var card_s2_chip_rooms := 4          # 1 fight room in this many holds a loose chip on the floor...
var card_s2_mimic_chips := 3         # ...and 1 chip in this many is a mimic
var heap_tell := 0.75                 # the S2 kinds' tells times this (never under heap_tell_min)
var heap_tell_min := 0.38
var heap_leak_hp := 3.0              # MEMORY LEAK: HP at size 0...
var heap_leak_hp_step := 1.5         # ...plus this per size (3 sizes)
var heap_leak_speed := 144.0         # ...0.6 x the chaser's
var heap_leak_grow_s := 4.0          # ...it grows one size every this many seconds alive
var heap_leak_drip_s := 2.5          # ...and drops a puddle every this many seconds
var heap_leak_puddles := 6           # ...at most this many (the oldest dries first)
var heap_leak_puddle_r := 24.0       # ...a puddle's half width, world px (its half height is 2/3 of it)
var heap_leak_slow := 0.6            # ...the player's speed in a puddle times this (a dash ignores it)
var heap_racer_hp := 3.0             # RACE CONDITION (a pair): each one's HP
var heap_racer_speed := 200.0
var heap_racer_side := 4.5 * TILE    # ...they spread this far either side of the player
var heap_racer_trigger := 1.2 * TILE # ...and lock their lanes once both are this close to their posts (or after heap_racer_wait)
var heap_racer_wait := 2.5
var heap_racer_tell := 0.8           # ...the two lanes show this long
var heap_racer_dash_s := 0.35        # ...then both lunge, arriving together after this long
var heap_racer_over := 1.5 * TILE    # ...running on this far past the locked spot
var heap_racer_recover := 0.9
var heap_racer_lock_s := 1.2         # kill one: the other deadlocks this long...
var heap_racer_lock_mult := 2.0      # ...and takes this much damage
var heap_collector_hp := 14.0        # GARBAGE COLLECTOR: about a tank's
var heap_collector_speed := 120.0
var heap_collector_eat := 0.6 * TILE # ...it eats a bit this close
var heap_collector_bonus := 1.25     # ...killed, it drops what it ate times this
var heap_collector_tell := 0.6       # ...no bits left: it walks at you and slams its lid (tell)...
var heap_collector_reach := 1.9 * TILE   # ...in a cone this long...
var heap_collector_arc := 80.0       # ...this wide (degrees)
var heap_collector_rest := 1.0
var heap_fork_hp := 8.0              # FORK: its HP
var heap_fork_speed := 120.0
var heap_fork_keep := 4.5 * TILE     # ...it keeps this far from the player
var heap_fork_every := 2.8           # ...forks every this many seconds...
var heap_fork_tell := 0.7            # ...after this tell (the port fills, the landing spots show)
var heap_fork_threads := 2           # ...this many threads a fork...
var heap_fork_max := 6               # ...at most this many alive
var heap_thread_hp := 1.0            # a thread: one HP, runs at you
var heap_thread_speed := 250.0
var heap_pointer_hp := 3.0           # DANGLING POINTER
var heap_pointer_speed := 140.0
var heap_pointer_lag := 0.5          # ...it marks where the player stood this long ago...
var heap_pointer_every := 1.9        # ...this often...
var heap_pointer_tell := 0.6         # ...then fires at the mark after this long
var heap_pointer_shot := 560.0       # ...a fast square packet
var heap_pointer_splash := 0.75 * TILE   # ...that hurts enemies standing this close to the mark...
var heap_pointer_ff := 2.0           # ...this much
var heap_packet_speed := 400.0       # the S2 kinds' square packets
var heap_mimic_hp := 6.0             # the plain MIMIC (a chip on the floor that bites)
var heap_mimic_speed := 230.0
var heap_mimic_wake := 1.1 * TILE    # ...it wakes when the player comes this close (or a shot hits it)
var heap_mimic_tell := 0.5           # ...its lunge tell
var heap_mimic_lunge := 620.0        # ...and the lunge's speed
var heap_mimic_bits := 8             # ...killed, it bursts into this many bits (its data cache)
var card_offline_s := 4.0            # brief module loss (shared with stage 3): a bay goes offline this long...
var card_offline_oc := 0.5           # ...an overclocked chip resists: this share of it
# M79b: stage 2's elite, the WARDEN (v15 3.3): the virus core in a ring of memory plates.
var heap_warden_hp := 30.0
var heap_warden_speed := 60.0         # it walks slowly
var heap_warden_knockback_scale := 0.15
var heap_warden_spin := 60.0          # the ring's turn, degrees a second
var heap_warden_plates := 3
var heap_warden_gap := 40.0           # a gap's width in degrees...
var heap_warden_gap_cracked := 75.0   # ...once a plate has cracked off
var heap_warden_radius := 66.0        # the plates' ring (world px)
var heap_warden_every := 5.0          # seconds between plants
var heap_warden_tell := 0.7           # ...the plant's tell (x heap_tell)
var heap_warden_stream := 5           # packets out of each gap a plant
var heap_warden_stream_dt := 0.14
var heap_warden_shot := 260.0
var heap_warden_cracked_speed := 1.3  # the streams' speed once cracked
var heap_warden_crack := 0.5          # a plate cracks off at this share of its HP
# M79b: stage 2's boss, DEFRAG (v15 3.4): a head and seven blocks.
var heap_defrag_hp := 150.0           # (the VIRUS has card_boss_hp 130)
var heap_defrag_blocks := 7
var heap_defrag_gap := 60.0           # world px between two blocks
var heap_defrag_armour := 0.2         # what an unlit block (and the shut head) takes
var heap_defrag_lit_hits := 6         # hits on the lit block move the light one block on
var heap_defrag_open_s := 2.0         # the head opens this long when the light reaches the tail...
var heap_defrag_open_mult := 2.0      # ...and takes this much damage
var heap_defrag_speed := 145.0        # the crawl
var heap_defrag_accel := 420.0        # M79c: the crawl speeds up, slows and turns this fast (px/s^2: round corners, no stop-start)
var heap_defrag_idle := 0.85          # seconds between two attacks (phase 1)
var heap_defrag_volley_tell := 0.4    # the side volley's flank ticks
var heap_defrag_wave_dt := 0.08       # ...a block after the other, head to tail
var heap_defrag_bite_tell := 0.8      # the bite's LANE (x heap_tell)
var heap_defrag_bite_speed := 880.0   # M79c: the strike eases out: it leaves at 4/3 of this, lands at 0 (2/3 on average)
var heap_defrag_bite_reach := 560.0
var heap_defrag_bite_live := 1.0      # the lane stays live while the body follows
var heap_defrag_shift := 0.4          # a phase change (no damage)
var heap_defrag_phase3 := 0.25        # phase 2 from 0.6 (DefragBoss.phase_mark), phase 3 from this
var heap_defrag_gather_s := 0.7       # the sweep: the blocks gather along the wall...
var heap_defrag_gather_speed := 1100.0
var heap_defrag_bar_s := 0.75          # ...the WALL BAR fills...
var heap_defrag_sweep_speed := 720.0  # ...the row slides across...
var heap_defrag_pile_s := 3.0         # ...then it rests in the pile
var heap_defrag_peek_every := 3.0     # the head peeks out of the pile...
var heap_defrag_peek_s := 1.0         # ...this long (the only time it takes damage in phase 2)
var heap_defrag_worm_speed := 180.0   # phase 3's short worms
var heap_defrag_worm_volley := 1.6    # ...their side volleys
# M81a (v15 stages_design.md 2 and 4): stage 3, THE KERNEL. First guesses, to tune by play.
var card_s3_enemies := 1.8           # a stage 3 fight room's enemies times this (a pair of racers counts 2)
var card_s3_deep := 4                # ...rooms this deep or deeper get one more (the design's "rooms 8-11: +1")
var card_s3_enemies_max := 12         # M103: 11 -> 12
var card_s3_hp := 1.5                # the stage 1 kinds' HP in stage 3 times this...
var card_s3_hp_heap := 1.2           # ...the stage 2 kinds' times this (their own HP is already x1.25)
var card_s3_bits_every := 2          # bits x1.5 in stage 3: every this many kills drop one more bit
var card_s3_share: Array[int] = [40, 30]   # a mixed room's draw, out of 100: a S3 kind, then a S2 kind (else beetle, bomb, glitch)
var card_s3_gravity_rooms := 2       # GRAVITY BUG: this many fight rooms a stage
var kernel_tell := 0.68               # the S3 kinds' tells times this (never under kernel_tell_min)
var kernel_tell_min := 0.38
var kernel_shard_speed := 420.0      # the S3 kinds' diamond shards
var kernel_rootkit_hp := 7.0         # ROOTKIT: its HP (it can be hit only while surfaced)
var kernel_rootkit_speed := 150.0    # ...the bump travels this fast toward the player...
var kernel_rootkit_dig_s := 2.2      # ...this long (or until this close)...
var kernel_rootkit_near := 1.5 * TILE
var kernel_rootkit_tell := 0.7       # ...then the floor cracks in a cross (x kernel_tell)...
var kernel_rootkit_reach := 3.5 * TILE   # ...whose four arms erupt this far...
var kernel_rootkit_width := 0.45 * TILE  # ...this wide either side of a line
var kernel_rootkit_up := 1.5         # ...it stays up this long (hittable), then dives
var kernel_stack_hp := 12.0          # STACK OVERFLOW: a tank walker's HP
var kernel_stack_speed := 90.0
var kernel_stack_pushes := 8         # ...every player bullet that hits it pushes a block; at this many it topples
var kernel_stack_tell := 1.0         # ...the lean (x kernel_tell)...
var kernel_stack_reach := 8.0 * TILE # ...the fall line's length...
var kernel_stack_width := 0.55 * TILE
var kernel_stack_ff := 3.0           # ...the fallen blocks hurt other enemies on the line this much
var kernel_stack_rest := 1.2
var kernel_jammer_hp := 5.0          # JAMMER
var kernel_jammer_speed := 130.0
var kernel_jammer_boot := 1.0       # M103: it boots this long as the room starts (radio rings), then reaches at once...
var kernel_jammer_range := 40.0 * TILE   # ...from anywhere in the room (M103: was 5 tiles) while the player is in sight...
var kernel_jammer_keep := 3.75 * TILE   # M103: it keeps this far from the player (was 0.75 x the old 5-tile range)
var kernel_jammer_charge := 1.2      # ...for this long (x kernel_tell): the beam reaches for the player...
var kernel_jammer_hold := 4.0        # ...then the bay is offline while the beam holds, up to this long
var kernel_jammer_rest := 2.0
var kernel_gwell_hp := 8.0            # WELL
var kernel_gwell_speed := 60.0
var kernel_gwell_every := 5.0         # ...every this many seconds...
var kernel_gwell_tell := 0.8          # ...4 short bars point inward (x kernel_tell)...
var kernel_gwell_pull_s := 2.5        # ...then it pulls the player and every bullet this long...
var kernel_gwell_pull := 150.0        # ...the player's drift toward it (world px a second)...
var kernel_gwell_bend := 0.0          # ...a bullet's turn toward it (world px a second, a second; M120 owner: gravity moves the player only, 0 = off; was 520)...
var kernel_gwell_reach := 7.0 * TILE  # ...within this reach
var kernel_mimic_hp := 7.0           # the hacked MIMIC: it copies a slotted module's tag
var kernel_mimic_speed := 250.0
var kernel_mimic_wake := 2.5 * TILE
var kernel_mimic_tell := 0.6
var kernel_mimic_bits := 10          # ...killed: twice the plain mimic's cache, about
var kernel_mimic_fakes := 5          # LOOT: fake bits that pop...
var kernel_mimic_fake_s := 1.0       # ...after this long
var kernel_mimic_zone_r := 1.6 * TILE    # TIME: the slow bubble's radius...
var kernel_mimic_zone_s := 4.0       # ...for this long; your shots in it go this fast:
var kernel_mimic_zone_slow := 0.5
var kernel_mimic_seal_s := 3.0       # MAP: the nearest door is sealed this long
var kernel_mimic_stream_s := 1.0     # CONTROL: a stream this long...
var kernel_mimic_stream_dt := 0.1
var kernel_grav_every := 8.0         # GRAVITY BUG: a flip every this many seconds...
var kernel_grav_lead := 2.0          # ...the first WALL BAR this long after the fight starts...
var kernel_grav_bar := 1.5           # ...the bar fills this long...
var kernel_grav_pull_s := 4.0        # ...then gravity points at that wall this long (a calm the rest of the 8 s)
var kernel_grav_flips := 3           # ...at most this many flips a room
var kernel_grav_player := 0.4        # the player's drift, times the player's speed (against it: 1 - this = 60%)
var kernel_grav_walker := 0.0        # walkers' drift (world px a second; M120 owner: gravity moves the player only, 0 = off; was 300)
var kernel_grav_bullet := 0.0        # enemy bullets curve toward the wall (world px a second, a second; M120: 0 = off; was 700)
var kernel_grav_bits := 260.0        # bits slide (world px a second)
var kernel_grav_grace := 1.5         # the engine's grace on each flip
# M81b (v15 stages_design.md 4.4): the KEYLOGGER, stage 3's elite.
var kernel_keylogger_hp := 36.0      # (the Warden has 30)
var kernel_keylogger_speed := 95.0   # it charges like a big beetle between replays
var kernel_keylogger_record := 3.0   # it records the player's last this many seconds of movement...
var kernel_keylogger_step := 18.0    # ...a footprint every this many world px
var kernel_keylogger_every := 6.0    # every this many seconds it replays the trail...
var kernel_keylogger_lane := 0.6     # ...a red LANE along the path this long (x kernel_tell)...
var kernel_keylogger_replay := 520.0 # ...then a line of shards travels it at this speed (world px a second)
var kernel_keylogger_shards := 5     # the line's shards
var kernel_keylogger_gap := 22.0     # world px between two shards of the line
var kernel_keylogger_width := 20.0   # the line hurts within this of the player
var kernel_keylogger_rush := 0.5     # at or under this HP the replay is a contact rush from its own spot...
var kernel_keylogger_rush_mult := 1.4 # ...at this times its speed (of the replay)
var kernel_keylogger_stall := 1.0    # standing still records nothing: the replay stalls this long ("?")
var kernel_keylogger_break := 3.0 * TILE   # a jump this long in one tick (a blink) leaves a gap
# M81b (v15 stages_design.md 4.5): ROOT, the final boss (entrance and phase 1, THE TALLY).
var kernel_root_hp := 170.0          # (DEFRAG has 150; the plates soak on top)
var kernel_root_entrance := 1.2      # the label rolls up 0000 -> the kill count; it cannot be hit
var kernel_root_plates_min := 2      # armour plates: this many...
var kernel_root_plates_at: Array[int] = [150, 300, 450]   # ...+1 from each of these kill counts...
var kernel_root_plates_max := 5      # ...at most this many
var kernel_root_plate_hp := 8.0      # a plate soaks this much, then breaks off
var kernel_root_speed := 90.0        # it drifts to its post at most this fast (world px a second)...
var kernel_root_accel := 240.0       # ...easing its speed this much a second
var kernel_root_idle := 1.15         # between two attacks
var kernel_root_echo_tell := 0.9     # ECHOES: the SPOTs this long (x kernel_tell)...
var kernel_root_echo_wave := 5       # ...a wave of this many echoes...
var kernel_root_echo_cap := 8        # ...at most this many alive...
var kernel_root_echo_r := 3.5 * TILE # ...on a ring this far round the player
var kernel_root_echo_chip := 2.0     # an echo killed chips the front plate (or the HP) this much
var kernel_ghost_hp := 1.5            # an echo: 1-2 HP...
var kernel_ghost_speed := 105.0       # ...walking at the player
var kernel_root_ring_tell := 0.7     # TALLY RING: the tell (x kernel_tell)...
var kernel_root_ring_n := 22         # ...this many shard slots round it...
var kernel_root_ring_hole := 3       # ...two gaps of this many slots...
var kernel_root_ring_turn := 0.7     # ...turning this much (radians) each time...
var kernel_root_ring_speed := 240.0  # ...shards at this speed
var kernel_root_slam_tell := 0.8     # CARD SLAM: the red rectangle ZONE this long...
var kernel_root_slam_reach := 5.0 * TILE   # ...its middle at most this far toward the player...
var kernel_root_slam_size := Vector2(5.0 * TILE, 3.0 * TILE)   # ...this big
var kernel_root_rip_at := 0.85       # MINIMAP RIP: once, at this HP
var kernel_rip_hp := 6.0             # the ripped frame's HP
var kernel_rip_speed := 0.0          # (it never walks: ROOT carries it)
var kernel_root_rip_off := Vector2(-150, -40)   # where it floats from ROOT
var kernel_root_seam_cell := 3.0 * TILE   # the seam's 3 x 3 cells (world px a side)
var kernel_root_seam_tell := 0.7     # a cell lights red this long (x kernel_tell)...
var kernel_root_seam_burn := 0.8     # ...then burns this long
var kernel_root_stagger := 1.0       # the map snapped home: the boss staggers
# M81c (v15 stages_design.md 4.5): ROOT's phase 2 COPY, phase 3 ROOT ACCESS and the end.
var kernel_root_phase2 := 0.66       # phase 2 at or under this HP...
var kernel_root_phase3 := 0.33       # ...phase 3 at or under this
var kernel_root_scan := 1.2          # SCAN: the scanline runs down the tower this long (no lock)
var kernel_root_copy_tell := 0.6     # a copy's tell (x kernel_tell; phase 3 x kernel_root_core_fast)
var kernel_root_copy_hp := 0.06      # a copied chip (a weak point) holds this share of ROOT's HP
var kernel_root_copy_pop := 0.5      # a copy in use: its icon over ROOT, red static on your bay
var kernel_root_phish_n := 5         # LOOT PHISH: fake bits on SPOTs round you...
var kernel_root_phish_s := 1.0       # ...that pop after this...
var kernel_root_phish_r := 44.0      # ...hurting within this
var kernel_root_rank_max := 3        # FORGE RANK UP: at most this many pips (+1 shot a volley each)
var kernel_root_volley := 3          # a volley's shards before the pips (FORGE, the gun copy)
var kernel_root_volley_spread := 0.2 # ...radians between two
var kernel_root_volley_speed := 300.0
var kernel_root_stream_s := 2.0      # CONTROL STREAM: a sweeping shard stream this long...
var kernel_root_stream_dt := 0.12    # ...a shard every this many seconds...
var kernel_root_stream_sweep := 1.2  # ...sweeping this many radians across you
var kernel_root_field_r := 66.0      # a bubble's reach
var kernel_root_field_s := 4.0       # TIME SLOW FIELD: 2 bubbles this long (you at Tuning.heap_leak_slow, 60%)
var kernel_root_blink_speed := 1500.0   # MOVE BLINK: its dash to the X (world px a second: smooth, never a jump)...
var kernel_root_blink_boom := 0.6    # ...the spot it left explodes this long after...
var kernel_root_boom_r := 80.0       # ...within this
var kernel_root_call_hp := 4.0       # RISK CALL: the champion echo's HP times an echo's...
var kernel_root_call_bits := 12      # ...and its bits
var kernel_root_wall_bar := 1.0      # MAP REWIRE: a WALL BAR this long, then two walls step in...
var kernel_root_wall_s := 5.0        # ...this long, a tile deep
var kernel_root_rush_s := 10.0       # CHAOS MUTATE: the RUSH rule this long...
var kernel_root_rush_mult := 0.5     # ...its rests this much shorter
var kernel_root_crack := 0.8         # phase 3: the casing cracks off (no attack) this long
var kernel_root_core_speed := 150.0  # the core floats this fast toward the wall opposite the gravity
var kernel_root_core_fast := 0.65    # the core's first copied attack: tells and rests times this
var kernel_root_corrupt_every := 12.0   # CORRUPT: every this many seconds one bay goes off...
var kernel_root_corrupt_s := 6.0     # ...this long, unless its corrupted pixel is shot or touched
var kernel_kpixel_hp := 1.0          # the corrupted pixel
var kernel_kpixel_speed := 110.0     # it glides into the arena at this speed
# M110a (v21 stages_design.md 2 and 3, owner 2026-12-10): stage 4, THE RASTER (shown as STAGE 5).
# First guesses, to tune by play. M110b: the stage is in the normal run (card_stages 4).
var card_stages_built := 6           # the last stage StageGen can build: a dev boot (--stage=6, CardGame.next_stage_no) may go this far (M111a: stage 5, THE NETWORK; M112a: stage 6, THE SOURCE)
var card_shot_speed: Array[float] = [1.0, 1.0, 1.0, 1.0, 1.1, 1.2, 1.3]   # every enemy shot's travel speed times this by stage (exactly 1.0 up to THE KERNEL)
var card_s4_enemies := 1.9           # a stage 4 fight room's enemies times this (a dead pixel cluster counts 3)
var card_s4_deep := 4                # ...rooms this deep or deeper get one more
var card_s4_enemies_max := 12
var card_s4_hp := 1.7                # the stage 1 kinds' HP in stage 4 times this...
var card_s4_hp_heap := 1.35          # ...the stage 2 kinds' times this...
var card_s4_hp_kernel := 1.15        # ...the stage 3 kinds' times this (card_stage_hp is on top of each)
var card_s4_bits_skip := 4           # bits x1.75 in stage 4: every kill drops one more bit, except every this many
var card_s4_share: Array[int] = [50, 25, 15]   # a mixed room's draw, out of 100: a S4 kind, a S3 kind, a S2 kind (else beetle, bomb, glitch)
var card_s4_tear_rooms := 2          # V-SYNC TEAR: this many fight rooms a stage
var raster_frag_speed := 440.0       # the S4 kinds' triangle fragments (before card_shot_speed)
var raster_overheat_hp := 5.0        # OVERHEAT: a beetle's walk under a heat sink
var raster_overheat_speed := 200.0
var raster_overheat_every := 0.6     # ...a burning tile behind it every this many seconds...
var raster_overheat_burn_s := 3.0    # ...each burns this long...
var raster_overheat_arm := 0.35      # ...after lighting this long (the tile's own tell: it hurts nobody yet)
var raster_overheat_r := 0.5 * TILE  # ...and hurts within this of its middle
var raster_zfighter_hp := 6.0        # Z-FIGHTER, the stage's hunter
var raster_zfighter_speed := 285.0   # ...it comes for the player fast (the player walks at 330)
var raster_zfighter_swap := 1.6      # ...its two spots swap every this many seconds
var raster_zfighter_apart := 4.0 * TILE   # ...the other spot keeps about this far from the solid one, across the player
var raster_zfighter_range := 6.5 * TILE   # ...it lunges from this far or closer, in sight...
var raster_zfighter_tell := 0.6      # ...after a LANE this long (x kernel_tell)...
var raster_zfighter_lunge := 820.0   # ...at this speed...
var raster_zfighter_reach := 7.5 * TILE   # ...this far...
var raster_zfighter_rest := 0.45     # ...then rests this long: it lunges often
var raster_tear_hp := 6.0            # TEAR: a spy's walk, no aimed shot
var raster_tear_speed := 140.0
var raster_tear_every := 4.2         # ...every this many seconds...
var raster_tear_tell := 0.7          # ...a LANE across the whole room at its row this long (x kernel_tell)...
var raster_tear_frags := 4           # ...then this many fragments run the strip each way...
var raster_tear_gap := 0.12          # ...one every this many seconds
var raster_tear_width := 0.5 * TILE  # the LANE's half width (the mark's)
# M158a RAYTRACER (mockup v58): a static sniper turret.
var raster_raytracer_hp := 10.0
var raster_raytracer_lag := 0.35      # its ray follows the player this far behind...
var raster_raytracer_charge := 1.2    # ...this long with the player in sight: LOCK...
var raster_raytracer_lock := 0.75     # ...the red ray holds this long (x kernel_tell: about 0.5 s)...
var raster_raytracer_shot := 1100.0   # ...then one fragment this fast down it
var raster_raytracer_cool := 1.0      # ...then it cools (x card_ranged_cd_mult)
var raster_raytracer_range := 16.0 * TILE
var raster_deadpx_hp := 3.0          # DEAD PIXEL: static, in clusters
var raster_deadpx_speed := 0.0
var raster_deadpx_knockback_scale := 0.0   # ...nothing pushes it
var raster_deadpx_min := 3           # ...a cluster holds this many...
var raster_deadpx_max := 5           # ...to this many (by its spawn tile, no draw)
var raster_deadpx_beat := 1.0        # ...one pixel of the cluster fires each beat, + then x, never aimed
var raster_deadpx_tell := 0.5        # ...it lights this long before its beat (x kernel_tell)
var raster_deadpx_frag := 300.0      # ...its fragments are slow: a pattern to walk through
var raster_shader_hp := 5.0          # SHADER: a spy's walk, no gun
var raster_shader_speed := 150.0
var raster_shader_every := 4.0       # ...it paints the nearest enemy every this many seconds...
var raster_shader_tell := 0.6        # ...its brush up this long (x kernel_tell)...
var raster_shader_range := 9.0 * TILE   # ...within this reach: a bubble that eats one hit
var raster_vsync_lead := 2.0          # V-SYNC TEAR: the first WALL BAR this long after the fight starts...
var raster_vsync_every := 8.0      # ...a tear every this many seconds...
var raster_vsync_bar := 1.0           # ...the bars on the half's two side walls fill this long...
var raster_vsync_tiles := 2.0         # ...then the half slides this many tiles sideways...
var raster_vsync_slide_s := 0.35      # ...in this long
# M159a GREYBOX (mockup v60): SANDBOX's hazard, in its fight rooms while the fight lasts.
var sandbox_drop_lead := 2.5         # the first box this long after the fight starts...
var sandbox_drop_every := 5.5        # ...then one every this many seconds...
var sandbox_drop_tell := 1.0         # ...its spot marked (a dotted gold outline) this long first...
var sandbox_drop_fall := 0.22        # ...it falls the last this long of the tell...
var sandbox_drop_max := 4            # ...at most this many boxes in a room (they stay for the stage)
var sandbox_drop_near := 3.0 * TILE  # its spot: this far from the player at least...
var sandbox_drop_far := 8.0 * TILE   # ...and at most (the nearest free spot further if none)
var sandbox_crush_damage := 1.0      # the player under it: one heart, pushed out
var sandbox_crush_foe := 999.0       # an enemy under it: crushed
# M159b DRIFT (mockup v60): THE CLOUD's banks, in every room but the boss's.
var cloud_banks := 2                 # banks a room...
var cloud_storm_tick := 0.8          # M162: THUNDERHEAD's dark bank hurts the player in it this often...
var cloud_storm_damage := 1.0        # ...this much
var cloud_thunder_every := 4.0       # THUNDERHEAD marks its strikes this often...
var cloud_thunder_tell := 1.0        # ...this long before the lightning...
var cloud_thunder_r := 48.0          # ...which hits this far round each mark (px)
var cloud_thunder_lead := 0.6        # the second mark leads the player's run by this many seconds
var cloud_thunder_hp := 48.0         # (MAN-IN-THE-MIDDLE, the slot's elite, has 48)
# M164 (mockup v61): the M159 stages' own bosses (VariantBoss).
var variant_boss_tell := 0.9         # seconds an attack is telegraphed (phase 1)...
var variant_boss_tell2 := 0.75       # ...and in phase 2
var variant_boss_idle := 1.0         # seconds between two attacks (phase 1)...
var variant_boss_idle2 := 0.65       # ...and in phase 2
var psu_overvolt_hp := 130.0         # OVERVOLT (the VIRUS, the slot's boss, has 130)
var psu_overvolt_snap := 0.5         # its arcs last this long
var psu_overvolt_ring := 20          # its ring: bullet slots (two gaps of 3)
var bin_boss_hp := 150.0             # THE BIN (DEFRAG has 150)
var bin_boss_throw_r := 44.0         # a rubbish landing hits this far round its ring (px)
var bin_boss_adds := 5               # no more enemies from a throw while this many stand
var bin_boss_pull_tell := 1.3        # its lines reach for the files this long...
var bin_boss_heal := 6.0             # ...then each file swallowed gives it this much HP back
var bin_boss_lid := 3.0              # phase 2: its lid stays shut this long (nothing lands)
var bin_boss_ring := 14              # ...a ring of this many slots every second meanwhile
var sandbox_cube_hp := 190.0         # DEFAULT CUBE (VSYNC.SYS has 190)
var sandbox_cube_copies := 4         # copies that stand at once (the oldest moves after)
var sandbox_cube_slide_tell := 0.8   # a shoved copy shows its lane this long...
var sandbox_cube_slide := 620.0      # ...then slides this fast (px/s)
var sandbox_cube_auto := 3.2         # phase 2: a copy slides by itself this often
var sandbox_cube_row := 7            # ROWS: shots in the row (one left out)...
var sandbox_cube_row_gap := 54.0     # ...this far apart (px)...
var sandbox_cube_row_speed := 250.0  # ...this fast
var cloud_nimbus_hp := 210.0         # NIMBUS (DDOS.EXE has 210)
var cloud_nimbus_rain := 215.0       # a curtain's drops fall this fast...
var cloud_nimbus_drop_gap := 40.0    # ...one every this many px along the wall...
var cloud_nimbus_gap := 130.0        # ...with one gap this wide
var cloud_nimbus_dark := 3.0         # phase 2: the arena goes dark this long...
var cloud_nimbus_light := 4.5        # ...then stays lit this long
# M163 (mockup v61): the M159 stages' own monsters.
var psu_fuse_hp := 3.0               # FUSE: a walker...
var psu_fuse_speed := 150.0
var psu_fuse_blast_tell := 0.45      # ...that blows this long after it dies...
var psu_fuse_blast_r := 54.0         # ...this far round (px; 1 heart)
var psu_surge_hp := 4.0              # SURGE: walks to the nearest capacitor and plugs in...
var psu_surge_speed := 135.0
var psu_surge_reach := 46.0          # ...from this far (px)...
var psu_surge_mult := 2.0            # ...its pair's calm time runs this many times as fast
var bin_temp_hp := 2.0               # TEMP: weak, slow...
var bin_temp_speed := 95.0
var bin_temp_group := 4              # ...this many a spawn
var bin_crumple_hp := 5.0            # CRUMPLE: rolls in a straight line...
var bin_crumple_speed := 330.0
var bin_crumple_tell := 0.5          # ...after this tell (its lane)...
var bin_crumple_bounces := 3         # ...bounces this many times...
var bin_crumple_rest := 1.4          # ...then rests this long
var bin_crumple_shred := 30.0        # it shreds the files this near its roll (px)
var sandbox_tpose_hp := 7.0          # T-POSE: slides in straight lines through boxes...
var sandbox_tpose_speed := 120.0
var sandbox_tpose_turn := 0.9        # ...and may turn (a right angle) this often
var sandbox_tpose_reach := 36.0      # its arms: contact this far (px)
var sandbox_gizmo_hp := 5.0          # GIZMO: keeps away and drags a box...
var sandbox_gizmo_speed := 120.0
var sandbox_gizmo_every := 5.0       # ...this often...
var sandbox_gizmo_tell := 1.4        # ...its landing marked this long (it crushes like a dropped box)
var cloud_drizzle_hp := 4.0          # DRIZZLE: floats over everything to above the player...
var cloud_drizzle_speed := 110.0
var cloud_drizzle_above := 150.0     # ...this far above (px)...
var cloud_drizzle_every := 1.3       # ...and rains one shot straight down this often...
var cloud_drizzle_shot := 250.0      # ...this fast
var cloud_uplink_hp := 5.0           # UPLINK: stays far away...
var cloud_uplink_speed := 120.0
var cloud_uplink_every := 3.2        # ...sends a shot up this often...
var cloud_uplink_tell := 1.0         # ...that lands this long after on a gold ring...
var cloud_uplink_r := 42.0           # ...this far round (px; 1 heart). Banks do not hide you from it
var psu_breaker_every := 6.0         # M162: THE BREAKER drops its lever this often...
var psu_breaker_tell := 1.0          # ...this long before every pair charges
var bin_undelete_every := 5.0        # M162: UNDELETE restores every file this often (when one waits)...
var bin_undelete_tell := 1.0         # ...after this tell
var sandbox_noclip_every := 3.5      # M162: NOCLIP's fan through cover this often...
var sandbox_noclip_tell := 0.8       # ...after this tell (its cone)...
var sandbox_noclip_fan := 3          # ...this many shots...
var sandbox_noclip_arc := 26.0       # ...over this many degrees...
var sandbox_noclip_speed := 300.0    # ...this fast
var sandbox_noclip_hp := 44.0        # (THE THROTTLER, the slot's elite, has 44)
var cloud_drift_speed := 26.0        # ...drifting this fast (x0.75..1.25 each, px/s)
# M159c ARC (mockup v60): POWER SUPPLY's capacitor pairs, in its normal rooms' fights.
var psu_arc_pairs := 2               # pairs a room (where they fit)
var psu_arc_lead := 2.0              # the first charge this long after the fight starts (the second pair half a cycle later)...
var psu_arc_every := 3.5             # ...then calm this long between arcs...
var psu_arc_tell := 1.2              # ...charging this long first (both tops lit, a dashed line)...
var psu_arc_snap := 0.3              # ...and the arc lasts this long
var psu_arc_width := 14.0            # px from the arc's line a body's feet are hit
var psu_arc_damage := 1.0            # the player on it
var psu_arc_foe := 6.0               # an enemy on it
# M159d RESTORE (mockup v60): RECYCLE BIN's deleted files, in its normal rooms' fights.
var bin_restore_s := 4.0             # a file restores its enemy this long after the kill...
var bin_files_max := 4               # ...at most this many files at once (a kill past it leaves none)
var bin_shred_reach := 26.0          # px from a file the player shreds it...
var bin_shred_bits := 2              # ...and it drops this many bits
var bin_restore_nap := 0.5           # a restored enemy sleeps this long first
# M160 FULL STAGE CLEAR (owner 2026-12-18): every fight room of a stage cleared (not the boss's), once.
var card_full_clear_bits_base := 40          # bits...
var card_full_clear_bits_per_stage := 15     # ...plus this many a stage in (stage_no: THE BOOT SECTOR 0)
var card_full_clear_hearts := 1.0            # healed...
var card_full_clear_full_hp_bonus := 15      # ...or, at full health, this many bits more
# M110b (v21 stages_design.md 3): stage 4's elite and boss. First guesses, to tune by play.
var raster_throttler_hp := 44.0      # THE THROTTLER (the Keylogger has 36)
var raster_throttler_speed := 85.0   # it walks at the player between pulses
var raster_throttler_knockback_scale := 0.15
var raster_throttler_every := 6.0    # a HEAT PULSE every this many seconds...
var raster_throttler_tell := 0.9     # ...a WALL BAR on the north wall this long (x kernel_tell)...
var raster_throttler_burn_s := 1.2   # ...then the whole floor burns this long (one hit a pulse at most)...
var raster_throttler_cool_r := 90.0  # ...but within this of a running floor fan (an ellipse, x0.8 tall)
var raster_vsync_hp := 190.0         # VSYNC.SYS (ROOT has 170 and its plates)
var raster_vsync_entrance := 1.0     # it boots this long: no damage, no target
var raster_vsync_phase2 := 0.65      # DOUBLE BUFFER at or under this HP...
var raster_vsync_phase3 := 0.3       # ...FRAME DROP at or under this
var raster_vsync_shift := 0.8        # a phase change (no damage)
var raster_vsync_speed := 110.0      # it glides along the top of the room at most this fast...
var raster_vsync_accel := 300.0      # ...easing its speed this much a second
var raster_vsync_idle := 0.9         # between two attacks
var raster_vsync_gap_tell := 0.9     # SCAN: the beam's gaps shown this long ahead (x kernel_tell)...
var raster_vsync_gap_w := 2.75 * TILE   # ...each this wide...
var raster_vsync_sweep_s := 2.4      # ...then the beam runs down the room in this long...
var raster_vsync_beam := 18.0        # ...this thick (world px)
var raster_vsync_fans := 2           # fragment fans between two sweeps...
var raster_vsync_fan_tell := 0.5     # ...each told this long (x kernel_tell)...
var raster_vsync_fan_n := 5          # ...this many fragments...
var raster_vsync_fan_spread := 0.24  # ...this many radians apart
var raster_vsync_tick := 0.9         # DOUBLE BUFFER: the SWAP beat's tick; both copies fire on ticks 1-3, they trade on the 4th
var raster_vsync_swap_safe := 0.5    # ...the FRONT copy's touch hurts nobody this long after a swap
var raster_vsync_step := 0.3         # FRAME DROP: the beam moves one band every this many seconds...
var raster_vsync_beam3 := 3.0        # ...its beam this many times thicker...
var raster_vsync_gap3_w := 3.0 * TILE   # ...with one gap this wide...
var raster_vsync_hop := 2            # ...and the boss jumps to its next spot every this many beam steps
# M111a (v21 stages_design.md 2 and 4, owner 2026-12-10): stage 5, THE NETWORK (shown as STAGE 6).
# First guesses, to tune by play. M111b: the stage is in the normal run (card_stages 5).
var card_s5_enemies := 2.0           # a stage 5 fight room's enemies times this (a botnet counts 4)
var card_s5_deep := 4                # ...rooms this deep or deeper get one more
var card_s5_enemies_max := 13
var card_s5_hp := 1.9                # the stage 1 kinds' HP in stage 5 times this...
var card_s5_hp_heap := 1.5           # ...the stage 2 kinds' times this...
var card_s5_hp_kernel := 1.3         # ...the stage 3 kinds' times this...
var card_s5_hp_raster := 1.15        # ...the stage 4 kinds' times this (card_stage_hp is on top of each)
var card_s5_bits_every := 1          # bits x2.0 in stage 5: one more bit every this many kills
var card_s5_share: Array[int] = [50, 25, 15]   # a mixed room's draw, out of 100: a S5 kind, a S4 kind, a S3 kind (else a S2 kind)
var card_s5_lag_rooms := 2           # LAG: this many fight rooms a stage
var network_ring_speed := 460.0      # the S5 kinds' hollow rings (before card_shot_speed)
var network_ping_hp := 2.0           # PING: a shot with HP (it keeps exactly this: no stage ramp)
var network_ping_speed := 0.0        # ...it does not walk
var network_ping_knockback_scale := 0.0   # ...nothing pushes it off its path
var network_ping_fly := 540.0        # ...it flies its path at this speed...
var network_ping_bounces := 3        # ...this many wall bounces out, then the same path back
var network_ping_tell := 0.7         # ...the dashed echo line shows this long first (x kernel_tell)...
var network_ping_rest := 1.1         # ...and it rests this long where it started before the next
var network_ping_first := 0.6        # ...its first aim this long after it wakes
var network_botnet_hp := 9.0         # BOTNET: the master
var network_botnet_speed := 120.0
var network_botnet_keep := 4.5 * TILE   # ...it keeps this far from the player
var network_botnet_bots := 3         # ...it holds this many bots (one more on every other spawn tile)...
var network_botnet_back := 3.0       # ...a dead bot is back this long after it died...
var network_botnet_tell := 0.8       # ...the SPOT where it comes back shows this long (x kernel_tell)
var network_botnet_leash := 6.5 * TILE   # ...a bot stays within this of its master (the link beam's length)
var network_botnet_beam := 9.0       # ...the link beams hurt within this of their line...
var network_botnet_beam_arm := 0.5   # ...once a bot is this old (a new beam is dim first)
var network_bot_hp := 1.0            # a bot: the stage's hunter, it rushes the player
var network_bot_speed := 300.0
var network_firewall_hp := 12.0      # FIREWALL: a slow wall plate
var network_firewall_speed := 95.0
var network_firewall_knockback_scale := 0.2
var network_firewall_turn := 55.0    # ...its front turns to the player at this many degrees a second...
var network_firewall_arc := 170.0    # ...and stops the player's shots that come in within this arc of it
var network_phisher_hp := 5.0        # PHISHER: a spy's walk, no gun
var network_phisher_speed := 150.0
var network_phisher_every := 4.5     # ...it drops a fake pickup every this many seconds...
var network_phisher_tell := 0.6      # ...its rod up this long (x kernel_tell)...
var network_phisher_max := 3         # ...at most this many lie about (the oldest goes)
var network_phisher_bite := 1.0      # ...a fake bites this many hearts
var network_lagspike_hp := 6.0       # LAG SPIKE: a pointer's hover
var network_lagspike_speed := 130.0
var network_lagspike_every := 3.8    # ...every this many seconds it marks...
var network_lagspike_lag := 1.0      # ...where the player stood this long ago (your ghost)...
var network_lagspike_land := 1.5     # ...and its rings land there this long after the mark
var network_lagspike_rings := 5      # ...this many rings...
var network_lagspike_gap := 0.09     # ...one every this many seconds...
var network_lagspike_shot := 600.0   # ...at this speed
# M158b PORT SCANNER (mockup v58): a static dish that sweeps a cone.
var network_scanner_hp := 12.0
var network_scanner_sweep := 0.7     # its cone turns this fast (rad/s)...
var network_scanner_swing := 1.0     # ...this far each side of the room's middle (rad)...
var network_scanner_cone := 0.4      # ...this wide (rad)...
var network_scanner_reach := 12.0 * TILE
var network_scanner_lock := 1.0      # PORT OPEN: the reticle closes on the spot this long (x kernel_tell)...
var network_scanner_rings := 3       # ...then this many rings burst at it...
var network_scanner_gap := 0.12      # ...one every this many seconds...
var network_scanner_shot := 720.0    # ...at this speed...
var network_scanner_cool := 2.0      # ...then the cone is dark this long (x card_ranged_cd_mult)
# M158c REROUTE (mockup v58): a relay that hops along the cable trays.
var network_reroute_hp := 6.0
var network_reroute_charge := 1.4    # its sight line charges this long (x kernel_tell: about 1 s)...
var network_reroute_shot := 900.0    # ...one ring this fast...
var network_reroute_near := 4.0 * TILE   # ...it hops early when the player comes this close...
var network_reroute_hop := 620.0     # ...along the trays at this speed (world px/s)...
var network_reroute_rest := 0.6      # ...then REROUTING: no shot this long
var network_reroute_range := 16.0 * TILE
var network_lag_delay := 1.0         # LAG: the ghost follows this long behind, on the player's path
var network_lag_flash := 0.3         # ...a hit on the ghost flashes red this long, then it is a hit on the player
var network_lag_safe := 0.6          # ...then nothing hits the ghost for this long
var network_lag_merge := 0.5 * TILE  # ...and never while it stands this close to the player (one hit, not two)
var network_lag_reach := 0.4 * TILE  # ...a shot hits the ghost within this of its middle
# M112a (v21 stages_design.md 2 and 5, owner 2026-12-10): stage 6, THE SOURCE (shown as STAGE 7).
# First guesses, to tune by play. M112b: the stage is in the normal run (card_stages 6).
var card_s6_enemies := 2.1           # a stage 6 fight room's enemies times this (a loop counts 6, a merge conflict 2)
var card_s6_deep := 4                # ...rooms this deep or deeper get one more
var card_s6_enemies_max := 13
var card_s6_hp := 2.1                # the stage 1 kinds' HP in stage 6 times this (the DEPRECATED ones too)...
var card_s6_hp_heap := 1.65          # ...the stage 2 kinds' times this...
var card_s6_hp_kernel := 1.45        # ...the stage 3 kinds' times this...
var card_s6_hp_raster := 1.3         # ...the stage 4 kinds' times this...
var card_s6_hp_network := 1.15       # ...the stage 5 kinds' times this (card_stage_hp is on top of each)
var card_s6_bits_every := 1          # bits x2.25 in stage 6: one more bit every this many kills...
var card_s6_bits_bonus := 4          # ...and another one every this many kills
var card_s6_share: Array[int] = [45, 20, 15]   # a mixed room's draw, out of 100: a S6 kind, a S5 kind, a S4 kind (else a DEPRECATED)
var card_s6_revert_rooms := 2        # REVERT: this many fight rooms a stage
var source_glyph_speed := 470.0      # the S6 kinds' glyph key-caps (before card_shot_speed)
var source_null_hp := 1.0            # NULL: nothing hurts it (it closes when the room is otherwise clear)
var source_null_speed := 1.0 * TILE  # ...it drifts a tile a second, bouncing off the walls
var source_null_knockback_scale := 0.0
var source_null_contact_damage := 0.0   # ...walkable: it never hurts
var source_null_rx := 54.0           # ...the hole: every shot inside this ellipse is erased (half width)...
var source_null_ry := 38.0           # ...(half height)
var source_null_close := 0.8         # ...it closes this long after the last other enemy fell
var source_loop_hp := 10.0           # INFINITE LOOP: the core
var source_loop_speed := 75.0        # ...it comes at the player slowly: the ring is the danger
var source_loop_knockback_scale := 0.3
var source_loop_contact_damage := 0.0   # ...the core itself does not hurt
var source_loop_bugs := 5            # ...this many bugs on its ring...
var source_loop_ring := 2.1 * TILE   # ...this far from it...
var source_loop_turn := 1.5          # ...turning this many radians a second
var source_loop_back := 1.5          # ...a dead bug is back this long after the last one came back (one at a time)...
var source_loop_tell := 0.5          # ...the SPOT on its slot shows this long (x kernel_tell)
var source_bug_hp := 1.0             # a bug (exactly this: no stage ramp)
var source_merge_hp := 7.0           # MERGE CONFLICT: each half
var source_merge_speed := 140.0
var source_merge_gap := 30.0         # ...the halves spawn this far either side of their spot
var source_merge_every := 2.8        # ...each half fires every this many seconds (the second half a half-cycle later)...
var source_merge_first := 1.0        # ...the first shot this long after it wakes...
var source_merge_tell := 0.5         # ...after a tell this long (x kernel_tell)
var source_merge_window := 2.0       # ...kill both within this or the dead half returns
var source_todo_hp := 1.0            # TODO: the wireframe (exactly this: no stage ramp)
var source_todo_speed := 300.0       # ...compiled, it is the stage's hunter: it runs at the player (the player walks at 330)
var source_todo_knockback_scale := 0.6
var source_todo_contact_damage := 0.0   # ...the wireframe does not hurt (the brute's contact is chaser_contact_damage)
var source_todo_compile := 4.0       # ...it compiles in this many seconds...
var source_todo_brute_hp := 6.0      # ...into a brute with this many times the wireframe's HP (x the stage's ramp)
var source_todo_range := 7.0 * TILE  # ...which lunges from this far or closer, in sight...
var source_todo_tell := 0.5          # ...after a LANE this long (x kernel_tell)...
var source_todo_lunge := 880.0       # ...at this speed...
var source_todo_reach := 8.0 * TILE  # ...this far...
var source_todo_rest := 0.4          # ...then rests this long
var source_dep_triangles := 6        # DEPRECATED: this many warning triangles when it dies...
var source_dep_speed := 280.0        # ...at this speed (before card_shot_speed)
var source_revert_first := 4.0       # REVERT: the first bars this long into the fight...
var source_revert_bar := 1.0         # ...WALL BARs on all four walls this long...
var source_revert_back := 3.0        # ...then every enemy stands where it stood this long ago...
var source_revert_every := 7.0       # ...and the next bars come this long after a snap
var source_revert_clear := 1.5 * TILE   # ...never closer than this to the player (plus the body's half width)
# M112b: THE LINTER (stage 6's elite), the elite pair, THE COMPILER (the run's last boss). First guesses.
var source_linter_hp := 52.0         # THE LINTER (MAN-IN-THE-MIDDLE has 48)
var source_linter_speed := 60.0      # ...it walks at the player slowly: its rules are the danger
var source_linter_knockback_scale := 0.15
var source_linter_keep := 190.0      # ...and stops this far from them (px): it never covers the player and the icon
var source_linter_rule_s := 3.0      # a rule is in force this long...
var source_linter_free_s := 1.5      # ...then this long free (the next rule's plate is outlined), a fixed cycle of three
var source_linter_grace := 0.3       # ...a rule does not bite for this long after it comes in
var source_linter_still_speed := 40.0   # NO STANDING STILL: slower than this (px/s)...
var source_linter_still_s := 0.35    # ...for this long is standing still
var source_linter_squiggle := 0.4    # a breach: the red squiggle and the LANE show this long (x kernel_tell)...
var source_linter_lock := 0.15       # ...the LANE follows the player until this long before the zap...
var source_linter_zap_s := 0.2       # ...then the ruler zaps the LANE for this long (one hit)
var source_linter_zap_w := 18.0      # ...this wide (half, world px)
var source_linter_weak_s := 1.5      # after NO FIRING it takes...
var source_linter_weak_mult := 2.0   # ...this many times the damage for that long
var source_pair_hp := 1.5            # the earlier stage's elite that stands with THE LINTER: its own HP times this
var source_compiler_hp := 240.0      # THE COMPILER (DDOS.EXE has 210)
var source_compiler_line_s := 0.55   # entrance: one build log line every this many seconds (a header, a line a module, the kills)
var source_compiler_log_hold := 1.2  # ...the full log stays this long, then the fight starts
var source_compiler_plate_hp := 14.0 # an overclocked module adds a plate that soaks this much
var source_compiler_plates_max := 4
var source_compiler_phase2 := 0.65   # LINK from this HP
var source_compiler_phase3 := 0.30   # RELEASE from this HP
var source_compiler_shift := 1.2     # a phase change: this long without damage either way
var source_compiler_idle := 1.1      # between two attacks
var source_compiler_tell := 0.6      # every attack's tell (x kernel_tell)
var source_compiler_semi_bursts := 3 # LEX ";": this many aimed fans of 3...
var source_compiler_semi_gap := 0.16 # ...this far apart
var source_compiler_open_n := 9      # LEX "{": one wide fan of this many...
var source_compiler_open_arc := 150.0   # ...over this many degrees...
var source_compiler_open_speed := 360.0
var source_compiler_close_n := 14    # LEX "}": a full ring of this many...
var source_compiler_close_speed := 290.0
var source_compiler_build_s := 6.0   # LINK: the BUILD bar fills a quarter in this many seconds...
var source_compiler_wave := 3        # ...and ships this many enemies at each quarter...
var source_compiler_adds_max := 6    # ...unless this many of its enemies still stand (the bar waits at the mark)
var source_compiler_wave_tell := 0.8 # ...their SPOTs show this long before (x kernel_tell)
var source_compiler_stall := 3.0     # a hit on the lit belt gear stalls the bar this long...
var source_compiler_gear_cool := 3.0 # ...then the gear is dark (it cannot be stalled) this long
var source_compiler_link_idle := 1.6 # LINK: its own volleys are this far apart
var source_compiler_ring_turn := 0.45   # RELEASE: the outer glyph ring turns this many radians a second, the inner one the other way x1.4
var source_compiler_ring_in := 1.0   # ...the rings come in as outlines this long before they hurt
var source_compiler_ring_r := 13.0   # ...a ring glyph hurts within this (world px)
var source_compiler_lane_arc := 0.45 # the 3-LANE fan: the side lanes this many radians off the aimed one...
var source_compiler_lane_s := 0.2    # ...lit this long (one hit)...
var source_compiler_lane_w := 16.0   # ...this wide (half)
var source_compiler_dash := 900.0    # its dash along a LANE through the player (px/s)...
var source_compiler_rest := 0.7      # ...then it rests this long where it stopped...
var source_compiler_back := 320.0    # ...and walks back to the room's middle at this speed
# M111b (v21 stages_design.md 4): stage 5's elite and boss. First guesses, to tune by play.
var network_mitm_hp := 48.0          # MAN-IN-THE-MIDDLE (THE THROTTLER has 44)
var network_mitm_speed := 70.0       # it walks at the player while it holds nothing to send
var network_mitm_knockback_scale := 0.15
var network_mitm_turn := 60.0        # its capture cone turns to the player at this many degrees a second...
var network_mitm_arc := 90.0         # ...and catches the player's shots that come in within this arc of it
var network_mitm_reach := 11.0 * TILE   # ...the cone is drawn this long (a shot is caught when it reaches the relay)
var network_mitm_hold := 0.7         # no new catch for this long: it sends back what it holds...
var network_mitm_max := 8            # ...or at once when it holds this many
var network_mitm_tell := 1.0         # the LANE shows this long before the volley (x kernel_tell)...
var network_mitm_gap := 0.08         # ...then one ring every this many seconds, one a caught shot
var network_node_hp := 14.0          # DDOS.EXE's wall nodes
var network_node_speed := 0.0        # ...they stand at their posts
var network_node_knockback_scale := 0.0
var network_node_every := 5.0        # ...each sends its one attack every this many seconds...
var network_node_tell := 0.6         # ...told this long (x kernel_tell)
var network_node_bounces := 2        # PING node: its packet's path, this many wall bounces out, then back
var network_node_bots := 2           # BOTS node: it holds this many bots (a dead one is back on its next beat)...
var network_node_leash := 14.0 * TILE   # ...they hunt this far from it
var network_node_wall_hp := 0.5      # WALL node: it holds one FIREWALL with this share of a FIREWALL's HP
var network_ddos_hp := 210.0         # DDOS.EXE (VSYNC.SYS has 190)
var network_ddos_entrance := 1.0     # it boots this long: no damage, no target
var network_ddos_phase2 := 0.6       # FLOOD at or under this HP (each dead node takes a quarter of the way there)...
var network_ddos_phase3 := 0.25      # ...UNPLUGGED at or under this
var network_ddos_shift := 0.8        # a phase change (no damage)
var network_ddos_idle := 0.7         # between two floods
var network_ddos_flood_tell := 1.0   # FLOOD: the WALL BARs and their gaps show this long (x kernel_tell)...
var network_ddos_flood_speed := 330.0   # ...then the ring walls cross the room at this speed...
var network_ddos_flood_th := 14.0    # ...they hurt within this of their line (one hit a wall)...
var network_ddos_gap_w := 2.75 * TILE   # ...but in their gaps, each this wide
var network_ddos_roll_tell := 0.8    # UNPLUGGED: the LANE shows this long (x kernel_tell)...
var network_ddos_roll := 720.0       # ...the cable ball rolls it at this speed...
var network_ddos_stuck := 1.5        # ...and is stuck this long on the wall it hits (its touch hurts nobody then)
var network_ddos_ball_r := 81.0      # ...the ball's radius (world px)
var card_autofire_range := 11.0 * TILE   # Auto-fire: how far it picks a target (in line of sight)
var card_teleport_distance := 4.0 * TILE # Teleport: the blink (it stops before a wall)
var card_teleport_min := 0.75 * TILE     # ...a blink shorter than this does not happen (and costs nothing)
var card_teleport_cooldown := 1.6        # ...seconds between two blinks
var card_teleport_iframes := 0.2         # ...seconds nothing hurts after one
var card_teleport_blast_radius := 1.7 * TILE   # ...the blast where the player left
var card_teleport_blast_damage := 2.0
var card_teleport_blast_knockback := 260.0
var card_crates_max := 3             # Crates: 1 to this many in a fight room (loot_rng)
var card_crate_bits := 4             # ...bits in a crate of bits
var card_crate_heart := 0.2          # ...chance a crate holds a heart
var card_crate_buff := 0.3           # ...chance it holds a room buff (else bits)
var card_crate_speed := 1.3          # ...the "feet" buff: move speed times this (M74f: for card_crate_buff_s)
var card_crate_reload := 0.55        # ...the "hands" buff: reload time times this (M74f: for card_crate_buff_s)
var card_swarm_count := 1.5          # Swarm: a room's common enemies times this (M102: was 1.6)...
var card_swarm_hp := 0.75            # ...and every common enemy of the room (the horde) with HP times this (M102: was 0.6)
var card_swarm_px := 2.5             # M102: ...drawn this many world px per art px (the horde reads smaller; KitActor.PX 3)
var card_champion_hp := 3.0          # Champion: its HP times this
var card_champion_bits := 12         # ...bits it pays (M74: no rank any more; 1.0 adds a heart)
var card_champion_bits_1 := 18       # M102 (owner 2026-12-09): ...at 1.0 and overclocked
var card_champion_link_chance := 0.08   # M102: ...a champion drops a LINK CHIP this often at 1.0 and up (a luck draw; one a room; evolved: the room's first always)
var card_crown_rush_s := 3.0         # M102: a champion's kill (every state) gives CROWN RUSH this long (a kill restarts it)...
var card_crown_rush := 0.2           # ...+this fire rate and move speed meanwhile
var card_link_chip_step := 0.01      # M102: a LINK CHIP raises its link's boost by this, per seam, for the run (one LINK BOOST's worth)
var card_cache_bits := 8             # Locked room: bits in the data cache
var card_cache_heart := 0.3          # ...prototype: chance of a heart with them (a luck draw on loot_rng; M102: 1.0 and up always)
var card_cache_reach := 76.0         # ...world px: E opens it from this close (M74: it is solid)
var card_timer_base := 5.0           # Timer: a room's par is this many seconds...
var card_timer_per_enemy := 2.5      # ...plus this many per enemy in it
var card_timer_bits := 6             # ...bits for a clear under par
var card_timer_low := 5.0            # ...the last seconds (the clock turns red)
# M71c (PLAN 0.16.11): the stage's ends. Every number is a first guess (PLAN 9).
var card_elite_hp := 30.0            # the virus elite (a tank has 12)
var card_elite_speed := 140.0
var card_elite_contact_damage := 1.0
var card_elite_hop_cooldown := 2.0
var card_elite_knockback_scale := 0.15
var card_elite_adds := 3             # common enemies at its side
var card_elite_burst_every := 2.5    # seconds between its bullet rings
var card_elite_windup := 0.55         # ...the ring's tell
var card_elite_ring := 16   # M102.1: 10
var card_elite_echo_s := 0.35        # M102.1: at half health or under, a second ring this long after, turned half a step
var card_elite_bullet_speed := 320.0
var card_elite_bits := 10            # bits it drops, on top of a kill's
var tut_boss_hp := 60.0              # M117: the tutorial's INSTALLER.EXE. M146: the corridor's card holds Parry only: the pistol (1.0 a shot, 0.18 s) alone needs about 11 s of fire, so the fight runs about 25-35 s with its fills and walks
var tut_boss_speed := 55.0           # its walk along the room's top half
var tut_boss_idle := 1.1             # seconds between two installs
var tut_boss_fill := 2.2             # its bar fills in this long (phase 1), then a ring...
var tut_boss_fill2 := 1.6            # ...phase 2: to 99% in this long...
var tut_boss_stall := 0.6            # ...stuck there this long, then two rings
var tut_boss_ring := 20              # bullet slots around it (two gaps of card_boss_ring_gap, opposite)
var tut_boss_bullet_speed := 210.0
var tut_parry_shot := 0.5            # M146: the corridor's room 3: its shooter's shots fly at this share of their speed (the parry lesson)
var tut_parry_cd := 2.2              # M146: ...and its cooldown between two shots (s)
var card_boss_hp := 130.0            # the stage 1 boss
var card_boss_speed := 100.0         # its drift toward the player
var card_boss_phase2 := 0.5          # phase 2 from this share of its HP down
var card_boss_idle := 0.75           # seconds between two attacks (phase 1)...
var card_boss_idle2 := 0.47          # ...and in phase 2
var card_boss_tell := 0.75            # seconds an attack is telegraphed (phase 1)...
var card_boss_tell2 := 0.6           # ...and in phase 2
var card_boss_ring := 24             # ring attack: bullet slots around it...
var card_boss_ring_gap := 3          # ...slots left empty per gap (two gaps, opposite)
var card_boss_bullet_speed := 280.0
var card_boss_charge_speed := 1000.0
var card_boss_charge_burst := 8      # M102.2: bullets it throws, a full ring, where a rush ends (0: none)
var card_boss_charge_distance := 620.0
var card_boss_bugs := 2              # small bugs a spawn attack brings (3 in phase 2)
var card_boss_bugs_max := 5          # no spawn attack while this many enemies stand beside it
var card_boss_zones := 3             # corrupt zones an attack drops (phase 2)
var card_boss_zone_radius := 1.6 * TILE
var card_boss_zone_time := 0.5       # seconds a zone burns after its tell
var card_boss_bits := 25             # bits it bursts into
var card_boss_shift := 1.2           # seconds the change to phase 2 takes (it takes no damage)
var card_station_reach := 96.0       # world px: E works this close to the restore station
var card_fountain_heal := 99         # hearts the restore station gives (99: all of them), once a stage
var card_bits_boss_burst_r := 90.0   # how wide the bits burst
var card_term_weapon_price := 40     # ...a second weapon while slot 2 is empty (M71c.1)
var card_term_rank_price := 15       # terminal: a rank costs this times the weapon's rank
var card_term_heal_price := 15       # ...a heart
var card_term_module_price := 50     # ...the module in the socket
# M74 (owner 2026-12-03): module states (0 prototype, 1 "1.0", 2 overclocked) and what each changes.
var card_hot_rounds := 2             # Time-reload prototype: hot rounds a perfect reload gives (1.0: the whole magazine)
var card_big_round_scale := 1.6      # M74f Time-reload overclocked: a hot round is this much bigger (sprite and hit box radius)...
var card_big_round_damage := 1.25    # ...and hits this much harder (the shock wave is gone)
var card_slow_kill_refund := 0.15    # Slow motion overclocked: meter back per kill made while it runs
var card_slow_factor_1 := 0.25       # M117.6 (owner: "1.0 shouldn't stop enemies"): Slow motion 1.0's world speed (no freeze; overclocked the same, owner: "just keep the refill on kills")...
var card_slow_player_1 := 0.8        # ...and the player's
var card_teleport_charges := 2       # Teleport overclocked: blinks it holds
var card_antic_slow_factor := 0.35   # Anticipation overclocked: the automatic slow's time scale...
var card_antic_slow_s := 0.5         # ...its length (real seconds)...
var card_antic_cooldown := 6.0       # ...and the real seconds before the next one
var card_antic_range := 2.0 * TILE   # ...an enemy shot coming this close, or a telling enemy this near, sets it off
var card_autofire_proto_rate := 0.75 # Auto-fire prototype: the weapon's fire rate times this
var card_autofire_other_rate := 0.4  # Auto-fire overclocked: the other held gun fires at its rate times this
var card_crate_blast_radius := 2.0 * TILE   # Crates overclocked: a broken crate's blast (enemies only)
var card_crate_blast_damage := 2.0
var card_crate_blast_knockback := 240.0
var card_gold_seven_bits := 77       # Gold: the seven pays bits (it no longer ranks a weapon up)
var card_gold_skull := 22            # Gold prototype: skulls on the reel, out of 100...
var card_gold_skull_1 := 10          # ...at 1.0...
var card_gold_skull_2 := 10          # ...overclocked (M74f: keeps 1.0's skulls; its seven is amplified)
var card_gold_seven_bits_2 := 154    # M74f Gold overclocked: the seven pays this many bits (and a heart); a prototype has no seven
var card_swarm_blast_radius := 1.5 * TILE   # Swarm overclocked: a horde enemy's pop on death (enemies only; M102: every horde enemy, it chains)
var card_swarm_blast_damage := 2.0
var card_swarm_blast_knockback := 160.0
var card_cache_rich := 0.3           # Locked room: chance the cache is a rich one (loot_rng, a luck draw)...
var card_cache_rich_bits := 6        # ...bits a rich cache adds
var card_gun_reach := 70.0           # M74f Locked room overclocked: the cache's weapon on the floor, taken with E from this close (world px)
var card_timer_streak_max := 4       # Timer 1.0: consecutive pars multiply the pay up to this
var card_rank_mech_max := 5          # M104: a gun's curve mechanics follow its rank up to this (rank 6 adds none; Fusion still keeps its parents')
var card_level_cap_bonus := 1        # Level-up overclocked: the rank cap is this much higher than 1.0's (card_rank_cap)
var card_level_cap_proto := 3        # M74f Level-up prototype: guns level up to this rank (1.0: card_rank_cap; without Level-up nothing ranks)
var card_rank_cells := 6             # M74f: rank cells on a weapon card at most (M75: only the Level-up state's cap is drawn)
var card_level_xp_mult := 2.0         # M77f (owner playtest 2026-12-04): Level-up needs this many times the Auto path's gems a level (3, 8, 15... -> 6, 16, 30...)
var card_level_hearts: Array[int] = [1, 2, 3]   # M75 Level-up: bonus max hearts levels give once every gun is at the cap, per state (owner)
var card_deadeye_mult := 3.0         # M74f revolver rank 6 (dead-eye): the cylinder's last round hits this much harder and pierces every enemy
var card_endless_proto_rate := 0.8   # Infinite ammo prototype: fire rate times this
var card_endless_ramp_cap := 1.8     # Infinite ammo overclocked: fire rate ramps to this while fire is held...
var card_endless_ramp_s := 2.5       # ...over this many seconds (it resets on release)
var card_combo_cycle_s := 3.0        # HOT LOOP (M78a: Infinite ammo touching Time-reload): the ring over the player turns once in this many seconds; each full turn is a perfect reload (M74f: no R)
var card_combo_cue_from := 0.88      # ...the ring's gold cue (the end of the turn, where it lands), 0..1 of the turn
var card_crate_buff_s := 12.0        # M74f Crates: a buff lasts this many game seconds (it no longer ends with the room)
var card_crate_buff_cap_s := 30.0    # ...overclocked: the same buff again adds its time, up to this
var card_crate_speed_2 := 1.45       # ...overclocked: "feet" is stronger (1.0: card_crate_speed)...
var card_crate_reload_2 := 0.4       # ...and "hands" (1.0: card_crate_reload)
var card_mod_cards := 1              # Booster prototype: bullet-mod cards a pack deals (1.0 and overclocked: 2, take one)
var card_mod_cards_1 := 2
var card_mod_slots_2 := 2            # Booster overclocked: mods a gun can hold (else 1)
var card_mod_gold_chance := 0.15     # ...chance a card is gold (loot_rng, a luck draw)
var card_mod_card_life := 12.0       # ...seconds a card waits on the floor before it fizzles
var card_mod_reach := 34.0           # ...world px: walking this close takes it
var card_mod_split_after := 0.12     # split: seconds of flight before the shot splits
var card_mod_split_damage := 0.6     # ...each part's damage, times the shot's
var card_mod_split_deg := 14.0       # ...degrees between two parts
var card_mod_blast_tiles := 0.9      # explosive tip: the blast's radius in tiles (gold: 1.4)
var card_mod_blast_tiles_gold := 1.4
var card_mod_spark_range := 4.0 * TILE   # chain spark: how far the hit jumps
var card_mod_spark_damage := 0.5     # ...for this share of the shot's damage
var card_mod_mag := 0.5              # big magazine: +50% rounds (gold: +100%)
var card_mod_mag_gold := 1.0
var card_cache_size := Vector2(48, 36)   # the data cache's body, world px (it blocks the player and shots)
var card_term_up_random_price := 100 # ...upgrade a random slotted module (M113.6, owner 2026-12-10: 100 -> 150, flat; M155, owner 2026-12-18: back to 100, the gun bench competes for the bits)
var card_term_up_pick_price := 150   # ...upgrade a slotted module you choose (owner 2026-12-08: 250 was not worth it; M113.6: 150 -> 200; M155: 200 -> 150)
## M155 (owner 2026-12-18, mockup v56b): the wall's gun bench upgrades the gun in hand (+1 / +2 / +3) in place of
## selling two guns. Damage only: Level-up keeps the ranks, Fusion the recipes. The +N stays on that gun.
var card_gun_plus_step := 0.25      # ...each step: x(1 + this x N) damage on that gun (M155.3, owner: +45% at +3 felt too weak; 0.15 left +1..+3 on the same hit count for THE BOARD's commons)
var card_gun_plus_prices: Array[int] = [80, 100, 120]   # ...the price of +1, +2, +3 (its size is the cap)
var card_term_link_price := 50       # the serpent's LINK BOOST: one card (the late-game bit sink)
var card_term_link_step := 0.01      # ...raises that link colour's boost by this much, per seam, for the run
# M74d (owner playtest): the acquiring plate stays readable (presentation; real seconds).
var card_install_hold := 1.25        # the whole plate (title and hints) holds this long before it breaks up
var card_install_plain := 2.0        # under reduce_flashing: the plate just shows this long
var card_install_slow := 0.25        # at the slot, the game runs at this speed...
var card_install_slow_s := 0.35      # ...this long (real seconds; never in the armory, never under reduce_flashing)
var card_install_ease_s := 0.25      # ...then eases back to full speed over this
var card_hurt_stop := 0.05           # M92: the hit-stop as the player is hit: the world runs at this speed...
var card_hurt_stop_frames := 5       # ...for this many drawn frames (0: none; never under reduce_flashing). M145: 4 -> 5
# M145 (owner 2026-12-16, mockup v50): more hit-stops, drawn frames at that speed (never under reduce_flashing)
var card_heavy_kill_stop := 2        # a heavy single hit's kill: OVERFLOW RAIL, a LAUNCHER / RAM LAUNCHER blast, the dead-eye
var card_elite_kill_stop := 4        # an elite's or a champion's kill
var card_boss_kill_stop := 6         # a boss's kill (then its death plays)
var card_shield_stop_frames := 5     # a shield took the hit (a module's guard, HOTFIX's first hit)
var card_backup_stop_frames := 11    # BACKUP SAVE's revive (the reboot's still moment)
var card_danger_frac := 0.25         # SYSTEM INSTABILITY: at this share of the max hearts or less (at least the last heart)
# M74d: hovering a module unit on the tower shows its plate; it lingers this long after the mouse leaves.
var card_hover_linger := 0.25
# M74e (owner playtest): a boss drops an upgrade core where it died; walking onto it upgrades one
# random slotted module below overclocked (one pick_rng draw when it is taken).
var card_core_reach := 42.0          # world px: the player takes the core from this close
var card_core_bits := 75             # nothing to upgrade when it is taken: it pays this many bits instead (M113.6: 50 -> 75; a core only raises a prototype)
# M75 (the third batch of modules: Quick-draw, Grapple, Flask, Mutation, Bank, Shop). First guesses.
var card_qd_boost_s := 2.0           # M103 owner: 3 -> 2 s. Quick-draw (M90, owner 2026-12-07: no charge, no condition): a switch boosts every shot's damage this long (prototype)...
var card_qd_boost_s_1 := 4.0         # ...1.0 and overclocked (M103 owner: 6 -> 4 s)
var card_qd_mult := 2.0              # ...a boosted shot's damage times this (prototype and 1.0)...
var card_qd_mult_2 := 3.0            # ...overclocked
var card_qd_scale := 1.25            # ...a boosted shot is drawn this much bigger (M90: was 1.5 for the one draw shot)
var card_hook_range := 8.0 * TILE    # Grapple: the hook flies this far at most (world px; M75b owner: 6 -> 8 tiles)...
var card_hook_speed := 1500.0        # ...this fast (world px a second)
var card_hook_damage := 1.0          # ...and hurts the first enemy it meets this much
var card_hook_cooldown := 1.8        # ...seconds between two throws
var card_hook_pull_s := 0.18         # ...a normal enemy is pulled to the player in this long...
var card_hook_stop := 70.0           # ...and stops this far from the player (world px)
var card_hook_item_reach := 26.0     # M117.6 (owner): the hook catches a pickup, a chip, a core or a floor gun whose spot it passes this close (world px)...
var card_hook_chip_reach := 40.0     # M117.6b (owner: a bit bigger for modules): the same for a chip, a core or a floor gun (world px).
var card_hook_reel_s := 0.22         # ...and reels it to the player in this long
var card_hook_drop_at := Vector2(62, 20)  # ...a chip or a gun lands this far from the player's middle (world px: beside the feet on the side it came from, x mirrored; in E's reach; the core lands on the player)
var card_hook_stun_s := 0.8          # ...1.0: then it is stunned this long
var card_hook_chain := 4.0 * TILE    # ...overclocked: the hook jumps on to a second enemy this close to the first
var card_hook_auto_s := 3.0          # ...FISHING BOT (M78a: touching Auto-fire): it throws itself at the nearest enemy this often
var card_hook_zip_speed := 1400.0    # ...M75b: a hook in a wall pulls the player to it this fast (world px a second)...
var card_hook_wall_stop := 30.0      # ...and stops this far short of the wall point (world px; the body never touches it)
var card_hook_zip_s := 0.6           # ...the pull gives up after this long (a body in the way)
var card_flask_kills := 25           # Flask: kills to refill one charge
var card_flask_charges := 1          # ...charges a prototype holds (1.0 and overclocked: card_flask_charges_1)
var card_flask_charges_1 := 2
var card_flask_heal := 1.0           # ...hearts a drink heals
var card_flask_shield_s := 3.0       # ...overclocked: a drink also blocks every hit this long
var card_rule_rush_speed := 1.4      # Mutation "rush": walking enemies move this much faster (and pay a bit more)
var card_rule_giant_hp := 2.0        # ..."giants": common enemies have this much more HP...
var card_rule_giant_speed := 0.75    # ...and move this much slower
var card_rule_ice := 0.15            # ..."ice": the player's acceleration and friction times this
var card_rule_big_scale := 1.6       # ..."big_shots": the player's shots are this much bigger...
var card_rule_big_mult := 1.5        # ...and hit this much harder
var card_rule_burst_bits := 3       # ...the 1.0 bonus rule BIT BURST: extra bits every kill bursts into (owner, M75 review)
var card_rule_bounty: Array[int] = [8, 16, 24]   # ...M75b (owner): clearing a ruled room pays this bounty by its danger (1, 2, 3 stars)...
var card_rule_bounty_mult_1 := 1.5   # ...times this at 1.0 and overclocked
var card_rule_bounty_odds: Array[int] = [6, 8, 9]   # ...the bounty's luck roll (loot_rng, 0..9): under 6 x1, under 8 x1.25, under 9 x1.5, else x2
var card_rule_bounty_luck: Array[float] = [1.0, 1.25, 1.5, 2.0]
var card_rule_core_every := 3        # ...overclocked: every this many ruled rooms cleared drop an upgrade core
var card_rule_split_hp := 0.5        # ..."mitosis": each of the two halves has this share of a chaser's HP
var card_bank_share := 0.15          # Bank: this share of every bits gain goes to the bank (the owner's 15%)
var card_bank_investor := 25         # ...banked bits for the tiers (M84, the owner's 0 / 25 / 50 / 150): Small spender from 0, Investor...
var card_bank_banker := 50           # ...Banker (M90: was Ranter, 1.0 and up)...
var card_bank_tycoon := 150          # ...Tycoon (M90: was Crypto, overclocked). M90: every tier at every state; a tier only makes the piggy faster and harder (the Ranter's paid hits and the Crypto rounds are gone)
var card_piggy_fire_s := 1.5         # ...the piggy shoots this often, by tier (Small spender, Investor, Banker, Tycoon)...
var card_piggy_fire_s_1 := 0.8
var card_piggy_fire_s_2 := 0.65
var card_piggy_fire_s_3 := 0.5
var card_piggy_damage := 0.5         # ...this hard, by tier...
var card_piggy_damage_1 := 1.0
var card_piggy_damage_2 := 1.25
var card_piggy_damage_3 := 1.5
var card_piggy_range := 5.0 * TILE   # ...at enemies this close to it (world px; the prototype)...
var card_piggy_range_1 := 9.0 * TILE # ...M90 (owner: it had to stand too close to hit): from 1.0
var card_piggy_oc_rate := 1.4        # ...M90 overclocked: it fires this much faster...
var card_piggy_oc_damage := 1.5      # ...and this much harder, whatever the tier
var card_piggy_speed := 700.0        # ...its shots fly this fast
var card_piggy_pay := 2              # ...Investor and up: a kill of the piggy pays this many bits into the bank
var card_shop_heart_price := 15      # Shop: a heart...
var card_shop_weapon_price := 35     # ...a weapon...
var card_shop_mod_price := 25        # ...1.0: a bullet-mod card...
var card_shop_reroll_price := 10     # ...and the reroll of the weapon and the card
var card_shop_sell_proto := 15       # ...the SELL kiosk (owner, M75 review): a prototype chip pays this many bits
var card_shop_sell_1 := 40           # ...a 1.0 chip
var card_shop_sell_oc := 80          # ...an overclocked chip (the armory's random upgrade costs 150)
var card_shop_sell_gun: Array[int] = [20, 35, 60, 100]   # ...M75b (owner): a weapon sells by its rarity (common, rare, epic; M77: legendary)...
var card_shop_sell_gun_rank := 10    # ...plus this much per rank above 1 (never the last weapon)
var card_shop_discount := 0.3        # ...1.0: prices this much lower (overclocked: all free; owner, M75 review)
var card_shop_reach := 40.0          # ...art px: the player talks to the tail (or spins the reels) from this close
# M117.6 (mockup v36h, owner 2026-12-13): HIGH ROLLER (Shop + Gold) wakes three of the shop room's wall
# racks as a slot machine; CHEATER (Shop + Gold + Lucky 7) rigs it. First guesses, tuned after a playtest.
var card_slot_price := 5             # a spin costs this many bits (the wallet only: no credit)
var card_slot_spin := 1.05           # ...seconds until the three reels have stopped (the pay comes then)
## ...a reel's symbol weights (KitCard.sym order: coin, seven, gem, heart, skull), drawn on loot_rng
var card_slot_weights: Array[int] = [5, 1, 3, 2, 2]
var card_slot_pay: Array[int] = [15, 77, 30, 0, 0]   # ...three alike pay this (three hearts: a heart; a skull anywhere: nothing)
var card_slot_pair := 5              # ...two alike: the bits back
var card_cheat_weights: Array[int] = [5, 1, 3, 1, 0]   # CHEATER: the rigged reel (three alike, never a skull)
var card_cheat_grow := 0.5           # ...each win pays this much more than the first (x1, x1.5, x2, ...)
var card_cheat_suspicion := 0.2      # ...a win fills the (hidden, M117.6.1) SUSPICION this much; full: caught
var card_shop_link_chance := 0.35    # M117.6.1: an overclocked Shop's stock (and restock) holds a LINK LV UP this often (pick_rng)
var card_cheat_security := 3         # ...caught: this many of the stage's enemies come in, the reels lock for the stage
var card_path_cache_bits := 12      # Path (M76): a CACHE room's data cache, opened with E once the room is clean
var card_path_restore_hearts := 2   # ...a RESTORE room's station heals this many hearts (once)
var card_pit_stop_hearts := 2       # M115: the BOOT SECTOR's pit stop: its restore point heals this many hearts (once), after its fight
var card_path_elite_bits := 15      # ...an ELITE room's elite, when the stage's key card is already found: this bounty instead
var card_path_weights: Array[int] = [4, 3, 2, 2]   # ...how often each card is dealt: FIGHT, CACHE, ELITE, RESTORE (pick_rng)
# M77 (weapons: rarity, three epic guns, the Fusion and Evolve modules). First guesses.
## M155 (owner 2026-12-18, v56b): the armory sells no gun now, so M154's late odds (armories into RASTER 30/50/20,
## NETWORK 10/50/40, SOURCE 0/40/60) moved to the elites' drops, by the stage the elite is on (stage_no 4 RASTER,
## 5 NETWORK, 6 SOURCE), never below card_drop_weights' last row. The champions keep card_drop_weights.
var card_elite_late_weights := {4: [10, 50, 40], 5: [10, 50, 40], 6: [0, 40, 60]}
var card_elite_late_gun_chance := 0.5   # ...and an elite there drops a gun this often (card_elite_gun_chance elsewhere)
var card_rarity_weights: Array[int] = [60, 32, 8]   # the armory / shop / cache weapon draw by rarity: common, rare, epic (pick_rng)
var card_term_weapon_prices: Array[int] = [40, 60, 90]   # ...the armory sells a weapon at this price by its rarity (common, rare, epic)
var card_shop_weapon_rarity: Array[float] = [1.0, 1.5, 2.25]   # ...the Shop's weapon price times this by rarity
# M77e (owner playtest 2026-12-04): floor guns are drawn by rarity per stage, not always epic.
var card_elite_gun_chance := 0.35    # the elite drops a gun on the floor this often (a luck draw on loot_rng; M77: an epic at 0.15)
var card_drop_weights := [[60, 32, 8], [30, 50, 20], [10, 50, 40]]   # ...a dropped gun's rarity by stage: common, rare, epic (the last row past stage 3)
var card_champion_gun_chance := 0.12     # Champion: a champion drops a gun this often (a luck draw on loot_rng; at most one a room)...
var card_champion_gun_chance_1 := 0.24   # M102: ...at 1.0
var card_champion_gun_chance_oc := 0.12  # ...overclocked (every common enemy is one): this often each (M102: was 0.05)
var card_cache_epic_chance := 0.35   # Locked room overclocked: the cache's gun is an epic this often (a luck draw on loot_rng)...
var card_cache_oc_weights: Array[int] = [0, 1, 0]   # M102: ...else one by these rarity weights (rare); 1.0's gun goes by the stage's drop weights
var card_boss_epic := true           # every boss drops an epic gun the hand lacks (pick_rng)
var card_gun_floor_reach := 70.0     # world px: E takes a gun lying on the floor from this close
var card_mag_packet := 30            # Packet SMG: its magazine...
var card_packet_jitter := 9.0        # ...each packet leaves up to this many degrees off the aim (a fixed cycle, no RNG)
var card_packet_retransmit := 0.8    # ...rank 6: a missed packet's bounce toward the nearest enemy keeps this share of its damage
var card_mag_rail := 4               # Overflow railgun: its magazine...
var card_rail_charge_s := 0.8        # ...seconds of holding the trigger for a full charge
var card_rail_min := 0.35            # ...a release before full fires at least this share of the damage
var card_rail_overflow_deg := 7.0    # ...rank 6: a full charge also fires a second rail this far off the aim
var card_mag_firewall := 40          # Firewall: its magazine...
var card_fire_tile_s := 2.5          # ...a burning floor tile lasts this long...
var card_fire_tick_s := 0.4          # ...and burns what stands in it this often...
var card_fire_damage := 0.5          # ...for this much
var card_fire_every_s := 0.12        # ...a new tile at most this often
var card_fire_wall_s := 2.0          # ...rank 6: the line is a wall that stops enemy shots this long
var card_mag_fused := 10             # a legendary (fused) gun's magazine (the RAM launcher keeps card_mag_ram)
var card_mag_ram := 5
var card_ram_fuse_s := 1.2           # RAM launcher: a stuck block blows after this long...
var card_ram_stack := 3              # ...or at once when this many touch (within card_ram_touch)
var card_ram_touch := 1.6 * TILE
var card_tesla_jumps := 3            # Tesla gun: a hit arcs to this many nearby enemies
var card_bit_bounces := 3            # Bit gun: a 0 bounces off walls this many times (a 1 pierces card_bit_pierce)
var card_bit_pierce := 4
var card_evo_damage := 1.2           # Evolve: an evolved gun's damage times this (plus its family's bonus)
var card_evo_dash_recovery := 0.6    # Evolve prototype (M77c at 1.0; the M82 swap moved it to the prototype, revertible commit): the dash recovers in this share of its time (the classic dash's cooldown; Slow motion's meter refill, Teleport's charge, Grapple's hook when they own the dash)
# M77d (owner 2026-12-04): Evolve overclocked evolves one overclocked module (and itself); each
# module has its own evolution (no generic per-tag bonus any more). First guesses.
var card_evo_sign_s := 0.5           # an evolved module's small sign (a lime ring and a glint) shows at most this often
var card_evo_antic_shot := 0.6       # Anticipation evolved: enemy shots fly at this share of their speed...
var card_evo_antic_windup := 0.6     # ...and a wind-up runs at this share of its speed (it lasts 1/0.6 as long)
var card_evo_decoy_s := 2.5          # Teleport evolved: the decoy left where the player blinked from draws the enemies this long...
var card_evo_decoy_rest_s := 2.5     # ...and the next one needs this long after it ends (M77d review: no decoy kept up all the time)
var card_evo_hook_blast_radius := 1.6 * TILE   # Grapple evolved: the pulled enemy explodes on arrival (enemies only)...
var card_evo_hook_blast_damage := 2.0
var card_evo_hook_blast_knockback := 220.0
var card_evo_flask_charges := 1      # Flask evolved: this many more charges...
var card_evo_flask_heal := 2.0       # ...and every drink heals this many hearts
var card_evo_level_hearts := 1       # Level-up evolved: every level also gives this many max hearts (no cap)
var card_evo_gold_min := 7           # Gold evolved: every reel spin pays at least this many bits
var card_evo_ally_s := 3.0           # Swarm evolved: an extra fights for the player this long after it spawns...
var card_evo_ally_fire_s := 0.6      # ...shooting the nearest other enemy this often...
var card_evo_ally_damage := 1.0      # ...this hard
var card_evo_par_mult := 1.25        # Timer evolved: the par time times this
var card_evo_rule_pick_s := 4.0      # Mutation evolved: E swaps the room's rule for the other one this long after walking in
var card_evo_path_mult := 2          # Path evolved: the rewards of a room the route screen dealt times this
# M108 (owner 2026-12-09, the v21 mockup): the Katana and the Parry modules, the ONE CUT combo. First guesses.
var card_katana_reach := 2.2 * TILE      # Katana: the slash reaches this far past the lunge...
var card_katana_arc_deg := 150.0         # ...across this cone toward the cursor (M108.3: one wide slash; the 3-cut string is gone)
var card_katana_lunge := 1.25 * TILE     # M108.3: ...the player lunges this far into the slash (a wall stops it)...
var card_katana_lunge_s := 0.09          # ...in this long...
var card_katana_lunge_gap := 1.1 * TILE  # ...and stops this short of the nearest enemy ahead (the blade reaches, the body does not touch)
var card_katana_rank_speed := 0.06       # ...each rank past the first recovers this much faster (the edge's recovery is the def's cooldown: 0.65 s; its damage 8: M108.4; a dash clears the recovery)
var card_katana_knockback := 200.0       # ...a cut's push (the body's own impulse)
var card_katana_shove := 0.55 * TILE     # M108.2: ...and a cut enemy slides back this far (x1.6 on the finisher; never a boss)...
var card_katana_shove_s := 0.1           # ...in this long (a wall stops it)
var card_katana_wave_mult := 0.5         # Katana overclocked, the sword wave: the swing's damage times this...
var card_katana_wave_range := 6.0 * TILE # ...flying this far (its speed is the def's), through enemies
var card_katana_cut_reach := 0.7 * TILE  # Katana evolved: a wave cuts the enemy shots this near it (a swing cuts those in its cone)
var card_katana_wave_band := 0.46        # M108.5: the wave is the slash's whole stroke: it cuts every enemy this deep a band inside the reach, across the slash's cone (the drawing's thickness: KitMods3.WAVE_THICK)
var card_blade_stop_frames := 3          # the hit-stop of a parry and of ONE CUT's strike: drawn frames (0: none; never under reduce_flashing)
var card_katana_hit_stop := 4            # M108.4 (owner: "small freeze on impact"): ...of a slash that hits: drawn frames...
var card_katana_kill_stop := 7           # ...and of one that kills
var card_katana_shake := 2.0             # ...the camera shakes this many art px on a slash that hits (x1.5 on a kill; times the shake setting)...
var card_katana_shake_s := 0.14          # ...for this long
var card_katana_kill_slow := 0.35        # M108.4 (owner: "not sure"): with Slow motion or Anticipation on the card, a slash that kills slows the world this many real seconds after its hit-stop (0: off)...
var card_katana_kill_slow_factor := 0.35 # ...to this speed (the player too)
var card_parry_window := 0.2             # Parry: the stance's active seconds (prototype)...
var card_parry_window_1 := 0.3           # ...from 1.0
var card_parry_miss_s := 1.5             # ...a stance that parried nothing cools this long (a parry: no cooldown)
var card_parry_arc := 1.2 * TILE         # ...an enemy shot this near the player during the stance is sent back
var card_parry_back_mult := 2.0          # ...at this times its damage...
var card_parry_back_speed := 1.25        # ...and this times its speed, toward the cursor
var card_parry_iframes := 0.25           # ...seconds nothing hurts after a parry
var card_parry_push := 1.25 * TILE       # ...a parried touch slides the attacker back this far (in card_parry_push_s)...
var card_parry_push_s := 0.12
var card_parry_stun_s := 0.5             # ...and stuns it this long after the slide (a boss's body is never parried)
var card_parry_overdrive_s := 3.5        # Parry overclocked, Overdrive: a parry starts (or refills) this many seconds...
var card_parry_overdrive := 0.3          # ...of this much more move speed, fire rate and swing speed
var card_parry_evo_reach := 2.0 * TILE   # Parry evolved: one parry sends back every enemy shot this near
var card_onecut_mult := 3.0              # ONE CUT (Katana + Parry): the shadow strike's damage, the blade's times this
var card_onecut_behind := 1.1 * TILE     # ...the player ends this far behind the attacker...
var card_onecut_dash_s := 0.12           # M108.3: ...after a dash through it this long (nothing hurts meanwhile; the dash's cooldown is untouched)
var card_onecut_boss_reach := 3.0 * TILE # ...no dash through a boss: the strike lands only this near it
var card_onecut_iframes := 0.3           # ...seconds nothing hurts after the strike
# M109 (owner 2026-12-09 / 2026-12-10, the v21 mockup): the Transform and the Trainer modules, the ALPHA combo. First guesses.
var card_beast_kills := 12               # Transform: the gauge fills in this many kills (kept between rooms)
var card_beast_s := 6.0                  # ...Q on a full gauge: the beast form lasts this long (prototype)...
var card_beast_s_1 := 9.0                # ...from 1.0
var card_beast_hit_cost := 1.0           # ...a hit taken in form costs this many seconds of it, not a heart...
var card_beast_iframes := 0.4            # ...and nothing hurts for this long after
var card_beast_end_iframes := 0.6        # ...and nothing hurts for this long after the form ends (owner 2026-12-10; 0: off)
var card_beast_swipe := 4.0              # ...the claws (the fire button): this much damage...
var card_beast_swipe_reach := 2.0 * TILE # ...this far from the beast...
var card_beast_swipe_arc_deg := 140.0    # ...across this cone toward the cursor...
var card_beast_swipe_s := 0.32           # ...one swipe every this many seconds...
var card_beast_swipe_knockback := 260.0  # ...its push
var card_beast_leap := 4.5 * TILE        # Transform 1.0, the leap slam (the dash key): it lands this far toward the cursor at most (a wall stops it)...
var card_beast_leap_s := 0.28            # ...in this long (nothing hurts meanwhile)...
var card_beast_leap_cool := 1.0          # ...one leap every this many seconds
var card_beast_slam := 3.0               # ...the landing's damage...
var card_beast_slam_reach := 2.0 * TILE  # ...this far around it...
var card_beast_slam_stun := 0.5          # ...and its stun (never a boss)
var card_beast_kill_s := 1.5             # Transform overclocked: a kill in form adds this many seconds...
var card_beast_cap_s := 15.0             # ...a form never lasts longer than this in all
var card_beast_roar_stun := 2.0          # ...the form ends on a roar: every enemy of the room is stunned this long (never a boss)
var card_beast_evo_shots := 16           # Transform evolved, the last elite's attack (Q in form, once a form): a ring of this many shots...
var card_beast_evo_damage := 2.0         # ...each this hard
var card_trainer_capture_hp := 0.25      # Trainer: E captures a common enemy at this share of its HP or under...
var card_trainer_capture_min := 1.0      # ...or at its last hit point (a 3 HP enemy never shows 25%)
var card_trainer_reach := 2.1 * TILE     # ...from this near (M137.2 owner: 1.6 -> 2.1 tiles, +30%; STRATEGY MODE's CAPTURE reads it too)
var card_trainer_champion_lv := 3        # ...a captured champion joins at this level
var card_trainer_levels: Array[int] = [2, 5, 9, 14]   # ...a monster's own kills for LV 2, 3, 4, 5
var card_trainer_hp := 3.0               # ...its HP at LV 1...
var card_trainer_hp_lv := 0.5            # ...plus this a level (whole points: 3 3 4 4 5)
var card_trainer_damage := 1.0           # ...its attack's damage at LV 1...
var card_trainer_damage_lv := 0.25       # ...plus this share a level
var card_trainer_hit_s := 0.8            # ...a melee monster hits every this many seconds...
var card_trainer_shot_s := 1.2           # ...a shooter fires every...
var card_trainer_lunge_s := 1.6          # ...a lunger lunges every (its hit: twice the damage)...
var card_trainer_blast_s := 3.0          # ...a blaster pops every (twice the damage, card_trainer_blast_reach around it)
var card_trainer_blast_reach := 1.5 * TILE
var card_trainer_speed := 300.0          # ...its walk, world px a second
var card_trainer_follow := 1.8 * TILE    # ...with no enemy it stays this near the player
var card_trainer_sight := 9.0 * TILE     # ...it picks its own target this near (the enemy the player last hit comes first)
var card_trainer_range := 5.0 * TILE     # ...a shooter fires from this far
var card_trainer_hurt_s := 1.2           # ...it takes one hit at most every this many seconds (a shot, an enemy's touch)
var card_trainer_wave_s := 4.0           # Trainer overclocked: a LV 5 monster's second attack, a shockwave every this many seconds...
var card_trainer_wave_reach := 2.0 * TILE
var card_trainer_wave_damage := 2.0
var card_alpha_frenzy := 1.5             # ALPHA (Trainer + Transform): in beast form the team attacks this much faster (and cannot fall)
# M129 (owner picks 2026-12-14): nine secret pairs and two legendaries on the modules that exist. First guesses, modest.
var card_spin_s := 0.35                  # SPIN CYCLE (Grapple + Katana, the blade in hand): the swing round the hooked enemy lasts this long...
var card_spin_radius := 1.2 * TILE       # ...the player ends this far from it (the swing closes in from where the hook bit)...
var card_spin_reach := 2.4 * TILE        # ...then the 360 cut hits every enemy this near the hooked one...
var card_spin_mult := 1.5                # ...at the slash's damage times this
var card_lastcall_charges := 1           # LAST CALL (Flask + Champion): a champion's kill refills this many flask charges...
var card_lastcall_extend_s := 2.0        # ...and a drink while CROWN RUSH runs adds this many seconds to it
var card_hive_reach := 2.0 * TILE        # HIVE MIND (Swarm + Trainer): capturing a horde enemy takes the horde enemies this near it...
var card_hive_max := 4                   # ...this many at most; the pack monster's LV is the bodies in it (5 at most)
var card_zero_reach := 4.0 * TILE        # PATIENT ZERO (Mutation + Swarm, a room rule on): a horde death stuns the nearest horde enemy this near...
var card_zero_stun_s := 0.8              # ...this long
var card_ricochet_shots := 3             # RICOCHET (Parry + Infinite ammo): a parried shot comes back as this many shots of the gun in hand...
var card_ricochet_spread := 8.0          # ...this many degrees apart...
var card_ricochet_speed := 720.0         # ...at this speed (the gun's damage and bullet mods)
var card_ricochet_ramp_s := 0.3          # ...and the overclocked ramp counts this long after it as fire held (it keeps climbing)
var card_piggyback_pay := 2              # PIGGYBACK (Bank + Trainer): a piggy kill banks card_piggy_pay times this, at every tier...
var card_timebomb_grow := 0.75           # TIME BOMB (Timer + Teleport): the blink's blast (every state while the par runs) grows by this share at a full par left (radius and damage)
var card_double_elite := 0.35            # DOUBLE OR NOTHING (Lucky Charm + Locked room): the cache's second opening is an elite this often (loot_rng), else its bits again
var card_stampede_s := 0.4               # STAMPEDE (Trainer + Swarm + Grapple): the team's charge down the hook's line lasts this long...
var card_stampede_width := 0.9 * TILE    # ...tramples what is this near a charging monster...
var card_stampede_mult := 2.0            # ...at the monster's damage times this...
var card_stampede_knock := 260.0         # ...and pushes it off the line
var card_dance_mult := 2.0               # BLADE DANCE (Katana + Parry + Slow motion): each parry in the slow queues a strike of the blade's damage times this...
var card_dance_gap := 0.15               # ...they land this many seconds apart when the slow ends (M132.5: the player blinks to each; was 0.1)...
var card_dance_max := 6                  # ...this many queued at most
# M130 (owner picks 2026-12-14): the MAGNET module (LOOT) and its four pairs. First guesses, modest.
var card_magnet_speed := 720.0           # Magnet: a pickup the room dropped flies to the player this fast (world px a second; the room's own pull: pickup_fly_speed)
var card_magnet_bend_reach := 2.5 * TILE # Magnet 1.0: an enemy shot this near the player, coming at it, is bent...
var card_magnet_bend_rate := 3.0         # ...turning away by up to this many radians a second (full at the player, none at the reach's edge: a nudge, never immunity)
var card_magnet_orbit_s := 1.0           # Magnet overclocked: a bit pulled from across the room circles the player this long before it is taken...
var card_magnet_orbit_r := 1.1 * TILE    # ...this far out...
var card_magnet_orbit_spin := 7.0        # ...turning this many radians a second...
var card_magnet_orbit_hit := 16.0        # ...and hits an enemy whose middle it passes this near...
var card_magnet_orbit_damage := 1.0      # ...for this much (once an enemy a bit)
var card_magnet_orbit_max := 12          # ...this many bits circle at most (the rest come straight in)
var card_polarity_reach := 1.0 * TILE    # POLARITY (Magnet + Grapple): a pickup or an enemy shot this near the hook's line rides it back (a shot is gone when the hook is)
var card_cold_bank := 1                  # COLD STORAGE (Magnet + Bank): a bit the magnet pulled from across the room also banks this many bits (one in the wallet, one in the bank)
var card_scrap_pieces := 4               # SCRAPYARD (Magnet + Crates): a broken crate flies to the player in this many pieces...
var card_scrap_speed := 540.0            # ...this fast...
var card_scrap_hit := 0.5 * TILE         # ...hitting an enemy they pass this near...
var card_scrap_damage := 2.0             # ...for this much (once an enemy a piece)
# M131 (owner picks 2026-12-14): the TRACE module (MOVE) and its pair / legendary. First guesses.
var card_trace_life := 4.0               # Trace: a chain of trace lasts this long after its last piece was laid (PROTOTYPE; M132.2: was 2)...
var card_trace_life_one := 5.0           # ...this long from 1.0 (M132.2: was 3)
var card_trace_step := 6.0               # ...a point every this many world px of the lay
var card_trace_join := 1.5 * TILE        # ...a new lay starting this near a chain's end carries it on (a straight piece between)
var card_trace_meet := 2.0 * TILE        # ...a lay ending this near an older piece of its chain closes the loop (crossing it always does; M132.2: was 0.6)
var card_trace_min_area := 1.0 * TILE * TILE   # ...a loop smaller than this is no loop
var card_trace_zap_damage := 5.0         # ...a loop zaps each enemy inside for this much (M132.2: every one, at every state)...
var card_trace_stun_s := 0.5             # ...1.0: each stunned this long
var card_trace_chains := 8               # ...this many chains at most (the oldest goes)
var card_trace_max_pts := 240            # ...this many points a chain at most (the oldest go)
var card_trace_circuit_s := 2.0          # M135.1: a closed loop stays lit (cyan, no harm) this long; its chain's other copper goes at once
var card_trace_fence_s := 3.0            # Trace evolved: a closed loop stays a live fence this long...
var card_trace_fence_damage := 2.0       # ...an enemy crossing it is zapped for this much...
var card_trace_fence_gap := 0.5          # ...once every this many seconds per fence
var card_trace_wire_damage := 2.0        # M132.2 LIVE WIRE: an enemy touching a live trace takes this much...
var card_trace_wire_gap := 0.5           # ...once every this many seconds an enemy...
var card_trace_wire_touch := 0.3 * TILE  # ...its middle this near a piece counts as touching (crossing a piece always does)
# M132 (owner approved as drafted 2026-12-14): the OVERHEAT module (RISK) and its pairs. First guesses.
var card_heat_use := 0.25                # Overheat: each use of the dash or a module key adds this much heat (1.0: a full bar)...
var card_heat_cool := 0.20               # ...it cools this much a second (game time)
var card_heat_heart := 1.0               # ...PROTOTYPE: a full bar costs this many hearts (M132.2: from 1.0 none)
var card_heat_lock := 2.0                # M132.2: a full bar starts a COOLING delay this long: no dash, no module key; the bar drains over it
var card_heat_vent_radius := 3.0 * TILE  # Overheat overclocked: a full bar vents as a blast this wide round the player...
var card_heat_vent_damage := 4.0         # ...this much damage to each enemy in it...
var card_heat_vent_knockback := 300.0    # ...pushing them off
var card_redhot_vent := 0.30             # RED HOT (Overheat + Parry): each parry vents this much heat...
var card_redhot_at := 0.5                # ...a parry over this much heat returns the shot burning...
var card_redhot_mult := 1.5              # ...for this much more damage
# M133: the UNDO module (TIME): its key rewinds the player (not the world).
var card_undo_back := 2.0                # PROTOTYPE: seconds back (the oldest point when the room is younger)...
var card_undo_back_one := 3.0            # ...from 1.0 (and the magazine of the gun in hand comes back too)
var card_undo_cooldown := 8.0            # ...seconds before the key works again (every state; Overheat clears it)
var card_undo_iframes := 0.25            # ...seconds nothing hurts after a rewind
var card_undo_echo_mult := 1.0           # evolved: the echo's replayed shots hit this hard (x the shot's own damage)
# M134: the CURSOR module (CONTROL): the mouse pointer is a body in the room.
var card_cursor_radius := 15.0           # the pointer's hit circle, world px (5 art px)...
var card_cursor_damage := 1.0            # ...a poke's damage...
var card_cursor_gap := 1.0               # ...once this many game seconds an enemy
var card_cursor_stun_s := 0.3            # 1.0: a poke stuns this long (never a boss)
var card_cursor_grab := 24.0             # 1.0: the drag key takes what lies within this of the pointer (world px)
var card_cursor_hold_s := 3.0            # OVERCLOCKED: a lifted enemy wriggles free after this long...
var card_cursor_regrab := 1.0            # ...and cannot be lifted again for this long after a drop
var card_cursor_thud := 2.0              # ...dropped onto another enemy: both take this
var card_cursor_thud_reach := 36.0       # ...when their middles are this close (world px, 0.75 tile)
var card_cursor_box_min := 24.0          # evolved: a box narrower and lower than this is a click, not a box
var card_cursor_box_damage := 2.0        # ...each enemy inside takes this...
var card_cursor_box_stun_s := 0.6        # ...and is stunned this long (never a boss)...
var card_cursor_box_gap := 4.0           # ...then the box waits this many game seconds
# M135: the PORT FORWARDING module (CONTROL): two linked ports; a shot entering one leaves the other.
var card_port_radius := 21.0             # a port's mouth, world px (7 art px: about a tile across)
var card_port_life := 6.0                # PROTOTYPE: both ports go this many game seconds after a pair stands
var card_port_hops := 2                  # a shot is forwarded this many times at most (no endless loop)
var card_port_evo_mult := 1.5            # M137.1 evolved: a player shot out of a port hits this much harder (once a shot; 1.0's x1.25 is gone)...
var card_port_evo_pierce := 1            # ...and pierces this many more enemies
var card_port_carry_gap := 0.6           # OVERCLOCKED (M137.1; evolved before): walking into a port carries you to the other, then this long before the next
var card_port_iframes := 0.15            # ...with this many seconds of i-frames
# M136: the CLOCK module (TIME): the CPU clock ticks; act on the beat.
var card_clock_period := 0.6             # game seconds between two ticks (100 BPM), from game time 0
var card_clock_window := 0.1             # a shot or a dash this close to a tick (either side) is on the beat
var card_clock_mult := 1.25              # PROTOTYPE: an on-beat shot hits this much harder
var card_clock_mult_1 := 1.5             # 1.0 up: ...this much
var card_clock_streak := 3               # OVERCLOCKED: on-beat shots in a row (on as many beats) that fire the burst
var card_clock_burst := 4                # ...the burst: this many extra shots in a fan from the gun...
var card_clock_spread := 40.0            # ...this many degrees wide (the shot's own line in the middle)
var card_clock_ring := 12                # evolved: the burst is a ring of this many round the player
var card_clock_burst_mult := 1.0         # each burst shot's damage x the gun shot's own (before the beat's boost)
# M137.2: three pairs (card-wide). IN TIME (Clock + Time-reload) has no number: the Clock's own window.
var card_clickhook_reach := 24.0         # CLICK TO HOOK (Cursor + Grapple): at the pointer the hook takes what lies this close (world px, the Cursor's grab)
var card_paste_min := 48.0               # COPY PASTE (Cursor + Crates): a dragged crate let go this far (world px, one tile) from where it was picked up leaves its copy there
# M137: the HOTFIX legendary (Mutation + Path + Lucky Charm): a fight room's patch notes. Each pair is
# [the line, its lucky version] (CardHotfix.LINES; one line of the three is lucky).
var card_hotfix_hp: Array[float] = [0.75, 0.6]           # NERF: enemies' max HP x this
var card_hotfix_slow: Array[float] = [0.8, 0.65]         # NERF: enemies' speed x this
var card_hotfix_shots: Array[float] = [0.7, 0.5]         # NERF: enemy shots' speed x this
var card_hotfix_nap: Array[float] = [3.0, 6.0]           # NERF: enemies wake this many game seconds later
var card_hotfix_remove: Array[int] = [1, 2]              # REMOVED: this many commons go (one always stays)
var card_hotfix_hits: Array[int] = [1, 2]                # REMOVED: this many hits on you are stopped whole
var card_hotfix_iframes := 0.6                           # ...with this many seconds of i-frames after each
var card_hotfix_kill_bits: Array[int] = [2, 4]           # TRADE: bits a kill...
var card_hotfix_kill_speed := 1.2                        # ...for enemies this much faster
var card_hotfix_glass_hp := 0.5                          # TRADE: enemies' max HP x this (your hits count double)...
var card_hotfix_glass_shots: Array[float] = [1.4, 1.2]   # ...for enemy shots this much faster
var card_hotfix_hearts: Array[int] = [1, 2]              # TRADE: hearts on the clear, for one more enemy
var card_hotfix_clear_bits: Array[int] = [20, 40]        # TRADE: bits on the clear...
var card_hotfix_clear_hp := 1.3                          # ...for enemies' max HP x this
# M138: the QUANTIZE legendary (Timer + Clock + Infinite ammo): a fight room snaps to its tiles on the
# CLOCK's tick (card_clock_period); one step a beat, the gun fires by itself on each tick.
var card_quantize_window := 0.15         # a step this close to a tick (either side) is on the beat (Clock's own boost keeps card_clock_window)
var card_quantize_x2 := 4                # on-beat actions in a row for the combo's x2...
var card_quantize_x3 := 8                # ...and for its x3 (damage and kill bits)
var card_quantize_big_dmg := 1.6         # elites and champions take this much damage while the room is snapped (STRATEGY MODE's x0.6 HP)
var card_quantize_hurt := 1.0            # a bite, a charge or a grid shot on your tile takes this much
var card_quantize_charge := 3            # a charger's charge: tiles a beat
var card_quantize_dizzy := 2             # ...then it stands dizzy this many beats
var card_quantize_hop := 2               # Polish (owner 2026-12-15): the dash key's hop in a snapped room: tiles at most
var card_quantize_lane := 12            # a charger tells when you share its row or column within this many tiles
var card_quantize_vacuum := 1.2          # real seconds the room's pickups fly to you after the clear
# M138.2: four pairs (card-wide). MUTAGEN (Evolve + Mutation): the room's rule has a counterpart for you.
var card_mutagen_rush := 1.25            # RUSH HOUR: you move this much faster too
var card_mutagen_skin := 1.0             # GIANTS: the room's first hit on you is this much smaller (a 1-heart hit: none)
var card_mutagen_chill := 0.6            # ICE FLOOR: an enemy your shot hits moves this much slower...
var card_mutagen_chill_s := 1.5          # ...for this many game seconds
var card_mutagen_split := 0.5            # MITOSIS: a kill by your gun splits its shot in two, each this share of the hit's damage...
var card_mutagen_split_deg := 25.0       # ...this many degrees either side of the shot's way
var card_mutagen_slow_shots := 0.7       # BIG SHOTS: the enemies' shots fly this much slower
var card_mutagen_bank := 1.5             # RUBBER WALLS: a shot of yours that bounced off a wall hits this much harder (once)
var card_mutagen_burst_radius := 1.5 * TILE   # BIT BURST: each kill bursts, a blast this wide...
var card_mutagen_burst_damage := 1.0     # ...this hard (the enemies only)
# GUN DOG (Fusion + Trainer): the Fusion key feeds the spare gun to an awake monster this near you.
var card_gundog_reach := 2.1 * TILE      # (the Trainer's E reach)
var card_gundog_damage := 0.5            # the monster's shots hit this share of the gun's own damage
var card_gundog_rate := 2.0              # ...and fire this many times slower than the gun (at least card_trainer_shot_s / 2 apart)
# BLOWBACK (Undo + Overheat): a rewind vents the heat bar as a blast at the spot you left.
var card_blowback_min := 0.1             # under this much heat nothing blows (the bar still empties)
var card_blowback_radius: Array[float] = [1.5 * TILE, 3.5 * TILE]   # the blast's radius at no heat .. a full bar
var card_blowback_damage := 6.0          # its damage at a full bar (x the heat vented)
var card_blowback_knockback := 300.0
