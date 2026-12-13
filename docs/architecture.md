# Architecture

Photophobia is a single Odin package (`src/`, package `main`) built on raylib. There is one `Game` value, owned by `main` and passed by pointer, and each frame is **read input → update → react (audio, effects, hints) → draw**. Game logic never plays sounds or spawns particles itself. It records **events** (`game.events`) for the frame, and the audio and effects systems react to them. This keeps the rules testable without a window or an audio device.

## Frame loop

```mermaid
flowchart LR
    subgraph Startup
        T[data/tuning.cfg] -->|load_tuning| TU[(tuning)]
        S[settings / progress / leaderboard .cfg] --> G
    end
    I[Keyboard, mouse, controller] -->|read_input| IN[Input: actions this frame]
    IN --> U[update_game]
    TU -.read.-> U
    U -->|changes| G[(Game)]
    U -->|records| E[game.events]
    E --> A[update_audio: synthesized SFX, music, drain hum]
    E --> FX[update_effects: particles, glow, fades]
    G --> H[update_hints]
    G --> D[draw_game]
    FX --> D
    H --> D
    D --> C[Canvas at chosen resolution]
    C -->|present_canvas| W[Window]
    G -->|on change| SV[save progress / leaderboard]
```

## State machine

`update_game` and `draw_game` both switch on `game.state`:

```mermaid
stateDiagram-v2
    [*] --> Title
    Title --> Playing: Start run / Tutorial
    Playing --> Paused: Esc / Start / focus lost
    Paused --> Playing: Resume
    Paused --> Settings
    Title --> Settings
    Settings --> Paused
    Settings --> Title
    Playing --> Choosing_Upgrade: room or boss cleared
    Choosing_Upgrade --> Playing: next room
    Playing --> Game_Over: health reaches 0
    Game_Over --> Playing: Retry room / New run
    Playing --> Run_Won: third boss defeated
    Run_Won --> Playing: New run
    Game_Over --> Title
    Run_Won --> Title
    Paused --> Title
```

Inside `Playing`, the room is either a **maze room** (rooms 1–3, 5–7, 9–11), a **boss room** (4, 8, 12) or the **tutorial** (room 0). Boss rooms run their intro and defeat cinematics before and after the fight, freezing the room meanwhile.

## Modules

```mermaid
flowchart TB
    main[main.odin: Game, loop, states]
    main --> input[input.odin]
    main --> rooms
    main --> actors
    main --> bosses
    main --> meta
    main --> present

    subgraph rooms[Rooms]
        room[room.odin: generation from a seed]
        maze[maze.odin: carving, walls, line of sight, paths, camera]
        pickups[pickups.odin: shards, exit]
        tutorial[tutorial.odin]
    end
    subgraph actors[Player and enemies]
        player[player.odin, dash.odin, attack.odin]
        health[health.odin: drain, recovery, is_lit]
        enemy[enemy.odin: lantern bearers]
        shade[shade.odin]
        moth[moth.odin]
        finisher[finisher.odin]
    end
    subgraph bosses[Bosses]
        boss[boss.odin: shared]
        beacon[beacon.odin]
        lamplighter[lamplighter.odin]
        hollow[hollow.odin]
        cine[boss_cinematics.odin]
    end
    subgraph meta[Runs and menus]
        upgrades[upgrades.odin: Run_Stats]
        progress[progress.odin: unlocks]
        leaderboard[leaderboard.odin: timer, board]
        menus[menu, title, pause, settings, end_screens]
        tuning[tuning.odin: data/tuning.cfg]
    end
    subgraph present[Presentation]
        draw[draw.odin]
        sprites[sprites.odin: art from curves]
        lights[lights.odin]
        effects[effects.odin]
        indicators[indicators.odin]
        hints[hints.odin]
        audio[audio.odin: synthesized SFX]
    end
```

## Key decisions

| Decision | Why |
| --- | --- |
| **Events instead of direct calls** from logic to audio and effects | The rules stay pure and testable: tests check `game.events` without a window or sound device. |
| **Walls block light in the rules, not just on screen** (`is_lit` uses line of sight) | What the player sees is exactly what hurts them, so the maze becomes the defense. |
| **Every room built from a seed** | Retrying a room rebuilds it exactly, so a death costs time, not the run. |
| **Run_Stats copies of the tuning** | Upgrades change the run's own copy; the defaults are never mutated. |
| **Tuning in a data file, constants as fallback** | Values can be tuned between plays without rebuilding, and a bad file can't break the game: the rules the code #asserts are checked again at load. |
| **Draw into a canvas, then fit to the window** | All code works in 1280×720 units while rendering natively from 720p to 4K. |
| **Art and sound generated in code** | No asset pipeline; everything is versioned as code and scales to any resolution. |
