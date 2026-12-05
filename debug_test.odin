package main

@(require) import "core:testing"

when ODIN_TEST {
	// Each boss in the picker leads to its own room, the last of its act.
	@(test)
	test_boss_picker_rooms :: proc(t: ^testing.T) {
		for kind in Boss_Kind {
			room := boss_room_of(kind)
			testing.expect(t, is_boss_room_number(room), "should be a boss room")
			testing.expect_value(t, boss_kind_for_room(room), kind)
		}
	}

	// From a maze room, the picker moves to a boss and jumps into its fight;
	// from that fight it can jump to another, and Esc closes it.
	@(test)
	test_boss_picker_jumps :: proc(t: ^testing.T) {
		game := test_game_in_room(1)
		game.boss_picker_open = true
		game.boss_picker_selection = .Beacon
		game.input.pressed = {.Down}
		testing.expect(t, update_boss_picker(&game), "the room should stay frozen while the picker is open")
		testing.expect_value(t, game.boss_picker_selection, Boss_Kind.Lamplighter)
		game.input.pressed = {.Confirm}
		update_boss_picker(&game)
		testing.expect(t, !game.boss_picker_open, "picking a boss should close the picker")
		testing.expect_value(t, game.room, LAMPLIGHTER_ROOM)
		testing.expect_value(t, game.boss.kind, Boss_Kind.Lamplighter)
		testing.expect_value(t, game.state, Game_State.Playing)

		// From inside a boss fight.
		game.boss_picker_open = true
		game.boss_picker_selection = .Hollow
		game.input.pressed = {.Confirm}
		update_boss_picker(&game)
		testing.expect_value(t, game.boss.kind, Boss_Kind.Hollow)
		testing.expect_value(t, game.boss.health, HOLLOW_HEALTH)

		// Esc closes it without moving, and does not pause.
		game.boss_picker_open = true
		game.input.pressed = {.Pause, .Back}
		update_boss_picker(&game)
		testing.expect(t, !game.boss_picker_open, "Esc should close the picker")
		testing.expect_value(t, game.room, HOLLOW_ROOM)
		testing.expect_value(t, game.state, Game_State.Playing)
	}
}
