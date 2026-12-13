package main

import rl "vendor:raylib"

// Shades live in the darkness. They hunt the player through the maze once
// they can see them, but can never step into light, so light is the one
// place they cannot follow. Unlike
// lantern bearers they can be fought: striking one down restores health
// (see attack.odin).

// --- Tunable values ---
SHADES_IN_FIRST_ROOM  :: 1
ROOMS_PER_EXTRA_SHADE :: 2 // difficulty 1 to 5 has 1, 2, 2, 3 and 3 shades (see room_difficulty)
MAX_SHADES            :: SHADES_IN_FIRST_ROOM + MAX_DIFFICULTY / ROOMS_PER_EXTRA_SHADE

SHADE_RADIUS       :: 13.0
SHADE_HEALTH       :: 2      // strikes needed to bring one down
SHADE_WANDER_SPEED :: 50.0   // pixels per second
SHADE_HUNT_SPEED   :: 150.0  // slower than PLAYER_SPEED, so the player can get away
SHADE_SENSE_RANGE  :: 240.0  // a shade hunts the player while they are this close
SHADE_DAMAGE       :: 15.0   // health lost when a shade touches the player
SHADE_LIFESTEAL    :: 20.0   // health restored by striking one down, at the start of a run

SHADE_KNOCKBACK_SPEED :: 420.0 // pixels per second, when struck or after touching the player
SHADE_KNOCKBACK_DRAG  :: 10.0  // knockback loses this fraction of its speed per second
SHADE_STUN_TIME       :: 0.35  // seconds a shade stands still after being struck
SHADE_FLASH_TIME      :: 0.12  // seconds a struck shade flashes white

PLAYER_HURT_TIME :: 1.0 // seconds the player cannot be touched again after a hit

SHADE_SPAWN_CLEARANCE    :: 400.0 // shades start at least this far from the player
SHADE_PLACEMENT_ATTEMPTS :: 200

#assert(SHADE_HUNT_SPEED < PLAYER_SPEED)

// --- Data ---
Shade :: struct {
	position:      rl.Vector2,
	health:        int, // 0 once struck down
	hunting:       bool,
	wander_target: rl.Vector2,
	knockback:     rl.Vector2, // velocity in pixels per second, fading out
	stun_time:     f32,
	flash_time:    f32,
}

is_shade_alive :: proc(shade: Shade) -> bool {
	return shade.health > 0
}

// Places `count` shades in darkness, far enough from the spawn that the room
// does not start with a shade on top of the player.
place_shades :: proc(game: ^Game, spawn: rl.Vector2, count: int) {
	game.shade_count = 0
	for _ in 0 ..< SHADE_PLACEMENT_ATTEMPTS {
		if game.shade_count >= count do break

		position := cell_center(random_cell(&game.maze))
		if rl.Vector2Distance(position, spawn) < SHADE_SPAWN_CLEARANCE do continue
		if is_lit(game, position) || rect_hits_wall(&game.maze, box_around(position, SHADE_RADIUS)) do continue

		game.shades[game.shade_count] = Shade {
			position      = position,
			health        = SHADE_HEALTH,
			wander_target = cell_center(random_cell(&game.maze)),
		}
		game.shade_count += 1
	}
}

shades_for_room :: proc(room: int) -> int {
	if is_boss_room_number(room) do return boss_info[boss_kind_for_room(room)].shades
	return SHADES_IN_FIRST_ROOM + room_difficulty(room) / ROOMS_PER_EXTRA_SHADE
}

// Moves each shade: knocked back if it was just struck, otherwise hunting the
// player when close and in sight, or wandering the maze when not. A shade that touches the player
// costs them health, then backs off.
update_shades :: proc(game: ^Game, dt: f32) {
	player := &game.player
	for &shade in game.shades[:game.shade_count] {
		if !is_shade_alive(shade) do continue
		shade.flash_time = max(0, shade.flash_time - dt)

		if shade.knockback != {} {
			move_shade(game, &shade, shade.knockback * dt)
			shade.knockback *= max(0, 1 - SHADE_KNOCKBACK_DRAG * dt)
			if rl.Vector2Length(shade.knockback) < 1 do shade.knockback = {}
		}
		if shade.stun_time > 0 {
			shade.stun_time -= dt
			continue
		}

		close := rl.Vector2Distance(shade.position, player.position) <= tuning.shade_sense_range
		shade.hunting = close && has_line_of_sight(&game.maze, shade.position, player.position)
		if shade.hunting {
			waypoint := next_waypoint(&game.maze, shade.position, player.position, SHADE_RADIUS)
			direction := rl.Vector2Normalize(waypoint - shade.position)
			move_shade(game, &shade, direction * tuning.shade_hunt_speed * dt)
		} else {
			if rl.Vector2Distance(shade.position, shade.wander_target) <= ENEMY_TARGET_REACHED {
				shade.wander_target = cell_center(random_cell(&game.maze))
			}
			waypoint := next_waypoint(&game.maze, shade.position, shade.wander_target, SHADE_RADIUS)
			direction := rl.Vector2Normalize(waypoint - shade.position)
			// A target behind a light can never be reached, so pick another.
			if !move_shade(game, &shade, direction * tuning.shade_wander_speed * dt) {
				shade.wander_target = cell_center(random_cell(&game.maze))
			}
		}

		// Dashing passes straight through shades.
		touching := rl.CheckCollisionCircleRec(shade.position, SHADE_RADIUS, player_rectangle(player^))
		if touching && player.hurt_time <= 0 && !is_dashing(player^) {
			game.health -= tuning.shade_damage * game.stats.contact_damage // update_health clamps it and ends the run at 0
			player.hurt_time = tuning.player_hurt_time
			game.events += {.Player_Hurt}
			push_shade(&shade, shade.position - player.position)
		}
	}
}

// Moves a shade by `step`, sliding along walls, unless that would take it
// into light. If the straight step is blocked, it tries moving along just one
// axis, so a hunting shade slides around the edge of a light instead of
// stopping dead. Returns false if the shade could not move at all.
move_shade :: proc(game: ^Game, shade: ^Shade, step: rl.Vector2) -> bool {
	candidates := [3]rl.Vector2{step, {step.x, 0}, {0, step.y}}
	for candidate in candidates {
		if candidate == {} do continue
		next := shade.position
		move_box(&game.maze, &next, candidate, SHADE_RADIUS)
		if next != shade.position && !is_lit(game, next) {
			shade.position = next
			return true
		}
	}
	return false
}

// Knocks a shade away along `direction` and stuns it for a moment.
push_shade :: proc(shade: ^Shade, direction: rl.Vector2) {
	away := rl.Vector2Normalize(direction)
	if away == {} do away = {1, 0} // exactly on top of the player
	shade.knockback = away * SHADE_KNOCKBACK_SPEED
	shade.stun_time = SHADE_STUN_TIME
}

// Reports whether any shade in the room is still standing.
any_shade_alive :: proc(game: ^Game) -> bool {
	for shade in game.shades[:game.shade_count] {
		if is_shade_alive(shade) do return true
	}
	return false
}

// Reports whether any shade in the room is hunting the player.
any_shade_hunting :: proc(game: ^Game) -> bool {
	for shade in game.shades[:game.shade_count] {
		if is_shade_alive(shade) && shade.hunting do return true
	}
	return false
}
