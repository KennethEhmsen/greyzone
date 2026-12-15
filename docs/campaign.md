# Grey Zone campaign: 25 missions

The campaign follows one platoon callsign, **Wolf Two**, through a single
offensive on a fictional eastern front: holding a farmland line, pushing into a
river town, crossing a forested river and taking the rail junction behind it.
All places, units and factions are invented; the "town", "junction" and so on
are only ever called by their codenames. Command is still **Anvil**.

Every mission adds one new thing to do, so the campaign keeps teaching. Maps are
reused as much as possible: 20 missions run on **4 maps**, all built.

| Map | Status | Missions |
| --- | --- | --- |
| Farmland village (`scenes/maps/farmland_village.tscn`) | exists | 1 to 6 |
| City ("Ironbridge" town, with 4+ storey buildings you can climb) | exists (`scenes/maps/city.tscn`) | 7 to 12 |
| Forest and river (woods, a river with a road bridge, a forest road) | exists (`scenes/maps/forest_river.tscn`) | 13 to 16 |
| Rail junction (sidings, depot, signal box, grain elevator) | exists (`scenes/maps/rail_junction.tscn`) | 17 to 20 |

Each map is played at different times of day, weather and from different
directions, so the same ground feels different from mission to mission.

## Act 1: The Line (farmland village)

| # | Name | Time | Objective | New mechanic |
| --- | --- | --- | --- | --- |
| 1 | Tree Line | day | Push up, destroy the supply truck, clear the village, fall back | The basics: rifle, FPV drone, civilians (exists) |
| 2 | Hold the Line | dusk | Hold the trench against 3 waves and an IFV | Waves, defending a line (exists) |
| 3 | Night Eyes | night | Recon: spot and mark 4 enemy positions with binoculars or a drone, then get back unseen | **Spotting**: hold the view on a target to mark it for command |
| 4 | Casevac | day, overcast | Reach a wounded squad from another platoon in the shelled houses, keep the medics alive while they work, walk them out | **Escort**: medics follow you and must survive |
| 5 | Counterbattery | dawn | Knock out three mortar teams on the rise north of the village before they flatten the trench | **Timed threat**: the barrages get worse the longer the mortars stand |
| 6 | Breakout | day | Advance behind a friendly IFV through the village and beyond; kill the anti-tank teams that try to stop it | **Friendly armour**: protect a vehicle that moves on its own |

## Act 2: Ironbridge (city)

| # | Name | Time | Objective | New mechanic |
| --- | --- | --- | --- | --- |
| 7 | Outskirts | day | Clear the first block of the town, house by house | **Room clearing** at close range, enemies inside buildings |
| 8 | Rooftops | day | Climb to the top of a tall building and cover the squad crossing the avenue | **Climbing** stairs and ladders; overwatch from height |
| 9 | Tower Block | dusk | Clear a 5-storey block floor by floor, top to bottom or bottom to top | **Vertical fight**: enemies above and below |
| 10 | Supply Run | night | Get a supply truck through the streets to a cut-off platoon | **Convoy escort** at night, drone attacks on the truck |
| 11 | Hospital | day, rain | Retake the clinic yard, hold it until the ambulance gets through, then cover the patients out | **Protect civilians**: crossfire among the wounded, an evacuation clock |
| 12 | The Square | dusk | Hold the central square against a counter-attack with tanks | Combined attack: infantry, armour, drones and mortars at once |

## Act 3: The River (forest and river)

| # | Name | Time | Objective | New mechanic |
| --- | --- | --- | --- | --- |
| 13 | Silent Crossing | night | Cross the river and get into the woods without raising the alarm | **Stealth**: an alert meter; raise the alarm and reinforcements arrive |
| 14 | The Bridge | day | Take the road bridge, then blow it when enemy armour comes | **Demolition charges**: plant and detonate |
| 15 | Drone Hunters | overcast | Find and destroy three enemy drone teams hidden in the woods | **Direction finder**: their signal shows on the compass |
| 16 | Forest Road | dawn | Ambush a supply column on the forest road | **Ambush**: set up before the column arrives, then spring it |

## Act 4: The Junction (rail junction)

| # | Name | Time | Objective | New mechanic |
| --- | --- | --- | --- | --- |
| 17 | Lost Patrol | day, fog | Find the three wounded men of the missing patrol and bring them back to our line | **Search and exfil** in fog |
| 18 | Signal Box | night | Destroy the jammer that grounds your drones, then strike the depot | **Electronic warfare**: your drones don't work until the jammer is down |
| 19 | Grain Elevator | day | Clear and climb the grain elevator, mark three targets for the artillery, hold the roof | **Artillery call-in** on targets you mark |
| 20 | Grey Zone | dusk to night | Take the junction and hold it against everything they have left | Finale: all of the above at once |

## Act 5: The Greyspine (mountains)

| # | Name | Time | Objective | New mechanic |
| --- | --- | --- | --- | --- |
| 21 | Valley Town | day | Knock out two observation posts on the slopes, clear the town hall and hotel, hold the square | **Spotters**: while a post is manned, their mortars follow you |
| 22 | The Mine | dusk | Take the mine yard, clear two levels of tunnels, set charges in the magazine, get out | **Underground**: tunnels, no drones, a fuse to beat |
| 23 | Eagle's Nest | dawn | Fight up the mountain road, destroy the radar mast, clear the HQ, hold the base | **Uphill assault** under watchtowers |
| 24 | Gorge Bridge | day, overcast | Cut three demolition charges on the bridge before time runs out, take the far rim, hold it | **Against the clock**, out in the open 80 m up |
| 25 | High Town | dusk | Fight up a town on five terraces and climb the bell tower | **Vertical town**: every level looks down on the next |

## How missions are built

- `scripts/campaign.gd` (`Campaign.MISSIONS`) lists all 25 in order with their
  id, name, act, map, briefing, time of day, par time, expected enemy count and
  whether they suit co-op. The lobby, unlocks and scoring read this list.
- Missions 1 and 2 keep their original code in `main.gd`. Missions 3 and later
  each get a small script in `scripts/missions/` that spawns its enemies and
  props and defines its objectives, using the systems already in the game.

## Build order

1. Campaign list and mission framework, then Act 1 missions 3 to 6 on the farmland map.
2. Forest and river map, then Act 3 missions 13 to 16.
3. Act 2 missions 7 to 12 on the city map.
4. Rail junction map, then Act 4 missions 17 to 20. (All four steps done, 14 Dec.)
5. Five mountain maps, then Act 5 missions 21 to 25. (Done 15 Dec.)
