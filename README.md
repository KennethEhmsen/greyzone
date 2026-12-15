# Grey Zone prototype

A grey-box prototype of an original tactical FPS set on a fictional,
drone-saturated eastern front. It's built with **Godot 4.8** (MIT licence, free).

Phase 1 asks one question: **is the core loop fun for 10 minutes?** That loop is
moving through a trench, fighting riflemen, switching to an FPV drone to strike,
and surviving enemy drones you hear before you see.

![Soldier view](docs/soldier.jpg)
![FPV drone view](docs/drone.jpg)
![The village](docs/map_village.jpg)

## Run it

1. Install Godot 4.8 (standard build, not .NET) from godotengine.org.
2. Optional, for the Rust ballistics: install Rust 1.94 or newer (rustup.rs), then run `cargo build` in the `rust` folder.
3. In the Project Manager, click **Import**, pick this folder's `project.godot`, then press **F5**.

If you skip step 2, the game still runs, using the GDScript ballistics. Godot
will print "GDExtension dynamic library not found" in the Output panel; that's
expected until you build the Rust library.

## Training

**Training** in the main menu (marked "new? start here" on a fresh profile)
is a quiet run through the controls on its own training ground, 16 steps,
with your own key names in every prompt: walk, sprint, vault the low wall,
crouch, go prone, three steel plates at 25 m, an aimed hit at 100 m, reload,
the sniper rifle at 250 m, binoculars (find the red flag), a grenade over the
sandbags, the launcher on a car hulk, a bandage, an FPV drone into the far
car, a roofless shoot house, then the map and back to the start. Solo, no
enemies or civilians, and nothing is scored or saved. Map
`scripts/maps/specs/m00_training_ground.gd`, course
`scripts/missions/m00_training.gd`, targets `scripts/props/practice_target.gd`
(plates fall and stand up again; car hulks burn), entry `Campaign.TRAINING`.

## Accessibility

**Settings > Accessibility:**
- **Colour-blind filter:** Protanopia, Deuteranopia or Tritanopia, with a
  strength slider. It "daltonizes" the whole screen, menus included (moves
  the colours you can't tell apart into ones you can): `scripts/color_filter.gd`,
  `assets/shaders/color_filter.gdshader`.
- **Subtitle size:** Small, Normal, Large or Extra large for the radio text.
- **Menu and HUD size:** 0.8 to 1.5 (applies when you let go of the slider).
- **Toggle aim / sprint / crouch:** press once instead of holding. Toggle sprint
  stops when you stop running forward; jumping or going prone ends a crouch.
- **Controller aim assist** (on by default): the right-stick look slows down
  while your sights are over an enemy, and while aiming it eases the view a
  little towards him. Mouse aim is never touched.

**Settings > Reset progress...** (main menu only) asks first, then wipes your
scores, the scoreboard, unlocked missions and the story cards you've seen.
Settings, controls, kit and your soldier stay.

## Controls

These are the defaults. **Settings > Controls** lets you rebind every action
for keyboard/mouse and for controller: click a binding (or press A on it), then
press the new key, mouse button, controller button, stick or trigger. Esc
cancels. If the input already belongs to another action, the two swap. Each
row has a Default button, and Reset all puts everything back. Rebound slots
are shown in yellow, the HUD hints follow your keys, and your bindings are
saved to `user://controls.cfg` (on Windows in
`%APPDATA%\Godot\app_userdata\Grey Zone Prototype\`). Pause stays on Esc /
Start so you can always get out. Lean and the weapon number keys have no
controller button by default; you can give them one there.

| Soldier | | FPV drone | |
| --- | --- | --- | --- |
| WASD | move | Mouse | pitch / yaw (nose down = forward) |
| Shift | sprint | A / D | roll |
| Ctrl or C | crouch (drop below the parapet) | W / S | throttle up / down (about 41% hovers) |
| Z | go prone / get up (stays down) | Right mouse | thermal camera on / off |
| H | bandage (+40 health, 4 s), or patch up a downed squad mate | Left mouse (bomber) | drop a bomb (3) |
| T | melee (rifle butt) | F (bomber) | land it when within 15 m of you |
| M | full map | | |
| Space | jump (vaults low walls) | Left mouse | detonate |
| Left mouse | fire | F | abandon, back to the soldier |
| Right mouse | scope (rifle 4x, sniper 8x) | | |
| B (hold) | binoculars (8x, can't fire) | | |
| N | night vision goggles on/off (scopes and the drone camera go green too) | | |
| Tab | squad orders menu (1 to 7 or D-pad + A) | | |
| F5 | third-person view (aiming goes back to your own eyes) | | |
| V or mouse wheel | sniper scope 8x / 12x / 18x | | |
| R | reload | | |
| 1 / 2 / 3 | rifle / launcher / sniper rifle | | |
| X | next weapon | | |
| Q / E | lean left / right | | |
| G | throw grenade (4) | | |
| F | launch FPV drone (3 per round) | | |
| J | launch bomber drone (1, reusable) | | |
| Esc | pause menu (settings, restart, quit) | | |

### Controller

Any XInput, PlayStation or Switch Pro controller works (Godot maps them all to the same layout). Names below are Xbox, with PlayStation in brackets.

| Soldier | | FPV drone | |
| --- | --- | --- | --- |
| Left stick | move | Right stick | pitch / yaw |
| Right stick | look | Left stick left/right | roll |
| L3 | sprint | Left stick up/down | throttle |
| RT [R2] | fire | RT [R2] | detonate |
| LT [L2] | aim | Y [Triangle] | abandon (bomber: land it near you) |
| | | LT [L2] | thermal camera |
| A [Cross] | jump | | |
| B [Circle] | crouch | | |
| R3 | melee | | |
| X [Square] | reload | | |
| Y [Triangle] | launch FPV drone | | |
| Share / Capture | launch bomber drone (Xbox Series pads) | | |
| RB [R1] | throw grenade | | |
| LB [L1] | next weapon (X on keyboard) | | |
| Start | pause menu | | |

Menus work with the D-pad or left stick and A. Settings has a controller look speed and an invert option.

## Lobby and scoring

**Play** on the main menu opens the mission lobby:

- **Missions:** the campaign list, in order. The first is open; finishing a
  mission opens the next. Each shows its best rank and score. Tick *Unlock all
  missions* to skip ahead. Missions listed in the campaign but not built yet
  show as *coming soon*. The list comes from `MissionCatalog`, which reads
  `scripts/campaign.gd` when it exists, so new missions appear without lobby changes.
- **Briefing:** act, time of day, par time, your best score and top three runs for the mission.
- **Kit:** 25 kit points to spend: sniper rifle 3, grenade 1, rocket 2, FPV
  drone 2, bomb-drop drone 3, bandage 1. The standard kit uses all 25; take
  fewer drones to carry more grenades, or leave the sniper rifle behind.
- **Squad:** solo, or a squad of 2 to 8 AI soldiers. A medic always comes along, and a second one from six up. **Difficulty** also sets the score multiplier.

**Scoring** (the running total is in the top right during the mission; the
results screen shows the breakdown and rank):

| What | Points |
|---|---|
| Kill / headshot / machine gunner or sniper | 100 / +50 / +50 |
| Squad mate's kill | 25 |
| Armour destroyed | 500 |
| Objective | 250 each |
| Mission complete | 1000 |
| Accuracy (5+ shots) | up to 500 at 100% |
| Each civilian unharmed | 50 |
| Each squad mate alive | 200 |
| Under par time | 2 per second, up to 600 |
| Checkpoint used | -300 each |
| Difficulty | Recruit x0.75, Regular x1, Veteran x1.5 |

Headshots also do double damage. Rank is S, A, B, C or D, from how much of a
very good run's points you earned beyond finishing; a failed mission ranks D
and isn't saved (it only counts as an attempt). Best scores are in `user://scores.cfg`, the kit in `user://loadout.cfg`.

**Scoreboard:** every mission keeps its top 10 completed runs (score, rank,
time, kills, accuracy, difficulty, date and call sign), with campaign totals
on top. Open it from **Scoreboard** in the main menu, in the lobby (before a
mission, on the selected one) and on the results screen (after a mission,
with the run you just played marked; the results also say where it placed).

## Online co-op

**Co-op** on the main menu: up to four players over the internet or a LAN,
using Godot's built-in multiplayer (ENet; free, no accounts).

- **Host:** enter your name, press *Host game*, and tell friends your IP
  address. For players outside your home network, forward **UDP port 24565**
  on your router to your PC (or change the port in the lobby; everyone must use the same one).
- **Join:** enter your name and the host's address, press *Join game*, then *Ready*.
- The host picks the mission (missions marked for co-op that the host has
  unlocked) and difficulty, and starts when everyone is ready.

In the mission the host's game runs the enemies, vehicles, objectives and
waves; the others see them moved by the host and their hits are sent to the
host. Team mates show as soldiers with green armbands and name tags. There's no
AI squad in co-op. If you go down you're back at the checkpoint after 8
seconds (it costs the checkpoint penalty). Each player keeps their own score
and best scores; the results screen also lists the team total and everyone's
score and rank. Esc shows the pause menu without pausing the game.

Enemy drones, mortar barrages and enemy armour go after whichever soldier is
nearest (or a random one, for mortars), and everyone sees and hears them: the
host deals the damage and sends the blasts and sounds to the others. Civilians
are run by the host and shared, and so are radio lines, mission messages and
objective counters. Objectives check every player: one of you reaching a
place is enough, but "fall back" and "cross the river" need everybody. A Steam
lobby (GodotSteam) can replace the IP address later.

## Mission 1: Tree Line

The game opens on a main menu (Mission 1, Mission 2, Mission 3, Settings, Quit). Mission 1 has four objectives, shown top right:

1. Move up to the tree line.
2. Destroy the supply truck in the village with an FPV drone. Rifle fire won't do it.
3. Clear the village.
4. Fall back to your trench.

Finishing or dying shows a results screen with your time, kills, accuracy, drones used and objectives completed. Settings (mouse sensitivity, field of view, volume, fullscreen) are saved between sessions.

## Campaign

Twenty missions in four acts on four maps; the full plan is in [docs/campaign.md](docs/campaign.md). All twenty are built:

| # | Mission | Map, time | What you do | New |
| --- | --- | --- | --- | --- |
| 1 | Tree Line | farmland, day | push up, destroy the truck, clear the village, fall back | |
| 2 | Hold the Line | farmland, dusk | hold the trench against three waves and an IFV | |
| 3 | Night Eyes | farmland, night | mark four enemy positions (MG nest, dug-in tank, mortar team, observation post) by holding binoculars, a scope or a drone camera on each for 2 s, then get home before the artillery lands on them. Being seen sends a patrol after you | spotting, night |
| 4 | Casevac | farmland, overcast | take the two aid-post medics to two wounded soldiers in the west houses (they follow you and don't hide), hold for 60 s while they work against a counter-attack, then bring everyone home. Your bandages can't help these two. Both medics dead fails it | escort |
| 5 | Counterbattery | farmland, dawn | three mortar teams on the rise shell the line; wreck each pit (grenade, rocket, drone, bomb) or kill its crew. Each barrage wears the line down, more with more teams firing; at 0% it fails | timed threat |
| 6 | Breakout | farmland, day | our IFV ("Iron Six") drives to the tree line, through the village and up the rise, shooting enemies with its MG and waiting if you fall 45 m behind. Anti-tank teams fire rockets at it; three hits and it's lost | friendly armour |
| 7 | Outskirts | city, day | three apartment blocks on the south edge of Ironbridge are held, a few men on each floor and a machine gunner at a window. Clear them (civilians in the yards), then hold the first crossroads against a counter-attack | room clearing |
| 8 | Rooftops | city, day | climb Block 14 to its roof and cover Wolf One up the boulevard. They stop while shooters within 45 m are alive (windows either side, a sniper in the tower). Lose both and it fails | overwatch |
| 9 | Tower Block | city, dusk | the city mission described below (hand-coded in `main.gd`) | climbing, house-to-house |
| 10 | Supply Run | city, night | escort a supply truck through the streets to Wolf Three. It waits if you fall 35 m behind or an enemy is near; anti-tank teams in the side streets fire rockets at it, two hits and it burns. Drones come early | vehicle escort |
| 11 | Hospital | city, rain | retake the clinic yard west of the square without hitting the six patients, hold it for 90 s against waves from the north, then cover the patients as they walk out to the ambulance. Three patients killed fails it | protect civilians |
| 12 | The Square | city, dusk | take the town square, then hold it with Wolf Three against three waves: infantry, then an IFV, then a tank behind mortar fire. Four of them by the monument for 20 s and it's lost | hold with armour |


| 13 | Silent Crossing | forest and river, night | cross the river (knee deep at the ford in the west), silence the radio operator in the forester's camp, hold the camp for 75 s. An alert meter fills while they're fighting or searching for you; at 100% the alarm brings their reserve and drones | stealth |
| 14 | The Bridge | forest and river, day | clear the bridge guard, plant charges on both piers (stand on each spot for 4 s), then get back to the south bank as their tank and IFV come down the forest road: the bridge blows. A tank across the river fails it | demolition |
| 15 | Drone Hunters | forest and river, overcast | three drone teams (mast, operator, guards) in the woods keep launching drones at you. The compass follows their signal: vague far off, exact within 25 m. Wreck the mast or kill the operator | direction finder |
| 16 | Forest Road | forest and river, dawn | get to the road bend before the column (IFV, two trucks, IFV) rolls; the first shot or hit halts it and its infantry dismounts. Destroy all four vehicles before one reaches the bridge | ambush |

| 17 | Lost Patrol | rail junction, fog | Wolf Four is down somewhere in the yard. Find all three in thick fog (stand beside each for 3 s to patch him up; he then follows you), then bring them back to our line. Patrols walk the yard. Lose all three and it fails | search in fog |
| 18 | Signal Box | rail junction, night | a jammer on the signal box roof grounds your drones (the drone keys only say "link jammed"). Climb up and wreck it, knock out the IFV dug in by the depot (now a drone can), then hold the box for 75 s against a counter-attack | electronic warfare |
| 19 | Grain Elevator | rail junction, day | clear the ten-storey grain elevator and its shed, climb to the roof, then hold binoculars (or a scope, or a drone camera) on each of three targets north of the junction for 2 s: tanks, a mortar line, a truck park. Our artillery lands 8 s later. Then hold the roof for 60 s | artillery spotting |
| 20 | Grey Zone | rail junction, dusk | the finale, with four more of Wolf company: take the station, knock out the tank and IFV in the yard, take the depot, then hold it against two waves with armour, mortars and drones. Five of them in the depot yard for 20 s and it's lost | everything at once |

**Forest and river map** (`scenes/maps/forest_river.tscn`): 320 x 340 m of hilly woods (about 5,400 trees and 15,000 bushes, `scripts/maps/river_woods.gd`) cut by a winding river (`river_water.gd`, wade across it, knee deep at the ford), with a concrete road bridge (`river_bridge.gd`, can be blown), the forest road, a dug-in start line on our bank, and on theirs a forester's camp, a sawmill and two hides in the woods. Everything's laid out in `scripts/maps/river_layout.gd`; `tools/build_river_terrain.gd` makes its Terrain3D ground (`terrain/river_data`) and `tools/build_river_map.gd` the scene. The navigation mesh follows the hills (`river_level.gd`).

**Rail junction map** (`scenes/maps/rail_junction.tscn`): six tracks across a flat gravel yard with 18 goods wagons for cover (`scripts/maps/rail_yard.gd`), a station and platform, a signal box, a ten-storey grain elevator with its shed, an engine depot and offices, all climbable CityBuildings with stairs, and woods and fields round it (`rail_woods.gd`, about 2,700 trees). Everything's laid out in `scripts/maps/rail_layout.gd`; `tools/build_rail_terrain.gd` makes the ground (`terrain/rail_data`) and `tools/build_rail_map.gd` the scene.

Missions live in `scripts/campaign.gd` (the list: id, name, map, time, weather, briefing, par time) and `scripts/missions/` (one script per mission, extending `MissionScript`: it spawns the enemies and props and says when each objective is done). Missions 1, 2 and the city's Tower Block are hand-coded in `main.gd` and `mission.gd`. Time of day (night, dawn) and fog come from `Weather.setup_for_mission`. New radio lines can be added as text in a mission script; they play as subtitles with squelches until a voice file `assets/audio/radio/<id>.wav` exists.

## Mission 9: Tower Block (the city)

A big city map, about 360 x 400 m: a grid of 6 x 6 blocks with 12 m streets,
73 apartment buildings you can go into, from two-storey houses to ten-storey
towers. You come in from the south through the private houses, with your
squad and an aid post behind you. Five objectives:

1. Push through the private houses to the first crossroads.
2. Clear Block 14, a long five-storey panel block, floor by floor and its roof
   (7 enemies, a machine gunner at a third-floor window).
3. Take the tower: fight up the stairs of the ten-storey tower to the roof (a
   machine gunner on the eighth floor, a sniper on the roof).
4. Knock out the IFV on the square: launcher or FPV drone. The tower roof
   looks right down on it.
5. Clear the square and the town hall (riflemen behind sandbags, more at the
   town hall windows, a machine gunner on its roof, a sniper across the square).

Patrols walk the other streets, and civilians are still sheltering in the
yards: hitting one fails the mission. Mortars start after first contact,
enemy drones come over the rooftops.

**The buildings.** Every one has a stairwell (two flights per storey with a
landing half way) from the street door up to a stair hut on the roof, a hall
on each floor, rooms with doorways between them, furniture to hide behind,
windows with sills at 0.9 m (crouch behind them, or vault out onto a
balcony), and a flat roof with a parapet. One inside wall per room is
breakable: a grenade or rocket makes a new way through. Some blocks are
ruined, with blown-out walls and a caved-in roof. Enemies and squad mates
use the stairs: they follow the navigation mesh up and down every floor.

**Performance.** Each building is one physics body and two merged meshes (an
outside and an inside, and the inside is hidden beyond 90 m), so the whole
city is a few hundred draw calls. The navigation mesh is baked in 64 m tiles
when the map loads (about 2 s here) and after a blast only the tile around it
is rebaked. Loading the city takes a few seconds.

## What's in it

- **Soldier:** walk, sprint, crouch and jump, plus mouse look and aim-down-sights zoom.
- **Rifle:** 30-round magazine, 2.2 s reload, spread and climbing recoil. Bullets follow a real path with drop and air drag (880 m/s, zeroed at about 100 m) and take time to arrive, so you lead moving targets at range. Every 4th round is a tracer. The path is computed in Rust when the library is built.
- **FPV drone:** simplified angle-mode flight, 120 s battery and a 300 m range. The video link degrades with distance and when terrain blocks it. It explodes on impact or on command. Your soldier stays exposed while you fly.
- **Enemy riflemen:** animated soldiers ("Blake" by Manneko) that walk, run, aim, fire and fall when killed, with the shirt dyed olive by `assets/shaders/soldier_uniform.gdshader` and a rifle in the hand (`scripts/soldier_model.gd`). They patrol and path around houses and trenches on a navigation mesh. They spot you in a 120° view cone with line of sight, hear you up close and hear drones at 30 m. When you hit them, they run to the nearest spot you can't see, crouch for a few seconds, then push toward where they last saw you. When one spots you, it calls out and squad mates within 45 m come looking. In a firefight, one rifleman at a time circles round to your flank while the others keep shooting. Bullets that pass within 1.5 m of them send them to cover too. They shoot with accuracy that drops with distance, crouching and fast drones.
- **Sound:** rifle and enemy shots (three variants each, with echoes off the tree lines), the crack of near misses snapping past you, bullet impacts that sound different on dirt, walls and metal, reload, wind and a distant artillery barrage are synthesized by `tools/gen_sounds.py` (original, no licence issues). Explosions (small for grenades, big for rockets and drones), footsteps that change with the ground (grass, mud and trenches, wooden house floors), landing thuds, enemies falling, the grenade throw, scenery breaking (wood cracks, walls thump, metal clatters, hay and sandbags thud), extra distant shelling and menu clicks come from the [Soundza](https://soundza.com) Game Sound Pack in `addons/soundza_game_sfx_starter` (free for commercial use, no attribution needed; don't redistribute the files on their own, so keep this repo private or ship them only inside the game). Single footsteps are cut from its walking clips by `tools/cut_steps.py` into `assets/audio/steps/`. Pick other sounds from the pack in `scripts/sounds.gd`.
- **Radio chatter:** command ("Anvil") talks to you ("Wolf Two") at the start, at each objective, on first contact, when an enemy drone launches, when you're badly hit and at the end. Each message has a squelch, static and a subtitle, and the voice runs through a radio filter bus. The voice lines in `assets/audio/radio/` (all 91 campaign lines too) were generated with Suno speech on Kenneth's Premier plan; replace any of them with your own recording under the same name. Add new lines to `LINES` in `scripts/radio.gd`.
- **Enemy drones:** one arrives every 45 to 75 s from the north. It loiters, then dives at you. Its motor whine is generated in code and plays in 3D audio. One bullet brings it down.
- **Hand grenades (G):** four per round, a 3.2 s fuse, they bounce, and riflemen who see one land nearby dive for cover. They break fences and hay bales and hurt everything within 9 m.
- **Shoulder-fired launcher (2):** three rockets that fly fast and nearly flat with a smoke trail, 3.5 s to reload, and a backblast that hurts you if a wall is right behind you. A rocket goes through any wall it hits and also destroys the supply truck.
- **Destruction:** house walls, roofs, chimneys, trees, fences, hay bales and sandbags break into chunks that tumble away and settle as rubble. Knock out two wall sections and the roof caves in. FPV drone hits break walls too. The navigation mesh rebakes in the background, so enemies use the new holes. Make any `StaticBody3D` breakable with `Destruction.make_breakable(body, hp)`.
- **Explosion effects:** blasts use PYROLUX Lite (`addons/pyrolux_fx`): a fireball that cools into smoke, dust, a shock ring, sparks, debris, a light flash and a scorch mark, sized to the weapon (rockets and drones are bigger than grenades). A drone shot down in mid-air makes an air burst. A knocked-out tank, IFV or supply truck burns with flames and a column of black smoke for a minute or two. All of it is in `scripts/effects.gd`; without the addon, a simple fireball stands in.
- **Explosions:** damage falls off with distance, and anything behind cover takes only 25%, so the trench matters.
- **Vegetation:** junipers from the forest pack stand in the tree lines (a blast that snaps the trunk topples the whole tree), and about 71,000 grass clumps, clovers and 4,000 bushes cover the fields and hills, but not the mud of the trenches, village and road. They're drawn as MultiMesh tiles that fade out with distance (`scripts/props/vegetation.gd`; change density or seed on the map's `Vegetation` node).
- **Woods:** `scripts/props/woodland.gd` (the map's `Woodland` node) adds about 170 junipers in copses across the battlefield, each one solid cover that a blast can topple, and a forest of 2,600 trees with undergrowth on the hills around it, about 7,000 more bushes in all. Nothing grows on the mud, at the player's start or at the enemy position in front of the village. The forest is drawn as MultiMesh tiles with solid trunks, and the trees and bushes switch to simpler meshes (LODs, made by `tools/import_assets.gd`) with distance. Change the counts, depth or seed in the Inspector; if the game runs slowly, lower `forest_trees` or `forest_range` first.
- **Civilians:** six villagers live in the village the enemy holds, and two medics and two firefighters man an aid post behind our trench (`scripts/civilian.gd`, spawned from `CIVILIAN_SPAWNS` in `main.gd`). They never fight and the enemy never targets them. Gunfire or a blast within about 70 to 90 m sends them running for a spot the shooting can't see, where they crouch until it has been quiet for 25 s. If the player's bullets, grenades, rockets or drone hurt one, the mission fails. Their bodies are PSX characters animated with Blake's animations through Godot's humanoid bone map (`assets/psx_characters/mixamo_bone_map.tres`).
- **Ammo crates:** walk up to one and you're restocked to what you started with: rifle reserve, grenades and rockets (`scripts/props/ammo_crate.gd`, `scenes/props/ammo_crate.tscn`). No button needed. Each crate can restock you again after 10 s. There's one in the trench by the start, one at the tree line and one in the village; drop more into the map from the scene.
- **Enemy armour:** a heavy tank and an IFV sit dug in north of the village (`scripts/armoured_vehicle.gd`, spawned from `ARMOUR_SPAWNS` in `main.gd`). Their turrets track you when they can see you within 150 m, fire machine-gun bursts and, every 11 s or so, the main gun. Bullets and grenades can't hurt them; two rockets or a drone hit knock one out, and it turns into the burnt-out model. Burnt-out wrecks from the same pack stand in the field as cover (`scripts/props/steelfront_wreck.gd`; pick the model in the Inspector).
- **Sniper rifle (3):** a bolt-action rifle with an 8x scope and a mil-dot reticle. Five rounds, 3.2 s reload, one hit kills a rifleman, and it's zeroed at about 300 m with a flatter, faster bullet than the AK. One shot per trigger pull, no tracers, and it's wild from the hip, so scope in. Ammo crates refill it too. Model: Quaternius `SniperRifle_1`, made by `tools/import_assets.gd -- guns`. X or LB cycles rifle, sniper, launcher. V, the mouse wheel or D-pad right steps the scope through 8x, 12x and 18x (shown in the scope).
- **Compass and hit feedback:** a compass strip at the top shows your heading and a gold marker with the distance to the current objective (the nearest rifleman left while clearing the village). Hitting an enemy flashes a white X at the crosshair, red when it's a kill, and red arcs round the crosshair point at whoever just hurt you (`scripts/combat_hud.gd`).
- **Map:** an aerial photo of the battlefield, taken once at the start of each round by an overhead camera, so it always matches the map scene. A minimap in the bottom-right corner turns with you; M (Back on a controller) opens the full map with north up, a 50 m grid, the objective, ammo crates and the aid post (`scripts/tactical_map.gd`).
- **Bandages (H / D-pad left):** three per round. Putting one on takes 4 s with your hands busy (no shooting), then gives back 40 health. Ammo crates refill them.
- **Sniper sway and breath:** the sniper scope drifts slowly, more at higher zoom, much less lying down. Hold Shift while scoped to hold your breath and steady it for up to 5 s (the bar under the scope); run out and you shake for 3 s.
- **Enemy grenades:** when you duck out of sight, a rifleman 9 to 32 m away may lob a grenade at where he last saw you (one every 16 to 28 s each, never two at once across the squad, none on Easy). A pulsing grenade icon round the crosshair shows where a live one is and how far, so move.
- **Craters:** grenades, rockets, drones and tank shells that go off on open ground dig a crater into the terrain (about 3 m across for a grenade, 5 m for the big ones) with a low rim and scorched soil. Air bursts, floors and roofs leave none. Mortar rounds dig the big ones too. You can get down into a crater: see "Crater cover".
- **Leaning (Q / E):** your head slides 40 cm out to the side and tilts, to look and shoot round corners and over the trench without stepping out. A wall right beside you stops the lean short. Weapon cycling moved from Q to X.
- **Landscape:** photo-scanned ground (ambientCG Ground037, graded into grass, wet mud and dry straw by `tools/make_terrain_textures.py`) with dry patches and colour shifts across the fields; a sky shader with drifting clouds and a sun glow (`assets/shaders/sky.gdshader`); AgX tone mapping, haze that blues the distance, soft shadows and a little bloom.
- **Wind-blown grass:** a carpet of thin grass blades round you, out to about 38 m, planted in 10 m chunks that follow you as you move (`scripts/props/grass_field.gd`, `assets/shaders/grass.gdshader`). Gusts roll across the field, the blades turn straw-coloured on dry patches, there is none on the mud or in houses, and a blast clears it from its crater. Lower `density` or `radius` on the map's Grass node if your GPU struggles.
- **Broadleaf trees:** the field and village trees are grown in code (`scripts/props/tree_builder.gd`): a crooked trunk forking into limbs and twigs, clumps of leaf cards (`tools/gen_leaves.py`) that shade like one round crown and sway in the wind. Six shapes, shared by every tree, under 900 triangles each.
- **Mission 2: Hold the Line:** pick it on the main menu. It's dusk (a low orange sun, a darker sky, thicker haze) and you hold the trench against three waves of riflemen who come out of the village and push for the line (4, 6 and 7 of them, 15 s apart). The third wave brings an IFV down the track: knock it out with the launcher or a drone before it reaches the trench, or the line is broken and the mission fails.
- **Checkpoints:** the start of the mission and every objective you reach are checkpoints. Killed, you can continue from the last one (three times per mission) with the kit you had there; the battle carries on where it was. The results screen names the mission and counts the checkpoints used.
- **Squad mates:** 2 to 8 soldiers picked in the lobby (`Main.SQUAD`: Wolf Three to Wolf Eight, medics Doc and Patch; `scripts/friendly.gd`, `scenes/friendly.tscn`). They hold the rifle in both hands (a separate AK on a TwoBoneIK3D arm rig in `soldier_model.gd`, kneeling through `kneel_modifier.gd`) and keep it up while there's fighting. They move in a wedge that follows where you go, not where you look, so turning on the spot doesn't send them running round you, and they step out of your line of fire. In a fight each finds cover near his place, peeks out for 3 to 5 round bursts, reloads after 30 and calls contacts by clock direction. They climb in and out of trenches, hop low rims and get low when you do. Medics (white armbands) run to a downed mate and get him up in 5 s, and patch you up (+60) when you're under 60 % within 25 m. You can still patch a mate yourself with H. Left 90 s, a downed mate is lost.
- **Squad orders (Tab):** opens an orders menu (`scripts/squad_orders.gd`): 1 Follow, 2 Hold, 3 Move there (where you look), 4 Flank left, 5 Flank right (the riflemen swing out about 28 m to the side of the enemy you look at), 6 Suppress (8 s of fire that pins the enemy there), 7 Regroup. Number keys or D-pad + A pick; the medics don't flank or suppress.
- **Your soldier (avatar):** pick a body (assault kit with helmet, or field shirt), a uniform colour (standard, olive, desert, urban grey, winter, night black), an armband colour and a call sign on the Soldier page (lobby "Your soldier...", Settings, or the pause menu's Settings). It is saved in `user://avatar.cfg` (`scripts/avatar.gd`, page `scripts/avatar_panel.gd`). In a mission you have that body: the first-person camera skips it (layer 11), but it casts a shadow, drones see it and F5 shows it in third person. In co-op every player sends their look when they join, so team mates see each other as they dressed (`RemoteSoldier.look`).
- **Stamina:** sprinting and jumping tire you (8 s of sprint). Winded, you can't sprint until you've got a third of it back; a bar under the crosshair shows it.
- **Vaulting:** jump at a waist-high wall, sandbags, a fence or a hay bale and you climb over it.
- **Melee (T / right stick click):** a rifle-butt strike that drops a rifleman right in front of you.
- **Graphics settings:** quality Low / Medium / High / Ultra (how far and how thick the grass grows, shadow distance and resolution, ambient occlusion, anti-aliasing), render scale 50 to 100% with AMD FSR upscaling, frame rate limit, V-sync and an FPS counter. Settings has two columns now: game and controls on the left, video on the right.
- **Difficulty:** Easy, Normal or Hard in Settings. It scales enemy bullet damage (x0.55 / x1 / x1.5) and accuracy (x0.7 / x1 / x1.25), and how often they throw grenades. Saved with the other settings.
- **Hands:** gloved hands and olive sleeves hold the rifle, the sniper rifle and the launcher, and your arm swings up and throws when you throw a grenade (the gun drops out of view for half a second). They're built from simple shapes in `scripts/fp_hands.gd`, so change colours or sizes there.
- **Prone (Z / D-pad down):** lie down and stay down until you press Z, jump or crouch. You crawl slowly, can't sprint or jump, enemies aim at a much smaller target, and your shots are steadier (less spread and recoil; crouching helps a little too).
- **Optics:** right mouse brings up the rifle scope (4x, mil-dot style holdover marks for bullet drop), and holding B (D-pad up on a controller) raises binoculars (8x, with a ranging scale). Mouse look slows down to match the zoom. You can't fire through the binoculars.
- **Weather:** Settings > "Weather (next mission)" picks Clear, Overcast, Rain or Random. Overcast greys the sky and thickens the haze; rain adds falling streaks round you, its own sound, windier grass, and enemies see only 75% as far (`scripts/weather.gd`). Mission 2 is always at dusk, whatever the weather.
- **Enemy machine gunner:** a tougher soldier (140 health) who fires long bursts of 6 to 10 rounds with less accuracy, out to 75 m. He doesn't flank or throw grenades: he pins you down. One covers the village edge in Mission 1; Mission 2's second wave brings one.
- **Enemy sniper:** sees out to 150 m and hits for 55, but has to line up for 2.5 s before each shot, and while he does his scope glints (a flashing white spot). Lie down or get behind something when you see it. One sits on the rise north of the village in Mission 1, out of sight of the start trench; Mission 2's third wave brings one.
- **Suppression:** every enemy bullet that cracks past you shakes your aim (more spread, more scope sway) and darkens the screen edges; sniper rounds most, MG bursts build it up. It wears off about a second after the fire stops, and lying down or crouching halves it.
- **Mortar barrages:** some 75 s after first contact in Mission 1, and again every 70 to 100 s, six mortar rounds walk in around you, each with a whistle 1.6 s before it lands (an "INCOMING!" warning comes first). Each hits like a big grenade (7 m, breaks walls) and leaves a crater. In Mission 2 they start with the second wave. `scripts/mortar_barrage.gd`; fire one from code with `MortarBarrage.fire_on(level, pos)`.
- **Crater cover:** a big crater is about 0.65 m deep and you can climb down into one. Lie down in it and riflemen on the field can't see you, and a blast outside takes a quarter of the damage. Terrain3D's collision stays flat (rebuilding it takes most of a second), so each crater gets its own small height-field floor, and anyone standing in a crater stands on that instead (`scripts/crater_ground.gd`). Blasts now aim at the middle of a crouched or prone body, so trenches shield you better too.
- **Bomber drone (J; Share/Capture on an Xbox Series pad):** a heavier drone with a camera looking down and three small bombs. LMB drops one, which falls with the drone's drift and goes off on whatever it hits (5 m, 120 damage, breaks fences). It doesn't explode when it crashes. Fly it back within 15 m of yourself and press F (or J) to land it and use it again; leave it anywhere else and it's lost. You have one per mission (`fpv_drone.gd` with `bomber` set, `scripts/drone_bomb.gd`).
- **Thermal camera:** RMB (LT) on either drone switches the feed to white-hot thermal. The cold world goes grey with a dark sky, while people (enemies, squad mates, civilians), vehicles and enemy drones glow white, even in the woods or at dusk (`scripts/thermal_view.gd`; the filter is in `hud.gd`).
- **Map:** your sandbagged trench line in the south, then farmland with shell craters, hay bales and a burned-out wreck, two tree lines, and a six-house village (three of them shelled). It's a hand-built scene, `scenes/maps/farmland_village.tscn`, assembled from the prop scenes in `scenes/props/`. See "Editing the map" below.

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
scripts/radio.gd        radio messages: squelch, static, voice, subtitles
scripts/grenade.gd      hand grenade
scripts/launcher.gd     shoulder-fired launcher (rocket.gd is its projectile)
scripts/destruction.gd  breakable scenery and debris
assets/audio/radio/     radio voice lines, one file per message id
scripts/ballistics.gd   bullet paths (calls Rust, GDScript fallback)
rust/                   godot-rust (gdext) extension: Ballistics class
greyzone.gdextension    tells Godot where the Rust library is
assets/audio/           generated placeholder sounds
tools/gen_sounds.py     sound generator (Python + numpy)
tools/cut_steps.py      cuts single footsteps out of the Soundza walking clips
addons/soundza_game_sfx_starter/  Soundza sound pack (only the sounds in use are in git)
scenes/maps/            map scenes (farmland_village.tscn is Mission 1)
scenes/props/           house, tree, trench, sandbag wall, fence, crater, hay bale, wreck, truck
scripts/props/          @tool scripts that build the house, tree and trench models
scripts/level.gd        map root: bakes the navigation mesh from whatever is placed
scenes/maps/city.tscn   Mission 3's city (generated by tools/build_city.gd, then editable)
scripts/city/city_level.gd     city map root: block grid, tiled navigation bake, spawn markers
scripts/city/city_building.gd  @tool apartment block: storeys, stairs, rooms, windows, roof
scripts/city/city_streets.gd   @tool streets, pavements, lamps, wrecks, skyline, edge walls
scripts/city/box_batch.gd      merges thousands of boxes into one mesh per material
tools/build_city.gd     generates scenes/maps/city.tscn (overwrites it)
tools/gen_city_textures.py concrete panel, asphalt, paving, wallpaper, linoleum, roof textures
assets/textures/        tiling textures, made by tools/gen_textures.py
assets/materials/       materials using those textures (world-space triplanar)
scripts/hud.gd          HUD and FPV video-noise shader
scripts/input_setup.gd  default input actions (autoload)
scripts/key_bindings.gd player rebinding, saved to user://controls.cfg
scripts/controls_panel.gd Settings > Controls page
tests/smoke_test.gd     headless test of the core systems
tests/mission_test.gd   menus, settings and the mission flow
tests/map_test.gd       map, props and navigation
tests/audio_test.gd     sounds and radio
tests/weapons_test.gd   grenades, launcher and destruction
tests/controller_test.gd gamepad controls
tests/controls_test.gd  key rebinding
tests/armour_test.gd    tanks, wrecks, scope and binoculars
tests/fx_test.gd        explosion and fire effects
tests/sniper_test.gd    sniper rifle and its scope
tests/hud_test.gd       compass, hit markers, map, bandages, scope sway
scripts/lobby.gd        mission lobby: mission list, briefing, kit, squad, difficulty
scripts/mission_catalog.gd  the mission list (reads scripts/campaign.gd if present)
scripts/score.gd        points, breakdown and rank for one mission
scripts/score_board.gd  best scores, top-10 runs per mission and unlocks (user://scores.cfg)
scripts/score_board_panel.gd  the Scoreboard screen (menu, lobby, results)
scripts/loadout.gd      the kit and its point budget (user://loadout.cfg)
tests/score_test.gd     scoring, unlocks, kit and lobby
scripts/coop.gd         co-op connection state (host/join over ENet)
scripts/coop_lobby.gd   co-op lobby: host, join, players, ready, start
scripts/coop_sync.gd    keeps a co-op mission in step (enemies, hits, objectives, scores)
scripts/remote_soldier.gd  a team mate as seen on your screen
tests/coop_test.gd      co-op test: hosts and starts a second game that joins
tests/city_missions_test.gd  city Missions 7, 8, 10, 11, 12
tests/rail_test.gd      rail junction map, Missions 17 to 20
tests/mountain_test.gd  the five mountain maps (tunnels, stairs, bridge), Missions 21 to 25
tests/city_test.gd      Mission 9 (Tower Block): the city, stairs, navigation, spawns, objectives
```

The soldier, rifle, enemies and drones are scenes: open them in the editor to
swap placeholder meshes for real models, move the camera or muzzle, or tune
the exported numbers (speeds, damage, battery, sight range) in the Inspector.
The HUD is still built in code (`hud.gd`).

## Editing the city

Open `scenes/maps/city.tscn`. Buildings are under `Buildings`, props under
`Props`, spawns under `Spawns`:

- **A building** (CityBuilding) has width, depth, storeys (1-16), style
  (panel, brick, plaster), damage (0-1) and furnished in the Inspector, and
  rebuilds as you change them. Move or turn it like any node; its front (the
  street doors) faces its +Z.
- **Spawns** are Marker3D nodes. Enemies: group `enemy_spawn`, metadata
  `role` (0 rifleman, 1 machine gunner, 2 sniper), `tag` (which objective
  they belong to: approach, block14, tower, square, patrol) and `patrol`
  (points they walk between). Civilians: `civilian_spawn` with `role` and
  `wander`. Armour: `armour_spawn` with `kind`. `PlayerSpawn` is where you
  start. Duplicate a marker to add one.
- Block 14, the tower and the town hall are found by name (`Block14`,
  `Tower`, `TownHall`), so keep those names.

`godot --headless --path . -s tools/build_city.gd` regenerates the whole city
from scratch and overwrites your edits.

## Editing the map

Open `scenes/maps/farmland_village.tscn`. Everything is grouped (Ground,
Trenches, Field, TreeLine40, TreeLine125, Village), so you can:

- **Move, copy or delete** any prop with the normal editor tools.
- **Add props** by dragging a scene from `scenes/props/` into the viewport.
- **Change a house, tree or trench in the Inspector:** houses have width,
  depth, damaged and brick or plaster walls; trees have kind (broadleaf, pine,
  dead), height and a shape seed; trench segments have length, sandbags and a
  rear opening. The model rebuilds in the editor as you change them.

Enemies keep working wherever you put things, because `level.gd` bakes the
navigation mesh from the placed props when the map loads. Keep the five enemy
spawn points in `main.gd` clear of new props (the map test checks this).

**Swapping in real models.** Any `.glb` or `.gltf` model you drop into the
project (for example CC0 packs from Kenney, Quaternius or Poly Haven, or your
own from Blender) can replace a prop: open the prop scene, add the model as a
child, and delete or hide the generated mesh. Add a `StaticBody3D` with a
collision shape so bullets and the navigation mesh see it. The textures in
`assets/textures/` can be swapped the same way for photo-scanned CC0 ones
(ambientCG, Poly Haven); keep the file names and every material picks them up.

### Terrain (Terrain3D)

The ground is a [Terrain3D](https://github.com/TokisanGames/Terrain3D) node
(`Ground/Terrain3D`, addon in `addons/terrain_3d`, MIT). The battlefield
itself stays flat; the hills, the ridge to the north and the painted mud on the
trenches, village and road come from `tools/build_terrain.gd`.

- **Sculpt and paint by hand:** turn on the plugin in Project > Project
  Settings > Plugins > Terrain3D, select `Ground/Terrain3D` and use the tools
  on the left of the viewport. Your edits save to `terrain/data/`.
- **Regenerate from the script** (overwrites hand edits):
  `godot --headless --path . -s tools/build_terrain.gd`
- Ground textures live in `assets/terrain/` (made by `tools/gen_textures.py`);
  swap in CC0 ones the same way as the prop textures.
- The invisible `Ground/BattlefieldFloor` box under the flat area keeps the
  navigation mesh bake simple; keep it if you sculpt only outside the battlefield.

## Mission maps (generated)

Each mission gets its own map. A map is a spec in `scripts/maps/specs/<id>.gd`
(a `MapSpec`: ground height and mud, size, start, home line, aid post, named
spots for the mission, woods, sunflower fields and the props it places).
Build it in two steps (navigation must bake in its own process, or Terrain3D
crashes):

```
godot --headless --path . -s tools/build_maps.gd -- m04_shelled_street
godot --headless --path . -s tools/bake_map_nav.gd -- m04_shelled_street
```

That writes `terrain/maps/<id>/` (Terrain3D data plus pre-baked navigation
tiles) and `scenes/maps/<id>.tscn` (root is a `GenLevel`). Missions find
their positions with `spot("Name")` and `numbered("Garrison", fallback)`,
and keep farmland coordinates as fallbacks.

| Mission | Map | Size |
|---|---|---|
| 1 Tree Line | farmland village | medium |
| 2 Hold the Line | m02_trench_line: trench network, no man's land, ruined hamlet | close |
| 3 Night Eyes | m03_steppe: 1.3 km steppe, gullies, windbreaks, farm, OP hill | big |
| 4 Casevac | m04_shelled_street: one shelled village street, two blocks of flats | close |
| 5 Counterbattery | m05_ridges: sunflower fields, village in a dip, mortars behind a ridge 400 m out | big |
| 6 Breakout | m06_orchard_road: orchard, tree line, second village, trenches on a rise | medium |
| 7 Outskirts | m07_city_edge: allotments, garage rows, ring road, three panel blocks | medium |
| 8 Rooftops | m08_boulevard: lime-lined boulevard, Block 14 to the hotel tower | medium |
| 9 Tower Block, 10 Supply Run | the city (city.tscn) | big |
| 11 Hospital | m11_clinic: walled clinic compound, mortuary, ambulance bays | close |
| 12 The Square | m12_square: town hall, memorial, church, three streets north | medium |
| 13 Silent Crossing | the river map (river_valley) | medium |
| 14 The Bridge | m14_river_bridge: wide river, road bridge, water mill, pine woods | medium |
| 15 Drone Hunters | m15_deep_forest: 1.2 km forest, tracks, firebreak, lodge, sawmill, fire tower | big |
| 16 Forest Road | m16_forest_road: winding road, timber yard, knoll over the bend, river bridge | medium |
| 17 Lost Patrol | the rail junction (rail_junction.tscn) | medium |
| 18 Signal Box | m18_signal_cutting: 5 m railway cutting, road bridge, signal box on the lip, depot | close |
| 19 Grain Elevator | m19_grain_elevator: farm village on a rise, elevator by the rail spur, open fields north | medium |
| 20 Grey Zone | m20_junction_village: the village of Kettle, fields, the whole junction yard, hills north | big |
| 21 Valley Town | m21_valley_town: market town on a valley floor, 250 m mountain walls, two observation posts on the slopes | big |
| 22 The Mine | m22_mine: mine yard on a mountain shoulder, adit into two levels of tunnels joined by a decline | medium |
| 23 Eagle's Nest | m23_mountain_base: walled radar base on a plateau 70 m up, watchtowers, road in four bends | big |
| 24 Gorge Bridge | m24_gorge_bridge: 180 m road bridge 80 m over a gorge, cliff paths to a ford | big |
| 25 High Town | m25_high_town: town on five terraces with retaining walls, stairs and a road up the flank, monastery on top | big |

### Mountain maps (Act 5)

The mountain specs extend `MountainSpec` (`scripts/maps/mountain_spec.gd`):
`ground_shape()` is the bare mountain, then `pads` (level ground),
`trails`/`add_path()` (roads and goat paths cut into the slope at their own
grade) and `flights` (stone stairs, with their notch cut into the ground) are
applied by `height()`. Steep ground is painted bare rock and the ground above
`snow_line` snow (two new Terrain3D textures, made by
`tools/make_terrain_textures.py`).

Anything built from boxes (tunnels, stairs, retaining walls, the long
bridge, watchtowers) comes from the spec's `structures()`, one
`SpecStructure` node per part, built when the map loads. The mine's tunnels
are a `TunnelNetwork` (`scripts/maps/tunnel_network.gd`): galleries,
chambers and declines on a 1 m grid, rock walls only where an open cell
meets rock, timber sets and work lamps; `is_hole()` cuts the ground open at
the mouth. Spots inside tunnels go in `fixed_markers` (their own height).

`godot --headless --path . -s tools/map_preview.gd -- <id> out.png` draws a
quick top-down picture of a spec (height shading, rock, snow, structures,
spots) without rendering, for checking a layout.

`MapBuilder.rails()` lays track (rails plus a sleeper MultiMesh) and
`wagon()` puts a solid goods wagon on it.

Buildings on these maps are `CityBuilding`s found by name (`building("Clinic")`).
A spec can have a river (`river_z(x)`, `cut_river()`, `bridge_x`, `road`):
the builder adds `RiverWater` and a `RiverBridge` for it, and missions ask
`river_z()`, `bridge_x()` and `road_points()` instead of RiverLayout.

Navigation: `nav_cell` must be 0.25 or 0.5. With those the 128 m tiles and
the 1 m border are whole cells and exact in binary, so the tiles' seam edges
match and join without edge connections (which took 19 s to sync on the
forest). Check a map with `tools/check_map_paths.gd -- <id>`. Agents search
up to 32768 polygons per path (the forest has ~100k).

Navigation tiles include every prop and building floor (each node's colliders
are parsed on their own and merged; parsing straight into one source keeps
only the last node).

## Benchmark

`tools/benchmark.gd` plays the first seconds of one mission on each map and
prints the average and 1% worst frame times, draw calls, nodes and meshes:

```
godot --path . -s tools/benchmark.gd                          # with the window: GPU and CPU
godot --path . -s tools/benchmark.gd -- --quality 0 --seconds 20
godot --path . -s tools/benchmark.gd -- --map 1               # 0 farmland, 1 city, 2 river, 3 rail
```

Results also go to `user://benchmark.txt` (Project > Open User Data Folder).
Run it once on Low and once on High to see what the quality setting buys.

Graphics quality now also sets how far small map props are drawn (crates,
rubble, furniture: 50 m on Low up to 180 m on Ultra; bigger props further)
and turns off the smallest props' shadows on Low. Soldiers, vehicles,
breakable walls and building shells are always drawn. See `scripts/draw_distance.gd`.

## Windows build

`export_presets.cfg` has a Windows and a Linux preset, so Project > Export works once
you've installed the export templates (Editor > Manage Export Templates > Download).
Build the Rust extension first (`cargo build --release` in `rust/`).

GitHub can also build it for you: `.github/workflows/build-windows.yml` runs when you start
it by hand (Actions > Build Windows > Run workflow), push a tag like `v0.1.0`, or push a
branch named `release/<anything>`. The zipped game is attached to the run under Artifacts.
Tests and tools are left out of the build.

## Credits and asset licences

- **Destroy Anything** by Blythe Rutherford (CC BY 4.0, credit required), `addons/destructible_maker`: only in Kenneth's own copy for now; Credits names it automatically when the folder is there.
- **Inter** typeface by Rasmus Andersson (SIL Open Font License 1.1, licence in `assets/ui/fonts/OFL.txt`): all menu and HUD text.
- **Logo** by Kenneth (`assets/ui/logo.png`, `assets/ui/emblem.png`).
- **PYROLUX Lite** by gennai (free for commercial use, no credit required, no redistribution of the pack on its own), `addons/pyrolux_fx`: explosions and fires.
- **Steelfront Tanks & Armour** by Bluefrost (licensed for use in games; no redistribution of the files, no NFTs, no AI training), `assets/steelfront`: the enemy tank and IFV and the burnt-out wrecks. See `assets/steelfront/LICENSE.txt`.
- **Ground textures** from ambientCG (Ground037, CC0), as packed in the Terrain3D demo, `assets/terrain/source`.
- **Terrain3D** by Cory Petkovsek, Roope Palmroos and contributors (MIT), `addons/terrain_3d`.
- **Sounds** from the Soundza Game Sound Pack (Soundza Standard License: free for commercial use, no redistribution of the files on their own), `addons/soundza_game_sfx_starter`.
- **Soldier Cole** by Grigory Petrov (royalty-free for games, credit appreciated), `assets/cole`: the enemy soldiers. Cole's idle, walk, run and death animations, plus Blake's firing pose. See `assets/cole/LICENSE.txt` for rebaking.
- **PSX characters** (Characters_psx 1.2 and Characters Extras 01, low-poly rigged Mixamo characters by Elbolilloduro, https://elbolilloduro.itch.io/characters-psx), `assets/psx_characters`. The store page allows commercial use with no attribution required, but the models must not be re-uploaded as assets, so keep the repo private. 15 of them (villagers, medics, firefighters) are in `source/`; `tools/import_assets.gd -- psx` bakes them to `.scn` files.
- **Forest vegetation** by Renard Noir (MIT), `assets/foliage`. `tools/import_assets.gd` turns its FBX models into the meshes in `assets/foliage/meshes`.
- **Guns and tanks** by Quaternius (CC0), `assets/quaternius`: the AK you carry and the enemies' AKs, and the two burned-out tank wrecks in the field (`scenes/props/tank_wreck.tscn`; pick green or tan, burned or not, in the Inspector). `tools/import_assets.gd` bakes them into `assets/quaternius/meshes`; add more guns or tanks from the packs to its `QUATERNIUS` list.
- **"Blake" model and animations** by Manoel da Rocha de Oliveira (Manneko). Free in games, no resale or redistribution of the model on its own; credit is optional but appreciated. `assets/Blake`.

Keep the GitHub repository private: the Soundza, Blake, Steelfront and PYROLUX licences don't allow sharing those files outside the game.

## Test

```
godot --headless --path . -s tests/smoke_test.gd     # 26 gameplay checks
godot --headless --path . -s tests/mission_test.gd   # 10 menu, settings and mission checks
godot --headless --path . -s tests/map_test.gd       # 10 map, prop and navigation checks
godot --headless --path . -s tests/audio_test.gd     # 11 sound and radio checks
godot --headless --path . -s tests/weapons_test.gd   # 16 grenade, launcher and destruction checks
godot --headless --path . -s tests/controller_test.gd # 13 gamepad checks
godot --headless --path . -s tests/ammo_test.gd  # 8 ammo crate checks
godot --headless --path . -s tests/civilian_test.gd  # 15 civilian checks
godot --headless --path . -s tests/armour_test.gd    # 14 armour, scope and binocular checks
godot --headless --path . -s tests/fx_test.gd        # 9 explosion and fire checks
godot --headless --path . -s tests/hud_test.gd       # 19 compass, hit marker, map, bandage and sway checks
godot --headless --path . -s tests/sniper_test.gd    # 30 sniper rifle, scope zoom, prone and hand checks
godot --headless --path . -s tests/content_test.gd   # 18 vegetation, woods, soldier, gun and tank checks
godot --headless --path . -s tests/tactics_test.gd   # 20 enemy grenade, difficulty, lean and crater checks
godot --headless --path . -s tests/nature_test.gd    # 19 sky, ground, grass, tree and graphics-quality checks
godot --headless --path . -s tests/squad_test.gd     # 20 squad mate, stamina, vault and melee checks
godot --headless --path . -s tests/squad_ai_test.gd  # 16 checks: squad of 8, wedge, medics, orders menu
godot --headless --path . -s tests/avatar_test.gd    # 21 checks: your soldier, Soldier page, body, third person, co-op look
godot --headless --path . -s tests/campaign_test.gd  # 23 Mission 2, mission select and checkpoint checks
godot --headless --path . -s tests/battlefield_test.gd # 24 weather, machine gunner, sniper, suppression and mortar checks
godot --headless --path . -s tests/drones_test.gd     # 20 crater cover, bomber drone and thermal checks
godot --headless --path . -s tests/score_test.gd      # scoring, best score, scoreboard, unlock, kit and lobby checks
godot --headless --path . -s tests/coop_test.gd       # 41 co-op checks over two games (starts tests/coop_client.gd itself)
godot --headless --path . -s tests/controls_test.gd   # 20 key rebinding checks
godot --headless --path . -s tests/missions_test.gd    # campaign list and Missions 3 to 6
godot --headless --path . -s tests/river_test.gd       # forest and river map, Missions 13 to 16
godot --headless --path . -s tests/city_missions_test.gd  # city Missions 7, 8, 10, 11 and 12
godot --headless --path . -s tests/rail_test.gd       # rail junction map, Missions 17 to 20
godot --headless --path . -s tests/mountain_test.gd   # mountain maps, Missions 21 to 25
godot --headless --path . -s tests/city_test.gd       # 32 city, stairs, navigation and Tower Block checks
godot --headless --path . -s tests/flow_test.gd       # 27 Next mission, demo, loading screen, credits, mixer and subtitle checks
godot --headless --path . -s tests/perf_test.gd       # 8 draw distance and no-stall checks on the city map
godot --headless --path . -s tests/music_test.gd      # 18 music player checks, and every campaign radio line has a voice
godot --headless --path . -s tests/frontend_test.gd   # 36 splash, warnings, first-run setup, title, menu, confirm and display checks
godot --headless --path . -s tests/legal_test.gd      # 28 notices, licences page, export preset, About and crash-log checks
godot --headless --path . -s tests/story_test.gd      # 28 prologue, act intro, debrief, ending, credits roll and Extras checks
godot --headless --path . -s tests/night_test.gd      # 14 night lighting and night vision goggle checks
godot --headless --path . -s tests/training_test.gd   # Training: the ground, every step, results, nothing saved
godot --headless --path . -s tests/accessibility_test.gd # colour filter, subtitle size, toggle aim/sprint, aim assist, reset progress
```

**All at once, locally:** `tools/run_tests.sh` (two at a time, with a summary; `JOBS=3`, or name suites:
`tools/run_tests.sh city_test score_test`).

**CI:** `.github/workflows/tests.yml` runs `cargo test` and every
`tests/*_test.gd` suite on Linux for each pull request and each push to main.
The run's summary lists every suite with its time; a failing suite fails the run.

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
- [x] Hand-built map scene with textured prop models
- [ ] Swap props for detailed CC0 or Blender models (Kenney, Quaternius, Poly Haven)
- [x] Richer sound effects and voiced radio chatter
- [x] Hand grenades and a shoulder-fired launcher with destructible walls
- [x] Controller support
- [ ] Steam "Coming soon" page and a free itch.io demo (the Windows build is ready: see "Windows build")

## Review, 14 Dec: what's still missing

Built in this order, one pull request per batch:

- [x] **A. Settings and builds:** graphics quality, render scale, FPS limit and counter; a Windows build on GitHub Actions
- [x] **B. Soldiering:** two friendly squad mates who follow and fight, stamina for sprinting, vaulting low walls, a rifle-butt melee
- [x] **C. Campaign:** Mission 2 (hold the trench at dusk against waves and armour), mission select, checkpoints
- [x] **D. Battlefield:** weather and time of day, an enemy machine gunner, an enemy sniper with scope glint, mortar barrages with a warning whistle, being suppressed
- [x] **E. Drones and ground:** a bomb-drop drone, thermal view on the drone camera, craters you can take cover in
- [x] **Key rebinding:** Settings > Controls, keyboard/mouse and controller, saved between runs
- [x] **City map:** Mission 9 "Tower Block", house-to-house through a big city with enterable multi-storey buildings
- [ ] Later: more maps, real voice acting, Steam page
- [x] **Campaign:** 25 missions in five acts (see docs/campaign.md); Act 5 is five mountain maps

## Review, 14 Dec (evening): what's still missing

The campaign is complete, so this list is about finishing the game around it.
One pull request per batch:

- [x] **1. Flow and UX:** "Next mission" on the results screen (opens the lobby on it), a loading screen with the briefing and a tip, a Credits page, version number and game icon, separate Effects / Music / Radio volume and a subtitles switch
- [x] **2. Co-op sync:** enemy drones, mortars and armour go after any player, not just the host; civilians synced; Missions 3 to 20 check every player for objectives and show objective changes on every screen
- [x] **3. Audio:** music (`scripts/music.gd`: the theme in the menus, lobby, loading screen and results; in a mission it stays quiet until there is fighting, then a combat track fades in, fades out about 12 s after things calm down, and ducks under radio messages) and voiced radio for all 91 lines of Missions 3 to 20. Both made with Suno on Kenneth's plan; the voices were separated from a faint music bed with Suno stems and cut into one file per line
- [x] **4. Performance:** a benchmark run per map, draw distances by graphics quality, and the city's quarter-second hitches fixed
- [x] **5. Release:** store page text, system requirement estimates and placeholder capsules in `docs/store-page.md` and `docs/store/`, an Act 1 demo build ("Windows Demo" preset, also built by the Windows workflow). PSX characters' licence checked: commercial use allowed

## Gap analysis, 14 Dec: release readiness

Kenneth's verdict: not ready to release anything yet. The gap analysis and the
plan with task ids (F front end, L legal, S story, T/A tutorial and
accessibility, P play-test, V visual, C Steam) are Claude Docs linked from the
pull requests. Phases:

- [x] **Phase 1, front end (F1 to F9):** the game is now called "Grey Zone" (saves from the old "Grey Zone Prototype" folder are copied over once).
  Start-up goes: boot splash with the logo, then the photosensitivity warning and a note that the setting is fiction. The first time, you must
  press "I understand"; after that they show for a few seconds and skip. Then a first-run setup (brightness test pattern, a graphics preset
  suggested from your graphics card, display mode), then the title screen ("Press any key") over a moving city backdrop with ash.
  The main menu has Continue (your next unfinished mission), Campaign, Co-op, Settings, Credits and Quit. Quit, Restart mission and Quit to menu
  ask before they act. Settings gained display mode (windowed, borderless, fullscreen), window size and brightness. One UI theme and the Inter font
  everywhere (`scripts/ui_theme.gd`). Logo: Kenneth's stencil word mark (`assets/ui/logo.png`); the emblem alone is the game icon (`icon.png`, `icon.ico`)
- [x] **Phase 2, legal (L1 to L5; L6, keeping receipts, is Kenneth's):** `THIRD_PARTY_NOTICES.txt` lists every pack, author, licence and folder
  (full MIT texts where the licence asks for them) and ships inside the game and beside the .exe. Credits > Licences shows it, then the Godot
  Engine's licence and its built-in libraries. Settings > About has the version, a short end-user licence and the privacy note
  (`scripts/about_panel.gd`; **draft until Kenneth approves it**). Export presets leave out `addons/godot_ai`. The game writes log files, and
  after a run that didn't close properly (exported builds only) the menu says so once, with the log folder (`scripts/crash_guard.gd`).
  `tests/legal_test.gd` fails if an addon or asset folder is missing from the notices
- [ ] **Phase 3, story frame:** the story is drafted in `docs/story.md` (S1, **waiting for Kenneth's OK**). Built from it: a 5-card prologue before
  Mission 1 (S2), an intro card with a drawn map of the front (`scripts/front_map.gd`) when each act starts (S3), a debrief line on the results
  screen after a win (S5), and after Mission 20 the ending cards, rolling credits and a "Campaign complete" screen with your totals (S6). Each plays
  once (`user://story.cfg`); Extras in the menu replays them. Card player: `scripts/story_cards.gd`, texts: `scripts/story.gd`. Still to do: the
  lobby briefing map (S4) and the voices (S7, after the text is approved)
- [x] Phase 4, tutorial and accessibility: **Training** in the main menu, and **Settings > Accessibility** (colour-blind filter,
  subtitle size, toggle aim and sprint, controller aim assist); plus **Settings > Reset progress** and CI for the test suites
- [x] Editor warnings on Kenneth's PC: no `res://textures/` paths are left in the project; the nested `project.godot` in
  `Blake- The adventurer` (a local folder, not in git) was replaced with a `.gdignore`, so Godot still skips the folder without warning
- [ ] Phase 5, Kenneth's play-test (P1 to P5), then visual pass (V) and Steam (C)

Setting rules: fictional places, units and factions only, and no real people.
See the project plan for the reasons.
