# Grey Zone prototype

A grey-box prototype of an original tactical FPS set on a fictional,
drone-saturated eastern front. It's built with **Godot 4.8** (MIT licence, free).

Phase 1 asks one question: **is the core loop fun for 10 minutes?** That loop is
moving through a trench, fighting riflemen, switching to an FPV drone to strike,
and surviving enemy drones you hear before you see.

![Soldier view](docs/soldier.jpg)
![FPV drone view](docs/drone.jpg)

## Run it

1. Install Godot 4.8 (standard build, not .NET) from godotengine.org.
2. Optional, for the Rust ballistics: install Rust 1.94 or newer (rustup.rs), then run `cargo build` in the `rust` folder.
3. In the Project Manager, click **Import**, pick this folder's `project.godot`, then press **F5**.

If you skip step 2, the game still runs, using the GDScript ballistics. Godot
will print "GDExtension dynamic library not found" in the Output panel; that's
expected until you build the Rust library.

## Controls

| Soldier | | FPV drone | |
| --- | --- | --- | --- |
| WASD | move | Mouse | pitch / yaw (nose down = forward) |
| Shift | sprint | A / D | roll |
| Ctrl or C | crouch (drop below the parapet) | W / S | throttle up / down (about 41% hovers) |
| Space | jump | Left mouse | detonate |
| Left mouse | fire | F | abandon, back to the soldier |
| Right mouse | aim | | |
| R | reload | | |
| F | launch FPV drone (3 per round) | | |
| Esc | pause menu (settings, restart, quit) | | |

## Mission 1: Tree Line

The game opens on a main menu (Start mission, Settings, Quit). The mission has four objectives, shown top right:

1. Move up to the tree line.
2. Destroy the supply truck in the village with an FPV drone. Rifle fire won't do it.
3. Clear the village.
4. Fall back to your trench.

Finishing or dying shows a results screen with your time, kills, accuracy, drones used and objectives completed. Settings (mouse sensitivity, field of view, volume, fullscreen) are saved between sessions.

## What's in it

- **Soldier:** walk, sprint, crouch and jump, plus mouse look and aim-down-sights zoom.
- **Rifle:** 30-round magazine, 2.2 s reload, spread and climbing recoil. Bullets follow a real path with drop and air drag (880 m/s, zeroed at about 100 m) and take time to arrive, so you lead moving targets at range. Every 4th round is a tracer. The path is computed in Rust when the library is built.
- **FPV drone:** simplified angle-mode flight, 120 s battery and a 300 m range. The video link degrades with distance and when terrain blocks it. It explodes on impact or on command. Your soldier stays exposed while you fly.
- **Enemy riflemen:** they patrol and path around houses and trenches on a navigation mesh. They spot you in a 120° view cone with line of sight, hear you up close and hear drones at 30 m. When you hit them, they run to the nearest spot you can't see, crouch for a few seconds, then push toward where they last saw you. When one spots you, it calls out and squad mates within 45 m come looking. In a firefight, one rifleman at a time circles round to your flank while the others keep shooting. Bullets that pass within 1.5 m of them send them to cover too. They shoot with accuracy that drops with distance, crouching and fast drones.
- **Sound:** rifle shots, distant enemy shots, explosions, footsteps and reload, all synthesized by `tools/gen_sounds.py` (original, no licence issues). Rerun it to tweak them.
- **Enemy drones:** one arrives every 45 to 75 s from the north. It loiters, then dives at you. Its motor whine is generated in code and plays in 3D audio. One bullet brings it down.
- **Explosions:** damage falls off with distance, and anything behind cover takes only 25%, so the trench matters.
- **Map:** your trench line in the south, then farmland with cover, two tree lines, and a six-house village. All of it is built from boxes in `scripts/level.gd`.

## Project layout

```
scenes/menu.tscn        main menu (the game starts here)
scenes/main.tscn        the mission (runs main.gd)
scenes/player.tscn      soldier + camera + rifle (edit meshes, camera, muzzle here)
scenes/enemy.tscn       rifleman: collision, model, muzzle flash, NavigationAgent3D
scenes/fpv_drone.tscn   player drone and its 20 degree uptilt camera
scenes/enemy_drone.tscn hostile drone and its 3D buzz player
scripts/main.gd         spawns everything, soldier <-> drone, objectives, pause, results
scripts/mission.gd      the mission's objective list
scripts/supply_truck.gd mission target that only an FPV strike destroys
scripts/menu.gd         main menu
scripts/settings.gd     GameSettings: saved player settings
scripts/settings_panel.gd settings form used by the main and pause menus
scripts/player.gd       soldier controller and health
scripts/weapon.gd       rifle
scripts/fpv_drone.gd    player drone
scripts/enemy.gd        rifleman AI
scripts/enemy_drone.gd  hostile drone AI with procedural buzz
scripts/effects.gd      explosions and impact marks
scripts/sounds.gd       sound effect helpers
scripts/ballistics.gd   bullet paths (calls Rust, GDScript fallback)
rust/                   godot-rust (gdext) extension: Ballistics class
greyzone.gdextension    tells Godot where the Rust library is
assets/audio/           generated placeholder sounds
tools/gen_sounds.py     sound generator (Python + numpy)
scripts/level.gd        grey-box map
scripts/hud.gd          HUD and FPV video-noise shader
scripts/input_setup.gd  input actions (autoload)
tests/smoke_test.gd     headless test of the core systems
```

The soldier, rifle, enemies and drones are scenes: open them in the editor to
swap placeholder meshes for real models, move the camera or muzzle, or tune
the exported numbers (speeds, damage, battery, sight range) in the Inspector.
The map and HUD are still built in code (`level.gd`, `hud.gd`), which is fine
for grey-boxing; the map becomes a hand-built scene in the vertical slice.

## Test

```
godot --headless --path . -s tests/smoke_test.gd     # 26 gameplay checks
godot --headless --path . -s tests/mission_test.gd   # 10 menu, settings and mission checks
```

The test checks 26 things, including movement, firing, reload, bullet damage,
drone flight and detonation, navigation, cover seeking, bullet travel time, suppression, call-outs, flanking, ballistics (and that the
Rust and GDScript versions match), enemy drone attacks and rifleman engagement.
It exits with code 0 when all pass. Rust unit tests: `cargo test` in `rust/`.

## Phase 1 to-do before the gate

- [ ] Play it with two friends and write down what's fun and what isn't
- [ ] Tune drone handling (thrust, drag, rates) until it feels good with a mouse
- [x] Enemies path around houses (navigation mesh)
- [x] Port the ballistics to Rust with godot-rust (gdext)
- [x] Placeholder sounds for gunfire, explosions, footsteps and reload
- [x] Cover-seeking enemy AI
- [x] Bullet travel time, tracers and suppression
- [x] Enemies call out to each other and flank
- [x] Turn player, enemies and drones into editable .tscn scenes
- [x] Phase 1 gate: the core loop is fun

## Phase 2 (vertical slice) to-do

- [x] Main menu, pause menu and saved settings
- [x] One mission with objectives and a results screen
- [ ] Hand-built map scene with real models (Megascans, Kenney, Blender)
- [ ] Recorded sounds and radio chatter for the story
- [ ] Controller support
- [ ] Steam "Coming soon" page and a free itch.io demo

Setting rules: fictional places, units and factions only, and no real people.
See the project plan for the reasons.
