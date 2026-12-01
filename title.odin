package main

import "core:fmt"
import "core:math"
import rl "vendor:raylib"

// The screen the game opens on: the name, how to play, and the controls.
// Enter or Space (A or Start on a controller) starts a run, S (Y) opens the
// settings, and Esc quits.

// --- Tunable values ---
TITLE_TEXT    :: "PHOTOPHOBIA"
TITLE_TAGLINE :: "A place where light causes pain, and darkness brings solace."
TITLE_RULE_LIGHT :: "Light drains your composure. Darkness restores it."
// %d is filled in with ROOMS_PER_RUN, so the text follows the constant.
TITLE_RULE_GOAL  :: "Collect the shards hidden in the light to open the exit. Survive %d rooms."
TITLE_CONTROLS :: [?][2]cstring {
	{"WASD", "Move"},
	{"Space", "Dash"},
	{"J or click", "Strike (shades and moths)"},
	{"1  2  3", "Choose an upgrade (or click it)"},
	{"Esc", "Pause (quits from this screen)"},
	{"S", "Settings"},
}
// The same list for a controller, shown while the player is using one.
TITLE_PAD_CONTROLS :: [?][2]cstring {
	{"Left stick", "Move"},
	{"A", "Dash"},
	{"X or RB", "Strike (aim with the right stick)"},
	{"D-pad, A", "Choose an upgrade"},
	{"Start", "Pause"},
	{"Y", "Settings"},
}
TITLE_PROMPT     :: "Press Enter to begin"
TITLE_PAD_PROMPT :: "Press A to begin"

TITLE_Y               :: 120
TITLE_NAME_SIZE       :: 80
TITLE_TAGLINE_GAP     :: 24
TITLE_TAGLINE_SIZE    :: 24
TITLE_RULES_GAP       :: 48
TITLE_RULES_SIZE      :: 20
TITLE_LINE_GAP        :: 10
TITLE_CONTROLS_GAP    :: 40
TITLE_CONTROLS_SIZE   :: 22
TITLE_COLUMN_GAP      :: 24 // pixels between a key and what it does
TITLE_PROMPT_Y        :: 620
TITLE_PROMPT_SIZE     :: 28
TITLE_PROGRESS_Y      :: 672
TITLE_PROGRESS_SIZE   :: 18

// The light behind the title grows and shrinks slowly, like breathing.
TITLE_LIGHT_CENTER     :: rl.Vector2{WINDOW_WIDTH / 2, TITLE_Y + TITLE_NAME_SIZE / 2}
TITLE_LIGHT_RADIUS     :: 260.0
TITLE_LIGHT_BREATH     :: 30.0 // pixels the radius grows and shrinks by
TITLE_LIGHT_PERIOD     :: 6.0  // seconds per breath
TITLE_PROMPT_PULSE     :: 2.0  // seconds per fade of the start prompt

TITLE_LIGHT_CENTER_COLOR :: rl.Color{255, 244, 200, 70}
TITLE_LIGHT_EDGE_COLOR   :: rl.Color{255, 220, 140, 0}
TITLE_KEY_COLOR          :: rl.Color{170, 140, 230, 255}
TITLE_DIM_TEXT_COLOR     :: rl.Color{170, 170, 185, 255}

// Starts a run when a start key is pressed, or opens the settings.
update_title :: proc(game: ^Game) {
	pressed := game.input.pressed
	if .Settings in pressed {
		open_settings(game)
	} else if .Confirm in pressed || .Dash in pressed || .Pause in pressed && game.input.using_gamepad {
		start_run(game) // Enter or Space, or A or Start on a controller
	}
}

// Draws the title screen. `time` is seconds since the game started and drives
// the breathing light and the fading prompt.
// `gamepad` shows the controller's buttons instead of the keys.
draw_title_screen :: proc(time: f64, progress: Progress, gamepad: bool) {
	breath := f32(math.sin(2 * math.PI * time / TITLE_LIGHT_PERIOD))
	radius := TITLE_LIGHT_RADIUS + TITLE_LIGHT_BREATH * breath
	rl.DrawCircleGradient(TITLE_LIGHT_CENTER, radius, TITLE_LIGHT_CENTER_COLOR, TITLE_LIGHT_EDGE_COLOR)

	y: i32 = TITLE_Y
	draw_centered_text(TITLE_TEXT, y, TITLE_NAME_SIZE)
	y += TITLE_NAME_SIZE + TITLE_TAGLINE_GAP
	draw_centered_text_color(TITLE_TAGLINE, y, TITLE_TAGLINE_SIZE, TITLE_DIM_TEXT_COLOR)

	y += TITLE_TAGLINE_SIZE + TITLE_RULES_GAP
	rules := [2]cstring{TITLE_RULE_LIGHT, fmt.ctprintf(TITLE_RULE_GOAL, ROOMS_PER_RUN)}
	for line in rules {
		draw_centered_text(line, y, TITLE_RULES_SIZE)
		y += TITLE_RULES_SIZE + TITLE_LINE_GAP
	}

	// Two columns meeting at the screen's center: keys right-aligned on the
	// left, what they do left-aligned on the right.
	y += TITLE_CONTROLS_GAP - TITLE_LINE_GAP
	keyboard := TITLE_CONTROLS
	pad := TITLE_PAD_CONTROLS
	draw_control_rows(gamepad ? pad[:] : keyboard[:], y, TITLE_CONTROLS_SIZE, TITLE_LINE_GAP, TITLE_COLUMN_GAP)

	// The prompt fades between half and full brightness so the eye finds it.
	pulse := f32(0.75 + 0.25 * math.sin(2 * math.PI * time / TITLE_PROMPT_PULSE))
	draw_centered_text_color(gamepad ? TITLE_PAD_PROMPT : TITLE_PROMPT, TITLE_PROMPT_Y, TITLE_PROMPT_SIZE, rl.Fade(TEXT_COLOR, pulse))

	// Progress across runs, once there has been one.
	draw_centered_text_color(progress_summary(progress), TITLE_PROGRESS_Y, TITLE_PROGRESS_SIZE, TITLE_DIM_TEXT_COLOR)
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
