# Status and plan

Read this first when picking the project up in a new session. Then [design.md](design.md) (what the game is), [prototype-spec.md](prototype-spec.md) (how the code is structured) and [playtest-notes.md](playtest-notes.md) (what players said).

## Where we are

**Prototype v2 is playable.** Turn-based years (spring: 3 actions, autumn: pick a card, winter: a test), four pillars (Might, Plenty, Craft, Faith), population as health, a ring map with fixed foundings in years 1/4/7/10, synergy cards with keyword tooltips and "offered because" reasons. Waiting on Frank's playtest of v2.

## Project context

- Revived from a 2019 Phaser/JS game ("Tribes", kept in `legacy/`). Rebuilt in **Godot 4.8 / GDScript**.
- The game drifted from the original RTS tribe idea to a **civilisation roguelike** (Civ and Black & White feel, Slay the Spire and Nine Kings structure). The original RTS idea lives on separately in the `tribes` repo; this repo is the civilisation game, working title **Cradle**.
- Code split: `sim/` (rules, headless, tested) and `scripts/` (views). Content is data in `sim/data.gd`.
- Verify every change with `./tools/check.sh` (in the Xirp sandbox: `HOME=/tmp/godot-home-tribes ./tools/check.sh`). It runs unit tests, a balance autoplay (informational) and a headless playthrough of the real scene.
- Agents cannot see the rendered game from the sandbox (Godot can't open a window). Visual checks rely on Frank's screenshots unless Godot is allowed outside the sandbox.
- Workflow that worked: write a spec, then Sonnet subagents per area. When subagents run in parallel, give each its own files and create shared files up front (one overwrote another's work in v1).

## Log

- **Revival.** Looked at the 2019 Phaser 3.12 code (~4k lines). Chose Godot 4 over web/Bevy/Unity. Upgraded Godot 4.1 to 4.8 (Homebrew). Moved the old JS to `legacy/`, Godot project to repo root. Added `tools/check.sh` (prints GDScript warnings via `--debug`) and `CLAUDE.md` for agents.
- **Starter.** Noise map, autonomous villagers foraging berries, HQ, gathering flag. Sim/view split from the start.
- **Design.** Brainstormed the focus: civilisation steering, roguelike runs of 20 to 40 minutes, telegraphed threats, unlockable origins, ancient world with a dash of myth. Wrote `design.md`.
- **Prototype v1.** Real time: food and materials income, traditions (Herders, Raiders, Farmers, Builders), outposts, cards with tags, winter food and military checks. Fixed UI scaling (canvas_items stretch).
- **Playtest 1.** Waiting for income was not fun, cards were generic "+food/s", synergy and tags unclear, capital vs outpost unclear, snowball, every civ did everything. Liked: the swarm, site-specific bonuses, wonders in the distance, epic cards. Notes in `playtest-notes.md`.
- **Redesign to v2.** Turn-based actions, fixed per-site yields, four pillars where none is mandatory, population grows from all pillars, weighted winter tests (favoured x2, opposed x0.5) creating focus-versus-breadth tension, foundings on a fixed schedule, ring map as a tree, plain-text cards, building upgrades.
- **Prototype v2.** Sim rewritten, new views (season bar, pillars, health bar, build panel, dialogs), scene playthrough smoke test.

## Milestones

1. **v2 feels right.** Playtest, fix what is unclear, tune balance (Might is weak, Faith pairs strong, random play rarely wins). Decide whether population earns its place.
2. **Synergy depth.** More cards and buildings, more hybrid epics, wonders with unique effects. The goal: runs end with a combination that feels like yours, and players can name why it worked.
3. **Identity and flavour.** End-screen names and story, simple art pass (sites, settlements, card frames), sound. Possibly traditions or lifestyle (nomadic vs settled) as a layer on top of pillars.
4. **Roguelike structure.** Several maps or a region campaign, origins (starting factions) as unlocks, difficulty levels, save meta progress.
5. **Content and polish.** Balance with autoplay plus human playtests, tutorial or onboarding, settings, a build to share (itch.io).

## Open questions

See the end of [design.md](design.md).
