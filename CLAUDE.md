# Tribes: agent notes

Godot **4.8**, GDScript. Use Godot 4 APIs only (no `KinematicBody2D`, `yield`, `TileMap` node; use `CharacterBody2D`, `await`, `TileMapLayer`).

Read [docs/design.md](docs/design.md) before gameplay work. Its pillars and decided sections are the target; raise conflicts instead of drifting from them.

## Verify every change

```
./tools/check.sh
```

Runs the sim tests and boots the game headless with `--debug` (needed for GDScript warnings to print). It must end with `no errors or warnings`. Fix warnings, don't silence them.

In the Xirp sandbox Godot can't write `~/Library/Application Support/Godot`, so run it as `HOME=/tmp/godot-home-tribes ./tools/check.sh`.

## Layout

- `sim/`: game rules and state as plain `RefCounted` scripts. No nodes, rendering or input here, so it stays testable headless and can be redrawn in 3D later.
- `scripts/`: view, camera, input, HUD. Reads the sim, never owns game rules.
- `tests/`: headless tests (`extends SceneTree`). Add one for new sim behaviour.
- `legacy/`: the 2019 Phaser version, reference only.

Scripts reference each other with `preload` constants rather than `class_name`, so headless runs work without an editor import.
