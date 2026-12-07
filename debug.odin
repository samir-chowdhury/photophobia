package main

import rl "vendor:raylib"

// Testing shortcuts, only in the build while DEBUG_KEYS is true (main.odin).
//
// During any room, B (DEBUG_BOSS_KEY) freezes the room and opens a menu of
// the bosses (see menu.odin for how menus work). Picking one jumps straight
// to its room, keeping the run's stats and health. B or Esc (B on a
// controller) closes the menu and goes back to the room.

// --- Tunable values ---
BOSS_PICKER_TITLE    :: "JUMP TO A BOSS"
BOSS_PICKER_HELP     :: "Up and Down to choose, Enter to jump, B or Esc to close"
BOSS_PICKER_PAD_HELP :: "D-pad or stick to choose, A to jump, B to close"

// Opens the boss picker when DEBUG_BOSS_KEY is pressed. Returns true while
// the picker is open, so the room stays frozen.
update_boss_picker :: proc(game: ^Game) -> (open: bool) {
	if !game.boss_picker_open {
		if !rl.IsKeyPressed(DEBUG_BOSS_KEY) do return false
		game.boss_picker_open = true
		// Start on the boss of the current act.
		game.boss_picker_selection = boss_kind_for_room(game.room)
		return true
	}
	pressed := game.input.pressed
	if rl.IsKeyPressed(DEBUG_BOSS_KEY) || .Pause in pressed || .Back in pressed {
		game.boss_picker_open = false
		game.events += {.Menu_Back}
		return true // swallows the key so it does not also pause
	}
	if update_menu(game, &game.boss_picker_selection, boss_picker_top()) {
		game.boss_picker_open = false
		jump_to_boss(game, game.boss_picker_selection)
	}
	return true
}

// Builds the room of the boss `kind`, the last room of its act.
jump_to_boss :: proc(game: ^Game, kind: Boss_Kind) {
	game.debug_jumped = true // a run that skipped ahead is not ranked
	game.room = boss_room_of(kind)
	generate_room(game)
}

boss_room_of :: proc(kind: Boss_Kind) -> int {
	return (int(kind) + 1) * ROOMS_PER_ACT
}

// The title, the options and the help line, centered as one block.
boss_picker_title_y :: proc() -> i32 {
	block_height := MENU_TITLE_SIZE + MENU_TITLE_GAP + i32(menu_height(len(Boss_Kind))) + MENU_HELP_GAP + MENU_HELP_SIZE
	return (WINDOW_HEIGHT - block_height) / 2
}

boss_picker_top :: proc() -> f32 {
	return f32(boss_picker_title_y() + MENU_TITLE_SIZE + MENU_TITLE_GAP)
}

// Dims the frozen room and draws the menu of bosses over it.
draw_boss_picker :: proc(game: ^Game) {
	rl.DrawRectangle(0, 0, WINDOW_WIDTH, WINDOW_HEIGHT, PAUSE_OVERLAY_COLOR)
	draw_centered_text(BOSS_PICKER_TITLE, boss_picker_title_y(), MENU_TITLE_SIZE)
	top := boss_picker_top()
	for kind in Boss_Kind {
		draw_menu_option(menu_option_rect(top, int(kind)), boss_info[kind].name, kind == game.boss_picker_selection)
	}
	draw_menu_help(game.input.using_gamepad ? BOSS_PICKER_PAD_HELP : BOSS_PICKER_HELP, top, len(Boss_Kind))
}
