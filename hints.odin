package main

import "core:fmt"
import rl "vendor:raylib"

// Short tips shown in room 1, one at a time, each at the moment it is useful.
// They appear in a box just under the player and follow them around, since
// that is where the player is looking (text at the top of the screen went
// unread). They stop for the rest of the session once the
// player has cleared room 1. Like Audio and Effects, this lives outside Game,
// so starting a new run does not forget what the player has already learned.

// --- Tunable values ---
HINT_MOVE_DISTANCE :: 60.0 // pixels moved before the movement hint is done
HINT_TIMED_SECONDS :: 4.0  // how long the light, spotted and shade hints stay up
HINT_FADE_RATE     :: 4.0  // fade speed, in full fades per second

HINT_FONT_SIZE     :: 26
HINT_PLAYER_GAP    :: 36.0 // screen pixels between the player's center and the box
HINT_PADDING       :: rl.Vector2{16, 10} // inside the box, around the text
HINT_SCREEN_MARGIN :: 16.0 // the box always stays this far inside the screen
HINT_COLOR         :: rl.Color{255, 250, 235, 255}
HINT_BOX_COLOR     :: rl.Color{0, 0, 0, 200}
HINT_BOX_BORDER    :: rl.Color{255, 250, 235, 90}

// --- Data ---
Hint :: enum {
	None,
	Move,
	Shards,
	Light,
	Spotted,
	Shade,
	Exit,
}

Hint_Status :: enum {
	Waiting, // not shown yet
	Active,  // currently wanted on screen
	Done,    // learned; never shown again this session
}

// When several hints are active, the earliest in this list is shown. Urgent,
// short-lived hints come first so they are not hidden behind standing ones.
HINT_PRIORITY :: [?]Hint{.Spotted, .Shade, .Light, .Exit, .Shards, .Move}

Hints :: struct {
	status:        [Hint]Hint_Status,
	time_left:     [Hint]f32, // for the timed hints
	move_origin:   rl.Vector2, // where the player was when the movement hint appeared
	tutorial_done: bool,       // room 1 has been cleared at least once

	shown: Hint, // the hint on screen, which may be fading out
	alpha: f32,  // 0..1
}

// Advances the hints for this frame. Nothing changes while paused.
update_hints :: proc(hints: ^Hints, game: ^Game, dt: f32) {
	if game.state == .Paused || game.state == .Settings do return
	if game.room == 1 && game.state == .Choosing_Upgrade do hints.tutorial_done = true

	wanted := Hint.None
	if !hints.tutorial_done && game.room == 1 && game.state == .Playing {
		update_hint_statuses(hints, game, dt)
		priority := HINT_PRIORITY
		for hint in priority {
			if hints.status[hint] == .Active {
				wanted = hint
				break
			}
		}
	}

	// Fade the current hint out before the next one fades in.
	if wanted != hints.shown {
		hints.alpha -= HINT_FADE_RATE * dt
		if hints.alpha <= 0 {
			hints.alpha = 0
			hints.shown = wanted
		}
	} else if hints.shown != .None {
		hints.alpha = min(1, hints.alpha + HINT_FADE_RATE * dt)
	}
}

// Starts and finishes each hint based on what the player is doing.
update_hint_statuses :: proc(hints: ^Hints, game: ^Game, dt: f32) {
	s := &hints.status

	switch s[.Move] {
	case .Waiting:
		s[.Move] = .Active
		hints.move_origin = game.player.position
	case .Active:
		if rl.Vector2Distance(game.player.position, hints.move_origin) >= HINT_MOVE_DISTANCE do s[.Move] = .Done
	case .Done:
	}

	all_shards := game.shards_collected >= SHARDS_PER_ROOM
	if s[.Shards] == .Waiting && s[.Move] == .Done do s[.Shards] = .Active
	// Once the first shard is found the player knows what to look for.
	if s[.Shards] == .Active && game.shards_collected >= 1 do s[.Shards] = .Done

	if s[.Light] == .Waiting && is_lit(game, game.player.position) do start_timed_hint(hints, .Light)
	if s[.Spotted] == .Waiting && .Enemy_Spotted in game.events do start_timed_hint(hints, .Spotted)
	if s[.Shade] == .Waiting && any_shade_hunting(game) do start_timed_hint(hints, .Shade)
	for hint in ([3]Hint{.Light, .Spotted, .Shade}) {
		if s[hint] != .Active do continue
		hints.time_left[hint] -= dt
		if hints.time_left[hint] <= 0 do s[hint] = .Done
	}

	// The exit hint follows the shard count directly, so it disappears again
	// if the player dies and room 1 starts over with no shards collected.
	s[.Exit] = all_shards ? .Active : .Waiting
}

start_timed_hint :: proc(hints: ^Hints, hint: Hint) {
	hints.status[hint] = .Active
	hints.time_left[hint] = HINT_TIMED_SECONDS
}

// The words for a hint, naming controller buttons instead of keys when the
// player is using a controller.
hint_text :: proc(hint: Hint, gamepad := false) -> cstring {
	switch hint {
	case .None:    return ""
	case .Move:    return gamepad ? "Move with the left stick" : "Move with WASD"
	case .Shards:  return fmt.ctprintf("Collect the %d shards hidden in the light", SHARDS_PER_ROOM)
	case .Light:   return "Light drains your health. Darkness restores it."
	case .Spotted: return gamepad ? "Spotted! Hide in darkness, or dash away with A" : "Spotted! Hide in darkness, or dash away with Space"
	case .Shade:   return gamepad ? "A shade! Strike it with X to steal health" : "A shade! Strike it with J or click to steal health"
	case .Exit:    return "The exit is open. Head for the door on the right."
	}
	return ""
}

// Where the hint box goes, for a box of `size` with the player at
// `player_screen`: centered under the player, or above them when that would
// run off the bottom of the screen. It stays inside the screen and never
// covers the HUD in the top-left corner.
hint_box_rect :: proc(player_screen, size: rl.Vector2) -> rl.Rectangle {
	box := rl.Rectangle{player_screen.x - size.x / 2, player_screen.y + HINT_PLAYER_GAP, size.x, size.y}
	if box.y + box.height > WINDOW_HEIGHT - HINT_SCREEN_MARGIN do box.y = player_screen.y - HINT_PLAYER_GAP - size.y
	box.x = clamp(box.x, HINT_SCREEN_MARGIN, WINDOW_WIDTH - HINT_SCREEN_MARGIN - size.x)
	box.y = clamp(box.y, HINT_SCREEN_MARGIN, WINDOW_HEIGHT - HINT_SCREEN_MARGIN - size.y)
	if rl.CheckCollisionRecs(box, HUD_AREA) do box.y = HUD_AREA.y + HUD_AREA.height
	return box
}

// Draws the current hint in a dark box under the player, so it reads over
// both light and darkness.
draw_hint :: proc(hints: ^Hints, game: ^Game) {
	if hints.shown == .None || hints.alpha <= 0 do return
	text := hint_text(hints.shown, game.input.using_gamepad)
	text_size := rl.Vector2{f32(rl.MeasureText(text, HINT_FONT_SIZE)), HINT_FONT_SIZE}
	player_screen := rl.GetWorldToScreen2D(game.player.position, room_camera(game))
	box := hint_box_rect(player_screen, text_size + 2 * HINT_PADDING)

	rl.DrawRectangleRec(box, rl.Fade(HINT_BOX_COLOR, hints.alpha))
	rl.DrawRectangleLinesEx(box, 1, rl.Fade(HINT_BOX_BORDER, hints.alpha))
	rl.DrawText(text, i32(box.x + HINT_PADDING.x), i32(box.y + HINT_PADDING.y), HINT_FONT_SIZE, rl.Fade(HINT_COLOR, hints.alpha))
}
