package main

@(require) import "core:testing"
@(require) import rl "vendor:raylib"

when ODIN_TEST {
	// Runs `frames` frames of hint updates without moving the game.
	test_hint_frames :: proc(hints: ^Hints, game: ^Game, frames: int) {
		for _ in 0 ..< frames do update_hints(hints, game, TEST_DT)
	}

	@(test)
	test_hints_follow_the_tutorial :: proc(t: ^testing.T) {
		game := test_game_in_room(1)
		hints: Hints

		// Room 1 opens with the movement hint, faded in.
		test_hint_frames(&hints, &game, 30)
		testing.expect_value(t, hints.shown, Hint.Move)
		testing.expect_value(t, hints.alpha, f32(1))

		// Moving finishes it and brings up the dash hint.
		game.player.position.x += HINT_MOVE_DISTANCE + 1
		test_hint_frames(&hints, &game, 30)
		testing.expect_value(t, hints.status[.Move], Hint_Status.Done)
		testing.expect_value(t, hints.shown, Hint.Dash)

		// Dashing finishes it and brings up the shard hint.
		game.events = {.Dash}
		update_hints(&hints, &game, TEST_DT)
		game.events = {}
		test_hint_frames(&hints, &game, 30)
		testing.expect_value(t, hints.status[.Dash], Hint_Status.Done)
		testing.expect_value(t, hints.shown, Hint.Shards)

		// Stepping into light shows the light hint over it for a few seconds.
		game.player.position = game.light_zones[0].center
		test_hint_frames(&hints, &game, 30)
		testing.expect_value(t, hints.shown, Hint.Light)
		test_hint_frames(&hints, &game, int(HINT_TIMED_SECONDS * 60))
		testing.expect_value(t, hints.status[.Light], Hint_Status.Done)
		testing.expect_value(t, hints.shown, Hint.Shards)

		// Collecting the first shard finishes the shard hint.
		game.shards_collected = 1
		test_hint_frames(&hints, &game, 30)
		testing.expect_value(t, hints.status[.Shards], Hint_Status.Done)
		testing.expect_value(t, hints.shown, Hint.None)

		// Collecting every shard brings up the exit hint.
		game.shards_collected = SHARDS_PER_ROOM
		test_hint_frames(&hints, &game, 30)
		testing.expect_value(t, hints.status[.Shards], Hint_Status.Done)
		testing.expect_value(t, hints.shown, Hint.Exit)

		// Clearing room 1 ends the tutorial for this run: the hints fade.
		game.state = .Choosing_Upgrade
		test_hint_frames(&hints, &game, 30)
		testing.expect_value(t, hints.alpha, f32(0))
		testing.expect_value(t, hints.shown, Hint.None)
	}

	// Each time room 1 starts again, from a new run or a retry after dying
	// there, the tutorial starts over from the movement hint.
	@(test)
	test_hints_start_over_each_time_room_1_starts :: proc(t: ^testing.T) {
		test_learn_everything :: proc(hints: ^Hints, game: ^Game) {
			test_hint_frames(hints, game, 2)
			game.player.position.x += HINT_MOVE_DISTANCE + 1
			test_hint_frames(hints, game, 2)
			game.events = {.Dash}
			update_hints(hints, game, TEST_DT)
			game.events = {}
			game.shards_collected = 1
			test_hint_frames(hints, game, 30)
		}
		// Back to room 1 by way of `state`, as the game does.
		test_back_to_room_1 :: proc(hints: ^Hints, game: ^Game, state: Game_State, retry: bool) {
			game.state = state
			test_hint_frames(hints, game, 2)
			if retry do retry_room(game)
			else do start_run(game)
			test_hint_frames(hints, game, 30)
		}

		game := test_game_in_room(1)
		hints: Hints
		test_learn_everything(&hints, &game)
		testing.expect_value(t, hints.status[.Move], Hint_Status.Done)

		test_back_to_room_1(&hints, &game, .Game_Over, retry = true)
		testing.expect_value(t, hints.status[.Move], Hint_Status.Active)
		testing.expect_value(t, hints.shown, Hint.Move)

		test_learn_everything(&hints, &game)
		test_back_to_room_1(&hints, &game, .Title, retry = false)
		testing.expect_value(t, hints.shown, Hint.Move)

		// After clearing room 1 and moving on, a new run brings the hints back.
		test_learn_everything(&hints, &game)
		game.room = 2
		generate_room(&game)
		test_hint_frames(&hints, &game, 30)
		testing.expect_value(t, hints.shown, Hint.None)
		test_back_to_room_1(&hints, &game, .Game_Over, retry = false)
		testing.expect_value(t, hints.shown, Hint.Move)

		// Pausing and resuming does not start them over.
		game.player.position.x += HINT_MOVE_DISTANCE + 1
		test_hint_frames(&hints, &game, 2)
		game.state = .Paused
		test_hint_frames(&hints, &game, 2)
		game.state = .Playing
		test_hint_frames(&hints, &game, 2)
		testing.expect_value(t, hints.status[.Move], Hint_Status.Done)
	}

	@(test)
	test_spotted_hint_takes_priority :: proc(t: ^testing.T) {
		game := test_game_in_room(1)
		hints: Hints
		test_hint_frames(&hints, &game, 30)
		game.events = {.Enemy_Spotted}
		update_hints(&hints, &game, TEST_DT)
		game.events = {}
		test_hint_frames(&hints, &game, 30)
		testing.expect_value(t, hints.shown, Hint.Spotted)
	}

	@(test)
	test_hints_only_in_room_1_and_freeze_when_paused :: proc(t: ^testing.T) {
		game := test_game_in_room(2)
		hints: Hints
		test_hint_frames(&hints, &game, 30)
		testing.expect_value(t, hints.shown, Hint.None)

		game = test_game_in_room(1)
		test_hint_frames(&hints, &game, 30)
		game.state = .Paused
		before := hints
		test_hint_frames(&hints, &game, 120)
		testing.expect_value(t, hints, before)
	}

	// A player who never dashes still moves on to the shard hint.
	@(test)
	test_dash_hint_times_out :: proc(t: ^testing.T) {
		game := test_game_in_room(1)
		hints: Hints
		test_hint_frames(&hints, &game, 2)
		game.player.position.x += HINT_MOVE_DISTANCE + 1
		test_hint_frames(&hints, &game, 30)
		testing.expect_value(t, hints.shown, Hint.Dash)
		test_hint_frames(&hints, &game, int(HINT_DASH_SECONDS * 60) + 30)
		testing.expect_value(t, hints.status[.Dash], Hint_Status.Done)
		testing.expect_value(t, hints.shown, Hint.Shards)
	}
}
