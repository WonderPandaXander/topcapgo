# TOPCAPGO

**Current game: "The Back Yard", the first journey course (M3, December 2026).**
Four-player landscape pass-and-play on a short course raised up on blocks, so going off the edge is a fall. From the
back step (tee) you choose: the short way along the thin wall, where two hammers swing across, or the long way through
a sliding gate, across the yard between pop-up posts and rocks, through a second sliding door and past the puddle to
the green. The hole under the tree is a trapezium with nothing round it. Par 7. Open `project.godot` and press F5;
the main scene is `scenes/course_match.tscn`. Logo: `art/topcapgo-logo.png`.

- Drag to aim (a short pointer shows the direction), pinch to zoom, pull the left meter down to shoot.
  Map shows the whole course. Cap swaps light/heavy. Each cap has a fruit slice in it.
- Off the course on your own shot: back to the edge where you left, **plus one penalty shot**. Knocked off by
  someone else or a hammer: back on, no penalty. Stop in the puddle: back to where that shot started, plus one.
- Reach the hole for the Killer title and an extra shot. The Killer has 30 seconds (their own turns), +20 s and an
  extra shot for each kill; the red halo blinks near the end, then they go back to the tee as a runner. Any cap
  that touches the Killer is out. Last cap wins.

Back Gate Bend (`scenes/back_gate_match.tscn`, Codex, 10 December) and the Concrete Alley solo scene still work and
keep their tests.

## Versions
- Godot **4.7.2.stable.official.ed1daf0bf** (Mobile renderer). On this Mac the binary is
  `/Users/user/Downloads/Godot.app/Contents/MacOS/Godot`, not `/Applications`. Moving Godot.app to `/Applications` is fine.
- Xcode 26.6.
- 3D physics: **Godot Physics** (`GodotPhysics3D`), 120 ticks/s, contact max allowed penetration 0.001. Jolt was tried
  and failed the repeatability check; see `docs/PLAYTEST_LOG.md`.

```bash
export GODOT=/Users/user/Downloads/Godot.app/Contents/MacOS/Godot
```

## World scale
1 unit is about 10 cm. Concrete Alley is 16 x 10 units inside its edge line (the M1 sandbox yard is 14 x 8).
The hole is radius 0.45 at the pit wall and 0.49 at floor level. The cap is radius 0.25, height 0.08 (provisional; a real cap is smaller,
but this scale keeps the physics stable and the cap readable). Gravity is Godot's default 9.8 units/s².

## Solo comparison in the editor
1. Open Godot, Import, pick this folder's `project.godot`.
2. Open `scenes/main.tscn` and press F6 to play Concrete Alley.
3. Controls (pool-style). The mouse acts as a finger (`emulate_touch_from_mouse` is on).
   - **Drag** anywhere on the arena: left/right swings the camera round your cap, and where it looks is your aim.
     Up/down tilts the camera.
   - **Zoom:** pinch on the phone; mouse wheel or trackpad pinch in the editor. Zooming out rises towards bird's-eye.
   - **Shoot:** press the **power meter** on the left, drag it down, let go. A tiny pull cancels.
   - The camera only moves by itself during a shot, to follow the cap.
4. Buttons: **Reset** puts the cap back at the current start and starts a new run, **Cap: Light/Heavy** swaps the type in
   place (only when the cap is still), **Start N** moves to the next of the 4 start spots, **Debug shot** fires the same
   fixed shot every time from `debug_spawn`.
5. Get the cap into the hole in the middle of the brick court. A banner says how many shots it took and the meter locks
   until Reset. A cap that stops past the white edge line goes back to the nearest free spot on the edge.
   The readout shows the run: shots, near misses on the lip and outs.

## Tests
```bash
# Parse/import everything (should print no errors)
$GODOT --headless --path . --import

# Shot harness, M1 + M2 (about 25 s). Exit 0 = pass, 1 = fail. Writes tests/results/m1_harness.csv and m2_harness.csv
#   M1: 2 caps x (low, mid, max, max-into-wall) x 30 shots in the sandbox yard (checks 1-5)
#   M2: surfaces, hole capture, fast pass-over, out of bounds, routes, and the no-one-shot sweep (checks 6-11)
$GODOT --headless --path . res://tests/shot_harness.tscn
# Quicker sweep while tuning (every 10 degrees instead of 2.5)
$GODOT --headless --path . res://tests/shot_harness.tscn -- --sweep-step=10

# Journey course: physics sweeps (both routes, no hole in one, joins, hole shape, falls, moving obstacles, rocks)
$GODOT --headless --path . --fixed-fps 60 res://tests/course_harness.tscn
# Journey course match: tee, camera, map, falls and penalties, the puddle, hammers, and a bot round the course
$GODOT --headless --path . --fixed-fps 60 res://tests/course_match.tscn
# Logo (needs a window): saves art/topcapgo-logo.png
$GODOT --path . res://tests/logo_snapshot.tscn
# Slope probe (why the course is flat)
$GODOT --headless --path . res://tests/slope_probe.tscn

# Input smoke test: drives main.tscn with synthetic touches/mouse (orbit, tilt, pinch, power meter, shot follow, swap, reset,
# debug shot, start spots, hole banner and meter lock, out-of-bounds placement)
$GODOT --headless --path . res://tests/input_smoke.tscn
# Same, windowed, saving screenshots to tests/results/
$GODOT --path . res://tests/input_smoke.tscn -- --screenshot
```
To compare physics engines without editing `project.godot`, put an `override.cfg` in the project root containing
`[physics]` and `3d/physics_engine="Jolt Physics"`, run the harness, then delete the file.

## Tuning files
Everything you'd tweak by feel lives in resources or exported variables, editable in the Inspector:

| What | Where |
|------|-------|
| Light / heavy caps: mass, friction, bounce, linear & angular damping, colour, coin colour (`insert_color`) | `config/caps/light.tres`, `config/caps/heavy.tres` |
| Shot: power meter dead zone, min/max impulse, power curve, aim line & guide look, debug shot | `config/flick_tuning.tres` |
| Power meter travel and colours | exported on `PowerMeter` in `scenes/ui/hud.tscn` (`scripts/power_meter.gd`) |
| Cap size, settle speed/time, max settle time, fall limit | exported on `scenes/actors/bottle_cap.tscn` (`scripts/cap_physics.gd`) |
| Hole: radius, pit depth, lip bevel, capture depth, capture speed, footprint tolerance, look | `config/hole.tres` |
| Surfaces: extra damping (grip) and look for smooth concrete, rough concrete, sand, out-of-bounds gravel | `config/surfaces/*.tres` |
| Camera: field of view, zoom distances, pitch at closest/farthest zoom, tilt range, look-ahead, touch sensitivity (orbit, tilt, pinch, wheel), follow speed | exported on the Camera node in `scenes/main.tscn` (`scripts/camera_controller.gd`) |
| Yard size, floor/wall friction and bounce, apron width, out margin, edge padding | exported on the yard root in `scenes/yards/concrete_alley.tscn` (`scripts/yard.gd`) |
| Arena layout: walls and crates (`Block`, size + colour), start spots (`StartZone`), sand/rough patches (`SurfaceZone`), the hole | child nodes of `scenes/yards/concrete_alley.tscn`: move them in the editor |
| Harness thresholds, power levels, spawns | exported on `tests/shot_harness.tscn` |

After changing a cap or flick value, rerun the harness. Check 5 needs light and heavy at least 15 % apart.

## Run on your iPhone
The project has an iOS export preset (`export_presets.cfg`: team `75U44C6T4U`, bundle `com.topcapgo.sqobhingo`,
exports an Xcode project). Quick path from the command line, with the phone unlocked:
```bash
$GODOT --headless --path . --export-debug "iOS" build/ios/TOPCAPGO.ipa
xattr -cr build/ios   # Desktop files carry Finder metadata that breaks code signing
xcodebuild -project build/ios/TOPCAPGO.xcodeproj -scheme TOPCAPGO -configuration Debug -destination 'generic/platform=iOS' -allowProvisioningUpdates -derivedDataPath /tmp/topcapgo_dd build
xcrun devicectl device install app --device <device id from 'xcrun devicectl list devices'> /tmp/topcapgo_dd/Build/Products/Debug-iphoneos/TOPCAPGO.app
```
Build DerivedData outside the Desktop folder for the same signing reason. Manual steps in the editor:

1. **Export templates:** in Godot, Editor → Manage Export Templates → Download and Install (for 4.7.2).
2. **iOS preset:** Project → Export → Add… → iOS.
   - **Bundle Identifier:** something unique you own, e.g. `com.yourname.topcapgo`.
   - **App Store Team ID:** your 10-character Apple Developer Team ID (Xcode → Settings → Accounts, or developer.apple.com → Membership).
   - Leave the provisioning profile fields empty to let Xcode manage signing automatically.
   - Orientation already comes from the project (sensor landscape).
3. **Export Project** to a folder outside this repo (for example `../topcapgo_ios/`, or `build/`, which git ignores). This creates an Xcode project.
4. Open the generated `.xcodeproj` in Xcode. Under Signing & Capabilities pick your team and tick "Automatically manage signing".
5. Plug in the iPhone (Developer Mode on: Settings → Privacy & Security → Developer Mode), pick it as the run destination, press Run.
6. Play, then write feel notes in `docs/PLAYTEST_LOG.md` under "iPhone feel notes".

## Layout
```
scenes/main.tscn              Concrete Alley, cap, camera, flick input, HUD, light
scenes/yards/concrete_alley.tscn  M2 arena: hole court, cover, bank walls, 4 start spots, rough and sand patches
scenes/yards/sandbox_yard.tscn    M1 walled yard, kept for the M1 harness checks
scenes/actors/bottle_cap.tscn RigidBody3D cap: cylinder collider + crown mesh built in code
scenes/ui/hud.tscn            buttons, power meter, debug readout, safe-area margins
scripts/                      cap_physics, cap_visual, cap_type, flick_input, flick_tuning, camera_controller, hud, main,
                              yard, block, hole, hole_config, surface_zone, surface_type, start_zone, procedural_textures
config/                       cap types, flick tuning, hole, surfaces (.tres)
tests/                        shot harness, input smoke test, results/
docs/                         milestones, course design, M1-M3 specs, game rules, playtest log
```
