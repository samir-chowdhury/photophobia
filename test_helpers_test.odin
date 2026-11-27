package main

// Tests live next to the code because they need the game's internal procedures,
// which only code in the same package can reach. Odin compiles every file in
// the folder into the game, so each test file wraps its contents in
// `when ODIN_TEST`, which is only true under `odin test .`. The imports are
// marked @(require) so the strict checks accept them in a normal build, where
// the code using them is left out.
//
// Run all tests with:  odin test .

@(require) import "core:testing"

when ODIN_TEST {
	TEST_DT :: f32(1.0 / 60) // one frame at 60 FPS

	// A game in progress in the given room, generated like a real one.
	test_game_in_room :: proc(room: int) -> Game {
		game: Game
		start_run(&game)
		game.room = room
		generate_room(&game)
		return game
	}

	@(test)
	test_helpers_build_a_room :: proc(t: ^testing.T) {
		game := test_game_in_room(2)
		testing.expect_value(t, game.state, Game_State.Playing)
		testing.expect_value(t, game.room, 2)
	}
}
