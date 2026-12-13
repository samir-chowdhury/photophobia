package main

@(require) import "core:testing"
@(require) import rl "vendor:raylib"

when ODIN_TEST {
	// Two shades with one strike left each, side by side in front of the player.
	test_two_weak_shades :: proc(game: ^Game) {
		test_one_shade(game, {650, 360}, {600, 360})
		game.shade_count = 2
		game.shades[0].health = 1
		game.shades[1] = Shade{position = {650, 380}, health = 1}
	}

	@(test)
	test_only_the_last_shade_starts_the_finisher :: proc(t: ^testing.T) {
		game: Game
		test_two_weak_shades(&game)
		game.shades[1].health = 2 // survives the first strike
		try_start_attack(&game.player, {1, 0})
		strike_shades(&game)
		testing.expect(t, .Shade_Killed in game.events, "the first shade should fall")
		testing.expect(t, .Last_Shade_Killed not_in game.events, "one shade is still standing")
		testing.expect_value(t, game.finisher.time_left, f32(0))

		game.events = {}
		game.shades[1].position = {650, 380}
		game.player.attack_cooldown = 0
		try_start_attack(&game.player, {1, 0})
		strike_shades(&game)
		testing.expect(t, .Last_Shade_Killed in game.events, "the last shade should start the finisher")
		testing.expect_value(t, game.finisher.time_left, f32(FINISHER_TIME))
		testing.expect_value(t, game.finisher.focus, rl.Vector2{625, 370})
	}

	// Striking both down in one swing counts as the last shade too.
	@(test)
	test_double_kill_starts_the_finisher :: proc(t: ^testing.T) {
		game: Game
		test_two_weak_shades(&game)
		try_start_attack(&game.player, {1, 0})
		strike_shades(&game)
		testing.expect(t, .Last_Shade_Killed in game.events, "no finisher")
	}

	@(test)
	test_finisher_slows_time_then_recovers :: proc(t: ^testing.T) {
		game: Game
		test_one_shade(&game, {650, 360}, {600, 360})
		testing.expect_value(t, game_time_scale(&game), f32(1))
		start_finisher(&game, {650, 360})
		testing.expect_value(t, game_time_scale(&game), f32(1)) // eases in from normal speed

		// Halfway through it is fully slowed and zoomed.
		update_finisher(&game.finisher, FINISHER_TIME / 2)
		testing.expect_value(t, game_time_scale(&game), f32(FINISHER_SLOWEST))
		testing.expect_value(t, room_camera(&game).zoom, f32(FINISHER_ZOOM))

		// It runs on real time, so it ends after FINISHER_TIME however slow the game is.
		update_finisher(&game.finisher, FINISHER_TIME / 2)
		testing.expect_value(t, game_time_scale(&game), f32(1))
		testing.expect_value(t, room_camera(&game).zoom, f32(1))
	}

	// The finishing swing zooms in first: the shade is still standing while the
	// camera closes in, the blade holds short of it, and then it lands.
	@(test)
	test_finishing_strike_lands_after_the_zoom :: proc(t: ^testing.T) {
		game: Game
		test_one_shade(&game, {650, 360}, {600, 360})
		game.shades[0].health = 1
		try_start_attack(&game.player, {1, 0})
		testing.expect(t, try_start_finishing_strike(&game), "this swing should be a finishing strike")
		testing.expect(t, is_shade_alive(game.shades[0]), "the strike landed straight away")
		testing.expect(t, game.finisher.time_left > 0, "the zoom should already be starting")

		elapsed: f32 = 0
		for frame := 0; is_shade_alive(game.shades[0]) && frame < 300; frame += 1 {
			game.events = {}
			update_finisher(&game.finisher, TEST_DT)
			elapsed += TEST_DT
			cool_down_attack(&game.player, TEST_DT * game_time_scale(&game))
			update_finishing_strike(&game)
			if elapsed < FINISHER_IN_TIME {
				sweep, _ := blade_swing_progress(game.player)
				testing.expect(t, sweep < game.finisher.impact_sweep, "the blade passed the shade before the zoom finished")
			}
		}
		testing.expect(t, !is_shade_alive(game.shades[0]), "the strike never landed")
		testing.expect(t, elapsed >= FINISHER_IN_TIME, "the strike landed before the zoom finished")
		testing.expect(t, .Last_Shade_Killed in game.events, "no last kill event")
		testing.expect(t, game.finisher.time_left > 0, "the moment should still be playing")
	}

	// A swing that leaves a shade standing is an ordinary swing.
	@(test)
	test_ordinary_swing_is_not_a_finisher :: proc(t: ^testing.T) {
		game: Game
		test_two_weak_shades(&game)
		game.shades[1].position = {200, 360} // behind the player
		try_start_attack(&game.player, {1, 0})
		testing.expect(t, !try_start_finishing_strike(&game), "a shade is out of reach")
		testing.expect_value(t, game.finisher.time_left, f32(0))
	}

	@(test)
	test_new_room_clears_the_finisher :: proc(t: ^testing.T) {
		game := test_game_in_room(1)
		start_finisher(&game, {100, 100})
		game.room = 2
		generate_room(&game)
		testing.expect_value(t, finisher_strength(game.finisher), f32(0))
	}
}
