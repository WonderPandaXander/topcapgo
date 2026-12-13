# TOPCAPGO — instructions for Claude Code

TOPCAPGO is a true-3D, landscape, touch-first iPhone game built in **Godot 4 (stable) with GDScript**.
It's a turn-based bottle-cap flicking game based on Sqobhingo, a Zimbabwean childhood game.
Players flick caps from a tee across a long, golf-style course to a far-off hole to become the Killer, then hunt the
other caps. Last cap standing wins.

## Read before working
- `docs/MILESTONES.md` — what we're building, in order. **Work only on the current milestone.**
- `docs/COURSE_DESIGN.md` — journey courses: what makes a course, the first course, difficulty, camera.
- `docs/M3_SPEC.md` — the spec for the current milestone (`docs/M1_SPEC.md`, `docs/M2_SPEC.md` for the done ones).
- `docs/GAME_RULES.md` — confirmed rules. Read it, but don't implement rules beyond the current milestone.

**Current milestone: M3, the first journey course "The Back Yard"** (rebuilt 2026-12-13 after the creator found Back
Yard to School Gate too long, with boring blocks: now half the length, raised, two routes, moving obstacles). Built;
waiting on their iPhone playtest. The four-player match from Back Gate Bend stays; keep the match test and both
solo suites passing. Rules marked "Proposed" in `docs/GAME_RULES.md` need the creator's yes before they're built.

## Environment
- Developer machine: macOS with Xcode. The creator has already shipped an iOS app, so signing is set up.
- Godot binary: on this Mac `/Users/user/Downloads/Godot.app/Contents/MacOS/Godot` (see README). Check it exists, then use it as `$GODOT`.
  Run `$GODOT --version` and record the exact version in `README.md`.
- The project was created in the Godot editor with the **Mobile** renderer. Keep it that way.

## Commands (run these yourself; don't just suggest them)
```bash
# Import / parse the whole project (catches script errors)
$GODOT --headless --path . --import
# If --import isn't supported by this version:
$GODOT --headless --path . --editor --quit

# Run the repeatable shot harness (M1 + M2)
$GODOT --headless --path . res://tests/shot_harness.tscn
# Journey course checks (M3)
$GODOT --headless --path . --fixed-fps 60 res://tests/course_harness.tscn
$GODOT --headless --path . --fixed-fps 60 res://tests/course_match.tscn
$GODOT --headless --path . --fixed-fps 60 res://tests/back_gate_match.tscn
# Logo (needs a window): saves art/topcapgo-logo.png
$GODOT --path . res://tests/logo_snapshot.tscn
```
Fix every parse error and warning before you report a task as done.

## Working rules
- Make small commits with clear messages. Commit after each working step, not at the end.
- **Report honestly.** Say exactly what you ran and what it printed. Don't claim anything works on iPhone,
  in the simulator or on TestFlight unless it was actually built and run there. "Not yet tested on device" is a fine answer.
- Use physics, not position hacks. Caps move only through RigidBody3D impulses. The only teleports allowed are:
  reset, out-of-bounds edge placement (M2), hazard return to the shot's start (M3, if confirmed) and the Killer
  launch spot (M5).
- Every tunable number (mass, friction, damping, impulse range, settle thresholds, camera angle) goes in a
  `Resource` (`.tres`) or an exported variable. No magic numbers buried in logic.
- All art comes from code or built-in Godot meshes and materials (CylinderMesh, BoxMesh, CSG, ArrayMesh).
  No purchased packs, downloaded models or copyrighted characters.
- Don't over-architect. Build a playable scene first and split it into more scripts only when that's clearly needed.
- If a rule in `docs/GAME_RULES.md` seems wrong or unclear, **ask**. Don't change it quietly.

## Conventions
- snake_case files, PascalCase `class_name`s, typed GDScript (`var speed: float`).
- Scenes in `scenes/` (courses in `scenes/courses/`), scripts in `scripts/`, config resources in `config/`, tests in `tests/`.
- `.godot/` and export output stay out of git.
