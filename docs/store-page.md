# Grey Zone: store page and release checklist

Draft text for a Steam "Coming soon" page and the free itch.io demo. All of it
is about a fictional front: no real countries, places, units or people are
named anywhere, on the page or in the game.

## Short description (Steam, max 300 characters)

A tactical first-person shooter on a fictional front. Fight through farmland,
a ruined river town, forest and a rail junction across a 20-mission campaign.
Switch between your rifle and an FPV drone, keep civilians out of the
crossfire, and play it alone with your squad or in online co-op.

## About this game

**Wolf Two** is one platoon in one long offensive. Command is Anvil on the
radio. Between them and the rail junction lie a farmland line, a town of tower
blocks, a forested river and everything the other side has left.

- **20 missions in four acts on four large maps.** Every mission adds one new
  thing to do: night recon, casualty evacuation, counter-battery fire, room
  clearing, convoy escort, demolition, ambushes, electronic warfare and
  artillery call-ins.
- **Rifle and drone.** Fly an FPV strike drone or a bomb-drop drone from your
  own position, with thermal view, then pick your rifle back up. The enemy
  has drones too, and you'll hear them before you see them.
- **Climb the city.** Enterable buildings of four storeys and more, with
  stairs, rooms, breakable walls and rooftops to fight from.
- **Soldiering that matters.** Suppression, cover, leaning, prone, stamina,
  vaulting, bandages and reviving your squad mates.
- **Civilians stay in the towns.** They hide when the shooting starts. Check
  your targets: hitting one ends the mission.
- **Online co-op.** Play the campaign with friends; everyone sees the same
  drones, mortars, armour and civilians.
- **Scoring and ranks** for every mission, a kit-point loadout, checkpoints,
  three difficulty levels, full key and controller rebinding.

## Mature content description

Realistic military combat with firearms and explosives against human
soldiers. Brief depictions of wounded soldiers and civilians in danger. No
gore, no playable violence against civilians (harming one fails the mission).

## Suggested tags

Tactical, FPS, Military, Shooter, Co-op, Online Co-Op, Singleplayer,
Realistic, Atmospheric, Drones, Strategy, First-Person, War

## System requirements (estimates: confirm with tools/benchmark.gd)

| | Minimum | Recommended |
| --- | --- | --- |
| OS | Windows 10 64-bit | Windows 11 64-bit |
| Processor | 4-core, 3 GHz | 6-core, 3.5 GHz |
| Memory | 8 GB | 16 GB |
| Graphics | Vulkan 1.1 GPU, 4 GB (GTX 1060 class) on Low | 8 GB (RTX 2070 class) on High |
| Storage | 2 GB | 2 GB |
| Network | Broadband, for co-op | |

## Capsule art

Placeholder capsules made from an in-game shot of The Square at dusk are in
`docs/store/` (header 920x430, small 462x174, main 1232x706, vertical 748x896,
library 600x900). `tools/key_art.gd` renders a screenshot with the HUD
hidden and `tools/make_capsules.py` lays the title over it. Steam also wants a
library hero (3840x1240) and logo: those, and final capsules, should come from
an artist or a high-resolution render on your PC.

## itch.io demo

The **Windows Demo** export preset builds the free demo: Act 1 (Missions 1 to
6) on the farmland map. Act 2 onwards shows as "full game" in the lobby. The
Windows build workflow builds it too (artifact `GreyZone-demo-windows`).

Demo page text: *"The first act of Grey Zone, free. Hold the farmland line with
Wolf Two across six missions: push to the tree line, hold the trench at dusk,
night recon, a casualty evacuation under shellfire, counter-battery and the
breakout behind a friendly IFV. Co-op works in the demo."*

## Before release

- [x] PSX character packs (Characters_psx 1.2, Extras 01) by Elbolilloduro,
      https://elbolilloduro.itch.io/characters-psx: commercial use allowed,
      no attribution required, the models may not be re-uploaded as assets
      (checked 14 Dec 2026). Keep the repo private.
- [ ] Run `tools/benchmark.gd` on a low-end and a mid-range PC; set the
      system requirements from it.
- [ ] Music and voiced radio for Missions 3 to 20.
- [ ] Final capsule art, library hero and logo; 5+ screenshots and a trailer.
- [ ] Steamworks: app ID, depots, the Steam lobby (GodotSteam) for co-op.
- [ ] Keep the GitHub repository private (Soundza, Blake, Steelfront and
      PYROLUX may not be shared outside the game).
