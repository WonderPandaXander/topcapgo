# M1 — Physics sandbox spec

**Goal:** one cap on concrete, with a wall, that feels good to flick on an iPhone. Nothing else.
**Done when:** every check in "Acceptance" passes and the creator has played it on his iPhone and says the flick feels right.

## Scene: `scenes/main.tscn`
- **Floor:** a StaticBody3D with a *thick* BoxShape3D (not WorldBoundary; M2 needs holes cut into it).
  Concrete-grey material with a subtle procedural noise/crack texture made in code. Yard about 14 × 8 units.
- **Wall:** one StaticBody3D box wall across part of the yard, plus low perimeter walls so the cap can't leave.
  (The real out-of-bounds rule comes in M2.)
- **Lighting:** one DirectionalLight3D with soft shadows (mobile-friendly settings) and a WorldEnvironment with flat ambient light.

## The cap: `scenes/actors/bottle_cap.tscn` + `scripts/cap_physics.gd`
- RigidBody3D with a CylinderShape3D collider. **Starting scale (provisional):** radius 0.25, height 0.08.
  World scale: 1 unit ≈ 10 cm, which keeps the physics engine stable. Note this in the README.
- **Stops coin-rolling:** `axis_lock_angular_x = true`, `axis_lock_angular_z = true`. The cap slides and spins
  flat like a puck. Vertical linear motion stays free (M2 needs it to drop into the hole).
- **Stops tunnelling:** `continuous_cd = true`. Physics tick 120 Hz (`physics/common/physics_ticks_per_second`).
- **Physics engine:** try Jolt (Project Settings → Physics → 3D → Physics Engine) if this Godot version has it.
  Run the harness on both Jolt and the default engine and keep whichever is more stable. Record the result.
- **Visual:** a crown cap made in code. A short wide cylinder with a crimped (zig-zag) skirt built as an ArrayMesh
  or CSG, metallic material, and a coloured top. Visual and collider are separate nodes.
- **Two cap types,** stored as resources in `config/caps/`:
  - `light.tres`: lower mass, lower friction. Travels further and is harder to control.
  - `heavy.tres`: higher mass, more friction and damping. Travels shorter and is steadier.
  - Fields: `display_name, mass, friction, bounce, linear_damp, angular_damp, color`.
  - Start values are guesses. The harness measures what they actually do.

## Settling (`cap_physics.gd`)
A shot counts as *settled* when linear speed < `settle_speed` (start 0.05) for `settle_time` (start 0.3 s).
After `max_settle_time` (start 8 s), force-stop and log a warning. Emit `shot_started` and
`shot_settled(distance, peak_speed, duration)` signals. Input stays locked until settled.

## Flick input: `scripts/flick_input.gd`
- Touch first. Turn on `input_devices/pointing/emulate_touch_from_mouse` so a mouse works in the editor too.
- **Pull back and release:** touch near the cap (generous hit radius, at least 60 px), drag away, and release to shoot
  in the opposite direction.
- Project the touch point onto the ground plane (ray from the camera through the touch → plane y = cap height).
  Aim with that ground-plane vector, not the raw screen vector, so the aim stays right on the angled camera.
- Dead zone: drags shorter than `min_drag` cancel and don't count. Clamp at `max_drag`.
- Power: `t = clamp((drag - min_drag) / (max_drag - min_drag), 0, 1)`,
  `impulse = lerp(min_impulse, max_impulse, ease_curve(t))`, then `apply_central_impulse()` horizontal only (y = 0).
- **While aiming, show:**
  - an aim arrow from the cap in the shot direction, so your finger isn't covering it
  - a power meter
  - a short dotted trajectory preview: a straight line scaled to power that stops at the first wall hit (raycast).
    Label it as a guide, not a guarantee.
- Every input value goes in `config/flick_tuning.tres`.

## Camera: `scripts/camera_controller.gd`
- Camera3D with **orthogonal** projection, pitched down about 50° (exported). No orbiting or free spinning.
- Default framing shows the whole yard. During a shot, smoothly follow the cap with a slight zoom.
  Reset framing after the shot settles.

## HUD: `scenes/ui/hud.tscn`
- Sits inside the iPhone safe area. Use `DisplayServer.get_display_safe_area()` and apply it as margins.
- Buttons (at least 44 pt touch targets): **Reset**, **Light / Heavy** toggle (swaps the cap type in place without
  moving it), **Debug shot**.
- Debug readout: cap type, last impulse, last distance, peak speed, settle time, FPS.

## Debug shot
Fires a fixed impulse (`debug_impulse`, `debug_direction` in config) from a fixed spawn point.
It's the same shot every time, so you can tune by feel and compare.

## Project settings
- Landscape only (`display/window/handheld/orientation` = sensor landscape).
- Base resolution 1280×720, stretch mode `canvas_items`, aspect `expand`.
- Mobile renderer. Keep shadows and AA settings mobile-friendly.

## Shot harness: `tests/shot_harness.tscn` + `tests/shot_harness.gd`
Runs headless and quits by itself. For each cap type × 3 power levels (low, mid, max), fire the same shot
**30 times** from the same spawn on a fresh cap. Print a table and save `tests/results/m1_harness.csv`:
`cap, power, mean_distance, stddev_distance, mean_settle_s, max_settle_s, max_tilt_deg, timeouts, tunnels`.

**Harness passes when:**
1. Every shot settles before `max_settle_time` (0 timeouts).
2. `max_tilt_deg` < 2 (the cap never tips).
3. `stddev_distance` < 3 % of `mean_distance` (repeatable on this machine).
4. No shot ends up past a wall (0 tunnels), including max power into the wall.
5. At equal impulse, light and heavy distances differ by at least 15 %. If they don't, change the configs, not the test.

Exit with code 0 on pass and 1 on fail, and print which checks failed.

## Acceptance (M1)
- [ ] Headless import shows zero errors.
- [ ] Harness passes all 5 checks, and the output is pasted into `docs/PLAYTEST_LOG.md`.
- [ ] In the editor (mouse emulating touch): pull back, aim, release and shoot; reset; swap cap type; debug shot. All work.
- [ ] README covers: running in the editor, running the harness, the tuning files, iOS export steps
      (export templates, iOS preset, bundle id, team id, open in Xcode, run on device).
- [ ] **Creator tests on his iPhone** and records feel notes in `docs/PLAYTEST_LOG.md`. Claude Code can't tick this one.

## Out of scope for M1
Hole, out-of-bounds rule, turns, multiple caps, AI, Killer/halos, sound, menus, slopes, sand.
