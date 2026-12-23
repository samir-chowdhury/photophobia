# photophobia
A place where Light causes pain, and Darkness brings solace.

## Quick start

**Build and run** (needs the [Odin compiler](https://odin-lang.org/docs/install/); raylib comes with it), from the project folder:

```sh
odin run src -out:photophobia
```

**Controls**

| Key | Action |
| --- | --- |
| WASD | Move |
| Space | Dash |
| J or left click | Strike |
| 1, 2, 3 | Choose an upgrade |
| Esc | Pause |
| Tab | Skip the tutorial |
| F11 | Fullscreen |
| B | **Debug:** open a menu to jump straight to any of the three bosses (see [Debug key](#debug-key)) |

Full controls, including the controller, are under [Controls](#controls), and more build options under [Building](#building).

Photophobia is a top-down roguelite made with [Odin](https://odin-lang.org) and [raylib](https://www.raylib.com). Light drains your health and darkness restores it. Each run is three acts of randomly generated maze rooms, collecting shards hidden in the light and choosing upgrades between rooms, and every act ends in a boss fight with its own way to win.

## How to play

- **Tutorial:** the first time you start a run, you play a short guided room first. It is a row of small sections behind locked gates, and each gate opens only once you have done what its section teaches: move, stand in the light and watch your health drain, heal in darkness, grab a shard, dash, slip past a lantern bearer and strike down a shade. The current instruction is written above the room. You cannot die there, and the run's clock does not start until room 1. Press Tab (Select on a controller) to skip it. Leaving through the exit starts the run. After that, Start run goes straight to room 1, and you can replay the tutorial any time from the title menu.
- **Acts:** a run is 12 rooms in three acts. Each act is 3 maze rooms and then a boss (rooms 4, 8 and 12). Within an act every room is bigger and busier than the last, and each act starts a step harder than the one before. Beating a boss restores your health and offers an upgrade before the next act; beating the third wins the run.
- **Health** drains while you stand in any light and recovers in darkness. When it runs out, the run ends, but you can retry the room you died in: the same room, with the health and upgrades you had when you entered it. Walls block light, so a wall between you and a light keeps you in darkness.
- **Mazes:** every room is a randomly carved maze of narrow corridors, with a few loops so you can double back around danger. The first room fits on one screen. Later rooms add more corridors, and the camera follows you.
- **Shards:** each room hides 3 shards, each inside a pool of light in an open chamber. Collect them all to open the exit on the right edge of the maze, placed as far along the corridors from the start as possible. Arrows at the edge of the screen point to shards you cannot see, and to the exit once it opens.
- **Lantern bearers** guard posts in the maze, patrolling back and forth along a short route with their own light. Act 1's rooms have 1, 2 and 3 of them, act 2's 2, 3 and 4, and act 3's 3, 4 and 5. If they can see you standing in light, with no wall in the way, they chase you through the corridors. Stay out of sight in darkness for a moment to lose them. They cannot be fought.
- **Shades** lurk in the darkness and hunt you through the maze once they can see you, but they can never enter light. Their touch costs health. Strike them twice to bring them down, and each one you bring down gives health back (lifesteal). Dashing passes straight through them. Striking down the last shade in a room plays a short slow-motion moment that zooms in on the final blow.
- **Moths** circle the lights from room 2 on, one more in each harder room (up to 4). When they see you standing in any light, they leave their light and dive at you through the corridors; back in darkness, they flutter home. Their touch costs a little health, and one strike swats them.
- **Strike:** J swings in the direction you are facing, and a left click swings towards the mouse. Strikes hurt shades and moths.
- **Dash:** you have a short dash with 2 charges. Charges only come back while you are in darkness.
- **Upgrades:** after every room except the last, bosses included, choose 1 of 3 random upgrades. Upgrades last until the run ends.
- **Unlocks:** four more upgrades join the pool for good as you progress across runs: Long Reach (reach room 2), Swift Strike (room 3), Thick Skin (room 4, the Beacon) and Shroud (win a run). Your best room and wins are shown on the title screen and saved in `progress.cfg`.
- **Run timer:** the top right corner shows how long the run has taken and how many times you have died. The clock only runs while you are playing: it stops on the pause menu, the settings, the upgrade choice and the death screen. Retrying a room keeps the run's time and deaths going.
- **Leaderboard:** after winning a run, type your name (with a controller, pick letters with the D-pad) to put it on the leaderboard of the 50 best runs. It shows 12 at a time: scroll with Up/Down, Page Up/Down, the mouse wheel or the D-pad, and after a win it opens on your run. Runs are ranked by their time plus 30 seconds for every death, so fewer deaths and a faster time both rank you higher. See it from the title menu or the win screen. It is saved in `leaderboard.cfg`. A run that used the debug boss jump is not ranked.
- **Bosses:** each fight opens with a short introduction naming the boss and how to beat it (Space, J or Enter skips it), and its health shows at the top of the screen. Under its health (the Beacon's wicks, until they are out), every boss keeps showing how to beat it once the fight starts (the Beacon until its first wick is out, the Lamplighter until a strike lands, the Hollow until a candle is lit), and a flashing line replaces it whenever a strike would land (for the Lamplighter and the Hollow, only until the first strike lands).
- **The Beacon** (room 4): a lamp that sweeps beams of light around a large arena. Pillars block the beams and leave shadows to hide in. Strike each of its 4 wicks once to snuff it out, timing your approach between the beams. The fight opens with a short introduction (Space, J or Enter skips it), and once the last wick is out the Beacon is exposed: its core light shrinks and you can strike it. Its beams keep sweeping, so time your approach. Five strikes make it shake, burst and go dark.
- **The Lamplighter** (room 8): a giant lantern bearer that walks a loop round a walled island in a dark, maze-like arena: short walls around its loop make corridors, nooks and dead ends to hide in. It only sees forward: if you are lit in front of it, with no wall in the way, it spots you and chases you until it loses sight of you for a moment. Its lantern throws a cone of light ahead of it, so walking up to its face always gives you away. You can only hurt it with a strike from behind while it has not noticed you; a strike to its face, or while it chases you, is blocked and gives you away. Each strike that lands makes it reel and then chase you, and makes it walk faster. Three shades roam the arena: strike them down for health if you need it. Four strikes bring the Lamplighter down.
- **The Hollow** (room 12): a giant shade that hunts you everywhere. In darkness it is only a shadow and strikes pass through it. Strike a cold candle to light it; it burns for 9 seconds (strike it again to keep it going). Inside a candle's light the Hollow turns solid and slow, and your strikes land, but each hit throws it back and it swallows that candle for good, so the next hit needs one of the candles still standing. There are five candles and it takes five hits, so none can be wasted. The light drains you as usual, its touch hurts, two shades share the arena, and it speeds up with every hit. The fifth strike ends the run in victory.

## Controls

| Key | Action |
| --- | --- |
| WASD | Move |
| Space | Dash |
| J or left click | Strike (J aims where you face, a click aims at the mouse); hurts shades, moths and bosses when they can be struck, and lights the Hollow's candles |
| 1, 2, 3 or click | Choose an upgrade |
| Esc | Pause and resume (the game also pauses when its window loses focus). Quits from the title screen, and goes back from the settings |
| Settings | Settings, from the title or pause menu: Up/Down to choose, Enter or Left/Right to change Fullscreen, Music (on or off) or Resolution (1280x720, 1600x900, 1920x1080, 2560x1440, 3840x2160; the game starts at 1920x1080 until you pick another). Your choices are saved in `settings.cfg`, Esc goes back |
| Up/Down, Enter | Menus. Title: Start run (through the tutorial the first time), Tutorial, Leaderboard, Controls, Settings or Exit game. Pause: Resume, Settings, Controls, Return to title or Exit game. After a death: Retry room (the room you died in, exactly as you entered it), New run, Return to title or Exit game. After a win: type a name for the leaderboard (Enter saves, Esc skips), then New run, Leaderboard, Return to title or Exit game. Controls lists every key, or every button while using a controller (W/S and the mouse work too) |
| F11 | Switch fullscreen at any time |
| B | **Debug:** during any room, open a menu of the three bosses and jump straight to one, keeping your stats and health. B or Esc closes it. A run that uses it is not ranked on the leaderboard (see [Debug key](#debug-key)) |

### Controller

The first controller connected works alongside the keyboard and mouse (Xbox, PlayStation and most others; the names below are Xbox buttons). The title screen, hints and menus show controller buttons while you are using one.

| Button | Action |
| --- | --- |
| Left stick or D-pad | Move; move through menus |
| A | Dash; confirm in menus; start a run |
| X, RB or RT | Strike (aims with the right stick when it is pushed, otherwise where you face) |
| LB or LT | Dash |
| Start | Pause and resume |
| B | Back in menus |

## Building

You need the [Odin compiler](https://odin-lang.org/docs/install/). raylib comes with Odin's `vendor` library, so nothing else needs installing. The game was developed with Odin `dev-2026-11` on macOS.

```sh
odin run src -out:photophobia   # build and play
odin test src                   # run the tests
```

For a release build that also runs on older Macs (macOS 12 and later), build with optimizations and a minimum OS version:

```sh
odin build src -out:photophobia -o:speed -minimum-os-version:12.0
```

Run both from the project folder: the game reads `assets/` and `data/` relative to it. In VS Code, these are also available as the `odin run` and `odin test` tasks.

## Project structure

```
src/           the game's code: one package, main
assets/        art, sound and fonts (the music; everything else is drawn and synthesized in code)
data/          tuning values (tuning.cfg)
docs/          design document, postmortem (also as .docx), architecture and playtest notes
store/         the store kit: store page text (store.md) and screenshots
ATTRIBUTION.md credits for everything the game uses
```

`docs/postmortem.docx` is generated from `docs/postmortem.md`. After editing the Markdown, regenerate it with `pandoc docs/postmortem.md -o docs/postmortem.docx`.

Every `.odin` file in `src/` belongs to one package, `main`.

| File | Contents |
| --- | --- |
| `main.odin` | Window, game loop, `Game` and game states |
| `input.odin` | Keyboard and controller input, turned into the same actions |
| `menu.odin` | The boxed menus and the controls page, shared by the title and pause screens |
| `title.odin`, `pause.odin` | Title screen and pause menu |
| `settings.odin` | Settings menu, fullscreen, resolution (drawing detail; the window keeps its size), music, saving them in `settings.cfg`, and fitting the picture to any window |
| `player.odin`, `dash.odin` | Movement and the dash |
| `health.odin` | Health drain and recovery, what counts as lit |
| `room.odin`, `pickups.odin` | Room generation, shards and the exit |
| `maze.odin` | Maze carving, walls, movement against walls, line of sight, paths through the maze and the camera |
| `enemy.odin` | Lantern bearers |
| `moth.odin` | Moths |
| `shade.odin`, `attack.odin` | Shades and the player's strike |
| `upgrades.odin` | Run stats and upgrades |
| `progress.odin` | Progress across runs (best room, wins, whether the tutorial was finished), upgrade unlocks, saved in `progress.cfg` |
| `tutorial.odin` | The guided tutorial room, with gates that open as each step is done |
| `leaderboard.odin` | The run timer, the leaderboard and its ranking, typing a name after a win, saved in `leaderboard.cfg` |
| `end_screens.odin` | The death and win screens |
| `boss.odin` | What every boss shares: which boss each act has, health, strikes, the header |
| `beacon.odin`, `lamplighter.odin`, `hollow.odin` | The three bosses |
| `boss_cinematics.odin` | Every boss's introduction and defeat, and moving on to the next act |
| `debug.odin` | Testing shortcuts (the boss picker), left out of the build when `DEBUG_KEYS` is false |
| `draw.odin` | Drawing for rooms, HUD and menus |
| `indicators.odin` | Arrows at the screen edge pointing to shards, the exit and wicks out of sight |
| `sprites.odin` | Character art (player, shades, moths, lantern bearers, the Beacon; the Lamplighter and the Hollow are giant bearers and shades), drawn from curves in code |
| `lights.odin` | Animated drawing for lights, blocked by walls: breathing glow, lantern flicker, edge ring and drifting dust |
| `finisher.odin` | The slow-motion zoom when the last shade in a room falls |
| `effects.odin` | Light glow, particles and fades |
| `audio.odin` | Background music, and sound effects generated in code |
| `tuning.odin` | Reads `data/tuning.cfg` at startup: the speeds, damage, timings and other values that set the game's feel |
| `*_test.odin` | Tests. Each is wrapped in `when ODIN_TEST`, so it is only compiled by `odin test` |

Gameplay numbers are constants at the top of each file, under `Tunable values`.

## Debug key

While `DEBUG_KEYS` is `true` in `src/main.odin` (it is in the submitted build), pressing **B** during any room opens a menu of the three bosses (`debug.odin`): pick one to jump straight to its fight, keeping your stats and health, or press B or Esc to close it. Set it to `false` to remove the shortcut from the build.
