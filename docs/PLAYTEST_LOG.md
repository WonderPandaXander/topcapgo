# TOPCAPGO playtest log

## M1 — automated runs (Claude Code, 2026-12-08)

Machine: the creator's Mac, Godot 4.7.2.stable.official.ed1daf0bf, Xcode 26.6.
These are machine results only. **Nothing here has been run on an iPhone, the iOS Simulator or TestFlight yet.**

### Headless import
`$GODOT --headless --path . --import` exit code 0, 0 lines containing "error" or "warning" (run after deleting `.godot/imported`).

### Shot harness, Godot Physics (the engine the project now uses): PASS, exit 0
```
Godot Engine v4.7.2.stable.official.ed1daf0bf - https://godotengine.org
TOPCAPGO M1 shot harness | Godot 4.7.2-stable (official) | physics engine: GodotPhysics3D | 120 Hz
Firing 240 shots (8 cases x 30)...
cap    power           impulse  mean_dist   std_dist   mean_set    max_set   max_tilt  timeouts tunnels guide_pred  max_spin
----------------------------------------------------------------------------------------------------------------------------
Light  low                0.96      0.172     0.0000       0.68       0.68      0.000         0       0      0.169      0.56
Light  mid                3.04      1.544     0.0002       1.44       1.44      0.000         0       0      1.508      1.48
Light  max                8.00      8.118     0.0000       2.68       2.68      0.000         0       0      8.046      4.04
Light  max_into_wall      8.00      1.219     0.0000       1.77       1.77      0.000         0       0      8.046      1.70
Heavy  low                0.96      0.084     0.0002       0.54       0.54      0.000         0       0      0.084      0.43
Heavy  mid                3.04      0.773     0.0002       1.00       1.00      0.000         0       0      0.760      1.10
Heavy  max                8.00      4.160     0.0001       1.77       1.77      0.000         0       0      4.109      3.64
Heavy  max_into_wall      8.00      2.385     0.0002       1.22       1.22      0.000         0       0      4.109      3.23
(guide_pred = dotted-guide estimate in units; max_spin = peak |spin| rad/s, info only, not a check)
Saved tests/results/m1_harness.csv
[PASS] 1. every shot settles before max_settle_time (timeouts: 0)
[PASS] 2. max_tilt_deg < 2.0 (worst: 0.000)
[PASS] 3. stddev_distance < 3% of mean
[PASS] 4. no shot ends up past a wall (tunnels: 0)
[PASS] 5. light vs heavy differ >= 15% at equal impulse: low=51.0% mid=49.9% max=48.8%
HARNESS PASS
```

### Shot harness, Jolt Physics (for comparison, via a temporary `override.cfg`): FAIL, exit 1
Same configs and same harness, engine switched with `override.cfg` and then removed.
```
Godot Engine v4.7.2.stable.official.ed1daf0bf - https://godotengine.org
TOPCAPGO M1 shot harness | Godot 4.7.2-stable (official) | physics engine: Jolt Physics | 120 Hz
Firing 240 shots (8 cases x 30)...
cap    power           impulse  mean_dist   std_dist   mean_set    max_set   max_tilt  timeouts tunnels guide_pred  max_spin
----------------------------------------------------------------------------------------------------------------------------
Light  low                0.96      0.187     0.0126       0.75       0.92      0.000         0       0      0.169      1.88
Light  mid                3.04      1.569     0.0162       1.45       1.51      0.000         0       0      1.508      3.90
Light  max                8.00      8.048     0.0067       2.60       2.85      0.000         0       0      8.046      2.89
Light  max_into_wall      8.00      1.260     0.0160       1.70       1.92      0.000         0       0      8.046      2.11
Heavy  low                0.96      0.092     0.0053       0.57       0.72      0.000         0       0      0.084      1.32
Heavy  mid                3.04      0.783     0.0162       1.03       1.19      0.000         0       0      0.760      2.45
Heavy  max                8.00      4.115     0.0046       1.80       1.91      0.000         0       0      4.109      3.59
Heavy  max_into_wall      8.00      2.374     0.0049       1.24       1.42      0.000         0       0      4.109      2.20
(guide_pred = dotted-guide estimate in units; max_spin = peak |spin| rad/s, info only, not a check)
Saved tests/results/m1_harness.csv
[PASS] 1. every shot settles before max_settle_time (timeouts: 0)
[PASS] 2. max_tilt_deg < 2.0 (worst: 0.000)
[FAIL] 3. stddev_distance < 3% of mean; failing: Light/low=6.74% Heavy/low=5.77%
[PASS] 4. no shot ends up past a wall (tunnels: 0)
[PASS] 5. light vs heavy differ >= 15% at equal impulse: low=50.7% mid=50.1% max=48.9%
HARNESS FAIL: check 3 (repeatability)
```

### Engine decision
Kept **Godot Physics** (`physics/3d/physics_engine="GodotPhysics3D"`). Both engines pass timeouts, tilt, tunnels and
light/heavy difference, but Jolt fails repeatability on low-power shots (stddev 5.8 to 6.7 % of mean). The cause is
spurious spin: a straight shot builds up 1 to 4 rad/s of Y spin from the flat contact, and on Jolt that spin is
slightly different for each copy of the yard, so short shots wander. In tests, Jolt passed only with very high angular
damping (30) or with Y rotation locked, and both would kill the "spins like a puck" behaviour in the spec.
Godot Physics also builds up some spin on straight shots (see `max_spin`), but it is the same every time.

### How the harness runs
All 240 shots (2 caps x 4 cases x 30) run at once. Each shot gets a fresh cap in its own copy of the yard, placed
30 units apart in one physics world so copies never touch. Spawn and direction are identical in local coordinates.
This keeps a run to about 3 seconds instead of ~15 minutes in real time. The near-zero stddev on Godot Physics means
the physics is repeatable on this machine; real-world variation will come from fingers, not physics.
`max_into_wall` fires max power straight into the inner wall; a cap ending past the wall or outside the yard counts as a tunnel.
Check 3 (repeatability) and check 5 (light vs heavy) use the three open-lane cases.

### Input smoke test: PASS, exit 0
`$GODOT --headless --path . res://tests/input_smoke.tscn` loads the real `main.tscn` and pushes synthetic touch events
into the viewport. This checks the flick logic, not the mouse-to-touch emulation layer, so a manual click test in the
editor is still worth doing.
```
Godot Engine v4.7.2.stable.official.ed1daf0bf - https://godotengine.org
Input smoke test | viewport (1280.0, 1280.0) | physics GodotPhysics3D
[PASS] aiming starts when touching near the cap
[PASS] pull-back gives a valid power (0.56)
[PASS] aim points away from the pull (dir (1.0, 0.0, 0.000473))
[PASS] release fires the shot
[PASS] input locked while the cap moves
[PASS] cap travelled +X (moved (1.976855, -0.002345, -0.028366), distance 1.98)
[PASS] drag inside dead zone does not shoot
[PASS] touch far from cap is ignored
[PASS] toggle swaps cap type (Light -> Heavy)
[PASS] swap keeps position
[PASS] swap applies mass
[PASS] reset returns cap to spawn
[PASS] debug shot fires (1)
[PASS] debug shot fires (2)
[PASS] debug shot repeats (1.260 vs 1.260)
HUD readout:
Cap: Heavy (ready)
Last impulse: 4.00
Last distance: 1.26 u (13 cm)
Peak speed: 3.15 u/s
Settle time: 1.18 s
FPS: 145
INPUT SMOKE PASS
```
A windowed run (`-- --screenshot`) saved `tests/results/m1_aiming.png` and `tests/results/m1_after_debug_shot.png`.

## M1 — round 2 after the creator's first play (on the Mac), 2026-12-08

Creator feedback: light cap ~20% faster; caps were upside down (open side should face up so coins can go inside);
camera should come behind the cap on a shot, then go to full view; walls should bounce back 5-10% more.

Changes:
- **Light cap faster:** mass 1.0 -> 0.833, so the same flick launches it 20% faster. Side effect: it also slides
  further (max shot 8.1 -> 10.9 units, still short of the far wall).
- **Caps open side up:** the crown cap is now a cup: crimped painted skirt outside, bare metal inside, a liner on
  the inside floor and a coin sitting on it. Coin colour is `insert_color` on each cap type. Collider unchanged.
- **Shot camera:** on release the camera swings in behind the cap looking along the shot (0.25 s), holds 0.35 s,
  then eases out to the full-yard view while the cap travels. All timings and angles are exported on the Camera node.
- **Wall bounce:** wall `bounce` 0.30 -> 0.33. Measured rebound (speed off the wall / speed into it, new harness
  column): light 0.453 -> 0.483 (+6.6%), heavy 0.354 -> 0.384 (+8.5%).

Headless import: exit 0, 0 lines with "error" or "warning".

### Shot harness, Godot Physics: PASS, exit 0
```
Godot Engine v4.7.2.stable.official.ed1daf0bf - https://godotengine.org
TOPCAPGO M1 shot harness | Godot 4.7.2-stable (official) | physics engine: GodotPhysics3D | 120 Hz
Firing 240 shots (8 cases x 30)...
cap    power           impulse  mean_dist   std_dist   mean_set    max_set   max_tilt  timeouts tunnels guide_pred  max_spin  rebound
-------------------------------------------------------------------------------------------------------------------------------------
Light  low                0.96      0.246     0.0002       0.76       0.76      0.000         0       0      0.241      0.66        -
Light  mid                3.04      2.142     0.0001       1.64       1.64      0.000         0       0      2.096      1.71        -
Light  max                8.00     10.919     0.0001       3.00       3.00      0.000         0       0     10.811      4.86        -
Light  max_into_wall      8.00      0.253     0.0001       1.98       1.98      0.000         0       0     10.811      1.79    0.483
Heavy  low                0.96      0.084     0.0002       0.54       0.54      0.000         0       0      0.084      0.43        -
Heavy  mid                3.04      0.773     0.0002       1.00       1.00      0.000         0       0      0.760      1.10        -
Heavy  max                8.00      4.160     0.0001       1.77       1.77      0.000         0       0      4.109      3.64        -
Heavy  max_into_wall      8.00      2.346     0.0003       1.25       1.25      0.000         0       0      4.109      3.23    0.384
(guide_pred = dotted-guide estimate in units; max_spin = peak |spin| rad/s;
 rebound = wall shots only, speed back off the wall / speed into it. Info only, not checks)
Saved tests/results/m1_harness.csv
[PASS] 1. every shot settles before max_settle_time (timeouts: 0)
[PASS] 2. max_tilt_deg < 2.0 (worst: 0.000)
[PASS] 3. stddev_distance < 3% of mean
[PASS] 4. no shot ends up past a wall (tunnels: 0)
[PASS] 5. light vs heavy differ >= 15% at equal impulse: low=65.8% mid=63.9% max=61.9%
HARNESS PASS
```

### Input smoke test: PASS, exit 0
```
Godot Engine v4.7.2.stable.official.ed1daf0bf - https://godotengine.org
Input smoke test | viewport (1280.0, 1280.0) | physics GodotPhysics3D
[PASS] aiming starts when touching near the cap
[PASS] pull-back gives a valid power (0.56)
[PASS] aim points away from the pull (dir (1.0, 0.0, 0.000473))
[PASS] release fires the shot
[PASS] input locked while the cap moves
[PASS] shot camera leaves the default view on a shot
[PASS] cap travelled +X (moved (2.716892, -0.002345, 0.011859), distance 2.71)
[PASS] drag inside dead zone does not shoot
[PASS] touch far from cap is ignored
[PASS] toggle swaps cap type (Light -> Heavy)
[PASS] swap keeps position
[PASS] swap applies mass
[PASS] reset returns cap to spawn
[PASS] debug shot fires (1)
[PASS] debug shot fires (2)
[PASS] debug shot repeats (1.260 vs 1.260)
HUD readout:
Cap: Heavy (ready)
Last impulse: 4.00
Last distance: 1.26 u (13 cm)
Peak speed: 3.15 u/s
Settle time: 1.18 s
FPS: 145
INPUT SMOKE PASS
```
Windowed run saved `tests/results/m1_aiming.png`, `m1_shot_camera_behind.png` and `m1_after_debug_shot.png`.
Still not run on an iPhone.

## M1 — round 3: shot camera from the player's point of view, 2026-12-08

Creator clarification: the camera should stop moving when the cap stops, and the hit should be seen from the
player's point of view. Reading taken: the camera swings in behind the cap on release and **follows it for the
whole shot**, keeping the shot's heading (so a wall hit is seen from behind, not re-aimed after the bounce).
When the cap stops, the camera stops on it and holds for `settled_hold_time` (0.8 s), then eases back to the full
yard so the next shot can be aimed. The old "hold 0.35 s then pull out mid-shot" behaviour is gone.

Headless import: exit 0, 0 lines with "error" or "warning".

### Shot harness, Godot Physics: PASS, exit 0
```
Godot Engine v4.7.2.stable.official.ed1daf0bf - https://godotengine.org
TOPCAPGO M1 shot harness | Godot 4.7.2-stable (official) | physics engine: GodotPhysics3D | 120 Hz
Firing 240 shots (8 cases x 30)...
cap    power           impulse  mean_dist   std_dist   mean_set    max_set   max_tilt  timeouts tunnels guide_pred  max_spin  rebound
-------------------------------------------------------------------------------------------------------------------------------------
Light  low                0.96      0.246     0.0002       0.76       0.76      0.000         0       0      0.241      0.66        -
Light  mid                3.04      2.142     0.0001       1.64       1.64      0.000         0       0      2.096      1.71        -
Light  max                8.00     10.919     0.0001       3.00       3.00      0.000         0       0     10.811      4.86        -
Light  max_into_wall      8.00      0.253     0.0001       1.98       1.98      0.000         0       0     10.811      1.79    0.483
Heavy  low                0.96      0.084     0.0002       0.54       0.54      0.000         0       0      0.084      0.43        -
Heavy  mid                3.04      0.773     0.0002       1.00       1.00      0.000         0       0      0.760      1.10        -
Heavy  max                8.00      4.160     0.0001       1.77       1.77      0.000         0       0      4.109      3.64        -
Heavy  max_into_wall      8.00      2.346     0.0003       1.25       1.25      0.000         0       0      4.109      3.23    0.384
(guide_pred = dotted-guide estimate in units; max_spin = peak |spin| rad/s;
 rebound = wall shots only, speed back off the wall / speed into it. Info only, not checks)
Saved tests/results/m1_harness.csv
[PASS] 1. every shot settles before max_settle_time (timeouts: 0)
[PASS] 2. max_tilt_deg < 2.0 (worst: 0.000)
[PASS] 3. stddev_distance < 3% of mean
[PASS] 4. no shot ends up past a wall (tunnels: 0)
[PASS] 5. light vs heavy differ >= 15% at equal impulse: low=65.8% mid=63.9% max=61.9%
HARNESS PASS
```

### Input smoke test: PASS, exit 0 (new camera checks included)
```
Godot Engine v4.7.2.stable.official.ed1daf0bf - https://godotengine.org
Input smoke test | viewport (1280.0, 1280.0) | physics GodotPhysics3D
[PASS] aiming starts when touching near the cap
[PASS] pull-back gives a valid power (0.56)
[PASS] aim points away from the pull (dir (1.0, 0.0, 0.000473))
[PASS] release fires the shot
[PASS] input locked while the cap moves
[PASS] shot camera leaves the default view on a shot
[PASS] camera stays on the cap right after it stops
[PASS] camera is still once the cap has stopped (moved 0.001)
[PASS] camera returns to the full-yard view for the next aim
[PASS] cap travelled +X (moved (2.716892, -0.002345, 0.011859), distance 2.71)
[PASS] drag inside dead zone does not shoot
[PASS] touch far from cap is ignored
[PASS] toggle swaps cap type (Light -> Heavy)
[PASS] swap keeps position
[PASS] swap applies mass
[PASS] reset returns cap to spawn
[PASS] debug shot fires (1)
[PASS] debug shot fires (2)
[PASS] debug shot repeats (1.260 vs 1.260)
HUD readout:
Cap: Heavy (ready)
Last impulse: 4.00
Last distance: 1.26 u (13 cm)
Peak speed: 3.15 u/s
Settle time: 1.18 s
FPS: 145
INPUT SMOKE PASS
```
Windowed run saved `tests/results/m1_shot_camera_behind.png` (during the shot) and `m1_shot_camera_stopped.png`
(camera parked on the stopped cap). Still not run on an iPhone.

## M1 — round 4: bird's-eye + tap-to-aim camera, 2026-12-08

Creator: in the real game everyone starts from the same spot but sees it from their own point of view. Start
overhead, move behind the cap to shoot, and go back to bird's-eye once the cap stops. Worried about dizziness.

Flow now:
1. **Bird's-eye** (50 degrees, whole yard) at the start and between shots.
2. **Tap the cap**: the camera glides (0.35 s) in behind it, facing from the cap towards `aim_look_target`
   (yard centre in M1, the hole from M2). Tap anywhere else to go back to bird's-eye.
3. **Press the cap again, pull back, release.** The camera does not move while aiming. Aiming only starts once the
   camera has arrived, so the view never moves under a dragging finger.
4. **Shot**: the camera follows behind the cap, keeping the player's heading (it does not swing round to the shot direction).
5. **Cap stops**: camera holds 0.8 s, then eases back to bird's-eye.
6. **Camera: Still** button keeps the bird's-eye view the whole time (one touch aims, as in round 1), for anyone who gets dizzy.

Headless import: exit 0, 0 lines with "error" or "warning".

### Shot harness, Godot Physics: PASS, exit 0
```
Godot Engine v4.7.2.stable.official.ed1daf0bf - https://godotengine.org
TOPCAPGO M1 shot harness | Godot 4.7.2-stable (official) | physics engine: GodotPhysics3D | 120 Hz
Firing 240 shots (8 cases x 30)...
cap    power           impulse  mean_dist   std_dist   mean_set    max_set   max_tilt  timeouts tunnels guide_pred  max_spin  rebound
-------------------------------------------------------------------------------------------------------------------------------------
Light  low                0.96      0.246     0.0002       0.76       0.76      0.000         0       0      0.241      0.66        -
Light  mid                3.04      2.142     0.0001       1.64       1.64      0.000         0       0      2.096      1.71        -
Light  max                8.00     10.919     0.0001       3.00       3.00      0.000         0       0     10.811      4.86        -
Light  max_into_wall      8.00      0.253     0.0001       1.98       1.98      0.000         0       0     10.811      1.79    0.483
Heavy  low                0.96      0.084     0.0002       0.54       0.54      0.000         0       0      0.084      0.43        -
Heavy  mid                3.04      0.773     0.0002       1.00       1.00      0.000         0       0      0.760      1.10        -
Heavy  max                8.00      4.160     0.0001       1.77       1.77      0.000         0       0      4.109      3.64        -
Heavy  max_into_wall      8.00      2.346     0.0003       1.25       1.25      0.000         0       0      4.109      3.23    0.384
(guide_pred = dotted-guide estimate in units; max_spin = peak |spin| rad/s;
 rebound = wall shots only, speed back off the wall / speed into it. Info only, not checks)
Saved tests/results/m1_harness.csv
[PASS] 1. every shot settles before max_settle_time (timeouts: 0)
[PASS] 2. max_tilt_deg < 2.0 (worst: 0.000)
[PASS] 3. stddev_distance < 3% of mean
[PASS] 4. no shot ends up past a wall (tunnels: 0)
[PASS] 5. light vs heavy differ >= 15% at equal impulse: low=65.8% mid=63.9% max=61.9%
HARNESS PASS
```

### Input smoke test: PASS, exit 0
```
Godot Engine v4.7.2.stable.official.ed1daf0bf - https://godotengine.org
Input smoke test | viewport (1280.0, 1280.0) | physics GodotPhysics3D
[PASS] game starts in the bird's-eye view
[PASS] tapping the cap moves the camera behind it
[PASS] aim view arrives
[PASS] the tap itself does not start aiming
[PASS] aiming starts when pressing the cap in the aim view
[PASS] pull-back gives a valid power (0.55)
[PASS] aim points away from the pull (dir (0.999999, 0.0, -0.001118))
[PASS] camera stays still while aiming
[PASS] release fires the shot
[PASS] camera follows the shot
[PASS] input locked while the cap moves
[PASS] camera stays on the cap right after it stops
[PASS] camera is still once the cap has stopped (moved 0.001)
[PASS] camera returns to the bird's-eye view after the shot
[PASS] cap travelled +X (moved (2.693707, -0.002345, 0.004255), distance 2.69)
[PASS] drag inside dead zone does not shoot
[PASS] tapping away from the cap returns to bird's-eye
[PASS] touch far from cap is ignored
[PASS] toggle swaps cap type (Light -> Heavy)
[PASS] swap keeps position
[PASS] swap applies mass
[PASS] reset returns cap to spawn
[PASS] debug shot fires (1)
[PASS] debug shot fires (2)
[PASS] debug shot repeats (1.260 vs 1.260)
[PASS] Camera: Still keeps the bird's-eye view
[PASS] Camera: Still aims with a single touch
[PASS] Camera: Still does not move during a shot
[PASS] camera motion can be turned back on
HUD readout:
Cap: Heavy (ready)
Last impulse: 1.88
Last distance: 0.32 u (3 cm)
Peak speed: 1.48 u/s
Settle time: 0.77 s
FPS: 145
INPUT SMOKE PASS
```
Windowed run saved `tests/results/m1_aim_view.png`, `m1_shot_follow.png` and `m1_after_debug_shot.png`.
Still not run on an iPhone.

## M1 — round 5: pool-style aiming, 2026-12-08

Creator: make the camera work like a snooker/pool game, where the ball can be hit in any direction and the camera
shows the targets. The round-4 aim view only faced one way.

Flow now (Camera: Moving):
1. Bird's-eye at the start and between shots. Tap the cap to glide in behind it (facing the yard centre first).
2. **Drag anywhere away from the cap to swing the aim round it** (0.25 degrees per pixel sideways,
   `aim_rotate_deg_per_px`). The camera orbits with the aim, always looking down the shot line, and a dotted line
   runs from the cap to the first wall. A plain tap away from the cap (under 12 px of movement) goes back to bird's-eye.
3. **Press the cap and pull straight back** to set power. Direction comes only from the aim line, so sideways wobble
   of the finger doesn't change the shot. Aiming only starts once the camera has finished swinging, so it never moves under the finger.
4. The camera follows the shot along that line, holds on the stopped cap for 0.8 s, then returns to bird's-eye.
The aim view is wider than before (ortho size 8, centred 3.5 units ahead of the cap) to show about 10 units of yard ahead.
Camera: Still is unchanged (bird's-eye, one touch, pull back in any direction).

Headless import: exit 0, 0 lines with "error" or "warning".

### Shot harness, Godot Physics: PASS, exit 0 (no physics changes this round)
```
Godot Engine v4.7.2.stable.official.ed1daf0bf - https://godotengine.org
TOPCAPGO M1 shot harness | Godot 4.7.2-stable (official) | physics engine: GodotPhysics3D | 120 Hz
Firing 240 shots (8 cases x 30)...
cap    power           impulse  mean_dist   std_dist   mean_set    max_set   max_tilt  timeouts tunnels guide_pred  max_spin  rebound
-------------------------------------------------------------------------------------------------------------------------------------
Light  low                0.96      0.246     0.0002       0.76       0.76      0.000         0       0      0.241      0.66        -
Light  mid                3.04      2.142     0.0001       1.64       1.64      0.000         0       0      2.096      1.71        -
Light  max                8.00     10.919     0.0001       3.00       3.00      0.000         0       0     10.811      4.86        -
Light  max_into_wall      8.00      0.253     0.0001       1.98       1.98      0.000         0       0     10.811      1.79    0.483
Heavy  low                0.96      0.084     0.0002       0.54       0.54      0.000         0       0      0.084      0.43        -
Heavy  mid                3.04      0.773     0.0002       1.00       1.00      0.000         0       0      0.760      1.10        -
Heavy  max                8.00      4.160     0.0001       1.77       1.77      0.000         0       0      4.109      3.64        -
Heavy  max_into_wall      8.00      2.346     0.0003       1.25       1.25      0.000         0       0      4.109      3.23    0.384
(guide_pred = dotted-guide estimate in units; max_spin = peak |spin| rad/s;
 rebound = wall shots only, speed back off the wall / speed into it. Info only, not checks)
Saved tests/results/m1_harness.csv
[PASS] 1. every shot settles before max_settle_time (timeouts: 0)
[PASS] 2. max_tilt_deg < 2.0 (worst: 0.000)
[PASS] 3. stddev_distance < 3% of mean
[PASS] 4. no shot ends up past a wall (tunnels: 0)
[PASS] 5. light vs heavy differ >= 15% at equal impulse: low=65.8% mid=63.9% max=61.9%
HARNESS PASS
```

### Input smoke test: PASS, exit 0
```
Godot Engine v4.7.2.stable.official.ed1daf0bf - https://godotengine.org
Input smoke test | viewport (1280.0, 1280.0) | physics GodotPhysics3D
[PASS] game starts in the bird's-eye view
[PASS] tapping the cap moves the camera behind it
[PASS] aim view arrives
[PASS] the tap itself does not start aiming
[PASS] aim view faces the middle of the yard first
[PASS] aim line is shown before pulling
[PASS] dragging 100 px sideways swings the aim 25 degrees (-25.0)
[PASS] swinging the aim stays in the aim view
[PASS] camera settles behind the new aim line
[PASS] aiming starts when pressing the cap in the aim view
[PASS] pull-back gives a valid power (0.55)
[PASS] shot direction follows the aim line, not the finger's sideways wobble
[PASS] camera stays still while aiming
[PASS] release fires the shot
[PASS] camera follows the shot
[PASS] input locked while the cap moves
[PASS] camera stays on the cap right after it stops
[PASS] camera is still once the cap has stopped (moved 0.001)
[PASS] camera returns to the bird's-eye view after the shot
[PASS] cap travelled along the aim line (moved (2.69533, 0.0, -0.060104), distance 2.69)
[PASS] drag inside dead zone does not shoot
[PASS] tapping away from the cap returns to bird's-eye
[PASS] touch far from cap is ignored
[PASS] toggle swaps cap type (Light -> Heavy)
[PASS] swap keeps position
[PASS] swap applies mass
[PASS] reset returns cap to spawn
[PASS] debug shot fires (1)
[PASS] debug shot fires (2)
[PASS] debug shot repeats (1.260 vs 1.260)
[PASS] Camera: Still keeps the bird's-eye view
[PASS] Camera: Still aims with a single touch
[PASS] Camera: Still does not move during a shot
[PASS] camera motion can be turned back on
HUD readout:
Cap: Heavy (ready)
Last impulse: 1.88
Last distance: 0.32 u (3 cm)
Peak speed: 1.48 u/s
Settle time: 0.77 s
FPS: 145
INPUT SMOKE PASS
```
Windowed run saved `tests/results/m1_aim_line.png` (after swinging the aim), `m1_aim_view.png` (pulling back),
`m1_shot_follow.png` and `m1_after_debug_shot.png`. Still not run on an iPhone.

## M1 — round 6: aim like pointing a gun, see the whole line, 2026-12-08

Creator: still losing the horizon; when pulling you need to see your targets, so zoom out. Let the shooting
direction follow the player's finger, like pointing a gun. This should become the fixed scheme for every arena.

Changes:
- **The aim view zooms to fit the whole line.** It raycasts along the aim to the first wall (up to 16 units) and picks
  the ortho size so the cap sits 60% down the screen and the far end of the line 8% from the top (size clamped 5 to 14,
  pitch 42 degrees). Nothing here is arena-specific: it only depends on what the aim line hits.
- **Pulling is gun-style.** Press the cap, pull **down the screen** for power (30 px = zero, 220 px = full), and
  **slide sideways while pulling to steer** (0.15 degrees per px; slide right = aim right). The camera turns with the
  aim. Both are measured in screen pixels, so the camera turning or zooming never changes your power or aim.
  `pull_steer_deg_per_px` can be made negative for slingshot-style steering.
- Dragging away from the cap still swings the aim round faster (0.25 degrees per px); a plain tap away goes back to bird's-eye.

Headless import: exit 0, 0 lines with "error" or "warning".

### Shot harness, Godot Physics: PASS, exit 0 (no physics changes this round)
```
Godot Engine v4.7.2.stable.official.ed1daf0bf - https://godotengine.org
TOPCAPGO M1 shot harness | Godot 4.7.2-stable (official) | physics engine: GodotPhysics3D | 120 Hz
Firing 240 shots (8 cases x 30)...
cap    power           impulse  mean_dist   std_dist   mean_set    max_set   max_tilt  timeouts tunnels guide_pred  max_spin  rebound
-------------------------------------------------------------------------------------------------------------------------------------
Light  low                0.96      0.246     0.0002       0.76       0.76      0.000         0       0      0.241      0.66        -
Light  mid                3.04      2.142     0.0001       1.64       1.64      0.000         0       0      2.096      1.71        -
Light  max                8.00     10.919     0.0001       3.00       3.00      0.000         0       0     10.811      4.86        -
Light  max_into_wall      8.00      0.253     0.0001       1.98       1.98      0.000         0       0     10.811      1.79    0.483
Heavy  low                0.96      0.084     0.0002       0.54       0.54      0.000         0       0      0.084      0.43        -
Heavy  mid                3.04      0.773     0.0002       1.00       1.00      0.000         0       0      0.760      1.10        -
Heavy  max                8.00      4.160     0.0001       1.77       1.77      0.000         0       0      4.109      3.64        -
Heavy  max_into_wall      8.00      2.346     0.0003       1.25       1.25      0.000         0       0      4.109      3.23    0.384
(guide_pred = dotted-guide estimate in units; max_spin = peak |spin| rad/s;
 rebound = wall shots only, speed back off the wall / speed into it. Info only, not checks)
Saved tests/results/m1_harness.csv
[PASS] 1. every shot settles before max_settle_time (timeouts: 0)
[PASS] 2. max_tilt_deg < 2.0 (worst: 0.000)
[PASS] 3. stddev_distance < 3% of mean
[PASS] 4. no shot ends up past a wall (tunnels: 0)
[PASS] 5. light vs heavy differ >= 15% at equal impulse: low=65.8% mid=63.9% max=61.9%
HARNESS PASS
```

### Input smoke test: PASS, exit 0
```
Godot Engine v4.7.2.stable.official.ed1daf0bf - https://godotengine.org
Input smoke test | viewport (1280.0, 1280.0) | physics GodotPhysics3D
[PASS] game starts in the bird's-eye view
[PASS] tapping the cap moves the camera behind it
[PASS] aim view arrives
[PASS] the tap itself does not start aiming
[PASS] aim view faces the middle of the yard first
[PASS] aim line is shown before pulling
[PASS] dragging 100 px sideways swings the aim 25 degrees (-25.0)
[PASS] swinging the aim stays in the aim view
[PASS] camera settles behind the new aim line (118 ticks)
[PASS] aiming starts when pressing the cap in the aim view
[PASS] pulling 150 px down gives a valid power (0.63)
[PASS] a straight pull keeps the aim
[PASS] camera stays still during a straight pull
[PASS] sliding 100 px right while pulling steers the aim 15 degrees right (-15.0)
[PASS] shot direction follows the steered aim
[PASS] steering does not change power
[PASS] camera turns with the aim
[PASS] release fires the shot
[PASS] camera follows the shot
[PASS] input locked while the cap moves
[PASS] camera stays on the cap right after it stops
[PASS] camera is still once the cap has stopped (moved 0.001)
[PASS] camera returns to the bird's-eye view after the shot
[PASS] cap travelled along the aim line (moved (3.546328, 0.0, 0.871449), distance 3.65)
[PASS] drag inside dead zone does not shoot
[PASS] tapping away from the cap returns to bird's-eye
[PASS] touch far from cap is ignored
[PASS] toggle swaps cap type (Light -> Heavy)
[PASS] swap keeps position
[PASS] swap applies mass
[PASS] reset returns cap to spawn
[PASS] debug shot fires (1)
[PASS] debug shot fires (2)
[PASS] debug shot repeats (1.260 vs 1.260)
[PASS] Camera: Still keeps the bird's-eye view
[PASS] Camera: Still aims with a single touch
[PASS] Camera: Still does not move during a shot
[PASS] camera motion can be turned back on
HUD readout:
Cap: Heavy (ready)
Last impulse: 1.88
Last distance: 0.32 u (3 cm)
Peak speed: 1.48 u/s
Settle time: 0.77 s
FPS: 145
INPUT SMOKE PASS
```
Windowed run saved `tests/results/m1_aim_line.png` (whole line to the far wall in view) and `m1_aim_view.png`
(pulled and steered). Still not run on an iPhone.

## M1 — round 7: pool-style controls (creator's direction), 2026-12-08

Creator: "we went about this all wrong". The player controls the camera (pinch to zoom, move a finger to look
around the arena), the cap is the focal point and aims like the cue ball in a 3D pool game, and power comes from a
pull meter on the side instead of pulling on the cap. The camera only moves by itself when you shoot.

What changed (replaces rounds 3 to 6):
- **Camera** (`scripts/camera_controller.gd`) is now a **perspective** orbit camera centred on the cap. This replaces
  the spec's orthographic camera, at the creator's direction, so you can see ahead to the targets.
  - One finger left/right: swing round the cap. **Where the camera looks is the aim.**
  - One finger up/down: tilt (within +/-20 degrees of the zoom's angle).
  - Pinch (two fingers), or mouse wheel / trackpad pinch in the editor: zoom. Zooming out also rises from a low
    behind-the-cap view (16 degrees) towards bird's-eye (72 degrees), so a zoomed-out view shows the whole arena.
  - It starts and resets facing from the cap to `aim_look_target` (yard centre now, the hole from M2).
  - During a shot it only pans to track the cap. It never turns or zooms by itself.
- **Aim** (`scripts/flick_input.gd`): dotted line from the cap along the camera heading to the first wall.
- **Power meter** (`scripts/power_meter.gd`, left side of the HUD): press it, drag down (85% of its height = full
  power), let go to shoot. Under 6% cancels. Locked while the cap moves. Power then goes through the same impulse
  curve as before, so the harness numbers still apply.
- Removed: tap-to-aim, pulling on the cap, the bird's-eye/behind-the-cap phases and the Camera: Still button
  (the player now controls the camera).

Headless import: exit 0, 0 lines with "error" or "warning".

### Shot harness, Godot Physics: PASS, exit 0 (no physics changes this round)
```
Godot Engine v4.7.2.stable.official.ed1daf0bf - https://godotengine.org
TOPCAPGO M1 shot harness | Godot 4.7.2-stable (official) | physics engine: GodotPhysics3D | 120 Hz
Firing 240 shots (8 cases x 30)...
cap    power           impulse  mean_dist   std_dist   mean_set    max_set   max_tilt  timeouts tunnels guide_pred  max_spin  rebound
-------------------------------------------------------------------------------------------------------------------------------------
Light  low                0.96      0.246     0.0002       0.76       0.76      0.000         0       0      0.241      0.66        -
Light  mid                3.04      2.142     0.0001       1.64       1.64      0.000         0       0      2.096      1.71        -
Light  max                8.00     10.919     0.0001       3.00       3.00      0.000         0       0     10.811      4.86        -
Light  max_into_wall      8.00      0.253     0.0001       1.98       1.98      0.000         0       0     10.811      1.79    0.483
Heavy  low                0.96      0.084     0.0002       0.54       0.54      0.000         0       0      0.084      0.43        -
Heavy  mid                3.04      0.773     0.0002       1.00       1.00      0.000         0       0      0.760      1.10        -
Heavy  max                8.00      4.160     0.0001       1.77       1.77      0.000         0       0      4.109      3.64        -
Heavy  max_into_wall      8.00      2.346     0.0003       1.25       1.25      0.000         0       0      4.109      3.23    0.384
(guide_pred = dotted-guide estimate in units; max_spin = peak |spin| rad/s;
 rebound = wall shots only, speed back off the wall / speed into it. Info only, not checks)
Saved tests/results/m1_harness.csv
[PASS] 1. every shot settles before max_settle_time (timeouts: 0)
[PASS] 2. max_tilt_deg < 2.0 (worst: 0.000)
[PASS] 3. stddev_distance < 3% of mean
[PASS] 4. no shot ends up past a wall (tunnels: 0)
[PASS] 5. light vs heavy differ >= 15% at equal impulse: low=65.8% mid=63.9% max=61.9%
HARNESS PASS
```

### Input smoke test: PASS, exit 0
```
Godot Engine v4.7.2.stable.official.ed1daf0bf - https://godotengine.org
Input smoke test | viewport (1280.0, 1280.0) | physics GodotPhysics3D
[PASS] camera is a perspective (3D) view
[PASS] camera starts behind the cap, facing the yard centre
[PASS] aim line is shown from the cap
[PASS] dragging 100 px right swings the aim 25 degrees right (-25.0)
[PASS] dragging down tilts the camera (0.0 -> 7.2)
[PASS] pinching apart zooms in (0.45 -> 0.00)
[PASS] pinching together zooms out (0.00 -> 0.61)
[PASS] mouse wheel zooms (editor)
[PASS] touches on the power meter don't swing the camera
[PASS] pressing the power meter starts charging
[PASS] dragging the meter half way gives half power (0.50)
[PASS] power arrow and guide show while charging
[PASS] camera doesn't move while charging
[PASS] letting go of the meter fires the shot
[PASS] power meter is locked while the cap moves
[PASS] camera auto-pans with the moving cap
[PASS] camera never turns by itself during the shot
[PASS] cap travelled along the aim (moved (1.846921, 0.0, -0.079286), 1.85)
[PASS] camera ends on the stopped cap (on screen at (640.0, 926.0026))
[PASS] power meter unlocks once the cap stops
[PASS] a tiny meter pull does not shoot
[PASS] toggle swaps cap type (Light -> Heavy)
[PASS] swap keeps position
[PASS] swap applies mass
[PASS] reset returns cap to spawn
[PASS] reset faces the camera back at the yard centre
[PASS] debug shot fires (1)
[PASS] debug shot fires (2)
[PASS] debug shot repeats (1.260 vs 1.260)
HUD readout:
Cap: Heavy (ready)
Last impulse: 4.00
Last distance: 1.26 u (13 cm)
Peak speed: 3.15 u/s
Settle time: 1.18 s
FPS: 145
INPUT SMOKE PASS
```
Windowed run saved `tests/results/m1_start_view.png`, `m1_zoomed_out.png`, `m1_charging.png` and `m1_shot_follow.png`.

## M1 — iPhone test and sign-off (creator)

- 2026-12-08: built from the iOS export preset and installed on the creator's **iPhone 15 Pro** with Xcode 26.6
  (`xcodebuild` + `devicectl`, team 75U44C6T4U, bundle `com.topcapgo.sqobhingo`). First the round-6 controls, then
  reinstalled with the round-7 pool-style controls.
- Creator feedback from the Mac and phone sessions drove rounds 2 to 7 above: light cap faster, caps open side up,
  more wall bounce, and finally pool-style camera and power-meter controls.
- **Creator confirmed M1 is done** on 2026-12-08, after the coordinator summarised: all tests pass, it runs on the
  iPhone, and the feel is right.
- Still open for later tuning on device: camera swing speed, power meter size, and how small the cap looks when zoomed out.

## M2 — Concrete Alley + hole: automated runs (Claude Code, 2026-12-08)

Built from the M2 section of `docs/MILESTONES.md`; what was built and why is in `docs/M2_SPEC.md`.
**Not yet played on the iPhone.**

### How the hole got here (failed attempts, for the record)
1. Ring of rotated boxes round the opening: caps that slowed near the hole stopped dead about 0.6 from its centre.
   The boxes' outer faces were buried under the floor slab and caught the cap's bottom edge.
2. Convex pieces instead of boxes: same stop at the edge of the hole's square gap.
3. One triangle mesh for the gap: fixed medium and fast shots, but slow caps still caught at the gap's edge.
   Cause: with `contact_max_allowed_penetration` 0.01 a cap sat 1 cm into the floor. At 0.001 the slow shots roll on
   smoothly. Kept: triangle mesh + 0.001.
4. Lip bevel: tried 0.04 to 0.08 deep and up to 0.12 wide. Deeper bevels let caps slip in from further out without
   getting the heavy cap to skim. Kept 0.04 x 0.04.

### Headless import
`$GODOT --headless --path . --import` exit 0, no errors or warnings.

### Shot harness (M1 + M2): PASS, exit 0, 22 s wall time
```
Godot Engine v4.7.2.stable.official.ed1daf0bf - https://godotengine.org
TOPCAPGO shot harness (M1 + M2) | Godot 4.7.2-stable (official) | physics engine: GodotPhysics3D | 120 Hz
M1: 240 shots (8 cases x 30). M2: 11624 shots + 16 placed caps, in 391 yard copies...
Physics time 3.2 s, 389 ticks
== M1: sandbox yard ==
cap    power           impulse  mean_dist   std_dist   mean_set    max_set   max_tilt  timeouts tunnels guide_pred  max_spin  rebound
-------------------------------------------------------------------------------------------------------------------------------------
Light  low                0.96      0.246     0.0003       0.75       0.75      0.000         0       0      0.241      0.66        -
Light  mid                3.04      2.142     0.0001       1.63       1.63      0.000         0       0      2.096      1.71        -
Light  max                8.00     10.919     0.0002       2.99       2.99      0.000         0       0     10.811      4.86        -
Light  max_into_wall      8.00      0.237     0.0002       1.97       1.97      0.000         0       0     10.811      1.79    0.483
Heavy  low                0.96      0.084     0.0002       0.53       0.53      0.000         0       0      0.084      0.43        -
Heavy  mid                3.04      0.773     0.0003       0.99       0.99      0.000         0       0      0.760      1.10        -
Heavy  max                8.00      4.159     0.0008       1.76       1.77      0.000         0       0      4.109      3.64        -
Heavy  max_into_wall      8.00      2.336     0.0003       1.25       1.25      0.000         0       0      4.109      3.23    0.385
(guide_pred = dotted-guide estimate in units; max_spin = peak |spin| rad/s;
 rebound = wall shots only, speed back off the wall / speed into it. Info only, not checks)
[PASS] 1. every shot settles before max_settle_time (M1 timeouts: 0, M2 timeouts: 0)
[PASS] 2. max_tilt_deg < 2.0 (M1 worst: 0.000, M2 worst: 0.000)
[PASS] 3. stddev_distance < 3% of mean
[PASS] 4. no shot ends up past a wall (tunnels: 0)
[PASS] 5. light vs heavy differ >= 15% at equal impulse: low=65.8% mid=63.9% max=61.9%
== M2: Concrete Alley ==
Surfaces (power 0.50, same lane):
  Light   smooth concrete 2.142  rough concrete 1.483  sand 0.832
  Heavy   smooth concrete 0.773  rough concrete 0.618  sand 0.407
[PASS] 6. each surface stops the same shot >= 10% shorter: smooth > rough > sand
Hole capture:
  [ok] gentle   Light  stop 0.0 past centre       captured=true lip=true end y=-0.122
  [ok] gentle   Light  stop 0.5 past centre       captured=true lip=true end y=-0.122
  [ok] graze    Light  offset 0.40, stop 0.0 past captured=false lip=true end y=0.038
  [ok] graze    Light  offset 0.40, stop 0.5 past captured=false lip=true end y=0.039
  [ok] lip_rest Light  rest 0.38 from centre      captured=false lip=false end y=0.038
  [ok] lip_rest Light  rest 0.45 from centre      captured=false lip=false end y=0.039
  [ok] gentle   Heavy  stop 0.0 past centre       captured=true lip=true end y=-0.122
  [ok] gentle   Heavy  stop 0.5 past centre       captured=true lip=true end y=-0.122
  [ok] graze    Heavy  offset 0.40, stop 0.0 past captured=false lip=true end y=0.038
  [ok] graze    Heavy  offset 0.40, stop 0.5 past captured=false lip=true end y=0.039
  [ok] lip_rest Heavy  rest 0.38 from centre      captured=false lip=false end y=0.038
  [ok] lip_rest Heavy  rest 0.45 from centre      captured=false lip=false end y=0.039
  Lip scan (cap at rest, centre this far from the hole centre):  0.24 falls in  0.27 falls in  0.30 falls in  0.33 falls in  0.36 holds  0.39 holds  (info)
[PASS] 7. dead-centre shots are IN; near misses on the lip (grazing or resting) are NOT
Pass over the hole from 1.2 away (first pass only; later rebounds inside the court are info):
  Light   p0.3 short  p0.4 IN  p0.5 IN  p0.6 IN  p0.7 IN  p0.8 IN  p0.9 IN  p1.0 over
  Heavy   p0.3 short  p0.4 short  p0.5 short  p0.6 IN  p0.7 IN  p0.8 IN  p0.9 IN  p1.0 IN
[PASS] 8. a fast pass (Light cap, max power) skims over the hole and is NOT captured
Out of bounds:
  [ok] Light  north edge, power 0.7          out=true placed at (2.99, -4.73) y=0.039 on_edge=true near=true
  [ok] Light  north edge, power 1.0          out=true placed at (2.99, -4.73) y=0.039 on_edge=true near=true
  [ok] Light  corner, max                    out=true placed at (7.73, 4.73) y=0.039 on_edge=true near=true
  [ok] Light  off the world, from the apron  out=true placed at (7.73, -0.01) y=0.039 on_edge=true near=true
  [ok] Heavy  north edge, power 0.7          out=true placed at (2.99, -4.73) y=0.039 on_edge=true near=true
  [ok] Heavy  north edge, power 1.0          out=true placed at (2.99, -4.73) y=0.039 on_edge=true near=true
  [ok] Heavy  corner, max                    out=true placed at (7.73, 4.73) y=0.039 on_edge=true near=true
  [ok] Heavy  off the world, from the apron  out=true placed at (7.73, -0.01) y=0.039 on_edge=true near=true
  [ok] Light  nearest spot blocked           out=true placed at (0.90, -4.73) y=0.039 on_edge=true near=true
  [ok] Heavy  nearest spot blocked           out=true placed at (0.90, -4.73) y=0.039 on_edge=true near=true
[PASS] 9. caps that leave are placed at the nearest legal edge spot after settling (no rebound, shot counts)
Routes into the hole court (ends inside the court, any power):
  east   8/16 shots end inside
  south  8/16 shots end inside
  west   8/16 shots end inside
  north  8/16 shots end inside
[PASS] 10. at least 2 routes into the hole court (open: 4)
No one-shot sweep: 11520 shots (4 starts x 144 angles every 2.5 deg x 10 powers x 2 caps)
  captured 0 | touched the lip 0 | ended inside the court 0 | went out 3198
[PASS] 11. no one-shot hole from any start (captures: 0 of 11520)
HARNESS PASS
```

### Input smoke test: PASS, exit 0 (M1 checks plus the M2 ones at the end)
```
Godot Engine v4.7.2.stable.official.ed1daf0bf - https://godotengine.org
Input smoke test | viewport (1280.0, 1280.0) | physics GodotPhysics3D
[PASS] camera is a perspective (3D) view
[PASS] camera starts behind the cap, facing the yard centre
[PASS] aim line is shown from the cap
[PASS] dragging 100 px right swings the aim 25 degrees right (-25.0)
[PASS] dragging down tilts the camera (0.0 -> 7.2)
[PASS] pinching apart zooms in (0.45 -> 0.00)
[PASS] pinching together zooms out (0.00 -> 0.61)
[PASS] mouse wheel zooms (editor)
[PASS] touches on the power meter don't swing the camera
[PASS] pressing the power meter starts charging
[PASS] dragging the meter half way gives half power (0.50)
[PASS] power arrow and guide show while charging
[PASS] camera doesn't move while charging
[PASS] letting go of the meter fires the shot
[PASS] power meter is locked while the cap moves
[PASS] camera auto-pans with the moving cap
[PASS] camera never turns by itself during the shot
[PASS] cap travelled along the aim (moved (1.842713, 0.0, -0.161165), 1.85)
[PASS] camera ends on the stopped cap (on screen at (640.0, 924.6323))
[PASS] power meter unlocks once the cap stops
[PASS] a tiny meter pull does not shoot
[PASS] toggle swaps cap type (Light -> Heavy)
[PASS] swap keeps position
[PASS] swap applies mass
[PASS] reset returns cap to spawn
[PASS] reset faces the camera back at the yard centre
[PASS] debug shot fires (1)
[PASS] debug shot fires (2)
[PASS] debug shot repeats (1.260 vs 1.260)
HUD readout:
Cap: Heavy (ready) on smooth concrete
Run: 1 shot | lip misses 0 | outs 0
Last impulse: 4.00
Last distance: 1.26 u (13 cm)
Peak speed: 3.15 u/s
Settle time: 1.17 s
FPS: 145
[PASS] Start button moves the cap to start 2
[PASS] camera faces the hole from the new start
[PASS] a slow shot over the hole drops in (in_hole)
[PASS] hole banner shows (IN THE HOLE in 1 shot)
[PASS] power meter is locked once the cap is in the hole
[PASS] readout counts the shots this run
[PASS] Reset starts a new run and unlocks the meter
[PASS] cap that left is placed back on the edge (at 2.99, -4.73)
[PASS] the out shot still counts (shots 1, outs 1)
[PASS] out banner shows (OUT - back to the edge)
HUD readout:
Cap: Heavy (ready) on smooth concrete
Run: 1 shot | lip misses 0 | outs 1 | out: placed at the edge
Last impulse: 6.00
Last distance: 1.35 u (13 cm)
Peak speed: 4.77 u/s
Settle time: 0.89 s
FPS: 145
INPUT SMOKE PASS
```
Windowed run (`-- --screenshot`) saved `tests/results/m2_alley_overview.png` and `tests/results/m2_in_hole.png`
along with the M1 screenshots.

## M2 — iPhone test (creator)
- 2026-12-09: played on the iPhone. "The game plays." Hole at about 3 shots is not too hard; it should be harder.
- The playground and obstacles look very basic and still ugly.
- Vision change: not one fixed arena, but like golf, travelling to a destination across a much larger arena.
  This led to `docs/COURSE_DESIGN.md` and the revised milestones (M3 greybox course, M4 art pass).

## Back Gate Bend · 10 December 2026 · Codex

Owner approved course mastery and competitive play equally, the four-player prototype before art, direct tags and own-shot qualification. Codex built the 24 × 16 yard, map, numbered caps, match HUD, turn order, title transfer, clear exits, rematch and cap-width guide from revision 5878854. The solo comparison is scenes/main.tscn.

Godot 4.7.2 headless tests passed for the M1/M2 shot harness, solo input and tests/back_gate_match.tscn. Scripted Light routes took four and six shots with rivals held still. Match checks covered the P3 bonus then P4, transfer, re-entry, indirect contacts, a displaced runner, blocked launch, edge placement, a winner and rematch. The initial camera was widened to show all four caps. No human match timing yet.

Exported the iOS debug Xcode project and verified the game pack contains the match and yard. Godot logged macOS certificate lookup and editor settings write errors. Windowed launch failed during macOS app initialisation. Graphics, frame rate, signing and touch feel await device verification. Next playtest checks whether a nearby rival changes a player's route and whether players want a rematch.

## Back Gate Bend on iPhone · 11 December 2026 · owner notes

- Played on the iPhone 15 Pro. Shots feel fine for now (no haptics or sounds yet).
- Rule change: touching the Killer at all should kill, whether the Killer hits you or you bump into them. Built and covered by
  tests/back_gate_match.tscn ("runner bumping into the Killer is out", "cap knocked into the Killer is out").
- Courses disappointing: they don't go anywhere, no challenge or destination, the same rectangle overcrowded with obstacles.
  Course redesign is being handled separately.

## Back Yard to School Gate · 11 December 2026 · Claude

Creator confirmed the course rules (penalty shot for your own cap going out, drain sends the cap back to its shot's
start, places vary between courses) and said to build it.

- **Slopes dropped.** `tests/slope_probe.tscn`: the tilt-locked cap slides down a slope fine but can't climb an
  uphill grade reliably (GodotPhysics and Jolt, smooth curves, rounded collider). So the course is flat: the alley is
  polished tiles (cap friction 0.12) instead of a downhill, and the ramp became the school fence with a 1.5-wide gate.
- **Floor:** collision is four box slabs around the hole (a triangle-grid floor snagged caps on internal edges);
  surfaces change friction and damping through zones. Dirt and drain damping lowered so fast caps can cross.
- Route 130.2 units, par 15. The par bot takes 21 shots.
- Godot 4.7.2, headless, `--fixed-fps 60`, all pass with no errors or warnings: shot_harness (11/11),
  course_harness (C1–C7: tee can't pass the yard gate, alley mouth can't reach the road, 0 of 2592 road shots hole
  in one, seams don't catch, gentle in / graze out, 14 out-of-bounds placements next to where the cap left),
  course_match (penalty, drain return, fast drain crossing, bot 21), back_gate_match, input_smoke.
- Windowed screenshots: `tests/results/course-tee.png`, `course-gutter.png`, `course-hole.png`, `course-map.png`.
- Installed and launched on the iPhone 15 Pro on 12 December 2026; waiting on the creator's playtest notes.

## Back Yard to School Gate on iPhone · 13 December 2026 · creator's notes (relayed)

- Too long: cut it in half, after the turn. Blocks that do nothing are boring; wants moving obstacles that suit
  turns (gates, posts rising and sinking, swinging hammers), rocks to hide behind or ramp off, cracks and twigs that
  slow you, water, two routes (a thin ledge with hammers, and a longer safer way), raised so going off is a fall, and
  an odd-shaped hole that isn't walled in. Maroon cracked stoep, no houses, "alive".
- Hates the blue halos. The aim indicator should stick out only about 2 cm past the cap. Fruit slices in the caps.
- Rules: extra shot after the hole and after each kill; the Killer lasts 30 s, +20 s per kill, halo blinks near the
  end, then they're no longer the Killer.

## The Back Yard · 13 December 2026 · Claude

Built from those notes: `scenes/courses/back_yard.tscn`, spec in `docs/M3_SPEC.md`.
- Godot 4.7.2, headless, `--fixed-fps 60`, all pass with no errors or warnings: shot_harness, course_harness
  (C1 0 of 1440 shots hole in one; C2 both ways open; C3 joins; C4 hole shape; C5 12 of 12 falls off the wall
  really drop and go back on the wall clear of the hammers; C6 doors, posts, hammer; C7 4 of 18 fast shots land
  behind the rock, none stays on top), course_match (bot 6 shots on the short way, par 7), back_gate_match,
  input_smoke.
- Found and fixed on the way: caps balancing on a rock's point (a cap can't tip), a triangle-mesh hole edge that
  caught caps, a dark square round the hole and ground drawn off the edge (it hid the drop).
- Windowed screenshots: `tests/results/course-tee.png`, `course-map.png`, `course-off-wall.png`,
  `course-puddle.png`, `course-hole.png`; logo `art/topcapgo-logo.png`.
- Installed and launched The Back Yard on the iPhone 15 Pro on 14 December 2026 (build from commit c1e245d);
  waiting on the creator's playtest notes.

## The Back Yard on iPhone · 14 December 2026 · creator's notes (relayed)

- "It's starting to feel more like a game." Kiwi, watermelon, orange clear; the lemon hard to see. Wanted the fruit
  slice raised up inside the cap.
- Hammers: more of them (four). Pop-up posts and the opening and closing gates: liked.
- Twigs weirdly placed, no purpose: every piece should be a hindrance or a launcher. Water an alright touch but out of
  place. Everything should work towards the hole and the momentum of play.
- Hole: should be like a crack in the floor, roughly round but not quite, eroded, so hitting the wrong part of the
  edge at speed kicks you out. Not a trapezium.
- Rocks working as launchers is cool, but they look round, so no one would guess you can jump them.
- The Killer needs to show its timer going down. Becoming the Killer should switch the game into Killer mode.
  Two routes are cool but may make runners hard for the Killer to reach: try it and see.
- New: checkpoints. Fall off and go back, paying for being clumsy.
- Rule fix: a cap pushed into the hole by someone else becomes the Killer (the pusher's blunder). Bug: pushing a cap
  in showed "P2 exits" and the title went wrong.

## The Back Yard, pass 2 · 14 December 2026 · Claude

- Fruit slice thicker and domed, sitting higher in the cap; lemon a stronger yellow (`tests/results/cap-gallery.png`).
- Four hammers on the wall (x 5.5, 11.5, 17.5, 23.5; periods 2.6–3.4 s). All branches and leaf patches removed. The
  puddle moved from the side path to just behind the hole: overhit the hole and you're in the water (back, +1).
- Hole is an eroded crack: 15-point uneven, roughly round outline with two dents. A medium shot through the middle
  drops; one grazing the edge rolls on; very fast caps can be kicked out.
- **Bug found and fixed:** caps sank 1.4 mm into the box floor but less into the hole's mesh, so the edge of the
  hole area was a tiny step that stopped caps dead and threw them back (from some speeds, every time). The hole now
  sits 1.5 mm lower (`seam_drop`). This may have been biting players on the green before.
- Rocks are ramps: pale long slope with two painted yellow arrows, peak pushed to the back.
- Checkpoints (yellow flag marks): halfway along the wall, past the yard gate, the yard exit, past the side-path door,
  the corner, and two on the green. Fall off on your own shot: back to the last one you passed (tee if none), +1.
- Knocked into the hole: that cap becomes the Killer (no bonus shot, full clock).
- Killer mode: "KILLER MODE / P# is hunting!" banner, a red glow round the screen, a big "KILLER P# 0:23" clock under
  the roster with a bar running down (says "waits" on other players' turns, flashes in the last 5 s), and a gold ring
  that empties round the Killer's cap with the seconds above it.
- The test bot (no timing of obstacles, random wait) now takes 14 shots on the short way (par 7): the hammers knock it
  off often. Tell me if par should go up.
- Godot 4.7.2 headless, `--fixed-fps 60`: shot_harness, course_harness, course_match, back_gate_match, input_smoke
  all pass with no errors or warnings.
- Pass 2 installed and launched on the iPhone 15 Pro on 15 December 2026 (build from commit f564c6a); waiting on the creator's notes.

## Market Day · 15 December 2026 · local candidate 0.1 (2)

Based on b3ee8f4 with the 14 December rules. Implementation commits f631650, d5a95c7 and 274f105.
See [the design review and test plan](MARKET_DAY.md) for the decisions, references and reproduction steps.

| Suite | Result on Godot 4.7.2, fixed 60 fps |
| --- | --- |
| shot_harness | Pass. Prior cap, collision and hole checks retained. |
| input_smoke | Pass. Automated input only. |
| back_gate_match | Pass. Earlier arena and shared rules. |
| course_harness | Pass. No holes in 1,440 sampled shots. 594 off course. Both opening routes reachable. Twelve wall drops and returns, both weights. Doors, posts, hammers and seam tests passed. Four of 18 fast shots landed behind the rock. |
| market_routes | Pass. Five straight legs each way using actual light-cap impulses. Ten stops within 0.28 units of the intended point. A straight shot hit the crate. Camera checks chose the opening around the crate and the approach to Lime. |
| course_match | Pass. Four live openings, occupied stamp, all four rematch positions, checkpoint and water penalties, hammer recovery. The same impulse protected P2 behind the stall and tagged P2 one unit to the side. Time paused for the runner. Extra time, bonus and expiry to the shared tee passed. |

The scripted light cap got to the hole in **seven** counted shots with the other three caps parked. The harness and obstacle timing changed from the previous run. This is a feasibility check, not a measured improvement, a player average or a reason to change par. The first runner and Killer chase positions were staged to isolate the sightline.

**Visual review.** Apple M1, Metal Mobile, 1280 × 720. The [opening](../tests/results/market-opening.png), [map](../tests/results/market-map.png), [staged hunt](../tests/results/market-hunt.png) and [staged green](../tests/results/market-green.png) show the first art pass. After capture, darkened the ground, corrected instance colours, cropped the roster fruit to circles, moved bench slots up, moved names off the bridges and trimmed a rough patch at the edge. Saw the revised opening running in Godot. Kept the live game undisturbed. Run F6 on the preview scene to refresh all four images.

**Release check.** A trial scene-only export missed script dependencies. Returned to all resources, excluded generated builds and checked the pack separately. The final pack loaded headless for 180 frames outside the source tree. Xcode built an unsigned arm64 Release app for generic iOS. The embedded TOPCAPGO.pck SHA-256 matched the exported pack, f6fffa5aad36a28ff3176514260c79eb81eaaed2cb68a5c96255d7c5ff2f53db. The local Xcode project is in build/market-day-release. Generated builds are ignored by Git.

**Limitations.** Godot reported a macOS certificate lookup error in the sandbox and a missing boot splash fullsize property on export. Xcode logged simulator service warnings. No script failures in the six suites or final pack check. No signing, device installation, on-phone test, simulator play, upload or external testers for this revision. Check the splash, icon, audio, thermal performance, touch and real match pacing on hardware. Build number availability has not been checked against App Store Connect.

## Market Day merged into the main copy · 15 December 2026 · Claude

The ChatGPT/Codex copy (`~/Documents/ChatGPT/Topcapgo(sqobhingo)/TOPCAPGO`, branch `codex/fruit-yard-v1`) was merged
into `main` here at the creator's request: a clean fast-forward from b3ee8f4 to 5b63811, no conflicts. In plain words,
that build adds:

- **Market Day:** the market route of the Back Yard became a fruit market, with eight crates to hide behind (they block
  direct shots), the three rocks kept as risky hops, and two **crossings** between the wall and the market (Lime, early;
  Mango, late), so the Killer can reach runners on either route.
- **Shared tee:** everyone launches from the same citrus stamp; waiting caps sit on a rack and can't be hit. If a rival
  is on the stamp you get the nearest free spot. Every cap starts light.
- **Rematch rotates** who goes first. Restart mid-match keeps the opener.
- **Checkpoints:** five more, twelve in all. A fall before the first flag sends you back to your launch point.
- **Camera** can suggest a route for a runner (never steers a moving shot). The Killer clock also runs while the
  Killer looks at the map.
- **Citrus app icon.** Generated builds are left out of the game pack.
- New docs: `docs/MARKET_DAY.md` (design and test plan), new rules section in `docs/GAME_RULES.md`. New tests:
  `tests/market_routes.tscn` and `tests/market_preview.tscn` (screenshots).

Checks after the merge, Godot 4.7.2 headless `--fixed-fps 60`: shot_harness, course_harness, course_match,
back_gate_match, input_smoke and market_routes all pass. The Codex build was signed with the same Apple Development
certificate and team as earlier installs and installed on the iPhone 15 Pro on 15 December; the phone then said the
developer was untrusted (fix on the phone: Settings → General → VPN & Device Management → the Apple Development
profile → Trust). Not yet played on the phone.
