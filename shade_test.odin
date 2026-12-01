package main

@(require) import "core:testing"
@(require) import rl "vendor:raylib"

when ODIN_TEST {
	// One shade, no lights and no lantern bearers, with the player facing right.
	test_one_shade :: proc(game: ^Game, shade_pos, player_pos: rl.Vector2) {
		start_run(game)
		test_open_floor(game)
		game.light_zone_count = 0
		game.enemy_count = 0
		game.player.position = player_pos
		game.shade_count = 1
		game.shades[0] = Shade{position = shade_pos, health = SHADE_HEALTH, wander_target = shade_pos}
	}

	@(test)
	test_shades_spawn_in_darkness_away_from_player :: proc(t: ^testing.T) {
		for room in 1 ..= ROOMS_PER_RUN {
			for _ in 0 ..< 40 {
				game := test_game_in_room(room)
				testing.expect_value(t, game.shade_count, shades_for_room(room))
				for shade in game.shades[:game.shade_count] {
					testing.expect(t, !is_lit(&game, shade.position), "shade starts in light")
					testing.expect(t, rl.Vector2Distance(shade.position, game.player.position) >= SHADE_SPAWN_CLEARANCE, "shade starts too close")
				}
			}
		}
	}

	@(test)
	test_shades_never_enter_light :: proc(t: ^testing.T) {
		// The player hides in a light; the shade hunts from the dark next to it.
		game: Game
		test_one_shade(&game, {500, 360}, {700, 360})
		game.light_zone_count = 1
		game.light_zones[0] = Light_Zone{center = {700, 360}, radius = 120}
		for _ in 0 ..< 300 {
			update_shades(&game, TEST_DT)
			testing.expect(t, !is_lit(&game, game.shades[0].position), "shade stepped into light")
		}
		testing.expect(t, game.shades[0].hunting, "shade should hunt the nearby player")
		testing.expect_value(t, game.composure, game.stats.composure_max)
	}

	@(test)
	test_shade_touch_hurts_once_and_dash_passes_through :: proc(t: ^testing.T) {
		game: Game
		test_one_shade(&game, {600, 360}, {600, 360})
		update_shades(&game, TEST_DT)
		testing.expect_value(t, game.composure, game.stats.composure_max - SHADE_DAMAGE)
		testing.expect(t, .Player_Hurt in game.events, "no hurt event")

		// Still overlapping, but the player cannot be hurt again so soon.
		game.shades[0].position = game.player.position
		game.shades[0].stun_time = 0
		update_shades(&game, TEST_DT)
		testing.expect_value(t, game.composure, game.stats.composure_max - SHADE_DAMAGE)

		test_one_shade(&game, {600, 360}, {600, 360})
		try_start_dash(&game.player, {1, 0})
		update_shades(&game, TEST_DT)
		testing.expect_value(t, game.composure, game.stats.composure_max)
	}

	@(test)
	test_swing_hits_only_in_front :: proc(t: ^testing.T) {
		game: Game
		test_one_shade(&game, {650, 360}, {600, 360})
		testing.expect(t, try_start_attack(&game.player, {1, 0}), "first swing should start")
		strike_shades(&game)
		testing.expect_value(t, game.shades[0].health, SHADE_HEALTH - ATTACK_DAMAGE)
		testing.expect(t, .Shade_Hit in game.events, "no hit event")

		// Swinging the other way misses.
		test_one_shade(&game, {650, 360}, {600, 360})
		try_start_attack(&game.player, {-1, 0})
		strike_shades(&game)
		testing.expect_value(t, game.shades[0].health, SHADE_HEALTH)

		// Out of reach misses.
		test_one_shade(&game, {600 + ATTACK_RANGE + SHADE_RADIUS + 5, 360}, {600, 360})
		try_start_attack(&game.player, {1, 0})
		strike_shades(&game)
		testing.expect_value(t, game.shades[0].health, SHADE_HEALTH)
	}

	@(test)
	test_swing_cooldown :: proc(t: ^testing.T) {
		game: Game
		test_one_shade(&game, {650, 360}, {600, 360})
		testing.expect(t, try_start_attack(&game.player, {1, 0}), "first swing should start")
		testing.expect(t, !try_start_attack(&game.player, {1, 0}), "second swing came too soon")
		for game.player.attack_cooldown > 0 do cool_down_attack(&game.player, TEST_DT)
		testing.expect(t, !is_attacking(game.player), "the animation outlasted the cooldown")
		testing.expect(t, try_start_attack(&game.player, {1, 0}), "swing should be ready again")
	}

	@(test)
	test_striking_down_a_shade_restores_composure :: proc(t: ^testing.T) {
		game: Game
		test_one_shade(&game, {650, 360}, {600, 360})
		game.composure = 50
		for _ in 0 ..< SHADE_HEALTH {
			game.shades[0].position = {650, 360} // undo the knockback
			game.player.attack_cooldown = 0
			try_start_attack(&game.player, {1, 0})
			strike_shades(&game)
		}
		testing.expect(t, !is_shade_alive(game.shades[0]), "shade should be struck down")
		testing.expect(t, .Shade_Killed in game.events, "no kill event")
		testing.expect_value(t, game.composure, 50 + SHADE_LIFESTEAL)

		// Lifesteal never goes over the maximum, and Devour adds 50%.
		apply_upgrade(&game, .Devour)
		testing.expect_value(t, game.stats.lifesteal, SHADE_LIFESTEAL * 1.5)
		game.composure = game.stats.composure_max - 1
		game.shades[0] = Shade{position = {650, 360}, health = 1}
		game.player.attack_cooldown = 0
		try_start_attack(&game.player, {1, 0})
		strike_shades(&game)
		testing.expect_value(t, game.composure, game.stats.composure_max)
	}
}
