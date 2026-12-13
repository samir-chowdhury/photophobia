# Photophobia: Postmortem

> **Draft outline.** The assignment asks for **2–4 pages, in your own words**, covering three things that went well, three that did not, known bugs, and an AI disclosure. The prompts under each heading are for you to answer; replace them as you write, and delete this note. The project facts at the end are taken from the repository, to help you get dates and numbers right.

## 1. Summary

*In a few sentences: what Photophobia is, what you set out to make, and how close the final game is to that.*

## 2. Three things that went well

*For each one: what it was, why it worked, and the evidence (a playtest reaction, a number, a moment). Ideas to choose from:*

- *The inverted light mechanic as the core of every system.*
- *Bosses that each add a new rule.*
- *Retry from a seed: deaths cost time, not the run.*
- *Generating all art and sound in code.*
- *Automated tests (122) catching regressions.*

### 2.1 *…*

### 2.2 *…*

### 2.3 *…*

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
