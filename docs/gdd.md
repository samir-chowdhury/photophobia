# Photophobia: Game Design Document

> *A place where light causes pain, and darkness brings solace.*

| | |
| --- | --- |
| **Genre** | Top-down action roguelite |
| **Platform** | Desktop (macOS, Windows, Linux), keyboard and mouse or controller |
| **Engine / language** | Odin with raylib |
| **Run length** | About 10–20 minutes: 12 rooms in 3 acts |
| **Players** | Single player |

## 1. Concept

Most games treat light as safety. Photophobia inverts it: **light drains your health and darkness restores it.** You play a hooded wanderer crossing randomly carved mazes, but everything you need (the shards that open each exit) sits in pools of light. Every room is a negotiation between greed and pain: step into the light long enough to take what you need, then retreat to the dark to recover.

## 2. Design pillars

1. **Light is the enemy, and the goal.** Every objective is placed in light, so the core tension never goes away. Nothing is collected from safety.
2. **Darkness is a resource, not just a hiding place.** Health and dash charges only come back in the dark, so the player plans routes around shadows.
3. **Readable danger.** Every threat is shown by light: lanterns, beams, candles, and a red glow at the screen's edge while health drains. The player always knows why they're being hurt.
4. **Each boss is a new rule, not a bigger health bar.** Every act ends with a fight that asks the player to use light and dark differently.

## 3. Core loop

**Room loop** (about 1 minute)

1. Enter a new maze in darkness.
2. Spot the lit chambers that hold the room's 3 shards (edge-of-screen arrows point to ones out of view).
3. Plan a route, step into the light, grab the shard, retreat to the dark to heal.
4. Avoid or deal with lantern bearers, shades and moths on the way.
5. With all shards collected, the exit opens on the far side; leave through it.
6. Choose 1 of 3 upgrades.

**Run loop**

- 3 acts × (3 maze rooms + 1 boss) = 12 rooms. Each room is bigger and busier than the last; each act starts a step harder than the one before.
- Dying ends the run, but the room can be **retried** exactly as it was entered (same layout, health and upgrades), so a mistake costs time rather than the whole run.
- Beating the third boss wins the run.

**Meta loop**

- Four upgrades unlock permanently by reaching milestones (room 2, room 3, the first boss, a win).
- A run timer and a leaderboard of the 50 best runs (time + 30 s per death) reward clean, fast play.

## 4. Mechanics

### 4.1 Health, light and darkness

- Health drains while the player stands in **any** light (25/s) and recovers in darkness (12/s). Recovery is slower than drain, so the player can't simply tank the light.
- **Walls block light**, both visually and in the rules: a wall between the player and a light keeps them in darkness. This makes maze geometry the main defensive tool.
- At 0 health the run ends (with the retry option).

### 4.2 Movement and dash

- WASD or the left stick; 260 px/s.
- **Dash:** a short, fast burst (140 px in 0.15 s) with 2 charges. Charges **only recharge in darkness** (1.5 s each), so a dash can cut through light, but the player must return to the dark before dashing again. Dashing passes straight through shades.

### 4.3 Strike

- A short sword swing (70 px reach, 120° arc, 0.35 s cooldown) toward the facing direction, or toward the mouse.
- Hurts shades and moths, snuffs the Beacon's wicks, lights the Hollow's candles, and damages bosses when their rule allows it.
- Bringing down a shade restores health (**lifesteal**, 20), turning a threat into a resource.
- **Finisher:** striking down the last shade in a room triggers a short slow-motion zoom with cinematic bars.

### 4.4 Rooms

- Each room is a randomly carved maze with a few loops so the player can double back. The first fits on one screen; later rooms scroll with the camera.
- 3 shards per room, each inside a pool of light in an open chamber. Lights are kept away from the spawn and the exit.
- The exit sits on the right edge, at the point farthest along the corridors from the spawn.
- Every room is built from a seed, which is what makes exact retries possible.

### 4.5 Enemies

| Enemy | Appears | Behavior | Counterplay |
| --- | --- | --- | --- |
| **Lantern bearer** | All maze rooms (1–5 per room) | Patrols a short route carrying its own light. If it sees the player standing in light with no wall between them, it chases through the corridors. | Can't be fought. Stay out of sight in darkness until it gives up (1.5 s). |
| **Shade** | All rooms (1–3) | Lurks in darkness and hunts the player once it sees them. **Can never enter light.** Touch costs 15 health. | Strike twice to bring down (lifesteal), dash through it, or step into light, the one place it can't follow. |
| **Moth** | From room 2 (1–4) | Circles a light. Dives at the player whenever they stand in any light, and flies home when they're back in darkness. Touch costs 10. | One strike swats it, or retreat to darkness. |

Each enemy turns light and darkness into a different trade-off. Shades make darkness unsafe, bearers make light dangerous, and moths punish lingering in light.

### 4.6 Upgrades

After every room except the last, the player picks 1 of 3 random upgrades from the unlocked pool. Upgrades last for the run and change the run's stats (movement, dash, health, drain and recovery, lifesteal, strike reach and speed, how close bearers spot you). **Unlocks:** Long Reach (reach room 2), Swift Strike (room 3), Thick Skin (room 4), Shroud (win a run).

## 5. Bosses

Each fight opens with a short skippable intro naming the boss and how to beat it, and ends with a defeat scene where the boss shakes, bursts and goes dark.

| | **The Beacon** (act 1, room 4) | **The Lamplighter** (act 2, room 8) | **The Hollow** (act 3, room 12) |
| --- | --- | --- | --- |
| **What it is** | A lighthouse lamp in an arena of pillars | A giant lantern bearer walking a loop in a maze-like arena | A giant shade that hunts you everywhere |
| **Threat** | Sweeping beams of light; pillars cast shadows to hide in | A cone of light ahead of it; spots and chases a lit player in front of it | Always knows where you are; touch costs 20 |
| **Rule to win** | Strike out its 4 wicks, timing the approach between beams. It's then exposed: 5 strikes. | Strike it **from behind, unseen**. Strikes to its face are blocked. 4 strikes; it walks faster after each. | It's only solid **in candlelight**. Light candles by striking them, lure it into their light, strike it. Each hit swallows that candle: 5 candles, 5 hits, no mistakes. |
| **Theme** | Learn to read light patterns | Use the dark to stalk | You need the light you fear |

The three bosses form a progression. The player learns to avoid light, then to exploit darkness, and finally must **use light as a weapon**, the opposite of the game's opening lesson.

## 6. Onboarding

- **Tutorial room** before the first run: a row of gated sections, each opening only once the player has done what it teaches (move, feel the drain, heal in the dark, collect a shard, dash, slip past a lantern bearer, strike down a shade). The player can't die there, the run timer doesn't start, and it can be skipped (Tab / Select) or replayed from the title.
- Boss headers keep showing how to beat each boss until the player has done it once, and flash a prompt whenever a strike would land.

## 7. Presentation

### 7.1 Visual style

- Dark violet palette (floor `#0E0D16`, walls `#2E2A46`); warm light (`#FFF4C8`); lanterns in orange so they read as enemies; the player and shades in lavender.
- All character art is drawn in code from curves (hooded wanderer, smoky shades, cloaked bearers, a one-eyed lighthouse Beacon); there are no image files.
- Lights breathe, lanterns flicker, dust drifts in light, and walls cut light into shapes.
- Feedback: an edge glow while lit that turns red as health drains, dash afterimages, particle bursts, white flashes, cinematic bars for the finisher and boss scenes.

### 7.2 Audio

- One background music track, streamed and looped (quieter while paused; can be muted in the settings).
- Every sound effect is **synthesized in code** from tones: there are no sound files. A low hum fades in while the player stands in light, so the drain is heard as well as seen.

### 7.3 Interface

- HUD: health bar, room and shard count, dash pips, run timer and deaths.
- Edge-of-screen arrows to shards, the exit and burning wicks that are out of view.
- Menus (title, pause, settings, controls, death, win, leaderboard, name entry) work with keyboard, mouse and controller alike.

## 8. Controls

| Action | Keyboard and mouse | Controller |
| --- | --- | --- |
| Move | WASD | Left stick or D-pad |
| Dash | Space | A, LB or LT |
| Strike | J (facing) or left click (toward mouse) | X, RB or RT (aim with right stick) |
| Pause | Esc | Start |
| Skip tutorial | Tab | Select |
| Fullscreen | F11 | |

## 9. Technical overview

- Odin with raylib; one package in `src/`. The code is split by system: a single `Game` value, updated then drawn every frame. See [architecture.md](architecture.md).
- The game draws into an off-screen canvas at the chosen resolution (720p to 4K) and fits it to the window.
- Gameplay values that set the game's feel are read from `data/tuning.cfg` at startup, with the code's constants as fallback.
- Saves (`settings.cfg`, `progress.cfg`, `leaderboard.cfg`) are plain text next to the game.
- 122 automated tests (`odin test src`).

## 10. Scope and future work

**Cut:** the original concept was a 3D first-person horror game. It was scaled down to 2D top-down to fit the time available, keeping light and darkness as the core.

**A next version would add:**

- **Character customization**, so players can make the wanderer their own.
- **More levels**, with new kinds of rooms and arenas beyond the current twelve.
- **Stronger art direction**, a more unified look than shapes drawn in code.
- **More enemies**, each using light and darkness in a new way.
- **Deeper, souls-like combat**: dodging, timing, stamina and enemies with readable attack patterns, so fights reward patience and skill.
