-- Energies of familiar real and imagined things, in joules, smallest first.
-- Each entry is {joules, text, kind}; kind is "real", "myth" (mythology and
-- folklore, public domain) or "fiction" (characters and works under
-- copyright, using fan or official estimates). text reads after "same as",
-- e.g. "a home-run baseball".
return {
	{ 1.0e-7, "a mosquito landing", "real" }, -- 2.5 mg settling at about 0.3 m/s
	{ 1.3e-7, "a drizzle drop hitting you", "real" }, -- 0.5 mm drop, 65 ug at 2 m/s
	{ 2.3e-7, "a gnat in flight", "real" }, -- 0.3 mg at 1.25 m/s
	{ 3.7e-7, "a falling feather", "real" }, -- 3 mg at 0.5 m/s
	{ 5.0e-7, "a fruit fly in flight", "real" }, -- 0.25 mg at 2 m/s
	{ 7.2e-7, "a pixie's wingbeat", "myth" }, -- Cornish pixie, wings of about 1 mg at 1.2 m/s
	{ 8.1e-7, "a flea's jump", "real" }, -- 0.45 mg at 1.9 m/s
	{ 1.5e-6, "a snowflake landing", "real" }, -- 3 mg at 1 m/s
	{ 2.8e-6, "a mosquito in flight", "real" }, -- 2.5 mg at 1.5 m/s
	{ 4.9e-6, "a grain of rice dropped 2 cm", "real" }, -- 25 mg, m g h
	{ 1.0e-5, "a ladybug in flight", "real" }, -- 20 mg at 1 m/s
	{ 1.7e-5, "a windblown grain of sand", "real" }, -- 1 mm quartz grain, 1.4 mg at 5 m/s
	{ 2.4e-5, "a housefly in flight", "real" }, -- 12 mg at 2 m/s
	{ 4.6e-5, "a sesame seed falling off a bun", "real" }, -- 3.6 mg falling 1.3 m
	{ 8.8e-5, "a raindrop", "real" }, -- 2 mm drop, 4.2 mg at 6.5 m/s
	{ 1.5e-4, "a cricket's hop", "real" }, -- 0.3 g at 1 m/s
	{ 3.1e-4, "a tossed grain of wedding rice", "real" }, -- 25 mg at 5 m/s
	{ 7.8e-4, "a sugar cube dropped into tea", "real" }, -- 4 g falling 2 cm
	{ 1.35e-3, "a grasshopper's jump", "real" }, -- 0.3 g at 3 m/s
	{ 1.6e-3, "a monarch butterfly", "real" }, -- 0.5 g at 2.5 m/s
	{ 2.4e-3, "a keystroke", "real" }, -- 0.6 N over 4 mm of key travel
	{ 4.1e-3, "a pea-sized hailstone", "real" }, -- 6 mm, 0.1 g at 9 m/s
	{ 7.4e-3, "the tooth fairy's coin", "myth" }, -- a 2.5 g coin set down from 30 cm
	{ 9.8e-3, "a paperclip falling a meter", "real" }, -- 1 g, m g h
	{ 2.0e-2, "a dragonfly in flight", "real" }, -- 0.4 g at 10 m/s
	{ 4.9e-2, "a coin falling a meter", "real" }, -- 5 g, m g h
	{ 6.3e-2, "a paper airplane", "real" }, -- 5 g at 5 m/s
	{ 9.2e-2, "a golf ball rolling on the green", "real" }, -- 45.9 g at 2 m/s
	{ 2.0e-1, "a foam dart", "real" }, -- 1 g at 20 m/s
	{ 2.9e-1, "a hummingbird", "real" }, -- 4 g at 12 m/s
	{ 5.4e-1, "a thrown dart", "real" }, -- 22 g at 7 m/s
	{ 6.9e-1, "a sparrow in flight", "real" }, -- 28 g at 7 m/s
	{ 8.1e-1, "an airsoft pellet", "real" }, -- 0.2 g at 90 m/s
	{ 8.4e-1, "a ping-pong smash", "real" }, -- 2.7 g at 25 m/s
	{ 9.8e-1, "an apple falling a meter", "real" }, -- 100 g, m g h
	{ 1.75, "a BB gun pellet", "real" }, -- 0.35 g at 100 m/s
	{ 2.25, "an arrow from Cupid", "myth" }, -- a 5 g toy-sized arrow at 30 m/s
	{ 2.35, "a phone dropped from your pocket", "real" }, -- 200 g falling 1.2 m
	{ 5.4, "a hockey puck pass", "real" }, -- 170 g at 8 m/s
	{ 7.5, "a thrown snowball", "real" }, -- 150 g at 10 m/s
	{ 1.3e1, "a paintball", "real" }, -- 3.2 g at 90 m/s
	{ 1.7e1, "a frisbee throw", "real" }, -- 175 g at 14 m/s
	{ 2.0e1, "a badminton smash", "real" }, -- 5 g at 90 m/s
	{ 2.4e1, "a running toddler", "real" }, -- 12 kg at 2 m/s
	{ 3.0e1, "a squash drive", "real" }, -- 24 g at 50 m/s
	{ 3.1e1, "a basketball pass", "real" }, -- 620 g at 10 m/s
	{ 3.2e1, "a cat's pounce", "real" }, -- 4 kg at 4 m/s
	{ 4.5e1, "the stone from David's sling", "myth" }, -- 100 g stone at 30 m/s
	{ 5.7e1, "a pigeon in flight", "real" }, -- 0.35 kg at 18 m/s
	{ 6.25e1, "the bolt of William Tell", "myth" }, -- 50 g bolt at 50 m/s, the apple shot
	{ 6.9e1, "a person walking", "real" }, -- 70 kg at 1.4 m/s
	{ 9.1e1, "a longbow arrow", "real" }, -- 60 g at 55 m/s
	{ 9.8e1, "a tennis serve", "real" }, -- 58 g at 58 m/s
	{ 1.08e2, "an arrow from Robin Hood", "myth" }, -- 60 g at 60 m/s
	{ 1.12e2, "a golf drive", "real" }, -- 45.9 g at 70 m/s
	{ 1.21e2, "a volleyball spike", "real" }, -- 270 g at 30 m/s
	{ 1.25e2, "a compound bow arrow", "real" }, -- 25 g at 100 m/s
	{ 1.28e2, "a fast cricket delivery", "real" }, -- 160 g at 40 m/s
	{ 1.42e2, "a .22 rifle bullet", "real" }, -- 2.6 g at 330 m/s
	{ 1.6e2, "a home-run baseball", "real" }, -- 145 g at 47 m/s
	{ 1.72e2, "a hockey slapshot", "real" }, -- 170 g at 45 m/s
	{ 1.94e2, "a penalty kick", "real" }, -- 430 g at 30 m/s
	{ 2.0e2, "a running child", "real" }, -- 25 kg at 4 m/s
	{ 2.24e2, "a bowling ball strike", "real" }, -- 7 kg at 8 m/s
	{ 3.15e2, "a jogger", "real" }, -- 70 kg at 3 m/s
	{ 3.4e2, "the hare racing the tortoise", "myth" }, -- Aesop, 3 kg at 15 m/s
	{ 4.0e2, "a heavyweight boxer's punch", "real" }, -- published punch energies range 100 to 400+ J
	{ 4.9e2, "the great fall of Humpty Dumpty", "myth" }, -- a 25 kg egg off a 2 m wall
	{ 5.18e2, "a 9 mm pistol bullet", "real" }, -- 8 g at 360 m/s
	{ 6.4e2, "a medieval knight's lance hit", "real" }, -- about 20 kg of horse and rider mass behind the tip at 8 m/s, estimated
	{ 9.87e2, "a .357 Magnum bullet", "real" }, -- 10.2 g at 440 m/s
	{ 1.0e3, "the hammer of John Henry", "myth" }, -- 9 kg hammer at 15 m/s
	{ 1.1e3, "a burning match", "real" }, -- about 0.07 g of wood at 16 kJ/g
	{ 1.5e3, "a running dog", "real" }, -- 30 kg at 10 m/s
	{ 1.6e3, "the spear throw of Achilles", "myth" }, -- 2 kg spear at 40 m/s
	{ 1.77e3, "a 5.56 mm rifle bullet", "real" }, -- 4 g at 940 m/s
	{ 2.02e3, "an AK-47 bullet", "real" }, -- 7.9 g at 715 m/s
	{ 2.5e3, "a punch from Captain America", "fiction" }, -- peak human punch, fan estimate
	{ 3.5e3, "a .308 hunting bullet", "real" }, -- 9.7 g at 850 m/s
	{ 4.0e3, "a racing cyclist", "real" }, -- 80 kg at 10 m/s
	{ 4.18e3, "one food Calorie", "real" }, -- 1 kcal
	{ 4.4e3, "a Super Mario jump", "fiction" }, -- Mario, 89 kg, rising 5 m
	{ 6.75e3, "a throw of Captain America's shield", "fiction" }, -- 5.4 kg vibranium at 50 m/s
	{ 7.23e3, "a sprinting Usain Bolt", "real" }, -- 94 kg at 12.4 m/s
	{ 9.0e3, "the club swing of Heracles", "myth" }, -- 20 kg club at 30 m/s
	{ 1.2e4, "a Hadouken", "fiction" }, -- Street Fighter, fan estimate
	{ 1.25e4, "the pumpkin coach of Cinderella", "myth" }, -- 1 t coach at 5 m/s
	{ 1.35e4, "an AA battery", "real" }, -- 1.5 V at 2.5 Ah
	{ 1.4e4, "a climb up Rapunzel's hair", "myth" }, -- 70 kg prince up a 20 m tower
	{ 1.7e4, "a .50 caliber bullet", "real" }, -- 42 g at 900 m/s
	{ 2.0e4, "the Big Bad Wolf's huff and puff", "myth" }, -- a gale of 25 m/s on a straw house for a few seconds
	{ 2.1e4, "a sprinting cheetah", "real" }, -- 50 kg at 29 m/s
	{ 2.9e4, "a skydiver at terminal speed", "real" }, -- 80 kg at 27 m/s
	{ 3.0e4, "a Thunderbolt from Pikachu", "fiction" }, -- fan estimate from the Pokedex volt claims
	{ 5.4e4, "a phone battery", "real" }, -- 15 Wh
	{ 8.1e4, "a galloping racehorse", "real" }, -- 500 kg at 18 m/s
	{ 1.0e5, "a boulder hurled by a troll", "myth" }, -- 500 kg at 20 m/s
	{ 1.1e5, "a motorcycle on the highway", "real" }, -- 250 kg at 30 m/s
	{ 1.45e5, "a car in town", "real" }, -- 1500 kg at 50 km/h
	{ 1.9e5, "a charging elephant", "real" }, -- 6 t at 8 m/s
	{ 2.59e5, "a charging rhino", "real" }, -- 2.3 t at 15 m/s
	{ 2.7e5, "the winged horse Pegasus", "myth" }, -- 600 kg at 30 m/s
	{ 2.9e5, "a candle burning for an hour", "real" }, -- about 80 W of flame
	{ 3.5e5, "the winged sandals of Hermes", "myth" }, -- 70 kg god at 100 m/s
	{ 5.6e5, "a hunting orca", "real" }, -- 5 t at 15 m/s
	{ 5.8e5, "a car on the highway", "real" }, -- 1500 kg at 100 km/h
	{ 6.0e5, "a Falcon Punch", "fiction" }, -- F-Zero and Smash, fan estimate
	{ 6.25e5, "a diving griffin", "myth" }, -- 500 kg at 50 m/s
	{ 7.5e5, "a hand grenade", "real" }, -- about 180 g TNT equivalent
	{ 8.1e5, "the eight-legged horse Sleipnir", "myth" }, -- 800 kg at 45 m/s
	{ 9.8e5, "the boulder of Sisyphus", "myth" }, -- 1 t rolled up a 100 m hill each day
	{ 1.0e6, "a stick of dynamite", "real" }, -- about 1 MJ per stick
	{ 1.2e6, "a Chidori", "fiction" }, -- Naruto, punching through a boulder, fan estimate
	{ 1.5e6, "a Kamehameha from kid Goku", "fiction" }, -- Dragon Ball, wrecking a car, fan estimate
	{ 1.9e6, "a swimming blue whale", "real" }, -- 150 t at 5 m/s
	{ 2.06e6, "a running Sonic the Hedgehog", "fiction" }, -- 35 kg at 343 m/s
	{ 2.25e6, "a dragon in flight", "myth" }, -- 5 t at 30 m/s
	{ 2.6e6, "a Rasengan", "fiction" }, -- Naruto, tree-shredding orb, fan estimate
	{ 3.24e6, "a Formula 1 car flat out", "real" }, -- 800 kg at 90 m/s
	{ 3.5e6, "a repulsor blast from Iron Man", "fiction" }, -- fan estimate
	{ 3.6e6, "a kilowatt-hour", "real" }, -- 1 kWh
	{ 4.18e6, "a kilogram of TNT", "real" }, -- 4.184 MJ/kg
	{ 6.5e6, "a tank's armor-piercing round", "real" }, -- 4.5 kg dart at 1700 m/s
	{ 8.4e6, "a day's food for an adult", "real" }, -- 2000 kcal
	{ 1.3e7, "a semi truck on the highway", "real" }, -- 36 t at 27 m/s
	{ 2.3e7, "a kilogram of chocolate", "real" }, -- about 5400 kcal/kg
	{ 3.2e7, "a naval railgun shot", "real" }, -- US Navy 32 MJ muzzle energy demonstration
	{ 3.4e7, "a liter of gasoline", "real" }, -- 34 MJ/L
	{ 4.0e7, "the staff of Sun Wukong", "myth" }, -- 13,500 jin (8.1 t) swung at 100 m/s
	{ 7.2e7, "the train Spider-Man stopped", "fiction" }, -- Spider-Man 2, about 160 t at 30 m/s
	{ 9.8e7, "a giant falling from a beanstalk", "myth" }, -- 5 t from 2 km, no air drag
	{ 1.3e8, "the temple Samson pulled down", "myth" }, -- 2.2e6 kg of roof and crowd falling 6 m
	{ 1.5e8, "a lightsaber through a blast door", "fiction" }, -- melting through a blast door, fan estimate
	{ 2.7e8, "a full electric car battery", "real" }, -- 75 kWh
	{ 3.56e8, "a battleship's 16-inch shell", "real" }, -- 1225 kg at 762 m/s
	{ 7.8e8, "the walls of Jericho falling", "myth" }, -- 4e7 kg of stone dropping 2 m
	{ 9.6e8, "an airliner at takeoff", "real" }, -- 300 t at 80 m/s
	{ 1.0e9, "a lightning bolt", "real" }, -- typical 1 GJ per flash
	{ 1.7e9, "a full tank of gasoline", "real" }, -- 50 L at 34 MJ/L
	{ 2.0e9, "a magnitude 3 earthquake", "real" }, -- log10 E = 1.5 M + 4.8
	{ 2.4e9, "a bullet train at full speed", "real" }, -- 700 t at 300 km/h
	{ 3.1e9, "a freight train", "real" }, -- 10,000 t at 25 m/s
	{ 3.5e9, "the Titanic hitting the iceberg", "real" }, -- 52,310 t at 11.6 m/s
	{ 4.18e9, "a ton of TNT", "real" }, -- 4.184 GJ
	{ 5.0e9, "a dragon's fire breath", "myth" }, -- about 1.2 t of TNT in flame, a village street
	{ 8.4e9, "the Oklahoma City truck bomb", "real" }, -- about 2 t TNT equivalent
	{ 9.8e9, "the beanstalk Jack climbed", "myth" }, -- 1e6 kg of stalk grown an average 1 km up
	{ 1.05e10, "heating an Olympic pool by 1 C", "real" }, -- 2500 t of water at 4184 J/kg K
	{ 1.13e10, "an aircraft carrier at full steam", "real" }, -- 100,000 t at 15 m/s
	{ 1.25e10, "a jumbo jet at cruise", "real" }, -- 400 t at 250 m/s
	{ 3.1e10, "the cow that jumped over the Moon", "myth" }, -- 500 kg cow to lunar distance, 6.2e7 J/kg
	{ 3.3e10, "the Concorde at cruise", "real" }, -- 185 t at 600 m/s
	{ 3.8e10, "a home's yearly electricity", "real" }, -- 10,500 kWh
	{ 4.6e10, "the MOAB bomb", "real" }, -- 11 t TNT equivalent
	{ 6.3e10, "a magnitude 4 earthquake", "real" }, -- log10 E = 1.5 M + 4.8
	{ 1.0e11, "a punch from the Hulk", "fiction" }, -- MCU feats, fan estimate
	{ 2.0e11, "the evil eye of Balor", "myth" }, -- withers an army in the field, about 50 t of TNT
	{ 3.0e11, "the fire Smaug rained on Lake-town", "fiction" }, -- The Hobbit, fan estimate
	{ 3.5e11, "a magnitude 4.5 earthquake", "real" }, -- log10 E = 1.5 M + 4.8
	{ 4.0e11, "the Thunderbird's wingbeat", "myth" }, -- each wingbeat a thunderclap, about 400 lightning bolts
	{ 6.4e11, "the tornado Pecos Bill rode", "myth" }, -- tall tale, 2e8 kg of air at 80 m/s
	{ 2.0e12, "a magnitude 5 earthquake", "real" }, -- log10 E = 1.5 M + 4.8
	{ 2.5e12, "the Hindenburg's hydrogen", "real" }, -- 200,000 m3 at 12.7 MJ/m3
	{ 3.0e12, "a space shuttle in orbit", "real" }, -- 100 t orbiter at 7.8 km/s
	{ 4.18e12, "a one-kiloton bomb", "real" }, -- 1 kt TNT
	{ 4.6e12, "the Beirut port explosion", "real" }, -- about 1.1 kt TNT equivalent
	{ 6.2e12, "a jumbo jet's full fuel load", "real" }, -- 180,000 L of kerosene at 34.7 MJ/L
	{ 1.2e13, "the Halifax explosion", "real" }, -- 2.9 kt TNT equivalent
	{ 1.23e13, "the space station in orbit", "real" }, -- 420 t at 7.66 km/s
	{ 1.5e13, "a Colossal Titan transforming", "fiction" }, -- Attack on Titan, fan estimate about 3.6 kt
	{ 6.3e13, "the Hiroshima bomb", "real" }, -- 15 kt
	{ 6.4e13, "a magnitude 6 earthquake", "real" }, -- log10 E = 1.5 M + 4.8
	{ 8.8e13, "the Nagasaki bomb", "real" }, -- 21 kt
	{ 9.8e13, "the Tower of Babel collapsing", "myth" }, -- 1e10 kg tower falling an average 1 km
	{ 1.04e14, "the Trinity test", "real" }, -- 24.8 kt
	{ 2.0e14, "the parting of the Red Sea", "myth" }, -- 2e12 kg of water held 10 m high
	{ 3.5e14, "a magnitude 6.5 earthquake", "real" }, -- log10 E = 1.5 M + 4.8
	{ 5.0e14, "an atomic breath from Godzilla", "fiction" }, -- fan estimate
	{ 9.8e14, "the lifting of Govardhan Hill", "myth" }, -- 1e12 kg hill raised 100 m
	{ 1.0e15, "a thunderstorm", "real" }, -- typical storm, about 1 PJ of latent heat
	{ 2.0e15, "a magnitude 7 earthquake", "real" }, -- log10 E = 1.5 M + 4.8
	{ 2.1e15, "the Chelyabinsk meteor", "real" }, -- about 500 kt
	{ 3.0e15, "a Tailed Beast Bomb", "fiction" }, -- Naruto, fan estimate
	{ 4.2e15, "a hammer blow from Thor", "myth" }, -- 1 Mt, shattering the stone head of Hrungnir
	{ 1.6e16, "the meteor Madara dropped", "fiction" }, -- Naruto, fan kinetic energy estimate
	{ 2.0e16, "a Spirit Bomb thrown at Vegeta", "fiction" }, -- Dragon Ball Z Saiyan saga, fan estimate
	{ 4.2e16, "the fire on Sodom and Gomorrah", "myth" }, -- about 10 Mt, a city-razing airburst
	{ 4.4e16, "the Ivy Mike H-bomb test", "real" }, -- 10.4 Mt
	{ 4.5e16, "the 1906 San Francisco quake", "real" }, -- M 7.9
	{ 5.0e16, "the Tunguska event", "real" }, -- about 12 Mt
	{ 6.3e16, "the Castle Bravo H-bomb", "real" }, -- 15 Mt
	{ 1.0e17, "the Mount St. Helens eruption", "real" }, -- about 24 Mt thermal energy
	{ 1.3e17, "a hurricane's winds for a day", "real" }, -- about 1.5 TW of wind dissipation
	{ 1.74e17, "a second of sunlight on Earth", "real" }, -- 1361 W/m2 on Earth's disk
	{ 2.1e17, "the Tsar Bomba", "real" }, -- 50 Mt
	{ 2.7e17, "a photon torpedo at full yield", "fiction" }, -- Star Trek technical manual, 1.5 kg antimatter with 1.5 kg matter
	{ 3.5e17, "an earthquake from Poseidon", "myth" }, -- M 8.5 by log10 E = 1.5 M + 4.8
	{ 4.2e17, "a Brahmastra", "myth" }, -- Mahabharata weapon, often likened to 100 Mt
	{ 8.4e17, "the Krakatoa eruption", "real" }, -- about 200 Mt
	{ 1.0e18, "the mountain Hanuman carried", "myth" }, -- 1e13 kg lifted 10 km and flown to Lanka
	{ 2.0e18, "the 2011 Tohoku earthquake", "real" }, -- M 9.0 radiated energy
	{ 2.6e18, "a thunderbolt of Zeus", "myth" }, -- boils a cubic km of sea, as in the Titanomachy
	{ 2.8e18, "the 2004 Indian Ocean earthquake", "real" }, -- M 9.1 by log10 E = 1.5 M + 4.8
	{ 3.0e18, "a quake from Whitebeard", "fiction" }, -- One Piece, fan estimate
	{ 4.6e18, "the US nuclear arsenal", "real" }, -- about 1,100 Mt, estimated
	{ 4.7e18, "the hurling of Mount Etna", "myth" }, -- Zeus pins Typhon, 9.5e14 kg at 100 m/s
	{ 6.0e18, "the rampage of Sekhmet", "myth" }, -- nearly ends humankind, about 1,400 Mt
	{ 1.0e19, "every nuclear weapon on Earth", "real" }, -- about 2,400 Mt, estimated
	{ 1.1e19, "the 1960 Chile earthquake", "real" }, -- M 9.5
	{ 1.44e19, "a year of US electricity", "real" }, -- about 4,000 TWh
	{ 2.2e19, "a Serious Punch from Saitama", "fiction" }, -- One Punch Man, fan estimate from clearing the sky of clouds
	{ 2.9e19, "the vajra of Indra", "myth" }, -- frees the rivers held by Vritra, 3e15 kg falling 1 km
	{ 3.8e19, "an infinite mass punch from the Flash", "fiction" }, -- 70 kg at gamma 7, (gamma - 1) m c^2
	{ 5.2e19, "a hurricane's heat in a day", "real" }, -- about 600 TW latent heat release
	{ 1.4e20, "the Tambora eruption", "real" }, -- 1815, estimates around 1e20 J
	{ 1.9e20, "the continent Superman lifted", "fiction" }, -- Superman Returns, 3e12 kg raised to orbit
	{ 2.0e20, "the churning of the cosmic ocean", "myth" }, -- Mount Mandara, 1e15 kg spun at 1 rad/s
	{ 3.0e20, "the wolf Fenrir breaking free", "myth" }, -- quakes in all nine worlds, M 9.7 in each
	{ 4.0e20, "the Rumbling", "fiction" }, -- Attack on Titan, millions of Colossal Titans marching, fan estimate
	{ 6.0e20, "a year of world energy use", "real" }, -- about 600 EJ
	{ 1.0e21, "a Yellowstone supereruption", "real" }, -- 2.1 Ma eruption, about 2500 km3, estimated
	{ 1.2e21, "the World Serpent rising", "myth" }, -- Jormungandr floods the land, 1e18 kg of sea lifted 100 m
	{ 1.5e21, "a year of Earth's inner heat", "real" }, -- 47 TW geothermal flow
	{ 3.9e21, "an hour of sunlight on Earth", "real" }, -- 1.74e17 W for 3600 s
	{ 4.1e21, "a year of photosynthesis", "real" }, -- about 130 TW captured by plants
	{ 1.04e22, "all the world's oil reserves", "real" }, -- 1.7 trillion barrels at 6.1 GJ
	{ 1.3e22, "the sinking of Atlantis", "myth" }, -- 2.7e18 kg of island sinking 500 m
	{ 1.5e22, "a day of sunlight on Earth", "real" }, -- 1.74e17 W for 86,400 s
	{ 2.5e22, "a comet fragment hitting Jupiter", "real" }, -- Shoemaker-Levy 9 fragment G, about 6 million Mt
	{ 4.0e22, "the island Maui fished up", "myth" }, -- North Island of New Zealand, 1e18 kg raised 4 km
	{ 1.05e23, "a week of sunlight on Earth", "real" }, -- 1.74e17 W for 7 days
	{ 3.0e23, "the spear that stirred up Japan", "myth" }, -- Izanagi, 1e19 kg of islands raised 3 km
	{ 4.2e23, "the dinosaur-killing asteroid", "real" }, -- Chicxulub, about 100 million Mt
	{ 5.9e23, "the flood of Deucalion", "myth" }, -- Greece under 2 km of rain, 2.6e17 kg condensed
	{ 1.0e24, "the crash of the sun chariot", "myth" }, -- scorching Africa to desert, two months of sunlight
	{ 2.0e24, "giants hurling islands at Olympus", "myth" }, -- Gigantomachy, 1e17 kg islands at 6 km/s
	{ 5.5e24, "a year of sunlight on Earth", "real" }, -- 1.74e17 W for one year
	{ 7.4e24, "a 30 km asteroid strike", "real" }, -- 3.7e16 kg at 20 km/s
	{ 8.0e24, "the hurricane ending the Second Sun", "myth" }, -- Aztec age destroyed by wind, sixty years of hurricanes
	{ 1.0e25, "a big coronal mass ejection", "real" }, -- largest CMEs carry about 1e25 J
	{ 1.5e25, "the fire rain ending the Third Sun", "myth" }, -- Aztec age destroyed by fire from the sky
	{ 4.0e25, "the flood ending the Fourth Sun", "myth" }, -- Aztec age drowned, a world flood of 1.8e19 kg of rain
	{ 6.0e25, "the biggest solar flare seen", "real" }, -- largest X-class flares, about 6e25 J
	{ 1.5e26, "the eye of Ra scorching the sky", "myth" }, -- the Sun's eye loosed for a third of a second
	{ 2.7e26, "a 100 km asteroid strike", "real" }, -- 1.4e18 kg at 20 km/s
	{ 3.83e26, "the Sun shining for a second", "real" }, -- solar luminosity
	{ 6.0e26, "the god who became the Fifth Sun", "myth" }, -- Nanahuatzin lights a new Sun, its first 1.5 s
	{ 3.6e27, "the Titanomachy", "myth" }, -- every ocean boiled, 1.4e21 kg at 2.6 MJ/kg
	{ 3.8e27, "the Sun shining for ten seconds", "real" }, -- 3.83e26 W for 10 s
	{ 5.0e27, "a superflare on a Sun-like star", "real" }, -- Kepler superflares span about 1e26 to 1e29 J
	{ 1.1e28, "the flood of Noah", "myth" }, -- 4.5e21 kg of rain over the mountains, latent heat 2.26 MJ/kg
	{ 2.3e28, "the Sun shining for a minute", "real" }, -- 3.83e26 W for 60 s
	{ 3.6e28, "the fire of Surtr at Ragnarok", "myth" }, -- melting Earth's crust, 2.6e22 kg at 1.4 MJ/kg
	{ 3.8e28, "the Moon's orbital motion", "real" }, -- 7.35e22 kg at 1.02 km/s
	{ 5.2e28, "the asteroid Vesta hitting Earth", "real" }, -- 2.6e20 kg at 20 km/s
	{ 7.0e28, "the asteroid from Armageddon", "fiction" }, -- the film's Texas-sized rock, 1.4e21 kg at 10 km/s
	{ 1.24e29, "the Moon's gravitational binding", "real" }, -- 3 G M^2 / 5 R
	{ 1.3e29, "the Kamehameha that broke the Moon", "fiction" }, -- Dragon Ball, Master Roshi, about the Moon's binding energy
	{ 1.9e29, "the dwarf planet Ceres hitting Earth", "real" }, -- 9.4e20 kg at 20 km/s
	{ 2.14e29, "the spin of the Earth", "real" }, -- rotational kinetic energy
	{ 4.3e29, "the Earth spun backwards by Superman", "fiction" }, -- Superman (1978), stopping and reversing Earth's spin
	{ 1.4e30, "the Sun shining for an hour", "real" }, -- 3.83e26 W for 3600 s
	{ 2.0e30, "the moon shower Thanos hurled", "fiction" }, -- Avengers: Infinity War, fan estimate
	{ 4.9e30, "the gravitational binding of Mars", "real" }, -- 3 G M^2 / 5 R
	{ 1.0e31, "the Moon-forming impact", "real" }, -- Theia collision, order of magnitude
	{ 1.7e31, "the serpent Apep swallowing the Sun", "myth" }, -- a night without sunlight, 12 hours of solar output
	{ 3.3e31, "the Sun shining for a day", "real" }, -- 3.83e26 W for 86,400 s
	{ 8.0e31, "the explosion of planet Krypton", "fiction" }, -- a planet larger than Earth unbound, fan estimate
	{ 1.5e32, "the splitting of heaven and earth", "myth" }, -- pushing the sky 20,000 km up from the Earth
	{ 2.0e32, "the Collapsing Star Roaring Cannon", "fiction" }, -- One Punch Man, Boros's planet-busting claim
	{ 2.2e32, "the Death Star firing on Alderaan", "fiction" }, -- Star Wars, Alderaan's binding energy
	{ 2.24e32, "the gravitational binding of Earth", "real" }, -- 3 G M^2 / 5 R
	{ 2.5e32, "the destruction of planet Vegeta", "fiction" }, -- Dragon Ball Z, Frieza unbinds a planet
	{ 3.0e32, "a Kamehameha from Goku on Namek", "fiction" }, -- Frieza saga, Namek-busting fight, fan estimate
	{ 4.4e32, "the slaying of Tiamat", "myth" }, -- Marduk makes heaven and earth from her body, two Earths of binding
	{ 5.0e32, "the whole of Ragnarok", "myth" }, -- Midgard unbound and the heavens burned
	{ 1.0e33, "the Sun shining for a month", "real" }, -- 3.83e26 W for 30 days
	{ 1.2e33, "the world made from Ymir's body", "myth" }, -- Odin and his brothers shape five Earth-sized lands
	{ 2.0e33, "the world tree Yggdrasil", "myth" }, -- nine worlds, each about Earth's binding energy
	{ 2.65e33, "the orbit of the Earth", "real" }, -- 5.97e24 kg at 29.8 km/s
	{ 1.0e34, "a Super Saiyan's Kamehameha", "fiction" }, -- end of the Frieza saga, fan estimate
	{ 1.2e34, "the Sun shining for a year", "real" }, -- 3.83e26 W for one year
	{ 4.0e34, "the hatching of Phanes", "myth" }, -- Orphic egg yields Earth and sky, a Sun-year of light
	{ 1.2e35, "the Sun shining for a decade", "real" }, -- 3.83e26 W for 10 years
	{ 1.3e35, "the sky Tane lifted off the earth", "myth" }, -- Maori, a Jupiter-mass sky father lifted off the Earth
	{ 1.6e35, "the orbit of Jupiter", "real" }, -- 1.9e27 kg at 13.1 km/s
	{ 5.0e35, "the father-son Kamehameha", "fiction" }, -- Dragon Ball Z Cell saga, fan estimate
	{ 1.2e36, "the Sun shining for a century", "real" }, -- 3.83e26 W for 100 years
	{ 3.0e36, "the Kamehameha Cell aimed at Earth", "fiction" }, -- Dragon Ball Z, claimed to erase the solar system; the planets' binding is about 4e36 J
	{ 3.2e36, "the gravitational binding of Jupiter", "real" }, -- 3 G M^2 / 5 R
	{ 6.0e36, "the Sudarshana Chakra of Vishnu", "myth" }, -- the disc that hews planets, every planet's binding with room to spare
	{ 1.2e37, "the Sun shining for a millennium", "real" }, -- 1000 years at 3.83e26 W
	{ 3.0e37, "the star Sirius shining a century", "real" }, -- about 25 solar luminosities for 100 years
	{ 4.2e37, "the seven horses of Surya", "myth" }, -- seven horses towing the Sun, each with half a millennium of sunlight
	{ 1.2e38, "the Sun shining 10,000 years", "real" }, -- 3.83e26 W
	{ 3.0e38, "a nova outburst", "real" }, -- classical nova, about 1e38 to 1e39 J
	{ 5.0e38, "a Starkiller Base shot", "fiction" }, -- Star Wars, drains a star to wipe out a star system, fan estimate
	{ 8.0e38, "the third eye of Shiva", "myth" }, -- a glance that burns the three worlds, 66,000 years of sunlight
	{ 1.2e39, "the Sun shining 100,000 years", "real" }, -- 3.83e26 W
	{ 2.0e39, "a magnetar giant flare", "real" }, -- SGR 1806-20, 2004
	{ 3.0e39, "a Super Saiyan 3 Kamehameha", "fiction" }, -- Dragon Ball Z Buu saga, fan estimate
	{ 6.0e39, "the dissolution fire Samvartaka", "myth" }, -- burns the three worlds and the skies, 500,000 years of sunlight
	{ 1.2e40, "the Sun shining a million years", "real" }, -- 1e6 years at 3.83e26 W
	{ 1.5e40, "the star Betelgeuse shining a decade", "real" }, -- about 1.26e5 solar luminosities
	{ 4.0e40, "the Spirit Bomb that ended Kid Buu", "fiction" }, -- Dragon Ball Z, fan estimate
	{ 6.0e40, "a Big Bang Attack from Vegeta", "fiction" }, -- Dragon Ball Z Buu saga, fan estimate
	{ 5.4e41, "the whole Earth as pure energy", "real" }, -- m c^2
	{ 6.0e41, "a world devoured by Galactus", "fiction" }, -- Marvel, about a planet's mass-energy, fan estimate
	{ 6.9e41, "the Sun's gravitational binding", "real" }, -- 3 G M^2 / 5 R
	{ 8.0e41, "the Supernova summoned by Sephiroth", "fiction" }, -- Final Fantasy VII, engulfs the Sun, past its 6.9e41 J binding
	{ 1.2e42, "the Sun shining 100 million years", "real" }, -- 3.83e26 W
	{ 1.8e42, "the spin of the Crab pulsar", "real" }, -- I = 1e38 kg m2 at 30 turns per second
	{ 4.0e42, "the planet eater Unicron", "fiction" }, -- Transformers, fan estimate
	{ 6.2e42, "the archer who shot down nine suns", "myth" }, -- Hou Yi, nine Suns' binding energy at 6.9e41 J each
	{ 1.0e43, "a kilonova's glow", "real" }, -- GW170817, about 1e43 J radiated
	{ 1.2e43, "the Sun shining a billion years", "real" }, -- 3.83e26 W
	{ 2.0e43, "a Final Flash from Vegeta", "fiction" }, -- Dragon Ball, fan estimate
	{ 5.0e43, "the demon Rahu swallowing the Sun", "myth" }, -- gulping the Sun and four billion years of its light
	{ 1.0e44, "a supernova's blast", "real" }, -- kinetic energy of the ejecta, 1 foe
	{ 1.1e44, "the sun chariot of Helios", "myth" }, -- the Sun's mass driven round the Earth each day, 1.1e7 m/s
	{ 1.2e44, "the Sun's whole lifetime", "real" }, -- 10 billion years at 3.83e26 W
	{ 1.7e44, "the whole of Jupiter as energy", "real" }, -- 1.9e27 kg, m c^2
	{ 3.0e44, "the Milky Way shining for a year", "real" }, -- about 1e37 W
	{ 1.0e45, "a hypernova", "real" }, -- about 10 times a normal supernova blast
	{ 1.5e45, "the Hand of Omega", "fiction" }, -- Doctor Who, turns a star into a supernova
	{ 3.0e45, "the Milky Way shining a decade", "real" }, -- about 1e37 W
	{ 5.0e45, "a Galaxian Explosion", "fiction" }, -- Saint Seiya, fans rate it star-level despite the name
	{ 8.0e45, "the clash of Goku and Beerus", "fiction" }, -- Dragon Ball Super: Battle of Gods, fan estimate
	{ 2.0e46, "a star eaten by the Dark Phoenix", "fiction" }, -- Marvel, the D'Bari star, fan estimate
	{ 3.0e46, "a supernova's neutrino burst", "real" }, -- core collapse binding energy release
	{ 3.2e46, "the Milky Way shining a century", "real" }, -- about 1e37 W
	{ 4.2e46, "the sky goddess Nut swallowing stars", "myth" }, -- 6,000 naked-eye stars each night, about 7e42 J of binding each
	{ 1.0e47, "the brightest gamma-ray burst", "real" }, -- GRB 221009A isotropic equivalent, order of magnitude
	{ 1.8e47, "the Sun's mass as pure energy", "real" }, -- 2e30 kg, m c^2
	{ 2.5e47, "a neutron star as pure energy", "real" }, -- 1.4 solar masses, m c^2
	{ 3.0e47, "a quasar shining for a year", "real" }, -- 1e40 W for one year
	{ 3.1e47, "the Milky Way shining 1,000 years", "real" }, -- about 1e37 W
	{ 5.4e47, "the first black hole merger heard", "real" }, -- GW150914 radiated 3 solar masses
	{ 1.0e48, "every star alive shining a second", "real" }, -- cosmic luminosity density 2e8 Lsun/Mpc3 over 1.4e13 Mpc3
	{ 1.6e48, "the biggest black hole merger heard", "real" }, -- GW190521, about 9 solar masses radiated
	{ 3.0e48, "the Milky Way shining 10,000 years", "real" }, -- about 1e37 W
	{ 2.0e49, "the hunger of Galactus at its peak", "fiction" }, -- Marvel, fan estimate
	{ 3.0e49, "the Milky Way shining 100,000 years", "real" }, -- about 1e37 W
	{ 3.6e49, "the heaviest known star as energy", "real" }, -- R136a1, about 200 solar masses, m c^2
	{ 9.0e49, "the stars Coyote flung across the sky", "myth" }, -- a thousand Sun-mass stars near light speed, (gamma - 1) = 0.5
	{ 1.4e50, "the Pleiades as pure energy", "real" }, -- about 800 solar masses, m c^2
	{ 1.8e50, "a Buddhist thousand-world system", "myth" }, -- a thousand world-systems, each a Sun's mass-energy
	{ 3.0e50, "the Milky Way shining a million years", "real" }, -- about 1e37 W
	{ 6.0e50, "the Halo Array firing", "fiction" }, -- Halo, a galaxy-wide pulse, fan estimate
	{ 9.0e50, "the milk Hera spilled into the sky", "myth" }, -- 1e8 Sun masses of milk at 1 percent of light speed
	{ 2.0e51, "the birth of Slaanesh", "fiction" }, -- Warhammer 40,000, the Fall that tore open the Eye of Terror, fan estimate
	{ 3.0e51, "our galaxy shining 10 million years", "real" }, -- about 1e37 W
	{ 5.4e51, "the World Turtle bearing the worlds", "myth" }, -- carries a world-system of 30,000 Sun masses of stars, m c^2
	{ 1.0e52, "the Milky Way hitting Andromeda", "real" }, -- 1.5e42 kg at 110 km/s
	{ 3.0e52, "our galaxy shining 100 million years", "real" }, -- about 1e37 W
	{ 4.0e52, "a Super Saiyan Blue Kamehameha", "fiction" }, -- Dragon Ball Super, fan estimate
	{ 5.4e52, "the world egg of the Kalevala", "myth" }, -- its shards become the stars, 300,000 Sun masses, m c^2
	{ 1.8e53, "a globular cluster as pure energy", "real" }, -- 1e6 solar masses, m c^2
	{ 3.0e53, "our galaxy's light for a billion years", "real" }, -- about 1e37 W
	{ 7.2e53, "our galaxy's central black hole", "real" }, -- Sgr A*, 4e6 solar masses, m c^2
	{ 3.0e54, "our galaxy's whole history of light", "real" }, -- about 1e37 W for 10 billion years
	{ 5.4e54, "the kalpa fire of Buddhism", "myth" }, -- burns a billion world-systems, three percent of each Sun's mass
	{ 6.0e54, "the power of Sailor Galaxia", "fiction" }, -- Sailor Moon Sailor Stars, galaxy-threatening, fan estimate
	{ 9.0e54, "a giant black hole merger", "real" }, -- 1e9 solar-mass pair radiating 5 percent, theoretical
	{ 1.0e55, "the Bullet Cluster collision", "real" }, -- cluster merger kinetic energy, order of magnitude
	{ 3.2e55, "all the stars shining for a year", "real" }, -- about 1e48 W of cosmic starlight
	{ 3.3e55, "a quasar's whole lifetime", "real" }, -- 1e40 W for 100 million years
	{ 1.8e56, "a Buddhist great trichiliocosm", "myth" }, -- a billion world-systems, each a Sun's mass-energy
	{ 4.0e56, "a Hakai from a God of Destruction", "fiction" }, -- Dragon Ball Super, fan estimate
	{ 7.0e56, "the palm of the Buddha", "myth" }, -- Sun Wukong leaps to the world's edge and never leaves it, four trichiliocosms
	{ 1.2e57, "the black hole in galaxy M87", "real" }, -- 6.5e9 solar masses, m c^2
	{ 2.0e57, "a Kamehameha from Ultra Instinct Goku", "fiction" }, -- Dragon Ball Super, fan estimate
	{ 4.0e57, "the full power of Jiren", "fiction" }, -- Dragon Ball Super, fan estimate
	{ 1.2e58, "the black hole TON 618", "real" }, -- 6.6e10 solar masses, m c^2
	{ 3.2e58, "all the stars shining 1,000 years", "real" }, -- about 1e48 W
	{ 7.0e58, "the black hole bomb of Gunbuster", "fiction" }, -- Gunbuster, collapses a galactic-core swarm, fan estimate
	{ 9.0e58, "the starry body of Uranus", "myth" }, -- the sky god bears the galaxy's stars, 5e11 Sun masses, m c^2
	{ 2.7e59, "the Milky Way as pure energy", "real" }, -- 1.5e12 solar masses including dark matter
	{ 2.9e59, "the stars Bumba vomited up", "myth" }, -- Kuba creation, the stars with the dark halo around them
	{ 3.6e59, "the Local Group as pure energy", "real" }, -- about 2e12 solar masses
	{ 8.0e59, "a galaxy thrown by Gurren Lagann", "fiction" }, -- a 1e12 Sun-mass galaxy flung near light speed, fan estimate
	{ 1.5e60, "the sparks of Muspelheim made stars", "myth" }, -- the sparks Odin set in the sky, the stars of five galaxies, m c^2
	{ 4.0e60, "a Celestial judging a galaxy", "fiction" }, -- Marvel, fan estimate
	{ 7.0e60, "the star-skirted goddess Citlalicue", "myth" }, -- her skirt of stars holds twenty galaxies, m c^2
	{ 3.2e61, "all the stars shining a million years", "real" }, -- about 1e48 W
	{ 5.4e61, "the ocean of milk Kshira Sagara", "myth" }, -- a sea of milk around a galaxy group, 3e13 Sun masses, m c^2
	{ 6.0e61, "the Q Continuum civil war", "fiction" }, -- Star Trek: Voyager, each shot spawning supernovae, fan estimate
	{ 1.8e62, "the Coma Cluster as pure energy", "real" }, -- about 1e15 solar masses
	{ 2.2e62, "the Virgo Cluster as pure energy", "real" }, -- 1.2e15 solar masses
	{ 5.4e62, "the El Gordo galaxy cluster", "real" }, -- about 3e15 solar masses, m c^2
	{ 3.0e63, "the Dakara superweapon", "fiction" }, -- Stargate SG-1, galaxy-wide reset of life, fan estimate
	{ 5.4e63, "the cloud serpent Mixcoatl", "myth" }, -- Aztec Milky Way serpent, coils of 3e16 Sun masses, m c^2
	{ 9.0e63, "the Shapley Supercluster", "real" }, -- about 5e16 solar masses, m c^2
	{ 1.8e64, "the Laniakea Supercluster", "real" }, -- 1e17 solar masses, m c^2
	{ 3.2e64, "all the stars shining a billion years", "real" }, -- about 1e48 W
	{ 5.0e64, "the Omega Effect of Darkseid", "fiction" }, -- DC, fan estimate
	{ 7.2e64, "the heavens Ptah spoke into being", "myth" }, -- every galaxy within 500 million light years, four Laniakeas
	{ 3.6e65, "the serpent Ananta Shesha", "myth" }, -- a thousand hoods, each bearing a 2e15 Sun-mass galaxy cluster
	{ 4.0e65, "all the starlight ever shone", "real" }, -- about 1e48 W over 13 billion years
	{ 6.0e65, "a Big Bang Kamehameha", "fiction" }, -- Dragon Ball GT, fan estimate
	{ 9.8e65, "every giant black hole as energy", "real" }, -- 4e5 Msun/Mpc3 over 1.4e13 Mpc3, m c^2
	{ 2.0e66, "the Ouroboros encircling creation", "myth" }, -- a serpent ring around the cosmos, five times all the starlight ever shone
	{ 4.0e66, "the Anti-Spiral's Big Bang Storm", "fiction" }, -- Gurren Lagann, fan estimate
	{ 5.0e66, "the Phoenix Force unleashed", "fiction" }, -- Marvel, fan estimate
	{ 1.0e67, "the universe's neutrino sea", "real" }, -- relic neutrino background, about 0.7 of the photon energy
	{ 1.5e67, "the cosmic microwave background", "real" }, -- 4.2e-14 J/m3 over 3.6e80 m3
	{ 1.8e67, "the primordial waters of Nun", "myth" }, -- the shoreless sea creation rose from, a thousand superclusters of matter
	{ 6.0e67, "every star in 30 galaxy superclusters", "real" }, -- 1/30 of the universe's ~1e22 solar masses of stars (2e52 kg) as mc^2
	{ 2.0e68, "the star demons Tzitzimimeh", "myth" }, -- Aztec, they would devour the stars, a fifth of their mass-energy
	{ 4.5e68, "the dance of Kali", "myth" }, -- burns every star in creation, half their mass-energy
	{ 9.0e68, "every star in the universe as energy", "real" }, -- about 1e52 kg of stars, m c^2
	{ 4.0e69, "the observable universe's mass", "real" }, -- published mass-energy estimate
	{ 5.6e69, "the gas between the galaxies", "real" }, -- warm-hot intergalactic gas, about 40 percent of all atoms, m c^2
	{ 6.0e69, "the universe as shaped by Arceus", "fiction" }, -- Pokemon, the creator of the universe, its mass-energy and more
	{ 1.4e70, "all the atoms in the universe", "real" }, -- 5 percent of the critical density, m c^2
	{ 1.7e70, "the first light of Genesis", "myth" }, -- all the light of the young universe, the CMB 1,100 times hotter
	{ 7.5e70, "all the dark matter in the universe", "real" }, -- 27 percent of the critical density, m c^2
	{ 8.7e70, "all matter in the observable universe", "real" }, -- 31 percent of the critical density over 3.6e80 m3, m c^2
	{ 1.9e71, "the dark energy of the universe", "real" }, -- 69 percent of the critical density over 3.6e80 m3
	{ 2.8e71, "the whole observable universe", "real" }, -- critical density 8.5e-27 kg/m3 over 3.6e80 m3, m c^2
	{ 4.0e71, "the cosmic egg Brahmanda", "myth" }, -- one Puranic universe, all of it plus its seven shells
	{ 6.0e71, "the Tandava that ends a universe", "myth" }, -- Shiva unmakes the universe and its heavens
	{ 1.1e72, "the void Ginnungagap", "myth" }, -- fire of Muspelheim meets ice of Niflheim and births four universes
	{ 3.9e72, "a day of Brahma", "myth" }, -- fourteen Manu ages, each a universe of 2.8e71 J remade
	{ 7.0e72, "a universe erased by Zeno", "fiction" }, -- Dragon Ball Super, one universe and its heavens, fan estimate
	{ 2.0e73, "the snap of the Infinity Gauntlet", "fiction" }, -- MCU, half of all life in the universe, fans rate it universe-scale
	{ 5.0e73, "the cosmic ocean of pralaya", "myth" }, -- the sea Vishnu sleeps on between creations, 180 universes of matter
	{ 8.0e73, "the twelve universes Zeno rules", "fiction" }, -- Dragon Ball Super, twelve universes and their heavens, fan estimate
	{ 2.0e74, "the seven heavens of Yaldabaoth", "myth" }, -- Gnostic archons, seven heavens of a hundred universes each
	{ 5.0e74, "the Ultimate Nullifier", "fiction" }, -- Marvel, can erase the universe, fan estimate
	{ 8.4e74, "the good creation of Ahura Mazda", "myth" }, -- one universe for each year of a 3,000-year age
	{ 1.4e75, "a year of Brahma", "myth" }, -- 360 days, each with fourteen universes remade
	{ 2.0e75, "a reality rewrite by Haruhi Suzumiya", "fiction" }, -- The Melancholy of Haruhi Suzumiya, fan estimate
	{ 3.4e75, "the Frashokereti renewal", "myth" }, -- Zoroastrian, the world remade after 12,000 years, a universe per year
	{ 6.0e75, "the Time Lords' Final Sanction", "fiction" }, -- Doctor Who, the end of time itself, fan estimate
	{ 2.0e76, "a finger snap from Q", "fiction" }, -- Star Trek, an omnipotent whim, fan estimate
	{ 4.9e76, "the eight gods of the Ogdoad", "myth" }, -- eight primeval powers, each the stuff of 22,000 universes
	{ 8.0e76, "the comic Infinity Gauntlet", "fiction" }, -- Marvel, The Infinity Gauntlet (1991), fan estimate
	{ 1.4e77, "the life of Brahma", "myth" }, -- 100 years of Brahma
	{ 4.0e77, "the wish of Madoka Kaname", "fiction" }, -- Puella Magi Madoka Magica, rewriting the laws of every timeline, fan estimate
	{ 7.0e77, "the shattering of the vessels", "myth" }, -- Lurianic Kabbalah, ten vessels burst by divine light, 2.5e5 universes each
	{ 2.8e78, "a koti of universes", "myth" }, -- ten million universes, as the Buddhist sutras count
	{ 5.0e78, "the Anti-Monitor's antimatter wave", "fiction" }, -- DC, Crisis on Infinite Earths, countless universes destroyed, fan estimate
	{ 8.0e78, "the sleep of Vishnu on the cosmic sea", "myth" }, -- dreaming every universe between two lives of Brahma, 3e7 universes
	{ 2.0e79, "the anvil of the World Forger", "fiction" }, -- DC, Dark Nights: Metal, forging dark multiverses, fan estimate
	{ 4.0e79, "the breath of Maha-Vishnu", "myth" }, -- each exhale releases about 1.4e8 universes
	{ 8.0e79, "the full wrath of the Spectre", "fiction" }, -- DC, fan estimate
	{ 2.8e80, "the universal form of Krishna", "myth" }, -- the Bhagavad Gita, all worlds in one body, 1e9 universes
	{ 5.0e81, "a Tengen Toppa Giga Drill Break", "fiction" }, -- Gurren Lagann, fans rate it multiverse-scale
	{ 2.0e82, "the fullness of the Pleroma", "myth" }, -- 365 heavens of Basilides, each 2e8 universes
	{ 3.0e83, "an Infinite Improbability Drive jump", "fiction" }, -- The Hitchhiker's Guide to the Galaxy, every point at once, fan joke estimate
	{ 2.8e84, "the dual creator Ometeotl", "myth" }, -- Aztec, both halves of the creator of all ages, ten trillion universes
	{ 2.8e85, "an ayuta of universes", "myth" }, -- 1e14 universes, as the Avatamsaka Sutra counts
	{ 6.0e86, "the full power of the Beyonder", "fiction" }, -- Marvel, Secret Wars, fan estimate
	{ 2.8e87, "the wheel of time Kalachakra", "myth" }, -- Tibetan Buddhism, turning the worlds of all ages, 1e16 universes
	{ 5.0e88, "the gate and key Yog-Sothoth", "fiction" }, -- H. P. Lovecraft, coterminous with all time and space, fan estimate
	{ 2.8e89, "the Buddha-fields of ten directions", "myth" }, -- worlds as many as the Ganges sands, 1e17, in each of ten directions
	{ 4.0e90, "the waking of Azathoth", "fiction" }, -- H. P. Lovecraft, the dreamer whose waking ends all, fan estimate
	{ 1.1e91, "the cosmic man Purusha", "myth" }, -- Rigveda, all creation is a quarter of him, the quarter here being 1e19 universes
	{ 5.0e92, "the cosmic Void Termina", "fiction" }, -- Kirby Star Allies, fan estimate
	{ 2.8e93, "the Jain loka of fourteen rajju", "myth" }, -- Jain cosmology, a universe fourteen rajju tall holding 1e22 universes of matter
	{ 6.0e94, "a cosmos made by Lucifer Morningstar", "fiction" }, -- Lucifer (Vertigo comics), fan estimate
	{ 2.8e95, "a great kalpa of the Buddhists", "myth" }, -- eighty lesser kalpas of births and burnings, 1e24 universes
	{ 4.0e96, "the dreaming of Morpheus", "fiction" }, -- The Sandman, dreams of every being in every universe, fan estimate
	{ 2.8e97, "the chaos egg Pangu slept in", "myth" }, -- 18,000 years of growth inside, 1e26 universes of chaos
	{ 5.0e98, "the full power of Doctor Manhattan", "fiction" }, -- Watchmen and Doomsday Clock, fan estimate
	{ 2.8e99, "a nayuta of universes", "myth" }, -- 1e28 universes, as the Avatamsaka Sutra counts
	{ 6.0e100, "the dream of the Godhead", "fiction" }, -- The Elder Scrolls, the Aurbis is its dream, fan estimate
	{ 2.8e101, "the self-creation of Atum", "myth" }, -- making himself and every world from nothing, 1e30 universes
	{ 4.0e102, "the Fulcrum of the Celestials", "fiction" }, -- Marvel, fan estimate
	{ 1.8e103, "a bimbara of world-systems", "myth" }, -- 1e56 world-systems, each a Sun's mass-energy
	{ 5.0e104, "the pen of Featherine Augustus Aurora", "fiction" }, -- Umineko When They Cry, writes whole worlds, fan estimate
	{ 2.8e105, "the one god Hunab Ku", "myth" }, -- Maya, giver of measure to every world, 1e34 universes
	{ 6.0e106, "the Source Wall", "fiction" }, -- DC, the edge of the multiverse, fan estimate
	{ 2.8e107, "the unaging time god Chronos", "myth" }, -- Orphic, ageless time coiled around the world egg, 1e36 universes
	{ 5.0e108, "the Dark Tower holding all worlds", "fiction" }, -- Stephen King, linchpin of every world, fan estimate
	{ 2.8e109, "the primordial man Adam Kadmon", "myth" }, -- Lurianic Kabbalah, holding all four worlds, 1e38 universes
	{ 4.0e110, "the reality bomb of the Daleks", "fiction" }, -- Doctor Who, would erase every reality, fan estimate
	{ 2.8e111, "the inverted tree Ashvattha", "myth" }, -- the Gita's world tree, roots above and branches below, 1e40 universes
	{ 6.0e112, "the power of the Molecule Man", "fiction" }, -- Marvel, Secret Wars (2015), fan estimate
	{ 4.6e113, "the Planck density in a cubic meter", "real" }, -- Planck energy over Planck volume
	{ 2.8e114, "the ten Sefirot of the Kabbalah", "myth" }, -- ten emanations, each 1e42 universes
	{ 4.0e115, "the Heart of the Universe", "fiction" }, -- Marvel, fan estimate
	{ 3.9e116, "the fourteen lokas of all universes", "myth" }, -- fourteen worlds in each of 1e44 universes
	{ 5.0e117, "the full might of Perpetua", "fiction" }, -- DC, mother of the multiverse, fan estimate
	{ 3.6e118, "the thirteen heavens of the Aztecs", "myth" }, -- thirteen layers above all worlds, each 1e46 universes
	{ 6.0e119, "the total of all Spiral Power", "fiction" }, -- Gurren Lagann, fan estimate
	{ 2.8e120, "the first night of Nyx", "myth" }, -- Orphic, the black-winged night who laid the world egg, 1e49 universes
	{ 4.0e121, "the seven Endless together", "fiction" }, -- The Sandman, fan estimate
	{ 2.8e122, "the first mound Benben", "myth" }, -- the hill that rose from Nun bearing all creation, 1e51 universes
	{ 5.0e123, "the Moment, the Time War weapon", "fiction" }, -- Doctor Who, fan estimate
	{ 2.8e124, "the yawning void of Chaos", "myth" }, -- Hesiod's first thing, a gap holding all that would be, 1e53 universes
	{ 6.0e125, "the parasite Lavos eating timelines", "fiction" }, -- Chrono Trigger, fan estimate
	{ 2.8e126, "the limitless Wuji", "myth" }, -- Daoist, the boundless before the Supreme Ultimate, 1e55 universes
	{ 2.8e127, "a bimbara of universes", "myth" }, -- 1e56 universes, as the Avatamsaka Sutra counts
	{ 4.0e128, "the Lord of Nightmares", "fiction" }, -- Slayers, the mother of all worlds, fan estimate
	{ 2.8e129, "the supreme ultimate Taiji", "myth" }, -- splits into yin and yang and births every world, 1e58 universes
	{ 5.0e130, "the four Chaos Gods together", "fiction" }, -- Warhammer 40,000, fan estimate
	{ 2.8e131, "the Three Pure Ones", "myth" }, -- the highest Daoist gods, 1e60 universes
	{ 6.0e132, "the light of Kingdom Hearts", "fiction" }, -- Kingdom Hearts, the heart of all worlds, fan estimate
	{ 2.8e133, "the Daoist patriarch Hongjun Laozu", "myth" }, -- teacher of the Three Pure Ones, 1e62 universes
	{ 4.0e134, "the time-eating god Solaris", "fiction" }, -- Sonic the Hedgehog (2006), fan estimate
	{ 2.8e135, "the limitless light Ein Sof Aur", "myth" }, -- Kabbalah, the light before the contraction, 1e64 universes
	{ 5.0e136, "the rampage of Lord English", "fiction" }, -- Homestuck, fan estimate
	{ 2.8e137, "the contraction of tzimtzum", "myth" }, -- Kabbalah, God withdrawing to make room for every world, 1e66 universes
	{ 6.0e138, "the creator god Chakravartin", "fiction" }, -- Asura's Wrath, fan estimate
	{ 2.8e139, "the Monad of the Gnostics", "myth" }, -- the unknowable Father above the Pleroma, 1e68 universes
	{ 4.0e140, "the Amaranth dreaming worlds", "fiction" }, -- The Elder Scrolls, fan estimate
	{ 2.8e141, "the eternal realm Vaikuntha", "myth" }, -- beyond all material universes, 1e70 universes
	{ 5.0e142, "the dream of the Overmonitor", "fiction" }, -- DC, fan estimate
	{ 2.8e143, "the causal ocean Karana", "myth" }, -- the sea Maha-Vishnu lies in, 1e72 universes
	{ 6.0e144, "the entity SCP-3812", "fiction" }, -- SCP Foundation wiki, fan estimate
	{ 2.8e145, "the primal goddess Adi Parashakti", "myth" }, -- the power from which the Trimurti arise, 1e74 universes
	{ 4.0e146, "the Grand Priest unbound", "fiction" }, -- Dragon Ball Super, fan estimate
	{ 2.8e147, "the primordial sound Om", "myth" }, -- the syllable every universe sounds from, 1e76 universes
	{ 5.0e148, "the Music of the Ainur", "fiction" }, -- J. R. R. Tolkien, the song that made Ea, fan estimate
	{ 2.8e149, "the great time Mahakala", "myth" }, -- devours time itself, 1e78 universes
	{ 2.8e150, "the lifetime of Maha-Vishnu", "myth" }, -- every breath looses 1.4e8 universes, 1e79 universes in all
	{ 2.8e151, "the coils of Ananke, Necessity", "myth" }, -- Orphic, she binds the cosmos round, 1e80 universes
	{ 2.8e152, "the first-born god Protogonos", "myth" }, -- Orphic, shining from the world egg over all that is, 1e81 universes
	{ 5.0e153, "the will of the Living Tribunal", "fiction" }, -- Marvel, judge over the multiverse, fan estimate
	{ 2.8e154, "the golden womb Hiranyagarbha", "myth" }, -- Rigveda, the seed every cosmos grows from, 1e83 universes
	{ 2.8e155, "the hidden one Amun-Ra", "myth" }, -- Egyptian, the unseen king of the gods, 1e84 universes
	{ 2.8e156, "the high heaven of An", "myth" }, -- Sumerian, the sky above all skies, 1e85 universes
	{ 2.8e157, "the sweet abyss Apsu", "myth" }, -- Babylonian, the fresh deep under all worlds, 1e86 universes
	{ 6.0e158, "the abstract entity Eternity", "fiction" }, -- Marvel, the multiverse made flesh, fan estimate
	{ 1.8e159, "a kankara of world-systems", "myth" }, -- 1e112 world-systems, as the Avatamsaka Sutra counts, each a Sun's mass-energy
	{ 2.8e160, "the primeval cow Audhumla", "myth" }, -- Norse, her milk fed Ymir and the first gods, 1e89 universes
	{ 2.8e161, "the air spirit Ilmatar", "myth" }, -- Finnish, mother of the waters and the world egg, 1e90 universes
	{ 2.8e162, "the supreme being Io", "myth" }, -- Maori, the parentless one above all gods, 1e91 universes
	{ 5.0e163, "the abstract entity Infinity", "fiction" }, -- Marvel, sister of Eternity, fan estimate
	{ 2.8e164, "the sky father Olodumare", "myth" }, -- Yoruba, owner of the heavens, 1e93 universes
	{ 2.8e165, "the first ancestor Unkulunkulu", "myth" }, -- Zulu, who broke off from the reeds and made all things, 1e94 universes
	{ 2.8e166, "the sky god Nyame", "myth" }, -- Akan, keeper of all stories, 1e95 universes
	{ 2.8e167, "the cosmic egg of Amma", "myth" }, -- Dogon, the seed whose spiral holds all worlds, 1e96 universes
	{ 6.0e168, "the imp Mister Mxyzptlk", "fiction" }, -- DC, a fifth-dimensional trickster, fan estimate
	{ 2.8e169, "the creator Viracocha", "myth" }, -- Inca, maker of the Sun, Moon and stars from the lake, 1e98 universes
	{ 2.8e170, "the light-keeper Chiminigagua", "myth" }, -- Muisca, keeper of the light that made the world, 1e99 universes
	{ 2.8e171, "the sun spirit Tawa", "myth" }, -- Hopi, who made the first world from endless space, 1e100 universes
	{ 5.0e172, "the Super Shenron's every wish", "fiction" }, -- Dragon Ball Super, a dragon that grants any wish, fan estimate
	{ 2.8e173, "the great mystery Wakan Tanka", "myth" }, -- Lakota, the sacred in all things, 1e102 universes
	{ 2.8e174, "the sky world of Sky Woman", "myth" }, -- Haudenosaunee, the world above the sky she fell from, 1e103 universes
	{ 2.8e175, "the breath of the world Sila", "myth" }, -- Inuit, the air and mind of all, 1e104 universes
	{ 2.8e176, "the Rainbow Serpent's Dreaming", "myth" }, -- Aboriginal Australian, the Dreaming that sings every land, 1e105 universes
	{ 6.0e177, "the Great Will of Shin Megami Tensei", "fiction" }, -- Shin Megami Tensei, fan estimate
	{ 2.8e178, "the first kami Ame-no-Minakanushi", "myth" }, -- Shinto, lord of the centre of heaven, 1e107 universes
	{ 2.8e179, "the lord of heaven Hwanin", "myth" }, -- Korean, the heaven-king above all, 1e108 universes
	{ 2.8e180, "the eternal blue sky Tengri", "myth" }, -- Turkic and Mongol, the sky that covers all, 1e109 universes
	{ 5.0e181, "the goddess Tokimi", "fiction" }, -- Tenchi Muyo!, a higher-dimensional choushin, fan estimate
	{ 2.8e182, "the birth-giver Rod", "myth" }, -- Slavic, father of all gods and fates, 1e111 universes
	{ 2.8e183, "a kankara of universes", "myth" }, -- 1e112 universes, as the Avatamsaka Sutra counts
	{ 2.8e184, "the sky god Dievas", "myth" }, -- Baltic, lord of the heavenly hill, 1e113 universes
	{ 2.8e185, "the cauldron of the Dagda", "myth" }, -- Irish, it never empties, so taken as 1e114 universes
	{ 6.0e186, "the witch of miracles Bernkastel", "fiction" }, -- Umineko When They Cry, fan estimate
	{ 2.8e187, "the otherworld Annwn", "myth" }, -- Welsh, the deep realm beyond death, 1e116 universes
	{ 2.8e188, "the two faces of Janus", "myth" }, -- Roman, every beginning and every end, 1e117 universes
	{ 2.8e189, "the endless age Aion", "myth" }, -- Hellenistic, the unbounded age turning the zodiac, 1e118 universes
	{ 5.0e190, "the Creator God Horakhty", "fiction" }, -- Yu-Gi-Oh!, fan estimate
	{ 1.0e191, "the vacuum catastrophe", "real" }, -- naive quantum vacuum energy in the observable universe, 1e120 above observed
	{ 2.8e192, "the boundless time Zurvan", "myth" }, -- Zurvanite, father of light and darkness both, 1e121 universes
	{ 2.8e193, "the Father of Greatness", "myth" }, -- Manichaean, king of the realm of light, 1e122 universes
	{ 1.7e194, "the Planck density filling space", "real" }, -- 4.6e113 J/m3 over 3.6e80 m3
	{ 2.8e195, "the King of Light of the Mandaeans", "myth" }, -- Mandaean, the first life beyond all worlds, 1e124 universes
	{ 2.8e196, "the world mountain Meru", "myth" }, -- Hindu and Buddhist, the axis of every world-system, 1e125 universes
	{ 6.0e197, "the YHVH of Shin Megami Tensei", "fiction" }, -- Shin Megami Tensei, fan estimate
	{ 2.8e198, "the cosmic order Rta", "myth" }, -- Vedic, the law that turns all worlds, 1e127 universes
	{ 2.8e199, "the lord of all Ishvara", "myth" }, -- Hindu, ruler over every universe, 1e128 universes
	{ 2.8e200, "the first being Narayana", "myth" }, -- Hindu, resting on the waters before all, 1e129 universes
	{ 2.8e201, "the eternal Sadashiva", "myth" }, -- Shaiva, the five-faced lord beyond all ages, 1e130 universes
	{ 5.0e202, "the sea goddess Tsunami", "fiction" }, -- Tenchi Muyo!, a higher-dimensional choushin, fan estimate
	{ 2.8e203, "the cow-heaven Goloka", "myth" }, -- Vaishnava, the highest abode above Vaikuntha, 1e132 universes
	{ 2.8e204, "the highest heaven Akanishtha", "myth" }, -- Buddhist, the peak of form, 1e133 universes
	{ 2.8e205, "the truth-body Dharmakaya", "myth" }, -- Buddhist, the body of reality itself, 1e134 universes
	{ 6.0e206, "the Scarlet King", "fiction" }, -- SCP Foundation wiki, fan estimate
	{ 2.8e207, "the primordial Buddha Samantabhadra", "myth" }, -- Tibetan Buddhist, the first Buddha, 1e136 universes
	{ 2.8e208, "the jewels of Indra's net", "myth" }, -- Avatamsaka, each jewel mirrors all others, 1e137 universes
	{ 2.8e209, "the nameless Dao", "myth" }, -- Daoist, the way that gives birth to the ten thousand things, 1e138 universes
	{ 2.8e210, "the faceless chaos Hundun", "myth" }, -- Zhuangzi, the chaos before the holes were bored, 1e139 universes
	{ 2.8e211, "an asamkhyeya of universes", "myth" }, -- Buddhist, taking the asamkhyeya as 1e140 universes
	{ 5.0e212, "a SAVE reset by Frisk", "fiction" }, -- Undertale, rewinding the timeline, fan estimate
	{ 2.8e213, "the high plain of heaven Takamagahara", "myth" }, -- Shinto, the home of the heavenly kami, 1e142 universes
	{ 2.8e214, "the god of infinity Heh", "myth" }, -- Egyptian, whose name means millions, 1e143 universes
	{ 2.8e215, "the weaver goddess Neith", "myth" }, -- Egyptian, who wove the world on her loom, 1e144 universes
	{ 6.0e216, "the Writer of the DC multiverse", "fiction" }, -- DC, the author who writes every world, fan estimate
	{ 2.8e217, "the word of Thoth", "myth" }, -- Egyptian, the speech that set all things in order, 1e146 universes
	{ 2.8e218, "the Tablet of Destinies", "myth" }, -- Babylonian, rule over every fate, 1e147 universes
	{ 2.8e219, "the weave of the Norns", "myth" }, -- Norse, the threads of every fate at the well of Urd, 1e148 universes
	{ 2.8e220, "the thread of the three Fates", "myth" }, -- Greek, spun, measured and cut for all, 1e149 universes
	{ 5.0e221, "the goddess Sailor Cosmos", "fiction" }, -- Sailor Moon, fan estimate
	{ 2.8e222, "the primeval darkness Erebus", "myth" }, -- Greek, born of Chaos, 1e151 universes
	{ 2.8e223, "the bright upper air Aether", "myth" }, -- Greek, the pure air of the gods, 1e152 universes
	{ 2.8e224, "the abyss of Tartarus", "myth" }, -- Greek, the deep below all deeps, 1e153 universes
	{ 2.8e225, "the primordial Eros", "myth" }, -- Hesiod, the first force that joins all things, 1e154 universes
	{ 5.0e226, "the author god Chuck Shurley", "fiction" }, -- Supernatural, fan estimate
	{ 2.8e227, "the darkness god Kek", "myth" }, -- Egyptian Ogdoad, the dark before the first dawn, 1e156 universes
	{ 2.8e228, "the high seat Hlidskjalf", "myth" }, -- Norse, from it Odin sees into every world, 1e157 universes
	{ 2.8e229, "the ageless land Tir na nOg", "myth" }, -- Irish, the land where no one ages, 1e158 universes
	{ 5.0e230, "the primal forces Anu and Padomay", "fiction" }, -- The Elder Scrolls, fan estimate
	{ 2.8e231, "the isle of Avalon", "myth" }, -- Arthurian, the blessed isle beyond the mists, 1e160 universes
	{ 2.8e232, "the all-knowing Simurgh", "myth" }, -- Persian, the bird that has seen the world destroyed three times, 1e161 universes
	{ 2.8e233, "the divine decrees of the Me", "myth" }, -- Sumerian, the decrees that make every craft and order, 1e162 universes
	{ 2.8e234, "the all-holding Akasha", "myth" }, -- Hindu, the space that holds all elements, 1e163 universes
	{ 6.0e235, "the dark Monitor Mandrakk", "fiction" }, -- DC, fan estimate
	{ 2.8e236, "the thunder father Ukko", "myth" }, -- Finnish, god of sky and thunder over all, 1e165 universes
	{ 2.8e237, "the sky god Isten", "myth" }, -- Hungarian, the god of the upper world, 1e166 universes
	{ 2.8e238, "the high god Kotan-kor-kamuy", "myth" }, -- Ainu, the creator of the land, 1e167 universes
	{ 2.8e239, "the holy spirit Spenta Mainyu", "myth" }, -- Zoroastrian, the bountiful spirit of creation, 1e168 universes
	{ 5.0e240, "the Above-All-Others", "fiction" }, -- Marvel, fan estimate
	{ 2.8e241, "the primal breath Yuanqi", "myth" }, -- Daoist, the first breath before heaven and earth, 1e170 universes
	{ 2.8e242, "the great one Taiyi", "myth" }, -- Chinese, the supreme one at the pole star, 1e171 universes
	{ 2.8e243, "the five separate heavenly kami", "myth" }, -- Shinto, the first kami born apart from all, 1e172 universes
	{ 2.8e244, "the first thought Barbelo", "myth" }, -- Gnostic, the first thought of the Father, 1e173 universes
	{ 6.0e245, "the Almighty of Yhwach", "fiction" }, -- Bleach, fan estimate
	{ 2.8e246, "the depth Bythos", "myth" }, -- Valentinian, the unfathomable first aeon, 1e175 universes
	{ 2.8e247, "the aeon Sophia", "myth" }, -- Gnostic, wisdom whose fall shaped the worlds, 1e176 universes
	{ 2.8e248, "the crown Keter", "myth" }, -- Kabbalah, the highest of the Sefirot, 1e177 universes
	{ 2.8e249, "the world of emanation Atzilut", "myth" }, -- Kabbalah, the highest of the four worlds, 1e178 universes
	{ 5.0e250, "the primordial Darkness Amara", "fiction" }, -- Supernatural, fan estimate
	{ 2.8e251, "the chariot throne Merkabah", "myth" }, -- Ezekiel's vision, the throne above the heavens, 1e180 universes
	{ 2.8e252, "the endless lights Anagra Raocha", "myth" }, -- Zoroastrian, the highest heaven of endless light, 1e181 universes
	{ 2.8e253, "the place of duality Omeyocan", "myth" }, -- Aztec, the highest of the thirteen heavens, 1e182 universes
	{ 2.8e254, "the Heart of Sky, Huracan", "myth" }, -- Maya Popol Vuh, the sky that speaks worlds into being, 1e183 universes
	{ 6.0e255, "both Zenos of Dragon Ball", "fiction" }, -- Dragon Ball Super, fan estimate
	{ 2.8e256, "the upper world Hanan Pacha", "myth" }, -- Inca, the realm above all, 1e185 universes
	{ 2.8e257, "the Guarani creator Nhanderuvucu", "myth" }, -- Guarani, the father who made the world in the dark, 1e186 universes
	{ 2.8e258, "the primeval night Po", "myth" }, -- Hawaiian Kumulipo, the deep night all life rose from, 1e187 universes
	{ 2.8e259, "the void Te Kore", "myth" }, -- Maori, the nothingness before all, 1e188 universes
	{ 5.0e260, "the Celestial Toymaker", "fiction" }, -- Doctor Who, fan estimate
	{ 2.8e261, "the father god Aramazd", "myth" }, -- Armenian, creator of heaven and earth, 1e190 universes
	{ 2.8e262, "the father of the gods El", "myth" }, -- Canaanite, the father of all gods, 1e191 universes
	{ 2.8e263, "the lord of creatures Prajapati", "myth" }, -- Vedic, the lord of all born beings, 1e192 universes
	{ 2.8e264, "the all-maker Vishvakarman", "myth" }, -- Rigveda, the architect of all worlds, 1e193 universes
	{ 6.0e265, "the god Bhunivelze", "fiction" }, -- Final Fantasy XIII, fan estimate
	{ 2.8e266, "the cosmic pillar Skambha", "myth" }, -- Atharvaveda, the pillar that props up all that is, 1e195 universes
	{ 2.8e267, "the great principle Mahat", "myth" }, -- Samkhya, the cosmic intellect that every world unfolds from, 1e196 universes
	{ 2.8e268, "the primal nature Prakriti", "myth" }, -- Samkhya, the root matter of every world, 1e197 universes
	{ 2.8e269, "the great sun Buddha Vairocana", "myth" }, -- Avatamsaka, the Buddha whose body is all worlds, 1e198 universes
	{ 5.0e270, "the White Phoenix of the Crown", "fiction" }, -- Marvel, fan estimate
	{ 1.8e271, "an agara of world-systems", "myth" }, -- 1e224 world-systems, as the Avatamsaka Sutra counts, each a Sun's mass-energy
	{ 2.8e272, "the Pure Land of Amitabha", "myth" }, -- Pure Land Buddhism, the western paradise, 1e201 universes
	{ 2.8e273, "the Lotus Treasury World", "myth" }, -- Avatamsaka, world-oceans held in one lotus, 1e202 universes
	{ 2.8e274, "the cosmic man of the Jains", "myth" }, -- Jain, the universe shaped as a standing figure, 1e203 universes
	{ 6.0e275, "the One Below All", "fiction" }, -- Marvel, fan estimate
	{ 2.8e276, "the high lord Shangdi", "myth" }, -- Chinese, the supreme lord on high, 1e205 universes
	{ 2.8e277, "the heaven of Jade Purity", "myth" }, -- Daoist, the highest of the Three Pure heavens, 1e206 universes
	{ 2.8e278, "the Great Net heaven Daluo", "myth" }, -- Daoist, the heaven above all heavens, 1e207 universes
	{ 2.8e279, "the white god Belobog", "myth" }, -- Slavic, the bright god of good fortune, 1e208 universes
	{ 5.0e280, "the Overvoid", "fiction" }, -- DC, fan estimate
	{ 2.8e281, "the sky smith Svarog", "myth" }, -- Slavic, who forged the Sun, 1e210 universes
	{ 2.8e282, "the mother goddess Danu", "myth" }, -- Irish, mother of the gods, 1e211 universes
	{ 2.8e283, "the sun disk Aten", "myth" }, -- Egyptian, the disk whose rays touch all things, 1e212 universes
	{ 2.8e284, "the primeval sea Nammu", "myth" }, -- Sumerian, the sea that bore heaven and earth, 1e213 universes
	{ 6.0e285, "every book in the Library of Babel", "fiction" }, -- Jorge Luis Borges, fan estimate
	{ 2.8e286, "the horizon gods Anshar and Kishar", "myth" }, -- Babylonian, the whole horizons of sky and earth, 1e215 universes
	{ 2.8e287, "the wish-tree Kalpavriksha", "myth" }, -- Hindu, a tree that grants any wish, 1e216 universes
	{ 2.8e288, "the coming of Maitreya", "myth" }, -- Buddhist, the future Buddha's age, 1e217 universes
	{ 2.8e289, "the savior Saoshyant", "myth" }, -- Zoroastrian, who raises the dead at the world's renewal, 1e218 universes
	{ 5.0e290, "the Magic God Othinus", "fiction" }, -- A Certain Magical Index, fan estimate
	{ 2.8e291, "the crescent Siddhashila", "myth" }, -- Jain, the abode of the liberated souls at the top of the universe, 1e220 universes
	{ 2.8e292, "the mind of the Hermetic All", "myth" }, -- Hermetic, the universe is mental, held in the All's mind, 1e221 universes
	{ 2.8e293, "the unmanifest Avyakta", "myth" }, -- Hindu, the unmanifest that precedes every creation, 1e222 universes
	{ 2.8e294, "the That One of the creation hymn", "myth" }, -- Rigveda Nasadiya hymn, that which breathed before breath, 1e223 universes
	{ 2.8e295, "an agara of universes", "myth" }, -- 1e224 universes, as the Avatamsaka Sutra counts
	{ 2.8e296, "the supreme Parabrahman", "myth" }, -- Hindu, the supreme beyond all attributes, 1e225 universes
	{ 2.8e297, "the absolute Brahman", "myth" }, -- Hindu, the ultimate reality behind all, 1e226 universes
	{ 5.0e298, "the Presence", "fiction" }, -- DC, the supreme creator of the DC cosmology, fan estimate
	{ 6.0e299, "the One Above All", "fiction" }, -- Marvel, the supreme creator of the Marvel cosmology, fan estimate
	{ 1.0e300, "the Ein Sof of the Kabbalah", "myth" }, -- the infinite beyond every emanation, the top of the ladder
}
