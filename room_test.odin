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
				maze := &game.maze
				size := maze_world_size(maze^)
				lights := game.light_zones[:game.light_zone_count]
				target := LIGHTS_IN_FIRST_ROOM + (room - 1) * LIGHTS_ADDED_PER_ROOM
				testing.expect_value(t, game.light_zone_count, target)
				testing.expect(t, !is_lit(&game, game.player.position), "spawn is lit")
				testing.expect(t, !rect_hits_wall(maze, player_rectangle(game.player)), "spawn is inside a wall")
				testing.expect(t, !rl.CheckCollisionPointRec(game.player.position, HIDDEN_BY_HUD), "spawn behind the HUD")

				exit_center := rl.Vector2{game.exit.x + game.exit.width / 2, game.exit.y + game.exit.height / 2}
				testing.expect(t, !is_in_light(exit_center, lights, maze), "exit is lit")
				testing.expect(t, !rect_hits_wall(maze, game.exit), "exit is inside a wall")

				// Every cell can be walked to, so every shard and the exit can be reached.
				distances := maze_distances(maze, cell_of(maze, game.player.position))
				for r in 0 ..< maze.rows {
					for c in 0 ..< maze.cols {
						testing.expect(t, distances[r][c] >= 0, "a cell cannot be reached")
					}
				}
				for shard in game.shards {
					p := shard.position
					testing.expect(t, p.x > 0 && p.x < size.x && p.y > 0 && p.y < size.y, "shard outside the maze")
					testing.expect(t, is_in_light(p, lights, maze), "shard in darkness")
					testing.expect(t, !rect_hits_wall(maze, box_around(p, SHARD_RADIUS)), "shard inside a wall")
					testing.expect(t, !rl.CheckCollisionCircleRec(p, SHARD_RADIUS, HIDDEN_BY_HUD), "shard behind the HUD")
				}
			}
		}
	}

	// Each room is bigger than the one before, and the first fits the window
	// exactly, so its camera never moves.
	@(test)
	test_rooms_grow :: proc(t: ^testing.T) {
		previous: rl.Vector2
		for room in 1 ..< BOSS_ROOM {
			game := test_game_in_room(room)
			size := maze_world_size(game.maze)
			testing.expect(t, size.x > previous.x && size.y > previous.y, "room did not grow")
			previous = size
		}
		game := test_game_in_room(1)
		start := room_camera(&game).target
		game.player.position = {50, 50}
		testing.expect_value(t, room_camera(&game).target, start)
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
