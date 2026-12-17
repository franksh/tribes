# Tribes: design notes

Early-stage idea, not yet designed in detail. The civilisation roguelike that grew out of this project continues separately as **Cradle**; this repo keeps the original idea.

## The idea

A small-scale, top-down real-time strategy game about **one tribe**, controlled indirectly.

- **You see the individuals.** Villagers walk around the map, each doing their own job: gathering berries, cutting trees, hauling to storage. Their positions matter: distance to resources, paths, who is where when danger comes.
- **Indirect control.** You don't command units. You place buildings, mark gathering sites, set priorities, unlock technology, and the tribe acts on its own (the original 2019 README: "Each unit acts on its own. The player can only indirectly control the tribe").
- **Hands-on building.** Place huts, storage and workshops by hand on the map, next to berry bushes, forests and stone. Resources are physical: bushes get picked empty, trees get cut down.
- **Short timescale.** Seasons and years of one tribe, not centuries of a civilisation.
- **Other tribes.** Compete and fight with rival tribes in the same RTS setting, over territory and resources.
- **Growth and upgrades.** The tribe grows in population, develops its style and unlocks new technology along different paths.

## What exists

- Godot 4 starter: noise-generated map (water, sand, grass, forest, stone, berry bushes), autonomous villagers with A* pathfinding that search for food near a gathering flag, collect it and bring it to the HQ; population grows with stored food. Left click moves the gathering flag.
- Code split: `sim/` (rules, headless-testable) and `scripts/` (drawing, input).
- The 2019 Phaser version in `legacy/` for reference (tilemap, HUD, fog of war attempt, worker and gatherer units).

## Lessons carried over from Cradle

- Waiting for resources to tick up is not fun by itself. Make sure there are interesting decisions while the tribe works.
- Keep game rules in plain data and scripts separate from rendering, with headless tests.

## Possible next steps

1. Several resource types as physical objects (berries, trees, stone) that deplete.
2. Player-placed buildings with a build site the villagers construct.
3. Villager jobs and simple needs (food, shelter), assigned automatically from player priorities.
4. A rival tribe with the same rules, and simple conflict over resources.
5. Seasons (winter as a recurring pressure), tech unlocks.
