package main

@(require) import "core:testing"

when ODIN_TEST {
	// Reports whether two games are in the same room layout: walls, lights,
	// shards, exit, spawn, enemies, shades and moths.
	test_same_layout :: proc(a, b: ^Game) -> bool {
		if a.maze.wall_count != b.maze.wall_count || a.light_zone_count != b.light_zone_count do return false
		for i in 0 ..< a.maze.wall_count do if a.maze.walls[i] != b.maze.walls[i] do return false
		for i in 0 ..< a.light_zone_count do if a.light_zones[i] != b.light_zones[i] do return false
		for i in 0 ..< SHARDS_PER_ROOM do if a.shards[i] != b.shards[i] do return false
		if a.exit != b.exit || a.player.position != b.player.position do return false
		if a.enemy_count != b.enemy_count || a.shade_count != b.shade_count || a.moth_count != b.moth_count do return false
		for i in 0 ..< a.enemy_count do if a.enemies[i].position != b.enemies[i].position do return false
		for i in 0 ..< a.shade_count do if a.shades[i].position != b.shades[i].position do return false
		return true
	}

	// Dying and retrying rebuilds the very same room, with the run as it was
	// when the room began, not as it was at the moment of death.
	@(test)
	test_retry_rebuilds_the_room :: proc(t: ^testing.T) {
		game := test_game_in_room(3)
		apply_upgrade(&game, .Light_Feet)
		game.health = 70
		generate_room(&game) // enter the room with this run
		entered := game

		// Play badly: take damage, collect a shard, gain an upgrade, then die.
		game.health = 0
		game.shards[0].collected = true
		game.shards_collected = 1
		apply_upgrade(&game, .Deep_Reserves)
		game.player.position = {5, 5}
		game.state = .Game_Over

		retry_room(&game)
		testing.expect_value(t, game.state, Game_State.Playing)
		testing.expect_value(t, game.room, 3)
		testing.expect_value(t, game.health, f32(70))
		testing.expect_value(t, game.stats, entered.stats)
		testing.expect_value(t, game.upgrade_stacks, entered.upgrade_stacks)
		testing.expect_value(t, game.shards_collected, 0)
		testing.expect(t, test_same_layout(&game, &entered), "the retried room is laid out differently")

		// A new room is still a different, random one.
		other := game
		generate_room(&other)
		testing.expect(t, !test_same_layout(&game, &other), "a new room should not repeat the old one")
	}

	@(test)
	test_retrying_the_boss_skips_the_intro :: proc(t: ^testing.T) {
		game := test_game_in_room(BEACON_ROOM)
		game.state = .Game_Over
		retry_room(&game)
		testing.expect(t, is_boss_room(&game), "should be back in the boss room")
		testing.expect_value(t, game.boss.intro_left, f32(0))
		testing.expect_value(t, game.boss.health, BEACON_HEALTH)
	}

	// Dying highlights Retry, so confirming retries the room straight away.
	// The other options start a new run, go to the title or quit.
	@(test)
	test_death_menu_choices :: proc(t: ^testing.T) {
		game := test_game_in_room(2)
		game.death_selection = .Exit
		die(&game)
		testing.expect_value(t, game.state, Game_State.Game_Over)
		testing.expect_value(t, game.death_selection, Death_Option.Retry)
		game.input.pressed = {.Confirm}
		update_game(&game, nil, nil, TEST_DT)
		testing.expect_value(t, game.state, Game_State.Playing)
		testing.expect_value(t, game.room, 2)

		die(&game)
		game.death_selection = .New_Run
		choose_death_option(&game)
		testing.expect_value(t, game.state, Game_State.Playing)
		testing.expect_value(t, game.room, 1)

		die(&game)
		game.death_selection = .Title
		choose_death_option(&game)
		testing.expect_value(t, game.state, Game_State.Title)

		die(&game)
		game.death_selection = .Exit
		choose_death_option(&game)
		testing.expect(t, game.quit_requested, "Exit game should quit")
	}

	// Winning asks for a name first, then highlights New run. The options
	// start a new run, show the leaderboard, go to the title or quit.
	@(test)
	test_win_menu_choices :: proc(t: ^testing.T) {
		game := test_game_in_room(ROOMS_PER_RUN)
		game.win_selection = .Exit
		win_run(&game)
		testing.expect_value(t, game.state, Game_State.Run_Won)
		testing.expect_value(t, game.ranking, Ranking.Naming)
		testing.expect_value(t, game.win_selection, Win_Option.New_Run)
		skip_naming(&game)
		game.input.pressed = {.Confirm}
		update_game(&game, nil, nil, TEST_DT)
		testing.expect_value(t, game.state, Game_State.Playing)
		testing.expect_value(t, game.room, 1)

		win_run(&game)
		game.win_selection = .Leaderboard
		choose_win_option(&game)
		testing.expect(t, game.leaderboard_open, "Leaderboard should open the board")
		game.input.pressed = {.Back}
		update_win_screen(&game)
		testing.expect(t, !game.leaderboard_open, "Esc should close the board")
		testing.expect_value(t, game.state, Game_State.Run_Won)

		win_run(&game)
		game.win_selection = .Title
		choose_win_option(&game)
		testing.expect_value(t, game.state, Game_State.Title)

		win_run(&game)
		game.win_selection = .Exit
		choose_win_option(&game)
		testing.expect(t, game.quit_requested, "Exit game should quit")
	}

	// On both end screens everything fits on screen, with the most lines each
	// can have: the menus below their lines, none overlapping, and the win
	// screen's name entry too.
	@(test)
	test_end_menu_layout :: proc(t: ^testing.T) {
		check_menu :: proc(t: ^testing.T, lines: []Detail_Line, count: int) {
			block := menu_block_height(count)
			testing.expect(t, end_title_y(lines, block) >= 0, "title off screen")
			previous_bottom := f32(end_title_y(lines, block) + MENU_TITLE_SIZE + MENU_TITLE_GAP + end_details_height(lines))
			for i in 0 ..< count {
				box := menu_option_rect(end_menu_top(lines, block), i)
				testing.expect(t, box.y >= previous_bottom, "options overlap")
				testing.expect(t, box.y + box.height <= WINDOW_HEIGHT, "option off screen")
				previous_bottom = box.y + box.height
			}
			testing.expect(t, end_menu_top(lines, block) + f32(block) <= WINDOW_HEIGHT, "help line off screen")
		}
		game := test_game_in_room(ROOMS_PER_RUN)
		game.newly_unlocked = {.Light_Feet}
		death := death_lines(&game)
		testing.expect_value(t, death.count, 2)
		check_menu(t, death.lines[:death.count], len(Death_Option))

		game.ranking = .Placed
		game.placed_rank = 1
		win := win_lines(&game)
		testing.expect_value(t, win.count, 4)
		check_menu(t, win.lines[:win.count], len(Win_Option))

		game.ranking = .Naming
		win = win_lines(&game)
		lines := win.lines[:win.count]
		testing.expect(t, end_title_y(lines, name_block_height()) >= 0, "title off screen while naming")
		testing.expect(t, end_menu_top(lines, name_block_height()) + f32(name_block_height()) <= WINDOW_HEIGHT, "name entry off screen")
	}
}
