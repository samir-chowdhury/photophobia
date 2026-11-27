package main

@(require) import "core:math"
@(require) import "core:testing"

when ODIN_TEST {
	// Every generated sound must not clip, must start and end silent (no
	// clicks), and must not be nearly silent.
	@(test)
	test_sounds_are_clean :: proc(t: ^testing.T) {
		for tones, event in event_tones {
			s := synthesize(tones, context.temp_allocator)
			clipped := 0
			sum_sq: f32
			for v in s {
				if abs(v) >= 0.999 do clipped += 1
				sum_sq += v * v
			}
			testing.expectf(t, clipped == 0, "%v clips", event)
			testing.expectf(t, abs(s[0]) < 0.05, "%v starts with a click", event)
			testing.expectf(t, abs(s[len(s) - 1]) < 0.01, "%v ends abruptly", event)
			testing.expectf(t, math.sqrt(sum_sq / f32(len(s))) > 0.02, "%v is nearly silent", event)
		}
		free_all(context.temp_allocator)
	}

	@(test)
	test_envelope_shape :: proc(t: ^testing.T) {
		testing.expect_value(t, envelope(0, 0, 0.01), f32(0))
		testing.expect(t, math.abs(envelope(0.01, 0.1, 0.01) - 0.81) < 1e-5, "after the attack")
		testing.expect_value(t, envelope(1, 1, 0.01), f32(0))
	}

	@(test)
	test_hum_is_seamless :: proc(t: ^testing.T) {
		audio: Audio
		fill_hum_buffer(&audio)
		for s in audio.hum_buffer do testing.expect_value(t, s, i16(0)) // volume 0

		audio.hum_volume = HUM_VOLUME
		for _ in 0 ..< 10 do fill_hum_buffer(&audio)
		last := audio.hum_buffer[HUM_BUFFER_FRAMES - 1]
		fill_hum_buffer(&audio)
		testing.expectf(t, abs(i32(audio.hum_buffer[0]) - i32(last)) < 800, "jump between buffers %v -> %v", last, audio.hum_buffer[0])
	}

	@(test)
	test_events_fire :: proc(t: ^testing.T) {
		game := test_game_in_room(1)
		for i in 0 ..< SHARDS_PER_ROOM {
			game.events = {}
			game.player.position = game.shards[i].position
			collect_shards(&game)
			testing.expect(t, .Shard_Collected in game.events, "no shard event")
			testing.expect_value(t, .Exit_Unlocked in game.events, i == SHARDS_PER_ROOM - 1)
		}

		// Spotted fires once, not on every frame of the chase.
		game.events = {}
		game.enemy_count = 1
		game.enemies[0] = Enemy{position = {600, 360}, state = .Wander, wander_target = {600, 360}}
		game.player.position = {640, 360}
		update_enemies(&game, TEST_DT)
		testing.expect(t, .Enemy_Spotted in game.events, "no spotted event")
		game.events = {}
		update_enemies(&game, TEST_DT)
		testing.expect(t, .Enemy_Spotted not_in game.events, "spotted fired again")

		game.events = {}
		game.composure = 0.01
		update_composure(&game, 1)
		testing.expect(t, .Game_Over in game.events, "no game over event")
	}
}
