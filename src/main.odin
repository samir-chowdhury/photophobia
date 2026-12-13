package main

import rl "vendor:raylib"

// Every .odin file in this folder is part of package main, so procedures and
// constants from the other files are used here without imports.

// --- Tunable values ---
WINDOW_WIDTH  :: 1280
WINDOW_HEIGHT :: 720
WINDOW_TITLE  :: "Photophobia"
TARGET_FPS    :: 60

// Esc does what fits the screen: it pauses and resumes a run (PAUSE_KEY),
// goes back from the settings, and quits from the title screen.
// raylib's own Esc-to-quit is turned off so the game can decide.
QUIT_KEY :: rl.KeyboardKey.ESCAPE
QUIT_SCREENS :: bit_set[Game_State]{.Title}

// Testing shortcuts. Set DEBUG_KEYS to false to remove them from the build.
DEBUG_KEYS     :: true
DEBUG_BOSS_KEY :: rl.KeyboardKey.B // opens a menu to jump to any boss (debug.odin)

// --- Data ---
Game_State :: enum {
	Title,
	Playing,
	Paused,
	Settings,
	Choosing_Upgrade,
	Game_Over,
	Run_Won,
}

// Things that happened during a frame, recorded by the game logic so the audio
// can react without the logic knowing about sound.
Game_Event :: enum {
	Dash,
	Shard_Collected,
	Exit_Unlocked,
	Enemy_Spotted,
	Attack,
	Shade_Hit,
	Shade_Killed,
	Moth_Killed,
	Last_Shade_Killed, // the last living shade in the room, which starts the slow-motion finisher
	Player_Hurt,
	Wick_Snuffed,   // a wick snuffed, or a candle gone out
	Candle_Lit,
	Boss_Alerted,   // the Lamplighter spotted the player
	Boss_Blocked,   // a strike reached the boss but could not hurt it
	Boss_Exposed,   // the last wick went out, so the Beacon can be struck
	Boss_Hit,
	Boss_Defeated,  // a boss was struck down, starting its defeat
	Boss_Shattered, // the boss bursts, near the end of its defeat
	Act_Cleared,    // a boss's defeat ended and the next act is coming
	Upgrade_Chosen,
	Game_Over,
	Run_Won,
	Menu_Move,   // the highlight moved to another option in a menu
	Menu_Select, // an option in a menu was picked
	Menu_Back,   // a menu or page was closed with Esc or B
	Gate_Opened, // a tutorial gate opened (tutorial.odin)
}

Game :: struct {
	state:            Game_State,
	input:            Input, // this frame's keyboard and controller actions, read by main (see input.odin)
	settings_return:  Game_State, // the screen the settings were opened from
	pause_selection:  Pause_Option, // the highlighted option on the pause screen
	death_selection:  Death_Option, // the highlighted option on the death screen
	win_selection:    Win_Option,   // the highlighted option on the win screen
	title_selection:  Title_Option, // the highlighted option on the title screen
	controls_open:    bool, // the title or pause screen is showing the list of controls
	boss_picker_open: bool, // the debug menu of bosses is open over the room (debug.odin)
	boss_picker_selection: Boss_Kind,
	settings_selection: Settings_Option, // the highlighted option on the settings screen
	quit_requested:   bool,       // set when the player presses QUIT_KEY to leave the game
	events:           bit_set[Game_Event], // cleared at the start of every update
	stats:            Run_Stats, // changed by upgrades, reset each run
	health:           f32,       // 0 to stats.health_max, carried from room to room
	player:           Player,
	room:             int, // 1 to ROOMS_PER_RUN, or TUTORIAL_ROOM (0) in the tutorial
	tutorial:         Tutorial, // the tutorial's progress, only used in the tutorial room
	checkpoint:       Room_Checkpoint, // how the current room began, for retrying it
	maze:             Maze, // the walls of the current room, or the pillars of the boss arena
	light_zones:      [MAX_LIGHT_ZONES]Light_Zone,
	light_zone_count: int, // only the first light_zone_count entries are used
	shards:           [SHARDS_PER_ROOM]Shard,
	shards_collected: int,
	exit:             rl.Rectangle,
	enemies:          [MAX_ENEMIES]Enemy,
	enemy_count:      int, // only the first enemy_count entries are used
	shades:           [MAX_SHADES]Shade,
	shade_count:      int, // only the first shade_count entries are used, including struck-down ones
	moths:            [MAX_MOTHS]Moth,
	moth_count:       int, // only the first moth_count entries are used, including swatted ones
	boss:             Boss, // only used in boss rooms
	finisher:         Finisher, // the slow-motion moment after the last shade falls

	progress:         Progress, // across all runs; kept when a run starts or the game returns to the title
	progress_changed: bool,     // set when progress changes, so main can save it
	newly_unlocked:   bit_set[Upgrade], // upgrades this run unlocked, shown on the end screen

	run_time:     f32,  // seconds of play this run, stopped on every menu (see leaderboard.odin)
	deaths:       int,  // deaths this run; retrying a room keeps the run going
	debug_jumped: bool, // the debug boss jump was used, so the run is not ranked

	leaderboard:         Leaderboard, // across all runs; kept like progress
	leaderboard_changed: bool,        // set when a run is added, so main can save it
	leaderboard_open:    bool,        // the title or win screen is showing the board
	ranking:             Ranking,     // what became of this run on the win screen
	name_entry:          Name_Entry,  // the name being typed after a win
	placed_rank:         int,         // where this run placed on the board, 1 for first, 0 if not
	leaderboard_scroll:  int,         // the first row the open board shows

	upgrade_stacks:      [Upgrade]int, // times each upgrade was taken this run
	upgrade_offers:      [UPGRADE_OFFER_COUNT]Upgrade,
	upgrade_offer_count: int,
	upgrade_selection:   int, // the highlighted offer, moved with left and right
}

// Opens the window and runs the update/draw loop. The only Game value lives
// here and is passed by pointer. The one global is `tuning`, read here from
// data/tuning.cfg before anything else and only read after that (tuning.odin).
main :: proc() {
	load_tuning()
	rl.InitWindow(WINDOW_WIDTH, WINDOW_HEIGHT, WINDOW_TITLE)
	defer rl.CloseWindow()
	rl.SetTargetFPS(TARGET_FPS)
	rl.SetExitKey(.KEY_NULL) // Esc is handled in update_game

	// Everything is drawn into the display's canvas at the chosen resolution,
	// then fitted to the window (see settings.odin).
	display: Display
	load_display(&display)
	defer unload_display(&display)

	audio: Audio
	load_audio(&audio)
	defer unload_audio(&audio)
	apply_settings(&display, &audio, load_settings())

	// The zero value of Game_State is .Title, so the game opens on the title screen.
	game: Game
	game.progress = load_progress()
	game.leaderboard = load_leaderboard()

	effects: Effects
	hints: Hints
	input_history: Input_History

	for !rl.WindowShouldClose() && !game.quit_requested {
		dt := rl.GetFrameTime()
		if rl.IsKeyPressed(FULLSCREEN_ANYWHERE_KEY) {
			toggle_fullscreen()
			save_settings(&display, &audio)
		}
		game.input = read_input(&input_history)
		update_game(&game, &display, &audio, dt)
		if game.progress_changed {
			save_progress(game.progress)
			game.progress_changed = false
		}
		if game.leaderboard_changed {
			save_leaderboard(&game.leaderboard)
			game.leaderboard_changed = false
		}
		update_audio(&audio, &game, dt)
		// Particles slow down with the game during the finisher.
		update_effects(&effects, &game, dt * game_time_scale(&game))
		update_hints(&hints, &game, dt)
		draw_game(&game, &effects, &hints, &display, &audio)
		// HUD strings are built with the temp allocator, so it is cleared once per frame.
		free_all(context.temp_allocator)
	}
}

// Starts a fresh run from room 1 with full health and no upgrades.
start_run :: proc(game: ^Game) {
	stats := default_run_stats()
	game^ = Game {
		state       = .Playing,
		stats       = stats,
		health      = stats.health_max,
		room        = 1,
		progress    = game.progress,
		leaderboard = game.leaderboard,
	}
	generate_room(game)
}

// Goes back to the title screen, abandoning any run but keeping the progress
// made across runs and the leaderboard. The zero Game_State is .Title.
return_to_title :: proc(game: ^Game) {
	game^ = Game{progress = game.progress, leaderboard = game.leaderboard}
}

// Advances the whole game by one frame. dt is the real seconds since the last
// frame; while the finisher plays, the room runs on slowed-down game time.
// The state decides what runs: the title screen waits for a start key, the
// room freezes while paused, while choosing an upgrade and on the end screens,
// and the end screens are menus (end_screens.odin).
update_game :: proc(game: ^Game, display: ^Display, audio: ^Audio, dt: f32) {
	game.events = {}
	if rl.IsKeyPressed(QUIT_KEY) && game.state in QUIT_SCREENS && !game.controls_open && !game.leaderboard_open {
		game.quit_requested = true
		return
	}
	switch game.state {
	case .Title:
		update_title(game)
	case .Playing:
		// `when` is decided at compile time, so with DEBUG_KEYS off this code
		// is not in the game at all. The boss picker freezes the room while
		// it is open, and comes before pausing so its Esc closes it.
		when DEBUG_KEYS {
			if update_boss_picker(game) do return
		}
		if should_pause(game.input) {
			pause_game(game)
			return
		}
		// The run's clock only runs here, while playing: every menu, including
		// the upgrade choice and the end screens, is a different state.
		// The tutorial is not part of the timed run.
		if !is_tutorial_room(game) do game.run_time += dt
		// The boss intro and defeat freeze the room while they play.
		if is_boss_room(game) && update_boss_cinematics(game, dt, .Skip in game.input.pressed) do return
		update_finisher(&game.finisher, dt)
		game_dt := dt * game_time_scale(game)
		if update_player(&game.player, game.stats, &game.maze, game.input, game_dt) do game.events += {.Dash}
		update_attack(game, game_dt)
		update_enemies(game, game_dt)
		update_shades(game, game_dt)
		update_moths(game, game_dt)
		if is_boss_room(game) do update_boss(game, game_dt)
		update_health(game, game_dt)
		if game.state != .Playing do return
		recharge_dash(&game.player, game.stats, is_lit(game, game.player.position), game_dt)
		if is_tutorial_room(game) {
			collect_shards(game)
			update_tutorial(game, game_dt)
		} else if !is_boss_room(game) {
			collect_shards(game)
			try_exit(game)
		}
	case .Paused:
		update_pause(game)
	case .Settings:
		update_settings(game, display, audio)
	case .Choosing_Upgrade:
		update_upgrade_choice(game)
	case .Game_Over:
		update_death_screen(game)
	case .Run_Won:
		update_win_screen(game)
	}
}
