package main

import "core:fmt"
import "core:strings"
import rl "vendor:raylib"

// The best finished runs, fastest first. A run's time is counted only while
// the player is actually playing (see update_game): it stops on the pause
// menu, the settings, the upgrade choice and the end screens. Each death
// adds DEATH_PENALTY_SECONDS to the time a run is ranked by, so a fast run
// full of deaths can still lose to a slower, cleaner one.
//
// After a win the player types a name (or, with a controller, picks letters
// with the D-pad) and the run takes its place on the board. A run that used
// the debug boss jump is not ranked. The board is saved to LEADERBOARD_FILE,
// written by main like the progress, so the logic never touches the disk.

// --- Tunable values ---
LEADERBOARD_FILE      :: "leaderboard.cfg" // next to the game, in the folder it is started from
LEADERBOARD_SIZE      :: 50
LEADERBOARD_VISIBLE_ROWS :: 12 // rows shown at once; the rest are scrolled to
LEADERBOARD_WHEEL_ROWS   :: 3  // rows one notch of the mouse wheel scrolls
DEATH_PENALTY_SECONDS :: 30
NAME_MAX_LENGTH       :: 12
NAME_DEFAULT          :: "PLAYER" // used when the player saves an empty name
NAME_PAD_LETTERS      :: "ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789 " // what the D-pad cycles through

LEADERBOARD_TITLE_TEXT    :: "LEADERBOARD"
LEADERBOARD_RULE_TEXT     :: "Ranked by total time, plus %d seconds for each death"
LEADERBOARD_EMPTY_TEXT    :: "No runs finished yet."
LEADERBOARD_HELP_TEXT     :: "Esc, Enter or click to go back"
LEADERBOARD_HELP_PAD_TEXT :: "B or A to go back"
LEADERBOARD_SCROLL_TEXT     :: "Up/Down, Page Up/Down or the mouse wheel to scroll    %s"
LEADERBOARD_SCROLL_PAD_TEXT :: "D-pad to scroll    %s"
LEADERBOARD_RANGE_TEXT    :: "%d-%d of %d"
LEADERBOARD_ARROW_SIZE    :: 10 // half the width of the arrows that show there are more rows
LEADERBOARD_ARROW_X       :: LEADERBOARD_RANK_X - 40
LEADERBOARD_RULE_SIZE     :: 20
LEADERBOARD_ROW_SIZE      :: 24
LEADERBOARD_ROW_GAP       :: 10
LEADERBOARD_RULE_GAP      :: 24 // pixels between the rule line and the column headings
// Column positions, from the screen's center. The rank, time, deaths and
// ranked-by columns are right-aligned on theirs; the name starts at its.
LEADERBOARD_RANK_X   :: -250
LEADERBOARD_NAME_X   :: -220
LEADERBOARD_TIME_X   :: 110
LEADERBOARD_DEATHS_X :: 220
LEADERBOARD_TOTAL_X  :: 340

NAME_PROMPT_TEXT   :: "Enter your name for the leaderboard"
NAME_HELP_TEXT     :: "Type your name, Enter to save, Esc to skip"
NAME_HELP_PAD_TEXT :: "D-pad up and down to pick a letter, right for the next, left to erase, A to save, B to skip"
NAME_PROMPT_SIZE   :: 24
NAME_PROMPT_GAP    :: 12 // pixels between the prompt and the box
NAME_BOX_SIZE      :: rl.Vector2{360, 48}
NAME_TEXT_SIZE     :: 28
NAME_CURSOR_BLINK  :: 2.0 // blinks per second
NAME_BLOCK_HEIGHT  :: NAME_PROMPT_SIZE + NAME_PROMPT_GAP + i32(NAME_BOX_SIZE.y)

HUD_TIMER_MARGIN :: 20 // pixels from the top right corner

// --- Data ---
Leaderboard_Entry :: struct {
	name:        [NAME_MAX_LENGTH]u8,
	name_length: int,
	time:        f32, // seconds of play
	deaths:      int,
}

Leaderboard :: struct {
	entries: [LEADERBOARD_SIZE]Leaderboard_Entry, // best first
	count:   int,
}

// What became of the run on the win screen.
Ranking :: enum {
	Naming,   // the player is typing a name
	Placed,   // saved, at game.placed_rank
	Outside,  // saved, but slower than every run on the full board
	Skipped,  // the player chose not to save it
	Unranked, // the debug boss jump was used, so it does not count
}

// The name being typed on the win screen.
Name_Entry :: struct {
	text:   [NAME_MAX_LENGTH]u8,
	length: int,
}

// --- Ranking ---

// The time a run is ranked by: its time plus the penalty for each death.
ranked_time :: proc(entry: Leaderboard_Entry) -> f32 {
	return entry.time + DEATH_PENALTY_SECONDS * f32(entry.deaths)
}

// Reports whether `a` ranks above `b`: a lower ranked time, then fewer
// deaths, then a faster time.
ranks_above :: proc(a, b: Leaderboard_Entry) -> bool {
	if ranked_time(a) != ranked_time(b) do return ranked_time(a) < ranked_time(b)
	if a.deaths != b.deaths do return a.deaths < b.deaths
	return a.time < b.time
}

// Puts a run in its place on the board, pushing slower runs down and the
// slowest off the end if it is full. Returns its place, 0 for first, or -1 if
// it was too slow to make the board. A run that ties one already there goes
// below it.
add_to_leaderboard :: proc(board: ^Leaderboard, entry: Leaderboard_Entry) -> int {
	place := board.count
	for i in 0 ..< board.count {
		if ranks_above(entry, board.entries[i]) {
			place = i
			break
		}
	}
	if place >= LEADERBOARD_SIZE do return -1
	for i := min(board.count, LEADERBOARD_SIZE - 1); i > place; i -= 1 {
		board.entries[i] = board.entries[i - 1]
	}
	board.entries[place] = entry
	board.count = min(board.count + 1, LEADERBOARD_SIZE)
	return place
}

// A board entry for a run. The name keeps only characters that can be shown
// and saved, up to NAME_MAX_LENGTH, and is NAME_DEFAULT if nothing is left.
make_leaderboard_entry :: proc(name: string, time: f32, deaths: int) -> (entry: Leaderboard_Entry) {
	for c in strings.trim_space(name) {
		if entry.name_length >= NAME_MAX_LENGTH do break
		if !is_name_character(c) do continue
		entry.name[entry.name_length] = u8(c)
		entry.name_length += 1
	}
	if entry.name_length == 0 {
		copy(entry.name[:], NAME_DEFAULT)
		entry.name_length = len(NAME_DEFAULT)
	}
	entry.time = max(0, time)
	entry.deaths = max(0, deaths)
	return
}

entry_name :: proc(entry: ^Leaderboard_Entry) -> string {
	return string(entry.name[:entry.name_length])
}

// Printable ASCII, except the "|" the save file separates fields with.
is_name_character :: proc(c: rune) -> bool {
	return c >= ' ' && c <= '~' && c != '|'
}

// A time as whole minutes and seconds, like 12:04. Part seconds are dropped,
// as on a stopwatch; the board still ranks by the exact time.
format_time :: proc(seconds: f32) -> cstring {
	whole := int(max(0, seconds))
	return fmt.ctprintf("%d:%02d", whole / 60, whole % 60)
}

// --- The win screen ---

// After a win, asks for a name unless the debug boss jump was used.
start_ranking :: proc(game: ^Game) {
	game.ranking = game.debug_jumped ? .Unranked : .Naming
	game.name_entry = {}
	game.placed_rank = 0
}

// Typing a name: the keyboard types letters, Backspace erases, Enter saves and
// Esc skips. With a controller the D-pad picks letters instead (see
// NAME_HELP_PAD_TEXT). Each key sends a menu sound event.
update_name_entry :: proc(game: ^Game) {
	entry := &game.name_entry
	pressed := game.input.pressed
	if game.input.using_gamepad {
		if .Up in pressed do cycle_name_letter(entry, 1)
		if .Down in pressed do cycle_name_letter(entry, -1)
		if .Right in pressed do type_name_character(entry, rune(NAME_PAD_LETTERS[0]))
		if .Left in pressed do erase_name_character(entry)
		if pressed & {.Up, .Down, .Left, .Right} != {} do game.events += {.Menu_Move}
		if .Confirm in pressed {
			submit_name(game)
		} else if .Back in pressed {
			skip_naming(game)
		}
		return
	}
	for c := rl.GetCharPressed(); c != 0; c = rl.GetCharPressed() {
		if type_name_character(entry, c) do game.events += {.Menu_Move}
	}
	if rl.IsKeyPressed(.BACKSPACE) || rl.IsKeyPressedRepeat(.BACKSPACE) {
		erase_name_character(entry)
		game.events += {.Menu_Move}
	}
	if rl.IsKeyPressed(.ENTER) || rl.IsKeyPressed(.KP_ENTER) {
		submit_name(game)
	} else if rl.IsKeyPressed(.ESCAPE) {
		skip_naming(game)
	}
}

// Adds a character to the end of the name, if it fits and can be shown.
// Returns true if it was added.
type_name_character :: proc(entry: ^Name_Entry, c: rune) -> bool {
	if entry.length >= NAME_MAX_LENGTH || !is_name_character(c) do return false
	entry.text[entry.length] = u8(c)
	entry.length += 1
	return true
}

erase_name_character :: proc(entry: ^Name_Entry) {
	entry.length = max(0, entry.length - 1)
}

// Changes the last letter to the next (or previous) one in NAME_PAD_LETTERS,
// wrapping round, starting a name with the first letter if it is empty.
cycle_name_letter :: proc(entry: ^Name_Entry, step: int) {
	if entry.length == 0 {
		type_name_character(entry, rune(NAME_PAD_LETTERS[0]))
		return
	}
	letters := NAME_PAD_LETTERS
	current := strings.index_byte(letters, entry.text[entry.length - 1])
	if current < 0 do current = 0
	entry.text[entry.length - 1] = letters[step_menu(current, step, len(letters))]
}

name_entry_text :: proc(entry: ^Name_Entry) -> string {
	return string(entry.text[:entry.length])
}

// Saves the run under the typed name and remembers where it placed.
submit_name :: proc(game: ^Game) {
	entry := make_leaderboard_entry(name_entry_text(&game.name_entry), game.run_time, game.deaths)
	place := add_to_leaderboard(&game.leaderboard, entry)
	if place >= 0 {
		game.ranking = .Placed
		game.placed_rank = place + 1
		game.leaderboard_changed = true
	} else {
		game.ranking = .Outside
	}
	game.events += {.Menu_Select}
}

skip_naming :: proc(game: ^Game) {
	game.ranking = .Skipped
	game.events += {.Menu_Back}
}

// The line on the win screen about where the run placed, or "" while the
// player is still typing a name.
ranking_summary :: proc(game: ^Game) -> cstring {
	switch game.ranking {
	case .Naming:   return ""
	case .Placed:   return fmt.ctprintf("Rank %d on the leaderboard", game.placed_rank)
	case .Outside:  return fmt.ctprintf("Not fast enough for the top %d this time", LEADERBOARD_SIZE)
	case .Skipped:  return "Not saved to the leaderboard"
	case .Unranked: return "Not ranked: the debug boss jump was used"
	}
	return ""
}

// The line about the run's time and deaths.
run_summary :: proc(game: ^Game) -> cstring {
	return fmt.ctprintf("Time %s    Deaths %d", format_time(game.run_time), game.deaths)
}

// --- The leaderboard page ---

// Opens the board over the title or win screen, scrolled so the row at
// `highlight` (a rank, or 0 for none) is in the middle when it can be.
open_leaderboard :: proc(game: ^Game, highlight := 0) {
	game.leaderboard_open = true
	game.leaderboard_scroll = 0
	if highlight > 0 {
		game.leaderboard_scroll = clamp_leaderboard_scroll(highlight - 1 - LEADERBOARD_VISIBLE_ROWS / 2, game.leaderboard.count)
	}
}

// Scrolls with Up and Down, Page Up and Page Down, and the mouse wheel, and
// closes the board on Esc, Enter, a click, or B, A or Start.
update_leaderboard_page :: proc(game: ^Game) {
	pressed := game.input.pressed
	if .Pause in pressed || .Back in pressed || .Confirm in pressed || rl.IsMouseButtonPressed(.LEFT) {
		game.leaderboard_open = false
		game.events += {.Menu_Back}
		return
	}
	step := 0
	if .Up in pressed || rl.IsKeyPressedRepeat(.UP) || rl.IsKeyPressedRepeat(.W) do step -= 1
	if .Down in pressed || rl.IsKeyPressedRepeat(.DOWN) || rl.IsKeyPressedRepeat(.S) do step += 1
	if rl.IsKeyPressed(.PAGE_UP) || rl.IsKeyPressedRepeat(.PAGE_UP) do step -= LEADERBOARD_VISIBLE_ROWS
	if rl.IsKeyPressed(.PAGE_DOWN) || rl.IsKeyPressedRepeat(.PAGE_DOWN) do step += LEADERBOARD_VISIBLE_ROWS
	wheel := rl.GetMouseWheelMove()
	if wheel > 0 do step -= LEADERBOARD_WHEEL_ROWS
	if wheel < 0 do step += LEADERBOARD_WHEEL_ROWS
	scroll_leaderboard(game, step)
}

// Moves the board `step` rows down (up if negative), sending a menu sound
// event if it moved.
scroll_leaderboard :: proc(game: ^Game, step: int) {
	scroll := clamp_leaderboard_scroll(game.leaderboard_scroll + step, game.leaderboard.count)
	if scroll != game.leaderboard_scroll do game.events += {.Menu_Move}
	game.leaderboard_scroll = scroll
}

// Keeps the first row shown between the top and the last full page.
clamp_leaderboard_scroll :: proc(scroll, count: int) -> int {
	return clamp(scroll, 0, max(0, count - LEADERBOARD_VISIBLE_ROWS))
}

// The height of everything on the page, to center it. A board too long to
// show at once has an extra help line about scrolling.
leaderboard_page_height :: proc(rows: int, scrollable: bool) -> i32 {
	extra: i32 = scrollable ? MENU_HELP_SIZE + LEADERBOARD_ROW_GAP : 0
	return extra + MENU_TITLE_SIZE + MENU_TITLE_GAP + LEADERBOARD_RULE_SIZE + LEADERBOARD_RULE_GAP + i32(rows + 1) * (LEADERBOARD_ROW_SIZE + LEADERBOARD_ROW_GAP) - LEADERBOARD_ROW_GAP + MENU_HELP_GAP + MENU_HELP_SIZE
}

// Draws the board: a heading row, then up to LEADERBOARD_VISIBLE_ROWS runs
// from `scroll` on, best first, with the row at `highlight` (a rank, or 0
// for none) picked out. Arrows show when there are more rows above or below.
draw_leaderboard_page :: proc(board: ^Leaderboard, highlight, scroll: int, gamepad: bool) {
	first := clamp_leaderboard_scroll(scroll, board.count)
	last := min(board.count, first + LEADERBOARD_VISIBLE_ROWS)
	rows := max(last - first, 1) // the empty board still has its one line of text
	y := (WINDOW_HEIGHT - leaderboard_page_height(rows, board.count > LEADERBOARD_VISIBLE_ROWS)) / 2
	draw_centered_text(LEADERBOARD_TITLE_TEXT, y, MENU_TITLE_SIZE)
	y += MENU_TITLE_SIZE + MENU_TITLE_GAP
	draw_centered_text_color(fmt.ctprintf(LEADERBOARD_RULE_TEXT, DEATH_PENALTY_SECONDS), y, LEADERBOARD_RULE_SIZE, TITLE_DIM_TEXT_COLOR)
	y += LEADERBOARD_RULE_SIZE + LEADERBOARD_RULE_GAP

	draw_leaderboard_row(y, "#", "Name", "Time", "Deaths", "Ranked by", TITLE_DIM_TEXT_COLOR)
	y += LEADERBOARD_ROW_SIZE + LEADERBOARD_ROW_GAP
	if board.count == 0 {
		draw_centered_text(LEADERBOARD_EMPTY_TEXT, y, LEADERBOARD_ROW_SIZE)
		y += LEADERBOARD_ROW_SIZE + LEADERBOARD_ROW_GAP
	}
	rows_top := y
	for i in first ..< last {
		entry := &board.entries[i]
		color := i + 1 == highlight ? TITLE_KEY_COLOR : TEXT_COLOR
		name := strings.clone_to_cstring(entry_name(entry), context.temp_allocator)
		draw_leaderboard_row(y, fmt.ctprintf("%d", i + 1), name, format_time(entry.time), fmt.ctprintf("%d", entry.deaths), format_time(ranked_time(entry^)), color)
		y += LEADERBOARD_ROW_SIZE + LEADERBOARD_ROW_GAP
	}
	if first > 0 do draw_scroll_arrow(rows_top, true)
	if last < board.count do draw_scroll_arrow(y - LEADERBOARD_ROW_GAP - LEADERBOARD_ROW_SIZE, false)

	y += MENU_HELP_GAP - LEADERBOARD_ROW_GAP
	help: cstring = gamepad ? LEADERBOARD_HELP_PAD_TEXT : LEADERBOARD_HELP_TEXT
	if board.count > LEADERBOARD_VISIBLE_ROWS {
		range := fmt.tprintf(LEADERBOARD_RANGE_TEXT, first + 1, last, board.count)
		help = fmt.ctprintf(gamepad ? LEADERBOARD_SCROLL_PAD_TEXT : LEADERBOARD_SCROLL_TEXT, range)
		draw_centered_text_color(help, y, MENU_HELP_SIZE, TITLE_DIM_TEXT_COLOR)
		y += MENU_HELP_SIZE + LEADERBOARD_ROW_GAP
		help = gamepad ? LEADERBOARD_HELP_PAD_TEXT : LEADERBOARD_HELP_TEXT
	}
	draw_centered_text_color(help, y, MENU_HELP_SIZE, TITLE_DIM_TEXT_COLOR)
}

// A small triangle left of the row starting at `y`, pointing up or down.
draw_scroll_arrow :: proc(y: i32, up: bool) {
	x := f32(WINDOW_WIDTH / 2 + LEADERBOARD_ARROW_X)
	top := f32(y) + (LEADERBOARD_ROW_SIZE - 2 * LEADERBOARD_ARROW_SIZE) / 2
	bottom := top + 2 * LEADERBOARD_ARROW_SIZE
	half := f32(LEADERBOARD_ARROW_SIZE)
	if up {
		rl.DrawTriangle({x, top}, {x - half, bottom}, {x + half, bottom}, TITLE_DIM_TEXT_COLOR)
	} else {
		rl.DrawTriangle({x - half, top}, {x, bottom}, {x + half, top}, TITLE_DIM_TEXT_COLOR)
	}
}

draw_leaderboard_row :: proc(y: i32, rank, name, time, deaths, total: cstring, color: rl.Color) {
	center: i32 = WINDOW_WIDTH / 2
	size: i32 = LEADERBOARD_ROW_SIZE
	right_aligned :: proc(text: cstring, right, y, size: i32, color: rl.Color) {
		rl.DrawText(text, right - rl.MeasureText(text, size), y, size, color)
	}
	right_aligned(rank, center + LEADERBOARD_RANK_X, y, size, color)
	rl.DrawText(name, center + LEADERBOARD_NAME_X, y, size, color)
	right_aligned(time, center + LEADERBOARD_TIME_X, y, size, color)
	right_aligned(deaths, center + LEADERBOARD_DEATHS_X, y, size, color)
	right_aligned(total, center + LEADERBOARD_TOTAL_X, y, size, color)
}

// Draws the prompt and the box the name is typed into, with a blinking
// cursor, starting at `top`.
draw_name_entry :: proc(entry: ^Name_Entry, top: i32) {
	draw_centered_text_color(NAME_PROMPT_TEXT, top, NAME_PROMPT_SIZE, TITLE_DIM_TEXT_COLOR)
	box := rl.Rectangle{(WINDOW_WIDTH - NAME_BOX_SIZE.x) / 2, f32(top + NAME_PROMPT_SIZE + NAME_PROMPT_GAP), NAME_BOX_SIZE.x, NAME_BOX_SIZE.y}
	rl.DrawRectangleRec(box, UPGRADE_CARD_HOVER_COLOR)
	rl.DrawRectangleLinesEx(box, MENU_BOX_BORDER, UPGRADE_CARD_HOVER_BORDER)

	blink := int(rl.GetTime() * NAME_CURSOR_BLINK) % 2 == 0
	text := fmt.ctprintf("%s%s", name_entry_text(entry), blink ? "_" : " ")
	text_y := i32(box.y + (box.height - NAME_TEXT_SIZE) / 2)
	draw_centered_text(text, text_y, NAME_TEXT_SIZE)
}

// The run's time and deaths in the top right corner while playing.
draw_run_timer :: proc(game: ^Game) {
	text := run_summary(game)
	x := WINDOW_WIDTH - HUD_TIMER_MARGIN - rl.MeasureText(text, HUD_FONT_SIZE)
	rl.DrawText(text, x, HUD_TIMER_MARGIN, HUD_FONT_SIZE, TEXT_COLOR)
}

// --- Saving ---

save_leaderboard :: proc(board: ^Leaderboard) {
	text := leaderboard_to_text(board)
	rl.SaveFileText(LEADERBOARD_FILE, raw_data(text))
}

// Reads LEADERBOARD_FILE, or starts empty if there is none yet.
load_leaderboard :: proc() -> Leaderboard {
	if !rl.FileExists(LEADERBOARD_FILE) do return {}
	data := rl.LoadFileText(LEADERBOARD_FILE)
	if data == nil do return {}
	defer rl.UnloadFileText(data)
	return parse_leaderboard(string(cstring(data)))
}

// One "name|hundredths of a second|deaths" line per run, best first, with a
// terminating zero so raylib can write it as a C string. Built with the temp
// allocator.
leaderboard_to_text :: proc(board: ^Leaderboard) -> string {
	text: strings.Builder
	strings.builder_init(&text, context.temp_allocator)
	for &entry in board.entries[:board.count] {
		fmt.sbprintf(&text, "%s|%d|%d\n", entry_name(&entry), int(entry.time * 100 + 0.5), entry.deaths)
	}
	strings.write_byte(&text, 0)
	return strings.to_string(text)
}

// Reads the lines written by leaderboard_to_text, skipping any that are
// broken, and ranks them again so the file's order does not matter.
parse_leaderboard :: proc(text: string) -> (board: Leaderboard) {
	rest := text
	for line in strings.split_lines_iterator(&rest) {
		fields := strings.split(strings.trim_space(line), "|", context.temp_allocator)
		if len(fields) != 3 do continue
		hundredths := parse_small_number(fields[1])
		deaths := parse_small_number(fields[2])
		if hundredths == 0 && fields[1] != "0" do continue
		add_to_leaderboard(&board, make_leaderboard_entry(fields[0], f32(hundredths) / 100, deaths))
	}
	return
}
