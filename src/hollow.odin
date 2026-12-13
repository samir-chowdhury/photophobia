package main

import rl "vendor:raylib"

// The last boss, at the end of act 3: the Hollow, a giant shade that hunts
// the player through the arena. It turns the usual rule round: darkness is
// safe from light, but not from the Hollow, and it can only be hurt in light.
//
// - In darkness the Hollow is a shadow: strikes pass straight through it.
// - The arena has candles that start cold. A strike lights one, and it
//   burns for a while before going out (striking it again keeps it going).
// - Inside a candle's light the Hollow turns solid and slow, and can be
//   struck. Every strike that lands knocks it back and it swallows that
//   candle whole: the candle is gone for the rest of the fight, so each blow
//   needs one of the candles still standing. There is one candle per strike
//   it takes to bring down, so none can be wasted.
// - The light drains the player as usual, so waiting by a candle for the Hollow
//   to come costs health. Touching it hurts, and it gets faster with every
//   strike that lands. Two shades share its arena, kept off by the light.

// --- Tunable values ---
HOLLOW_HEALTH          :: 5 // one strike per candle
HOLLOW_COLS            :: 17 // in maze cells
HOLLOW_ROWS            :: 9
HOLLOW_SPAWN           :: rl.Vector2{MAZE_CELL / 2, 4.5 * MAZE_CELL} // the player, on the left
HOLLOW_START           :: rl.Vector2{15.5 * MAZE_CELL, 4.5 * MAZE_CELL} // the Hollow, on the right

HOLLOW_SPEED           :: 140.0 // pixels per second in darkness, at the start
HOLLOW_SPEED_PER_HIT   :: 12.0  // added by each strike that lands
HOLLOW_SOLID_SLOW      :: 0.55  // its speed is multiplied by this in light
HOLLOW_DAMAGE          :: 20.0  // health lost when it touches the player
HOLLOW_BODY_RADIUS     :: 24.0  // how big it is to strike and to touch
HOLLOW_KNOCKBACK_SPEED :: 520.0
HOLLOW_KNOCKBACK_DRAG  :: 6.0
HOLLOW_STUN_TIME       :: 0.8   // seconds it stays put after a strike lands or after touching the player
HOLLOW_ART_SCALE       :: 1.7
HOLLOW_SHADOW_ALPHA    :: 0.45  // how faintly it is drawn while it is a shadow

CANDLE_COUNT           :: 5
CANDLE_RADIUS          :: 16.0
CANDLE_LIGHT_RADIUS    :: 105.0
CANDLE_BURN_TIME       :: 9.0 // seconds a candle burns once lit
CANDLE_GUTTER_TIME     :: 2.0 // its light flickers this many seconds before going out

#assert(HOLLOW_SPEED + HOLLOW_HEALTH * HOLLOW_SPEED_PER_HIT < PLAYER_SPEED)
#assert(CANDLE_COUNT >= HOLLOW_HEALTH) // each strike uses up a candle
#assert(HOLLOW_COLS <= MAZE_MAX_COLS && HOLLOW_ROWS <= MAZE_MAX_ROWS)

CANDLE_CELLS :: [CANDLE_COUNT]Cell{{3, 2}, {13, 2}, {8, 4}, {3, 6}, {13, 6}} // kept off the top row, where the HUD sits

// Walls sit on the lines between cells, so every cell's center stays open.
@(rodata)
HOLLOW_WALLS := [?]rl.Rectangle {
	{648, 312, 48, 48}, {1208, 312, 48, 48}, {648, 648, 48, 48}, {1208, 648, 48, 48}, // posts round the middle candle
	{776, 216, 352, 16}, {776, 776, 352, 16}, // slabs above and below it
	{216, 328, 16, 352}, {1672, 328, 16, 352}, // screens near either end
}
#assert(len(HOLLOW_WALLS) <= MAX_PILLARS)

// --- Data ---
Candle :: struct {
	position:  rl.Vector2,
	burn_left: f32,  // seconds until it goes out, 0 while cold
	used:      bool, // swallowed by the Hollow: gone for the rest of the fight
}

Hollow :: struct {
	candles:   [CANDLE_COUNT]Candle,
	solid:     bool, // standing in a candle's light, so it can be struck
	candle_lit_once: bool, // the player has lit a candle, so the hint to do so is done
	knockback: rl.Vector2, // velocity in pixels per second, fading out
	stun_time: f32,
}

// Sets up the Hollow's arena with every candle cold. Returns where the
// player starts.
build_hollow_arena :: proc(game: ^Game) -> (spawn: rl.Vector2) {
	open_maze(&game.maze, HOLLOW_COLS, HOLLOW_ROWS)
	build_walls(&game.maze, HOLLOW_WALLS[:])
	cells := CANDLE_CELLS
	for cell, i in cells {
		game.boss.hollow.candles[i] = Candle{position = cell_center(cell)}
	}
	game.boss.position = HOLLOW_START
	return HOLLOW_SPAWN
}

update_hollow :: proc(game: ^Game, dt: f32) {
	boss := &game.boss
	hollow := &boss.hollow
	player := &game.player

	for &candle in hollow.candles {
		if candle.burn_left <= 0 do continue
		candle.burn_left = max(0, candle.burn_left - dt)
		if candle.burn_left == 0 {
			boss.spark_at = candle.position
			game.events += {.Wick_Snuffed}
		}
	}
	hollow.solid = lit_candle_at(game, boss.position) >= 0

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
	speed := tuning.hollow_speed + f32(hits) * tuning.hollow_speed_per_hit
	if hollow.solid do speed *= tuning.hollow_solid_slow
	waypoint := next_waypoint(&game.maze, boss.position, player.position, ENEMY_HALF_SIZE)
	move_through_maze(&game.maze, &boss.position, waypoint, speed * dt, ENEMY_HALF_SIZE)

	touching := rl.CheckCollisionCircleRec(boss.position, HOLLOW_BODY_RADIUS, player_rectangle(player^))
	if touching && player.hurt_time <= 0 && !is_dashing(player^) {
		game.health -= tuning.hollow_damage * game.stats.contact_damage // update_health clamps it and ends the run at 0
		player.hurt_time = tuning.player_hurt_time
		game.events += {.Player_Hurt}
		push_hollow(hollow, boss.position - player.position)
	}
}

// The index of a burning candle whose light reaches `point`, or -1.
lit_candle_at :: proc(game: ^Game, point: rl.Vector2) -> int {
	for candle, i in game.boss.hollow.candles {
		if candle.burn_left > 0 && is_lit_by(point, candle.position, CANDLE_LIGHT_RADIUS, &game.maze) do return i
	}
	return -1
}

push_hollow :: proc(hollow: ^Hollow, direction: rl.Vector2) {
	away := rl.Vector2Normalize(direction)
	if away == {} do away = {1, 0}
	hollow.knockback = away * HOLLOW_KNOCKBACK_SPEED
	hollow.stun_time = HOLLOW_STUN_TIME
}

// A swing hurts the Hollow if a candle that was already burning makes it
// solid, or passes through it if not. Only then does it light (or stoke)
// every candle it reaches, so a candle lit by this swing cannot make the
// Hollow solid for the same swing: it has to be burning first.
strike_hollow :: proc(game: ^Game) {
	strike_hollow_body(game)
	light_candles_in_swing(game)
}

strike_hollow_body :: proc(game: ^Game) {
	boss := &game.boss
	hollow := &boss.hollow
	player := game.player
	if !is_in_swing(player, boss.position, HOLLOW_BODY_RADIUS, game.stats.attack_range) do return
	if !has_line_of_sight(&game.maze, player.position, boss.position) do return
	// It swallows the candle it was caught by, which is gone for good, and
	// is thrown back.
	swallowed := lit_candle_at(game, boss.position)
	if swallowed < 0 {
		game.events += {.Boss_Blocked}
		return
	}
	hollow.candles[swallowed].burn_left = 0
	hollow.candles[swallowed].used = true
	boss.spark_at = hollow.candles[swallowed].position
	game.events += {.Wick_Snuffed}
	damage_boss(game)
	push_hollow(hollow, boss.position - player.position)
	hollow.solid = false
}

light_candles_in_swing :: proc(game: ^Game) {
	boss := &game.boss
	hollow := &boss.hollow
	player := game.player
	for &candle in hollow.candles {
		if candle.used do continue
		if !is_in_swing(player, candle.position, CANDLE_RADIUS, game.stats.attack_range) do continue
		if !has_line_of_sight(&game.maze, player.position, candle.position) do continue
		if candle.burn_left <= 0 {
			boss.spark_at = candle.position
			game.events += {.Candle_Lit}
			hollow.candle_lit_once = true
		}
		candle.burn_left = tuning.candle_burn_time
	}
}

// Reports whether a point is in a burning candle's light.
is_in_hollow_light :: proc(boss: Boss, point: rl.Vector2, maze: ^Maze) -> bool {
	for candle in boss.hollow.candles {
		if candle.burn_left > 0 && is_lit_by(point, candle.position, CANDLE_LIGHT_RADIUS, maze) do return true
	}
	return false
}

// --- Drawing ---

CANDLE_DISH_COLOR       :: rl.Color{60, 50, 46, 255}
CANDLE_RIM_COLOR        :: rl.Color{120, 100, 84, 255}
CANDLE_WICK_COLOR       :: rl.Color{30, 24, 22, 255}
CANDLE_FLAME_COLOR      :: rl.Color{255, 190, 90, 255}
CANDLE_FLAME_CORE       :: rl.Color{255, 245, 210, 255}
HOLLOW_SOLID_OUTLINE    :: rl.Color{255, 230, 170, 255}

// The light of every burning candle, flickering as it gutters out.
draw_hollow_lights :: proc(boss: Boss, maze: ^Maze) {
	for candle, i in boss.hollow.candles {
		if candle.burn_left <= 0 do continue
		strength: f32 = 1
		if candle.burn_left < CANDLE_GUTTER_TIME {
			gutter := candle.burn_left / CANDLE_GUTTER_TIME
			strength = 0.45 + 0.55 * gutter * (0.6 + 0.4 * abs(f32(int(seconds() * 12) % 2)))
		}
		draw_glowing_light(maze, candle.position, CANDLE_LIGHT_RADIUS, scale_alpha(LIGHT_CENTER_COLOR, strength), scale_alpha(LIGHT_EDGE_COLOR, strength), f32(i) * 1.9 + 4, .Flicker)
	}
}

// The candles, then the Hollow: a faint shadow in darkness, a solid shape
// with a bright outline in light. It is gone once it bursts.
draw_hollow :: proc(boss: Boss, player_position: rl.Vector2) {
	for candle in boss.hollow.candles do if !candle.used do draw_candle(candle)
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

// A candle in its dish, cold and dark or holding a flickering flame.
draw_candle :: proc(candle: Candle) {
	rl.DrawCircleV(candle.position, CANDLE_RADIUS, CANDLE_RIM_COLOR)
	rl.DrawCircleV(candle.position, CANDLE_RADIUS - 3, CANDLE_DISH_COLOR)
	if candle.burn_left <= 0 {
		rl.DrawCircleV(candle.position, CANDLE_RADIUS - 7, CANDLE_WICK_COLOR)
		return
	}
	t := seconds()
	size := 0.75 + 0.25 * min(1, candle.burn_left / CANDLE_GUTTER_TIME)
	flame := (CANDLE_RADIUS - 5) * size * (1 + 0.12 * f32(int(t * 10) % 3) / 2)
	rl.DrawCircleV(candle.position, flame, CANDLE_FLAME_COLOR)
	rl.DrawCircleV(candle.position - {0, 2}, flame * 0.5, CANDLE_FLAME_CORE)
}
