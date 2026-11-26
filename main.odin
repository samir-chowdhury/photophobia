package main

import "core:fmt"
import "core:math"
import "core:math/rand"
import rl "vendor:raylib"

// --- Tunable values ---
WINDOW_WIDTH  :: 1280
WINDOW_HEIGHT :: 720
WINDOW_TITLE  :: "Photophobia"
TARGET_FPS    :: 60

PLAYER_SIZE  :: 28.0  // side length of the square, in pixels
PLAYER_SPEED :: 260.0 // pixels per second

// A run is a chain of rooms. Each room adds more light than the last.
ROOMS_PER_RUN          :: 5
SHARDS_PER_ROOM        :: 3
LIGHTS_IN_FIRST_ROOM   :: 3 // must be at least SHARDS_PER_ROOM, one shard per light
LIGHTS_ADDED_PER_ROOM  :: 1
MAX_LIGHT_ZONES        :: LIGHTS_IN_FIRST_ROOM + (ROOMS_PER_RUN - 1) * LIGHTS_ADDED_PER_ROOM

// Room generation
LIGHT_RADIUS_MIN         :: 110.0
LIGHT_RADIUS_MAX         :: 170.0
LIGHT_CENTER_MARGIN      :: 60.0  // keeps light centers this far from the window edge
LIGHT_MIN_SPACING        :: 0.6   // centers stay this fraction of (r1 + r2) apart
LIGHT_PLACEMENT_ATTEMPTS :: 100
SAFE_RADIUS              :: 110.0 // no light reaches within this distance of the spawn or exit
SPAWN_X                  :: 70.0
ROOM_EDGE_MARGIN_Y       :: 120.0 // spawn and exit are placed this far from the top and bottom

SHARD_RADIUS        :: 10.0
SHARD_DEPTH_MIN     :: 0.3  // shards sit between these fractions of their light's radius
SHARD_DEPTH_MAX     :: 0.75
SHARD_SCREEN_MARGIN :: 30.0

EXIT_SIZE   :: rl.Vector2{40, 90}
EXIT_MARGIN :: 24.0 // gap between the exit and the right edge of the window
EXIT_BORDER :: 3.0

COMPOSURE_MAX           :: 100.0
COMPOSURE_DRAIN_RATE    :: 25.0 // points lost per second in light
COMPOSURE_RECOVERY_RATE :: 12.0 // points regained per second in darkness

COMPOSURE_BAR        :: rl.Rectangle{20, 20, 300, 24} // x, y, width, height
COMPOSURE_BAR_BORDER :: 2.0
HUD_TEXT_X           :: 20
HUD_TEXT_Y           :: 54
HUD_FONT_SIZE        :: 20

GAME_OVER_TEXT     :: "You saw too much"
RUN_WON_TEXT       :: "The dark takes you in"
TITLE_FONT_SIZE    :: 56
DETAIL_FONT_SIZE   :: 24
RESTART_TEXT       :: "Press R to start a new run"
END_SCREEN_LINE_GAP :: 24 // pixels between lines of text

BACKGROUND_COLOR :: rl.Color{8, 8, 14, 255}
PLAYER_COLOR     :: rl.Color{120, 110, 160, 255}

// The edge color keeps some alpha so the player can see where a zone ends.
LIGHT_CENTER_COLOR :: rl.Color{255, 244, 200, 230}
LIGHT_EDGE_COLOR   :: rl.Color{255, 220, 140, 30}

// Shards are dark so they stand out against the bright light they sit in.
SHARD_COLOR         :: rl.Color{50, 25, 80, 255}
SHARD_OUTLINE_COLOR :: rl.Color{170, 140, 230, 255}

EXIT_LOCKED_COLOR   :: rl.Color{60, 60, 75, 255}
EXIT_UNLOCKED_FILL  :: rl.Color{0, 0, 0, 255}
EXIT_UNLOCKED_COLOR :: rl.Color{170, 140, 230, 255}

BAR_BACK_COLOR   :: rl.Color{30, 30, 40, 255}
BAR_FILL_COLOR   :: rl.Color{120, 110, 160, 255}
BAR_BORDER_COLOR :: rl.Color{180, 180, 190, 255}
TEXT_COLOR       :: rl.Color{245, 245, 245, 255}

#assert(LIGHTS_IN_FIRST_ROOM >= SHARDS_PER_ROOM)

// --- Data ---
Game_State :: enum {
	Playing,
	Game_Over,
	Run_Won,
}

Player :: struct {
	position: rl.Vector2, // center of the square
}

Light_Zone :: struct {
	center: rl.Vector2,
	radius: f32,
}

Shard :: struct {
	position:  rl.Vector2,
	collected: bool,
}

Game :: struct {
	state:            Game_State,
	composure:        f32, // 0 to COMPOSURE_MAX, carried from room to room
	player:           Player,
	room:             int, // 1 to ROOMS_PER_RUN
	light_zones:      [MAX_LIGHT_ZONES]Light_Zone,
	light_zone_count: int, // only the first light_zone_count entries are used
	shards:           [SHARDS_PER_ROOM]Shard,
	shards_collected: int,
	exit:             rl.Rectangle,
}

// Opens the window and runs the update/draw loop. The only Game value lives
// here and is passed by pointer, so there is no global mutable state.
main :: proc() {
	rl.InitWindow(WINDOW_WIDTH, WINDOW_HEIGHT, WINDOW_TITLE)
	defer rl.CloseWindow()
	rl.SetTargetFPS(TARGET_FPS)

	game: Game
	start_run(&game)

	for !rl.WindowShouldClose() {
		update_game(&game, rl.GetFrameTime())
		draw_game(&game)
		// HUD strings are built with the temp allocator, so it is cleared once per frame.
		free_all(context.temp_allocator)
	}
}

// Starts a fresh run from room 1 with full composure.
start_run :: proc(game: ^Game) {
	game^ = Game {
		state     = .Playing,
		composure = COMPOSURE_MAX,
		room      = 1,
	}
	generate_room(game)
}

// Builds a new random room for game.room: spawn on the left, exit on the right,
// lights in between, and one shard inside each of SHARDS_PER_ROOM lights.
// Composure is left alone so damage carries over between rooms.
generate_room :: proc(game: ^Game) {
	spawn := rl.Vector2{SPAWN_X, rand.float32_range(ROOM_EDGE_MARGIN_Y, WINDOW_HEIGHT - ROOM_EDGE_MARGIN_Y)}
	game.player = Player{position = spawn}

	exit_y := rand.float32_range(ROOM_EDGE_MARGIN_Y, WINDOW_HEIGHT - ROOM_EDGE_MARGIN_Y)
	game.exit = rl.Rectangle {
		x      = WINDOW_WIDTH - EXIT_MARGIN - EXIT_SIZE.x,
		y      = exit_y - EXIT_SIZE.y / 2,
		width  = EXIT_SIZE.x,
		height = EXIT_SIZE.y,
	}
	exit_center := rl.Vector2{game.exit.x + game.exit.width / 2, exit_y}

	target_lights := LIGHTS_IN_FIRST_ROOM + (game.room - 1) * LIGHTS_ADDED_PER_ROOM
	place_light_zones(game, target_lights, spawn, exit_center)
	place_shards(game)
}

// Places up to `target` lights by trying random spots and rejecting ones that
// would cover the spawn or exit, or sit on top of another light. If a room is
// too crowded to fit them all, it simply ends up with fewer lights.
place_light_zones :: proc(game: ^Game, target: int, spawn, exit_center: rl.Vector2) {
	game.light_zone_count = 0
	for _ in 0 ..< LIGHT_PLACEMENT_ATTEMPTS {
		if game.light_zone_count >= target do break

		candidate := Light_Zone {
			center = {
				rand.float32_range(LIGHT_CENTER_MARGIN, WINDOW_WIDTH - LIGHT_CENTER_MARGIN),
				rand.float32_range(LIGHT_CENTER_MARGIN, WINDOW_HEIGHT - LIGHT_CENTER_MARGIN),
			},
			radius = rand.float32_range(LIGHT_RADIUS_MIN, LIGHT_RADIUS_MAX),
		}
		if is_light_placement_valid(candidate, game.light_zones[:game.light_zone_count], spawn, exit_center) {
			game.light_zones[game.light_zone_count] = candidate
			game.light_zone_count += 1
		}
	}
}

is_light_placement_valid :: proc(candidate: Light_Zone, placed: []Light_Zone, spawn, exit_center: rl.Vector2) -> bool {
	if rl.Vector2Distance(candidate.center, spawn) < candidate.radius + SAFE_RADIUS do return false
	if rl.Vector2Distance(candidate.center, exit_center) < candidate.radius + SAFE_RADIUS do return false
	for other in placed {
		min_distance := (candidate.radius + other.radius) * LIGHT_MIN_SPACING
		if rl.Vector2Distance(candidate.center, other.center) < min_distance do return false
	}
	return true
}

// Hides each shard inside a different, randomly chosen light, so collecting
// them forces the player into the light. Lights are reused only if generation
// produced fewer lights than shards.
place_shards :: proc(game: ^Game) {
	game.shards_collected = 0
	lights := game.light_zones[:game.light_zone_count]
	rand.shuffle(lights)

	for &shard, i in game.shards {
		position: rl.Vector2
		if len(lights) > 0 {
			light := lights[i % len(lights)]
			angle := rand.float32_range(0, 2 * math.PI)
			depth := rand.float32_range(SHARD_DEPTH_MIN, SHARD_DEPTH_MAX) * light.radius
			position = light.center + rl.Vector2{math.cos(angle), math.sin(angle)} * depth
		} else {
			position = {WINDOW_WIDTH / 2, WINDOW_HEIGHT / 2}
		}
		// A light near the window edge could otherwise put its shard off screen.
		position.x = clamp(position.x, SHARD_SCREEN_MARGIN, WINDOW_WIDTH - SHARD_SCREEN_MARGIN)
		position.y = clamp(position.y, SHARD_SCREEN_MARGIN, WINDOW_HEIGHT - SHARD_SCREEN_MARGIN)
		shard = Shard{position = position}
	}
}

// Advances the whole game by one frame. dt is the seconds since the last frame.
// The state decides what runs: everything freezes on the end screens, and R
// only starts a new run from there.
update_game :: proc(game: ^Game, dt: f32) {
	switch game.state {
	case .Playing:
		update_player(&game.player, dt)
		update_composure(game, dt)
		if game.state != .Playing do return
		collect_shards(game)
		try_exit(game)
	case .Game_Over, .Run_Won:
		if rl.IsKeyPressed(.R) do start_run(game)
	}
}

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

// Picks up any shard the player's square touches.
collect_shards :: proc(game: ^Game) {
	player_rect := player_rectangle(game.player)
	for &shard in game.shards {
		if shard.collected do continue
		if rl.CheckCollisionCircleRec(shard.position, SHARD_RADIUS, player_rect) {
			shard.collected = true
			game.shards_collected += 1
		}
	}
}

// Once every shard is collected, touching the exit moves to the next room,
// or wins the run after the last room.
try_exit :: proc(game: ^Game) {
	if game.shards_collected < SHARDS_PER_ROOM do return
	if !rl.CheckCollisionRecs(player_rectangle(game.player), game.exit) do return

	if game.room >= ROOMS_PER_RUN {
		game.state = .Run_Won
		return
	}
	game.room += 1
	generate_room(game)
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

// Draws one frame, chosen by the game state. Later draws appear on top of
// earlier ones, so the shards, player and HUD are drawn after the lights.
draw_game :: proc(game: ^Game) {
	rl.BeginDrawing()
	defer rl.EndDrawing()

	rl.ClearBackground(BACKGROUND_COLOR)
	switch game.state {
	case .Playing:
		draw_exit(game.exit, game.shards_collected >= SHARDS_PER_ROOM)
		draw_light_zones(game.light_zones[:game.light_zone_count])
		draw_shards(game.shards[:])
		rl.DrawRectangleRec(player_rectangle(game.player), PLAYER_COLOR)
		draw_hud(game)
	case .Game_Over:
		draw_end_screen(GAME_OVER_TEXT, fmt.ctprintf("You reached room %d of %d", game.room, ROOMS_PER_RUN))
	case .Run_Won:
		draw_end_screen(RUN_WON_TEXT, fmt.ctprintf("You escaped all %d rooms", ROOMS_PER_RUN))
	}
}

// Draws each light as a gradient from a bright center to a faint edge, which
// looks soft while still showing exactly where the light reaches.
draw_light_zones :: proc(zones: []Light_Zone) {
	for zone in zones {
		rl.DrawCircleGradient(zone.center, zone.radius, LIGHT_CENTER_COLOR, LIGHT_EDGE_COLOR)
	}
}

// Draws uncollected shards as small diamonds (a 4-sided polygon).
draw_shards :: proc(shards: []Shard) {
	for shard in shards {
		if shard.collected do continue
		rl.DrawPoly(shard.position, 4, SHARD_RADIUS, 0, SHARD_COLOR)
		rl.DrawPolyLinesEx(shard.position, 4, SHARD_RADIUS, 0, 2, SHARD_OUTLINE_COLOR)
	}
}

// Draws the exit as a dim outline while locked and an open void once unlocked.
draw_exit :: proc(exit: rl.Rectangle, unlocked: bool) {
	if unlocked {
		rl.DrawRectangleRec(exit, EXIT_UNLOCKED_FILL)
		rl.DrawRectangleLinesEx(exit, EXIT_BORDER, EXIT_UNLOCKED_COLOR)
	} else {
		rl.DrawRectangleLinesEx(exit, EXIT_BORDER, EXIT_LOCKED_COLOR)
	}
}

// Draws the composure bar with the room and shard counts under it.
draw_hud :: proc(game: ^Game) {
	draw_composure_bar(game.composure)
	text := fmt.ctprintf(
		"Room %d/%d    Shards %d/%d",
		game.room, ROOMS_PER_RUN, game.shards_collected, SHARDS_PER_ROOM,
	)
	rl.DrawText(text, HUD_TEXT_X, HUD_TEXT_Y, HUD_FONT_SIZE, TEXT_COLOR)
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

// Draws an end-of-run screen: a title, one line of detail and the restart hint.
draw_end_screen :: proc(title, detail: cstring) {
	block_height: i32 = TITLE_FONT_SIZE + 2 * (END_SCREEN_LINE_GAP + DETAIL_FONT_SIZE)
	title_y := (WINDOW_HEIGHT - block_height) / 2
	detail_y := title_y + TITLE_FONT_SIZE + END_SCREEN_LINE_GAP
	hint_y := detail_y + DETAIL_FONT_SIZE + END_SCREEN_LINE_GAP

	draw_centered_text(title, title_y, TITLE_FONT_SIZE)
	draw_centered_text(detail, detail_y, DETAIL_FONT_SIZE)
	draw_centered_text(RESTART_TEXT, hint_y, DETAIL_FONT_SIZE)
}

// Draws one horizontally centered line. raylib draws text from its left edge,
// so the width is measured first to find where the line should start.
draw_centered_text :: proc(text: cstring, y, font_size: i32) {
	x := (WINDOW_WIDTH - rl.MeasureText(text, font_size)) / 2
	rl.DrawText(text, x, y, font_size, TEXT_COLOR)
}
