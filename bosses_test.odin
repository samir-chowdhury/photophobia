package main

@(require) import "core:testing"
@(require) import rl "vendor:raylib"

when ODIN_TEST {
	// Three acts of three maze rooms and a boss, each act a step harder.
	@(test)
	test_acts_and_difficulty :: proc(t: ^testing.T) {
		testing.expect_value(t, ROOMS_PER_RUN, 12)
		bosses := [3]int{4, 8, 12}
		kinds := [3]Boss_Kind{.Beacon, .Lamplighter, .Hollow}
		for room, i in bosses {
			testing.expect(t, is_boss_room_number(room), "should be a boss room")
			testing.expect_value(t, boss_kind_for_room(room), kinds[i])
			testing.expect_value(t, act_of_room(room), i + 1)
		}
		difficulty := [ROOMS_PER_RUN]int{1, 2, 3, 0, 2, 3, 4, 0, 3, 4, 5, 0}
		for room in 1 ..= ROOMS_PER_RUN {
			if is_boss_room_number(room) do continue
			testing.expectf(t, room_difficulty(room) == difficulty[room - 1], "room %d: difficulty %d", room, room_difficulty(room))
		}
		testing.expect_value(t, room_difficulty(11), MAX_DIFFICULTY)
	}

	// Every boss arena starts fair: the player in darkness and clear of walls,
	// the boss, its route and its candles clear of walls and of the HUD.
	@(test)
	test_boss_arenas_are_fair :: proc(t: ^testing.T) {
		for room in ([3]int{BEACON_ROOM, LAMPLIGHTER_ROOM, HOLLOW_ROOM}) {
			game := test_game_in_room(room)
			testing.expect(t, !is_lit(&game, game.player.position), "spawn is lit")
			testing.expect(t, !rect_hits_wall(&game.maze, player_rectangle(game.player)), "spawn inside a wall")
			testing.expect(t, !rect_hits_wall(&game.maze, box_around(game.boss.position, ENEMY_HALF_SIZE)), "boss inside a wall")
			testing.expect_value(t, game.boss.health, boss_info[game.boss.kind].health)
			testing.expect_value(t, game.boss.intro_left, f32(BOSS_INTRO_TIME))
			testing.expect_value(t, game.shade_count, boss_info[game.boss.kind].shades)
			for i in 0 ..< LAMPLIGHTER_ROUTE_LENGTH {
				if game.boss.kind != .Lamplighter do break
				testing.expect(t, !rect_hits_wall(&game.maze, box_around(route_point(i), ENEMY_HALF_SIZE)), "route point inside a wall")
			}
			for candle in game.boss.hollow.candles {
				if game.boss.kind != .Hollow do break
				testing.expect(t, !rect_hits_wall(&game.maze, box_around(candle.position, CANDLE_RADIUS)), "candle inside a wall")
				testing.expect(t, !rl.CheckCollisionPointRec(candle.position, HIDDEN_BY_HUD), "candle behind the HUD")
			}
			// Every cell can be walked to.
			distances := maze_distances(&game.maze, cell_of(&game.maze, game.player.position))
			for r in 0 ..< game.maze.rows {
				for c in 0 ..< game.maze.cols do testing.expect(t, distances[r][c] >= 0, "a cell cannot be reached")
			}
		}
	}

	// Beating the first two bosses clears the act; beating the last wins.
	@(test)
	test_beating_a_boss_moves_on :: proc(t: ^testing.T) {
		for room in ([2]int{BEACON_ROOM, LAMPLIGHTER_ROOM}) {
			game := test_game_in_room(room)
			game.health = 10
			finish_boss_fight(&game)
			testing.expect_value(t, game.state, Game_State.Choosing_Upgrade)
			testing.expect_value(t, game.health, game.stats.health_max)
			choose_upgrade(&game, 0)
			testing.expect_value(t, game.room, room + 1)
			testing.expect(t, !is_boss_room(&game), "the next act should start with a maze room")
		}
		game := test_game_in_room(HOLLOW_ROOM)
		finish_boss_fight(&game)
		testing.expect_value(t, game.state, Game_State.Run_Won)
	}

	// Puts the Lamplighter on the top of its loop, facing right, with the
	// player beside it and no shades about.
	test_lamplighter_at :: proc(game: ^Game, player_offset: rl.Vector2) {
		game^ = test_game_in_room(LAMPLIGHTER_ROOM)
		game.boss.intro_left = 0
		game.shade_count = 0
		game.boss.position = cell_center({10, 2})
		game.boss.lamplighter.facing = {1, 0}
		game.boss.lamplighter.next_point = 2
		game.player.position = game.boss.position + player_offset
	}

	@(test)
	test_lamplighter_sees_forward_only :: proc(t: ^testing.T) {
		game: Game
		test_lamplighter_at(&game, {150, 0}) // in its cone
		testing.expect(t, is_lit(&game, game.player.position), "the cone should light the player")
		testing.expect(t, lamplighter_sees(&game, game.player.position), "should see the player in front")

		test_lamplighter_at(&game, {-60, 0}) // right behind, in darkness
		testing.expect(t, !is_lit(&game, game.player.position), "behind it should be dark")
		testing.expect(t, !lamplighter_sees(&game, game.player.position), "should not see behind")
		update_lamplighter(&game, TEST_DT)
		testing.expect(t, game.boss.lamplighter.state != .Alert, "should not notice the player behind it")
	}

	@(test)
	test_lamplighter_strikes :: proc(t: ^testing.T) {
		// From behind: lands, and it reels before chasing.
		game: Game
		test_lamplighter_at(&game, {-50, 0})
		try_start_attack(&game.player, {1, 0})
		strike_boss(&game)
		testing.expect_value(t, game.boss.health, LAMPLIGHTER_HEALTH - 1)
		testing.expect_value(t, game.boss.lamplighter.state, Lamplighter_State.Stagger)
		for _ in 0 ..< 50 do update_lamplighter(&game, TEST_DT)
		testing.expect_value(t, game.boss.lamplighter.state, Lamplighter_State.Alert)

		// From the front: blocked, and it gives the player away.
		test_lamplighter_at(&game, {50, 0})
		try_start_attack(&game.player, {-1, 0})
		strike_boss(&game)
		testing.expect_value(t, game.boss.health, LAMPLIGHTER_HEALTH)
		testing.expect(t, .Boss_Blocked in game.events, "no blocked event")
		testing.expect_value(t, game.boss.lamplighter.state, Lamplighter_State.Alert)
	}

	// It gives up a chase once the player has been out of sight for a while,
	// and goes back to its route.
	@(test)
	test_lamplighter_loses_the_player :: proc(t: ^testing.T) {
		game: Game
		test_lamplighter_at(&game, {150, 0})
		update_lamplighter(&game, TEST_DT)
		testing.expect_value(t, game.boss.lamplighter.state, Lamplighter_State.Alert)
		game.player.position = LAMPLIGHTER_SPAWN // far away, behind the wall on the left
		for _ in 0 ..< int(60 * (LAMPLIGHTER_LOSE_TIME + 0.2)) do update_lamplighter(&game, TEST_DT)
		testing.expect_value(t, game.boss.lamplighter.state, Lamplighter_State.Walk)
	}

	// Left alone, it walks its whole loop without getting stuck.
	@(test)
	test_lamplighter_walks_its_loop :: proc(t: ^testing.T) {
		game := test_game_in_room(LAMPLIGHTER_ROOM)
		game.boss.intro_left = 0
		game.player.position = LAMPLIGHTER_SPAWN
		visited: [LAMPLIGHTER_ROUTE_LENGTH]bool
		for _ in 0 ..< 60 * 120 {
			update_lamplighter(&game, TEST_DT)
			for i in 0 ..< LAMPLIGHTER_ROUTE_LENGTH {
				if rl.Vector2Distance(route_point(i), game.boss.position) <= ENEMY_TARGET_REACHED do visited[i] = true
			}
		}
		for seen, i in visited do testing.expectf(t, seen, "route point %d never reached", i)
	}

	@(test)
	test_hollow_candles_and_strikes :: proc(t: ^testing.T) {
		game := test_game_in_room(HOLLOW_ROOM)
		game.boss.intro_left = 0
		candle := game.boss.hollow.candles[2].position // the middle one

		// A strike lights a candle, which burns for a while and then goes out.
		game.player.position = candle - {50, 0}
		try_start_attack(&game.player, {1, 0})
		strike_boss(&game)
		testing.expect(t, .Candle_Lit in game.events, "no lit event")
		testing.expect(t, game.boss.hollow.candles[2].burn_left > 0, "the candle should burn")
		testing.expect(t, is_lit(&game, candle + {40, 0}), "a burning candle should light the floor")

		// In darkness, strikes pass through the Hollow.
		game.boss.position = candle + {0, 300}
		game.player.position = game.boss.position - {50, 0}
		game.player.attack_cooldown = 0
		try_start_attack(&game.player, {1, 0})
		strike_boss(&game)
		testing.expect_value(t, game.boss.health, HOLLOW_HEALTH)
		testing.expect(t, .Boss_Blocked in game.events, "no blocked event")

		// In the candle's light it is solid: the strike lands, it swallows
		// that light and is thrown back.
		game.events = {}
		game.boss.position = candle + {40, 0}
		game.player.position = candle - {20, 0}
		game.player.attack_cooldown = 0
		try_start_attack(&game.player, {1, 0})
		strike_boss(&game)
		testing.expect_value(t, game.boss.health, HOLLOW_HEALTH - 1)
		testing.expect_value(t, game.boss.hollow.candles[2].burn_left, f32(0))
		testing.expect(t, game.boss.hollow.candles[2].used, "the candle should be used up")
		testing.expect(t, game.boss.hollow.knockback != {}, "it should be thrown back")

		// A used candle is gone: striking it does not light it again.
		game.events = {}
		game.boss.position = HOLLOW_START
		game.player.position = candle - {50, 0}
		game.player.attack_cooldown = 0
		try_start_attack(&game.player, {1, 0})
		strike_boss(&game)
		testing.expect(t, .Candle_Lit not_in game.events, "a used candle was lit again")
		testing.expect_value(t, game.boss.hollow.candles[2].burn_left, f32(0))
		testing.expect(t, !is_lit(&game, candle + {40, 0}), "a used candle should give no light")

		// A lit candle burns out on its own.
		game.boss.hollow.candles[0].burn_left = CANDLE_BURN_TIME
		game.boss.position = HOLLOW_START
		game.player.position = HOLLOW_SPAWN
		for _ in 0 ..< 60 * 10 do update_hollow(&game, TEST_DT)
		testing.expect_value(t, game.boss.hollow.candles[0].burn_left, f32(0))
	}

	// Each candle can be used for one strike, and there are just enough to
	// bring the Hollow down.
	@(test)
	test_hollow_falls_with_one_strike_per_candle :: proc(t: ^testing.T) {
		game := test_game_in_room(HOLLOW_ROOM)
		game.boss.intro_left = 0
		for i in 0 ..< HOLLOW_HEALTH {
			candle := game.boss.hollow.candles[i].position
			// Light it, then strike the Hollow standing in its light.
			game.boss.position = HOLLOW_START
			game.player.position = candle - {50, 0}
			if game.player.position.x < MAZE_CELL / 2 do game.player.position = candle + {50, 0}
			aim := rl.Vector2Normalize(candle - game.player.position)
			game.player.attack_cooldown = 0
			try_start_attack(&game.player, aim)
			strike_boss(&game)
			testing.expectf(t, game.boss.hollow.candles[i].burn_left > 0, "candle %d did not light", i)

			game.boss.position = candle + aim * 40
			game.boss.hollow.stun_time = 0
			game.player.attack_cooldown = 0
			try_start_attack(&game.player, aim)
			strike_boss(&game)
			testing.expectf(t, game.boss.hollow.candles[i].used, "candle %d was not used up", i)
			testing.expect_value(t, game.boss.health, HOLLOW_HEALTH - 1 - i)
		}
		testing.expect(t, game.boss.defeated, "the Hollow should fall")
	}

	// The Hollow's hint goes once a candle is lit, and its strike prompt once
	// a strike has landed.
	@(test)
	test_hollow_hints_go_once_done :: proc(t: ^testing.T) {
		game := test_game_in_room(HOLLOW_ROOM)
		game.boss.intro_left = 0
		line, flashing := boss_header_line(&game)
		testing.expect_value(t, line, boss_info[.Hollow].subtitle)

		candle := game.boss.hollow.candles[2].position
		game.player.position = candle - {50, 0}
		try_start_attack(&game.player, {1, 0})
		strike_boss(&game)
		line, _ = boss_header_line(&game)
		testing.expect_value(t, line, cstring(""))

		// Solid in the light: the prompt flashes until the first strike lands.
		game.boss.position = candle + {40, 0}
		game.player.position = candle - {20, 0}
		update_hollow(&game, TEST_DT)
		line, flashing = boss_header_line(&game)
		testing.expect_value(t, line, boss_info[.Hollow].prompt)
		testing.expect(t, flashing, "the strike prompt should flash")
		game.player.attack_cooldown = 0
		try_start_attack(&game.player, {1, 0})
		strike_boss(&game)
		testing.expect_value(t, game.boss.health, HOLLOW_HEALTH - 1)

		// Solid again in another candle's light: no prompt now.
		other := game.boss.hollow.candles[0]
		game.boss.hollow.candles[0].burn_left = CANDLE_BURN_TIME
		game.boss.position = other.position + {40, 0}
		game.boss.hollow.solid = true
		line, _ = boss_header_line(&game)
		testing.expect_value(t, line, cstring(""))
	}

	// A swing that lights a candle and reaches the Hollow in that candle's
	// light at the same time does not hurt it: the candle must already be
	// burning. The next swing lands.
	@(test)
	test_hollow_needs_a_burning_candle :: proc(t: ^testing.T) {
		game := test_game_in_room(HOLLOW_ROOM)
		game.boss.intro_left = 0
		candle := game.boss.hollow.candles[2].position
		game.boss.position = candle + {30, 0}
		game.player.position = candle - {30, 0}
		try_start_attack(&game.player, {1, 0})
		strike_boss(&game)
		testing.expect(t, game.boss.hollow.candles[2].burn_left > 0, "the swing should light the candle")
		testing.expect_value(t, game.boss.health, HOLLOW_HEALTH)
		testing.expect(t, .Boss_Blocked in game.events, "the swing should pass through it")

		game.events = {}
		game.player.attack_cooldown = 0
		try_start_attack(&game.player, {1, 0})
		strike_boss(&game)
		testing.expect_value(t, game.boss.health, HOLLOW_HEALTH - 1)
		testing.expect(t, game.boss.hollow.candles[2].used, "the candle should be used up")
	}

	// The Lamplighter's hint and strike prompt both go once a strike lands.
	@(test)
	test_lamplighter_hints_go_once_struck :: proc(t: ^testing.T) {
		game: Game
		test_lamplighter_at(&game, {-50, 0})
		line, flashing := boss_header_line(&game)
		testing.expect_value(t, line, boss_info[.Lamplighter].prompt)
		testing.expect(t, flashing, "the strike prompt should flash")

		try_start_attack(&game.player, {1, 0})
		strike_boss(&game)
		testing.expect_value(t, game.boss.health, LAMPLIGHTER_HEALTH - 1)
		line, _ = boss_header_line(&game)
		testing.expect_value(t, line, cstring(""))

		// Behind it again once it is back on its route: still nothing.
		game.boss.lamplighter.state = .Walk
		testing.expect(t, can_boss_be_struck(&game), "it should be open to a strike again")
		line, _ = boss_header_line(&game)
		testing.expect_value(t, line, cstring(""))
	}

	// It hunts the player across the arena without getting stuck.
	@(test)
	test_hollow_hunts_the_player :: proc(t: ^testing.T) {
		game := test_game_in_room(HOLLOW_ROOM)
		game.boss.intro_left = 0
		game.player.position = cell_center({1, 1})
		caught := false
		for _ in 0 ..< 60 * 20 {
			game.events = {}
			update_hollow(&game, TEST_DT)
			if .Player_Hurt in game.events {
				caught = true
				break
			}
		}
		testing.expect(t, caught, "the Hollow never reached the player")
	}

	// Every boss says how to beat it at the top as soon as the intro ends,
	// until a strike would land.
	@(test)
	test_boss_hint_from_the_start :: proc(t: ^testing.T) {
		for room in ([3]int{BEACON_ROOM, LAMPLIGHTER_ROOM, HOLLOW_ROOM}) {
			game := test_game_in_room(room)
			line, _ := boss_header_line(&game)
			testing.expect_value(t, line, cstring("")) // the intro card says it instead
			game.boss.intro_left = 0
			flashing: bool
			line, flashing = boss_header_line(&game)
			testing.expect_value(t, line, boss_info[game.boss.kind].subtitle)
			testing.expect(t, !flashing, "the hint should not flash")
		}

		// It gives way to the strike prompt.
		game: Game
		test_lamplighter_at(&game, {-50, 0})
		line, flashing := boss_header_line(&game)
		testing.expect_value(t, line, boss_info[.Lamplighter].prompt)
		testing.expect(t, flashing, "the strike prompt should flash")

		// The Beacon's hint goes once the first wick is out.
		game = test_game_in_room(BEACON_ROOM)
		game.boss.intro_left = 0
		test_strike_wick(&game, 0)
		line, _ = boss_header_line(&game)
		testing.expect_value(t, line, cstring(""))

		// The exposed Beacon flashes its strike prompt instead.
		game = test_game_in_room(BEACON_ROOM)
		game.boss.intro_left = 0
		game.boss.exposed = true
		line, flashing = boss_header_line(&game)
		testing.expect_value(t, line, boss_info[.Beacon].prompt)
		testing.expect(t, flashing, "the strike prompt should flash")
	}
}
