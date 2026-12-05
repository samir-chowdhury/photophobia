package main

import "core:fmt"
import rl "vendor:raylib"

// Short tips shown in room 1, one at a time, each at the moment it is useful.
// They appear near the bottom of the screen in the flame orange used for the
// bosses' hints, with a drop shadow so they read over light and darkness.
//
// Every time room 1 starts (a new run, or a retry after dying there) the
// tutorial starts over from the movement hint. Like Audio and Effects, this
// lives outside Game, and it notices room 1 starting by watching the game
// arrive there from another room or screen.

// --- Tunable values ---
HINT_MOVE_DISTANCE :: 60.0 // pixels moved before the movement hint is done
HINT_TIMED_SECONDS :: 4.0  // how long the light, spotted and shade hints stay up
HINT_DASH_SECONDS  :: 8.0  // the dash hint ends on the first dash, or after this long
HINT_FADE_RATE     :: 4.0  // fade speed, in full fades per second

HINT_FONT_SIZE     :: 26
HINT_BOTTOM_MARGIN :: 48 // pixels from the bottom of the screen to the text
HINT_SHADOW_OFFSET :: 2
HINT_COLOR         :: WICK_FLAME_COLOR
HINT_SHADOW_COLOR  :: rl.Color{0, 0, 0, 255}

// --- Data ---
Hint :: enum {
	None,
	Move,
	Dash,
	Shards,
	Light,
	Spotted,
	Shade,
	Exit,
}

Hint_Status :: enum {
	Waiting, // not shown yet
	Active,  // currently wanted on screen
	Done,    // learned; not shown again until room 1 starts over
}

// When several hints are active, the earliest in this list is shown. Urgent,
// short-lived hints come first so they are not hidden behind standing ones.
HINT_PRIORITY :: [?]Hint{.Spotted, .Shade, .Light, .Exit, .Shards, .Dash, .Move}

Hints :: struct {
	status:        [Hint]Hint_Status,
	time_left:     [Hint]f32, // for the timed hints
	move_origin:   rl.Vector2, // where the player was when the movement hint appeared
	last_room:     int,        // the room and screen last frame, to notice room 1 starting
	last_state:    Game_State,

	shown: Hint, // the hint on screen, which may be fading out
	alpha: f32,  // 0..1
}

// Advances the hints for this frame. Nothing changes while paused.
update_hints :: proc(hints: ^Hints, game: ^Game, dt: f32) {
	if game.state == .Paused || game.state == .Settings do return
	if room_1_started(hints^, game) do hints^ = {}
	hints.last_room = game.room
	hints.last_state = game.state

	wanted := Hint.None
	if game.room == 1 && game.state == .Playing {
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

// Reports whether room 1 has just started: the game is playing in room 1 but
// last frame was in another room or on the title or an end screen. Resuming
// from the pause menu or the settings does not count, since update_hints
// does not run on those screens.
room_1_started :: proc(hints: Hints, game: ^Game) -> bool {
	if game.room != 1 || game.state != .Playing do return false
	return hints.last_room != 1 || hints.last_state in bit_set[Game_State]{.Title, .Game_Over, .Run_Won}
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

	// Dashing comes right after moving. It ends on the first dash, or after a
	// while so a player who does not try it still gets the rest of the tutorial.
	if s[.Dash] == .Waiting && s[.Move] == .Done do start_timed_hint(hints, .Dash, HINT_DASH_SECONDS)
	if s[.Dash] == .Active {
		hints.time_left[.Dash] -= dt
		if .Dash in game.events || hints.time_left[.Dash] <= 0 do s[.Dash] = .Done
	}

	all_shards := game.shards_collected >= SHARDS_PER_ROOM
	if s[.Shards] == .Waiting && s[.Dash] == .Done do s[.Shards] = .Active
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

	// The exit hint follows the shard count directly.
	s[.Exit] = all_shards ? .Active : .Waiting
}

start_timed_hint :: proc(hints: ^Hints, hint: Hint, seconds: f32 = HINT_TIMED_SECONDS) {
	hints.status[hint] = .Active
	hints.time_left[hint] = seconds
}

// The words for a hint, naming controller buttons instead of keys when the
// player is using a controller.
hint_text :: proc(hint: Hint, gamepad := false) -> cstring {
	switch hint {
	case .None:    return ""
	case .Move:    return gamepad ? "Move with the left stick" : "Move with WASD"
	case .Dash:    return gamepad ? "Dash with A. Dashes recharge in darkness." : "Dash with Space. Dashes recharge in darkness."
	case .Shards:  return fmt.ctprintf("Collect the %d shards hidden in the light", SHARDS_PER_ROOM)
	case .Light:   return "Light drains your health. Darkness restores it."
	case .Spotted: return gamepad ? "Spotted! Hide in darkness, or dash away with A" : "Spotted! Hide in darkness, or dash away with Space"
	case .Shade:   return gamepad ? "A shade! Strike it with X to steal health" : "A shade! Strike it with J or click to steal health"
	case .Exit:    return "The exit is open. Head for the door on the right."
	}
	return ""
}

// Draws the current hint centered near the bottom of the screen.
draw_hint :: proc(hints: ^Hints, gamepad: bool) {
	if hints.shown == .None || hints.alpha <= 0 do return
	text := hint_text(hints.shown, gamepad)
	x := (WINDOW_WIDTH - rl.MeasureText(text, HINT_FONT_SIZE)) / 2
	y: i32 = WINDOW_HEIGHT - HINT_BOTTOM_MARGIN - HINT_FONT_SIZE
	rl.DrawText(text, x + HINT_SHADOW_OFFSET, y + HINT_SHADOW_OFFSET, HINT_FONT_SIZE, rl.Fade(HINT_SHADOW_COLOR, hints.alpha))
	rl.DrawText(text, x, y, HINT_FONT_SIZE, rl.Fade(HINT_COLOR, hints.alpha))
}
