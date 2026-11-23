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

COMPOSURE_MAX           :: 100.0
COMPOSURE_DRAIN_RATE    :: 25.0 // points lost per second in light
COMPOSURE_RECOVERY_RATE :: 12.0 // points regained per second in darkness

COMPOSURE_BAR        :: rl.Rectangle{20, 20, 300, 24} // x, y, width, height
COMPOSURE_BAR_BORDER :: 2.0

GAME_OVER_TEXT      :: "You saw too much"
GAME_OVER_FONT_SIZE :: 56
RESTART_TEXT        :: "Press R to restart"
RESTART_FONT_SIZE   :: 24
RESTART_TEXT_GAP    :: 24 // pixels between the two lines of text

BACKGROUND_COLOR :: rl.Color{8, 8, 14, 255}
PLAYER_COLOR     :: rl.Color{120, 110, 160, 255}

// The edge color keeps some alpha so the player can see where a zone ends.
LIGHT_CENTER_COLOR :: rl.Color{255, 244, 200, 230}
LIGHT_EDGE_COLOR   :: rl.Color{255, 220, 140, 30}

BAR_BACK_COLOR   :: rl.Color{30, 30, 40, 255}
BAR_FILL_COLOR   :: rl.Color{120, 110, 160, 255}
BAR_BORDER_COLOR :: rl.Color{180, 180, 190, 255}
TEXT_COLOR       :: rl.Color{245, 245, 245, 255}

// --- Data ---
Game_State :: enum {
	Playing,
	Game_Over,
}

Player :: struct {
	position: rl.Vector2, // center of the square
}

Light_Zone :: struct {
	center: rl.Vector2,
	radius: f32,
}

Game :: struct {
	state:       Game_State,
	composure:   f32, // 0 to COMPOSURE_MAX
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
		state = .Playing,
		composure = COMPOSURE_MAX,
		player = Player{position = PLAYER_START},
	}

	positions := LIGHT_ZONE_POSITIONS
	for position, i in positions {
		game.light_zones[i] = Light_Zone{center = position, radius = LIGHT_ZONE_RADIUS}
	}
}

// Advances the whole game by one frame. dt is the seconds since the last frame.
// The state decides what runs: movement and composure freeze on game over, and
// R only restarts from there.
update_game :: proc(game: ^Game, dt: f32) {
	switch game.state {
	case .Playing:
		update_player(&game.player, dt)
		update_composure(game, dt)
	case .Game_Over:
		if rl.IsKeyPressed(.R) do reset_game(game)
	}
}

// Drains composure in light and restores it in darkness. This is the core
// mechanic. Rates are per second, so they are multiplied by dt. The clamp keeps
// the value in range and makes the comparison with 0 reliable.
update_composure :: proc(game: ^Game, dt: f32) {
	if is_in_light(game.player.position, game.light_zones[:]) {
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

// Draws one frame, chosen by the game state. Later draws appear on top of
// earlier ones, so the player and the bar are drawn after the lights.
draw_game :: proc(game: ^Game) {
	rl.BeginDrawing()
	defer rl.EndDrawing()

	rl.ClearBackground(BACKGROUND_COLOR)
	switch game.state {
	case .Playing:
		draw_light_zones(game.light_zones[:])
		draw_player(game.player)
		draw_composure_bar(game.composure)
	case .Game_Over:
		draw_game_over()
	}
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

// Draws the composure bar. The fill width is the fraction of composure left,
// so the player can read their remaining safety at a glance.
draw_composure_bar :: proc(composure: f32) {
	fill := COMPOSURE_BAR
	fill.width *= composure / COMPOSURE_MAX

	rl.DrawRectangleRec(COMPOSURE_BAR, BAR_BACK_COLOR)
	rl.DrawRectangleRec(fill, BAR_FILL_COLOR)
	rl.DrawRectangleLinesEx(COMPOSURE_BAR, COMPOSURE_BAR_BORDER, BAR_BORDER_COLOR)
}

// Draws the game-over message and the restart hint on an otherwise dark screen.
draw_game_over :: proc() {
	title_y: i32 = (WINDOW_HEIGHT - GAME_OVER_FONT_SIZE) / 2
	hint_y := title_y + GAME_OVER_FONT_SIZE + RESTART_TEXT_GAP

	draw_centered_text(GAME_OVER_TEXT, title_y, GAME_OVER_FONT_SIZE)
	draw_centered_text(RESTART_TEXT, hint_y, RESTART_FONT_SIZE)
}

// Draws one horizontally centered line. raylib draws text from its left edge,
// so the width is measured first to find where the line should start.
draw_centered_text :: proc(text: cstring, y, font_size: i32) {
	x := (WINDOW_WIDTH - rl.MeasureText(text, font_size)) / 2
	rl.DrawText(text, x, y, font_size, TEXT_COLOR)
}
