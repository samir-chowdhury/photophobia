package main

import rl "vendor:raylib"

// --- Tunable values ---
WINDOW_WIDTH  :: 1280
WINDOW_HEIGHT :: 720
WINDOW_TITLE  :: "Photophobia"
TARGET_FPS    :: 60

PLAYER_SIZE  :: 28.0  // side length of the square, in pixels
PLAYER_SPEED :: 260.0 // pixels per second
PLAYER_START :: rl.Vector2{WINDOW_WIDTH / 2, WINDOW_HEIGHT / 2}

LIGHT_ZONE_COUNT  :: 4
LIGHT_ZONE_RADIUS :: 140.0 // pixels
LIGHT_ZONE_POSITIONS :: [LIGHT_ZONE_COUNT]rl.Vector2{{260, 200}, {1000, 180}, {330, 560}, {960, 540}}

BACKGROUND_COLOR :: rl.Color{8, 8, 14, 255}
PLAYER_COLOR     :: rl.Color{120, 110, 160, 255}

// The edge color keeps some alpha so the player can see where a zone ends.
LIGHT_CENTER_COLOR :: rl.Color{255, 244, 200, 230}
LIGHT_EDGE_COLOR   :: rl.Color{255, 220, 140, 30}

// --- Data ---
Player :: struct {
	position: rl.Vector2, // center of the square
}

Light_Zone :: struct {
	center: rl.Vector2,
	radius: f32,
}

Game :: struct {
	player:      Player,
	light_zones: [LIGHT_ZONE_COUNT]Light_Zone,
}

// Opens the window and runs the update/draw loop. The only Game value lives
// here and is passed by pointer, so there is no global mutable state.
main :: proc() {
	rl.InitWindow(WINDOW_WIDTH, WINDOW_HEIGHT, WINDOW_TITLE)
	defer rl.CloseWindow()
	rl.SetTargetFPS(TARGET_FPS)

	game: Game
	reset_game(&game)

	for !rl.WindowShouldClose() {
		update_game(&game, rl.GetFrameTime())
		draw_game(&game)
	}
}

// Puts the game into its starting state, so every run begins the same way.
reset_game :: proc(game: ^Game) {
	game^ = Game {
		player = Player{position = PLAYER_START},
	}

	positions := LIGHT_ZONE_POSITIONS
	for position, i in positions {
		game.light_zones[i] = Light_Zone{center = position, radius = LIGHT_ZONE_RADIUS}
	}
}

// Advances the whole game by one frame. dt is the seconds since the last frame.
update_game :: proc(game: ^Game, dt: f32) {
	update_player(&game.player, dt)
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

// Draws one frame. Later draws appear on top of earlier ones.
draw_game :: proc(game: ^Game) {
	rl.BeginDrawing()
	defer rl.EndDrawing()

	rl.ClearBackground(BACKGROUND_COLOR)
	draw_light_zones(game.light_zones[:])
	draw_player(game.player)
}

// Draws each light as a gradient from a bright center to a faint edge, which
// looks soft while still showing exactly where the light reaches.
draw_light_zones :: proc(zones: []Light_Zone) {
	for zone in zones {
		rl.DrawCircleGradient(zone.center, zone.radius, LIGHT_CENTER_COLOR, LIGHT_EDGE_COLOR)
	}
}

// Draws the player. raylib positions rectangles by their top-left corner, so
// half the size is subtracted from the player's center.
draw_player :: proc(player: Player) {
	size := rl.Vector2{PLAYER_SIZE, PLAYER_SIZE}
	rl.DrawRectangleV(player.position - size / 2, size, PLAYER_COLOR)
}
