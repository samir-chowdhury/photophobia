package main

import rl "vendor:raylib"

// A short burst of speed on Space. The player has a few charges, and charges
// only come back in darkness, so a dash can cut through a light but the player
// has to retreat to the dark before dashing again. Light still drains
// composure during a dash; there is no invincibility.

// --- Tunable values ---
DASH_DISTANCE      :: 140.0 // pixels covered by one dash
DASH_DURATION      :: 0.15  // seconds a dash lasts
DASH_SPEED         :: DASH_DISTANCE / DASH_DURATION
DASH_CHARGES_MAX   :: 2
DASH_RECHARGE_TIME :: 1.5   // seconds in darkness to regain one charge
DASH_KEY           :: rl.KeyboardKey.SPACE

// Starts a dash in `direction` (already normalized) if a charge is available
// and no dash is running.
try_start_dash :: proc(player: ^Player, direction: rl.Vector2) {
	if player.dash_time_left > 0 || player.dash_charges <= 0 do return

	player.dash_charges -= 1
	player.dash_time_left = DASH_DURATION
	player.dash_direction = direction
}

is_dashing :: proc(player: Player) -> bool {
	return player.dash_time_left > 0
}

// Moves the player along the dash for this frame. Steering is locked during a
// dash so it always covers the same, predictable distance.
update_dash_movement :: proc(player: ^Player, dt: f32) {
	step := min(dt, player.dash_time_left)
	player.position += player.dash_direction * DASH_SPEED * step
	player.dash_time_left -= dt
}

// Refills charges one at a time while the player is in darkness. Progress
// pauses (but is kept) while lit, and nothing builds up at full charges.
recharge_dash :: proc(player: ^Player, lit: bool, dt: f32) {
	if player.dash_charges >= DASH_CHARGES_MAX {
		player.dash_recharge = 0
		return
	}
	if lit do return

	player.dash_recharge += dt
	if player.dash_recharge >= DASH_RECHARGE_TIME {
		player.dash_recharge -= DASH_RECHARGE_TIME
		player.dash_charges += 1
	}
}
