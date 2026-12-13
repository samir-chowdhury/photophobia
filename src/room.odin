package main

import "core:math/rand"
import rl "vendor:raylib"

// --- Tunable values ---

// A run is three acts. Each act is three maze rooms and then a boss, so the
// bosses are rooms 4, 8 and 12. Every maze room is a step harder than the one
// before it, and each act starts a step harder than the last act started:
// rooms 1-3 are difficulty 1-3, rooms 5-7 are 2-4 and rooms 9-11 are 3-5.
// Difficulty sets a room's size and how many lights, enemies, shades and
// moths it has.
ROOMS_PER_ACT          :: 4 // three maze rooms, then a boss
ACTS_PER_RUN           :: 3
ROOMS_PER_RUN          :: ROOMS_PER_ACT * ACTS_PER_RUN
MAX_DIFFICULTY         :: ACTS_PER_RUN + ROOMS_PER_ACT - 2 // the last maze room
SHARDS_PER_ROOM        :: 3
LIGHTS_IN_FIRST_ROOM   :: 3 // must be at least SHARDS_PER_ROOM, one shard per light
LIGHTS_ADDED_PER_ROOM  :: 1 // per step of difficulty
MAX_LIGHT_ZONES        :: LIGHTS_IN_FIRST_ROOM + (MAX_DIFFICULTY - 1) * LIGHTS_ADDED_PER_ROOM

// Room generation. Each light sits in the middle of a 2x2 chamber.
LIGHT_RADIUS_MIN         :: 75.0
LIGHT_RADIUS_MAX         :: 110.0
LIGHT_MIN_SPACING        :: 0.8   // centers stay this fraction of (r1 + r2) apart
LIGHT_PLACEMENT_ATTEMPTS :: 300
SAFE_RADIUS              :: 110.0 // no light reaches within this distance of the spawn or exit

SHARD_RADIUS      :: 10.0
SHARD_SCATTER     :: 35.0 // shards sit up to this far from their chamber's center on each axis
SHARD_PLACEMENT_ATTEMPTS :: 30

EXIT_SIZE   :: rl.Vector2{36, 72}
EXIT_MARGIN :: 6.0 // gap between the exit and the maze's right wall

#assert(LIGHTS_IN_FIRST_ROOM >= SHARDS_PER_ROOM)
// A shard scattered to a corner of its square still lands inside the smallest light.
#assert(SHARD_SCATTER * 1.415 + SHARD_RADIUS < LIGHT_RADIUS_MIN)

// --- Data ---
Light_Zone :: struct {
	center: rl.Vector2,
	radius: f32,
}

Shard :: struct {
	position:  rl.Vector2,
	collected: bool,
}

// Which act a room is in, 1 to ACTS_PER_RUN.
act_of_room :: proc(room: int) -> int {
	return (room - 1) / ROOMS_PER_ACT + 1
}

// The last room of every act is a boss.
is_boss_room_number :: proc(room: int) -> bool {
	return room > 0 && room % ROOMS_PER_ACT == 0 // room 0 is the tutorial
}

is_boss_room :: proc(game: ^Game) -> bool {
	return is_boss_room_number(game.room)
}

// How hard maze room `room` is, 1 to MAX_DIFFICULTY: its place in its act,
// plus one for every act before it.
room_difficulty :: proc(room: int) -> int {
	return act_of_room(room) + (room - 1) % ROOMS_PER_ACT
}

// What a room is built from, and the run as it stood when the room began.
// Every room is built from its own random seed, so keeping the seed is
// enough to build the very same room again when the player retries it.
Room_Checkpoint :: struct {
	seed:           u64,
	room:           int,
	health:         f32,
	stats:          Run_Stats,
	upgrade_stacks: [Upgrade]int,
}

// Builds a new random room for game.room (see build_room).
generate_room :: proc(game: ^Game) {
	build_room(game, rand.uint64())
}

// Rebuilds the room the player died in, exactly as it was, and puts the run
// back as it stood when the room began: the same health, stats and
// upgrades. A retried boss fight skips the boss's introduction.
retry_room :: proc(game: ^Game) {
	checkpoint := game.checkpoint
	game.state = .Playing
	game.room = checkpoint.room
	game.health = checkpoint.health
	game.stats = checkpoint.stats
	game.upgrade_stacks = checkpoint.upgrade_stacks
	build_room(game, checkpoint.seed)
	if is_boss_room(game) do game.boss.intro_left = 0
}

// Builds the maze room for game.room from `seed`: spawn on the left edge,
// exit on the right edge as far along the maze as possible, lights in
// chambers in between, one shard inside each of SHARDS_PER_ROOM lights, and
// lantern bearers and shades placed away from the spawn. Each room is bigger
// than the last within an act (see room_difficulty). Health is left alone so damage carries over between
// rooms. The same seed always gives the same room, because every random
// choice here comes from a generator started from it, which leaves the
// game's other random numbers alone.
build_room :: proc(game: ^Game, seed: u64) {
	game.checkpoint = Room_Checkpoint{seed, game.room, game.health, game.stats, game.upgrade_stacks}
	random_state := rand.create_u64(seed)
	context.random_generator = rand.default_random_generator(&random_state)

	game.finisher = {}
	note_room_reached(game)
	if is_boss_room(game) {
		generate_boss_room(game)
		return
	}
	maze := &game.maze
	cols, rows := maze_size_for_room(game.room)
	carve_maze(maze, cols, rows)

	// The top row is skipped because the HUD covers its left end.
	spawn_cell := Cell{0, 1 + rand.int_max(rows - 1)}
	spawn := cell_center(spawn_cell)
	game.player = new_player(spawn, game.stats.dash_charges_max)

	// The exit goes in the right-hand cell that takes longest to walk to.
	distances := maze_distances(maze, spawn_cell)
	exit_cell := Cell{cols - 1, 0}
	for r in 0 ..< rows {
		if distances[r][cols - 1] > distances[exit_cell.y][cols - 1] do exit_cell.y = r
	}
	exit_center := cell_center(exit_cell)
	game.exit = rl.Rectangle {
		x      = f32(cols) * MAZE_CELL - WALL_THICKNESS / 2 - EXIT_MARGIN - EXIT_SIZE.x,
		y      = exit_center.y - EXIT_SIZE.y / 2,
		width  = EXIT_SIZE.x,
		height = EXIT_SIZE.y,
	}

	target_lights := LIGHTS_IN_FIRST_ROOM + (room_difficulty(game.room) - 1) * LIGHTS_ADDED_PER_ROOM
	place_light_zones(game, target_lights, spawn, exit_center)
	add_loops(maze, MAZE_LOOP_CHANCE)
	build_walls(maze)

	place_shards(game)
	place_enemies(game, spawn)
	place_shades(game, spawn, shades_for_room(game.room))
	place_moths(game, moths_for_room(game.room))
}

// Places up to `target` lights, each in the middle of a new 2x2 chamber, by
// trying random chambers and rejecting ones whose light would cover the spawn
// or exit, or sit too close to another light. If a room is too crowded to fit
// them all, it simply ends up with fewer lights.
place_light_zones :: proc(game: ^Game, target: int, spawn, exit_center: rl.Vector2) {
	maze := &game.maze
	game.light_zone_count = 0
	for _ in 0 ..< LIGHT_PLACEMENT_ATTEMPTS {
		if game.light_zone_count >= target do break

		// The chamber's top-left cell, keeping the chamber off the first and last columns.
		corner := Cell{1 + rand.int_max(maze.cols - 3), rand.int_max(maze.rows - 1)}
		candidate := Light_Zone {
			center = {f32(corner.x + 1) * MAZE_CELL, f32(corner.y + 1) * MAZE_CELL},
			radius = rand.float32_range(LIGHT_RADIUS_MIN, LIGHT_RADIUS_MAX),
		}
		if rl.CheckCollisionPointRec(candidate.center, HIDDEN_BY_HUD) do continue
		if is_light_placement_valid(candidate, game.light_zones[:game.light_zone_count], spawn, exit_center) {
			open_chamber(maze, corner)
			game.light_zones[game.light_zone_count] = candidate
			game.light_zone_count += 1
		}
	}
}

is_light_placement_valid :: proc(candidate: Light_Zone, placed: []Light_Zone, spawn, exit_center: rl.Vector2) -> bool {
	if rl.Vector2Distance(candidate.center, spawn) < candidate.radius + SAFE_RADIUS do return false
	if rl.Vector2Distance(candidate.center, exit_center) < candidate.radius + SAFE_RADIUS do return false
	for other in placed {
		min_distance := (candidate.radius + other.radius) * LIGHT_MIN_SPACING
		if rl.Vector2Distance(candidate.center, other.center) < min_distance do return false
	}
	return true
}

// Hides each shard inside a different, randomly chosen light, so collecting
// them forces the player into the light. Lights are reused only if generation
// produced fewer lights than shards.
place_shards :: proc(game: ^Game) {
	game.shards_collected = 0
	lights := game.light_zones[:game.light_zone_count]
	rand.shuffle(lights)

	for &shard, i in game.shards {
		position := cell_center({0, 0})
		if len(lights) > 0 do position = random_shard_position(lights[i % len(lights)])
		shard = Shard{position = position}
	}
}

// Picks a random spot near the middle of a light's chamber, which is open
// floor, avoiding the corner of the maze the HUD can cover.
random_shard_position :: proc(light: Light_Zone) -> rl.Vector2 {
	position := light.center
	for _ in 0 ..< SHARD_PLACEMENT_ATTEMPTS {
		position = light.center + {rand.float32_range(-SHARD_SCATTER, SHARD_SCATTER), rand.float32_range(-SHARD_SCATTER, SHARD_SCATTER)}
		if !rl.CheckCollisionCircleRec(position, SHARD_RADIUS, HIDDEN_BY_HUD) do return position
	}
	return light.center
}
