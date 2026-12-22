# Cubeburg

A voxel open-world game made with [Godot 4.8](https://godotengine.org). You walk out of prison with nothing: no money, no family, and one known way to make money. Rob people, shops and houses, steal cars, buy guns, and stay ahead of the police. Or play the police, answer the radio calls and bring the convicts back in. There are also planes, a fighter jet, a tank, and buildings you can blow holes in until they come down.

## Play it

1. Install Godot 4.8 (standard version, not .NET) from https://godotengine.org/download
2. Open Godot, click **Import**, and pick this folder's `project.godot`
3. Press **F5** (or the ▶ button) to play

## Controls

| Action | Key |
|---|---|
| Move / drive | W A S D |
| Look / aim | Mouse (on foot you can look up to about 70°, high enough to shoot at a helicopter overhead) |
| Shoot / aim | Left click / right click (hold left click for the AR-15) |
| Switch guns | 1 to 5 or mouse wheel |
| Sprint / jump | Shift / Space |
| Handbrake | Space (in a car) |
| Rob a person | E (stand in front of them, gun out) |
| Hold up a shop | Walk in, aim at the clerk (right click), keep aiming |
| Break into a house | Hold E at its front door |
| Buy at the gun shop | 1 to 5 while standing inside |
| Buy / steal a car at the dealer | E buys it, F steals it |
| Pick a car's lock | F, then F again each time the pin is in the green |
| Buy a hideout | 1 to 3 inside Cubeburg Realty |
| Take something from the stash | 1 to 4 inside your hideout |
| Buy drugs on the street (convicts) | 1 to 4 next to a drug dealer |
| Bust a drug dealer (cops) | E next to them |
| Buy a plane | 1 to 5 inside Cubeburg Aviation, by the airfield entrance |
| Private hangar at the airfield | 1 to 3 while standing inside (rent a bay, roll out, put away, pick which plane) |
| Interrogation room (cops) | E at the booking bay, then 1 to 4 |
| Hold out under questioning (convicts) | Tap Space |
| Hands up (give yourself up) | X |
| Handcuff someone (cops) | Hold E next to them |
| Put a prisoner in the back (cops) | F next to the car |
| Start the game (host, in the waiting room) | Enter |
| Get in / out of a car, plane, jet or tank | F |
| Big map of the whole city | M |
| Every key in the game | F1 |
| Sit or lie down | E next to a bench, chair, stool, sofa or bed (E, Space or a step gets you up) |
| Show / hide controls | H |
| Sell a stolen car (convicts) | Drive it into Rusty's Auto, stop, press E |
| Your hideout's garage (convicts) | Drive up to the painted bay outside your own place, then 1 to 5 |
| Rob the bank | Aim at the teller, then hold E inside the open vault |
| Rob (or, as a cop, seize) the dealers' stash | Hold E at the crates |
| Police quartermaster (cops) | 1 to 5 at the counter on the front of the station |
| Siren and lights (cops, in a police car) | Q |
| Game menu: settings, back to the main menu, quit | Esc |

**Flying:** Shift gives more power, Ctrl less. Like a real control stick, S pulls the nose up and W pushes it down; A/D bank left and right (let go and the wings level out), Q/E rudder. The mouse only moves the camera, so you can look around while you fly; it swings back behind the plane after a couple of seconds. Left click fires rockets. Give it full power on the runway, then hold S to take off. Press F in the air to bail out with a parachute.

**Fighter jet:** same controls as the plane. Throttle all the way up lights the afterburner. Left click fires the cannon (it takes chunks out of walls), right click fires missiles. Getting out in the air fires the ejection seat.

**Police helicopter:** Shift climbs, Ctrl sinks, W/S fly forwards and backwards, A/D turn, Q/E slide sideways. The rotor has to spin up for a few seconds before it lifts off. Hitting a wall at speed or dropping onto the ground too fast brings it down. Press F to get out (with a parachute in the air).

**Tank:** W/S drive, A/D turn (on the spot when standing still). The turret and gun turn towards wherever you look, at their own pace. Left click fires a shell; reloading takes 2.5 seconds.

## The story: convicts and cops

In the start menu you pick a side. It counts online (up to 3 convicts against up to 3 cops) and in solo play too.

| | Convicts | Cops |
|---|---|---|
| Start | released at the front gate of Cubeburg Prison, west of the city, with $60 and their fists | on duty at the police station, next to a cruiser |
| Guns | whatever they can afford at Cubeburg Arms | Glock, pump shotgun, AR-15 |
| Look | balaclava and a shirt in their own colour | navy uniform, cap and badge |
| Job | make money through crime, spend it on guns, gear, cars and planes | answer the radio, arrest convicts, bring them to the booking bay |

**Convicts.** Punch people and take their wallets, then work your way up:

- **Mugging and hold-ups:** E robs a person with your gun out. To hold up a shop you need a gun: walk in, aim at the clerk and keep aiming.
- **Burglary:** houses have a front door. Hold E there to break in and grab what's inside ($80–420). The house alarm may go off (less often with a lock pick), or a neighbour may call it in. The same house is empty for a while afterwards.
- **Locked cars:** parked cars that aren't yours are locked. F starts picking the lock: a pin slides back and forth, and you press F each time it is in the green zone, three times in a row. Every hit makes the pin faster, and a miss can set off the car alarm (which brings the police). A lock pick from Cubeburg Arms makes the green zone bigger, needs only two hits and sets off fewer alarms. Once you're in, that car stays unlocked for you. **Sports cars are much harder:** a supercar or muscle car needs five hits (four with a lock pick) in a smaller green zone with a faster pin, and its alarm goes off at the very first slip, louder, longer and with more heat. The hypercar's lock is harder still.
- **Plate checks:** the police remember stolen cars. Drive one past a police officer or patrol car while nobody is looking for you and they start checking your plate (a bar shows how far they've got). They need about 3 seconds within 30 m with a clear view; if you get out of sight first, the check runs down again. If they finish, the car is reported stolen and they come after you. Cars you bought are never a problem.
- **Carjacking and car theft:** F next to a car with a driver throws them out, but only once it has (almost) stopped: a moving car's doors stay shut, so wait for a red light or a jam. Taking a parked car, a police cruiser, a plane or something off the dealer's lot gets reported.
- **Seen by a cop:** if a police officer or a passing cruiser sees you picking a lock or pulling someone out of their car, they come to arrest you. Officers who come for an arrest don't shoot: they run up and grab you, and if they hold on for a second and a half you're busted. Run, or fight back, but shooting at them (or 3 stars or more) turns it back into a gunfight.
- **Cubeburg Realty** (the estate agent, R on the map): the only place to buy a hideout. Stand inside and press 1 to 3.
- **Hideouts:** three places in the city are for sale, for convicts only, each furnished in its own style:
  - **The Shack** ($4,000, south-east edge): a rusty tin cabin with a porch, an old armchair, a mattress behind a curtain, a CRT TV and a camping kitchen. The yard has a chain-link fence, a car on blocks, tyres, oil drums, a washing line, a kennel and an outhouse.
  - **Downtown Loft** ($15,000): a brick warehouse with factory windows, a water tank and a fire escape. Inside: steel beams, a leather L-sofa facing a big TV, a kitchen island with bar stools, a pool table, a bar with a neon sign, a sleeping deck up a staircase, and turntables with speakers.
  - **Hillside Villa** ($45,000): a modern house with a glass front and a deep roof. A living room with an L-shaped sofa around the fireplace and a TV on a low cabinet, a dining room with a table for six under a chandelier, a bedroom and a kitchen. Out the back: a pool, loungers, umbrellas, a hot tub, a barbecue and palm trees. The details: a hipped tile roof with a chimney, a low stone garden wall with lamps on the gate posts, flower beds and a mailbox out front, windows on the sides and the back; a bookshelf full of books, a floor lamp and a striped rug in the living room; plates and glasses laid for six and a wine rack in the dining room; a dresser with a mirror and a red armchair with a reading lamp in the bedroom; a hob and range hood, wall cabinets, a sink under the window, pendant lights and two bar stools (you can sit on them) at the kitchen island; and out back a wooden deck, an outdoor dining table, a diving board, pool steps and underwater lights, a pink flamingo float, string lights over the pool, a lit barbecue, stepping stones and flower pots.

  Each hideout has a real front door that stays locked: nobody gets inside a place that hasn't been bought. Once it's yours the door swings open when you walk up to it (a friend right behind you can slip in too) and shuts after you; everyone else finds it locked. The sign by the door shows whether it's for sale. Each one is yours until you leave the game, even if you're busted, and online everyone sees whose it is. Inside, the heat comes off you much faster, and the stash sells four made-up drugs: **Green** ($40, heals you, slows you down a bit), **Rush** ($150, you run much faster), **Numb** ($250, bullets hurt half as much) and **Rainbow** ($400, the world melts and you jump like a cat). Each lasts under a minute and bends the screen in its own way. Four doses within two minutes is an overdose. Dying (or being busted) wears off whatever you're on at once: you wake up sober, with a clear screen and no doses counting towards an overdose.
- **Rusty's Auto** (S on the map), a run-down garage on the grass north of the city: drive a stolen car inside or onto the yard in front, stop, and press E. Rusty pays a small sum, no questions asked: about $350 for an everyday car, $500 for a police cruiser, $1,400 for a sports car, $3,600 for a hypercar, less if it's banged up. The car is gone and you're on foot with the cash. He doesn't take cars you bought.
- **Street dealers:** three drug dealers in purple hoodies stand on street corners (D on the map). They sell the same four drugs to convicts at one and a half times the hideout price, but a cop who sees the deal calls it in. A cop can bust a dealer with E for $250; a new one turns up later.
- **Cubeburg Aviation** (A on the map), just outside the airfield entrance: buy a **Trainer** ($18,000: gentle to fly, and it gets up to about 170 km/h), **Tourer** ($25,000), the faster **Sport** ($40,000), the **Stunt** ($32,000) or the **Twin** ($65,000). The Stunt is a red and white open-cockpit biplane with a round cowling, struts and bracing wires and a tail wheel: light and twitchy, it rolls about twice as fast as the others and flies slowly without stalling, but it can't take much damage. The Twin is a white and navy business plane with an engine and propeller on each wing, a row of cabin windows and a T-tail: the fastest propeller plane (about 200 km/h), steady and slow to roll, and it takes twice the hits to bring down. If you rent a hangar bay with room in it, the plane goes straight into your bay; otherwise it waits on one of the two stands on the apron behind the shop, facing the runway.
- **Private hangar** at the airfield, just inside the main entrance: rent a bay for $20,000 (anyone can); the planes you buy at Cubeburg Aviation then go straight into it. Your bay holds four planes. Inside, 1 rolls one out, 2 puts away the plane parked in there, and 3 picks which one rolls out next. Planes in your bay are safe when you're busted; planes left outside are gone.
- **Air base:** soldiers guard the gate. Walk in and they tell you to turn around; stay more than a few seconds, or come back in a stolen jet or tank, and they open fire. Put your hands up and they hold their fire. Cops are let through.
- **Cubeburg Arms** (two shops in town): Glock $250, sawed-off $900, rocket launcher $5,000, ammo boxes, body armour $350 (soaks up most of the damage until it is used up) and a lock pick $200. Stand inside and press 1 to 5.
- **Cubeburg Motors** (car dealer): five cars from $1,600 to $14,000, and a black **hypercar** for $48,000. E buys one, F steals it. A car you bought is yours: nobody calls the police when you get in. Planes are sold at Cubeburg Aviation (see below).
- **Heists:** big money, and the police hear about all of them.
  - **The bank vault:** Cubeburg Savings Bank (B on the map) is downtown. Point your gun at the teller: they open the vault, and the alarm always goes off (3 stars, and every cop gets the call). Get behind the counter, into the vault, and hold E to fill a bag at a time: five bags of $1,600, $8,000 in all. Leave and it's over; the vault is refilled ten minutes later.
  - **The armoured cash van:** every few minutes a grey-green cash van leaves on its rounds somewhere across town ($ on the map, wherever it is). It's armoured and locked: shoot it up, ram it or blow it up until the back doors give. The crew slams on the brakes, and six bags of $800 spill onto the road. Online, everybody sees the same van and the same bags: whoever grabs a bag first gets it.
  - **The dealers' stash:** B&A Warehousing (X on the map), a fenced yard north of the city with four armed guards. They leave you alone outside the fence but shoot once you're in the yard, start on the crates, or hurt one of them. Hold E for six seconds at the crates in the shed: the product is worth $5,000. A cop can raid it instead and seize it ($1,500 and merit). Either way the dealers need eight minutes to restock.
- **Harder police at 4 and 5 stars:** a police **helicopter** circles over you, high above the rooftops, with a marksman shooting from the door (shoot it down and the next one takes a while). **Roadblocks** go up on the road ahead of you: two patrol cars parked across the street with officers behind them, and at 5 stars a **spike strip** in front. Drive over the spikes and your tyres are shredded: the car is slow and wanders. Get another one.
- **Night and the police:** in the dark, officers have to be much closer to spot you and lose you sooner, so the heat dies down faster. Street lamps light the pavements; the police helicopter has a searchlight.
- **Your hideout's garage:** every hideout has a painted bay at the kerb out front with a GARAGE sign. Drive one of your cars there and press 1 to put it away (three fit), 2 to have it **resprayed and fixed up** for $200 (a new colour each time: it's no longer a stolen car, and if the police are after you but can't see you, they lose some interest), or 3 to 5 on foot to take a car out again. Cars in your garage are safe when you're busted.
- **Busted:** if the police arrest you, or kill you while chasing you, you lose your cash, guns, armour, lock pick and the cars you bought, and walk out of the prison gate again with nothing. Any other death sends you to the clinic, as before, with a 10% bill.
- **Giving up:** X puts your hands up. A cop can then cuff you; an AI police officer walks over and arrests you.

**Cops.** Patrol the city and listen to the radio:

- **Calls:** every gunshot, robbery, burglary or theft by a convict comes over the radio with its street corner ("Armed robbery, Oak Ave & 5th St"). A red beam of light marks the spot in the city and on the minimap, with the distance shown. Calls fade after a while or once you get there. When the crime was committed by a **real player** (not one of the city's AI crooks), the call says so loud and clear: a purple banner "REAL PLAYER: name", a purple beam, and "PLAYER name" over the spot.
- **Siren:** in a police car, Q switches the siren and the flashing lights on and off. Everyone online hears and sees it.
- **Arrests:** a convict who has put their hands up, or who is badly hurt, can be handcuffed: hold E next to them. They walk behind you. Next to a car, F puts them in the back seat. Drive them to the yellow **booking bay** behind the police station (a blue beam shows the way).
- **Real convicts are worth far more than AI crooks.** Every wanted convict has a bounty on their head that grows with their stars: $300 at one star, then $700, $1,200, $2,000 and $3,000 at five (cops see it on the convict's name tag; the convict sees it under their health). Booking one pays half their cash plus $1,000 plus the bounty, so a 3-star convict carrying $1,000 brings in $3,200. Shooting one pays half their cash, half the bounty and $100 ($1,700 for the same convict). An AI suspect pays $350.
- **Ranks:** every arrest earns merit: 3 for booking a real convict, 1 for one shot down, 1 for an AI suspect, a confession or a busted dealer, 2 for seizing the dealers' stash. Merit earns promotions: Officer, **Sergeant** (4), **Lieutenant** (10), **Captain** (20) and **Chief** (35). Your rank shows on the HUD and is kept on your computer between games.
- **The quartermaster:** a window on the front of the police station. Stand at the counter and press 1 to 5: **ammo** for your police guns ($80), **body armour** ($250, Sergeant), an **unmarked car** (black, no light bar, hidden lights in the grille, as fast as a sports car: $2,500, Lieutenant), a **SWAT van** (three times as tough as a cruiser: $4,000, Captain) and a **police helicopter** ($7,500, Chief; it waits on the helipad on the station roof). Cars wait in the lot.
- **City safety:** the meter at the bottom left. Crimes push it down (a bank job a lot), arrests and seizures push it up, and it creeps back up while things are quiet. Every minute the cops on duty share a bonus that grows with it: $800 at 90%, nothing below 50%. Online, the host keeps the one true number.
- **Short-handed:** joining the police online while convicts outnumber the cops pays a $1,000 signing bonus (the waiting room board says when it's on offer).
- **Interrogation:** a convict you book doesn't go straight back to the prison gate. They sit in the interrogation room at the jail for 40 seconds first. Press E at the booking bay to go in after them, then 1 to 4: **slap** them, shine the **desk lamp** in their face, play **loud music**, or **offer a deal** (only works once they're cracking). Each one wears down how long they hold out; the convict taps Space to hold out longer. If they talk before the time runs out, you get a bonus of $300 plus $150 per star they had. It's all slapstick, nobody gets hurt. This is why an arrest pays better than a kill. The exit sign takes you back to the station.
- **No convicts online?** The radio still sends you after AI suspects (muggings, shots fired, armed robberies). Point your gun at one and they usually give up. Cuff them and bring them in for $350, then question them for $150 more.

**Rules for both:** cops are never wanted, the AI police are on their side and they can't rob anyone. No friendly fire: teammates' bullets, rockets and cars can't hurt you (their explosions still break walls and wreck cars). Convicts' name tags show their wanted stars; cops' tags say POLICE.

**The guns:** fists do a little damage up close. The Glock fires as fast as you click. The shotguns fire a spread of pellets that hits hard up close and fades with distance; you rack the pump shotgun after each shot, and the sawed-off fires both barrels, then breaks open to reload. The AR-15 is fully automatic: hold the trigger and it keeps firing, about ten rounds a second, but the muzzle climbs and the spread opens up the longer you hold it, so short bursts are more accurate. The rocket launcher blows holes in buildings. The guns are low-poly models, and you see which one each player is holding.

## Playing online (up to 6 players)

The game has a start menu: pick **Convicts** or **Cops**, then **Play solo**, **Host an online game**, or **Join** a friend. If your team already has 3 players, you join the other team.

Online, everybody first lands in a **waiting room**. A board on the wall lists who is on which side. Walk onto the red floor to become a convict or the blue floor to become a cop (as long as there's room). When everyone is in, the host presses **Enter**: convicts appear at the prison gate, cops at the police station. Anyone who joins later goes straight to their starting point.

**Sharing a car:** walk up to a car (or small plane) a teammate is driving and press **F** to ride along in the passenger seat. Your name tag sits above theirs, and they're told you got in. From the passenger seat you aim with the mouse and shoot out of the window with whatever gun you have out (1 to 5 to switch; no punching from in there); your own car doesn't stop your bullets or rockets. The car shields you, but some of what hits it reaches you, and if it's wrecked you go down with it. **F** gets you out on the passenger side (with a parachute, if you're in the air). If the driver gets out, **E** slides you over to take the wheel. The driver has to stop to let you in, and you can only ride with your own team.

It is made for [Tailscale](https://tailscale.com), which puts your computers on one private network, so nobody has to open ports on their router:

1. Everybody installs Tailscale and signs in. The host shares their device with the others in the Tailscale admin page, or invites them to the same tailnet.
2. Everybody needs this game (this repository) and Godot 4.8.
3. The host clicks **Host an online game**. The menu and the top of the screen show the host's Tailscale address (100.x.y.z).
4. Friends type that address and click **Join**.

The first time you host, Windows asks whether Godot may use the network: allow it, or friends cannot connect. On the same Wi-Fi it also works without Tailscale, using the host's Wi-Fi address.

What is shared: every player (dressed for their team, with a name tag and a marker on the minimap), the cars, planes, jets and tanks they use (including where each tank's turret points), shots, rockets, explosions, all building damage, who owns which hideout, and the interrogation room. You can shoot and run over each other. The **traffic and the police are shared too**: everybody sees the same cars on the road, the police cars chasing a wanted player (sirens and all), the officers on foot after them and the police helicopter overhead, and anyone can shoot at them, steal them or get run over by them. Each computer drives the traffic and police around its own player; when a car drives off towards someone else, their computer takes it over. Pedestrians stay separate for each player, and so do money and wanted level (the police only chase the players who are wanted).

## What's in it

- **Day and night:** a day lasts 24 minutes (an hour a minute; the clock is above the minimap). The sun crosses the sky, evenings turn orange, and nights are dark blue with moonlight. At night the street lamps come on around you and your car's headlights light the road ahead. Online, everybody has the host's time.
- **Rain:** every few minutes it rains for a while. Half a minute before, blocky grey clouds start gathering high over the city and the sky turns grey; then come rain streaks around you (they stop at roofs and awnings), the sound of it and haze. The clouds drift with the wind, darken at night, and break up after the rain. They don't cover the maps. Wet roads hold the tyres less well: at the same speed a car turns about a third less before it slides. Online, everybody has the same weather.

- **The screen:** money and wanted stars top right (cops see ON DUTY), with messages under them as small cards: a green edge for money coming in, orange for money going out, red for the radio, and the same message twice in a row counts up (×2) instead of stacking. Bottom left, your status card: your side (and rank, for cops), the city safety meter, the bounty on you when you're wanted online, health (with its number), armour, and the gun in your hands or the car you're driving (speed, gear, rpm). Over the minimap: the street corner you're at and the time. Prompts at the bottom show the keys as little gold key caps ("F  get in"). Menus (shops, the garage, your hideout ...) open on the left with their keys marked the same way. Big moments (BUSTED, STASH STOLEN, ON DUTY) come up across the middle on a dark band: red for bad news, blue for police business, gold for the rest. Getting hurt turns the edges of the screen red.
- **Start menu:** your name, then pick Convicts or Cops (each with a line on what that means), then Play solo, Host online, or Join a friend by address.
- **Item bar:** along the bottom of the screen, one slot per gun you carry (a picture of the gun, its number key and the rounds left; the one in your hands is lit up), then your gear: body armour (with how much is left), the lock pick, and a cop's handcuffs.
- **Game menu (Esc):** resume, settings, the key list, back to the main menu (online, that leaves the game) or quit. Alone, the game pauses behind it. Settings: volume, mouse sensitivity, field of view, invert mouse up/down, full screen, shadows (turn them off for more speed) and a frames-per-second counter. They are remembered.
- **Driving:** cars steer a little more sharply and answer the wheel a bit faster than the traffic does. Thirteen parked cars wait at the curbs around town (eight everyday cars, five sports cars), the same ones for every player online.
- **Take a seat:** sit on any of the 400-odd benches in town (street benches look out at the street, park benches at the paths, plaza benches at the fountain), and on the chairs, stools and sofas in the hideouts; lie down on the beds and the villa's sun loungers. Press E next to one, and E, Space or a step to get up. Other players see you sitting or lying there.
- **Maps:** the minimap turns with you and shows the important places as lettered badges: gun shops (G), the car dealer (C), the estate agent (R), the plane shop (A), the hangar (H), the hideouts (P, gold when it's yours), drug dealers (D), the police station, clinic, prison and air base. Shops you can hold up are green dots, and convicts also see the houses they can break into. The places that matter most stay pinned to the edge when they're off the minimap. Press **M** for a map of the whole city with names, a legend, the other players and, for cops, the radio calls. Press **F1** for every key in the game.
- **Cubeburg Hills:** the countryside north of the city. A winding country road leaves town on Maple Ave through a gap in the north wall, swings round a big loop of S-bends, hairpins and long sweepers (about 1.5 km, with reflector posts along the edges), and comes back in on Willow Ave. Along the way: **Miller's Farm** (a red barn, a silo, the farmhouse, fields of crops and wheat, hay bales and a paddock of cows), **the old windmill** with its sails turning, **Duck Pond**, wooded clumps, blocky hills all round, and **Hilltop Ranch**, a white villa with a pool and a lime-green **hypercar** in the drive (locked, alarmed, and worth stealing). The big map now shows the countryside too.
- **Places:** Cubeburg Prison west of the city, with walls, watchtowers and a road into town. The police station with its car park and booking bay, the Cubeburg Motors car dealer, two Cubeburg Arms gun shops, and the clinic. Every street has a name, so the radio can tell cops where to go.
- **The city:** 12 by 12 blocks. Glass and office towers downtown (some step back as they rise, with spires, machine rooms and water tanks on the roofs), offices around them, houses with stepped roofs and lawns on the edges, and warehouses with chimneys in the south-east corner. Streets have lamps, traffic lights, crosswalks, benches, bins, hydrants and trees; there are parks with ponds and flower beds, and plazas with fountains.
- **Destructible city:** every building is made of half-metre voxels. Bullets chip small bites out of them, rockets blast holes, and fast cars smash through walls. Cut right through a building's base and everything above breaks off and falls.
- **Building physics:** damage the base on one side (most of a floor gone, or the weight above no longer resting over what is left) and the building leans towards the damage and topples over. As it comes down it smashes holes in whatever it hits, flattens anyone underneath, and if it ends up propped on a stump or on the building next door, its weight grinds through that too. Online, the host decides what breaks so everybody sees the same city.
- **Traffic and pedestrians:** cars keep to their lane, slow down for turns and stop at crosswalks while people are crossing. They queue behind moving cars, and they wait a moment behind a parked or wrecked car, rubble or someone standing in the road, then pull out and drive round it when nothing is coming the other way. People walk the sidewalks and run from gunfire.
- **Lamp posts** are solid. A bump bends one over and dents the car a little; above about 40 km/h it is knocked flat and the car carries on, slower. Lamp posts never wreck a car. A tank flattens any lamp post it drives into, even at a crawl, and explosions (tank shells, rockets, missiles) knock over the posts next to them.
- **Quick loading:** about 3 seconds from Play to the city on a mid-range laptop (it used to take 14). The start menu loads the game in the background while you pick a team; the buildings are meshed on all CPU cores at once; each kind of car is built once and copied after that; and shop interiors are written straight into one mesh each.
- **Dismemberment:** a bullet can take off the head, arm or leg it hits; explosions and fast cars tear several parts off. Parts tumble away with a spray of blood, and bodies leave a spreading pool. Shooting a body keeps pulling it apart.
- **Crime:** carjack drivers (F next to a car), mug people (E with a gun out), and hold up shops: walk inside, point your gun at the clerk behind the counter and keep it there. They put their hands up and throw bundles of cash at you. Look away for too long and they duck behind the counter. About half the time the clerk hits the alarm, which brings more heat. Shops pay more than people; the jewelry store and the payday-loan shop pay the most. The real money is in the bank vault (see Heists).
- **Cars:** sedans, hatchbacks, SUVs, pickups, police cars, two kinds of sports car (a wedge-shaped supercar with a rear wing and a long-hood muscle car), and the rare **hypercar**: very long and low, a bubble canopy with a roof scoop, big side pods, a tall swan-neck wing and full-width light bars. There are only two, one at Cubeburg Motors and one at Hilltop Ranch. One is parked next to you at the start, a few more around town, and some drive in traffic. Wheels spin and steer, bodies lean in corners and dip under braking, brake and reverse lights come on.
- **Driving:** each car has an engine with a torque curve and an automatic gearbox that shifts up and down by itself (it holds gears longer when you floor it and kicks down when you need power). Press S to brake; once stopped, keep holding S to reverse. Space is the handbrake, for sliding round corners. Roughly: a family car does 0–80 km/h in 11 s and tops out near 95 km/h, police cars do 0–80 km/h in 7 s, reach about 120 km/h and grip the road better than other everyday cars, sports cars do 0–80 in 4 s and reach about 145 km/h, and the hypercar (seven gears, all carbon fibre: a quarter lighter than other cars) does 0–80 in about 2.3 s, stops shorter and turns in sharper, tops 200 km/h, and gets knocked about more in a crash. The dashboard shows speed, gear and rpm.
- **Sound:** all sound effects are generated in code when the game starts (footsteps, gunshots, explosions, engines, tire screeches, crashes, police sirens, plane propellers, shop alarms, cash pickups). No audio files needed. Engines are built from individual cylinder firings (a four-cylinder for normal cars, a deep, burbly V8 for sports cars), recorded at a low and a high rpm and blended to follow the engine's rpm, so you hear every gear change. Engines start with a starter motor, sports cars pop and crackle when you shift or lift off.
- **Wanted level (0–5 stars):** police cars chase you, officers get out and shoot. Stay out of their sight to cool off.
- **Airfield** east of the city behind a fence, with an official main entrance on its access road (gatehouses, flags, a barrier and an arch sign) and the private hangar just inside. Small high-wing planes that can take off, crash, and fire rockets. The engine needs a moment to spool up; give it full throttle down the runway and pull up at about 90 km/h. The plane tops out around 160 km/h, climbing costs speed and diving gains it, and below about 70 km/h the wings stall and the nose drops (the HUD warns you). Bank to turn. Ailerons, elevator and rudder move with your controls, and the nav lights and strobes blink.
- **Air base** south of the city, past the gate at the end of the main southern street, where four armed soldiers stand guard: hangars, barracks, a control tower, fuel tanks, a radar and a long runway. Two **fighter jets** (one on the apron, one waiting at the west end of the runway) and two **tanks** by the gate. Taking one is a serious crime.
  - **Jet:** the turbine spools up over a few seconds. It lifts off at about 220 km/h after roughly 130 m of runway, reaches about 400 km/h on afterburner and can climb straight up. The gear tucks away in flight, and the exhaust glows orange on afterburner.
  - **Tank:** slow (about 40 km/h) but very hard to destroy. It drives straight through walls, shoves cars aside and runs people over. Its shells blow bigger holes than rockets. The tracks and wheels turn as it drives and the barrel recoils when it fires.
- If you die (and weren't busted) you wake up at the clinic and pay 10% of your cash as a medical bill.

## Project layout

```
main.tscn             entry scene (everything is built in code)
scripts/game.gd       global state: money, wanted level, explosions, effects
scripts/main.gd       world setup, spawning traffic/people/police
scripts/city.gd       city generator (districts, buildings, shops, parks, street decor, prison, police station, car dealer, waiting room, airfield, air base, the countryside)
scripts/story.gd      the story rules: waiting room, release from prison, radio calls, arrests, booking, burglary, buying guns and cars, lock picking, the air base guards
scripts/estate.gd     Cubeburg Realty, hideouts and their stash, the hideout garage, street dealers, Cubeburg Aviation, the private hangar
scripts/police.gd     the police career: ranks, the quartermaster, real-player rewards, city safety, the short-handed bonus
scripts/heists.gd     the armoured cash van and the dealers' stash (the bank vault is in store.gd)
scripts/manhunt.gd    4 and 5 stars: the police helicopter, roadblocks and spike strips
scripts/sky.gd        day and night, street lamps and headlights, rain
scripts/jail.gd       the interrogation room
scripts/humanoid.gd   blocky people, their walk cycle, and knocking off limbs
scripts/voxel_building.gd  destructible voxel buildings, and when they lose their footing
scripts/falling_chunk.gd   building pieces that break off, topple and fall
scripts/player.gd     on-foot player, shooting, robbing
scripts/weapons.gd    fists and guns: stats, prices and low-poly models
scripts/npc.gd        pedestrians, police officers and AI suspects
scripts/car.gd        cars: engine, gearbox, tyres, player, traffic AI and police AI
scripts/car_model.gd  how each kind of car looks (also used for plane parts)
scripts/plane.gd      airplanes
scripts/jet.gd        fighter jet (built on plane.gd)
scripts/tank.gd       tank
scripts/heli.gd       the police helicopter (flown by a cop, or by the AI police)
scripts/camera_rig.gd third-person / chase camera
scripts/hud.gd        HUD, minimap, big map (M), every key (F1), messages
scripts/ui_style.gd   the look shared by the HUD and the menus: colours, panels, buttons, key caps
scripts/map_icons.gd  landmark icons on the minimap and the big map
scripts/item_bar.gd   the item bar along the bottom: your guns (pictures of the real models), armour, lock pick, handcuffs
scripts/pause_menu.gd the Esc game menu and its settings
scripts/sfx.gd        sound effects synthesized in code, and playback
scripts/store.gd      walk-in shops and clerk hold-ups
scripts/net.gd        online play: hosting, joining, keeping players in sync
scripts/remote_player.gd  other players as seen on your screen
scripts/menu.gd       start menu (menu.tscn is the first scene)
tests/smoke.tscn      automated test that plays through the main features
tests/ui_test.tscn    screenshots of every screen: start menu, the HUD on foot and driving, messages, a menu, lock picking, the pause menu and settings, all keys, the map, a cop with a radio call, night (add  -- shots )
tests/round12.tscn    police ranks, the quartermaster and its vehicles, the helicopter, rewards, city safety, the bank vault, the cash van, the dealers' stash, roadblocks and spike strips, day and night, rain and clouds, the hideout garage, drugs wearing off at death, sports-car locks, the countryside, the villa's details, the Trainer, Stunt and Twin planes, aiming up at a helicopter (add  -- shots  for screenshots,  only=heists / manhunt / night / garage / drugs / locks / country / villa / planes / aim  for one part)
tests/round11.tscn    tanks and blasts knocking lamp posts over, moving cars can't be hijacked, locked hideout doors, parked cars, Rusty's Auto, the siren, "real player" radio calls, the item bar, the Esc menu and its settings
tests/story.tscn      a convict's career (add  -- cop  for a cop's shift: radio call, arrest, the drive to the station, booking, interrogation, busting a dealer, the AR-15)
tests/life.tscn       lock picking, a cop who sees it, the soldiers, the airfield fence, the estate agent, a hideout and its stash, a street dealer, the plane shop, the hangar, plane controls, the big map and key list, sitting and lying down, police plate checks
tests/perf.tscn       timing check: load time and the cost of explosions and collapses
tests/load_prof.tscn  where the loading time goes, step by step
tests/load_prof2.tscn the time from pressing Play in the start menu to the first picture
tests/military.tscn   building toppling, fighter jet and tank check
tests/teams.tscn      both teams' guns and rules, solo
tests/traffic.tscn    traffic giving way at crosswalks, passing obstacles, lamp posts
tests/drive.tscn      driving check: acceleration, gear changes, top speed, braking
tests/heist_test.gd   online test: the host's cash van shot open by a guest, the bags and the dealers' stash for both players, the host's time and weather
tests/ride_test.gd    online test: two convicts sharing a car (riding along, shooting out of the window, getting out and back in, sliding over to drive)
tests/share_test.gd   online test: shared traffic and police (each player sees the other's traffic, the police cars and officers after a wanted player, shooting one of them, traffic handed over when a player drives off)
tests/net_test.gd     online test: waiting room, start, a cop arresting and questioning a convict, lock picking, hideouts, host and up to 5 clients on one computer (commands at the top of the file)
```

Run the automated test from a terminal:

```
godot --headless --path . res://tests/smoke.tscn
```
