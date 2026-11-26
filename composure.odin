package main

import rl "vendor:raylib"

// --- Tunable values ---
COMPOSURE_MAX           :: 100.0
COMPOSURE_DRAIN_RATE    :: 25.0 // points lost per second in light
COMPOSURE_RECOVERY_RATE :: 12.0 // points regained per second in darkness

// Drains composure in light and restores it in darkness. This is the core
// mechanic. Rates are per second, so they are multiplied by dt. The clamp keeps
// the value in range and makes the comparison with 0 reliable.
update_composure :: proc(game: ^Game, dt: f32) {
	if is_in_light(game.player.position, game.light_zones[:game.light_zone_count]) {
		game.composure -= COMPOSURE_DRAIN_RATE * dt
	} else {
		game.composure += COMPOSURE_RECOVERY_RATE * dt
	}
	game.composure = clamp(game.composure, 0, COMPOSURE_MAX)

	if game.composure <= 0 do game.state = .Game_Over
}

// Reports whether a point is inside any light zone. It returns on the first
// hit, so overlapping zones would not drain composure twice as fast.
is_in_light :: proc(point: rl.Vector2, zones: []Light_Zone) -> bool {
	for zone in zones {
		if rl.CheckCollisionPointCircle(point, zone.center, zone.radius) do return true
	}
	return false
}
