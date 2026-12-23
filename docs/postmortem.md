# Photophobia: Postmortem

> **Draft outline.** The assignment asks for **2–4 pages, in your own words**, covering three things that went well, three that did not, known bugs, and an AI disclosure. The prompts under each heading are for you to answer; replace them as you write, and delete this note. The project facts at the end are taken from the repository, to help you get dates and numbers right.

## 1. Summary

Photophobia is a top-down roguelite where light hurts and darkness heals. You play a hooded wanderer crossing 12 randomly generated maze rooms over three acts. Standing in any light drains your health and only darkness restores it, but the shards that open each exit are hidden in pools of light. Along the way you slip past lantern bearers that chase you when they see you lit, cut down shades that hunt you through the dark, and swat moths that dive at anything that glows. Each act ends with a boss that bends the rules: dodge the Beacon's sweeping beams, strike the Lamplighter from behind unseen, and finally lure the Hollow into candlelight, the very light you've learned to fear, because it's the only place you can hurt it. Built in Odin with raylib.

## 2. Three things that went well

### 2.1 Players found their own ways to play

The most rewarding part of playtesting was watching how differently people approached the same game. Some players were fast and aggressive: they dashed through the light, grabbed shards on the move, cut down shades as they went and raced to the exit. Others were slow and steady: they waited in the dark for their health to come back, watched the lantern bearers' patrols, and only stepped into the light when the path was clear.

Both styles worked, which told me the core mechanic had room in it. Light drains health faster than darkness restores it, so patience is always an option, but dash charges only come back in the dark, so even fast players have to stop and hide sometimes. The run timer and the leaderboard reward speed, while the retry option means a careful player never loses a whole run to one mistake. Because every maze is random and has a few loops, there was never a single right route, so players had to read each room and choose their own path. Seeing two people beat the same room in completely different ways was the best evidence that the game was doing what I wanted.

### 2.2 The dark aesthetic

I'm happy with how the game looks and feels. Everything is drawn in code, from the hooded wanderer to the shades, moths and bosses, with a dark violet palette where the warm light is the only bright thing on screen. Lights breathe, lanterns flicker, dust drifts through them, and walls cut the light into hard shapes.

The aesthetic isn't just decoration; it supports the mechanic. Because darkness is safe and light hurts, the dark screen feels comfortable and the bright pools feel threatening, the opposite of most games. Enemies are readable through their light as well: the orange of a lantern means a bearer, and a red glow at the edge of the screen means health is draining. Getting that balance right took some tuning. The edge glow, for example, was too strong at first and playtesting brought it down from 150 to 100 and finally 60, so it warns the player without drowning out the scene.

### 2.3 The background music

The background music was one of my favorite parts of the game, and many players told me the same thing without being asked. It's an instrumental version of Radiohead's "Everything In Its Right Place", and its slow, hypnotic loop fits the mood exactly: calm enough for careful sneaking, but uneasy enough that you never fully relax. It plays under the game's own synthesized sound effects and the low hum that rises while you stand in light, so the audio and the visuals tell the same story.

The one catch is that the track is copyrighted and I don't have a license for it, which is fine for a school project but means it would have to be replaced before any real release (see the known issues below).

## 3. Three things that did not go well

*For each one: what happened, what it cost you, and what you did about it. Ideas to choose from:*

- *Onboarding: playtesters didn't know what to do from the hints, leading to two hint reworks and then a tutorial room.*
- *Visual feedback that was too strong at first (the edge glow).*
- *Mechanics that changed late (the Beacon's wicks went from standing in light to striking).*
- *Scope: how the game grew from 5 rooms and one boss to 12 rooms and three acts.*

### 3.1 *…*

### 3.2 *…*

### 3.3 *…*

## 4. Known bugs

*Bugs and rough edges you know of in the submitted build: what happens, how to make it happen, and how bad it is. Add anything you or your playtesters ran into. Candidates found in the repository:*

- *The debug boss picker is left in the build on purpose, so graders can reach every boss (B during a run; documented in the README's controls). A player could still open it by accident; runs that use it are marked unranked.*
- *Only tested on macOS. The release build targets macOS 12 and later but has only been run on macOS 27; Windows and Linux builds have never been tried.*
- *The background music is copyrighted and unlicensed (see ATTRIBUTION.md). Not a bug, but it blocks any public release.*

| Bug | How to reproduce | Severity |
| --- | --- | --- |
|  |  |  |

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
