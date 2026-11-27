package main

@(require) import "core:math"
@(require) import "core:testing"
@(require) import rl "vendor:raylib"

when ODIN_TEST {
	// A point `dist` pixels from the Beacon at `deg` degrees (raylib's clockwise convention).
	test_at_angle :: proc(deg, dist: f32) -> rl.Vector2 {
		r := math.to_radians(deg)
		return BOSS_CENTER + rl.Vector2{math.cos(r), math.sin(r)} * dist
	}

	@(test)
	test_beam_geometry :: proc(t: ^testing.T) {
		testing.expect(t, is_in_beam(test_at_angle(0, 300), 0), "center line")
		testing.expect(t, is_in_beam(test_at_angle(13, 300), 0), "inside half width")
		testing.expect(t, !is_in_beam(test_at_angle(16, 300), 0), "outside half width")
		testing.expect(t, !is_in_beam(test_at_angle(0, BOSS_BEAM_LENGTH + 5), 0), "beyond length")
		testing.expect(t, is_in_beam(test_at_angle(5, 300), 355), "wraparound 355 -> 5")
		testing.expect(t, is_in_beam(test_at_angle(90, 300), 90), "down is +90")
		testing.expect_value(t, angle_difference(5, 355), f32(10))
		testing.expect_value(t, angle_difference(355, 5), f32(-10))

		corners := [4]rl.Vector2{{0, 0}, {WINDOW_WIDTH, 0}, {0, WINDOW_HEIGHT}, {WINDOW_WIDTH, WINDOW_HEIGHT}}
		for c in corners do testing.expect(t, rl.Vector2Distance(c, BOSS_CENTER) <= BOSS_BEAM_LENGTH, "corner out of reach")
	}

	@(test)
	test_second_beam_and_speeds :: proc(t: ^testing.T) {
		boss := Boss{beam_angle = 0}
		opposite := test_at_angle(180, 300)
		testing.expect(t, !is_in_boss_light(boss, opposite), "second beam too early")
		boss.wicks_snuffed = BOSS_SECOND_BEAM_AFTER
		testing.expect(t, is_in_boss_light(boss, opposite), "second beam missing")

		speeds := BOSS_BEAM_SPEEDS
		for phase in 0 ..< BOSS_WICK_COUNT {
			b := Boss{beam_angle = 350, wicks_snuffed = phase}
			for _ in 0 ..< 60 do rotate_boss_beams(&b, TEST_DT)
			want := math.mod(350 + speeds[phase], 360)
			testing.expectf(t, math.abs(b.beam_angle - want) < 0.05, "phase %d: %v, want %v", phase, b.beam_angle, want)
		}
	}

	@(test)
	test_boss_arena :: proc(t: ^testing.T) {
		game := test_game_in_room(BOSS_ROOM)
		testing.expect_value(t, game.enemy_count, 0)
		testing.expect_value(t, game.light_zone_count, 0)
		testing.expect(t, !is_lit(&game, game.player.position), "spawn is lit")
		for w in game.boss.wicks {
			testing.expect(t, !rl.CheckCollisionCircleRec(w.position, WICK_RADIUS, HUD_AREA), "wick behind the HUD")
		}
	}

	@(test)
	test_snuffing_wicks_wins :: proc(t: ^testing.T) {
		game := test_game_in_room(BOSS_ROOM)

		// Stepping off early resets the timer.
		game.player.position = game.boss.wicks[0].position
		for _ in 0 ..< 30 do update_wicks(&game, TEST_DT)
		game.player.position = {640, 650}
		update_wicks(&game, TEST_DT)
		testing.expect_value(t, game.boss.wicks[0].snuff_progress, f32(0))

		for i in 0 ..< BOSS_WICK_COUNT {
			game.player.position = game.boss.wicks[i].position
			frames := 0
			for !game.boss.wicks[i].snuffed && frames < 600 {
				update_wicks(&game, TEST_DT)
				frames += 1
			}
			testing.expectf(t, math.abs(f32(frames) * TEST_DT - WICK_SNUFF_TIME) <= 1.5 * TEST_DT, "wick %d took %v s", i, f32(frames) * TEST_DT)
			if i < BOSS_WICK_COUNT - 1 do testing.expect_value(t, game.state, Game_State.Playing)
		}
		testing.expect_value(t, game.state, Game_State.Run_Won)
	}

	@(test)
	test_room_before_boss_leads_to_it :: proc(t: ^testing.T) {
		game := test_game_in_room(BOSS_ROOM - 1)
		game.shards_collected = SHARDS_PER_ROOM
		game.player.position = {game.exit.x + 5, game.exit.y + 5}
		try_exit(&game)
		testing.expect_value(t, game.state, Game_State.Choosing_Upgrade)
		game.room += 1
		generate_room(&game)
		testing.expect(t, is_boss_room(&game), "not the boss room")
		testing.expect_value(t, game.player.position, BOSS_SPAWN)
	}
}
