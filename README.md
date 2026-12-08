# TOPCAPGO

A true-3D, landscape, touch-first iPhone game about flicking bottle caps, based on Sqobhingo, a Zimbabwean
childhood game. Built in Godot 4 with GDScript. **Current milestone: M1, the physics sandbox** (see `docs/MILESTONES.md`).

## Versions
- Godot **4.7.2.stable.official.ed1daf0bf** (Mobile renderer). On this Mac the binary is
  `/Users/user/Downloads/Godot.app/Contents/MacOS/Godot`, not `/Applications`. Moving Godot.app to `/Applications` is fine.
- Xcode 26.6.
- 3D physics: **Godot Physics** (`GodotPhysics3D`), 120 ticks/s. Jolt was tried and failed the repeatability check;
  see `docs/PLAYTEST_LOG.md`.

```bash
export GODOT=/Users/user/Downloads/Godot.app/Contents/MacOS/Godot
```

## World scale
1 unit is about 10 cm. The yard is 14 x 8 units. The cap is radius 0.25, height 0.08 (provisional; a real cap is smaller,
but this scale keeps the physics stable and the cap readable). Gravity is Godot's default 9.8 units/s².

## Run in the editor
1. Open Godot, Import, pick this folder's `project.godot`.
2. Press Play (F5). `scenes/main.tscn` is the main scene.
3. Controls (pool-style). The mouse acts as a finger (`emulate_touch_from_mouse` is on).
   - **Drag** anywhere on the arena: left/right swings the camera round your cap, and where it looks is your aim.
     Up/down tilts the camera.
   - **Zoom:** pinch on the phone; mouse wheel or trackpad pinch in the editor. Zooming out rises towards bird's-eye.
   - **Shoot:** press the **power meter** on the left, drag it down, let go. A tiny pull cancels.
   - The camera only moves by itself during a shot, to follow the cap.
4. Buttons: **Reset** puts the cap back at the start, **Cap: Light/Heavy** swaps the type in place (only when the cap is still),
   **Debug shot** fires the same fixed shot every time from `debug_spawn`.

## Tests
```bash
# Parse/import everything (should print no errors)
$GODOT --headless --path . --import

# M1 shot harness: 2 caps x (low, mid, max, max-into-wall) x 30 shots. Exit 0 = pass, 1 = fail.
# Writes tests/results/m1_harness.csv
$GODOT --headless --path . res://tests/shot_harness.tscn

# Input smoke test: drives main.tscn with synthetic touches/mouse (orbit, tilt, pinch, power meter, shot follow, swap, reset, debug shot)
$GODOT --headless --path . res://tests/input_smoke.tscn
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
| Cap size, settle speed/time, max settle time | exported on `scenes/actors/bottle_cap.tscn` (`scripts/cap_physics.gd`) |
| Camera: field of view, zoom distances, pitch at closest/farthest zoom, tilt range, look-ahead, touch sensitivity (orbit, tilt, pinch, wheel), follow speed | exported on the Camera node in `scenes/main.tscn` (`scripts/camera_controller.gd`) |
| Yard size, wall sizes, floor/wall friction and bounce, concrete look | exported on `scenes/yard.tscn` (`scripts/yard.gd`) |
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
scenes/main.tscn              sandbox: yard, cap, camera, flick input, HUD, light
scenes/yard.tscn              floor (thick box), perimeter walls, inner wall, procedural concrete
scenes/actors/bottle_cap.tscn RigidBody3D cap: cylinder collider + crown mesh built in code
scenes/ui/hud.tscn            buttons, power meter, debug readout, safe-area margins
scripts/                      cap_physics, cap_visual, cap_type, flick_input, flick_tuning, camera_controller, hud, yard, main
config/                       cap types and flick tuning (.tres)
tests/                        shot harness, input smoke test, results/
docs/                         milestones, M1 spec, game rules, playtest log
```
