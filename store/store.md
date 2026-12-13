# Photophobia

![Photophobia](screenshots/02_light_drains_you.png)

## Trailer

**Watch:** [Photophobia trailer on YouTube](https://youtu.be/e4u2uHPAgIY)

The trailer (67 seconds, 1080p60, mostly gameplay) is about 340 MB, too large for the repository, so it's linked above. Its music is the game's background track (see [ATTRIBUTION.md](../ATTRIBUTION.md)). Its thumbnail is [`youtube_thumbnail.png`](youtube_thumbnail.png).

## Short description

A top-down roguelite where light hurts and darkness heals. Steal shards from pools of light, slip past lantern bearers, cut down the shades that hunt the dark, and survive 12 shifting maze rooms and three bosses that each turn the rules of light against you.

## About this game

In most games the light keeps you safe. Here it burns.

**Photophobia** is a top-down roguelite about a hooded wanderer who can't stand the light. Standing in any light drains your health; only darkness lets you recover. But everything you need is hidden in the light: every maze hides three shards in glowing chambers, and you need all three to open the way out.

Every run is twelve randomly carved maze rooms across three acts, each room bigger and busier than the last. **Lantern bearers** patrol with their own light and chase you the moment they see you lit. **Shades** hunt you through the dark but can't follow you into the light. **Moths** dive at anything that glows. Walls block light, so the maze itself is your best defense.

Each act ends with a boss that changes the rules. Time your approach between the **Beacon**'s sweeping beams. Stalk the **Lamplighter** and strike it from behind, unseen. And to defeat **the Hollow**, a giant shade, you'll need to light candles and lure it into the very light you've learned to fear.

Choose an upgrade after every room, unlock new ones across runs, retry any room exactly as you entered it, and race the clock for a place on the leaderboard.

## Screenshots

All 1920×1080, captured from the game at its normal camera with the full HUD.

| | |
| --- | --- |
| ![](screenshots/01_maze_strike_in_the_light.png) | ![](screenshots/02_light_drains_you.png) |
| ![](screenshots/03_dash_through_the_dark.png) | ![](screenshots/04_the_beacon_intro.png) |
| ![](screenshots/05_the_beacon_beams.png) | ![](screenshots/06_the_lamplighter_from_behind.png) |
| ![](screenshots/07_the_hollow_in_candlelight.png) | ![](screenshots/08_late_maze_lantern_bearers.png) |

## Steam tags

Roguelite · Action Roguelike · Top-Down · Stealth · Dark · Atmospheric · Procedural Generation · Singleplayer · Indie · 2D

## Similar games

| Game | What Photophobia shares with it |
| --- | --- |
| *Hades* | Run structure: rooms, an upgrade choice after each, and a boss ending every act |
| *Mark of the Ninja* | Light and shadow as the core of stealth; being seen in light is what gets you caught |
| *Monaco: What's Yours Is Mine* | Top-down sneaking through mazes past guards with sight lines |
| *Darkwood* | Top-down, oppressive atmosphere where light and darkness decide what's safe |
| *The Binding of Isaac* | Top-down roguelite with randomly generated rooms and permanent unlocks across runs |

## Controls

Keyboard and mouse, or a controller (Xbox, PlayStation and most others).

| Action | Keyboard and mouse | Controller |
| --- | --- | --- |
| Move | WASD | Left stick or D-pad |
| Dash | Space | A, LB or LT |
| Strike | J (where you face) or left click (toward the mouse) | X, RB or RT (aim with the right stick) |
| Choose an upgrade | 1, 2, 3 or click | D-pad, then A |
| Pause | Esc | Start |
| Skip the tutorial | Tab | Select |
| Menus | Arrow keys or W/S, Enter, Esc | D-pad or stick, A, B |
| Fullscreen | F11 | |

## System requirements

The game is small and light: about 12 MB, drawn with simple 2D shapes at any resolution from 720p to 4K.

| | Minimum | Recommended |
| --- | --- | --- |
| **OS** | macOS 12 or later | macOS 14 or later |
| **Processor** | Any 64-bit dual-core (Apple Silicon or Intel) | Apple M1 or later |
| **Memory** | 2 GB RAM | 4 GB RAM |
| **Graphics** | OpenGL 3.3 support | Any GPU from the last 5 years, for 4K |
| **Storage** | 20 MB | 20 MB |
| **Input** | Keyboard and mouse | Controller |

Developed and tested on macOS 27 (Apple M2). The release build targets macOS 12 and later (`-minimum-os-version:12.0`, see the README) but has only been run on macOS 27. The game is built with Odin and raylib, which also run on Windows and Linux, but those builds haven't been tested.

## Content note

- **Fantasy violence:** the player strikes shadow creatures, moths and bosses with a sword. No blood or gore; defeated enemies burst into particles.
- **Dark atmosphere:** tense, dark settings and creatures with glowing eyes, with no jump scares.
- **Photosensitivity:** the game uses white screen flashes (boss defeats, game over), a pulsing glow at the screen's edges while you stand in light, and light that flickers. Players with photosensitive epilepsy should take care.
- Suitable for ages 10 and up (suggested; not formally rated).

## AI disclosure

*Following Steam's AI disclosure categories.*

**Pre-generated content:** AI was used during development.

- **Code:** the game was programmed with the help of Claude Code (Anthropic), an AI coding assistant; every commit except the first few setup commits is co-authored with it.
- **Art and sound effects:** there are no image or sound files. All characters, lights and effects are drawn by code, and every sound effect is synthesized by code at startup. That code was written with the same AI assistance.
- **Trailer:** the footage is real gameplay, recorded with AI-written capture scripts. The editing, on-screen text, sound effects layered over the music (impacts, risers, drums), and the fitting of the music to the cuts were produced with Claude Code.
- **Music:** not AI-generated. The game and trailer use "Everything In Its Right Place (Instrumental)" by Radiohead, which is copyrighted and unlicensed here. It would have to be replaced before a real store release (see [ATTRIBUTION.md](../ATTRIBUTION.md)).

**Live-generated content:** none. The game doesn't use AI while it runs; rooms are generated by ordinary random algorithms (maze carving from a seed).
