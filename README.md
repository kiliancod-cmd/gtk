# Cubeburg

A voxel open-world sandbox made with [Godot 4.8](https://godotengine.org). Steal cars, fly planes, rob shops and people, outrun the police, and blow holes in buildings until they come down.

## Play it

1. Install Godot 4.8 (standard version, not .NET) from https://godotengine.org/download
2. Open Godot, click **Import**, and pick this folder's `project.godot`
3. Press **F5** (or the ▶ button) to play

## Controls

| Action | Key |
|---|---|
| Move / drive | W A S D |
| Look / aim | Mouse |
| Shoot / aim | Left click / right click |
| Weapons (pistol, rifle, rocket launcher) | 1 2 3 or mouse wheel |
| Sprint / jump | Shift / Space |
| Handbrake | Space (in a car) |
| Rob a person | E (stand in front of them, gun out) |
| Hold up a shop | Walk in, aim at the clerk (right click), keep aiming |
| Get in / out of a car or plane | F |
| Show / hide controls | H |
| Free the mouse | Esc (click to grab it again) |

**Flying:** Shift gives more power, Ctrl less. W pulls the nose up, S pushes it down, A/D bank left and right (let go and the wings level out), Q/E rudder; the mouse steers too. Left click fires rockets. Give it full power on the runway, then hold W to take off. Press F in the air to bail out with a parachute.

## What's in it

- **Destructible city:** every building is made of half-metre voxels. Bullets chip small bites out of them, rockets blast holes, and fast cars smash through walls. Cut through a building's base and everything above breaks off and falls.
- **Traffic and pedestrians:** cars follow the road grid and stop for obstacles. People walk the sidewalks and run from gunfire.
- **Crime:** carjack drivers (F next to a car), mug people (E with a gun out), and hold up shops: walk inside, point your gun at the clerk behind the counter and keep it there. They put their hands up and throw bundles of cash at you. Look away for too long and they duck behind the counter. About half the time the clerk hits the alarm, which brings more heat. Shops pay more than people; the jewelry store and the bank pay the most.
- **Cars:** regular cars, police cars, and fast sports cars (one is parked next to you at the start, a few more around town, and some drive in traffic).
- **Sound:** all sound effects are generated in code when the game starts (footsteps, gunshots, explosions, engines that rev with speed, tire screeches, crashes, police sirens, plane propellers, shop alarms, cash pickups). No audio files needed.
- **Wanted level (0–5 stars):** police cars chase you, officers get out and shoot. Stay out of their sight to cool off.
- **Airfield** east of the city with planes that can take off, crash, and fire rockets.
- If you die you wake up at the clinic and pay 10% of your cash as a medical bill.

## Project layout

```
main.tscn             entry scene (everything is built in code)
scripts/game.gd       global state: money, wanted level, explosions, effects
scripts/main.gd       world setup, spawning traffic/people/police
scripts/city.gd       city generator (roads, blocks, shops, airfield)
scripts/voxel_building.gd  destructible voxel buildings
scripts/falling_chunk.gd   building pieces that break off and fall
scripts/player.gd     on-foot player, weapons, robbing
scripts/npc.gd        pedestrians and police officers
scripts/car.gd        cars: player, traffic AI and police AI
scripts/plane.gd      airplanes
scripts/camera_rig.gd third-person / chase camera
scripts/hud.gd        HUD, minimap, messages
scripts/sfx.gd        sound effects synthesized in code, and playback
scripts/store.gd      walk-in shops and clerk hold-ups
tests/smoke.tscn      automated test that plays through the main features
tests/perf.tscn       timing check: load time and the cost of explosions and collapses
```

Run the automated test from a terminal:

```
godot --headless --path . res://tests/smoke.tscn
```
