package main

@(require) import "core:testing"

when ODIN_TEST {
	// The run's clock runs while playing, and stops on the pause menu, the
	// settings, the upgrade choice and both end screens.
	@(test)
	test_run_timer_stops_on_menus :: proc(t: ^testing.T) {
		game := test_game_in_room(1)
		game.boss.intro_left = 0
		update_game(&game, nil, nil, TEST_DT)
		testing.expect_value(t, game.run_time, f32(TEST_DT))

		for state in ([5]Game_State{.Paused, .Settings, .Choosing_Upgrade, .Game_Over, .Run_Won}) {
			game.state = state
			before := game.run_time
			game.input.pressed = {}
			update_game(&game, nil, nil, TEST_DT)
			testing.expectf(t, game.run_time == before, "the clock ran on %v", state)
		}

		// Pausing stops it on the very frame Esc is pressed.
		game.state = .Playing
		before := game.run_time
		game.input.pressed = {.Pause}
		update_game(&game, nil, nil, TEST_DT)
		testing.expect_value(t, game.state, Game_State.Paused)
		testing.expect_value(t, game.run_time, before)
	}

	// Deaths count up through retries, and the clock keeps its time; a new run
	// starts both from zero but keeps the leaderboard.
	@(test)
	test_deaths_and_time_carry_through_retries :: proc(t: ^testing.T) {
		game := test_game_in_room(2)
		game.run_time = 90
		die(&game)
		testing.expect_value(t, game.deaths, 1)
		retry_room(&game)
		die(&game)
		testing.expect_value(t, game.deaths, 2)
		testing.expect_value(t, game.run_time, f32(90))

		add_to_leaderboard(&game.leaderboard, make_leaderboard_entry("A", 100, 0))
		start_run(&game)
		testing.expect_value(t, game.deaths, 0)
		testing.expect_value(t, game.run_time, f32(0))
		testing.expect_value(t, game.leaderboard.count, 1)
		return_to_title(&game)
		testing.expect_value(t, game.leaderboard.count, 1)
	}

	// Runs are ranked by time plus a penalty for each death, then by fewer
	// deaths, then by time.
	@(test)
	test_leaderboard_ranking :: proc(t: ^testing.T) {
		board: Leaderboard
		testing.expect_value(t, add_to_leaderboard(&board, make_leaderboard_entry("slow", 600, 0)), 0)
		testing.expect_value(t, add_to_leaderboard(&board, make_leaderboard_entry("fast", 300, 0)), 0)
		// 250 s with 2 deaths ranks as 250 + 2 * penalty, behind the clean 300 s run.
		testing.expect_value(t, add_to_leaderboard(&board, make_leaderboard_entry("reckless", 250, 2)), 1)
		// The same ranked time as "fast", but with deaths: fewer deaths wins.
		testing.expect_value(t, add_to_leaderboard(&board, make_leaderboard_entry("tied", 300 - DEATH_PENALTY_SECONDS, 1)), 1)

		names := [4]string{"fast", "tied", "reckless", "slow"}
		for name, i in names do testing.expect_value(t, entry_name(&board.entries[i]), name)
	}

	// A full board keeps only the best LEADERBOARD_SIZE runs; a slower run is
	// turned away.
	@(test)
	test_full_leaderboard :: proc(t: ^testing.T) {
		board: Leaderboard
		for i in 0 ..< LEADERBOARD_SIZE do add_to_leaderboard(&board, make_leaderboard_entry("run", f32(100 + i), 0))
		testing.expect_value(t, board.count, LEADERBOARD_SIZE)
		testing.expect_value(t, add_to_leaderboard(&board, make_leaderboard_entry("slowest", 999, 0)), -1)
		testing.expect_value(t, add_to_leaderboard(&board, make_leaderboard_entry("best", 50, 0)), 0)
		testing.expect_value(t, board.count, LEADERBOARD_SIZE)
		testing.expect_value(t, board.entries[LEADERBOARD_SIZE - 1].time, f32(100 + LEADERBOARD_SIZE - 2))
	}

	// Names keep only what can be shown and saved, up to the maximum length,
	// and an empty name gets the default.
	@(test)
	test_leaderboard_names :: proc(t: ^testing.T) {
		entry := make_leaderboard_entry("  Sa|mir  ", 1, 0)
		testing.expect_value(t, entry_name(&entry), "Samir")
		entry = make_leaderboard_entry("ABCDEFGHIJKLMNOP", 1, 0)
		testing.expect_value(t, entry_name(&entry), "ABCDEFGHIJKL")
		entry = make_leaderboard_entry("   ", 1, 0)
		testing.expect_value(t, entry_name(&entry), NAME_DEFAULT)
	}

	// The board survives being written out and read back, in the same order.
	@(test)
	test_leaderboard_save_round_trip :: proc(t: ^testing.T) {
		board: Leaderboard
		add_to_leaderboard(&board, make_leaderboard_entry("Ana", 312.34, 1))
		add_to_leaderboard(&board, make_leaderboard_entry("Bo B", 290.5, 0))
		text := leaderboard_to_text(&board)
		loaded := parse_leaderboard(text[:len(text) - 1]) // without the terminating zero
		testing.expect_value(t, loaded.count, 2)
		for i in 0 ..< 2 {
			testing.expect_value(t, entry_name(&loaded.entries[i]), entry_name(&board.entries[i]))
			testing.expect_value(t, loaded.entries[i].deaths, board.entries[i].deaths)
			testing.expect(t, abs(loaded.entries[i].time - board.entries[i].time) < 0.01, "the time changed")
		}
		// Broken lines are skipped.
		broken := parse_leaderboard("nope\nA|abc|1\nB|1000|2\n")
		testing.expect_value(t, broken.count, 1)
	}

	// Typing a name and saving it places the run; a debug run is never asked.
	@(test)
	test_naming_a_winning_run :: proc(t: ^testing.T) {
		game := test_game_in_room(ROOMS_PER_RUN)
		game.run_time = 400
		game.deaths = 1
		win_run(&game)
		testing.expect_value(t, game.ranking, Ranking.Naming)
		for c in "Ze" do type_name_character(&game.name_entry, c)
		type_name_character(&game.name_entry, '|') // refused
		testing.expect_value(t, name_entry_text(&game.name_entry), "Ze")
		erase_name_character(&game.name_entry)
		type_name_character(&game.name_entry, 'd')
		submit_name(&game)
		testing.expect_value(t, game.ranking, Ranking.Placed)
		testing.expect_value(t, game.placed_rank, 1)
		testing.expect(t, game.leaderboard_changed, "the board should be saved")
		testing.expect_value(t, entry_name(&game.leaderboard.entries[0]), "Zd")
		testing.expect_value(t, game.leaderboard.entries[0].deaths, 1)

		// With a controller the D-pad picks letters.
		game.name_entry = {}
		cycle_name_letter(&game.name_entry, 1) // starts the name with A
		cycle_name_letter(&game.name_entry, 1)
		cycle_name_letter(&game.name_entry, -2) // B, back past A, wraps round to the last letter
		testing.expect_value(t, name_entry_text(&game.name_entry), " ")

		game = test_game_in_room(ROOMS_PER_RUN)
		jump_to_boss(&game, .Hollow)
		win_run(&game)
		testing.expect_value(t, game.ranking, Ranking.Unranked)
	}

	@(test)
	test_format_time :: proc(t: ^testing.T) {
		testing.expect_value(t, format_time(0), cstring("0:00"))
		testing.expect_value(t, format_time(65.9), cstring("1:05"))
		testing.expect_value(t, format_time(3723.456), cstring("62:03"))
	}

	// The board scrolls between the top and its last full page, and opening it
	// after a win puts the new run in the middle when it can.
	@(test)
	test_leaderboard_scroll :: proc(t: ^testing.T) {
		game: Game
		for i in 0 ..< LEADERBOARD_SIZE do add_to_leaderboard(&game.leaderboard, make_leaderboard_entry("run", f32(100 + i), 0))
		last_page := LEADERBOARD_SIZE - LEADERBOARD_VISIBLE_ROWS

		open_leaderboard(&game)
		testing.expect_value(t, game.leaderboard_scroll, 0)
		scroll_leaderboard(&game, -1)
		testing.expect_value(t, game.leaderboard_scroll, 0)
		testing.expect(t, .Menu_Move not_in game.events, "no sound when the board cannot move")
		scroll_leaderboard(&game, 1)
		testing.expect_value(t, game.leaderboard_scroll, 1)
		testing.expect(t, .Menu_Move in game.events, "scrolling should make the menu sound")
		scroll_leaderboard(&game, 1000)
		testing.expect_value(t, game.leaderboard_scroll, last_page)

		open_leaderboard(&game, 30)
		testing.expect_value(t, game.leaderboard_scroll, 30 - 1 - LEADERBOARD_VISIBLE_ROWS / 2)
		open_leaderboard(&game, 2)
		testing.expect_value(t, game.leaderboard_scroll, 0)
		open_leaderboard(&game, LEADERBOARD_SIZE)
		testing.expect_value(t, game.leaderboard_scroll, last_page)

		// A short board never scrolls.
		testing.expect_value(t, clamp_leaderboard_scroll(5, LEADERBOARD_VISIBLE_ROWS - 1), 0)
	}
}
