package main

@(require) import "core:math"
@(require) import "core:testing"

when ODIN_TEST {
	@(test)
	test_dash_distance_at_any_frame_rate :: proc(t: ^testing.T) {
		stats := default_run_stats()
		for dt in ([]f32{1.0 / 30, 1.0 / 60, 1.0 / 144}) {
			p := new_player({300, 300}, DASH_CHARGES_MAX)
			try_start_dash(&p, {1, 0})
			for is_dashing(p) do update_dash_movement(&p, stats, dt)
			testing.expectf(t, math.abs(p.position.x - (300 + DASH_DISTANCE)) < 0.01, "dt %v: dashed to %v", dt, p.position.x)
		}
	}

	@(test)
	test_dash_charges :: proc(t: ^testing.T) {
		stats := default_run_stats()
		p := new_player({300, 300}, DASH_CHARGES_MAX)
		testing.expect(t, try_start_dash(&p, {0, 1}), "first dash")
		testing.expect(t, !try_start_dash(&p, {0, 1}), "dash started mid-dash")
		for is_dashing(p) do update_dash_movement(&p, stats, TEST_DT)
		testing.expect(t, try_start_dash(&p, {0, 1}), "second dash")
		for is_dashing(p) do update_dash_movement(&p, stats, TEST_DT)
		testing.expect_value(t, p.dash_charges, 0)
		testing.expect(t, !try_start_dash(&p, {0, 1}), "dashed with no charges")
	}

	@(test)
	test_dash_recharges_only_in_darkness :: proc(t: ^testing.T) {
		stats := default_run_stats()
		p := new_player({0, 0}, 0)
		for _ in 0 ..< 600 do recharge_dash(&p, stats, true, TEST_DT)
		testing.expect_value(t, p.dash_charges, 0)

		// Progress pauses in light but is kept.
		for _ in 0 ..< 45 do recharge_dash(&p, stats, false, TEST_DT)
		kept := p.dash_recharge
		for _ in 0 ..< 60 do recharge_dash(&p, stats, true, TEST_DT)
		testing.expect_value(t, p.dash_recharge, kept)

		// 32-bit float sums can land one frame late, hence 1.5 frames of tolerance.
		frames := 45
		for p.dash_charges < 1 { recharge_dash(&p, stats, false, TEST_DT); frames += 1 }
		seconds := f32(frames) * TEST_DT
		testing.expectf(t, math.abs(seconds - DASH_RECHARGE_TIME) <= 1.5 * TEST_DT, "first charge after %v s", seconds)

		// Nothing is stored at full charges.
		for _ in 0 ..< 600 do recharge_dash(&p, stats, false, TEST_DT)
		testing.expect_value(t, p.dash_charges, DASH_CHARGES_MAX)
		testing.expect_value(t, p.dash_recharge, f32(0))
	}

	@(test)
	test_new_room_refills_dash :: proc(t: ^testing.T) {
		game := test_game_in_room(1)
		game.player.dash_charges = 0
		game.room = 2
		generate_room(&game)
		testing.expect_value(t, game.player.dash_charges, DASH_CHARGES_MAX)
	}
}
