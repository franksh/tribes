# Status

Read this first when picking up the project.

## Where we are

The **village mini-game** is built but has not been seen running yet: real-time, one village against a dumb rival, buildings placed on the map, garrisons that fight automatically, and path choices (Iron, Horses, Faith) that change your fighters. Design: [village-design.md](village-design.md). Sim API: [village-spec.md](village-spec.md). Art catalog: `assets/village/CATALOG.md`. Original idea notes: [design.md](design.md).

Run it with `godot --path .` (main scene is `scenes/village.tscn`, Compatibility renderer).

## Known gaps

- Never looked at rendered by an agent (the sandbox can't grab a frame); first human playtest is next.
- Economy income grows only about 1.5x over 25 minutes (target 3 to 4x); tune the AI and constants in `sim/village/village_data.gd`.
- No pathfinding, no bow or horse sprites (placeholders), upgrades are instant.

## History

- 2019: first version in Phaser 3 / JavaScript (in `legacy/`).
- 2026: revived in Godot 4. The project branched: the civilisation roguelike became **Cradle** (`~/workspace/cradle`, and `docs/cradle-design.md` here for reference). The Cradle v2 code (`sim/game.gd`, `scripts/hud.gd` and friends, `scenes/main.tscn`) is still in this repo and still tested, but is not the main scene.
- Dec 2026: village mini-game designed and built (sim, art, view, HUD).

## Notes for agents

- Verify with `./tools/check.sh` (in the Xirp sandbox: `HOME=/tmp/godot-home-tribes ./tools/check.sh`).
- Agents can't see the rendered game from the sandbox; rely on screenshots or logs from Frank.
