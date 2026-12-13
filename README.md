# Grey Zone: Phase 1 prototype

A grey-box prototype of an original tactical FPS set on a fictional,
drone-saturated eastern front. It's built with **Godot 4.8** (MIT licence, free).

Phase 1 asks one question: **is the core loop fun for 10 minutes?** That loop is
moving through a trench, fighting riflemen, switching to an FPV drone to strike,
and surviving enemy drones you hear before you see.

![Soldier view](docs/soldier.jpg)
![FPV drone view](docs/drone.jpg)

## Run it

1. Install Godot 4.8 (standard build, not .NET) from godotengine.org.
2. In the Project Manager, click **Import**, pick this folder's `project.godot`, then press **F5**.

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
| Esc | release the mouse | | |

## What's in it

- **Soldier:** walk, sprint, crouch and jump, plus mouse look and aim-down-sights zoom.
- **Rifle:** hitscan with a 30-round magazine, a 2.2 s reload, spread and climbing recoil.
- **FPV drone:** simplified angle-mode flight, 120 s battery and a 300 m range. The video link degrades with distance and when terrain blocks it. It explodes on impact or on command. Your soldier stays exposed while you fly.
- **Enemy riflemen:** patrol, spot you in a 120° view cone with line of sight, hear you up close and hear drones at 30 m. They shoot with accuracy that drops with distance, crouching and fast drones.
- **Enemy drones:** one arrives every 45 to 75 s from the north. It loiters, then dives at you. Its motor whine is generated in code and plays in 3D audio. One bullet brings it down.
- **Explosions:** damage falls off with distance, and anything behind cover takes only 25%, so the trench matters.
- **Map:** your trench line in the south, then farmland with cover, two tree lines, and a six-house village. All of it is built from boxes in `scripts/level.gd`.

## Project layout

```
scenes/main.tscn        entry scene (just runs main.gd)
scripts/main.gd         spawns everything, switches soldier <-> drone, restart
scripts/player.gd       soldier controller and health
scripts/weapon.gd       rifle
scripts/fpv_drone.gd    player drone
scripts/enemy.gd        rifleman AI
scripts/enemy_drone.gd  hostile drone AI with procedural buzz
scripts/effects.gd      explosions and impact marks
scripts/level.gd        grey-box map
scripts/hud.gd          HUD and FPV video-noise shader
scripts/input_setup.gd  input actions (autoload)
tests/smoke_test.gd     headless test of the core systems
```

Everything is built in code, so there are no hand-made scenes to break yet.
Once the feel is right, turn the player, enemies and drones into `.tscn`
scenes in the editor so you can tune them visually.

## Test

```
godot --headless --path . -s tests/smoke_test.gd
```

The test checks 15 things, including movement, firing, reload, hitscan damage,
drone flight and detonation, enemy drone attacks and rifleman engagement.
It exits with code 0 when all pass.

## Phase 1 to-do before the gate

- [ ] Play it with two friends and write down what's fun and what isn't
- [ ] Tune drone handling (thrust, drag, rates) until it feels good with a mouse
- [ ] Add a NavigationRegion3D and NavigationAgent3D so enemies path around houses
- [ ] Port the ballistics to Rust with godot-rust (gdext) to prove the workflow
- [ ] Add placeholder sounds (CC0 from Freesound) for gunfire and explosions
- [ ] Add cover-seeking to enemy AI

Setting rules: fictional places, units and factions only, and no real people.
See the project plan for the reasons.
