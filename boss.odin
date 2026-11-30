package main

import "core:math"
import rl "vendor:raylib"

// The last room of a run is the boss: the Beacon, a great lamp in the middle
// of the arena that sweeps beams of light around the room. The player cannot
// fight it directly. Instead they snuff out its wicks by staying in each
// wick's pool of light for a moment. Every wick snuffed makes the beams turn faster, and after
// BOSS_SECOND_BEAM_AFTER wicks a second beam appears opposite the first.
// Snuffing the last wick exposes the Beacon: its core light shrinks, and
// the player can then strike it. Its beams keep sweeping, so getting close
// still means timing the approach between them. Striking it down plays its
// defeat and wins the run.
//
// The arena is bigger than the window, so the camera follows the player, and
// pillars stand around it. A pillar blocks the beams, leaving a shadow behind
// it to hide in as a beam sweeps past.

// --- Tunable values ---
BOSS_ROOM   :: ROOMS_PER_RUN
BOSS_NAME   :: "THE BEACON"
BOSS_ARENA_COLS :: 15 // in maze cells
BOSS_ARENA_ROWS :: 9
BOSS_CENTER :: rl.Vector2{BOSS_ARENA_COLS * MAZE_CELL / 2, BOSS_ARENA_ROWS * MAZE_CELL / 2}
BOSS_SPAWN  :: rl.Vector2{MAZE_CELL / 2, BOSS_ARENA_ROWS * MAZE_CELL / 2}

// Pillars sit on the corners between cells or along the lines between them,
// so they never cover a cell's center. The slabs left and right of the
// Beacon shade the spawn and its mirror image.
@(rodata)
BOSS_PILLARS := [MAX_PILLARS]rl.Rectangle {
	{532, 308, 56, 56}, {1092, 308, 56, 56}, {532, 644, 56, 56}, {1092, 644, 56, 56}, // around the Beacon
	{320, 400, 32, 208}, {1328, 400, 32, 208}, // left and right slabs
	{736, 208, 208, 32}, {736, 768, 208, 32}, // top and bottom slabs
}

BOSS_BODY_RADIUS       :: 40.0
BOSS_CORE_LIGHT_RADIUS :: 120.0 // light around the Beacon itself
BOSS_EXPOSED_LIGHT_RADIUS :: 75.0 // the core light once every wick is out, small enough to strike from outside it
BOSS_HEALTH            :: 5    // strikes to bring down the exposed Beacon
BOSS_HIT_FLASH_TIME    :: 0.18 // seconds the Beacon flashes and shudders after a strike
BOSS_HIT_SHAKE         :: 5.0  // pixels it shudders when struck

// The exposed Beacon can be struck from just outside its core light.
#assert(ATTACK_RANGE + BOSS_BODY_RADIUS > BOSS_EXPOSED_LIGHT_RADIUS + PLAYER_SIZE / 2)

// Beam angles are in degrees, measured the way raylib draws them: 0 points
// right and angles grow clockwise on screen (because screen y points down).
BOSS_BEAM_LENGTH        :: 1000.0 // reaches every corner of the arena from the center
BOSS_BEAM_HALF_WIDTH    :: 14.0  // degrees either side of the beam's center line
BOSS_BEAM_START_ANGLE   :: 0.0   // pointing right, away from the spawn on the left
BOSS_SECOND_BEAM_AFTER  :: 2     // wicks snuffed before the second beam appears

BOSS_WICK_COUNT        :: 4
BOSS_WICK_POSITIONS    :: [BOSS_WICK_COUNT]rl.Vector2{{280, 280}, {1400, 280}, {280, 728}, {1400, 728}} // cell centers
// Degrees per second, indexed by how many wicks have been snuffed so far.
BOSS_BEAM_SPEEDS       :: [BOSS_WICK_COUNT]f32{40, 55, 60, 75}
WICK_RADIUS            :: 14.0
WICK_LIGHT_RADIUS      :: 70.0 // each lit wick sits in its own pool of light
WICK_SNUFF_TIME        :: 1.0  // seconds in a wick's pool of light to put it out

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
	exposed:       bool, // every wick is out, so it can be struck
	health:        int,  // strikes left once exposed
	hit_flash:     f32,  // seconds left of the flash after a strike
	intro_left:    f32,  // seconds of the intro still to play (see boss_cinematics.odin)
	defeated:      bool, // the last wick is out and the defeat is playing
	defeat_time:   f32,  // seconds since the last wick went out
}

is_boss_room :: proc(game: ^Game) -> bool {
	return game.room == BOSS_ROOM
}

// Sets up the arena: an open floor with pillars. It has no regular lights,
// shards, enemies or exit; the Beacon's own lights are checked separately by
// is_in_boss_light.
generate_boss_room :: proc(game: ^Game) {
	open_maze(&game.maze, BOSS_ARENA_COLS, BOSS_ARENA_ROWS)
	build_walls(&game.maze, BOSS_PILLARS[:])
	game.player = new_player(BOSS_SPAWN, game.stats.dash_charges_max)
	game.light_zone_count = 0
	game.enemy_count = 0
	game.shards_collected = 0
	for &shard in game.shards do shard = Shard{collected = true} // nothing to collect or draw

	game.boss = Boss{beam_angle = BOSS_BEAM_START_ANGLE, health = BOSS_HEALTH, intro_left = BOSS_INTRO_TIME}
	positions := BOSS_WICK_POSITIONS
	for position, i in positions {
		game.boss.wicks[i] = Wick{position = position}
	}
	place_shades(game, BOSS_SPAWN, shades_for_room(game.room))
	game.moth_count = 0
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
// around each wick still burning, or a beam that no pillar is blocking.
is_in_boss_light :: proc(boss: Boss, point: rl.Vector2) -> bool {
	if rl.CheckCollisionPointCircle(point, BOSS_CENTER, boss_core_light_radius(boss)) do return true
	for wick in boss.wicks {
		if !wick.snuffed && is_in_wick_pool(wick, point) do return true
	}
	for i in 0 ..< boss_beam_count(boss) {
		if is_in_beam(point, boss_beam_angle(boss, i)) && !is_behind_pillar(point) do return true
	}
	return false
}

// Reports whether a point is inside a wick's pool of light.
is_in_wick_pool :: proc(wick: Wick, point: rl.Vector2) -> bool {
	return rl.CheckCollisionPointCircle(point, wick.position, WICK_LIGHT_RADIUS)
}

// Reports whether a pillar stands between the Beacon and a point.
is_behind_pillar :: proc(point: rl.Vector2) -> bool {
	for pillar in BOSS_PILLARS {
		if segment_hits_rect(BOSS_CENTER, point, pillar) do return true
	}
	return false
}

// The two corners of a pillar at the edges of its shadow: the ones furthest
// round either way, as seen from the Beacon.
pillar_shadow_corners :: proc(pillar: rl.Rectangle) -> (left, right: rl.Vector2) {
	middle := direction_angle(rl.Vector2{pillar.x + pillar.width / 2, pillar.y + pillar.height / 2} - BOSS_CENTER)
	corners := [4]rl.Vector2 {
		{pillar.x, pillar.y},
		{pillar.x + pillar.width, pillar.y},
		{pillar.x, pillar.y + pillar.height},
		{pillar.x + pillar.width, pillar.y + pillar.height},
	}
	low, high: f32 = 360, -360
	for corner in corners {
		// Measured from the pillar's own direction, so no angle wraps round.
		turn := angle_difference(direction_angle(corner - BOSS_CENTER), middle)
		if turn < low {
			low = turn
			left = corner
		}
		if turn > high {
			high = turn
			right = corner
		}
	}
	return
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

// Fills a wick's snuff timer while the player is anywhere in its pool of
// light, from the moment they step in, and resets it when they leave. That
// is the same moment the pool starts draining composure. The last wick
// snuffed wins the run.
update_wicks :: proc(game: ^Game, dt: f32) {
	game.boss.hit_flash = max(0, game.boss.hit_flash - dt)
	for &wick in game.boss.wicks {
		if wick.snuffed do continue

		if !is_in_wick_pool(wick, game.player.position) {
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
	if game.boss.wicks_snuffed >= BOSS_WICK_COUNT && !game.boss.exposed {
		game.boss.exposed = true
		game.events += {.Boss_Exposed}
	}
}

// Strikes the Beacon if it is exposed and within the swing. The strike that
// brings it down starts its defeat; the run is won once that scene has
// played (update_boss_cinematics).
strike_boss :: proc(game: ^Game) {
	boss := &game.boss
	if !is_boss_room(game) || !boss.exposed || boss.defeated do return
	if !is_in_swing(game.player, BOSS_CENTER, BOSS_BODY_RADIUS, game.stats.attack_range) do return

	boss.health -= 1
	boss.hit_flash = BOSS_HIT_FLASH_TIME
	if boss.health > 0 {
		game.events += {.Boss_Hit}
		return
	}
	boss.defeated = true
	game.events += {.Boss_Defeated}
}

// The radius of the light around the Beacon itself, smaller once it is exposed.
boss_core_light_radius :: proc(boss: Boss) -> f32 {
	return boss.exposed ? BOSS_EXPOSED_LIGHT_RADIUS : BOSS_CORE_LIGHT_RADIUS
}
