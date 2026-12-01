package main

@(require) import "core:testing"
@(require) import rl "vendor:raylib"

when ODIN_TEST {
	// One moth circling one light on an open floor, with the player far away
	// in the dark.
	test_one_moth :: proc(game: ^Game, player_pos: rl.Vector2) {
		start_run(game)
		test_open_floor(game)
		game.enemy_count = 0
		game.shade_count = 0
		game.light_zone_count = 1
		game.light_zones[0] = Light_Zone{center = {300, 360}, radius = 100}
		game.player.position = player_pos
		place_moths(game, 1)
	}

	@(test)
	test_moth_counts :: proc(t: ^testing.T) {
		expected := [ROOMS_PER_RUN]int{0, 1, 2, 0, 1, 2, 3, 0, 2, 3, 4, 0}
		for room in 1 ..= ROOMS_PER_RUN {
			game := test_game_in_room(room)
			testing.expect_value(t, game.moth_count, expected[room - 1])
			for moth in game.moths[:game.moth_count] {
				testing.expect(t, is_in_light(moth.position, game.light_zones[:game.light_zone_count], &game.maze), "moth starts outside its light")
			}
		}
	}

	// In darkness the player is ignored: the moth keeps circling inside its light.
	@(test)
	test_moth_circles_its_light :: proc(t: ^testing.T) {
		game: Game
		test_one_moth(&game, {1000, 600})
		for _ in 0 ..< 300 {
			update_moths(&game, TEST_DT)
			testing.expect(t, !game.moths[0].diving, "dove at a player in darkness")
			testing.expect(t, rl.CheckCollisionPointCircle(game.moths[0].position, game.light_zones[0].center, game.light_zones[0].radius), "left its light")
		}
	}

	// A lit player in sight draws it out, it hurts once on contact, and when
	// the player goes dark again it flies home.
	@(test)
	test_moth_dives_at_a_lit_player :: proc(t: ^testing.T) {
		game: Game
		test_one_moth(&game, {600, 360})
		game.light_zone_count = 2
		game.light_zones[1] = Light_Zone{center = {600, 360}, radius = 60} // the player stands in another light
		start := rl.Vector2Distance(game.moths[0].position, game.player.position)
		update_moths(&game, TEST_DT)
		testing.expect(t, game.moths[0].diving, "should dive at the lit player")
		testing.expect(t, rl.Vector2Distance(game.moths[0].position, game.player.position) < start, "did not move closer")

		for _ in 0 ..< 240 do update_moths(&game, TEST_DT)
		testing.expect_value(t, game.composure, game.stats.composure_max - MOTH_DAMAGE) // once, thanks to the hurt timer

		game.light_zone_count = 1 // the player's light goes out
		game.player.hurt_time = 100 // ignore any more contact
		for _ in 0 ..< 600 do update_moths(&game, TEST_DT)
		testing.expect(t, !game.moths[0].diving, "still diving at a player in darkness")
		testing.expect(t, rl.CheckCollisionPointCircle(game.moths[0].position, game.light_zones[0].center, game.light_zones[0].radius), "did not fly home")
	}

	@(test)
	test_one_strike_swats_a_moth :: proc(t: ^testing.T) {
		game: Game
		test_one_moth(&game, {600, 360})
		game.moths[0].position = {640, 360}
		try_start_attack(&game.player, {1, 0})
		strike_moths(&game)
		testing.expect(t, !game.moths[0].alive, "the moth should be swatted")
		testing.expect(t, .Moth_Killed in game.events, "no swat event")
	}
}
