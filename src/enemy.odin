package main

import "core:math/rand"
import rl "vendor:raylib"

// Lantern bearers guard posts in the maze, walking back and forth along a
// patrol route and carrying their own light. If they see the player standing
// in any light, with no wall in the way, they chase them through the maze
// until the player has been out of sight in darkness for a while, then go
// back to their route. They cannot be fought, only avoided.

// --- Tunable values ---
ENEMIES_IN_FIRST_ROOM   :: 1
ROOMS_PER_EXTRA_ENEMY   :: 1 // difficulty 1 to 5 has 1 to 5, as the mazes grow (see room_difficulty)
MAX_ENEMIES             :: ENEMIES_IN_FIRST_ROOM + (MAX_DIFFICULTY - 1) / ROOMS_PER_EXTRA_ENEMY

ENEMY_LIGHT_RADIUS :: 85.0  // the lantern's light, which drains health
ENEMY_WANDER_SPEED :: 70.0  // pixels per second, while patrolling
ENEMY_CHASE_SPEED  :: 180.0 // slower than PLAYER_SPEED, so the player can escape
ENEMY_SIGHT_RANGE  :: 280.0 // how far away a lit player is noticed, at the start of a run
ENEMY_LOSE_TIME    :: 1.5   // seconds the player must stay unseen to lose a chaser
ENEMY_HALF_SIZE    :: 12.0  // half the width of the square that bumps into walls

ENEMY_SPAWN_CLEARANCE     :: 450.0 // enemies start at least this far from the player
ENEMY_MIN_CELLS_AWAY      :: 4     // and at least this many cells' walk away
ENEMY_PATROL_CELLS        :: [2]int{3, 6} // how many cells' walk the far end of a patrol is
ENEMY_PLACEMENT_ATTEMPTS  :: 200
ENEMY_TARGET_REACHED      :: 8.0   // distance at which a patrol point counts as reached

#assert(ENEMY_CHASE_SPEED < PLAYER_SPEED)

// --- Data ---
Enemy_State :: enum {
	Wander, // patrolling its route
	Chase,
}

Enemy :: struct {
	position:      rl.Vector2,
	state:         Enemy_State,
	wander_target: rl.Vector2, // the point it is walking towards, which it also looks at
	patrol:        [2]rl.Vector2, // the two ends of its route
	patrol_leg:    int, // which end it is heading for
	unseen_time:   f32, // seconds since a chasing enemy last saw the player
}

enemies_for_room :: proc(room: int) -> int {
	if is_boss_room_number(room) do return 0
	return ENEMIES_IN_FIRST_ROOM + (room_difficulty(room) - 1) / ROOMS_PER_EXTRA_ENEMY
}

// Posts this room's enemies at cells far enough from the spawn that the
// player is never caught the moment a room starts. Each one patrols between
// its post and another cell a few steps away.
place_enemies :: proc(game: ^Game, spawn: rl.Vector2) {
	maze := &game.maze
	target := enemies_for_room(game.room)
	from_spawn := maze_distances(maze, cell_of(maze, spawn))
	patrol_cells := ENEMY_PATROL_CELLS
	game.enemy_count = 0

	for _ in 0 ..< ENEMY_PLACEMENT_ATTEMPTS {
		if game.enemy_count >= min(target, MAX_ENEMIES) do break

		post := random_cell(maze)
		position := cell_center(post)
		if rl.Vector2Distance(position, spawn) < ENEMY_SPAWN_CLEARANCE do continue
		if from_spawn[post.y][post.x] < ENEMY_MIN_CELLS_AWAY do continue

		// The far end: a random cell the right number of steps away.
		from_post := maze_distances(maze, post)
		far := post
		seen := 0
		for r in 0 ..< maze.rows {
			for c in 0 ..< maze.cols {
				d := from_post[r][c]
				if d < patrol_cells[0] || d > patrol_cells[1] do continue
				seen += 1
				if rand.int_max(seen) == 0 do far = {c, r} // each cell ends up equally likely
			}
		}

		game.enemies[game.enemy_count] = Enemy {
			position      = position,
			state         = .Wander,
			wander_target = position,
			patrol        = {position, cell_center(far)},
			patrol_leg    = 1,
		}
		game.enemy_count += 1
	}
}

// Runs each enemy's two-state behavior. A patrolling enemy walks its route
// and starts chasing when it sees the player. A chasing enemy follows the
// shortest way to the player and gives up after ENEMY_LOSE_TIME without
// seeing them.
update_enemies :: proc(game: ^Game, dt: f32) {
	maze := &game.maze
	player_lit := is_lit(game, game.player.position)

	for &enemy in game.enemies[:game.enemy_count] {
		in_range := rl.Vector2Distance(enemy.position, game.player.position) <= game.stats.enemy_sight_range
		sees_player := player_lit && in_range && has_line_of_sight(maze, enemy.position, game.player.position)

		switch enemy.state {
		case .Wander:
			if sees_player {
				enemy.state = .Chase
				enemy.unseen_time = 0
				game.events += {.Enemy_Spotted}
				break
			}
			goal := enemy.patrol[enemy.patrol_leg]
			if rl.Vector2Distance(enemy.position, goal) <= ENEMY_TARGET_REACHED {
				enemy.patrol_leg = 1 - enemy.patrol_leg
				goal = enemy.patrol[enemy.patrol_leg]
			}
			enemy.wander_target = next_waypoint(maze, enemy.position, goal, ENEMY_HALF_SIZE)
			move_through_maze(maze, &enemy.position, enemy.wander_target, tuning.enemy_wander_speed * dt, ENEMY_HALF_SIZE)

		case .Chase:
			if sees_player {
				enemy.unseen_time = 0
			} else {
				enemy.unseen_time += dt
			}
			if enemy.unseen_time >= tuning.enemy_lose_time {
				enemy.state = .Wander
				break
			}
			waypoint := next_waypoint(maze, enemy.position, game.player.position, ENEMY_HALF_SIZE)
			move_through_maze(maze, &enemy.position, waypoint, tuning.enemy_chase_speed * dt, ENEMY_HALF_SIZE)
		}
	}
}

// Reports whether a point is inside any enemy's lantern light, which walls
// block like any other light.
is_in_enemy_light :: proc(point: rl.Vector2, enemies: []Enemy, maze: ^Maze = nil) -> bool {
	for enemy in enemies {
		if is_lit_by(point, enemy.position, tuning.enemy_light_radius, maze) do return true
	}
	return false
}
