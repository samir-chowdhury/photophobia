package main

import rl "vendor:raylib"

// Every .odin file in this folder is part of package main, so procedures and
// constants from the other files are used here without imports.

// --- Tunable values ---
WINDOW_WIDTH  :: 1280
WINDOW_HEIGHT :: 720
WINDOW_TITLE  :: "Photophobia"
TARGET_FPS    :: 60

// --- Data ---
Game_State :: enum {
	Playing,
	Game_Over,
	Run_Won,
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
	enemies:          [MAX_ENEMIES]Enemy,
	enemy_count:      int, // only the first enemy_count entries are used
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

// Advances the whole game by one frame. dt is the seconds since the last frame.
// The state decides what runs: everything freezes on the end screens, and R
// only starts a new run from there.
update_game :: proc(game: ^Game, dt: f32) {
	switch game.state {
	case .Playing:
		update_player(&game.player, dt)
		update_enemies(game, dt)
		update_composure(game, dt)
		if game.state != .Playing do return
		recharge_dash(&game.player, is_lit(game, game.player.position), dt)
		collect_shards(game)
		try_exit(game)
	case .Game_Over, .Run_Won:
		if rl.IsKeyPressed(.R) do start_run(game)
	}
}
