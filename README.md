# Cubeburg

A voxel open-world sandbox made with [Godot 4.8](https://godotengine.org). Steal cars, fly planes, take a fighter jet or a tank from the air base, rob shops and people, outrun the police, and blow holes in buildings until they come down.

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
| Switch guns | 1 2 3 or mouse wheel |
| Sprint / jump | Shift / Space |
| Handbrake | Space (in a car) |
| Rob a person | E (stand in front of them, gun out) |
| Hold up a shop | Walk in, aim at the clerk (right click), keep aiming |
| Get in / out of a car, plane, jet or tank | F |
| Show / hide controls | H |
| Free the mouse | Esc (click to grab it again) |

**Flying:** Shift gives more power, Ctrl less. W pulls the nose up, S pushes it down, A/D bank left and right (let go and the wings level out), Q/E rudder; the mouse steers too. Left click fires rockets. Give it full power on the runway, then hold W to take off. Press F in the air to bail out with a parachute.

**Fighter jet:** same controls as the plane. Throttle all the way up lights the afterburner. Left click fires the cannon (it takes chunks out of walls), right click fires missiles. Getting out in the air fires the ejection seat.

**Tank:** W/S drive, A/D turn (on the spot when standing still). The turret and gun turn towards wherever you look, at their own pace. Left click fires a shell; reloading takes 2.5 seconds.

## Teams: robbers and cops

In the start menu you pick a team. It counts online (up to 3 robbers against up to 3 cops) and in solo play too.

| | Robbers | Cops |
|---|---|---|
| Guns | Glock, sawed-off double-barrel shotgun, rocket launcher | Glock, pump shotgun, AR-15 |
| Look | balaclava and a shirt in their own colour | navy uniform, cap and badge |
| Start | downtown, next to a sports car | across town, next to a police cruiser |
| Rules | rob shops and people, steal cars; the AI police hunt you when you are wanted | never wanted; the AI police are on your side; you can't rob anyone |

- **The guns:** the Glock fires as fast as you click. The shotguns fire a spread of pellets that hits hard up close and fades with distance. You rack the pump shotgun after each shot. The sawed-off fires both barrels in quick succession, then breaks open to reload two shells. The AR-15 is a quick, accurate semi-automatic. The rocket launcher blows holes in buildings.
- **Busted:** if a cop takes out a robber, the robber is busted and loses half their cash. The cop gets that cash, plus $200 and $150 for each of the robber's wanted stars.
- **No friendly fire:** teammates' bullets, rockets and cars can't hurt you. Their explosions still break walls and wreck cars.
- Robbers' name tags show their wanted stars; cops' tags say POLICE. The guns are low-poly models, and you see which one each player is holding.

## Playing online (up to 6 players)

The game has a start menu: pick **Robbers** or **Cops**, then **Play solo**, **Host an online game**, or **Join** a friend. If your team already has 3 players, you join the other team.

It is made for [Tailscale](https://tailscale.com), which puts your computers on one private network, so nobody has to open ports on their router:

1. Everybody installs Tailscale and signs in. The host shares their device with the others in the Tailscale admin page, or invites them to the same tailnet.
2. Everybody needs this game (this repository) and Godot 4.8.
3. The host clicks **Host an online game**. The menu and the top of the screen show the host's Tailscale address (100.x.y.z).
4. Friends type that address and click **Join**.

The first time you host, Windows asks whether Godot may use the network: allow it, or friends cannot connect. On the same Wi-Fi it also works without Tailscale, using the host's Wi-Fi address.

What is shared: every player (dressed for their team, with a name tag and a marker on the minimap), the cars, planes, jets and tanks they use (including where each tank's turret points), shots, rockets, explosions and all building damage. You can shoot and run over each other. Pedestrians, traffic and police are separate for each player, and so are money and wanted level.

## What's in it

- **The city:** 12 by 12 blocks. Glass and office towers downtown (some step back as they rise, with spires, machine rooms and water tanks on the roofs), offices around them, houses with stepped roofs and lawns on the edges, and warehouses with chimneys in the south-east corner. Streets have lamps, traffic lights, crosswalks, benches, bins, hydrants and trees; there are parks with ponds and flower beds, and plazas with fountains.
- **Destructible city:** every building is made of half-metre voxels. Bullets chip small bites out of them, rockets blast holes, and fast cars smash through walls. Cut right through a building's base and everything above breaks off and falls.
- **Building physics:** damage the base on one side (most of a floor gone, or the weight above no longer resting over what is left) and the building leans towards the damage and topples over. As it comes down it smashes holes in whatever it hits, flattens anyone underneath, and if it ends up propped on a stump or on the building next door, its weight grinds through that too. Online, the host decides what breaks so everybody sees the same city.
- **Traffic and pedestrians:** cars keep to their lane, slow down for turns and stop at crosswalks while people are crossing. They queue behind moving cars, and they wait a moment behind a parked or wrecked car, rubble or someone standing in the road, then pull out and drive round it when nothing is coming the other way. People walk the sidewalks and run from gunfire.
- **Lamp posts** are solid. A bump bends one over and dents the car a little; above about 40 km/h it is knocked flat and the car carries on, slower. Lamp posts never wreck a car.
- **Dismemberment:** a bullet can take off the head, arm or leg it hits; explosions and fast cars tear several parts off. Parts tumble away with a spray of blood, and bodies leave a spreading pool. Shooting a body keeps pulling it apart.
- **Crime:** carjack drivers (F next to a car), mug people (E with a gun out), and hold up shops: walk inside, point your gun at the clerk behind the counter and keep it there. They put their hands up and throw bundles of cash at you. Look away for too long and they duck behind the counter. About half the time the clerk hits the alarm, which brings more heat. Shops pay more than people; the jewelry store and the bank pay the most.
- **Cars:** sedans, hatchbacks, SUVs, pickups, police cars, and two kinds of sports car (a wedge-shaped supercar with a rear wing and a long-hood muscle car). One is parked next to you at the start, a few more around town, and some drive in traffic. Wheels spin and steer, bodies lean in corners and dip under braking, brake and reverse lights come on.
- **Driving:** each car has an engine with a torque curve and an automatic gearbox that shifts up and down by itself (it holds gears longer when you floor it and kicks down when you need power). Press S to brake; once stopped, keep holding S to reverse. Space is the handbrake, for sliding round corners. Roughly: a family car does 0–80 km/h in 11 s and tops out near 95 km/h, the police manage 115 km/h, sports cars do 0–80 in 4 s and reach about 145 km/h. The dashboard shows speed, gear and rpm.
- **Sound:** all sound effects are generated in code when the game starts (footsteps, gunshots, explosions, engines, tire screeches, crashes, police sirens, plane propellers, shop alarms, cash pickups). No audio files needed. Engines are built from individual cylinder firings (a four-cylinder for normal cars, a deep, burbly V8 for sports cars), recorded at a low and a high rpm and blended to follow the engine's rpm, so you hear every gear change. Engines start with a starter motor, sports cars pop and crackle when you shift or lift off.
- **Wanted level (0–5 stars):** police cars chase you, officers get out and shoot. Stay out of their sight to cool off.
- **Airfield** east of the city with small high-wing planes that can take off, crash, and fire rockets. The engine needs a moment to spool up; give it full throttle down the runway and pull up at about 90 km/h. The plane tops out around 160 km/h, climbing costs speed and diving gains it, and below about 70 km/h the wings stall and the nose drops (the HUD warns you). Bank to turn. Ailerons, elevator and rudder move with your controls, and the nav lights and strobes blink.
- **Air base** south of the city, past the guarded gate at the end of the main southern street: hangars, barracks, a control tower, fuel tanks, a radar and a long runway. Two **fighter jets** (one on the apron, one waiting at the west end of the runway) and two **tanks** by the gate. Taking one is a serious crime.
  - **Jet:** the turbine spools up over a few seconds. It lifts off at about 220 km/h after roughly 130 m of runway, reaches about 400 km/h on afterburner and can climb straight up. The gear tucks away in flight, and the exhaust glows orange on afterburner.
  - **Tank:** slow (about 40 km/h) but very hard to destroy. It drives straight through walls, shoves cars aside and runs people over. Its shells blow bigger holes than rockets. The tracks and wheels turn as it drives and the barrel recoils when it fires.
- If you die you wake up at the clinic and pay 10% of your cash as a medical bill.

## Project layout

```
main.tscn             entry scene (everything is built in code)
scripts/game.gd       global state: money, wanted level, explosions, effects
scripts/main.gd       world setup, spawning traffic/people/police
scripts/city.gd       city generator (districts, buildings, shops, parks, street decor, airfield, air base)
scripts/humanoid.gd   blocky people, their walk cycle, and knocking off limbs
scripts/voxel_building.gd  destructible voxel buildings, and when they lose their footing
scripts/falling_chunk.gd   building pieces that break off, topple and fall
scripts/player.gd     on-foot player, shooting, robbing
scripts/weapons.gd    the two teams' guns: stats and low-poly models
scripts/npc.gd        pedestrians and police officers
scripts/car.gd        cars: engine, gearbox, tyres, player, traffic AI and police AI
scripts/car_model.gd  how each kind of car looks (also used for plane parts)
scripts/plane.gd      airplanes
scripts/jet.gd        fighter jet (built on plane.gd)
scripts/tank.gd       tank
scripts/camera_rig.gd third-person / chase camera
scripts/hud.gd        HUD, minimap, messages
scripts/sfx.gd        sound effects synthesized in code, and playback
scripts/store.gd      walk-in shops and clerk hold-ups
scripts/net.gd        online play: hosting, joining, keeping players in sync
scripts/remote_player.gd  other players as seen on your screen
scripts/menu.gd       start menu (menu.tscn is the first scene)
tests/smoke.tscn      automated test that plays through the main features
tests/perf.tscn       timing check: load time and the cost of explosions and collapses
tests/military.tscn   building toppling, fighter jet and tank check
tests/teams.tscn      both teams' guns and rules, solo
tests/traffic.tscn    traffic giving way at crosswalks, passing obstacles, lamp posts
tests/drive.tscn      driving check: acceleration, gear changes, top speed, braking
tests/net_test.gd     online test: a host and up to 5 clients on one computer, both teams (commands at the top of the file)
```

Run the automated test from a terminal:

```
godot --headless --path . res://tests/smoke.tscn
```
