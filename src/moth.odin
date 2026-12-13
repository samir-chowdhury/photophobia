package main

import "core:math"
import rl "vendor:raylib"

// Moths are drawn to light. Each one circles one of the room's lights, so
// the lights themselves are guarded. When the player stands in any light
// within a moth's sight, it leaves its light and dives at them through the
// maze; once the player is back in darkness it flutters home. A moth's touch
// costs a little health, and one strike swats it. They are faster than
// shades but still slower than the player.

// --- Tunable values ---
MOTHS_IN_FIRST_ROOM :: 0 // room 1 teaches the basics without them
MOTHS_ADDED_PER_ROOM :: 1 // per step of difficulty, so difficulty 2 to 5 has 1 to 4 (see room_difficulty)
MAX_MOTHS           :: MOTHS_IN_FIRST_ROOM + (MAX_DIFFICULTY - 1) * MOTHS_ADDED_PER_ROOM

MOTH_RADIUS         :: 9.0
MOTH_ORBIT_SPEED    :: 1.6   // radians per second round its light
MOTH_ORBIT_FRACTION :: 0.55  // how far out it circles, as a fraction of the light's radius
MOTH_DIVE_SPEED     :: 210.0 // pixels per second while diving at the player
MOTH_RETURN_SPEED   :: 140.0 // pixels per second flying home
MOTH_SENSE_RANGE    :: 320.0 // how far away a lit player draws it out
MOTH_DAMAGE         :: 10.0  // health lost when a moth touches the player

MOTH_KNOCKBACK_SPEED :: 380.0
MOTH_KNOCKBACK_DRAG  :: 9.0
MOTH_STUN_TIME       :: 0.5

#assert(MOTH_DIVE_SPEED < PLAYER_SPEED)

// --- Data ---
Moth :: struct {
	position:   rl.Vector2,
	alive:      bool,
	home:       int, // index of the light it circles
	angle:      f32, // radians, where it is on its circle
	diving:     bool,
	knockback:  rl.Vector2, // velocity in pixels per second, fading out
	stun_time:  f32,
}

moths_for_room :: proc(room: int) -> int {
	if is_boss_room_number(room) do return 0
	return min(MAX_MOTHS, MOTHS_IN_FIRST_ROOM + (room_difficulty(room) - 1) * MOTHS_ADDED_PER_ROOM)
}

// Gives each moth its own light (lights are reused only if there are more
// moths than lights), starting somewhere on its circle.
place_moths :: proc(game: ^Game, count: int) {
	game.moth_count = 0
	if game.light_zone_count == 0 do return
	for i in 0 ..< count {
		moth := Moth {
			alive = true,
			home  = i % game.light_zone_count,
			angle = f32(i) * 2.4,
		}
		moth.position = moth_orbit_point(game, moth)
		game.moths[game.moth_count] = moth
		game.moth_count += 1
	}
}

// The point on its light's circle a moth is heading for.
moth_orbit_point :: proc(game: ^Game, moth: Moth) -> rl.Vector2 {
	light := game.light_zones[moth.home]
	return light.center + rl.Vector2{math.cos(moth.angle), math.sin(moth.angle)} * light.radius * MOTH_ORBIT_FRACTION
}

update_moths :: proc(game: ^Game, dt: f32) {
	player := &game.player
	player_lit := is_lit(game, player.position)
	for &moth in game.moths[:game.moth_count] {
		if !moth.alive do continue

		if moth.knockback != {} {
			move_box(&game.maze, &moth.position, moth.knockback * dt, MOTH_RADIUS)
			moth.knockback *= max(0, 1 - MOTH_KNOCKBACK_DRAG * dt)
			if rl.Vector2Length(moth.knockback) < 1 do moth.knockback = {}
		}
		if moth.stun_time > 0 {
			moth.stun_time -= dt
			continue
		}

		close := rl.Vector2Distance(moth.position, player.position) <= tuning.moth_sense_range
		moth.diving = player_lit && close && has_line_of_sight(&game.maze, moth.position, player.position)
		if moth.diving {
			waypoint := next_waypoint(&game.maze, moth.position, player.position, MOTH_RADIUS)
			move_through_maze(&game.maze, &moth.position, waypoint, tuning.moth_dive_speed * dt, MOTH_RADIUS)
		} else {
			moth.angle += MOTH_ORBIT_SPEED * dt
			home := moth_orbit_point(game, moth)
			waypoint := next_waypoint(&game.maze, moth.position, home, MOTH_RADIUS)
			move_through_maze(&game.maze, &moth.position, waypoint, tuning.moth_return_speed * dt, MOTH_RADIUS)
		}

		// Dashing passes straight through moths, as through shades.
		touching := rl.CheckCollisionCircleRec(moth.position, MOTH_RADIUS, player_rectangle(player^))
		if touching && player.hurt_time <= 0 && !is_dashing(player^) {
			game.health -= tuning.moth_damage * game.stats.contact_damage // update_health clamps it and ends the run at 0
			player.hurt_time = tuning.player_hurt_time
			game.events += {.Player_Hurt}
			push_moth(&moth, moth.position - player.position)
		}
	}
}

// Knocks a moth away along `direction` and stuns it for a moment.
push_moth :: proc(moth: ^Moth, direction: rl.Vector2) {
	away := rl.Vector2Normalize(direction)
	if away == {} do away = {1, 0}
	moth.knockback = away * MOTH_KNOCKBACK_SPEED
	moth.stun_time = MOTH_STUN_TIME
}

// Swats every moth inside the current swing, with no wall in the way.
strike_moths :: proc(game: ^Game) {
	for &moth in game.moths[:game.moth_count] {
		if !moth.alive || !is_in_swing(game.player, moth.position, MOTH_RADIUS, game.stats.attack_range) do continue
		if !has_line_of_sight(&game.maze, game.player.position, moth.position) do continue
		moth.alive = false
		game.events += {.Moth_Killed}
	}
}
