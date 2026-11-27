package main

@(require) import "core:testing"
@(require) import rl "vendor:raylib"

when ODIN_TEST {
	ROOM_TEST_TRIALS :: 500 // rooms generated per room number

	@(test)
	test_rooms_are_fair :: proc(t: ^testing.T) {
		for room in 1 ..< BOSS_ROOM {
			for _ in 0 ..< ROOM_TEST_TRIALS {
				game := test_game_in_room(room)
				lights := game.light_zones[:game.light_zone_count]

				target := LIGHTS_IN_FIRST_ROOM + (room - 1) * LIGHTS_ADDED_PER_ROOM
				testing.expect_value(t, game.light_zone_count, target)
				testing.expect(t, !is_lit(&game, game.player.position), "spawn is lit")

				exit_center := rl.Vector2{game.exit.x + game.exit.width / 2, game.exit.y + game.exit.height / 2}
				testing.expect(t, !is_in_light(exit_center, lights), "exit is lit")

				for shard in game.shards {
					p := shard.position
					testing.expect(t, p.x > 0 && p.x < WINDOW_WIDTH && p.y > 0 && p.y < WINDOW_HEIGHT, "shard off screen")
					testing.expect(t, is_in_light(p, lights), "shard in darkness")
					testing.expect(t, !rl.CheckCollisionCircleRec(p, SHARD_RADIUS, HUD_AREA), "shard behind the HUD")
				}
			}
		}
	}

	// A light tucked entirely into the HUD corner forces the fallback, which
	// must still land clear of the HUD (a circle exactly touching counts as
	// overlapping, which was a real bug).
	@(test)
	test_shard_fallback_clears_hud :: proc(t: ^testing.T) {
		p := random_shard_position(Light_Zone{center = {100, 50}, radius = 30})
		testing.expect(t, !rl.CheckCollisionCircleRec(p, SHARD_RADIUS, HUD_AREA), "fallback still behind the HUD")
	}

	@(test)
	test_shards_unlock_exit :: proc(t: ^testing.T) {
		game := test_game_in_room(1)
		game.player.position = {game.exit.x + 5, game.exit.y + 5}
		try_exit(&game)
		testing.expect_value(t, game.state, Game_State.Playing) // locked

		for i in 0 ..< SHARDS_PER_ROOM {
			game.player.position = game.shards[i].position
			collect_shards(&game)
		}
		testing.expect_value(t, game.shards_collected, SHARDS_PER_ROOM)
		game.player.position = {game.exit.x + 5, game.exit.y + 5}
		try_exit(&game)
		testing.expect_value(t, game.state, Game_State.Choosing_Upgrade)
	}
}
