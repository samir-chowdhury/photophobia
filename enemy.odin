package main

import "core:math/rand"
import rl "vendor:raylib"

// Lantern bearers wander the room carrying their own light. If they see the
// player standing in any light, they chase until the player hides in darkness.
// They cannot be fought yet, only avoided.

// --- Tunable values ---
ENEMIES_IN_FIRST_ROOM   :: 1
ROOMS_PER_EXTRA_ENEMY   :: 2 // one more enemy every this many rooms (1, 1, 2, 2, 3)
MAX_ENEMIES             :: ENEMIES_IN_FIRST_ROOM + (ROOMS_PER_RUN - 1) / ROOMS_PER_EXTRA_ENEMY

ENEMY_RADIUS       :: 12.0  // body size, in pixels
ENEMY_LIGHT_RADIUS :: 85.0  // the lantern's light, which drains composure
ENEMY_WANDER_SPEED :: 70.0  // pixels per second
ENEMY_CHASE_SPEED  :: 180.0 // slower than PLAYER_SPEED, so the player can escape
ENEMY_SIGHT_RANGE  :: 280.0 // how far away a lit player is noticed, at the start of a run
ENEMY_LOSE_TIME    :: 1.5   // seconds the player must stay unseen to lose a chaser

ENEMY_SPAWN_CLEARANCE     :: 450.0 // enemies start at least this far from the player
ENEMY_PLACEMENT_ATTEMPTS  :: 100
ENEMY_TARGET_REACHED      :: 8.0   // distance at which a wander target counts as reached
ENEMY_WANDER_MARGIN       :: 40.0  // wander targets stay this far from the window edge

#assert(ENEMY_CHASE_SPEED < PLAYER_SPEED)

// --- Data ---
Enemy_State :: enum {
	Wander,
	Chase,
}

Enemy :: struct {
	position:      rl.Vector2,
	state:         Enemy_State,
	wander_target: rl.Vector2,
	unseen_time:   f32, // seconds since a chasing enemy last saw the player
}

// Places this room's enemies at random spots far enough from the spawn that
// the player is never caught the moment a room starts.
place_enemies :: proc(game: ^Game, spawn: rl.Vector2) {
	target := ENEMIES_IN_FIRST_ROOM + (game.room - 1) / ROOMS_PER_EXTRA_ENEMY
	game.enemy_count = 0
	for _ in 0 ..< ENEMY_PLACEMENT_ATTEMPTS {
		if game.enemy_count >= target do break

		position := random_wander_point()
		if rl.Vector2Distance(position, spawn) < ENEMY_SPAWN_CLEARANCE do continue

		game.enemies[game.enemy_count] = Enemy {
			position      = position,
			state         = .Wander,
			wander_target = random_wander_point(),
		}
		game.enemy_count += 1
	}
}

random_wander_point :: proc() -> rl.Vector2 {
	return {
		rand.float32_range(ENEMY_WANDER_MARGIN, WINDOW_WIDTH - ENEMY_WANDER_MARGIN),
		rand.float32_range(ENEMY_WANDER_MARGIN, WINDOW_HEIGHT - ENEMY_WANDER_MARGIN),
	}
}

// Runs each enemy's two-state behavior. A wandering enemy walks to random
// points and starts chasing when it sees the player. A chasing enemy walks
// straight at the player and gives up after ENEMY_LOSE_TIME without seeing them.
update_enemies :: proc(game: ^Game, dt: f32) {
	player_lit := is_lit(game, game.player.position)

	for &enemy in game.enemies[:game.enemy_count] {
		in_range := rl.Vector2Distance(enemy.position, game.player.position) <= game.stats.enemy_sight_range
		sees_player := player_lit && in_range

		switch enemy.state {
		case .Wander:
			if sees_player {
				enemy.state = .Chase
				enemy.unseen_time = 0
				game.events += {.Enemy_Spotted}
				break
			}
			if rl.Vector2Distance(enemy.position, enemy.wander_target) <= ENEMY_TARGET_REACHED {
				enemy.wander_target = random_wander_point()
			}
			move_towards(&enemy.position, enemy.wander_target, ENEMY_WANDER_SPEED * dt)

		case .Chase:
			if sees_player {
				enemy.unseen_time = 0
			} else {
				enemy.unseen_time += dt
			}
			if enemy.unseen_time >= ENEMY_LOSE_TIME {
				enemy.state = .Wander
				enemy.wander_target = random_wander_point()
				break
			}
			move_towards(&enemy.position, game.player.position, ENEMY_CHASE_SPEED * dt)
		}
	}
}

// Moves a point up to `step` pixels towards a target without overshooting it,
// which would make the enemy jitter back and forth around the target.
move_towards :: proc(position: ^rl.Vector2, target: rl.Vector2, step: f32) {
	offset := target - position^
	distance := rl.Vector2Length(offset)
	if distance <= step {
		position^ = target
		return
	}
	position^ += offset / distance * step
}

// Reports whether a point is inside any enemy's lantern light.
is_in_enemy_light :: proc(point: rl.Vector2, enemies: []Enemy) -> bool {
	for enemy in enemies {
		if rl.CheckCollisionPointCircle(point, enemy.position, ENEMY_LIGHT_RADIUS) do return true
	}
	return false
}
