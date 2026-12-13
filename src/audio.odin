package main

import "core:math"
import "core:math/rand"
import rl "vendor:raylib"

// Sound effects are generated in code: each game event has a short sound built
// from a few "tones" when the game starts. The drain hum is generated
// continuously while the game runs, so it can fade in and out smoothly as the
// player enters and leaves the light. The background music is the only audio
// file, streamed from disk and looped.
//
// To replace a generated sound with a recorded one later, change only the
// matching entry in load_audio, for example to rl.LoadSound("assets/dash.wav").

// --- Tunable values ---
SAMPLE_RATE   :: 44100
MASTER_VOLUME :: 0.8

// The path is relative to the folder the game is started from, which is the
// project folder with `odin run src`. If the file is missing, the game runs
// without music.
MUSIC_PATH         :: "assets/music/background.mp3"
MUSIC_VOLUME       :: 0.5  // 0..1, under MASTER_VOLUME
MUSIC_PAUSE_VOLUME :: 0.25 // quieter while paused, so the pause is noticeable
MUSIC_FADE_RATE    :: 3.0  // how fast the music follows its target volume, per second

HUM_VOLUME        :: 0.35 // loudness of the drain hum at full strength
HUM_FADE_RATE     :: 4.0  // how fast the hum follows the light, per second
// Laptop speakers barely play anything below about 100 Hz, so the hum stays
// above that rather than being a deep rumble only headphones would carry.
HUM_LOW_FREQ      :: 110.0 // Hz, an A
HUM_HIGH_FREQ     :: 165.0 // Hz, a fifth above, which makes the drone feel uneasy
HUM_NOISE_SMOOTH  :: 0.02 // 0..1, lower makes the hum's hiss darker and softer
HUM_BUFFER_FRAMES :: 2048 // about 46 ms of audio per refill

// --- Data ---
Waveform :: enum {
	Sine,
	Triangle,
	Square,
	Noise,
}

// One sound layer. A tone can slide in pitch from start_freq to end_freq, and
// it fades in over `attack` seconds, then fades out until `duration` ends.
// Noise ignores the frequencies.
Tone :: struct {
	waveform:   Waveform,
	start_freq: f32, // Hz
	end_freq:   f32, // Hz
	delay:      f32, // seconds after the sound starts
	duration:   f32, // seconds, not counting the delay
	volume:     f32, // 0..1
	attack:     f32, // seconds
}

Audio :: struct {
	ready:        bool,
	sounds:       [Game_Event]rl.Sound,
	music:        rl.Music,
	has_music:    bool, // false if the music file could not be loaded
	music_volume: f32,  // current loudness, eased towards the target each frame
	music_muted:  bool, // switched in the settings; the music keeps playing silently so it resumes in place
	hum:          rl.AudioStream,
	hum_volume:   f32,    // current loudness, eased towards the target each frame
	hum_phases:   [2]f32, // where each hum sine wave is in its cycle, 0..1
	hum_noise:    f32,    // last smoothed noise value, so the hiss continues between buffers
	hum_buffer:   [HUM_BUFFER_FRAMES]i16,
}

// The tones that make up each event's sound.
@(rodata)
event_tones := [Game_Event][]Tone {
	// A falling whoosh.
	.Dash = {
		{.Noise, 0, 0, 0, 0.16, 0.25, 0.005},
		{.Sine, 600, 200, 0, 0.15, 0.25, 0.005},
	},
	// Two bell-like notes.
	.Shard_Collected = {
		{.Sine, 880, 880, 0, 0.25, 0.3, 0.003},
		{.Sine, 1320, 1320, 0.07, 0.3, 0.25, 0.003},
	},
	// A rising major chord, one note at a time.
	.Exit_Unlocked = {
		{.Triangle, 523, 523, 0, 0.25, 0.3, 0.005},
		{.Triangle, 659, 659, 0.08, 0.25, 0.3, 0.005},
		{.Triangle, 784, 784, 0.16, 0.35, 0.3, 0.005},
	},
	// Two rising notes, like the exit opening but smaller.
	.Gate_Opened = {
		{.Triangle, 587, 587, 0, 0.2, 0.25, 0.005},
		{.Triangle, 880, 880, 0.08, 0.3, 0.25, 0.005},
	},
	// Two sharp rising blips, like the "!" above the enemy.
	.Enemy_Spotted = {
		{.Square, 440, 880, 0, 0.09, 0.15, 0.002},
		{.Square, 440, 880, 0.1, 0.09, 0.15, 0.002},
	},
	// A sharp whoosh: a burst of air, a high tone sliding down like a blade
	// cutting through it, and a low body so it carries over the music.
	.Attack = {
		{.Noise, 0, 0, 0, 0.14, 0.4, 0.008},
		{.Sine, 1400, 350, 0, 0.12, 0.3, 0.003},
		{.Triangle, 260, 130, 0, 0.09, 0.25, 0.002},
	},
	// A dull thud.
	.Shade_Hit = {
		{.Sine, 180, 90, 0, 0.12, 0.4, 0.002},
		{.Noise, 0, 0, 0, 0.05, 0.2, 0.002},
	},
	// A falling wail as the shade fades, then a soft rising note for the
	// health it gives back.
	.Shade_Killed = {
		{.Triangle, 440, 150, 0, 0.3, 0.3, 0.005},
		{.Noise, 0, 0, 0, 0.2, 0.15, 0.01},
		{.Sine, 660, 990, 0.15, 0.25, 0.22, 0.01},
	},
	// A deep boom with a long tail and a high note that rings out over the
	// slow motion. It plays on top of the usual Shade_Killed sound.
	.Last_Shade_Killed = {
		{.Sine, 90, 40, 0, 0.9, 0.45, 0.004},
		{.Noise, 0, 0, 0, 0.5, 0.2, 0.004},
		{.Triangle, 330, 495, 0.2, 0.8, 0.18, 0.05},
	},
	// A dry flutter and a soft pop as a moth is swatted.
	.Moth_Killed = {
		{.Noise, 0, 0, 0, 0.1, 0.25, 0.002},
		{.Sine, 1300, 500, 0, 0.12, 0.2, 0.002},
	},
	// A harsh, low buzz.
	.Player_Hurt = {
		{.Square, 150, 100, 0, 0.18, 0.2, 0.002},
		{.Noise, 0, 0, 0, 0.1, 0.2, 0.002},
	},
	// A hiss and a falling tone, like blowing out a candle.
	.Wick_Snuffed = {
		{.Noise, 0, 0, 0, 0.35, 0.3, 0.01},
		{.Sine, 220, 110, 0, 0.4, 0.3, 0.005},
	},
	// A soft rising whoosh as a candle catches.
	.Candle_Lit = {
		{.Noise, 0, 0, 0, 0.4, 0.3, 0.03},
		{.Triangle, 150, 300, 0, 0.4, 0.22, 0.02},
	},
	// Two sharp rising notes: the Lamplighter has seen you.
	.Boss_Alerted = {
		{.Square, 440, 440, 0, 0.12, 0.14, 0.002},
		{.Square, 660, 660, 0.13, 0.18, 0.14, 0.002},
	},
	// A dull, empty knock: the strike reached the boss but did nothing.
	.Boss_Blocked = {
		{.Noise, 0, 0, 0, 0.06, 0.25, 0.002},
		{.Square, 140, 120, 0, 0.1, 0.1, 0.002},
	},
	// The run's rising chord, shorter, between acts.
	.Act_Cleared = {
		{.Triangle, 392, 392, 0, 0.4, 0.22, 0.005},
		{.Triangle, 523, 523, 0.12, 0.5, 0.22, 0.005},
	},
	// A glassy crack and a falling hum as the last wick goes out and the
	// Beacon's light shrinks back.
	.Boss_Exposed = {
		{.Noise, 0, 0, 0, 0.3, 0.3, 0.003},
		{.Triangle, 660, 165, 0, 0.9, 0.25, 0.01},
		{.Sine, 110, 70, 0.1, 0.8, 0.25, 0.05},
	},
	// A heavy, ringing clang as a strike lands on a boss.
	.Boss_Hit = {
		{.Noise, 0, 0, 0, 0.08, 0.3, 0.002},
		{.Square, 220, 180, 0, 0.25, 0.12, 0.002},
		{.Sine, 880, 820, 0, 0.5, 0.18, 0.003},
	},
	// A low rumble as a boss is struck down and starts to fail.
	.Boss_Defeated = {
		{.Sine, 70, 45, 0, 1.6, 0.4, 0.2},
		{.Noise, 0, 0, 0, 1.4, 0.15, 0.3},
	},
	// A deep boom and a shattering hiss as a boss bursts.
	.Boss_Shattered = {
		{.Sine, 120, 30, 0, 1.8, 0.45, 0.004},
		{.Noise, 0, 0, 0, 1.2, 0.3, 0.004},
		{.Triangle, 880, 220, 0.05, 0.8, 0.15, 0.01},
	},
	// A bright upward slide.
	.Upgrade_Chosen = {
		{.Sine, 660, 990, 0, 0.2, 0.3, 0.005},
		{.Triangle, 990, 990, 0.1, 0.3, 0.25, 0.005},
	},
	// A long, low fall.
	.Game_Over = {
		{.Triangle, 330, 110, 0, 1.0, 0.35, 0.01},
		{.Sine, 165, 55, 0, 1.2, 0.35, 0.01},
	},
	// A four-note rising chord.
	.Run_Won = {
		{.Triangle, 523, 523, 0, 0.5, 0.25, 0.005},
		{.Triangle, 659, 659, 0.12, 0.5, 0.25, 0.005},
		{.Triangle, 784, 784, 0.24, 0.5, 0.25, 0.005},
		{.Triangle, 1047, 1047, 0.36, 0.7, 0.25, 0.005},
	},
	// A short, soft tick, quiet enough to hear on every step through a menu.
	.Menu_Move = {
		{.Sine, 1100, 1000, 0, 0.05, 0.16, 0.002},
	},
	// A bright two-note click.
	.Menu_Select = {
		{.Triangle, 660, 660, 0, 0.08, 0.22, 0.002},
		{.Triangle, 990, 990, 0.05, 0.12, 0.22, 0.002},
	},
	// A soft falling note, the reverse of picking.
	.Menu_Back = {
		{.Triangle, 660, 440, 0, 0.12, 0.2, 0.002},
	},
}

// Opens the audio device and builds every sound. If there is no audio device,
// the game still runs, silently.
load_audio :: proc(audio: ^Audio) {
	rl.InitAudioDevice()
	audio.ready = rl.IsAudioDeviceReady()
	if !audio.ready do return
	rl.SetMasterVolume(MASTER_VOLUME)

	for tones, event in event_tones {
		audio.sounds[event] = load_generated_sound(tones)
	}

	// Loaded before the hum changes the default stream buffer size, so the
	// music keeps raylib's larger default buffer.
	audio.music = rl.LoadMusicStream(MUSIC_PATH)
	audio.has_music = rl.IsMusicValid(audio.music)
	if audio.has_music {
		audio.music.looping = true
		audio.music_volume = MUSIC_VOLUME
		rl.SetMusicVolume(audio.music, MUSIC_VOLUME)
		rl.PlayMusicStream(audio.music)
	}

	rl.SetAudioStreamBufferSizeDefault(HUM_BUFFER_FRAMES)
	audio.hum = rl.LoadAudioStream(SAMPLE_RATE, 16, 1)
	rl.PlayAudioStream(audio.hum)
}

unload_audio :: proc(audio: ^Audio) {
	if audio.ready {
		for sound in audio.sounds do rl.UnloadSound(sound)
		rl.UnloadAudioStream(audio.hum)
		if audio.has_music do rl.UnloadMusicStream(audio.music)
	}
	rl.CloseAudioDevice()
}

// Plays the sounds for this frame's events and keeps the music and the drain
// hum fed.
update_audio :: proc(audio: ^Audio, game: ^Game, dt: f32) {
	if !audio.ready do return

	for event in game.events do rl.PlaySound(audio.sounds[event])

	// raylib streams music in pieces, so it must be topped up every frame.
	if audio.has_music {
		target: f32 = game.state == .Paused || game.state == .Settings ? MUSIC_PAUSE_VOLUME : MUSIC_VOLUME
		if audio.music_muted do target = 0
		audio.music_volume += (target - audio.music_volume) * min(1, MUSIC_FADE_RATE * dt)
		rl.SetMusicVolume(audio.music, audio.music_volume)
		rl.UpdateMusicStream(audio.music)
	}

	target: f32 = 0
	if game.state == .Playing && is_lit(game, game.player.position) do target = HUM_VOLUME
	// Easing towards the target avoids clicks when the hum starts or stops.
	audio.hum_volume += (target - audio.hum_volume) * min(1, HUM_FADE_RATE * dt)

	for rl.IsAudioStreamProcessed(audio.hum) {
		fill_hum_buffer(audio)
		rl.UpdateAudioStream(audio.hum, &audio.hum_buffer, HUM_BUFFER_FRAMES)
	}
}

// Writes the next stretch of the hum: two low sine waves and a soft hiss. The
// phases and noise carry over between buffers, so there is no seam.
fill_hum_buffer :: proc(audio: ^Audio) {
	freqs := [2]f32{HUM_LOW_FREQ, HUM_HIGH_FREQ}
	for &sample in audio.hum_buffer {
		value: f32 = 0
		for &phase, i in audio.hum_phases {
			value += 0.4 * math.sin(2 * math.PI * phase)
			phase = math.mod(phase + freqs[i] / SAMPLE_RATE, 1)
		}
		audio.hum_noise += (rand.float32_range(-1, 1) - audio.hum_noise) * HUM_NOISE_SMOOTH
		value += audio.hum_noise
		sample = to_pcm16(value * audio.hum_volume)
	}
}

// Builds a raylib Sound from tones. raylib copies the samples into its own
// buffer, so the temporary ones are freed straight away.
load_generated_sound :: proc(tones: []Tone) -> rl.Sound {
	samples := synthesize(tones, context.temp_allocator)
	pcm := make([]i16, len(samples), context.temp_allocator)
	for value, i in samples do pcm[i] = to_pcm16(value)

	wave := rl.Wave {
		frameCount = u32(len(pcm)),
		sampleRate = SAMPLE_RATE,
		sampleSize = 16,
		channels   = 1,
		data       = raw_data(pcm),
	}
	sound := rl.LoadSoundFromWave(wave)
	free_all(context.temp_allocator)
	return sound
}

// Mixes tones into samples from -1 to 1. Kept separate from raylib so it can
// be tested without an audio device.
synthesize :: proc(tones: []Tone, allocator := context.allocator) -> []f32 {
	length: f32 = 0
	for tone in tones do length = max(length, tone.delay + tone.duration)
	samples := make([]f32, int(length * SAMPLE_RATE) + 1, allocator)

	for tone in tones {
		first := int(tone.delay * SAMPLE_RATE)
		count := int(tone.duration * SAMPLE_RATE)
		phase: f32 = 0
		lowpass: f32 = 0
		for n in 0 ..< count {
			t := f32(n) / SAMPLE_RATE
			progress := f32(n) / f32(count)

			// Sliding exponentially sounds like an even slide to the ear.
			freq := tone.start_freq * math.pow(tone.end_freq / max(tone.start_freq, 1), progress)
			phase = math.mod(phase + freq / SAMPLE_RATE, 1)

			value: f32
			switch tone.waveform {
			case .Sine:
				value = math.sin(2 * math.PI * phase)
			case .Triangle:
				value = 4 * abs(phase - 0.5) - 1
			case .Square:
				value = phase < 0.5 ? 1 : -1
			case .Noise:
				// Light smoothing takes the harsh edge off white noise.
				lowpass += (rand.float32_range(-1, 1) - lowpass) * 0.5
				value = lowpass
			}
			samples[first + n] += value * tone.volume * envelope(t, progress, tone.attack)
		}
	}
	for &value in samples do value = clamp(value, -1, 1)
	return samples
}

// Loudness over a tone's life: a quick fade in, then a curved fade out that
// reaches zero exactly at the end, so the tone never stops with a click.
envelope :: proc(t, progress, attack: f32) -> f32 {
	fade_in := attack > 0 ? min(1, t / attack) : 1
	fade_out := (1 - progress) * (1 - progress)
	return fade_in * fade_out
}

to_pcm16 :: proc(value: f32) -> i16 {
	return i16(clamp(value, -1, 1) * 32767)
}
