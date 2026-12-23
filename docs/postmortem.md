# Photophobia: Postmortem

> **Draft outline.** The assignment asks for **2–4 pages, in your own words**, covering three things that went well, three that did not, known bugs, and an AI disclosure. The prompts under each heading are for you to answer; replace them as you write, and delete this note. The project facts at the end are taken from the repository, to help you get dates and numbers right.

## 1. Summary

Photophobia is a top-down roguelite where light hurts and darkness heals. You play a hooded wanderer crossing 12 randomly generated maze rooms over three acts. Standing in any light drains your health and only darkness restores it, but the shards that open each exit are hidden in pools of light. Along the way you slip past lantern bearers that chase you when they see you lit, cut down shades that hunt you through the dark, and swat moths that dive at anything that glows. Each act ends with a boss that bends the rules: dodge the Beacon's sweeping beams, strike the Lamplighter from behind unseen, and finally lure the Hollow into candlelight, the very light you've learned to fear, because it's the only place you can hurt it. Built in Odin with raylib.

## 2. Three things that went well

### 2.1 Players found their own ways to play

The most rewarding part of playtesting was watching how differently people approached the same game. Some players were fast and aggressive: they dashed through the light, grabbed shards on the move, cut down shades as they went and raced to the exit. Others were slow and steady: they waited in the dark for their health to come back, watched the lantern bearers' patrols, and only stepped into the light when the path was clear.

Both styles worked, which told me the core mechanic had room in it. Light drains health faster than darkness restores it, so patience is always an option, but dash charges only come back in the dark, so even fast players have to stop and hide sometimes. The run timer and the leaderboard reward speed, while the retry option means a careful player never loses a whole run to one mistake. Because every maze is random and has a few loops, there was never a single right route, so players had to read each room and choose their own path. Seeing people take such different approaches to the same game was the best evidence that it was doing what I wanted.

### 2.2 The dark aesthetic

I'm happy with how the game looks and feels. Everything is drawn in code, from the hooded wanderer to the shades, moths and bosses, with a dark violet palette where the warm light is the only bright thing on screen. Lights breathe, lanterns flicker, dust drifts through them, and walls cut the light into hard shapes.

The aesthetic isn't just decoration; it supports the mechanic. Because darkness is safe and light hurts, the dark screen feels comfortable and the bright pools feel threatening, the opposite of most games. Enemies are readable through their light as well: the orange of a lantern means a bearer, and a red glow at the edge of the screen means health is draining. Getting that balance right took some tuning. The edge glow, for example, was too strong at first and playtesting brought it down from 150 to 100 and finally 60, so it warns the player without drowning out the scene.

### 2.3 The background music

The background music was one of my favorite parts of the game, and many people who played it told me they enjoyed it too. It's an instrumental version of Radiohead's "Everything In Its Right Place", and its slow, hypnotic loop fits the mood exactly: calm enough for careful sneaking, but uneasy enough that you never fully relax. It plays under the game's own synthesized sound effects and the low hum that rises while you stand in light, so the audio and the visuals tell the same story.

The one catch is that the track is copyrighted and I don't have a license for it, which is fine for a school project but means it would have to be replaced before any real release (see the known issues below).

## 3. Three things that did not go well

### 3.1 My first idea was out of reach

My original plan was a 3D first-person horror game. I liked the idea of being trapped in the dark in first person, where you can't see what's around you. But the more I thought about what it would take (3D environments, lighting, models, animation, and making it all feel scary), the more I realized it was probably too much to do well in the time I had, especially while learning Odin and raylib at the same time.

So I scaled it down to a 2D top-down game, and kept the part of the idea I cared about most: light and darkness as the core of everything. That was the right call, because it let me finish a complete game with three acts, bosses and a tutorial instead of an unfinished 3D prototype. But I did lose something. A top-down view can't create the same fear as a first-person one, and the game ended up more tense than truly scary. If I came back to this idea with more time and experience, I would like to try the first-person version.

### 3.2 A concept that works against players' instincts

The whole game is built on a counterintuitive idea: you run from the light, not from the dark. In almost every other game light means safety, so players' instincts work against them. New players would walk straight into the light, wonder why their health was dropping, and often didn't know what they were supposed to be doing.

Fixing this took several attempts:

- The first hints were small text at the top of the screen, and players missed them.
- I moved them into a box under the player, then changed them again to large orange text near the bottom of the screen, and added a hint for the dash.
- Even then, playtesters still didn't know what to do, so I built a full tutorial room before the first run. It's a row of small sections behind gates, and each gate only opens once the player has done what that section teaches: move, feel the light drain them, heal in darkness, collect a shard, dash, slip past a lantern bearer and strike down a shade.
- Finally, I made the tutorial skippable, because players who already understood the game didn't want to sit through it.

I also renamed the health stat. It was originally called "composure", which fit the theme but didn't tell anyone what it did, so I changed it to "health". Looking back, I underestimated how much teaching an unusual mechanic takes. Teaching it should have been part of the design from the start instead of something I kept fixing after playtests.

### 3.3 Balancing

Balancing the game was harder than I expected, because every value affects the others. Light drains health at 25 per second and darkness restores it at 12, and that gap decides how long you can stay in a light. The size of the lights then decides how long you have to stay in them to grab a shard, and the enemies' speed and sight range decide how dangerous it is to move between them. Changing one number often broke something else.

The history shows how much these values moved. The room lights started with a radius of 110–170 pixels, were reduced to 100–150 when the rooms became mazes, and then to 75–110 once walls started blocking light. The Hollow went from 6 health to 5 so that each hit uses exactly one candle with no spare. Difficulty also had to grow across 12 rooms and three acts without the late rooms becoming unfair.

A big part of the problem was that every value lived in the code, so each tweak meant editing and rebuilding the game. Near the end I moved the main values (speeds, damage, drain and recovery, sight ranges, boss and finisher timings) into a data file, `data/tuning.cfg`, so they can be changed between plays without rebuilding. The game also checks that the values follow its rules, for example that every enemy stays slower than the player. I wish I had done that much earlier, because it would have made balancing faster and let me test more variations.

## 4. Known bugs

As far as I know, and from everything I have played, there are no known bugs in the submitted build. The game also has 122 automated tests (`odin test src`), which all pass.

The problems I did run into were discrepancies in wording, where the game's words didn't match what a concept was or did, and they needed tweaking:

- **"Composure" became "health".** The stat that light drains was first called composure. It suited the theme, but players didn't know what it meant, so I renamed it everywhere: in the code, on screen and in the README.
- **"Braziers" became "candles".** The Hollow's fight used braziers in the code, while its intro called them candles. I renamed them to candles everywhere so the two matched.
- **The Hollow's hint was reworded.** Players weren't sure how to beat it, so its subtitle and prompt now say exactly what to do: strike the candles to light them, and lure the Hollow into their light.
- **The bosses' hints show from the start.** The Lamplighter and the Hollow now say how to beat them as soon as their intro ends, the way the Beacon's wick pips already did.

There are also a few known limitations that aren't bugs:

- **Only tested on macOS.** The release build targets macOS 12 and later but has only been run on macOS 27. Windows and Linux builds should be possible with Odin and raylib, but I haven't tried them.
- **The debug boss key is left in on purpose.** Pressing B during a run opens a menu to jump to any boss, so graders can reach every fight quickly (it's in the README's controls). Runs that use it aren't ranked on the leaderboard.

## 5. AI disclosure

*Most commits were made with Claude Code (see ATTRIBUTION.md for the facts). In your own words: what you decided and designed yourself, what you delegated, where it helped or got in the way, and what you would do differently. The trailer, its thumbnail and the store screenshots were also produced with Claude Code.*

## 6. If I did it again

*Optional. What you would keep, cut, or start earlier, and what the next version of the game would add.*

---

## Appendix: project facts

| | |
| --- | --- |
| First commit | 2026-11-15 |
| Prototype (movement, light zones, health) | 2026-11-23 |
| Commits (as of 2026-12-13) | 64, plus 6 merged pull requests |
| Tests | 122 |

**Timeline**

| Date | Milestone |
| --- | --- |
| 2026-11-23 | Player movement, light zones, health that drains in light |
| 2026-11-26 | Random rooms, shards and exit; lantern bearers; dash; upgrades; the Beacon; generated sound; title, pause, feedback effects; first tests |
| 2026-11-27 | Onboarding hints; shades, the strike and lifesteal |
| 2026-11-30 | Music; character art; rooms become growing mazes; lights blocked by walls; the finisher; settings; moths; unlocks; Beacon intro and defeat |
| 2026-12-01 | Controller support; retry room; three acts with the Lamplighter and the Hollow |
| 2026-12-02 | Debug boss picker; composure renamed to health |
| 2026-12-04 | End-screen menus; Beacon wicks struck out; boss polish; red drain glow; sword of dark light |
| 2026-12-06 | Run timer and leaderboard |
| 2026-12-07 | Tutorial room, then skippable |
| 2026-12-13 | Scrolling 50-run leaderboard; repository restructured; tuning moved to `data/tuning.cfg` |
