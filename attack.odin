package main

import "core:math"
import rl "vendor:raylib"

// A short swing in front of the player. J swings the way the player is facing,
// and a left click swings towards the mouse. It hurts shades only: lantern
// bearers still have to be avoided.

// --- Tunable values ---
ATTACK_RANGE    :: 70.0 // reach from the player's center, in pixels
ATTACK_HALF_ARC :: 60.0 // degrees either side of the aim that the swing covers
ATTACK_DURATION :: 0.22 // seconds the swing animation lasts
ATTACK_COOLDOWN :: 0.35 // seconds from one swing to the next, animation included
ATTACK_DAMAGE   :: 1

#assert(ATTACK_DURATION <= ATTACK_COOLDOWN * 0.8) // still true with Swift Strike

// Counts down the swing timers, and swings when the attack key or the left
// mouse button is pressed.
update_attack :: proc(game: ^Game, dt: f32) {
	player := &game.player
	cool_down_attack(player, dt)
	update_finishing_strike(game)

	aim: rl.Vector2
	if .Strike in game.input.pressed {
		// Towards the controller's right stick if it is pushed, else the way the player faces.
		aim = game.input.aim != {} ? game.input.aim : player.facing
	} else if rl.IsMouseButtonPressed(.LEFT) {
		aim = rl.GetScreenToWorld2D(rl.GetMousePosition(), room_camera(game)) - player.position
	} else {
		return
	}
	if try_start_attack(player, aim, game.stats.attack_cooldown) {
		game.events += {.Attack}
		strike_moths(game)
		strike_boss(game)
		// A swing that will finish the room's last shade lands later, once the
		// finisher has zoomed in (see finisher.odin). Any other swing lands now.
		if !try_start_finishing_strike(game) do strike_shades(game)
	}
}

cool_down_attack :: proc(player: ^Player, dt: f32) {
	player.attack_time_left = max(0, player.attack_time_left - dt)
	player.attack_cooldown = max(0, player.attack_cooldown - dt)
}

// Starts a swing towards `aim` if the last one has cooled down. A zero aim
// (clicking exactly on the player) uses the facing direction.
try_start_attack :: proc(player: ^Player, aim: rl.Vector2, cooldown: f32 = ATTACK_COOLDOWN) -> bool {
	if player.attack_cooldown > 0 do return false
	direction := rl.Vector2Normalize(aim)
	if direction == {} do direction = player.facing
	player.attack_direction = direction
	player.attack_time_left = ATTACK_DURATION
	player.attack_cooldown = cooldown
	return true
}

// Hits every living shade inside the swing. A shade that is struck down
// restores composure, which is the player's lifesteal.
strike_shades :: proc(game: ^Game) {
	for &shade in game.shades[:game.shade_count] {
		if can_strike(game, shade) do hit_shade(game, &shade)
	}
}

// Reports whether the current swing reaches a living shade, with no wall in the way.
can_strike :: proc(game: ^Game, shade: Shade) -> bool {
	if !is_shade_alive(shade) || !is_in_swing(game.player, shade.position, SHADE_RADIUS, game.stats.attack_range) do return false
	return has_line_of_sight(&game.maze, game.player.position, shade.position) // no striking through walls
}

// Deals one strike to a shade. Bringing down the room's last shade also
// starts the finisher, unless a finishing strike already started it.
hit_shade :: proc(game: ^Game, shade: ^Shade) {
	shade.health -= ATTACK_DAMAGE
	shade.flash_time = SHADE_FLASH_TIME
	push_shade(shade, shade.position - game.player.position)

	if is_shade_alive(shade^) {
		game.events += {.Shade_Hit}
		return
	}
	game.composure = min(game.stats.composure_max, game.composure + game.stats.lifesteal)
	game.events += {.Shade_Killed}
	if !any_shade_alive(game) {
		game.events += {.Last_Shade_Killed}
		if game.finisher.time_left <= 0 do start_finisher(game, shade.position)
	}
}

// Reports whether a circle at `point` is inside the swing's reach and arc.
// Anything overlapping the player counts as hit whatever the aim, so a shade
// pressed right up against the player can always be struck.
is_in_swing :: proc(player: Player, point: rl.Vector2, radius: f32, reach: f32 = ATTACK_RANGE) -> bool {
	offset := point - player.position
	distance := rl.Vector2Length(offset)
	if distance > reach + radius do return false
	if distance <= PLAYER_SIZE / 2 + radius do return true

	aim_angle := direction_angle(player.attack_direction)
	return abs(angle_difference(direction_angle(offset), aim_angle)) <= ATTACK_HALF_ARC
}

// A direction as an angle in raylib's convention: degrees, 0 pointing right
// and growing clockwise on screen.
direction_angle :: proc(direction: rl.Vector2) -> f32 {
	return math.atan2(direction.y, direction.x) * math.DEG_PER_RAD
}

is_attacking :: proc(player: Player) -> bool {
	return player.attack_time_left > 0
}
