package main

import rl "vendor:raylib"

// The last boss, at the end of act 3: the Hollow, a giant shade that hunts
// the player through the arena. It turns the usual rule round: darkness is
// safe from light, but not from the Hollow, and it can only be hurt in light.
//
// - In darkness the Hollow is a shadow: strikes pass straight through it.
// - The arena has braziers that start cold. A strike lights one, and it
//   burns for a while before going out (striking it again keeps it going).
// - Inside a brazier's light the Hollow turns solid and slow, and can be
//   struck. Every strike that lands knocks it back and it swallows that
//   brazier's light, so the next blow needs another fire.
// - The light drains the player as usual, so waiting by a fire for the Hollow
//   to come costs composure. Touching it hurts, and it gets faster with every
//   strike that lands. Two shades share its arena, kept off by the light.

// --- Tunable values ---
HOLLOW_HEALTH          :: 6
HOLLOW_COLS            :: 17 // in maze cells
HOLLOW_ROWS            :: 9
HOLLOW_SPAWN           :: rl.Vector2{MAZE_CELL / 2, 4.5 * MAZE_CELL} // the player, on the left
HOLLOW_START           :: rl.Vector2{15.5 * MAZE_CELL, 4.5 * MAZE_CELL} // the Hollow, on the right

HOLLOW_SPEED           :: 140.0 // pixels per second in darkness, at the start
HOLLOW_SPEED_PER_HIT   :: 12.0  // added by each strike that lands
HOLLOW_SOLID_SLOW      :: 0.55  // its speed is multiplied by this in light
HOLLOW_DAMAGE          :: 20.0  // composure lost when it touches the player
HOLLOW_BODY_RADIUS     :: 24.0  // how big it is to strike and to touch
HOLLOW_KNOCKBACK_SPEED :: 520.0
HOLLOW_KNOCKBACK_DRAG  :: 6.0
HOLLOW_STUN_TIME       :: 0.8   // seconds it stays put after a strike lands or after touching the player
HOLLOW_ART_SCALE       :: 1.7
HOLLOW_SHADOW_ALPHA    :: 0.45  // how faintly it is drawn while it is a shadow

BRAZIER_COUNT          :: 5
BRAZIER_RADIUS         :: 16.0
BRAZIER_LIGHT_RADIUS   :: 105.0
BRAZIER_BURN_TIME      :: 9.0 // seconds a brazier burns once lit
BRAZIER_GUTTER_TIME    :: 2.0 // its light flickers this many seconds before going out

#assert(HOLLOW_SPEED + HOLLOW_HEALTH * HOLLOW_SPEED_PER_HIT < PLAYER_SPEED)
#assert(HOLLOW_COLS <= MAZE_MAX_COLS && HOLLOW_ROWS <= MAZE_MAX_ROWS)

BRAZIER_CELLS :: [BRAZIER_COUNT]Cell{{3, 2}, {13, 2}, {8, 4}, {3, 6}, {13, 6}} // kept off the top row, where the HUD sits

// Walls sit on the lines between cells, so every cell's center stays open.
@(rodata)
HOLLOW_WALLS := [?]rl.Rectangle {
	{648, 312, 48, 48}, {1208, 312, 48, 48}, {648, 648, 48, 48}, {1208, 648, 48, 48}, // posts round the middle brazier
	{776, 216, 352, 16}, {776, 776, 352, 16}, // slabs above and below it
	{216, 328, 16, 352}, {1672, 328, 16, 352}, // screens near either end
}
#assert(len(HOLLOW_WALLS) <= MAX_PILLARS)

// --- Data ---
Brazier :: struct {
	position:  rl.Vector2,
	burn_left: f32, // seconds until it goes out, 0 while cold
}

Hollow :: struct {
	braziers:  [BRAZIER_COUNT]Brazier,
	solid:     bool, // standing in a brazier's light, so it can be struck
	knockback: rl.Vector2, // velocity in pixels per second, fading out
	stun_time: f32,
}

// Sets up the Hollow's arena with every brazier cold. Returns where the
// player starts.
build_hollow_arena :: proc(game: ^Game) -> (spawn: rl.Vector2) {
	open_maze(&game.maze, HOLLOW_COLS, HOLLOW_ROWS)
	build_walls(&game.maze, HOLLOW_WALLS[:])
	cells := BRAZIER_CELLS
	for cell, i in cells {
		game.boss.hollow.braziers[i] = Brazier{position = cell_center(cell)}
	}
	game.boss.position = HOLLOW_START
	return HOLLOW_SPAWN
}

update_hollow :: proc(game: ^Game, dt: f32) {
	boss := &game.boss
	hollow := &boss.hollow
	player := &game.player

	for &brazier in hollow.braziers {
		if brazier.burn_left <= 0 do continue
		brazier.burn_left = max(0, brazier.burn_left - dt)
		if brazier.burn_left == 0 {
			boss.spark_at = brazier.position
			game.events += {.Wick_Snuffed}
		}
	}
	hollow.solid = lit_brazier_at(game, boss.position) >= 0

	if hollow.knockback != {} {
		move_box(&game.maze, &boss.position, hollow.knockback * dt, ENEMY_HALF_SIZE)
		hollow.knockback *= max(0, 1 - HOLLOW_KNOCKBACK_DRAG * dt)
		if rl.Vector2Length(hollow.knockback) < 1 do hollow.knockback = {}
	}
	if hollow.stun_time > 0 {
		hollow.stun_time -= dt
		return
	}

	// It always knows where the player is.
	hits := boss_info[.Hollow].health - boss.health
	speed := HOLLOW_SPEED + f32(hits) * HOLLOW_SPEED_PER_HIT
	if hollow.solid do speed *= HOLLOW_SOLID_SLOW
	waypoint := next_waypoint(&game.maze, boss.position, player.position, ENEMY_HALF_SIZE)
	move_through_maze(&game.maze, &boss.position, waypoint, speed * dt, ENEMY_HALF_SIZE)

	touching := rl.CheckCollisionCircleRec(boss.position, HOLLOW_BODY_RADIUS, player_rectangle(player^))
	if touching && player.hurt_time <= 0 && !is_dashing(player^) {
		game.composure -= HOLLOW_DAMAGE * game.stats.contact_damage // update_composure clamps it and ends the run at 0
		player.hurt_time = PLAYER_HURT_TIME
		game.events += {.Player_Hurt}
		push_hollow(hollow, boss.position - player.position)
	}
}

// The index of a burning brazier whose light reaches `point`, or -1.
lit_brazier_at :: proc(game: ^Game, point: rl.Vector2) -> int {
	for brazier, i in game.boss.hollow.braziers {
		if brazier.burn_left > 0 && is_lit_by(point, brazier.position, BRAZIER_LIGHT_RADIUS, &game.maze) do return i
	}
	return -1
}

push_hollow :: proc(hollow: ^Hollow, direction: rl.Vector2) {
	away := rl.Vector2Normalize(direction)
	if away == {} do away = {1, 0}
	hollow.knockback = away * HOLLOW_KNOCKBACK_SPEED
	hollow.stun_time = HOLLOW_STUN_TIME
}

// A swing lights (or stokes) every brazier it reaches, then hurts the Hollow
// if it is solid, or passes through it if not.
strike_hollow :: proc(game: ^Game) {
	boss := &game.boss
	hollow := &boss.hollow
	player := game.player
	for &brazier in hollow.braziers {
		if !is_in_swing(player, brazier.position, BRAZIER_RADIUS, game.stats.attack_range) do continue
		if !has_line_of_sight(&game.maze, player.position, brazier.position) do continue
		if brazier.burn_left <= 0 {
			boss.spark_at = brazier.position
			game.events += {.Brazier_Lit}
		}
		brazier.burn_left = BRAZIER_BURN_TIME
	}
	hollow.solid = lit_brazier_at(game, boss.position) >= 0

	if !is_in_swing(player, boss.position, HOLLOW_BODY_RADIUS, game.stats.attack_range) do return
	if !has_line_of_sight(&game.maze, player.position, boss.position) do return
	if !hollow.solid {
		game.events += {.Boss_Blocked}
		return
	}
	// It swallows the light it was caught in, and is thrown back.
	swallowed := lit_brazier_at(game, boss.position)
	if swallowed >= 0 {
		hollow.braziers[swallowed].burn_left = 0
		boss.spark_at = hollow.braziers[swallowed].position
		game.events += {.Wick_Snuffed}
	}
	damage_boss(game)
	push_hollow(hollow, boss.position - player.position)
	hollow.solid = false
}

// Reports whether a point is in a burning brazier's light.
is_in_hollow_light :: proc(boss: Boss, point: rl.Vector2, maze: ^Maze) -> bool {
	for brazier in boss.hollow.braziers {
		if brazier.burn_left > 0 && is_lit_by(point, brazier.position, BRAZIER_LIGHT_RADIUS, maze) do return true
	}
	return false
}

// --- Drawing ---

BRAZIER_BOWL_COLOR      :: rl.Color{60, 50, 46, 255}
BRAZIER_RIM_COLOR       :: rl.Color{120, 100, 84, 255}
BRAZIER_COAL_COLOR      :: rl.Color{30, 24, 22, 255}
BRAZIER_FLAME_COLOR     :: rl.Color{255, 190, 90, 255}
BRAZIER_FLAME_CORE      :: rl.Color{255, 245, 210, 255}
HOLLOW_SOLID_OUTLINE    :: rl.Color{255, 230, 170, 255}

// The light of every burning brazier, flickering as it gutters out.
draw_hollow_lights :: proc(boss: Boss, maze: ^Maze) {
	for brazier, i in boss.hollow.braziers {
		if brazier.burn_left <= 0 do continue
		strength: f32 = 1
		if brazier.burn_left < BRAZIER_GUTTER_TIME {
			gutter := brazier.burn_left / BRAZIER_GUTTER_TIME
			strength = 0.45 + 0.55 * gutter * (0.6 + 0.4 * abs(f32(int(seconds() * 12) % 2)))
		}
		draw_glowing_light(maze, brazier.position, BRAZIER_LIGHT_RADIUS, scale_alpha(LIGHT_CENTER_COLOR, strength), scale_alpha(LIGHT_EDGE_COLOR, strength), f32(i) * 1.9 + 4, .Flicker)
	}
}

// The braziers, then the Hollow: a faint shadow in darkness, a solid shape
// with a bright outline in light. It is gone once it bursts.
draw_hollow :: proc(boss: Boss, player_position: rl.Vector2) {
	for brazier in boss.hollow.braziers do draw_brazier(brazier)
	if has_boss_shattered(boss) do return

	hollow := boss.hollow
	solid := hollow.solid || boss.defeated
	figure := Shade{position = boss.position + boss_body_shake(boss), health = SHADE_HEALTH, hunting = true}
	if boss.hit_flash > 0 do figure.flash_time = 1
	if solid {
		rl.DrawCircleV(figure.position, HOLLOW_BODY_RADIUS + 6, rl.Fade(HOLLOW_SOLID_OUTLINE, 0.25))
	}
	draw_shade_figure(figure, player_position, 0, HOLLOW_ART_SCALE, solid ? 1 : HOLLOW_SHADOW_ALPHA)
}

// A stone bowl, cold and dark or holding a flickering fire.
draw_brazier :: proc(brazier: Brazier) {
	rl.DrawCircleV(brazier.position, BRAZIER_RADIUS, BRAZIER_RIM_COLOR)
	rl.DrawCircleV(brazier.position, BRAZIER_RADIUS - 3, BRAZIER_BOWL_COLOR)
	if brazier.burn_left <= 0 {
		rl.DrawCircleV(brazier.position, BRAZIER_RADIUS - 7, BRAZIER_COAL_COLOR)
		return
	}
	t := seconds()
	size := 0.75 + 0.25 * min(1, brazier.burn_left / BRAZIER_GUTTER_TIME)
	flame := (BRAZIER_RADIUS - 5) * size * (1 + 0.12 * f32(int(t * 10) % 3) / 2)
	rl.DrawCircleV(brazier.position, flame, BRAZIER_FLAME_COLOR)
	rl.DrawCircleV(brazier.position - {0, 2}, flame * 0.5, BRAZIER_FLAME_CORE)
}
