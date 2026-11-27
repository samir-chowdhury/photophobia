package main

import rl "vendor:raylib"

// P pauses and resumes. The game also pauses by itself when its window loses
// focus, so the player cannot lose composure while switching to another app.
// Nothing in the room updates while paused, so every timer stops with it.

// --- Tunable values ---
PAUSE_KEY        :: rl.KeyboardKey.P
PAUSE_TITLE_KEY  :: rl.KeyboardKey.T
PAUSE_TEXT       :: "PAUSED"
PAUSE_HINTS      :: [?]cstring{"Press P to resume", "Press T to return to the title"}
PAUSE_TITLE_SIZE :: 56
PAUSE_HINT_SIZE  :: 24
PAUSE_LINE_GAP   :: 24

PAUSE_OVERLAY_COLOR :: rl.Color{0, 0, 0, 170}

// Reports whether a playing game should pause this frame.
should_pause :: proc() -> bool {
	return rl.IsKeyPressed(PAUSE_KEY) || !rl.IsWindowFocused()
}

// Resumes on P, or goes back to the title screen on T. Returning to the title
// resets the whole game, so the run in progress is abandoned.
update_pause :: proc(game: ^Game) {
	if rl.IsKeyPressed(PAUSE_KEY) {
		game.state = .Playing
	} else if rl.IsKeyPressed(PAUSE_TITLE_KEY) {
		game^ = Game{} // the zero Game_State is .Title
	}
}

// Draws the frozen room dimmed, with the pause text on top.
draw_pause_screen :: proc(game: ^Game) {
	draw_room(game)
	draw_hud(game)
	rl.DrawRectangle(0, 0, WINDOW_WIDTH, WINDOW_HEIGHT, PAUSE_OVERLAY_COLOR)

	hints := PAUSE_HINTS
	block_height := i32(PAUSE_TITLE_SIZE + len(hints) * (PAUSE_LINE_GAP + PAUSE_HINT_SIZE))
	y := (WINDOW_HEIGHT - block_height) / 2
	draw_centered_text(PAUSE_TEXT, y, PAUSE_TITLE_SIZE)
	y += PAUSE_TITLE_SIZE + PAUSE_LINE_GAP
	for hint in hints {
		draw_centered_text(hint, y, PAUSE_HINT_SIZE)
		y += PAUSE_HINT_SIZE + PAUSE_LINE_GAP
	}
}
