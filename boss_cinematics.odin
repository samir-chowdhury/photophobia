package main

import "core:math"
import rl "vendor:raylib"

// Two short scenes around every boss fight.
//
// The intro plays when a boss room opens: the camera starts close on the
// boss with black bars, its name and how to beat it, holds for a moment,
// then pans back to the player. Nothing moves until it ends, and Space, J or
// Enter (A, X or Start) skips it.
//
// The defeat plays when the boss is struck down: its lights fade, it shakes
// harder and harder while the camera closes in, then it bursts in a white
// flash. Nothing can hurt the player meanwhile. After the last boss the run
// is won; after the others, composure is restored and an upgrade is offered
// before the next act.

// --- Tunable values ---
BOSS_INTRO_TIME      :: 2.6  // seconds
BOSS_INTRO_HOLD      :: 1.1  // seconds the camera stays on the Beacon before panning to the player
BOSS_INTRO_ZOOM      :: 1.25
BOSS_TITLE_SIZE      :: 64
BOSS_SUBTITLE_SIZE   :: 24
BOSS_TITLE_GAP       :: 16 // pixels between the name and the subtitle
BOSS_TITLE_FADE      :: 0.4 // seconds the name takes to fade in and out

BOSS_DEFEAT_TIME     :: 2.6 // seconds from the last wick to the end screen
BOSS_SHATTER_AT      :: 1.7 // seconds into the defeat when the Beacon bursts
BOSS_BEAM_FADE_TIME  :: 0.8 // seconds the beams take to die out
BOSS_DEFEAT_ZOOM     :: 1.35
BOSS_DEFEAT_SHAKE    :: 7.0 // pixels the Beacon shakes just before it bursts

#assert(BOSS_INTRO_HOLD < BOSS_INTRO_TIME)
#assert(BOSS_SHATTER_AT < BOSS_DEFEAT_TIME)

// Runs the intro or the defeat if one is playing, and returns true while it
// does, so the room stays frozen. `skip` ends the intro early.
update_boss_cinematics :: proc(game: ^Game, dt: f32, skip: bool) -> (playing: bool) {
	boss := &game.boss
	if boss.intro_left > 0 {
		boss.intro_left = skip ? 0 : max(0, boss.intro_left - dt)
		return true
	}
	if !boss.defeated do return false

	before := boss.defeat_time
	boss.defeat_time += dt
	if before < BOSS_SHATTER_AT && boss.defeat_time >= BOSS_SHATTER_AT do game.events += {.Boss_Shattered}
	if boss.defeat_time >= BOSS_DEFEAT_TIME do finish_boss_fight(game)
	return true
}

// After the defeat: the last boss wins the run. Any other clears its act,
// restoring composure, and offers an upgrade before the next act begins.
finish_boss_fight :: proc(game: ^Game) {
	if game.room >= ROOMS_PER_RUN {
		game.state = .Run_Won
		game.events += {.Run_Won}
		note_run_won(game)
		return
	}
	game.composure = game.stats.composure_max
	game.events += {.Act_Cleared}
	roll_upgrade_offers(game)
	game.state = .Choosing_Upgrade
}

// How far the intro has got, 0 to 1.
boss_intro_progress :: proc(boss: Boss) -> f32 {
	return 1 - boss.intro_left / BOSS_INTRO_TIME
}

// How far the camera has panned from the Beacon back to the player: 0 while
// it holds on the Beacon, easing to 1 at the end of the intro.
boss_intro_pan :: proc(boss: Boss) -> f32 {
	if boss.intro_left <= 0 do return 1
	elapsed := BOSS_INTRO_TIME - boss.intro_left
	return smoothstep((elapsed - BOSS_INTRO_HOLD) / (BOSS_INTRO_TIME - BOSS_INTRO_HOLD))
}

// How strongly the defeat pulls the camera in, 0 to 1.
boss_defeat_pull :: proc(boss: Boss) -> f32 {
	if !boss.defeated do return 0
	return smoothstep(boss.defeat_time / BOSS_SHATTER_AT)
}

// How much of the beams and core light are left during the defeat, 1 to 0.
boss_light_left :: proc(boss: Boss) -> f32 {
	if !boss.defeated do return 1
	return 1 - smoothstep(boss.defeat_time / BOSS_BEAM_FADE_TIME)
}

has_boss_shattered :: proc(boss: Boss) -> bool {
	return boss.defeated && boss.defeat_time >= BOSS_SHATTER_AT
}

// Moves a camera for the cinematics: towards the boss and zoomed in during
// the intro and the defeat, which also shakes it. The caller keeps it inside
// the arena afterwards.
boss_camera_override :: proc(boss: Boss, target: rl.Vector2, zoom: f32) -> (rl.Vector2, f32) {
	pan := boss_intro_pan(boss)
	out_target := boss.position + (target - boss.position) * pan
	out_zoom := BOSS_INTRO_ZOOM + (zoom - BOSS_INTRO_ZOOM) * pan

	pull := boss_defeat_pull(boss)
	out_target += (boss.position - out_target) * pull
	out_zoom += (BOSS_DEFEAT_ZOOM - out_zoom) * pull
	return out_target, out_zoom
}

// The boss's shake during the defeat, growing until it bursts.
boss_shake :: proc(boss: Boss) -> rl.Vector2 {
	if !boss.defeated || has_boss_shattered(boss) do return {}
	t := seconds()
	amount := BOSS_DEFEAT_SHAKE * boss.defeat_time / BOSS_SHATTER_AT
	return {math.sin(t * 47) * amount, math.cos(t * 39) * amount}
}

// How tall the black bars are during the cinematics, 0 to 1: fully down
// while the camera holds on the Beacon, lifting as it pans away, and down
// again for the defeat.
boss_bar_strength :: proc(boss: Boss) -> f32 {
	if boss.intro_left > 0 do return 1 - boss_intro_pan(boss)
	return boss_defeat_pull(boss)
}

// Draws the boss's name and how to beat it in the middle of the screen during
// the intro, fading in and out.
draw_boss_intro_card :: proc(boss: Boss) {
	if boss.intro_left <= 0 do return
	elapsed := BOSS_INTRO_TIME - boss.intro_left
	alpha := min(elapsed / BOSS_TITLE_FADE, boss.intro_left / BOSS_TITLE_FADE, 1)
	block := i32(BOSS_TITLE_SIZE + BOSS_TITLE_GAP + BOSS_SUBTITLE_SIZE)
	y := (WINDOW_HEIGHT - block) / 2 + 150 // below the boss, which the camera centers
	info := boss_info[boss.kind]
	draw_centered_text_color(info.name, y, BOSS_TITLE_SIZE, rl.Fade(TEXT_COLOR, alpha))
	draw_centered_text_color(info.subtitle, y + BOSS_TITLE_SIZE + BOSS_TITLE_GAP, BOSS_SUBTITLE_SIZE, rl.Fade(TITLE_DIM_TEXT_COLOR, alpha))
}
