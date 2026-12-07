package main

@(require) import "core:testing"
@(require) import rl "vendor:raylib"

when ODIN_TEST {
	// The tutorial is room 0, which is neither a boss room nor counted as
	// progress, and it starts on the first step behind closed gates.
	@(test)
	test_tutorial_starts_closed :: proc(t: ^testing.T) {
		game: Game
		start_tutorial(&game)
		testing.expect_value(t, game.room, TUTORIAL_ROOM)
		testing.expect(t, !is_boss_room(&game), "the tutorial is not a boss room")
		testing.expect_value(t, game.progress.best_room, 0)
		testing.expect_value(t, game.tutorial.step, Tutorial_Step.Move)
		testing.expect(t, !is_exit_open(&game), "the exit starts closed")

		spawn := cell_center(TUTORIAL_SPAWN_CELL)
		exit_cell := cell_of(&game.maze, {game.exit.x, game.exit.y + game.exit.height / 2})
		testing.expect_value(t, maze_distances(&game.maze, TUTORIAL_SPAWN_CELL)[exit_cell.y][exit_cell.x], -1)
		lights := TUTORIAL_LIGHTS
		testing.expect(t, !has_line_of_sight(&game.maze, spawn, lights[0].center), "the first gate should block the way")
	}

	// The room is laid out so each lesson works: the spawn and the shade are
	// in darkness, the shard is in light, and the bearer's lantern at one end
	// of its patrol leaves the other end of the corridor dark to slip past.
	@(test)
	test_tutorial_layout :: proc(t: ^testing.T) {
		game: Game
		start_tutorial(&game)
		game.enemy_count = 0 // only the room's own lights
		testing.expect(t, !is_lit(&game, cell_center(TUTORIAL_SPAWN_CELL)), "the spawn should be dark")
		testing.expect(t, is_lit(&game, game.shards[0].position), "the shard should be in light")
		testing.expect(t, !is_lit(&game, cell_center(TUTORIAL_SHADE_CELL)), "the shade should be in darkness")

		patrol := TUTORIAL_BEARER_PATROL
		bearer := [1]Enemy{{position = cell_center(patrol[0])}}
		testing.expect(t, !is_in_enemy_light(cell_center(patrol[1]), bearer[:], &game.maze), "the far end should be dark while the bearer is away")
	}

	// Doing each thing in turn moves through every step, opening the gates
	// one by one; leaving through the exit records the tutorial as done and
	// starts room 1 with a fresh clock.
	@(test)
	test_tutorial_walkthrough :: proc(t: ^testing.T) {
		game: Game
		start_tutorial(&game)
		lights := TUTORIAL_LIGHTS

		game.player.position += {TUTORIAL_MOVE_DISTANCE + 5, 0}
		update_tutorial(&game, TEST_DT)
		testing.expect_value(t, game.tutorial.step, Tutorial_Step.Light)
		testing.expect(t, .Gate_Opened in game.events, "the first gate should open")
		testing.expect(t, has_line_of_sight(&game.maze, cell_center(TUTORIAL_SPAWN_CELL), lights[0].center), "the first gate should be gone")

		game.player.position = lights[0].center
		for _ in 0 ..< 3 do update_tutorial(&game, 0.5)
		testing.expect_value(t, game.tutorial.step, Tutorial_Step.Darkness)

		game.player.position = {2.5 * MAZE_CELL, 0.3 * MAZE_CELL} // a dark corner of the same section
		testing.expect(t, !is_lit(&game, game.player.position), "the corner should be dark")
		for _ in 0 ..< 4 do update_tutorial(&game, 0.5)
		testing.expect_value(t, game.tutorial.step, Tutorial_Step.Shard)

		game.player.position = game.shards[0].position
		collect_shards(&game)
		update_tutorial(&game, TEST_DT)
		testing.expect_value(t, game.tutorial.step, Tutorial_Step.Dash)

		game.events = {}
		update_tutorial(&game, TEST_DT)
		testing.expect_value(t, game.tutorial.step, Tutorial_Step.Dash) // waits for a dash
		game.events = {.Dash}
		update_tutorial(&game, TEST_DT)
		testing.expect_value(t, game.tutorial.step, Tutorial_Step.Sneak)

		game.player.position = {f32(TUTORIAL_SNEAK_PAST_COL) * MAZE_CELL + 30, 1.5 * MAZE_CELL}
		update_tutorial(&game, TEST_DT)
		testing.expect_value(t, game.tutorial.step, Tutorial_Step.Shade)

		game.shades[0].health = 0
		update_tutorial(&game, TEST_DT)
		testing.expect_value(t, game.tutorial.step, Tutorial_Step.Exit)
		testing.expect(t, is_exit_open(&game), "the exit should be open")
		exit_cell := cell_of(&game.maze, {game.exit.x, game.exit.y + game.exit.height / 2})
		testing.expect(t, maze_distances(&game.maze, TUTORIAL_SPAWN_CELL)[exit_cell.y][exit_cell.x] > 0, "every gate should be open")

		game.player.position = {game.exit.x + game.exit.width / 2, game.exit.y + game.exit.height / 2}
		update_tutorial(&game, TEST_DT)
		testing.expect_value(t, game.room, 1)
		testing.expect_value(t, game.state, Game_State.Playing)
		testing.expect(t, game.progress.tutorial_done, "the tutorial should be remembered")
		testing.expect(t, game.progress_changed, "the progress should be saved")
		testing.expect_value(t, game.run_time, f32(0))
	}

	// Standing in the light only brings health down to the floor, never to a
	// death, and the run's clock does not run during the tutorial.
	@(test)
	test_tutorial_cannot_be_lost :: proc(t: ^testing.T) {
		game: Game
		start_tutorial(&game)
		game.tutorial.step = .Light
		build_tutorial_walls(&game)
		lights := TUTORIAL_LIGHTS
		game.player.position = lights[0].center
		for _ in 0 ..< 10 do update_game(&game, nil, nil, 1)
		testing.expect_value(t, game.state, Game_State.Playing)
		testing.expect_value(t, game.health, f32(TUTORIAL_MIN_HEALTH))
		testing.expect_value(t, game.run_time, f32(0))
		testing.expect_value(t, game.deaths, 0)
	}

	// Skipping leaves at once from any step, starts room 1, and counts as
	// done so Start run goes straight to room 1 next time.
	@(test)
	test_skip_tutorial :: proc(t: ^testing.T) {
		// A player who has already reached room 1 before, so reaching it again
		// is not what saves the progress.
		game: Game
		game.progress.best_room = ROOMS_PER_RUN
		start_tutorial(&game)
		game.tutorial.step = .Shard
		game.input.pressed = {.Skip_Tutorial}
		update_game(&game, nil, nil, TEST_DT)
		testing.expect_value(t, game.room, 1)
		testing.expect_value(t, game.state, Game_State.Playing)
		testing.expect(t, game.progress.tutorial_done, "a skipped tutorial counts as done")
		testing.expect(t, game.progress_changed, "the progress should be saved")
		testing.expect_value(t, game.run_time, f32(0))

		// Outside the tutorial the key does nothing.
		room := game.room
		game.input.pressed = {.Skip_Tutorial}
		update_game(&game, nil, nil, TEST_DT)
		testing.expect_value(t, game.room, room)
	}
}
