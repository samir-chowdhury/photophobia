package main

import rl "vendor:raylib"

// --- Tunable values ---
PLAYER_SIZE  :: 28.0  // side length of the square, in pixels
PLAYER_SPEED :: 260.0 // pixels per second

// --- Data ---
Player :: struct {
	position: rl.Vector2, // center of the square
}

// Moves the player with WASD. The direction is normalized so that diagonals
// (length 1.41 before normalizing) are not faster than straight movement, and
// multiplying by dt makes speed independent of the frame rate.
update_player :: proc(player: ^Player, dt: f32) {
	direction: rl.Vector2
	if rl.IsKeyDown(.W) do direction.y -= 1
	if rl.IsKeyDown(.S) do direction.y += 1
	if rl.IsKeyDown(.A) do direction.x -= 1
	if rl.IsKeyDown(.D) do direction.x += 1

	// Vector2Normalize returns a zero vector when no key is held.
	direction = rl.Vector2Normalize(direction)
	player.position += direction * PLAYER_SPEED * dt

	// Keep the whole square on screen.
	half_size :: PLAYER_SIZE / 2
	player.position.x = clamp(player.position.x, half_size, WINDOW_WIDTH - half_size)
	player.position.y = clamp(player.position.y, half_size, WINDOW_HEIGHT - half_size)
}

// The player's square as a rectangle. raylib positions rectangles by their
// top-left corner, so half the size is subtracted from the player's center.
player_rectangle :: proc(player: Player) -> rl.Rectangle {
	return {player.position.x - PLAYER_SIZE / 2, player.position.y - PLAYER_SIZE / 2, PLAYER_SIZE, PLAYER_SIZE}
}
