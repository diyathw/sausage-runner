# Sausage Runner

Sausage Runner is a small personal Godot experiment made for fun and to try something new. It is a playful learning prototype—not a production-ready or commercial game.

Guide an endlessly determined sausage through a dangerous kitchen, dodge spikes and grinders, hit checkpoints, and reach the bun as quickly as possible. The project is also a compact sandbox for experimenting with character movement, procedural drawing, synthesized audio, camera smoothing, and game feel in Godot.

## Features

- Fast auto-run platforming across one hand-built kitchen course
- Forgiving jumps with coyote time and input buffering
- Wall slides and wall jumps
- Mustard speed boost
- Committed toothpick pole vault
- Spikes, rotating grinders, gaps, and recovery checkpoints
- Run timer, splat counter, finish celebration, and instant restart
- Code-drawn characters, hazards, scenery, effects, and UI
- Runtime-synthesized sound effects with no external audio files

## Requirements

- Godot `4.7` or a compatible Godot 4 release
- Keyboard input

The project was last validated with Godot `4.7.1`.

## Run the game

Open this directory in Godot and press `F5`/Run Project, or launch it from a terminal:

```bash
godot --path .
```

Press `Space`, `Enter`, or `W` on the title screen to begin. Reach the sign marked **THE BUN!** to finish the run.

## Controls

| Action | Input |
| --- | --- |
| Start | `Space`, `Enter`, or `W` |
| Jump / wall jump | `Space`, `W`, or Up Arrow |
| Steer | Left/Right Arrow |
| Toothpick vault | `X` or `E` |
| Mustard boost | `Shift` |
| Restart run | `R` |

The sausage continuously runs forward. Steering adjusts its horizontal speed rather than stopping it completely.

## How it works

The entire level is assembled at runtime by `scripts/game.gd`. Platforms, hazards, checkpoints, the goal, background, UI, effects, and synthesized sounds are created in code. `SausagePlayer` owns movement and procedural character drawing, while `RunnerHazard` provides reusable spike and grinder behavior.

```text
main.tscn          Minimal entry scene
scripts/game.gd    Level construction, camera, UI, audio, and run state
scripts/player.gd  Movement, collision, animation, and player drawing
scripts/hazard.gd  Spike and grinder collision/presentation
project.godot      Godot project and display configuration
```

## Validation

There is no automated test suite yet. A quick headless load/run check can catch script parsing and startup errors:

```bash
godot --headless --audio-driver Dummy --path . --quit-after 180
```

For gameplay validation, complete a run manually and verify jumping, wall jumping, vaulting, boost, checkpoint respawns, timing, splat counting, and restart behavior.

## Scope

This is intentionally a small hobby project. Its mechanics, visuals, level, and direction may change whenever there is a fun new Godot idea to explore. There is currently one course, keyboard-only input, and no packaged release or online functionality.
