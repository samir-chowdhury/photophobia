package main

import rl "vendor:raylib"

// --- Tunable values ---
// Starting values; upgrades change the copies in Run_Stats.
COMPOSURE_MAX           :: 100.0
COMPOSURE_DRAIN_RATE    :: 25.0 // points lost per second in light
COMPOSURE_RECOVERY_RATE :: 12.0 // points regained per second in darkness

// Drains composure in light and restores it in darkness. This is the core
// mechanic. Rates are per second, so they are multiplied by dt. The clamp keeps
// the value in range and makes the comparison with 0 reliable.
update_composure :: proc(game: ^Game, dt: f32) {
	shrouded := game.stats.shroud && is_dashing(game.player)
	if is_lit(game, game.player.position) {
		if !shrouded do game.composure -= game.stats.drain_rate * dt
	} else {
		game.composure += game.stats.recovery_rate * dt
	}
	game.composure = clamp(game.composure, 0, game.stats.composure_max)

	if game.composure <= 0 {
		game.state = .Game_Over
		game.events += {.Game_Over}
	}
}

// Reports whether a point is in any light: a room's light zone, an enemy's
// lantern, or the boss's lights in a boss room. Like is_in_light,
// overlapping lights do not stack.
is_lit :: proc(game: ^Game, point: rl.Vector2) -> bool {
	if is_in_light(point, game.light_zones[:game.light_zone_count], &game.maze) do return true
	if is_in_enemy_light(point, game.enemies[:game.enemy_count], &game.maze) do return true
	return is_boss_room(game) && is_in_boss_light(game.boss, point, &game.maze)
}

// Reports whether a point is inside any light zone. Walls of `maze` block
// light, so the point must also be in plain sight of the light's center; a
// nil maze has no walls. It returns on the first hit, so overlapping zones
// would not drain composure twice as fast.
is_in_light :: proc(point: rl.Vector2, zones: []Light_Zone, maze: ^Maze = nil) -> bool {
	for zone in zones {
		if is_lit_by(point, zone.center, zone.radius, maze) do return true
	}
	return false
}

// Reports whether a light at `center` reaches `point`: close enough, with no
// wall in the way. The cheap distance check comes first.
is_lit_by :: proc(point, center: rl.Vector2, radius: f32, maze: ^Maze) -> bool {
	if !rl.CheckCollisionPointCircle(point, center, radius) do return false
	return maze == nil || has_line_of_sight(maze, center, point)
}
