package main

import "core:fmt"
import "core:strings"
import rl "vendor:raylib"

// What the player has achieved across all their runs: the furthest room
// reached and the number of runs won. It unlocks new upgrades for every run
// after (see Unlock_Rule in upgrades.odin), and is saved to PROGRESS_FILE so
// it carries over between launches.
//
// Game logic only changes game.progress and marks it as changed; main writes
// the file, so the logic (and the tests) never touch the disk.

// --- Tunable values ---
PROGRESS_FILE :: "progress.cfg" // next to the game, in the folder it is started from

// --- Data ---
Progress :: struct {
	best_room:     int,
	wins:          int,
	tutorial_done: bool, // the tutorial was finished once, so Start run skips it
}

// Reports whether everything an upgrade asks for has been achieved.
is_upgrade_unlocked :: proc(progress: Progress, upgrade: Upgrade) -> bool {
	rule := upgrade_info[upgrade].unlock
	return progress.best_room >= rule.room && progress.wins >= rule.wins
}

unlocked_upgrades :: proc(progress: Progress) -> (unlocked: bit_set[Upgrade]) {
	for upgrade in Upgrade {
		if is_upgrade_unlocked(progress, upgrade) do unlocked += {upgrade}
	}
	return
}

// Records progress made in the current run, remembering any upgrades it
// unlocks so the end screen can announce them.
update_progress :: proc(game: ^Game, new_progress: Progress) {
	if new_progress == game.progress do return
	before := unlocked_upgrades(game.progress)
	game.progress = new_progress
	game.newly_unlocked += unlocked_upgrades(new_progress) - before
	game.progress_changed = true
}

// Called whenever a room starts, so reaching a room counts even if the run
// ends there.
note_room_reached :: proc(game: ^Game) {
	progress := game.progress
	progress.best_room = max(progress.best_room, game.room)
	update_progress(game, progress)
}

note_run_won :: proc(game: ^Game) {
	progress := game.progress
	progress.wins += 1
	update_progress(game, progress)
}

// --- Saving ---

save_progress :: proc(progress: Progress) {
	text := progress_to_text(progress)
	rl.SaveFileText(PROGRESS_FILE, raw_data(text))
}

// Reads PROGRESS_FILE, or starts from nothing if there is none yet.
load_progress :: proc() -> Progress {
	if !rl.FileExists(PROGRESS_FILE) do return {}
	data := rl.LoadFileText(PROGRESS_FILE)
	if data == nil do return {}
	defer rl.UnloadFileText(data)
	return parse_progress(string(cstring(data)))
}

// One "name=value" line each, with a terminating zero so raylib can write it
// as a C string. Built with the temp allocator.
progress_to_text :: proc(progress: Progress) -> string {
	return fmt.tprintf("best_room=%d\nwins=%d\ntutorial_done=%d\n\x00", progress.best_room, progress.wins, progress.tutorial_done ? 1 : 0)
}

// Reads the lines written by progress_to_text. Anything missing or broken
// counts as zero, and numbers are kept within sensible bounds.
parse_progress :: proc(text: string) -> (progress: Progress) {
	rest := text
	for line in strings.split_lines_iterator(&rest) {
		name, _, value := strings.partition(strings.trim_space(line), "=")
		number := parse_small_number(strings.trim_space(value))
		switch strings.trim_space(name) {
		case "best_room": progress.best_room = clamp(number, 0, ROOMS_PER_RUN)
		case "wins":      progress.wins = max(0, number)
		case "tutorial_done": progress.tutorial_done = number == 1
		}
	}
	return
}

// A non-negative whole number of up to nine digits, or 0 if the text is not one.
parse_small_number :: proc(text: string) -> int {
	if len(text) == 0 || len(text) > 9 do return 0
	number := 0
	for c in text {
		if c < '0' || c > '9' do return 0
		number = number * 10 + int(c - '0')
	}
	return number
}

// A short line about the player's progress for the title screen, or "" before
// the first run.
progress_summary :: proc(progress: Progress) -> cstring {
	if progress.best_room == 0 do return ""
	unlocked := card(unlocked_upgrades(progress))
	return fmt.ctprintf(
		"Best: room %d of %d    Wins: %d    Upgrades unlocked: %d of %d",
		progress.best_room, ROOMS_PER_RUN, progress.wins, unlocked, len(Upgrade),
	)
}

// The names of the upgrades unlocked this run, for the end screen, or "" if
// none were.
unlocked_summary :: proc(unlocked: bit_set[Upgrade]) -> cstring {
	if unlocked == {} do return ""
	names: strings.Builder
	strings.builder_init(&names, context.temp_allocator)
	strings.write_string(&names, card(unlocked) == 1 ? "New upgrade unlocked: " : "New upgrades unlocked: ")
	first := true
	for upgrade in unlocked {
		if !first do strings.write_string(&names, ", ")
		strings.write_string(&names, string(upgrade_info[upgrade].name))
		first = false
	}
	return strings.to_cstring(&names)
}
