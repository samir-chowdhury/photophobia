package main

@(require) import "core:testing"
@(require) import rl "vendor:raylib"

when ODIN_TEST {
	// One enemy and no room lights, so only its own lantern can light the player.
	test_one_enemy :: proc(game: ^Game, enemy_pos, player_pos: rl.Vector2, state := Enemy_State.Wander) {
		start_run(game)
		game.light_zone_count = 0
		game.player.position = player_pos
		game.enemy_count = 1
		game.enemies[0] = Enemy{position = enemy_pos, state = state, wander_target = enemy_pos}
	}

	@(test)
	test_enemy_counts_and_spawn_distance :: proc(t: ^testing.T) {
		expected := [BOSS_ROOM - 1]int{1, 1, 2, 2}
		for room in 1 ..< BOSS_ROOM {
			for _ in 0 ..< 200 {
				game := test_game_in_room(room)
				testing.expect_value(t, game.enemy_count, expected[room - 1])
				for e in game.enemies[:game.enemy_count] {
					testing.expect(t, rl.Vector2Distance(e.position, game.player.position) >= ENEMY_SPAWN_CLEARANCE, "enemy starts too close")
				}
			}
		}
	}

	@(test)
	test_enemy_sees_only_lit_player_in_range :: proc(t: ^testing.T) {
		game: Game
		test_one_enemy(&game, {600, 360}, {800, 360}) // in range, in darkness
		update_enemies(&game, TEST_DT)
		testing.expect_value(t, game.enemies[0].state, Enemy_State.Wander)

		test_one_enemy(&game, {600, 360}, {800, 360}) // in range, lit
		game.light_zone_count = 1
		game.light_zones[0] = Light_Zone{center = {800, 360}, radius = 100}
		update_enemies(&game, TEST_DT)
		testing.expect_value(t, game.enemies[0].state, Enemy_State.Chase)

		test_one_enemy(&game, {100, 100}, {1200, 650}) // lit, out of range
		game.light_zone_count = 1
		game.light_zones[0] = Light_Zone{center = {1200, 650}, radius = 100}
		update_enemies(&game, TEST_DT)
		testing.expect_value(t, game.enemies[0].state, Enemy_State.Wander)
	}

	@(test)
	test_chaser_gives_up_after_lose_time :: proc(t: ^testing.T) {
		game: Game
		test_one_enemy(&game, {100, 360}, {1200, 360}, .Chase)
		frames := 0
		for game.enemies[0].state == .Chase && frames < 600 {
			update_enemies(&game, TEST_DT)
			frames += 1
		}
		seconds := f32(frames) * TEST_DT
		testing.expectf(t, seconds >= ENEMY_LOSE_TIME && seconds < ENEMY_LOSE_TIME + 2 * TEST_DT, "gave up after %v s", seconds)
	}

	@(test)
	test_player_can_outrun_chaser :: proc(t: ^testing.T) {
		game: Game
		test_one_enemy(&game, {300, 360}, {300 + ENEMY_LIGHT_RADIUS - 5, 360}, .Chase)
		for _ in 0 ..< 240 {
			game.player.position.x = min(game.player.position.x + PLAYER_SPEED * TEST_DT, WINDOW_WIDTH - 20)
			update_enemies(&game, TEST_DT)
		}
		testing.expect(t, !is_lit(&game, game.player.position), "still in the lantern light")
		testing.expect_value(t, game.enemies[0].state, Enemy_State.Wander)
	}

	@(test)
	test_move_towards_does_not_overshoot :: proc(t: ^testing.T) {
		p := rl.Vector2{0, 0}
		move_towards(&p, {3, 4}, 10)
		testing.expect_value(t, p, rl.Vector2{3, 4})
		p = {0, 0}
		move_towards(&p, {30, 40}, 5)
		testing.expect_value(t, p, rl.Vector2{3, 4})
	}
}
