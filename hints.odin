package main

import "core:fmt"
import rl "vendor:raylib"

// Short tips shown in room 1, one at a time at the top of the screen, each at
// the moment it is useful. They stop for the rest of the session once the
// player has cleared room 1. Like Audio and Effects, this lives outside Game,
// so starting a new run does not forget what the player has already learned.

// --- Tunable values ---
HINT_MOVE_DISTANCE :: 60.0 // pixels moved before the movement hint is done
HINT_TIMED_SECONDS :: 4.0  // how long the light, spotted and shade hints stay up
HINT_FADE_RATE     :: 4.0  // fade speed, in full fades per second

// The widest hint is about 579 px at this size, which keeps it clear of the
// HUD area in the top-left corner (it must stay under 2 * (640 - 340) = 600 px).
HINT_Y             :: 24
HINT_FONT_SIZE     :: 22
HINT_SHADOW_OFFSET :: 2
HINT_COLOR         :: rl.Color{255, 250, 235, 255}
HINT_SHADOW_COLOR  :: rl.Color{0, 0, 0, 255}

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
	if s[.Shards] == .Active && all_shards do s[.Shards] = .Done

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
	case .Light:   return "Light drains your composure. Darkness restores it."
	case .Spotted: return gamepad ? "Spotted! Hide in darkness, or dash away with A" : "Spotted! Hide in darkness, or dash away with Space"
	case .Shade:   return gamepad ? "A shade! Strike it with X to steal composure" : "A shade! Strike it with J or click to steal composure"
	case .Exit:    return "The exit is open. Head for the door on the right."
	}
	return ""
}

// Draws the current hint centered at the top, with a drop shadow instead of a
// background panel so it hides as little of the room as possible.
draw_hint :: proc(hints: ^Hints, gamepad: bool) {
	if hints.shown == .None || hints.alpha <= 0 do return
	text := hint_text(hints.shown, gamepad)
	x := (WINDOW_WIDTH - rl.MeasureText(text, HINT_FONT_SIZE)) / 2
	rl.DrawText(text, x + HINT_SHADOW_OFFSET, HINT_Y + HINT_SHADOW_OFFSET, HINT_FONT_SIZE, rl.Fade(HINT_SHADOW_COLOR, hints.alpha))
	rl.DrawText(text, x, HINT_Y, HINT_FONT_SIZE, rl.Fade(HINT_COLOR, hints.alpha))
}
