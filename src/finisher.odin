package main

import "core:math"
import rl "vendor:raylib"

// Striking down the last shade in a room plays a short slow-motion moment:
// time slows almost to a stop, the camera zooms in on the final blow and
// black bars slide in from the top and bottom. Then everything eases back to
// normal. The game keeps running underneath, only slower, so the player stays
// in control the whole time; the music is left alone.
//
// The zoom starts as the finishing swing begins, not after it lands: the
// blade sweeps in slow motion and hangs just short of the shade until the
// camera has closed in, and only then does the strike land.

// --- Tunable values ---
FINISHER_TIME       :: 1.6  // real seconds the whole moment lasts
FINISHER_IN_TIME    :: 0.25 // real seconds to zoom in and slow down
FINISHER_OUT_TIME   :: 0.5  // real seconds to ease back at the end
FINISHER_SLOWEST    :: 0.15 // game speed at the slowest point
FINISHER_ZOOM       :: 1.9  // camera zoom at the closest point
FINISHER_BAR_HEIGHT :: 56.0 // pixels each black bar covers at full strength
FINISHER_IMPACT_HOLD :: 0.04 // how far short of the shade the blade waits, as a fraction of the sweep

#assert(FINISHER_IN_TIME + FINISHER_OUT_TIME <= FINISHER_TIME)

// --- Data ---
Finisher :: struct {
	time_left: f32,        // real seconds left, above 0 while it plays
	focus:     rl.Vector2, // where the camera zooms in, between the player and the shade

	// A finishing swing that has not landed yet.
	strike_pending: bool,
	targets:        [MAX_SHADES]bool, // the shades it will strike
	impact_sweep:   f32,              // how far through the sweep (0..1) the blade meets the first of them
}

// Starts the moment, centered between the player and the shade they struck.
start_finisher :: proc(game: ^Game, shade_position: rl.Vector2) {
	game.finisher = Finisher {
		time_left = tuning.finisher_time,
		focus     = (game.player.position + shade_position) / 2,
	}
}

// Starts the finisher early if the swing that just began will bring down every
// shade left in the room: each living shade must be in reach with one strike
// left. The strike itself waits for update_finishing_strike. Returns false,
// changing nothing, for any other swing.
try_start_finishing_strike :: proc(game: ^Game) -> bool {
	targets: [MAX_SHADES]bool
	middle: rl.Vector2
	count := 0
	first_sweep: f32 = 1
	aim := direction_angle(game.player.attack_direction)
	for shade, i in game.shades[:game.shade_count] {
		if !is_shade_alive(shade) do continue
		if !can_strike(game, shade) || shade.health > ATTACK_DAMAGE do return false
		targets[i] = true
		middle += shade.position
		count += 1
		// Where the blade meets it: 0 at the start of the arc, 1 at the end.
		offset := angle_difference(direction_angle(shade.position - game.player.position), aim)
		first_sweep = min(first_sweep, (offset + ATTACK_HALF_ARC) / (2 * ATTACK_HALF_ARC))
	}
	if count == 0 do return false

	start_finisher(game, middle / f32(count))
	game.finisher.strike_pending = true
	game.finisher.targets = targets
	game.finisher.impact_sweep = clamp(first_sweep, 0.15, 0.95)
	return true
}

// Holds a pending finishing swing just short of the shade until the zoom has
// fully closed in, then lands it on the shades it was aimed at.
update_finishing_strike :: proc(game: ^Game) {
	finisher := &game.finisher
	if !finisher.strike_pending do return

	zoomed_in := tuning.finisher_time - finisher.time_left >= FINISHER_IN_TIME
	sweep, _ := blade_swing_progress(game.player)
	if !zoomed_in {
		// Keep the blade from passing the hold point while the camera closes in.
		hold := blade_time_left_at_sweep(finisher.impact_sweep - FINISHER_IMPACT_HOLD)
		game.player.attack_time_left = max(game.player.attack_time_left, hold)
		return
	}
	if sweep < finisher.impact_sweep && is_attacking(game.player) do return

	finisher.strike_pending = false
	for &shade, i in game.shades[:game.shade_count] {
		if finisher.targets[i] && is_shade_alive(shade) do hit_shade(game, &shade)
	}
}

// Counts the moment down in real time, so slowing the game does not also
// stretch the moment itself.
update_finisher :: proc(finisher: ^Finisher, real_dt: f32) {
	finisher.time_left = max(0, finisher.time_left - real_dt)
}

// How strong the moment is right now: 0 when not playing, rising quickly to 1,
// holding, then falling back to 0, with smooth ease at both ends.
finisher_strength :: proc(finisher: Finisher) -> f32 {
	if finisher.time_left <= 0 do return 0
	elapsed := tuning.finisher_time - finisher.time_left
	strength: f32 = 1
	if elapsed < FINISHER_IN_TIME {
		strength = elapsed / FINISHER_IN_TIME
	} else if finisher.time_left < FINISHER_OUT_TIME {
		strength = finisher.time_left / FINISHER_OUT_TIME
	}
	return smoothstep(strength)
}

// How fast game time runs: 1 normally, FINISHER_SLOWEST at the slowest point.
game_time_scale :: proc(game: ^Game) -> f32 {
	if game.state != .Playing do return 1
	return math.lerp(f32(1), f32(tuning.finisher_slowest), finisher_strength(game.finisher))
}

// Draws the black bars over the top and bottom of the screen, for the
// finisher or for the boss's intro and defeat.
draw_cinematic_bars :: proc(game: ^Game) {
	strength := finisher_strength(game.finisher)
	if is_boss_room(game) do strength = max(strength, boss_bar_strength(game.boss))
	height := FINISHER_BAR_HEIGHT * strength
	if height < 0.5 do return
	rl.DrawRectangleRec({0, 0, WINDOW_WIDTH, height}, rl.BLACK)
	rl.DrawRectangleRec({0, WINDOW_HEIGHT - height, WINDOW_WIDTH, height}, rl.BLACK)
}

// Eases 0..1 in and out, so starts and stops do not feel abrupt.
smoothstep :: proc(x: f32) -> f32 {
	t := clamp(x, 0, 1)
	return t * t * (3 - 2 * t)
}
