package main

import "base:intrinsics"
import rl "vendor:raylib"

// Menus shared by the title screen and the pause menu: a column of options in
// boxes, centered on the screen. The up and down arrows (or W and S, the
// D-pad or the stick) move the highlight, which wraps round at either end,
// and Enter (A) picks the highlighted option. Pointing at an option with the
// mouse highlights it and clicking picks it.
//
// Both menus also open the controls page, which lists every key (or every
// controller button, while the player is using a controller). Esc, Enter or
// a click (B, A or Start) goes back to the menu.

// --- Tunable values ---
MENU_TITLE_SIZE  :: 56
MENU_OPTION_SIZE :: 28
MENU_HELP_SIZE   :: 20
MENU_BOX_SIZE    :: rl.Vector2{360, 48} // the box behind each option
MENU_OPTION_GAP  :: 12 // pixels between option boxes
MENU_TITLE_GAP   :: 36 // pixels between a title and what follows it
MENU_HELP_GAP    :: 32 // pixels between the last option and the help line
MENU_BOX_BORDER  :: 2.0

CONTROLS_TITLE_TEXT    :: "CONTROLS"
CONTROLS_HELP_TEXT     :: "Esc, Enter or click to go back"
CONTROLS_HELP_PAD_TEXT :: "B or A to go back"
CONTROLS_SIZE          :: 24
CONTROLS_LINE_GAP      :: 12 // pixels between rows
CONTROLS_COLUMN_GAP    :: 28 // pixels between a key and what it does

// Every control while playing, shown on the controls page.
KEYBOARD_CONTROLS :: [?][2]cstring {
	{"WASD", "Move"},
	{"Space", "Dash (passes through shades and moths)"},
	{"J or left click", "Strike (the mouse aims)"},
	{"1  2  3 or arrows, Enter", "Choose an upgrade"},
	{"Esc", "Pause, or go back"},
	{"F11", "Fullscreen"},
}
PAD_CONTROLS :: [?][2]cstring {
	{"Left stick or D-pad", "Move"},
	{"A, LB or LT", "Dash (passes through shades and moths)"},
	{"X, RB or RT", "Strike"},
	{"Right stick", "Aim the strike"},
	{"D-pad, A", "Choose an upgrade"},
	{"Start", "Pause"},
	{"B", "Go back"},
}

// --- Layout ---

// The height of `count` option boxes and the gaps between them.
menu_height :: proc(count: int) -> f32 {
	return f32(count) * MENU_BOX_SIZE.y + f32(count - 1) * MENU_OPTION_GAP
}

// Where option `index` sits, for a menu whose first box starts at `top`.
menu_option_rect :: proc(top: f32, index: int) -> rl.Rectangle {
	return {
		x      = (WINDOW_WIDTH - MENU_BOX_SIZE.x) / 2,
		y      = top + f32(index) * (MENU_BOX_SIZE.y + MENU_OPTION_GAP),
		width  = MENU_BOX_SIZE.x,
		height = MENU_BOX_SIZE.y,
	}
}

// The option under a point, if any.
menu_option_at :: proc(point: rl.Vector2, top: f32, count: int) -> (index: int, found: bool) {
	for i in 0 ..< count {
		if rl.CheckCollisionPointRec(point, menu_option_rect(top, i)) do return i, true
	}
	return
}

// The option `step` places from `index`, wrapping round at either end.
step_menu :: proc(index, step, count: int) -> int {
	return ((index + step) % count + count) % count
}

// --- Input ---

// Moves a menu's highlight, an enum value with one option per value, with the
// arrows, the D-pad, the stick or the mouse. Returns true when the
// highlighted option is picked, with Enter, A or a click. Moving and picking
// each send an event, so the menu sounds play.
update_menu :: proc(game: ^Game, selection: ^$T, top: f32) -> (chosen: bool) where intrinsics.type_is_enum(T) {
	input := game.input
	count := len(T)
	index := int(selection^)
	if .Up in input.pressed do index = step_menu(index, -1, count)
	if .Down in input.pressed do index = step_menu(index, 1, count)

	hovered, on_option := menu_option_at(rl.GetMousePosition(), top, count)
	if on_option && rl.GetMouseDelta() != {} do index = hovered
	chosen = .Confirm in input.pressed
	if !chosen && on_option && rl.IsMouseButtonPressed(.LEFT) {
		index = hovered
		chosen = true
	}
	if index != int(selection^) do game.events += {.Menu_Move}
	if chosen do game.events += {.Menu_Select}
	selection^ = T(index)
	return
}

// Closes the controls page on Esc, Enter, a click, or B, A or Start.
update_controls_page :: proc(game: ^Game) {
	pressed := game.input.pressed
	if .Pause in pressed || .Back in pressed || .Confirm in pressed || rl.IsMouseButtonPressed(.LEFT) {
		game.controls_open = false
		game.events += {.Menu_Back}
	}
}

// --- Drawing ---

// Draws one option: in a lit box when highlighted, otherwise dimmer.
draw_menu_option :: proc(box: rl.Rectangle, label: cstring, selected: bool) {
	text_y := i32(box.y + (box.height - MENU_OPTION_SIZE) / 2)
	if selected {
		rl.DrawRectangleRec(box, UPGRADE_CARD_HOVER_COLOR)
		rl.DrawRectangleLinesEx(box, MENU_BOX_BORDER, UPGRADE_CARD_HOVER_BORDER)
		draw_centered_text(label, text_y, MENU_OPTION_SIZE)
	} else {
		draw_centered_text_color(label, text_y, MENU_OPTION_SIZE, TITLE_DIM_TEXT_COLOR)
	}
}

// Draws the dim help line under a menu of `count` options starting at `top`.
draw_menu_help :: proc(help: cstring, top: f32, count: int) {
	draw_centered_text_color(help, i32(top + menu_height(count)) + MENU_HELP_GAP, MENU_HELP_SIZE, TITLE_DIM_TEXT_COLOR)
}

// The list of controls, centered on the screen with its title above and how
// to go back below.
draw_controls_page :: proc(gamepad: bool) {
	keyboard := KEYBOARD_CONTROLS
	pad := PAD_CONTROLS
	controls := gamepad ? pad[:] : keyboard[:]
	rows_height := len(controls) * (CONTROLS_SIZE + CONTROLS_LINE_GAP) - CONTROLS_LINE_GAP
	block_height := MENU_TITLE_SIZE + MENU_TITLE_GAP + rows_height + MENU_HELP_GAP + MENU_HELP_SIZE
	y := i32((WINDOW_HEIGHT - block_height) / 2)

	draw_centered_text(CONTROLS_TITLE_TEXT, y, MENU_TITLE_SIZE)
	y += MENU_TITLE_SIZE + MENU_TITLE_GAP
	y = draw_control_rows(controls, y, CONTROLS_SIZE, CONTROLS_LINE_GAP, CONTROLS_COLUMN_GAP)
	y += MENU_HELP_GAP - CONTROLS_LINE_GAP
	draw_centered_text_color(gamepad ? CONTROLS_HELP_PAD_TEXT : CONTROLS_HELP_TEXT, y, MENU_HELP_SIZE, TITLE_DIM_TEXT_COLOR)
}

// Draws {key, what it does} rows from `y` down, in two columns meeting at the
// screen's center: keys right-aligned on the left, what they do left-aligned
// on the right. Returns the y just below the last row.
draw_control_rows :: proc(controls: [][2]cstring, y: i32, size, line_gap, column_gap: i32) -> i32 {
	y := y
	center_x: i32 = WINDOW_WIDTH / 2
	for control in controls {
		key_width := rl.MeasureText(control[0], size)
		rl.DrawText(control[0], center_x - column_gap / 2 - key_width, y, size, TITLE_KEY_COLOR)
		rl.DrawText(control[1], center_x + column_gap / 2, y, size, TEXT_COLOR)
		y += size + line_gap
	}
	return y
}
