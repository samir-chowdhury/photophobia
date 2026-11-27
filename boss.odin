package main

import "core:math"
import rl "vendor:raylib"

// The last room of a run is the boss: the Beacon, a great lamp in the middle
// of the arena that sweeps beams of light around the room. The player cannot
// fight it directly. Instead they snuff out its wicks by standing on each one
// for a moment. Every wick snuffed makes the beams turn faster, and after
// BOSS_SECOND_BEAM_AFTER wicks a second beam appears opposite the first.
// Snuffing the last wick wins the run.

// --- Tunable values ---
BOSS_ROOM   :: ROOMS_PER_RUN
BOSS_NAME   :: "THE BEACON"
BOSS_CENTER :: rl.Vector2{WINDOW_WIDTH / 2, WINDOW_HEIGHT / 2}
BOSS_SPAWN  :: rl.Vector2{SPAWN_X, WINDOW_HEIGHT / 2}

BOSS_BODY_RADIUS       :: 40.0
BOSS_CORE_LIGHT_RADIUS :: 120.0 // light around the Beacon itself

// Beam angles are in degrees, measured the way raylib draws them: 0 points
// right and angles grow clockwise on screen (because screen y points down).
BOSS_BEAM_LENGTH        :: 760.0 // reaches every corner from the center
BOSS_BEAM_HALF_WIDTH    :: 14.0  // degrees either side of the beam's center line
BOSS_BEAM_START_ANGLE   :: 0.0   // pointing right, away from the spawn on the left
BOSS_SECOND_BEAM_AFTER  :: 2     // wicks snuffed before the second beam appears

BOSS_WICK_COUNT        :: 4
BOSS_WICK_POSITIONS    :: [BOSS_WICK_COUNT]rl.Vector2{{220, 200}, {1060, 200}, {220, 520}, {1060, 520}}
// Degrees per second, indexed by how many wicks have been snuffed so far.
BOSS_BEAM_SPEEDS       :: [BOSS_WICK_COUNT]f32{40, 55, 60, 75}
WICK_RADIUS            :: 14.0
WICK_LIGHT_RADIUS      :: 90.0 // each lit wick sits in its own pool of light
WICK_SNUFF_TIME        :: 1.0  // seconds of standing on a wick to put it out

// --- Data ---
Wick :: struct {
	position:       rl.Vector2,
	snuff_progress: f32, // seconds stood on it; resets when the player steps off
	snuffed:        bool,
}

Boss :: struct {
	beam_angle:    f32, // degrees, see BOSS_BEAM_START_ANGLE
	wicks:         [BOSS_WICK_COUNT]Wick,
	wicks_snuffed: int,
}

is_boss_room :: proc(game: ^Game) -> bool {
	return game.room == BOSS_ROOM
}

// Sets up the arena. It has no regular lights, shards, enemies or exit; the
// Beacon's own lights are checked separately by is_in_boss_light.
generate_boss_room :: proc(game: ^Game) {
	game.player = new_player(BOSS_SPAWN, game.stats.dash_charges_max)
	game.light_zone_count = 0
	game.enemy_count = 0
	game.shards_collected = 0
	for &shard in game.shards do shard = Shard{collected = true} // nothing to collect or draw

	game.boss = Boss{beam_angle = BOSS_BEAM_START_ANGLE}
	positions := BOSS_WICK_POSITIONS
	for position, i in positions {
		game.boss.wicks[i] = Wick{position = position}
	}
	place_shades(game, BOSS_SPAWN, shades_for_room(game.room))
}

boss_beam_count :: proc(boss: Boss) -> int {
	return boss.wicks_snuffed >= BOSS_SECOND_BEAM_AFTER ? 2 : 1
}

// The angle of beam `i`. A second beam points the opposite way from the first.
boss_beam_angle :: proc(boss: Boss, i: int) -> f32 {
	return boss.beam_angle + f32(i) * 180
}

// Turns the beams. The speed depends on how many wicks are already out.
rotate_boss_beams :: proc(boss: ^Boss, dt: f32) {
	speeds := BOSS_BEAM_SPEEDS
	speed := speeds[min(boss.wicks_snuffed, BOSS_WICK_COUNT - 1)]
	// Kept in 0..360 so the angle never grows large enough to lose precision.
	boss.beam_angle = math.mod(boss.beam_angle + speed * dt, 360)
}

// Reports whether a point is in any of the Beacon's lights: its core, the pool
// around each wick still burning, or a beam.
is_in_boss_light :: proc(boss: Boss, point: rl.Vector2) -> bool {
	if rl.CheckCollisionPointCircle(point, BOSS_CENTER, BOSS_CORE_LIGHT_RADIUS) do return true
	for wick in boss.wicks {
		if !wick.snuffed && rl.CheckCollisionPointCircle(point, wick.position, WICK_LIGHT_RADIUS) do return true
	}
	for i in 0 ..< boss_beam_count(boss) {
		if is_in_beam(point, boss_beam_angle(boss, i)) do return true
	}
	return false
}

// A beam is a slice of a circle around the Beacon. A point is inside it when it
// is close enough and its direction from the center is within the beam's
// half width of the beam's angle.
is_in_beam :: proc(point: rl.Vector2, beam_angle: f32) -> bool {
	offset := point - BOSS_CENTER
	if rl.Vector2Length(offset) > BOSS_BEAM_LENGTH do return false

	point_angle := math.to_degrees(math.atan2(offset.y, offset.x))
	return abs(angle_difference(point_angle, beam_angle)) <= BOSS_BEAM_HALF_WIDTH
}

// The signed difference between two angles in degrees, in -180..180. Without
// this, a beam at 355 degrees would not seem to cover a point at 5 degrees.
angle_difference :: proc(a, b: f32) -> f32 {
	difference := math.mod(a - b, 360)
	if difference > 180 do difference -= 360
	if difference < -180 do difference += 360
	return difference
}

// Fills a wick's snuff timer while the player stands on it and resets it when
// they step off. The last wick snuffed wins the run.
update_wicks :: proc(game: ^Game, dt: f32) {
	player_rect := player_rectangle(game.player)
	for &wick in game.boss.wicks {
		if wick.snuffed do continue

		if !rl.CheckCollisionCircleRec(wick.position, WICK_RADIUS, player_rect) {
			wick.snuff_progress = 0
			continue
		}
		wick.snuff_progress += dt
		if wick.snuff_progress >= WICK_SNUFF_TIME {
			wick.snuffed = true
			game.boss.wicks_snuffed += 1
			game.events += {.Wick_Snuffed}
		}
	}
	if game.boss.wicks_snuffed >= BOSS_WICK_COUNT {
		game.state = .Run_Won
		game.events += {.Run_Won}
	}
}
