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

		// Moving finishes it and brings up the shard hint.
		game.player.position.x += HINT_MOVE_DISTANCE + 1
		test_hint_frames(&hints, &game, 30)
		testing.expect_value(t, hints.status[.Move], Hint_Status.Done)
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

		// Clearing room 1 ends the tutorial; hints fade and never return.
		game.state = .Choosing_Upgrade
		test_hint_frames(&hints, &game, 30)
		testing.expect(t, hints.tutorial_done, "tutorial not marked done")
		testing.expect_value(t, hints.alpha, f32(0))
		start_run(&game)
		test_hint_frames(&hints, &game, 30)
		testing.expect_value(t, hints.shown, Hint.None)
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
	test_dying_in_room_1_keeps_learned_hints :: proc(t: ^testing.T) {
		game := test_game_in_room(1)
		hints: Hints
		test_hint_frames(&hints, &game, 2)
		game.player.position.x += HINT_MOVE_DISTANCE + 1
		game.shards_collected = SHARDS_PER_ROOM
		test_hint_frames(&hints, &game, 30)
		testing.expect_value(t, hints.shown, Hint.Exit)

		// A new run in room 1: movement stays learned, and the exit hint goes
		// away because no shards are collected yet.
		start_run(&game)
		test_hint_frames(&hints, &game, 30)
		testing.expect_value(t, hints.status[.Move], Hint_Status.Done)
		testing.expect_value(t, hints.status[.Exit], Hint_Status.Waiting)
		testing.expect(t, hints.shown != .Exit, "exit hint shown with no shards")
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

	// The hint box sits under the player, flips above them near the bottom of
	// the screen, and always stays on screen and off the HUD.
	@(test)
	test_hint_box_follows_the_player :: proc(t: ^testing.T) {
		size := rl.Vector2{500, 46}
		on_screen :: proc(box: rl.Rectangle) -> bool {
			return box.x >= 0 && box.y >= 0 && box.x + box.width <= WINDOW_WIDTH && box.y + box.height <= WINDOW_HEIGHT
		}

		middle := rl.Vector2{640, 360}
		box := hint_box_rect(middle, size)
		testing.expect(t, box.y > middle.y, "the box should be under the player")
		testing.expect_value(t, box.x + box.width / 2, middle.x)

		bottom := rl.Vector2{640, WINDOW_HEIGHT - 20}
		box = hint_box_rect(bottom, size)
		testing.expect(t, box.y + box.height < bottom.y, "near the bottom the box should be above the player")

		for corner in ([4]rl.Vector2{{5, 5}, {WINDOW_WIDTH - 5, 5}, {5, WINDOW_HEIGHT - 5}, {WINDOW_WIDTH - 5, WINDOW_HEIGHT - 5}}) {
			box = hint_box_rect(corner, size)
			testing.expect(t, on_screen(box), "the box went off screen")
			testing.expect(t, !rl.CheckCollisionRecs(box, HUD_AREA), "the box covers the HUD")
		}
	}
}
