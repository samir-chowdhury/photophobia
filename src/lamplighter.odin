package main

import "core:math"
import rl "vendor:raylib"

// The second boss, at the end of act 2: the Lamplighter, a giant lantern
// bearer walking a loop round a dark arena. It can only be hurt by a strike
// from behind while it has not noticed the player, so the fight is about
// stealth.
//
// - It sees forward only: a lit player in front of it, with no wall in the
//   way, is spotted. Its lantern throws a cone of light ahead of it, so
//   walking up to its face always means being seen. Behind it, in darkness,
//   the player is invisible.
// - Once it spots the player it chases them, and only gives up after losing
//   sight of them for a while. Touching it hurts.
// - A strike from behind lands, then it staggers, turns and chases. A strike
//   while it is chasing, or to its face, is blocked and gives the player
//   away. Every strike that lands makes it walk faster.
// - Shades roam the arena. Striking them down gives health back, as in
//   the maze rooms, for a player who needs it.
//
// The arena has a walled island in the middle, open at the top and bottom,
// to hide in while the Lamplighter walks round it. Around its loop, short
// walls break the rest of the arena into corridors, nooks and dead ends, so
// there is always a corner to slip behind as its lantern turns.

// --- Tunable values ---
LAMPLIGHTER_HEALTH       :: 4
LAMPLIGHTER_COLS         :: 17 // in maze cells
LAMPLIGHTER_ROWS         :: 9
LAMPLIGHTER_SPAWN        :: rl.Vector2{MAZE_CELL / 2, 4.5 * MAZE_CELL} // the player, on the left behind a wall

LAMPLIGHTER_WALK_SPEED   :: 80.0  // pixels per second, at the start
LAMPLIGHTER_SPEED_PER_HIT :: 15.0 // walking speed added by each strike that lands
LAMPLIGHTER_CHASE_SPEED  :: 190.0 // slower than PLAYER_SPEED, so the player can get away
LAMPLIGHTER_SIGHT_RANGE  :: 380.0 // how far away a lit player in front of it is seen
LAMPLIGHTER_LOSE_TIME    :: 2.0   // seconds out of its sight before it gives up a chase
LAMPLIGHTER_STAGGER_TIME :: 0.7   // seconds it reels after a strike lands, before it chases
LAMPLIGHTER_TOUCH_PAUSE  :: 0.6   // seconds it stands still after touching the player
LAMPLIGHTER_DAMAGE       :: 20.0  // health lost when it touches the player
LAMPLIGHTER_BODY_RADIUS  :: 22.0  // how big it is to strike and to touch
LAMPLIGHTER_BACK_DOT     :: 0.0   // behind it means facing·(towards the player) below this
LAMPLIGHTER_ART_SCALE    :: 1.3

LAMPLIGHTER_CONE_LENGTH  :: 250.0
LAMPLIGHTER_CONE_HALF    :: 30.0  // degrees either side of where it faces
LAMPLIGHTER_GLOW_RADIUS  :: 45.0  // the small light all round the lantern
LAMPLIGHTER_SHADES       :: 3     // shades roaming its arena, for health

#assert(LAMPLIGHTER_CHASE_SPEED < PLAYER_SPEED)
#assert(LAMPLIGHTER_WALK_SPEED + LAMPLIGHTER_HEALTH * LAMPLIGHTER_SPEED_PER_HIT < LAMPLIGHTER_CHASE_SPEED)

// Its route, in walking order: a loop round the island.
LAMPLIGHTER_ROUTE_LENGTH :: 6
LAMPLIGHTER_ROUTE :: [LAMPLIGHTER_ROUTE_LENGTH]Cell{{3, 2}, {8, 2}, {13, 2}, {13, 6}, {8, 6}, {3, 6}}
LAMPLIGHTER_START :: 2 // it starts at the top right corner of the loop, walking down

// Walls sit on the lines between cells, so every cell's center stays open.
// The island's top and bottom walls leave a gap in column 8.
@(rodata)
LAMPLIGHTER_WALLS := [?]rl.Rectangle {
	{552, 328, 352, 16}, {1000, 328, 352, 16}, // island top, either side of the gap
	{552, 664, 352, 16}, {1000, 664, 352, 16}, // island bottom
	{552, 328, 16, 352}, {1336, 328, 16, 352}, // island sides
	{216, 328, 16, 352}, {1672, 328, 16, 352}, // screens left and right of the route
	{540, 92, 40, 40}, {1324, 92, 40, 40}, {540, 876, 40, 40}, {1324, 876, 40, 40}, // corner posts
}
#assert(len(LAMPLIGHTER_WALLS) <= MAX_PILLARS)

// The maze walls round the loop, as maze cells with a wall on their east or
// south side. None of them crosses the loop, so its route stays open, and
// every cell can still be walked to (test_boss_arenas_are_fair checks both).
@(rodata)
LAMPLIGHTER_EAST_WALLS := [?]Cell {
	{1, 1}, {3, 1}, {7, 0}, {9, 1}, {12, 0}, {14, 1}, // above the loop
	{1, 7}, {3, 7}, {7, 8}, {9, 7}, {12, 8}, {14, 7}, // below it
	{6, 4}, {9, 4}, // inside the island
}
@(rodata)
LAMPLIGHTER_SOUTH_WALLS := [?]Cell {
	// Along the top and bottom of the loop, with gaps to step through.
	{0, 1}, {1, 1}, {4, 1}, {5, 1}, {7, 1}, {9, 1}, {11, 1}, {12, 1}, {15, 1}, {16, 1},
	{0, 6}, {1, 6}, {4, 6}, {5, 6}, {7, 6}, {9, 6}, {11, 6}, {12, 6}, {15, 6}, {16, 6},
	{2, 0}, {14, 0}, {2, 7}, {14, 7}, // nooks in the corners
	{4, 3}, {12, 4}, // between the loop and the island
	{5, 4}, {6, 4}, {10, 3}, {11, 3}, // inside the island
}
#assert(LAMPLIGHTER_COLS <= MAZE_MAX_COLS && LAMPLIGHTER_ROWS <= MAZE_MAX_ROWS)

// --- Data ---
Lamplighter_State :: enum {
	Walk,    // along its route
	Alert,   // chasing the player
	Stagger, // reeling from a strike
}

Lamplighter :: struct {
	state:       Lamplighter_State,
	facing:      rl.Vector2, // where it looks, and where its cone points
	next_point:  int,        // the point on its route it is walking to
	timer:       f32, // seconds left of staggering or of a pause after touching
	unseen_time: f32, // seconds since a chasing Lamplighter last saw the player
}

// Sets up the Lamplighter's arena and puts it on its route. Returns where
// the player starts.
build_lamplighter_arena :: proc(game: ^Game) -> (spawn: rl.Vector2) {
	open_maze(&game.maze, LAMPLIGHTER_COLS, LAMPLIGHTER_ROWS)
	for cell in LAMPLIGHTER_EAST_WALLS do game.maze.wall_east[cell.y][cell.x] = true
	for cell in LAMPLIGHTER_SOUTH_WALLS do game.maze.wall_south[cell.y][cell.x] = true
	build_walls(&game.maze, LAMPLIGHTER_WALLS[:])
	lamplighter := &game.boss.lamplighter
	game.boss.position = route_point(LAMPLIGHTER_START)
	lamplighter.next_point = (LAMPLIGHTER_START + 1) % LAMPLIGHTER_ROUTE_LENGTH
	lamplighter.facing = rl.Vector2Normalize(route_point(lamplighter.next_point) - game.boss.position)
	return LAMPLIGHTER_SPAWN
}

// Where point `i` of its route is.
route_point :: proc(i: int) -> rl.Vector2 {
	route := LAMPLIGHTER_ROUTE
	return cell_center(route[i])
}

update_lamplighter :: proc(game: ^Game, dt: f32) {
	boss := &game.boss
	lamplighter := &boss.lamplighter
	player := &game.player

	if lamplighter.state != .Alert && lamplighter_sees(game, player.position) do alert_lamplighter(game)

	lamplighter.timer = max(0, lamplighter.timer - dt)
	hits := boss_info[.Lamplighter].health - boss.health
	switch lamplighter.state {
	case .Walk:
		if lamplighter.timer > 0 do break // pausing after touching the player
		goal := route_point(lamplighter.next_point)
		if rl.Vector2Distance(boss.position, goal) <= ENEMY_TARGET_REACHED {
			lamplighter.next_point = (lamplighter.next_point + 1) % LAMPLIGHTER_ROUTE_LENGTH
			break
		}
		speed := tuning.lamplighter_walk_speed + f32(hits) * tuning.lamplighter_speed_per_hit
		walk_lamplighter(game, goal, speed * dt)

	case .Stagger:
		if lamplighter.timer <= 0 do alert_lamplighter(game)

	case .Alert:
		if lamplighter_tracks(game, player.position) {
			lamplighter.unseen_time = 0
		} else {
			lamplighter.unseen_time += dt
		}
		if lamplighter.unseen_time >= tuning.lamplighter_lose_time {
			// Back to the route, from whichever point is nearest.
			lamplighter.state = .Walk
			lamplighter.next_point = nearest_route_point(boss.position)
			break
		}
		if lamplighter.timer > 0 do break // pausing after touching the player
		walk_lamplighter(game, player.position, tuning.lamplighter_chase_speed * dt)
	}

	// Touching it hurts, unless dashing through.
	touching := rl.CheckCollisionCircleRec(boss.position, LAMPLIGHTER_BODY_RADIUS, player_rectangle(player^))
	if touching && player.hurt_time <= 0 && !is_dashing(player^) && lamplighter.state != .Stagger {
		game.health -= tuning.lamplighter_damage * game.stats.contact_damage // update_health clamps it and ends the run at 0
		player.hurt_time = tuning.player_hurt_time
		game.events += {.Player_Hurt}
		lamplighter.timer = LAMPLIGHTER_TOUCH_PAUSE
		if lamplighter.state != .Alert do alert_lamplighter(game)
	}
}

// Moves it towards `target` through the arena by up to `distance`, facing the
// way it walks.
walk_lamplighter :: proc(game: ^Game, target: rl.Vector2, distance: f32) {
	boss := &game.boss
	waypoint := next_waypoint(&game.maze, boss.position, target, ENEMY_HALF_SIZE)
	direction := rl.Vector2Normalize(waypoint - boss.position)
	if direction != {} do boss.lamplighter.facing = direction
	move_through_maze(&game.maze, &boss.position, waypoint, distance, ENEMY_HALF_SIZE)
}

// It notices the player and gives chase.
alert_lamplighter :: proc(game: ^Game) {
	lamplighter := &game.boss.lamplighter
	lamplighter.state = .Alert
	lamplighter.unseen_time = 0
	toward := rl.Vector2Normalize(game.player.position - game.boss.position)
	if toward != {} do lamplighter.facing = toward
	game.events += {.Boss_Alerted}
}

// Reports whether it can see a point in front of it: lit by anything, close
// enough, and with no wall in the way.
lamplighter_sees :: proc(game: ^Game, point: rl.Vector2) -> bool {
	boss := game.boss
	offset := point - boss.position
	if rl.Vector2Length(offset) > tuning.lamplighter_sight_range do return false
	if rl.Vector2DotProduct(boss.lamplighter.facing, rl.Vector2Normalize(offset)) <= 0 do return false
	return is_lit(game, point) && has_line_of_sight(&game.maze, boss.position, point)
}

// While chasing, it keeps track of the player in light or darkness as long
// as they stay close and in plain sight.
lamplighter_tracks :: proc(game: ^Game, point: rl.Vector2) -> bool {
	if rl.Vector2Distance(point, game.boss.position) > tuning.lamplighter_sight_range do return false
	return has_line_of_sight(&game.maze, game.boss.position, point)
}

// Reports whether a strike from `point` would land: it is not chasing or
// reeling, and `point` is behind it.
is_behind_lamplighter :: proc(boss: Boss, point: rl.Vector2) -> bool {
	lamplighter := boss.lamplighter
	if lamplighter.state == .Alert || lamplighter.state == .Stagger do return false
	toward := rl.Vector2Normalize(point - boss.position)
	return rl.Vector2DotProduct(lamplighter.facing, toward) < LAMPLIGHTER_BACK_DOT
}

nearest_route_point :: proc(from: rl.Vector2) -> int {
	best := 0
	for i in 1 ..< LAMPLIGHTER_ROUTE_LENGTH {
		if rl.Vector2Distance(route_point(i), from) < rl.Vector2Distance(route_point(best), from) do best = i
	}
	return best
}

// A swing that reaches it lands from behind, and is blocked otherwise.
strike_lamplighter :: proc(game: ^Game) {
	boss := &game.boss
	if !is_in_swing(game.player, boss.position, LAMPLIGHTER_BODY_RADIUS, game.stats.attack_range) do return
	if !has_line_of_sight(&game.maze, game.player.position, boss.position) do return

	if !is_behind_lamplighter(boss^, game.player.position) {
		game.events += {.Boss_Blocked}
		if boss.lamplighter.state != .Alert && boss.lamplighter.state != .Stagger do alert_lamplighter(game)
		return
	}
	damage_boss(game)
	if boss.defeated do return
	boss.lamplighter.state = .Stagger
	boss.lamplighter.timer = LAMPLIGHTER_STAGGER_TIME
}

// Reports whether a point is in its light: the glow round its lantern, or
// its cone. Walls block both.
is_in_lamplighter_light :: proc(boss: Boss, point: rl.Vector2, maze: ^Maze) -> bool {
	if is_lit_by(point, boss.position, LAMPLIGHTER_GLOW_RADIUS, maze) do return true
	return is_in_lamplighter_cone(boss, point, maze)
}

is_in_lamplighter_cone :: proc(boss: Boss, point: rl.Vector2, maze: ^Maze) -> bool {
	offset := point - boss.position
	if rl.Vector2Length(offset) > LAMPLIGHTER_CONE_LENGTH do return false
	facing_angle := direction_angle(boss.lamplighter.facing)
	if abs(angle_difference(direction_angle(offset), facing_angle)) > LAMPLIGHTER_CONE_HALF do return false
	return maze == nil || has_line_of_sight(maze, boss.position, point)
}

// --- Drawing ---

LAMPLIGHTER_OUTLINE_COLOR :: rl.Color{235, 200, 120, 255}

// Its cone and glow, which fade during its defeat.
draw_lamplighter_lights :: proc(boss: Boss, maze: ^Maze) {
	left := boss_light_left(boss)
	if left < 0.01 do return
	angle := direction_angle(boss.lamplighter.facing)
	draw_light_cone(maze, boss.position, angle, LAMPLIGHTER_CONE_HALF, LAMPLIGHTER_CONE_LENGTH, scale_alpha(ENEMY_LIGHT_CENTER_COLOR, left), scale_alpha(ENEMY_LIGHT_EDGE_COLOR, left), 7)
	draw_glowing_light(maze, boss.position, LAMPLIGHTER_GLOW_RADIUS, scale_alpha(ENEMY_LIGHT_CENTER_COLOR, left), scale_alpha(ENEMY_LIGHT_EDGE_COLOR, left), 7, .Flicker)
}

// The Lamplighter: a giant bearer that glows red and shows a "!" while
// chasing, and spins round while reeling. It is gone once it bursts.
draw_lamplighter :: proc(boss: Boss) {
	if has_boss_shattered(boss) do return

	lamplighter := boss.lamplighter
	chasing := lamplighter.state == .Alert
	figure := Enemy{position = boss.position + boss_body_shake(boss), state = chasing ? .Chase : .Wander}
	look := lamplighter.facing
	if lamplighter.state == .Stagger do look = {math.cos(seconds() * 14), 0} // it reels from side to side
	outline: rl.Color = chasing ? ENEMY_OUTLINE_CHASE : LAMPLIGHTER_OUTLINE_COLOR
	flash := boss.hit_flash / BOSS_HIT_FLASH_TIME // its whole body flashes red when a strike lands
	head_top := draw_bearer_figure(figure, figure.position + look * 10, outline, 0, LAMPLIGHTER_ART_SCALE, flash)
	// A red flash when a strike lands, like the Beacon's.
	if boss.hit_flash > 0 {
		rl.DrawCircleV(figure.position, LAMPLIGHTER_BODY_RADIUS * 1.4, rl.Fade(rl.RED, 0.8 * boss.hit_flash / BOSS_HIT_FLASH_TIME))
	}
	if chasing {
		text_width := rl.MeasureText(ENEMY_ALERT_TEXT, ENEMY_ALERT_FONT_SIZE)
		rl.DrawText(ENEMY_ALERT_TEXT, i32(head_top.x) - text_width / 2, i32(head_top.y) - ENEMY_ALERT_GAP - ENEMY_ALERT_FONT_SIZE, ENEMY_ALERT_FONT_SIZE, ENEMY_OUTLINE_CHASE)
	}
}
