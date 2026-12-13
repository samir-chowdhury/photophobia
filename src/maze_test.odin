package main

@(require) import "core:math"
@(require) import "core:testing"
@(require) import rl "vendor:raylib"

when ODIN_TEST {
	// One wall down the middle of an open floor, from the top to just above
	// the bottom, leaving a gap to go round.
	test_wall_floor :: proc() -> (maze: Maze) {
		open_maze(&maze, 6, 4)
		build_walls(&maze, {{328, 0, 16, 336}})
		return
	}

	@(test)
	test_walls_stop_walking_and_dashing :: proc(t: ^testing.T) {
		maze := test_wall_floor()
		half := f32(PLAYER_SIZE / 2)

		walker := rl.Vector2{200, 100}
		blocked := move_box(&maze, &walker, {300, 0}, half)
		testing.expect(t, blocked, "the wall should block")
		testing.expect_value(t, walker.x, f32(328) - half)

		// A dash covers a lot of ground in one frame, but still stops at the wall.
		stats := default_run_stats()
		player := new_player({200, 100}, DASH_CHARGES_MAX)
		try_start_dash(&player, {1, 0})
		for is_dashing(player) do update_dash_movement(&player, stats, 1.0 / 20, &maze)
		testing.expect(t, player.position.x <= 328 - half, "dashed through the wall")

		// Moving diagonally into the wall slides along it.
		slider := rl.Vector2{300, 100}
		move_box(&maze, &slider, {40, 40}, half)
		testing.expect_value(t, slider.y, f32(140))
	}

	@(test)
	test_line_of_sight :: proc(t: ^testing.T) {
		maze := test_wall_floor()
		testing.expect(t, !has_line_of_sight(&maze, {200, 100}, {500, 100}), "seen through the wall")
		testing.expect(t, has_line_of_sight(&maze, {200, 400}, {500, 400}), "the gap should be clear")
		testing.expect(t, has_line_of_sight(&maze, {100, 100}, {300, 300}), "same side should be clear")
	}

	// With the wall in the way, the route goes down to the gap and round.
	@(test)
	test_paths_go_round_walls :: proc(t: ^testing.T) {
		maze := test_wall_floor()
		from := rl.Vector2{200, 100}
		to := rl.Vector2{500, 100}
		testing.expect(t, !is_passage_open(&maze, {2, 0}, {3, 0}), "the wall should close the passage")
		position := from
		for _ in 0 ..< 600 {
			waypoint := next_waypoint(&maze, position, to, ENEMY_HALF_SIZE)
			move_through_maze(&maze, &position, waypoint, 4, ENEMY_HALF_SIZE)
		}
		testing.expectf(t, rl.Vector2Distance(position, to) < 1, "ended at %v", position)
	}

	// Carved mazes are connected, keep their outer walls, and get loops.
	@(test)
	test_carved_maze :: proc(t: ^testing.T) {
		for _ in 0 ..< 50 {
			maze: Maze
			carve_maze(&maze, 11, 6)
			build_walls(&maze)
			open_passages := 0
			distances := maze_distances(&maze, {0, 0})
			for r in 0 ..< maze.rows {
				for c in 0 ..< maze.cols {
					testing.expect(t, distances[r][c] >= 0, "unreachable cell")
					if maze.open_east[r][c] do open_passages += 1
					if maze.open_south[r][c] do open_passages += 1
				}
			}
			// A perfect maze has exactly cells - 1 passages.
			testing.expect_value(t, open_passages, 11 * 6 - 1)
			testing.expect(t, rect_hits_wall(&maze, {-4, 300, 2, 2}), "no left outer wall")
		}
	}

	// Walls block light: a point behind the wall is dark, the same distance
	// away through the gap is lit, and lanterns follow the same rule.
	@(test)
	test_walls_block_light :: proc(t: ^testing.T) {
		maze := test_wall_floor()
		lights := []Light_Zone{{center = {200, 100}, radius = 300}}
		testing.expect(t, is_in_light({250, 300}, lights, &maze), "same side should be lit")
		testing.expect(t, !is_in_light({400, 100}, lights, &maze), "lit through the wall")
		testing.expect(t, is_in_light({400, 100}, lights), "with no maze nothing blocks the light")

		below := []Light_Zone{{center = {200, 400}, radius = 300}}
		testing.expect(t, is_in_light({450, 400}, below, &maze), "the gap should let light through")

		enemies := []Enemy{{position = {300, 100}}}
		testing.expect(t, is_in_enemy_light({310, 100}, enemies, &maze), "next to the lantern should be lit")
		testing.expect(t, !is_in_enemy_light({360, 100}, enemies, &maze), "lantern lit through the wall")
	}

	// The rays that shape a light stop at the first wall.
	@(test)
	test_light_rays_stop_at_walls :: proc(t: ^testing.T) {
		maze := test_wall_floor()
		walls := maze.walls[:maze.wall_count]
		testing.expect_value(t, cast_ray({200, 100}, {1, 0}, 500, walls), f32(128))
		testing.expect_value(t, cast_ray({200, 400}, {1, 0}, 200, walls), f32(200)) // through the gap, full length
		shape := light_shape(&maze, {200, 100}, 300)
		testing.expect_value(t, shape_reach_at(&shape, 0), f32(128))
		testing.expect(t, shape_reach_at(&shape, math.PI / 2) > 200, "the way down should be open")
	}

	@(test)
	test_segment_hits_rect :: proc(t: ^testing.T) {
		box := rl.Rectangle{10, 10, 10, 10}
		testing.expect(t, segment_hits_rect({0, 15}, {30, 15}, box), "straight through")
		testing.expect(t, !segment_hits_rect({0, 0}, {30, 5}, box), "passes above")
		testing.expect(t, !segment_hits_rect({0, 15}, {5, 15}, box), "stops short")
		testing.expect(t, segment_hits_rect({15, 0}, {15, 30}, box), "vertical")
		testing.expect(t, segment_hits_rect({0, 0}, {30, 30}, box), "diagonal")
	}
}
