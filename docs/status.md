# Status

Read this first when picking up the project.

## Where we are

A small Godot 4.8 starter: a generated map and autonomous villagers foraging berries for the HQ. See [design.md](design.md) for the idea and next steps.

## History

- 2019: first version in Phaser 3 / JavaScript (in `legacy/`).
- 2026: revived in Godot 4. The old JS moved to `legacy/`, a starter was built, plus `tools/check.sh` (tests and a headless boot that prints GDScript warnings) and `CLAUDE.md` for agents.
- The project then branched: the civilisation roguelike direction continues as its own repo, **Cradle** (`~/workspace/cradle`). This repo was reset to the starter to keep the original RTS tribe idea.

## Notes for agents

- Verify with `./tools/check.sh` (in the Xirp sandbox: `HOME=/tmp/godot-home-tribes ./tools/check.sh`).
- Agents can't see the rendered game from the sandbox; rely on screenshots or allow Godot outside the sandbox.
