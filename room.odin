package main

import "core:math"
import "core:math/rand"
import rl "vendor:raylib"

// --- Tunable values ---

// A run is a chain of rooms. Each room adds more light than the last.
ROOMS_PER_RUN          :: 5
SHARDS_PER_ROOM        :: 3
LIGHTS_IN_FIRST_ROOM   :: 3 // must be at least SHARDS_PER_ROOM, one shard per light
LIGHTS_ADDED_PER_ROOM  :: 1
MAX_LIGHT_ZONES        :: LIGHTS_IN_FIRST_ROOM + (ROOMS_PER_RUN - 1) * LIGHTS_ADDED_PER_ROOM

// Room generation
LIGHT_RADIUS_MIN         :: 110.0
LIGHT_RADIUS_MAX         :: 170.0
LIGHT_CENTER_MARGIN      :: 60.0  // keeps light centers this far from the window edge
LIGHT_MIN_SPACING        :: 0.6   // centers stay this fraction of (r1 + r2) apart
LIGHT_PLACEMENT_ATTEMPTS :: 100
SAFE_RADIUS              :: 110.0 // no light reaches within this distance of the spawn or exit
SPAWN_X                  :: 70.0
ROOM_EDGE_MARGIN_Y       :: 120.0 // spawn and exit are placed this far from the top and bottom

SHARD_RADIUS        :: 10.0
SHARD_DEPTH_MIN     :: 0.3  // shards sit between these fractions of their light's radius
SHARD_DEPTH_MAX     :: 0.75
SHARD_SCREEN_MARGIN :: 30.0
SHARD_PLACEMENT_ATTEMPTS :: 30 // random tries to find a spot not behind the HUD

EXIT_SIZE   :: rl.Vector2{40, 90}
EXIT_MARGIN :: 24.0 // gap between the exit and the right edge of the window

#assert(LIGHTS_IN_FIRST_ROOM >= SHARDS_PER_ROOM)

// --- Data ---
Light_Zone :: struct {
	center: rl.Vector2,
	radius: f32,
}

Shard :: struct {
	position:  rl.Vector2,
	collected: bool,
}

// Builds a new random room for game.room: spawn on the left, exit on the right,
// lights in between, one shard inside each of SHARDS_PER_ROOM lights, and
// lantern bearers and shades placed away from the spawn.
// Composure is left alone so damage carries over between rooms.
generate_room :: proc(game: ^Game) {
	if is_boss_room(game) {
		generate_boss_room(game)
		return
	}

	spawn := rl.Vector2{SPAWN_X, rand.float32_range(ROOM_EDGE_MARGIN_Y, WINDOW_HEIGHT - ROOM_EDGE_MARGIN_Y)}
	game.player = new_player(spawn, game.stats.dash_charges_max)

	exit_y := rand.float32_range(ROOM_EDGE_MARGIN_Y, WINDOW_HEIGHT - ROOM_EDGE_MARGIN_Y)
	game.exit = rl.Rectangle {
		x      = WINDOW_WIDTH - EXIT_MARGIN - EXIT_SIZE.x,
		y      = exit_y - EXIT_SIZE.y / 2,
		width  = EXIT_SIZE.x,
		height = EXIT_SIZE.y,
	}
	exit_center := rl.Vector2{game.exit.x + game.exit.width / 2, exit_y}

	target_lights := LIGHTS_IN_FIRST_ROOM + (game.room - 1) * LIGHTS_ADDED_PER_ROOM
	place_light_zones(game, target_lights, spawn, exit_center)
	place_shards(game)
	place_enemies(game, spawn)
	place_shades(game, spawn, shades_for_room(game.room))
}

// Places up to `target` lights by trying random spots and rejecting ones that
// would cover the spawn or exit, or sit on top of another light. If a room is
// too crowded to fit them all, it simply ends up with fewer lights.
place_light_zones :: proc(game: ^Game, target: int, spawn, exit_center: rl.Vector2) {
	game.light_zone_count = 0
	for _ in 0 ..< LIGHT_PLACEMENT_ATTEMPTS {
		if game.light_zone_count >= target do break

		candidate := Light_Zone {
			center = {
				rand.float32_range(LIGHT_CENTER_MARGIN, WINDOW_WIDTH - LIGHT_CENTER_MARGIN),
				rand.float32_range(LIGHT_CENTER_MARGIN, WINDOW_HEIGHT - LIGHT_CENTER_MARGIN),
			},
			radius = rand.float32_range(LIGHT_RADIUS_MIN, LIGHT_RADIUS_MAX),
		}
		if is_light_placement_valid(candidate, game.light_zones[:game.light_zone_count], spawn, exit_center) {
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
		position := rl.Vector2{WINDOW_WIDTH / 2, WINDOW_HEIGHT / 2}
		if len(lights) > 0 do position = random_shard_position(lights[i % len(lights)])
		shard = Shard{position = position}
	}
}

// Picks a random spot inside `light` that is on screen and not behind the HUD.
// If every try lands behind the HUD (a light tucked into that corner), the last
// try is pushed down to just below the HUD, which may leave it outside the light.
random_shard_position :: proc(light: Light_Zone) -> rl.Vector2 {
	position: rl.Vector2
	for _ in 0 ..< SHARD_PLACEMENT_ATTEMPTS {
		angle := rand.float32_range(0, 2 * math.PI)
		depth := rand.float32_range(SHARD_DEPTH_MIN, SHARD_DEPTH_MAX) * light.radius
		position = light.center + rl.Vector2{math.cos(angle), math.sin(angle)} * depth

		// A light near the window edge could otherwise put its shard off screen.
		position.x = clamp(position.x, SHARD_SCREEN_MARGIN, WINDOW_WIDTH - SHARD_SCREEN_MARGIN)
		position.y = clamp(position.y, SHARD_SCREEN_MARGIN, WINDOW_HEIGHT - SHARD_SCREEN_MARGIN)

		if !rl.CheckCollisionCircleRec(position, SHARD_RADIUS, HUD_AREA) do return position
	}
	// +1 because a circle exactly touching the rectangle still counts as overlapping.
	position.y = HUD_AREA.y + HUD_AREA.height + SHARD_RADIUS + 1
	return position
}
