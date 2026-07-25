# OpenCityGame

A clean, expandable **prototype foundation** for an open-world city game, built in
**Godot 4.7** using only primitive meshes (cubes, capsules, cylinders, planes).

> This is **not** the final game. The world is a low-poly approximation of a
> single real neighborhood (recreated from a map reference) — recognizable street
> layout and block density, not centimeter accuracy. It is built from data in
> code so it can be swapped for real geographic geometry in a later phase.

## Run it

Open the project in Godot 4.7 and press **Play** (F5). `Scenes/Main.tscn` is the
main scene, so everything works immediately.

## Controls

| Action | Desktop | Mobile |
| --- | --- | --- |
| Move | `WASD` / Arrow keys | Left virtual joystick |
| Look | Click to capture mouse, then move mouse (`Esc` releases) | Drag on the right half of the screen |
| Run | Hold `Shift` | Hold **RUN** button |
| Jump | `Space` | **JUMP** button |
| Enter / exit vehicle | `E` (when prompted) | **E** button |
| Drive | `WASD` (throttle + steer) | Joystick |

The camera stays behind the player; rotating it enters free-look, and after a
short idle it eases back behind the character (modern open-world feel).

The on-screen touch controls appear automatically only on touchscreen devices.

## Project structure

```
/Scenes      Main, Player, Vehicle scenes
/Scripts     GameInput (autoload), Player, WorldBuilder, Vehicle
/UI          TouchControls scene + virtual joystick / look-area / button scripts
/Materials   Simple StandardMaterial3D resources
/Assets      Reserved for future imported assets (currently empty)
```

### How the pieces fit together

- **`Scripts/GameInput.gd`** — autoloaded singleton that unifies keyboard/mouse
  and touch input. Gameplay reads from it, so input sources can be added later
  without touching the player.
- **`Scripts/Player.gd`** — third-person `CharacterBody3D` with camera-relative
  walk/run/jump. The camera is a manual yaw/pitch pivot rig for predictable
  behaviour; the model rotates to face movement independently of the camera.
- **`Scripts/WorldBuilder.gd`** — builds the mapped neighborhood (the area
  inside the red boundary of the reference map) from data: arrays of road lines
  define the street grid, blocks get low-poly **sidewalks + curbs**, and each is
  packed with **detailed building boxes** (door, window strips, random roof:
  parapet / pyramid / penthouse) with per-building collision. It also records
  flat footprints that the minimap reads. Approximate, not a GIS trace.
- **`Scripts/CharacterAnimator.gd`** — procedural idle/walk/run for the low-poly
  humanoid. No imported animation assets: limb pivots swing with an amplitude
  and frequency scaled by the player's speed. Driven each frame by the player.
- **`UI/Minimap.*`** — a 2D custom-drawn minimap (bottom-left) that reads the
  world footprints and draws them centered on the player with a heading arrow.
  No second 3D render, so it is cheap on mobile/HTML5.
- **`Scenes/Vehicle.tscn` + `Scripts/Vehicle.gd`** — a drivable low-poly car
  (`CharacterBody3D`, arcade driving) that owns its own collision-avoiding chase
  camera and a `DriverExit` marker. It exposes `start_drive()` / `stop_drive()` /
  `get_exit_transform()` and joins the `"vehicles"` group. Adding more cars is
  just dropping more instances — the interaction code is generic.
- **Vehicle interaction** lives in `Player.gd`: an `Area3D` (on a dedicated
  collision layer) tracks nearby cars, the `HUD` shows the `Press E` prompt, and
  entering/exiting swaps the active `Camera3D` and hides/shows the player model.
- **`UI/HUD.*`** — contextual prompt + mobile interact button, found via the
  `"hud"` group so nothing is hard-wired.
- **`Scripts/TrafficSystem.gd` + `Scenes/TrafficCar.*`** — ambient traffic. The
  system holds waypoint **loops as data arrays**, builds a rounded-corner
  `Curve3D` per loop, and spreads AI cars along it. Each `TrafficCar`
  (`AnimatableBody3D`) follows the curve, eases its heading for smooth corners,
  loops forever, and a forward raycast keeps spacing / stops for the car ahead
  (traffic or the player's vehicle). Add a route by adding one entry to
  `_routes` — no other changes. No pathfinding, lights, or overtaking.

## Exporting to HTML5 / mobile

The renderer is set to **GL Compatibility** (`renderer/rendering_method`), which
is required for the web (WebGL2) and is the most portable option for low-end
mobile hardware. Display stretch is `canvas_items` / `expand` so the UI scales
across aspect ratios, and handheld orientation is set to `landscape`.

To export:

1. Install the matching **export templates** (Editor ▸ Manage Export Templates).
2. **Project ▸ Export…**, add a *Web* and/or *Android* preset.
3. Export. No renderer or code changes are needed.

## Next phases (not done yet)

- Replace the small placeholder grid with a real city map built from
  geographic data (e.g. OpenStreetMap).
- Turn the vehicle into a drivable `VehicleBody3D` and add enter/exit.
- Streaming / chunked world loading for open-world scale.
