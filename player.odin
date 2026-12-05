package main

import rl "vendor:raylib"

// --- Tunable values ---
PLAYER_SIZE  :: 28.0  // side length of the square, in pixels
PLAYER_SPEED :: 260.0 // pixels per second at the start of a run (see Run_Stats)

// --- Data ---
Player :: struct {
	position:       rl.Vector2, // center of the square
	facing:         rl.Vector2, // last direction moved, used to aim a dash from standing still
	dash_direction: rl.Vector2,
	dash_time_left: f32, // above 0 while dashing
	dash_charges:   int,
	dash_recharge:  f32, // seconds of darkness towards the next charge

	attack_direction: rl.Vector2, // aim of the current or last swing
	attack_time_left: f32, // above 0 while the swing animation plays
	attack_cooldown:  f32, // above 0 until the next swing is allowed
	hurt_time:        f32, // above 0 for a moment after a shade touches the player
	walk_time:        f32, // seconds of walking without stopping, for the walking animation
}

// A player at `position`, facing right, with full dash charges. Each room
// starts with a fresh player, so charges refill between rooms.
new_player :: proc(position: rl.Vector2, dash_charges: int) -> Player {
	return Player{position = position, facing = {1, 0}, dash_charges = dash_charges}
}

// Moves the player with the keyboard or the controller's stick (see
// input.odin), or along a dash, sliding along the maze's walls. The movement
// is at most 1 long, so diagonals are not faster than straight movement, and
// a stick pushed part way moves the player more slowly. Multiplying by dt
// makes speed independent of the frame rate. Returns true on the frame a
// dash starts.
update_player :: proc(player: ^Player, stats: Run_Stats, maze: ^Maze, input: Input, dt: f32) -> (started_dash: bool) {
	player.hurt_time = max(0, player.hurt_time - dt)

	movement := input.move
	if movement != {} do player.facing = rl.Vector2Normalize(movement)
	player.walk_time = movement != {} ? player.walk_time + dt : 0

	if .Dash in input.pressed do started_dash = try_start_dash(player, player.facing)

	if is_dashing(player^) {
		update_dash_movement(player, stats, dt, maze)
	} else {
		move_box(maze, &player.position, movement * stats.move_speed * dt, PLAYER_SIZE / 2)
	}
	return
}

// The player's square as a rectangle. raylib positions rectangles by their
// top-left corner, so half the size is subtracted from the player's center.
player_rectangle :: proc(player: Player) -> rl.Rectangle {
	return {player.position.x - PLAYER_SIZE / 2, player.position.y - PLAYER_SIZE / 2, PLAYER_SIZE, PLAYER_SIZE}
}
