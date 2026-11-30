package main

import "core:fmt"
import "core:strings"
import rl "vendor:raylib"
import rlgl "vendor:raylib/rlgl"

// The settings screen, opened with S from the title or from the pause menu.
// It is a menu like the pause screen: the up and down arrows (or W and S)
// move the highlight, and Enter or Left/Right changes the highlighted option.
// The mouse works too. Esc goes back to wherever it was opened from. F11
// switches fullscreen from anywhere.
//
// The options:
// - Fullscreen: on or off.
// - Music: on or off. Sound effects are not affected.
// - Resolution: from 1280x720 up to 4K (3840x2160). The game draws natively at
//   this size, so higher resolutions are sharper, not just bigger. The
//   window keeps its size either way: the picture is scaled to fit it, or
//   to fit the monitor in fullscreen.
//
// The choices are saved to SETTINGS_FILE whenever one changes, and read back
// when the game starts, so they carry over between launches.
//
// All the game's code still thinks in WINDOW_WIDTH x WINDOW_HEIGHT units. It
// draws into an off-screen canvas of the chosen resolution with everything
// scaled up to match, and the canvas is then fitted to the real window, with
// black bars when the shapes differ. The mouse is scaled back the same way,
// so every screen keeps working in its usual coordinates.

// --- Tunable values ---
START_RESOLUTION        :: Resolution.FHD_1080 // used until the player picks another, which is then saved
SETTINGS_FILE           :: "settings.cfg"     // next to the game, in the folder it is started from
SETTINGS_KEY            :: rl.KeyboardKey.S
SETTINGS_BACK_KEY       :: rl.KeyboardKey.ESCAPE
FULLSCREEN_KEY          :: rl.KeyboardKey.F
FULLSCREEN_ANYWHERE_KEY :: rl.KeyboardKey.F11
SETTINGS_UP_KEYS        :: [?]rl.KeyboardKey{.UP, .W}
SETTINGS_DOWN_KEYS      :: [?]rl.KeyboardKey{.DOWN, .S}
SETTINGS_CHANGE_KEYS    :: [?]rl.KeyboardKey{.ENTER, .KP_ENTER, .RIGHT, .D}
SETTINGS_BACKWARD_KEYS  :: [?]rl.KeyboardKey{.LEFT, .A} // change an option the other way

SETTINGS_TITLE       :: "SETTINGS"
SETTINGS_TITLE_Y     :: 200
SETTINGS_TITLE_SIZE  :: 56
SETTINGS_ROW_SIZE    :: rl.Vector2{560, 64}
SETTINGS_FIRST_ROW_Y :: 310
SETTINGS_ROW_GAP     :: 16
SETTINGS_ROW_BORDER  :: 3.0
SETTINGS_ROW_PADDING :: 24
SETTINGS_TEXT_SIZE   :: 28

// --- Data ---
Settings_Option :: enum {
	Fullscreen,
	Resolution,
	Music,
}

@(rodata)
settings_option_labels := [Settings_Option]cstring {
	.Fullscreen = "Fullscreen",
	.Resolution = "Resolution",
	.Music      = "Music",
}

Resolution :: enum {
	HD_720, // the game's own size
	HD_900,
	FHD_1080,
	QHD_1440,
	UHD_2160, // 4K
}

@(rodata)
resolution_sizes := [Resolution][2]i32 {
	.HD_720   = {1280, 720},
	.HD_900   = {1600, 900},
	.FHD_1080 = {1920, 1080},
	.QHD_1440 = {2560, 1440},
	.UHD_2160 = {3840, 2160},
}

// The window and the canvas the game draws into. It lives in main, outside
// Game, so it survives returning to the title.
Display :: struct {
	canvas:     rl.RenderTexture2D,
	resolution: Resolution,
}

// --- Screen ---

// Opens the settings screen with the first option highlighted, remembering
// where to go back to.
open_settings :: proc(game: ^Game) {
	game.settings_return = game.state
	game.settings_selection = .Fullscreen
	game.state = .Settings
}

close_settings :: proc(game: ^Game) {
	game.state = game.settings_return
}

update_settings :: proc(game: ^Game, display: ^Display, audio: ^Audio) {
	if rl.IsKeyPressed(SETTINGS_BACK_KEY) {
		close_settings(game)
		return
	}
	if rl.IsKeyPressed(FULLSCREEN_KEY) {
		change_setting(display, audio, .Fullscreen, 1)
		save_settings(display, audio)
	}

	up_keys, down_keys := SETTINGS_UP_KEYS, SETTINGS_DOWN_KEYS
	change_keys, backward_keys := SETTINGS_CHANGE_KEYS, SETTINGS_BACKWARD_KEYS
	if any_key_pressed(up_keys[:]) do move_settings_selection(game, -1)
	if any_key_pressed(down_keys[:]) do move_settings_selection(game, 1)

	hovered, on_row := settings_option_at(rl.GetMousePosition())
	if on_row && rl.GetMouseDelta() != {} do game.settings_selection = hovered

	changed := true
	if any_key_pressed(change_keys[:]) {
		change_setting(display, audio, game.settings_selection, 1)
	} else if any_key_pressed(backward_keys[:]) {
		change_setting(display, audio, game.settings_selection, -1)
	} else if on_row && rl.IsMouseButtonPressed(.LEFT) {
		game.settings_selection = hovered
		change_setting(display, audio, hovered, 1)
	} else {
		changed = false
	}
	if changed do save_settings(display, audio)
}

// Moves the highlight by `step` options, wrapping round at either end.
move_settings_selection :: proc(game: ^Game, step: int) {
	count := len(Settings_Option)
	game.settings_selection = Settings_Option((int(game.settings_selection) + step + count) % count)
}

// Changes an option: fullscreen and music flip either way, and the
// resolution steps forwards or backwards through the list, wrapping round.
change_setting :: proc(display: ^Display, audio: ^Audio, option: Settings_Option, step: int) {
	switch option {
	case .Fullscreen:
		toggle_fullscreen()
	case .Resolution:
		set_resolution(display, next_resolution(display.resolution, step))
	case .Music:
		audio.music_muted = !audio.music_muted
	}
}

next_resolution :: proc(resolution: Resolution, step: int) -> Resolution {
	count := len(Resolution)
	return Resolution((int(resolution) + step + count) % count)
}

settings_row_rect :: proc(option: Settings_Option) -> rl.Rectangle {
	return {
		x      = (WINDOW_WIDTH - SETTINGS_ROW_SIZE.x) / 2,
		y      = SETTINGS_FIRST_ROW_Y + f32(option) * (SETTINGS_ROW_SIZE.y + SETTINGS_ROW_GAP),
		width  = SETTINGS_ROW_SIZE.x,
		height = SETTINGS_ROW_SIZE.y,
	}
}

// The option under a point, if any.
settings_option_at :: proc(point: rl.Vector2) -> (option: Settings_Option, found: bool) {
	for candidate in Settings_Option {
		if rl.CheckCollisionPointRec(point, settings_row_rect(candidate)) do return candidate, true
	}
	return
}

// Draws the settings over the dimmed room when opened from the pause menu,
// or on the plain background from the title. The highlighted row is lit.
draw_settings_screen :: proc(game: ^Game, display: ^Display, audio: ^Audio) {
	if game.settings_return == .Paused {
		draw_room(game)
		rl.DrawRectangle(0, 0, WINDOW_WIDTH, WINDOW_HEIGHT, PAUSE_OVERLAY_COLOR)
	}
	draw_centered_text(SETTINGS_TITLE, SETTINGS_TITLE_Y, SETTINGS_TITLE_SIZE)

	for option in Settings_Option {
		row := settings_row_rect(option)
		selected := option == game.settings_selection
		rl.DrawRectangleRec(row, selected ? UPGRADE_CARD_HOVER_COLOR : UPGRADE_CARD_COLOR)
		rl.DrawRectangleLinesEx(row, SETTINGS_ROW_BORDER, selected ? UPGRADE_CARD_HOVER_BORDER : UPGRADE_CARD_BORDER_COLOR)

		text_y := i32(row.y + (row.height - SETTINGS_TEXT_SIZE) / 2)
		label_color := selected ? TEXT_COLOR : TITLE_DIM_TEXT_COLOR
		rl.DrawText(settings_option_labels[option], i32(row.x) + SETTINGS_ROW_PADDING, text_y, SETTINGS_TEXT_SIZE, label_color)

		value: cstring
		switch option {
		case .Fullscreen:
			value = rl.IsWindowFullscreen() ? "On" : "Off"
		case .Resolution:
			size := resolution_sizes[display.resolution]
			value = fmt.ctprintf("< %d x %d >", size.x, size.y)
		case .Music:
			value = audio.music_muted ? "Off" : "On"
		}
		value_x := i32(row.x + row.width) - SETTINGS_ROW_PADDING - rl.MeasureText(value, SETTINGS_TEXT_SIZE)
		rl.DrawText(value, value_x, text_y, SETTINGS_TEXT_SIZE, TITLE_KEY_COLOR)
	}
}

// --- Saving ---

// The settings as they are written to SETTINGS_FILE.
Saved_Settings :: struct {
	fullscreen: bool,
	resolution: Resolution,
	music_on:   bool,
}

DEFAULT_SETTINGS :: Saved_Settings{fullscreen = false, resolution = START_RESOLUTION, music_on = true}

// Writes the current settings to SETTINGS_FILE. If it cannot be written, the
// game carries on; the settings just will not be remembered.
save_settings :: proc(display: ^Display, audio: ^Audio) {
	current := Saved_Settings {
		fullscreen = rl.IsWindowFullscreen(),
		resolution = display.resolution,
		music_on   = !audio.music_muted,
	}
	text := settings_to_text(current)
	rl.SaveFileText(SETTINGS_FILE, raw_data(text))
}

// Reads SETTINGS_FILE, or gives the defaults if there is none yet.
load_settings :: proc() -> Saved_Settings {
	if !rl.FileExists(SETTINGS_FILE) do return DEFAULT_SETTINGS
	data := rl.LoadFileText(SETTINGS_FILE)
	if data == nil do return DEFAULT_SETTINGS
	defer rl.UnloadFileText(data)
	return parse_settings(string(cstring(data)))
}

// Puts the loaded settings into effect when the game starts. Muted music
// starts silent instead of fading out from full.
apply_settings :: proc(display: ^Display, audio: ^Audio, settings: Saved_Settings) {
	set_resolution(display, settings.resolution)
	audio.music_muted = !settings.music_on
	if audio.music_muted && audio.has_music {
		audio.music_volume = 0
		rl.SetMusicVolume(audio.music, 0)
	}
	if settings.fullscreen != rl.IsWindowFullscreen() do toggle_fullscreen()
}

// One "name=value" line per setting, with a terminating zero so raylib can
// write it as a C string. Built with the temp allocator.
settings_to_text :: proc(settings: Saved_Settings) -> string {
	size := resolution_sizes[settings.resolution]
	return fmt.tprintf(
		"fullscreen=%v\nresolution=%dx%d\nmusic=%v\n\x00",
		settings.fullscreen, size.x, size.y, settings.music_on,
	)
}

// Reads the lines written by settings_to_text. Anything missing, unknown or
// misspelled keeps its default, so an old or hand-edited file never breaks
// the game.
parse_settings :: proc(text: string) -> Saved_Settings {
	settings := DEFAULT_SETTINGS
	rest := text
	for line in strings.split_lines_iterator(&rest) {
		name, _, value := strings.partition(strings.trim_space(line), "=")
		switch strings.trim_space(name) {
		case "fullscreen":
			settings.fullscreen = strings.trim_space(value) == "true"
		case "music":
			settings.music_on = strings.trim_space(value) != "false"
		case "resolution":
			for size, resolution in resolution_sizes {
				if strings.trim_space(value) == fmt.tprintf("%dx%d", size.x, size.y) do settings.resolution = resolution
			}
		}
	}
	return settings
}

// --- Window ---

// Creates the window's canvas at the starting resolution.
load_display :: proc(display: ^Display) {
	display.resolution = START_RESOLUTION
	load_canvas(display)
}

unload_display :: proc(display: ^Display) {
	rl.UnloadRenderTexture(display.canvas)
}

load_canvas :: proc(display: ^Display) {
	size := resolution_sizes[display.resolution]
	display.canvas = rl.LoadRenderTexture(size.x, size.y)
	rl.SetTextureFilter(display.canvas.texture, .BILINEAR)
}

// Switches to another resolution by making a new canvas. The window keeps
// its size; the new canvas is scaled to fit it.
set_resolution :: proc(display: ^Display, resolution: Resolution) {
	if resolution == display.resolution do return
	display.resolution = resolution
	rl.UnloadRenderTexture(display.canvas)
	load_canvas(display)
}

// Switches between a window of the game's own size and fullscreen at the
// monitor's size. The window is resized to match first, so fullscreen uses
// the monitor's own resolution instead of changing it.
toggle_fullscreen :: proc() {
	if rl.IsWindowFullscreen() {
		rl.ToggleFullscreen()
		rl.SetWindowSize(WINDOW_WIDTH, WINDOW_HEIGHT)
	} else {
		monitor := rl.GetCurrentMonitor()
		rl.SetWindowSize(rl.GetMonitorWidth(monitor), rl.GetMonitorHeight(monitor))
		rl.ToggleFullscreen()
	}
}

// How many canvas pixels there are per game unit in whatever is being drawn
// into right now: 1 into a 1280x720 canvas, 1.5 into 1920x1080, 3 into 4K.
canvas_scale :: proc() -> f32 {
	return f32(rlgl.GetFramebufferWidth()) / WINDOW_WIDTH
}

// Scales everything drawn after it from game units to canvas pixels. raylib
// resets this when a texture or a camera begins or ends, so it is applied
// again after each.
apply_canvas_scale :: proc() {
	scale := canvas_scale()
	rlgl.Scalef(scale, scale, 1)
}

// A camera in game units, adjusted to draw at the canvas's resolution.
scale_camera :: proc(camera: rl.Camera2D) -> rl.Camera2D {
	scale := canvas_scale()
	scaled := camera
	scaled.offset *= scale
	scaled.zoom *= scale
	return scaled
}

// Where the canvas goes on a screen of the given size: as large as fits
// without stretching, centered, with bars filling the rest.
canvas_destination :: proc(screen_width, screen_height: f32) -> rl.Rectangle {
	scale := min(screen_width / WINDOW_WIDTH, screen_height / WINDOW_HEIGHT)
	width := WINDOW_WIDTH * scale
	height := WINDOW_HEIGHT * scale
	return {(screen_width - width) / 2, (screen_height - height) / 2, width, height}
}

// Draws the finished canvas to the real window, and scales the mouse so that
// GetMousePosition reports game units on the next frame.
present_canvas :: proc(canvas: rl.RenderTexture2D) {
	destination := canvas_destination(f32(rl.GetScreenWidth()), f32(rl.GetScreenHeight()))
	rl.SetMouseOffset(i32(-destination.x), i32(-destination.y))
	rl.SetMouseScale(WINDOW_WIDTH / destination.width, WINDOW_HEIGHT / destination.height)

	rl.BeginDrawing()
	defer rl.EndDrawing()
	rl.ClearBackground(rl.BLACK)
	// Render textures are stored upside down, hence the negative height.
	width := f32(canvas.texture.width)
	height := f32(canvas.texture.height)
	rl.DrawTexturePro(canvas.texture, {0, 0, width, -height}, destination, {}, 0, rl.WHITE)
}
