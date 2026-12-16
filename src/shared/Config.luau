-- Shared settings of Defend The Master.
local Config = {}

-- The heroes' attack previews (Client.HeroPreview) share long videos, as Roblox charges 2000 Robux for each upload
-- whatever its length: each hero's Preview plays its own stretch, From that second for Length seconds. The first
-- holds Renka, Haldrek, Kaeda, Mavorak, Rowan, Astryn and Korrund in turn (.local/recordings/upload/previews_1.mp4,
-- 720p, Tools/upload_video.py); the second Bjorn, Brontar, Corvin, Jestrel, Kraeven, Mortael, Shadowren and Zahra
-- (previews_2.mp4).
local PREVIEWS_1 = "rbxassetid://113246469838206"
local PREVIEWS_2 = "rbxassetid://91768132085684"

Config.HeroesPerTeam = 4

-- The colosseum (design 01): a round sand arena 250 studs across. Red's end is north (-Z), Blue's south (+Z).
Config.Arena = {
	Radius = 125,
}

-- The crowd cheering in the stands (owner, 2026-12-11: as light as it can be for the game): plain R15 avatars, one
-- for each of Roblox's free hairs in `Hairs` (0 none), made once by the server (CrowdService) and stood on the stands'
-- tiers by every client on its own screen (client Crowd), on a share of the spots `Spacing` studs apart along each
-- tier: `Share` with a mouse and keys, `TouchShare` on a phone or tablet. `Cheering` of them loop one of Roblox's R15
-- emotes (`Motions`, by weight), at his own pace and moment; the rest stand still, cheering with a fist or both arms up
-- or watching: moving, a spectator costs the screen some of its time every frame (2026-12-11, in Studio: 428 of them
-- all moving 1.9 ms a frame, all still nothing to speak of).
Config.Crowd = {
	-- None, Pal Hair, Brown Charmer Hair, Chestnut Bun, Shaggy (not Brown Hair, 62234425: its texture is gone).
	Hairs = { 0, 63690008, 376548738, 62724852, 20573078 },
	Spacing = 2.6,
	Share = 0.18,
	TouchShare = 0.09,
	Cheering = 0.45,
	Motions = {
		{ Id = "rbxassetid://507770677", Weight = 3 }, -- cheer
		{ Id = "rbxassetid://507770239", Weight = 1 }, -- wave
	},
}

-- The Master is an NPC king on his throne, a giant beside the heroes (three times their size); the throne room grows
-- with him. He never heals (MasterService). He sits until an enemy (a hero, or a minion when no hero is there) comes
-- within `Zone` studs of his dais' front, then stands up and fights: enemy heroes first, the nearest of them, else the
-- nearest minion, never going further than `Leash` studs from that spot. With nobody left in his zone for `Calm`
-- seconds he walks back and sits down again. His zone and leash are smaller than the first 50 and 62 (owner,
-- 2026-11-25: both 15% smaller, then the zone 35 so his wardens' lasers, Config.Wardens, reach less far, then 10% larger
-- again, as their Reach). He wakes sooner than his zone (owner, 2026-11-26: he stood up so late that every fight with
-- him was beside his throne): as soon as an enemy comes within `Wake` studs of his dais' front he stands up and draws,
-- and until one is in his zone he walks out to `Post` studs from that spot, towards the nearest of them, and waits
-- there facing him, so the fight starts at his zone's edge; he goes back to sit down once none is within `Wake` for
-- `Calm` seconds. He walks slowly (`WalkSpeed`, a hero walks
-- Config.Combat.WalkSpeed). He moves with the Greataxe Berserker's clips (`Pack`, Shared.Sequence, Docs/Third_Party.md) and holds its weapon.
-- His swing (`Swing`) cuts everyone in front of him within `Reach` studs of his middle, every `Every` seconds: its
-- clips (`Motions`) take turns, each striking `Hits` seconds in and lasting `Length`. His ground slam (`Slam`) first
-- shows a red circle of `Radius` studs round the spot `Ahead` studs before him while he works himself up (the `Frenzy`
-- clip, `FrenzyLength` seconds) and swings (the `Motion` clip, striking `Impact` seconds in and lasting `Length`), then
-- strikes everyone in it; he slams when `Crowd` enemy heroes or more stand in it (minions never count, owner,
-- 2026-11-25: no slam on a wave of minions), or when a hero has stood alone before him
-- for `Alone` seconds since the slam came off its `Cooldown`. Standing up from the throne takes `Rise` seconds; he
-- falls with the `Death` clip. He is dressed from the catalogue as design 02 (`Look`): a toga with a red sash, the gold
-- crown, a red cape, short brown hair and a grim face; the blue team's Master wears his reds in blue (`TeamLook`).
Config.Master = {
	Scale = 3,
	Health = 20000,
	Zone = 38.5,
	Leash = 53,
	Wake = 60,
	Post = 32,
	Calm = 3,
	-- The weaker he gets, the harder he strikes, so his attacks stay feared late in the match when heroes have health
	-- and armour (owner, 2026-11-01): his swing's and slam's damage times 1 + Rage times the share of his health he
	-- lost (at half health 1.5 times, near death twice).
	Rage = 1,
	WalkSpeed = 10,
	Rise = 1.2,
	Reach = 14,
	Pack = "GreataxeBerserker",
	-- The hip height its clips were authored at (their AuthoredHipHeight, which a game script may not read).
	PackHipHeight = 2,
	-- His gold greatsword in ServerStorage (Import 3D): its length in studs along X, the tip at +X, and where his fist
	-- closes round its grip, just under the guard, as a share of that length from the centre towards the pommel at -X.
	-- Until he draws it, it hangs on his back: that spot of the grip `At` from his upper torso (right, up, back), above
	-- his right shoulder, the blade leaning `Lean` degrees from straight down towards his left.
	Sword = {
		Name = "MasterGreatsword",
		Length = 13,
		Grip = 0.285,
		Back = { At = Vector3.new(2.6, 3.2, 2.3), Lean = 30 },
	},
	-- Once he stands he waits `Pause` seconds, reaches over his right shoulder for the grip in `Reach` seconds, and
	-- draws it into his guard; he fights `Length` seconds after he stood up.
	Draw = { Pause = 0.6, Reach = 0.5, Length = 1.8 },
	-- Back before his throne he lowers his guard (the `Unguard` clip), reaches over his shoulder in `Reach` seconds to
	-- put his sword on his back, and sits down `Length` seconds after he arrived.
	Sheath = { Reach = 0.5, Length = 1.5 },
	-- A minion his swing or slam strikes loses `Minion` of its most health instead of their `Damage`, whatever his Rage,
	-- as a League tower's shot takes a set share of a minion's (owner, 2026-11-25): a Spitter lives through two
	-- slams, not one, so a wave holds out under him.
	Swing = {
		Every = 2.4,
		Angle = 130,
		Damage = 140,
		Minion = 0.2,
		Motions = { "Attack1", "Attack2", "Attack3" },
		Hits = { 0.5, 0.45, 0.45 },
		Length = 1.33,
	},
	Slam = {
		Cooldown = 10,
		Frenzy = "Frenzy",
		FrenzyLength = 2,
		Motion = "Slam",
		Impact = 1.3,
		Length = 2.67,
		Radius = 18,
		Ahead = 5,
		-- Stronger (owner, 2026-11-01; was 260): over half the health of an archer or mage, over a third of a tank's.
		Damage = 420,
		Minion = 0.35,
		Crowd = 2,
		Alone = 6,
	},
	Death = "Death",
	-- He draws his sword into his guard with this clip, then stands in the `Stance` clip (a wide-legged battle stance,
	-- looped) whenever he is armed and not swinging; while he walks his legs take the steps and the rest keeps it.
	Guard = "Guard",
	Stance = "Stance",
	Unguard = "Unguard",
	-- His steps while he is up, from a second pack (the Armorer's walks and turns, authored at `HipHeight`): forward,
	-- back and sideways after where he moves against where he faces, played so the feet keep pace with the ground
	-- (`Pace` studs a second at that size), and a turn on the spot when he turns faster than `Turning` radians a
	-- second without moving. Each comes over the other in `Blend` seconds. That pack has no sounds: a foot that comes
	-- down sounds with his fight pack's footsteps on sand (Shared.PackSounds), at `Steps` loudness as in his clips.
	Walk = {
		Pack = "Armorer",
		HipHeight = 2,
		Pace = 3.7,
		Turning = 0.8,
		Blend = 0.2,
		Steps = 0.35,
		Forward = "Walk",
		Back = "WalkBack",
		Left = "WalkLeft",
		Right = "WalkRight",
		TurnLeft = "TurnLeft",
		TurnRight = "TurnRight",
	},
	-- He reels from a hit of at least `Least` while he is not attacking, at most once every `Every` seconds; it only
	-- shows, his fight goes on.
	Flinch = { Motion = "Hit", Least = 80, Every = 5 },
	Look = {
		Shirt = 139322358870952,
		Pants = 89849376904198,
		HatAccessory = "137749277743768",
		BackAccessory = "16247693850",
		-- The hair is listed in the catalogue as a face accessory, as the face is.
		FaceAccessory = "104894753016090,14806562837",
		Skin = Color3.fromRGB(234, 184, 146),
	},
	-- What a team's Master wears instead: the blue one the same cape in blue (the catalogue's own colour of it) and
	-- the toga's shirt with its red turned blue (Art/Clothing, by Tools/team_recolor.py's recolouring), worn as its
	-- template.
	TeamLook = {
		Blue = { BackAccessory = "16247734805", ShirtTemplate = "rbxassetid://124992788134534" } :: {
			BackAccessory: string?,
			ShirtTemplate: string?,
		},
	},
	-- Each team's Master's painted portrait, made as the heroes' are (Art/Portraits: the red one from a Play
	-- screenshot of him, the blue one that recoloured); `Face` is the square round his head and shoulders.
	Portraits = {
		Red = { Image = "rbxassetid://86808592989754", Face = { 230, 30, 700 } },
		Blue = { Image = "rbxassetid://110619426711939", Face = { 230, 30, 700 } },
	},
}

-- The two knight statues beside each throne guard their Master as a tower in League of Legends does (owner,
-- 2026-11-25; WardenService, the client's WardenView): each burns one enemy at a time with red lasers from its eyes,
-- which always strike, through everything. Each only into its own half of their Master's zone (Master.Zone round his
-- dais's front, halved by the line from it to the arena's middle), so never both on one enemy (owner, 2026-11-25):
-- enemy minions there first, else enemy heroes there; an enemy minion or hero who strikes their Master from outside it
-- on its side too (minions since 2026-11-29, owner: a Master on his zone's edge was struck by minions no warden burnt).
-- Neither burns a hero while an enemy minion is theirs to burn, in either half (owner, 2026-11-25: one burning a
-- minion means a hero is safe). Once it has one, it keeps the beam on him until he dies or leaves its half; one who
-- struck their Master from outside it until he has not for `Forget` seconds, and it never reaches further than `Reach`
-- studs from the dais's front.
-- No shots but one beam that stays on him and drains his health, as a real laser (owner, 2026-11-25): on each new
-- target it gathers its light for `Charge` seconds, as long as the laser sound's burst (Assets.WardenLaserLoop), so
-- the beam comes with its sound and a hero who stepped in has time to step back (owner, 2026-11-25), then the beam
-- burns him every `Tick` seconds until he is gone.
-- A hero loses `Hero` of his health a second at first, as magic (Resist takes it down), `Ramp` more for every second
-- it has burnt him, up to `Most` (League's Warming Up, as a beam): a squishy hero is dead 5.9 s into it, 6.7 s after
-- the charge began (owner, 2026-11-25: 3.1 s was far too strong); a tank with Resist lives a little longer. A minion
-- loses `Minion` of its health a second: 5 s each.
-- No ring on the ground (owner, 2026-11-25): a statue's eyes are dark stone until an enemy hero comes within `Warn`
-- studs of its half of the zone, and glow redder as he comes nearer, full at its edge (WardenView).
Config.Wardens = {
	-- The wardens' painted portrait, the killer's in the kill feed when one's beam fells a hero, made as the heroes'
	-- are from a sheet of Play views of a statue (Art/Portraits/concepts/warden_sheet.png): staring at the camera, its
	-- eyes charging red (Art/Portraits/warden.png = concepts/warden_v3.png; owner, 2026-11-26). The same for both
	-- teams, as their statues are. `Face` is the square round its helmet and plume.
	Portraits = {
		Red = { Image = "rbxassetid://130154724680616", Face = { 200, 10, 620 } },
		Blue = { Image = "rbxassetid://130154724680616", Face = { 200, 10, 620 } },
	},
	-- 10% further with their zone (owner, 2026-11-25; was 85).
	Reach = 93.5,
	Forget = 2.5,
	Charge = 0.83,
	Warn = 12,
	Tick = 0.1,
	Hero = 0.05,
	Ramp = 0.04,
	Most = 0.25,
	Minion = 0.2,
	-- Each eye's beam: a core `Width` studs wide where it leaves the eye and at the target, brighter than white by
	-- `Brightness` so the bloom spreads it, in a fainter glow `Glow` times as wide; it fades in and out over `Fade`
	-- seconds.
	Width = { 0.45, 0.3 },
	Brightness = 7,
	Glow = 3,
	Fade = 0.15,
}

-- The beast (League's Rift Herald, owner 2026-11-26): Naviworx's Boulder Serpent (Docs/Third_Party.md;
-- ReplicatedStorage.Beast), a snake of boulders with moss on them, like Pokémon's Onix, `Scale` times its size; the
-- others tried wait in ServerStorage: Naviworx's Stone Beetle (BeastBeetle, at Scale 1.3, Leap 32) and KashTheKing's
-- Crystal Burrower, a mole (BeastBurrower, at Scale 2.5, Hole 9, Leap 26, Slam 20). It comes
-- once, `At` seconds into the fight (on Studio's test ground the Workspace attribute "TestBeast", seconds after the
-- start), out of the ground at a spot nobody knows beforehand, so nobody camps it: on the line between the two halves,
-- `From` to `To` studs from the arena's middle on either side, up to `Off` studs off it. For `Rumble` seconds the
-- ground there trembles and cracks with the crystals' light; then it bursts, a hole of `Hole` studs' radius opens, and the
-- beast flies out of it in an arc `Height` studs high to land `Leap` studs further towards the middle, `Flight`
-- seconds later, where its landing throws everyone within `Slam` studs `Throw` studs away. It roars `Roar` seconds
-- after it landed. The hole stays `Crater` seconds (BeastService, BeastView). It goes by `Name` (owner, 2026-11-26).
-- From `Wake` seconds after it landed it fights, as League's Rift Herald: `Health`, struck anywhere within `Radius`
-- studs of its coil's middle. Till someone strikes it, it slithers round in circles (`Roam`: `Radius` studs round, at
-- `Speed` studs a second). It goes only for heroes who struck it: as League's monsters, it stays on the one it fights,
-- first the first who struck it, while he struck it within `Grudge` seconds or stays within `Aggro` studs, then on
-- the last who struck it (owner, 2026-11-27). It turns `Turn` radians a second towards him, slithers after
-- him at `Speed` studs a second and bites (`Bite`: every `Every` seconds, the Attack clip of `Length` seconds) where
-- its head comes down, as measured in Play (owner, 2026-11-26: it has to strike with its head): `Hit` seconds in, its
-- head `Reach` studs before its coil's middle, its fangs at the sand, `Radius` studs round taking in its head (9.5
-- long); every hero there loses `Damage`. It strikes once he stands within `Aim` studs of there, so its head comes
-- down on him and not before him. It goes where its head comes down on him: after him till he stands there,
-- and, from one closer than its head, under its neck or in its coils, it jerks back in one slide till he stands there
-- and strikes at once (owner, 2026-11-27); its head follows him round as it strikes. When no
-- one is left it circles on where it is (owner, 2026-11-26: never back to its landing). Circling it keeps to the
-- middle, within `Middle.X` studs of it along the line between the halves and `Middle.Z` studs off that line (a hunt
-- may lead it out, and it comes back after), and it goes through nothing of the map that stands up from the floor:
-- circling it turns back there, hunting it turns and slithers round it. Left alone `Calm` seconds it
-- heals `Heal` of its health a second. Dead, it falls with its Death clip and sinks into the sand, gone `Dying`
-- seconds after.
-- Slain, it leaves its key (`Key`, owner 2026-11-26, as League's Eye of the Herald) floating `Float` studs over where
-- it died, for the team that slew it to take: a player's hero of that team touching it (within `Reach` studs; never a
-- bot's, owner 2026-12-15: they took it and let it loose at once, it is the players' to play) carries it over
-- his head. Its carrier slain, it falls where he fell for anyone to take; `Lasts` seconds after it was first taken it
-- is gone. Its carrier lets the beast loose with `Key.Press` (`Release`): it bursts out of the ground beside him in
-- `Rumble` seconds, flies `Leap` studs towards the enemy Master in `Flight` seconds, and `Wake` seconds after it landed
-- charges him at `Speed` studs a second (turning `Turn` radians a second), through everything in its way. Its first
-- blow, a headbutt in full flight, strikes the Master for `Ram` of his most health: it starts on the way and its head
-- comes down on him (as its bite's) as it reaches him; then it bites him for
-- `Hit` every `Every` seconds. It fights for its carrier's team with `Health`: the enemy heroes and the Master
-- (MasterService) can strike it, its own cannot, and from its headbutt on it loses `Decay` of its health a second,
-- so it falls soon after.
Config.Beast = {
	-- 15% smaller than the 3.5 it had first (owner, 2026-11-26), then 30% bigger, and 30% bigger again, its hole with it
	-- and what it reaches (`Radius`, `Bite.Reach` and `Bite.Radius`; owner, 2026-12-03).
	Scale = 5.0278,
	-- Eight minutes in, as League's Rift Herald first came (owner, 2026-11-27: ten was late).
	At = 480,
	From = 45,
	To = 95,
	Off = 10,
	Rumble = 6,
	Hole = 11.83,
	Height = 26,
	Leap = 44,
	Flight = 2.6,
	Slam = 24,
	Throw = 16,
	Roar = 0.7,
	Crater = 5,
	Name = "Serpent",
	-- Its painted portrait, the killer's in the kill feed when it fells a hero, made as the wardens' is from a sheet of
	-- Edit views of it (Art/Portraits/concepts/serpent_sheet.png): staring at the camera, its eyes glowing yellow
	-- (Art/Portraits/serpent.png = concepts/serpent_v2.png; owner, 2026-11-26). `Face` is the square round its head.
	Portrait = { Image = "rbxassetid://92068458367551", Face = { 140, 40, 700 } },
	Wake = 2.5,
	-- As League's Rift Herald (owner, 2026-11-26): one hero brings it down in about 40 seconds, a whole team in a few
	-- seconds (6000 health and 220 a bite were far too much, 2600 and 55 too little: an archer lived 14 bites). Eight
	-- minutes in, heroes are strong and several strike it together: 3600 and 100 went down too soon, and 9000 too
	-- (owner, 2026-11-27: 30% more).
	Health = 11700,
	Radius = 21.97,
	Turn = 2.5,
	Speed = 16,
	Roam = { Radius = 16, Speed = 6 },
	Middle = { X = 110, Z = 32 },
	-- It goes for the nearest hero within `Aggro` studs of its coil's middle by itself, struck or not (owner,
	-- 2026-12-03), and for one who struck it within `Grudge` seconds wherever he is.
	Grudge = 12,
	Aggro = 60,
	-- Now and then it growls, going on as it does (owner, 2026-12-03: its roar only coming out): every `Fight` seconds
	-- while it fights, every `Calm` while it roams.
	Growl = { Fight = NumberRange.new(6, 12), Calm = NumberRange.new(10, 18) },
	-- Its head comes down 0.62 to 0.68 s into the Attack clip and lies there till 0.95 s, its middle 22.6 studs before
	-- its coil's middle, its fangs 24.8 (Play, 2026-11-26), at its Scale then (2.975).
	Bite = { Every = 2.4, Length = 1.3, Hit = 0.68, Reach = 40.56, Radius = 9.3, Aim = 2.5, Damage = 160 },
	Calm = 6,
	Heal = 0.2,
	Dying = 3.8,
	-- Shown as the boosts are (owner, 2026-11-26): the banner as it is taken with `Own`, `Ally` or `Enemy` under it
	-- (Config.Boosts.Texts over it), the pill over the bottom left's panel with `Short`, the minimap while it lies.
	Key = {
		Model = "SerpentKey",
		Float = 3,
		Reach = 5,
		Lasts = 240,
		Worn = 0.55,
		Press = Enum.KeyCode.H,
		Name = "Serpent Key",
		Short = "SERPENT KEY",
		Own = "PRESS H TO RELEASE THE SERPENT",
		Ally = "YOUR TEAM CAN RELEASE THE SERPENT",
		Enemy = "THE SERPENT MAY COME FOR YOUR MASTER",
		Color = Color3.fromRGB(255, 150, 60),
		-- Art/Icons/Key/SerpentKeyFront.png, Tools/render_crown_icon.py (stand 90, lean 90).
		Image = "rbxassetid://133948536934667",
		ImageSize = Vector2.new(242, 483),
		FadeScale = 0.85,
	},
	-- Its headbutt takes 30% of the Master's most health (owner, 2026-12-03; 40% since 2026-11-26), and with him
	-- striking back it lives about 13 seconds after it, its bites of 250 taking some 7% more (owner, 2026-11-26). It
	-- slithers at him slowly enough
	-- for his team to catch it on its way, with twice the health it had (owner, 2026-11-27: 75 studs a second and 1600
	-- were too fast and too weak, 22 too slow; 2026-11-29: 28 a touch too fast).
	Release = {
		Rumble = 1.2,
		Leap = 16,
		Flight = 1.3,
		Wake = 0.4,
		Speed = 26,
		Turn = 3.5,
		Health = 3200,
		Ram = 0.3,
		Hit = 250,
		Every = 2.2,
		Decay = 0.03,
	},
}

-- Coins, in League of Legends' proportions (a hero kill is worth 13 last hits, every minion 23 since 2026-11-29 by
-- the owner, a legendary item about ten kills): every hero starts with enough for one or two small items in the buy phase (Config.Match), earns
-- `Passive` coins every second once the fight began, and more by last hits on minions and by killing enemy heroes.
-- A hero's bounty, what his killer earns: `HeroBounty` at first; less after he died again without a kill in between
-- (`DeathBounty`, by those deaths: one, two or more), and `StreakBounty` more for every kill past the first since he
-- last died, at most `StreakMax` more. So a hero who keeps dying is worth little, and one on a streak a lot. The other
-- enemies who hurt him within Progress.KillCredit seconds share `Assist` of his bounty on top.
Config.Economy = {
	StartCoins = 600,
	Passive = 2,
	HeroBounty = 300,
	DeathBounty = { 270, 220, 175, 140, 110, 100 },
	StreakBounty = 100,
	StreakMax = 500,
	Assist = 0.5,
}

-- The armory (design 08), as League of Legends' shop: a hero walks to one of his team's two armory stalls and opens it
-- there (within `Reach` studs, holding F), or shops while dead, and carries `Slots` items. A bigger item is built from smaller
-- ones (`From`): the ones he holds count towards it, so he pays only the rest. Selling gives back `Sell` of an item's
-- price, and while he stays at the armory he can undo what he bought and sold since he came. He wears one pair of boots
-- and every legendary item once; potions stack up to `Potion.Stack` in one slot, and each heals `Potion.Heal` over
-- `Potion.Time` seconds (Q), one after another. Crown Bulwark guards within `GuardReach` studs of the hero's Master.
Config.Shop = {
	Slots = 6,
	Sell = 0.7,
	Reach = 16,
	-- The arena is small and fights are quick, so a potion heals in under two seconds (owner, 2026-10-29), and since
	-- 2026-11-24 half as fast again (owner): in 1.25 seconds.
	Potion = { Heal = 120, Time = 1.25, Stack = 5 },
	GuardReach = 40,
	-- How long a wound (Bitter Thorn and the items built from it) keeps a hero's healing down.
	WoundTime = 3,
}

-- The items of the armory (Config.Shop), with their icons (Art/Icons/Items: the first 25 cut by Tools/cut_icons.py from
-- three Meshy sheets, the later ones keyed by Tools/key_icons.py from Art/Icons/keyed/Items). `Cost` is an item's whole price, its parts (`From`) included. Stats: Attack and Magic add to the hero's
-- damage as his kit's `Ratio` of them (a kit scales with its hero's `Scales`); Health adds to his health; Armor and
-- Resist take physical and magic damage down to 100 / (100 + them); AttackSpeed speeds up his M1 combo by that share;
-- Haste shortens his cooldowns to 100 / (100 + it); Lifesteal heals him by that share of the damage he deals; MoveSpeed
-- adds studs a second to his walk. An item's `Effect` is its own (Damage, CombatService); of several items with the
-- same kind of effect only the strongest counts. A wounded hero (Wound, Thorns) heals that share less from lifesteal,
-- potions and pads for Shop.WoundTime seconds. `Classes` are the classes
-- (Config.Classes) it is made for, which the armory's class filters show it under; without them it is for every class.
-- Every hero may buy every item.
Config.Items = {
	IronSword = {
		Name = "Iron Sword",
		Tier = "Basic",
		Category = "Attack",
		Classes = { "Warrior", "Archer", "Assassin" },
		Cost = 350,
		Stats = { Attack = 10 },
		Icon = "rbxassetid://99540283517950",
	},
	SpellTome = {
		Name = "Spell Tome",
		Tier = "Basic",
		Category = "Magic",
		Classes = { "Mage" },
		Cost = 400,
		Stats = { Magic = 20 },
		Icon = "rbxassetid://116217108739196",
	},
	WarHelmet = {
		Name = "War Helmet",
		Tier = "Basic",
		Category = "Defense",
		Classes = { "Warrior", "Tank" },
		Cost = 400,
		Stats = { Health = 150 },
		Icon = "rbxassetid://133779764052643",
	},
	SteelShield = {
		Name = "Steel Shield",
		Tier = "Basic",
		Category = "Defense",
		Classes = { "Warrior", "Tank" },
		Cost = 300,
		Stats = { Armor = 15 },
		Icon = "rbxassetid://108574198285662",
	},
	MoonRing = {
		Name = "Moon Ring",
		Tier = "Basic",
		Category = "Defense",
		Classes = { "Mage", "Tank" },
		Cost = 450,
		Stats = { Resist = 25 },
		Icon = "rbxassetid://99349652229609",
	},
	SwiftGloves = {
		Name = "Swift Gloves",
		Tier = "Basic",
		Category = "Attack",
		Classes = { "Warrior", "Archer", "Assassin" },
		Cost = 300,
		Stats = { AttackSpeed = 0.12 },
		Icon = "rbxassetid://113284480767952",
	},
	SandGlass = {
		Name = "Sand Glass",
		Tier = "Basic",
		Category = "Magic",
		Classes = { "Mage", "Assassin" },
		Cost = 400,
		Stats = { Haste = 10 },
		Icon = "rbxassetid://131491517491063",
	},
	Boots = {
		Name = "Boots",
		Tier = "Basic",
		Category = "Speed",
		Cost = 300,
		Boots = true,
		Stats = { MoveSpeed = 1.5 },
		Icon = "rbxassetid://87560735551172",
	},
	HealthPotion = {
		Name = "Health Potion",
		Tier = "Basic",
		Category = "Defense",
		Cost = 50,
		Potion = true,
		Stats = {},
		Text = "Q: heals 120 health over 1.25 seconds",
		Icon = "rbxassetid://72428616348938",
	},
	HuntingBow = {
		Name = "Hunting Bow",
		Tier = "Basic",
		Category = "Attack",
		Classes = { "Archer" },
		Cost = 350,
		Stats = { Attack = 6, AttackSpeed = 0.06 },
		Icon = "rbxassetid://82284547904948",
	},
	BitterThorn = {
		Name = "Bitter Thorn",
		Tier = "Basic",
		Category = "Defense",
		Cost = 450,
		Stats = { Health = 100 },
		Effect = { Kind = "Wound", Value = 0.25 },
		Text = "Your hits wound heroes: 25% less healing for 3 seconds",
		Icon = "rbxassetid://139493454234605",
	},

	KnightsBlade = {
		Name = "Knight's Blade",
		Tier = "Epic",
		Category = "Attack",
		Classes = { "Warrior", "Archer", "Assassin" },
		Cost = 1100,
		From = { "IronSword", "SwiftGloves" },
		Stats = { Attack = 20, AttackSpeed = 0.15 },
		Icon = "rbxassetid://90397100055478",
	},
	HuntersFang = {
		Name = "Hunter's Fang",
		Tier = "Epic",
		Category = "Attack",
		Classes = { "Warrior", "Archer", "Assassin" },
		Cost = 1000,
		From = { "IronSword" },
		Stats = { Attack = 15, Lifesteal = 0.08 },
		Icon = "rbxassetid://98114411131186",
	},
	GreatAxe = {
		Name = "Great Axe",
		Tier = "Epic",
		Category = "Attack",
		Classes = { "Warrior", "Assassin" },
		Cost = 1300,
		From = { "IronSword", "IronSword" },
		Stats = { Attack = 25, Haste = 10 },
		Icon = "rbxassetid://91130136299287",
	},
	MagicStaff = {
		Name = "Magic Staff",
		Tier = "Epic",
		Category = "Magic",
		Classes = { "Mage" },
		Cost = 850,
		From = { "SpellTome" },
		Stats = { Magic = 40 },
		Icon = "rbxassetid://139527394234044",
	},
	ArcaneOrb = {
		Name = "Arcane Orb",
		Tier = "Epic",
		Category = "Magic",
		Classes = { "Mage" },
		Cost = 1100,
		From = { "SpellTome", "SandGlass" },
		Stats = { Magic = 30, Haste = 15 },
		Icon = "rbxassetid://96495491528318",
	},
	TowerShield = {
		Name = "Tower Shield",
		Tier = "Epic",
		Category = "Defense",
		Classes = { "Warrior", "Tank" },
		Cost = 1000,
		From = { "SteelShield", "WarHelmet" },
		Stats = { Armor = 25, Health = 200 },
		Icon = "rbxassetid://97046976532754",
	},
	MoonCloak = {
		Name = "Moon Cloak",
		Tier = "Epic",
		Category = "Defense",
		Classes = { "Mage", "Tank" },
		Cost = 1000,
		From = { "MoonRing", "WarHelmet" },
		Stats = { Resist = 30, Health = 200 },
		Icon = "rbxassetid://104398164311208",
	},
	SwiftBoots = {
		Name = "Swift Boots",
		Tier = "Epic",
		Category = "Speed",
		Classes = { "Warrior", "Archer", "Assassin" },
		Cost = 900,
		From = { "Boots" },
		Boots = true,
		Stats = { MoveSpeed = 3, AttackSpeed = 0.12 },
		Icon = "rbxassetid://136240182495857",
	},
	IronBoots = {
		Name = "Iron Boots",
		Tier = "Epic",
		Category = "Speed",
		Classes = { "Warrior", "Tank" },
		Cost = 1000,
		From = { "Boots" },
		Boots = true,
		Stats = { MoveSpeed = 2.5, Armor = 20 },
		Icon = "rbxassetid://133668513932254",
	},
	SageBoots = {
		Name = "Sage Boots",
		Tier = "Epic",
		Category = "Speed",
		Classes = { "Mage", "Assassin" },
		Cost = 950,
		From = { "Boots" },
		Boots = true,
		Stats = { MoveSpeed = 2.5, Haste = 15 },
		Icon = "rbxassetid://124364107652496",
	},
	WardenBoots = {
		Name = "Warden Boots",
		Tier = "Epic",
		Category = "Speed",
		Classes = { "Warrior", "Mage", "Tank" },
		Cost = 950,
		From = { "Boots" },
		Boots = true,
		Stats = { MoveSpeed = 2.5, Resist = 25 },
		Icon = "rbxassetid://78919707960600",
	},
	HuntersQuiver = {
		Name = "Hunter's Quiver",
		Tier = "Epic",
		Category = "Attack",
		Classes = { "Archer" },
		Cost = 1100,
		From = { "HuntingBow", "SwiftGloves" },
		Stats = { Attack = 15, AttackSpeed = 0.2, MoveSpeed = 0.5 },
		Icon = "rbxassetid://127111671855520",
	},
	BrambleMail = {
		Name = "Bramble Mail",
		Tier = "Epic",
		Category = "Defense",
		Classes = { "Warrior", "Tank" },
		Cost = 1100,
		From = { "SteelShield", "BitterThorn" },
		Stats = { Armor = 30, Health = 150 },
		Effect = { Kind = "Thorns", Value = 0.25 },
		Text = "Heroes who hit you are wounded: 25% less healing for 3 seconds",
		Icon = "rbxassetid://85232802312831",
	},
	EmberWand = {
		Name = "Ember Wand",
		Tier = "Epic",
		Category = "Magic",
		Classes = { "Mage" },
		Cost = 1050,
		From = { "SpellTome", "WarHelmet" },
		Stats = { Magic = 25, Health = 200 },
		Icon = "rbxassetid://118512480367209",
	},
	BitterBlade = {
		Name = "Bitter Blade",
		Tier = "Epic",
		Category = "Attack",
		Classes = { "Warrior", "Archer", "Assassin" },
		Cost = 1000,
		From = { "IronSword", "BitterThorn" },
		Stats = { Attack = 20 },
		Effect = { Kind = "Wound", Value = 0.25 },
		Text = "Your hits wound heroes: 25% less healing for 3 seconds",
		Icon = "rbxassetid://100532090760818",
	},
	RendingPick = {
		Name = "Rending Pick",
		Tier = "Epic",
		Category = "Attack",
		Classes = { "Warrior", "Archer", "Assassin" },
		Cost = 1000,
		From = { "IronSword" },
		Stats = { Attack = 15 },
		Effect = { Kind = "ArmorPierce", Value = 0.15 },
		Text = "Your hits ignore 15% of the target's Armor",
		Icon = "rbxassetid://107648747950795",
	},

	Kingsbane = {
		Name = "Kingsbane",
		Tier = "Legendary",
		Category = "Attack",
		Classes = { "Warrior", "Archer", "Assassin" },
		Cost = 3000,
		From = { "KnightsBlade", "HuntersFang" },
		Stats = { Attack = 45, AttackSpeed = 0.25, Lifesteal = 0.1 },
		Effect = { Kind = "Kingsbane", Value = 0.25 },
		Text = "Deals 25% more damage to the enemy Master",
		Icon = "rbxassetid://92626898355128",
	},
	EclipseEdge = {
		Name = "Eclipse Edge",
		Tier = "Legendary",
		Category = "Attack",
		Classes = { "Warrior", "Archer", "Assassin" },
		Cost = 2900,
		From = { "GreatAxe", "KnightsBlade" },
		Stats = { Attack = 55, Haste = 15 },
		Effect = { Kind = "Eclipse", Value = 0.5 },
		Text = "After an ability, the next M1 hits 50% harder",
		Icon = "rbxassetid://106708873081114",
	},
	Bloodthorn = {
		Name = "Bloodthorn",
		Tier = "Legendary",
		Category = "Attack",
		Classes = { "Warrior", "Tank", "Archer", "Assassin" },
		Cost = 3000,
		From = { "HuntersFang", "TowerShield" },
		Stats = { Attack = 35, Health = 400, Lifesteal = 0.1 },
		Effect = { Kind = "Bloodthorn", Value = 0.3 },
		Text = "Lifesteal doubles below 30% health",
		Icon = "rbxassetid://90156462163435",
	},
	Stormcrown = {
		Name = "Stormcrown",
		Tier = "Legendary",
		Category = "Magic",
		Classes = { "Mage" },
		Cost = 3000,
		From = { "MagicStaff", "ArcaneOrb" },
		Stats = { Magic = 90, Haste = 15 },
		Effect = { Kind = "Stormcrown", Value = 0.15 },
		Text = "Magic damage dealt is 15% higher",
		Icon = "rbxassetid://119905285835396",
	},
	VoidScepter = {
		Name = "Void Scepter",
		Tier = "Legendary",
		Category = "Magic",
		Classes = { "Mage" },
		Cost = 2800,
		From = { "MagicStaff", "MoonRing", "SpellTome" },
		Stats = { Magic = 75, Resist = 25 },
		Effect = { Kind = "VoidScepter", Value = 0.35 },
		Text = "Magic damage ignores 35% of the target's Resist",
		Icon = "rbxassetid://71853899576747",
	},
	CrownBulwark = {
		Name = "Crown Bulwark",
		Tier = "Legendary",
		Category = "Defense",
		Classes = { "Tank" },
		Cost = 2800,
		From = { "TowerShield", "MoonCloak" },
		Stats = { Armor = 40, Resist = 40, Health = 350 },
		Effect = { Kind = "CrownBulwark", Value = 20 },
		Text = "+20 Armor and Resist near your own Master",
		Icon = "rbxassetid://127387090758352",
	},
	FarshotLongbow = {
		Name = "Farshot Longbow",
		Tier = "Legendary",
		Category = "Attack",
		Classes = { "Archer" },
		Cost = 2900,
		From = { "HuntersQuiver", "KnightsBlade" },
		Stats = { Attack = 40, AttackSpeed = 0.2, MoveSpeed = 1 },
		Effect = { Kind = "Farshot", Value = 0.2, From = 10, To = 30 },
		Text = "Up to 20% more damage the farther the target: from 10 studs, all of it from 30",
		Icon = "rbxassetid://87982741118168",
	},
	TempestString = {
		Name = "Tempest String",
		Tier = "Legendary",
		Category = "Attack",
		Classes = { "Archer" },
		Cost = 2800,
		From = { "HuntersQuiver", "SwiftGloves" },
		Stats = { Attack = 30, AttackSpeed = 0.35 },
		Effect = { Kind = "Tempest", Value = 0.6, Every = 3 },
		Text = "Every third M1 hit on the same target deals 60% more",
		Icon = "rbxassetid://113062874760291",
	},
	ThornwallAegis = {
		Name = "Thornwall Aegis",
		Tier = "Legendary",
		Category = "Defense",
		Classes = { "Warrior", "Tank" },
		Cost = 2800,
		From = { "BrambleMail", "TowerShield" },
		Stats = { Armor = 60, Health = 350 },
		Effect = { Kind = "Thorns", Value = 0.4, Reflect = 0.2 },
		Text = "Heroes who hit you are wounded (40% less healing for 3 seconds) and take 20% of their M1 damage back",
		Icon = "rbxassetid://83892402651761",
	},
	IronrootHeart = {
		Name = "Ironroot Heart",
		Tier = "Legendary",
		Category = "Defense",
		Classes = { "Warrior", "Tank" },
		Cost = 2900,
		From = { "TowerShield", "WarHelmet" },
		Stats = { Health = 600, Armor = 20, Resist = 20 },
		Effect = { Kind = "Ironroot", Value = 0.5, Below = 0.3, Time = 3, Cooldown = 60 },
		Text = "Falling below 30% health, you take 50% less damage for 3 seconds (once a minute)",
		Icon = "rbxassetid://104103897880381",
	},
	SoulfireStaff = {
		Name = "Soulfire Staff",
		Tier = "Legendary",
		Category = "Magic",
		Classes = { "Mage" },
		Cost = 2900,
		From = { "EmberWand", "MagicStaff" },
		Stats = { Magic = 70, Health = 300 },
		Effect = { Kind = "Soulfire", Value = 0.2, Below = 0.4 },
		Text = "Magic damage is 20% higher on heroes below 40% health",
		Icon = "rbxassetid://133108180278311",
	},
	ColossusMaul = {
		Name = "Colossus Maul",
		Tier = "Legendary",
		Category = "Attack",
		Classes = { "Warrior" },
		Cost = 3000,
		From = { "GreatAxe", "TowerShield" },
		Stats = { Attack = 40, Health = 350 },
		Effect = { Kind = "Colossus", Value = 0.02 },
		Text = "Your hits on heroes deal 2% of their max health more",
		Icon = "rbxassetid://121643324960921",
	},
	NightveilDagger = {
		Name = "Nightveil Dagger",
		Tier = "Legendary",
		Category = "Attack",
		Classes = { "Assassin" },
		Cost = 2900,
		From = { "GreatAxe", "SandGlass" },
		Stats = { Attack = 50, Haste = 15 },
		Effect = { Kind = "Nightveil", Value = 0.3, After = 8 },
		Text = "Your first hit on a hero you have not hit for 8 seconds deals 30% more",
		Icon = "rbxassetid://78787182037688",
	},
	Witherblade = {
		Name = "Witherblade",
		Tier = "Legendary",
		Category = "Attack",
		Classes = { "Warrior", "Archer", "Assassin" },
		Cost = 2800,
		From = { "BitterBlade", "KnightsBlade" },
		Stats = { Attack = 35, AttackSpeed = 0.2 },
		Effect = { Kind = "Wound", Value = 0.4 },
		Text = "Your hits wound heroes: 40% less healing for 3 seconds",
		Icon = "rbxassetid://96292967360603",
	},
	Sunderer = {
		Name = "Sunderer",
		Tier = "Legendary",
		Category = "Attack",
		Classes = { "Warrior", "Archer", "Assassin" },
		Cost = 2900,
		From = { "RendingPick", "GreatAxe" },
		Stats = { Attack = 45, Haste = 10 },
		Effect = { Kind = "ArmorPierce", Value = 0.35 },
		Text = "Your hits ignore 35% of the target's Armor",
		Icon = "rbxassetid://91543949753374",
	},
	SpellwardMantle = {
		Name = "Spellward Mantle",
		Tier = "Legendary",
		Category = "Defense",
		Cost = 2500,
		From = { "MoonCloak", "MoonRing" },
		Stats = { Health = 300, Resist = 40, Haste = 10 },
		Effect = { Kind = "Spellward", Value = 200, Refill = 15 },
		Text = "A shield takes the first 200 magic damage; it fills again after 15 seconds without magic damage",
		Icon = "rbxassetid://76723264550981",
	},
}

-- The start of a match: after the draft (Config.Draft) the heroes have `BuyTime` seconds to shop before the fight
-- begins. Until then nobody can attack, no minions come and no passive coins are paid; the match clock starts with the
-- fight. A match without a queue record (Studio) waits `WaitForPlayer` seconds for its first player. Without a draft
-- both teams' players are shown on their cards (VersusView) for `Versus` seconds once everyone has his hero, before the
-- buy phase starts (owner, 2026-10-31).
Config.Match = {
	BuyTime = 15,
	WaitForPlayer = 20,
	Versus = 4.5,
}

-- Leaving a match from the queue, as League of Legends' LeaverBuster (Docs/League_Reference.md; owner, 2026-12-04:
-- League's system as it is, its times tied to a game's length halved, as our matches last 10 to 15 minutes against
-- its 25 to 35). Leaving from the draft on, or `Idle.Remove` seconds without any input from the buy phase on (a
-- warning at `Idle.Warn`), flags him a leaver: a bot plays on with his hero, and he may come back as long as the match
-- runs. Back to the end and his team won, nothing counts against him; else the match is a loss, without its rewards,
-- and a strike. The first strike is a warning; each one more is the next of `Tiers`: a delay of `Delay` seconds before
-- each of his next `Games` searches (a party waits for its member's longest), or a `Lockout` of that many seconds from
-- every queue followed by tier `AfterLockout`'s delays. A match counts off a delay when it lasted `Counts` seconds and
-- he was not flagged in it. A strike falls off after `Forgive` seconds without leaving (Riot publishes nothing; our
-- pick). In Ranked a leaver gains `Ranked.Lp` less and loses that much more in his next `Ranked.Games` ranked matches
-- (Riot gives no number; our pick), and those of his team outside his party who lost get the LP back, once every
-- `RefundEvery` seconds.
Config.Leavers = {
	Idle = { Warn = 90, Remove = 150 },
	Tiers = {
		{ Delay = 60, Games = 1 },
		{ Delay = 300, Games = 5 },
		{ Delay = 600, Games = 5 },
		{ Delay = 900, Games = 5 },
		{ Lockout = 86400 },
		{ Lockout = 3 * 86400 },
		{ Lockout = 7 * 86400 },
		{ Lockout = 14 * 86400 },
	},
	AfterLockout = 4,
	Counts = 300,
	Forgive = 14 * 86400,
	Ranked = { Lp = 5, Games = 3 },
	RefundEvery = 7 * 86400,
}

-- The boosts, the objective on the plateau in the middle (BoostService, owner 2026-11-02), one at a time: the first
-- appears `FirstAt` seconds into the fight and is always `First`; after it they come in rounds of all of `Order`
-- shuffled, never the same twice in a row unless `Order` has only one. A boost floats `Float` studs over the plateau's top until the first hero
-- to touch it (within `Reach` studs) takes it, however long that takes. While a hero carries it, he gets its
-- `Carrier` and the rest of his team its `Team`, wherever they are: `Effect` "Damage" deals that share more, "Shield"
-- takes that share less, "Speed" walks that share faster, "Cooldown" shortens cooldowns by that share, and "Heal"
-- heals that share of his health every second. Every boost fades `Lasts` seconds after it was first taken, and the
-- next comes `Gap` seconds later. A carrier who dies drops it where he fell, for anyone to take; its time runs on.
-- Whenever one is taken, a banner (KillFeed) shows who took it, with `Texts` as seen by its taker, his team and his
-- enemies (%s its name) and under it the boost's `Own`, `Ally` or `Enemy` line ({carrier} and {team} its shares), and
-- another when it fades. The HUD shows everyone the next boost and when it comes from `Warn` seconds before (owner,
-- 2026-11-02: not the whole gap), and while one is carried its `Short` and the time left (Hud). Each has its own `Model` in ReplicatedStorage (from Meshy), floating in the Sun
-- Crown's warm light (BoostView) and over its carrier's head at `Worn` of its size (the thin, tall ones bigger, so
-- they read as well as the crown); its `Color` marks it in the HUD and on its banner. `Image` is the model from the
-- front (`ImageSize` pixels), worn by the taker's portrait on the banner, at `ImageScale` of its usual size if set, and
-- alone on the banner as it fades, at `FadeScale` if set.
Config.Boosts = {
	FirstAt = 30,
	Float = 4,
	Reach = 4,
	Lasts = 90,
	Gap = 60,
	Warn = 15,
	First = "SunCrown",
	-- Only the Sun Crown, every time (owner, 2026-11-23: one boost keeps it simple). The others stay in `List`, with
	-- their models and pictures, for later: { "SunCrown", "MoonShield", "WindGem", "StarHourglass", "LifeHeart" }.
	Order = { "SunCrown" },
	Texts = {
		Own = "YOU HAVE THE %s",
		Ally = "YOUR TEAM HAS THE %s",
		Enemy = "THE ENEMY HAS THE %s",
		Fades = "THE %s FADES",
	},
	List = {
		SunCrown = {
			Name = "Sun Crown",
			Effect = "Damage",
			Carrier = 0.15,
			Team = 0.08,
			Short = "DAMAGE UP",
			Own = "+{carrier} DAMAGE · TEAM +{team}",
			Ally = "+{team} DAMAGE",
			Enemy = "ENEMIES DEAL MORE DAMAGE",
			Color = Color3.fromRGB(255, 196, 64),
			Model = "SunCrown",
			Worn = 0.36,
			-- Art/Icons/Crown/SunCrownFront.png, Tools/render_crown_icon.py.
			Image = "rbxassetid://108877337730260",
			ImageSize = Vector2.new(484, 275),
			FadeScale = 0.85,
		},
		MoonShield = {
			Name = "Moon Shield",
			Effect = "Shield",
			Carrier = 0.15,
			Team = 0.08,
			Short = "DEFENCE UP",
			Own = "-{carrier} DAMAGE TAKEN · TEAM -{team}",
			Ally = "-{team} DAMAGE TAKEN",
			Enemy = "ENEMIES TAKE LESS DAMAGE",
			Color = Color3.fromRGB(150, 196, 255),
			Model = "MoonShield",
			Worn = 0.53,
			-- Art/Icons/Boosts/MoonShieldFront.png, Tools/render_crown_icon.py.
			Image = "rbxassetid://106959352956928",
			ImageSize = Vector2.new(394, 485),
			-- As high on the portrait as the Wind Gem (owner, 2026-11-02).
			ImageScale = 0.93,
		},
		-- The Wind Feather until the owner chose the winged gem for it (2026-11-02).
		WindGem = {
			Name = "Wind Gem",
			Effect = "Speed",
			Carrier = 0.2,
			Team = 0.1,
			Short = "SPEED UP",
			Own = "+{carrier} SPEED · TEAM +{team}",
			Ally = "+{team} SPEED",
			Enemy = "ENEMIES MOVE FASTER",
			Color = Color3.fromRGB(90, 222, 230),
			Model = "WindGem",
			Worn = 0.5,
			-- Art/Icons/Boosts/WindGemFront.png, the concept Art/Concepts/Boosts/wind_gem.png cut out (owner, 2026-11-02).
			Image = "rbxassetid://112514158247644",
			ImageSize = Vector2.new(450, 480),
		},
		StarHourglass = {
			Name = "Star Hourglass",
			Effect = "Cooldown",
			Carrier = 0.25,
			Team = 0.12,
			Short = "FASTER ABILITIES",
			Own = "{carrier} FASTER COOLDOWNS · TEAM {team}",
			Ally = "{team} FASTER COOLDOWNS",
			Enemy = "ENEMY ABILITIES COME BACK FASTER",
			Color = Color3.fromRGB(186, 120, 255),
			Model = "StarHourglass",
			Worn = 0.55,
			-- Art/Icons/Boosts/StarHourglassFront.png, Tools/render_crown_icon.py.
			Image = "rbxassetid://82010351024678",
			ImageSize = Vector2.new(298, 501),
			ImageScale = 0.9,
			FadeScale = 1.12,
		},
		LifeHeart = {
			Name = "Life Heart",
			Effect = "Heal",
			Carrier = 0.01,
			Team = 0.005,
			Short = "HEALING",
			Own = "HEAL {carrier} A SECOND · TEAM {team}",
			Ally = "HEAL {team} A SECOND",
			Enemy = "ENEMIES HEAL OVER TIME",
			-- A deep ruby, apart from the red team's colour.
			Color = Color3.fromRGB(232, 40, 72),
			Model = "LifeHeart",
			Worn = 0.45,
			-- Art/Icons/Boosts/LifeHeartFront.png, Tools/render_crown_icon.py.
			Image = "rbxassetid://91763991928043",
			ImageSize = Vector2.new(484, 471),
		},
	},
}

-- The calls on a hero's death (ProgressService, shown by KillFeed). One call per kill, the first that fits: FirstBlood
-- (the match's first kill), Quad, Triple and Double (the killer's kills each within `MultiWindow` seconds of the one
-- before; four is a whole team alone), Shutdown (the victim had `ShutdownStreak` kills or more without dying), the
-- killer's streak of kills without dying (`Streaks`, the highest reached), else Slain. A hero killed by a minion or a
-- Master is "Died". When a death leaves the victim's whole team down, Wipeout follows as a second call, after a Quad
-- as well. `Texts` is what the screen shows (Slain as AllySlain on the screens of the victim's team, as League's "an
-- ally has been slain"), `Tiers` how big (1 the plainest, 4 the biggest).
Config.Kills = {
	MultiWindow = 10,
	ShutdownStreak = 3,
	Streaks = {
		{ kills = 3, call = "OnFire" },
		{ kills = 5, call = "Unstoppable" },
		{ kills = 7, call = "Legend" },
	},
	Texts = {
		FirstBlood = "FIRST BLOOD!",
		Shutdown = "SHUTDOWN!",
		Wipeout = "WIPEOUT!",
		Quad = "QUAD KILL!",
		Triple = "TRIPLE KILL!",
		Double = "DOUBLE KILL!",
		OnFire = "ON FIRE!",
		Unstoppable = "UNSTOPPABLE!",
		Legend = "LEGEND!",
		Slain = "ENEMY SLAIN",
		AllySlain = "ALLY SLAIN",
		Died = "SLAIN",
		Own = "YOU HAVE BEEN SLAIN",
	},
	Tiers = {
		Slain = 1,
		AllySlain = 1,
		Died = 1,
		Own = 1,
		FirstBlood = 2,
		Double = 2,
		OnFire = 2,
		Shutdown = 3,
		Triple = 3,
		Unstoppable = 3,
		Wipeout = 4,
		Quad = 4,
		Legend = 4,
	},
}

-- Levels, as in League of Legends: when an enemy dies, the heroes of the other team within `Share` studs (and its
-- killer, wherever he is) share its XP evenly. `Steps` is the XP from each level to the next. Every level adds
-- `Health` and `Damage` of the hero's base, and a point to spend on raising M2, E or R one rank with the keys 1, 2 and 3
-- (`Upgrades`); the hero starts with one point at level 1. The combo (M1) and the dash are always there; M2, E and R
-- start unlearned (rank 0) and are learned with their first rank. A rank past the first adds `RankDamage` to its
-- ability's damage and takes `RankCooldown` off its cooldown; rank `n` of an ability needs the hero level
-- `Needs[key][n]`: as in League, a basic ability's rank is at most half the level rounded up, and the ultimate comes
-- at a third of `MaxLevel`. `MaxLevel` is the number of ranks, so every rank is full exactly at the top level.
Config.Progress = {
	MaxLevel = 12,
	Steps = { 120, 160, 200, 240, 280, 320, 360, 400, 440, 480, 520 },
	Share = 36,
	MinionXp = { Melee = 40, Spitter = 30 },
	HeroXp = 140,
	HeroXpPerLevel = 25,
	-- Damage on a hero counts for his kill this long.
	KillCredit = 10,
	Health = 0.08,
	Damage = 0.04,
	StartPoints = 1,
	MaxRank = 4,
	RankDamage = 0.2,
	RankCooldown = 0.1,
	Upgrades = { "M2", "E", "R" },
	Needs = {
		M2 = { 1, 3, 5, 7 },
		E = { 1, 3, 5, 7 },
		R = { 4, 6, 8, 10 },
	},
}

-- The team minions (concept G, rock creatures with crystals): a wave leaves both of a team's doorways on its own half,
-- down the doorway's side and through the middle (`Middle`), every
-- `WaveInterval` seconds, whether the last one still lives or not (owner, 2026-11-25: 30 again after trying 15), the first `FirstWave`
-- seconds after the fight began, and marches on the other team's Master, fighting the enemy heroes, minions and Master it
-- meets on the way. Only the last hit earns the bounty. Ranges are from edge to edge, speeds in studs a second (a hero
-- walks 16).
Config.Minions = {
	FirstWave = 10,
	WaveInterval = 30,
	-- Per doorway and wave, in marching order, down the doorway's own side; then its `Middle.Wave` through the middle.
	-- Two doorways a team, so twenty minions a wave in all (owner, 2026-11-30: three down the side, two through the
	-- middle).
	Wave = { "Spitter", "Spitter", "Spitter" },
	-- At most this many waves of a lane's minions alive at once (owner, 2026-11-25); the rest of a wave stays home.
	MaxWaves = 3,
	-- The middle (owner, 2026-11-25): each doorway's two middle minions (owner, 2026-11-30: two each side of the
	-- plateau) leave it after its side ones and turn in, in one go, to `Ahead` studs before their own dais'
	-- front, `Apart` studs off its middle on the doorway's side, so the two doorways' groups come by each other; each
	-- group then passes the plateau on its doorway's side, `Around` studs from the middle, and goes on to the enemy
	-- dais' front on that side.
	Middle = { Wave = { "Spitter", "Spitter" }, Ahead = 28, Apart = 6, Around = 25 },
	-- The lanes pass the east and west gates this far from the centre, between the cover arcs and the pillars.
	LaneRadius = 82,
	Radius = 1.8,
	Height = 5.2,
	-- A minion turns on an enemy hero or Master this close, and gives up the chase this far from where it left its path.
	Acquire = 18,
	Leash = 30,
	-- An enemy hero who attacks a hero this close to a minion becomes its target, for this many seconds.
	CallForHelp = 18,
	CallTime = 3,
	-- Minions do this share of their damage to a Master.
	VsMaster = 0.5,
	-- Every hop lands on the sand with the footsteps of this pack's sounds (Shared.PackSounds), this loud: softer than
	-- a hero's step, as there are many of them.
	Steps = { Pack = "GreataxeBerserker", Volume = 0.25 },
	-- Each team's minions' painted portrait, the killer's in the kill feed when a minion fells a hero (made as the
	-- heroes' are, Art/Portraits: the red one from a Play screenshot of a red minion, the blue one that recoloured
	-- with Tools/team_recolor.py --no-skin); `Face` is the square round its body and crystals.
	Portraits = {
		Red = { Image = "rbxassetid://82001793757256", Face = { 150, 40, 880 } },
		Blue = { Image = "rbxassetid://121972646515298", Face = { 150, 40, 880 } },
	},
	-- A Melee minion's bite is physical damage, a Spitter's spit magic (Config.Items: Armor and Resist).
	Kinds = {
		Melee = { Health = 450, Damage = 12, Interval = 1.25, Range = 1.2, Speed = 11, Bounty = 23, Magic = false },
		Spitter = {
			Health = 280,
			Damage = 22,
			Interval = 1.6,
			Range = 18,
			Speed = 11,
			Bounty = 23,
			SpitSpeed = 45,
			Magic = true,
		},
	},
}

-- The heroes. Each looks like a Roblox R15 avatar put together from catalog items (Docs/Third_Party.md): a classic
-- shirt and pants, hair, a face accessory, a hat or hood and a cape when he has them (`HatAccessory`, `BackAccessory`),
-- and one skin colour on every body part. Faces come from the catalog too: R15
-- heads are dynamic heads, on which a Decal face does not render. Every player plays the hero he picked in the draft
-- (`DefaultHero` when there is none), and comes back on a spawn pad after dying (Config.Respawn).
--
-- A hero moves and attacks with the motions of a bought animation pack (`Pack`, a folder in ReplicatedStorage with the
-- pack's player and rig, Docs/Third_Party.md). The pack's rig has the R15 proportions of BodyTypeScale 0 and
-- ProportionScale 0, so the hero's body has them too, and wears the pack's weapons (`Weapons`, from the rig's
-- Components). `Motions` names the pack's clips the hero moves with; `Death` is the pack's own fall, which carries his
-- weapons down with him and is held once it ends.
--
-- The kit: M1 a combo of hits, M2, E and R abilities. Times are seconds into the motion at speed 1 (`Speed` plays it
-- faster), ranges in studs from the hero to the target's edge, angles the cone's full width in degrees. Every hit
-- lands at its time in the motion, on the server. For every hero, every swing, shot and throw goes where the crosshair
-- points, upwards and downwards as well (owner, 2026-10-29); a leap lands on the spot aimed at, a dash keeps to the
-- ground. Indicators (design 06): "Arrow" (a skillshot), "Zone" (a range
-- round the hero and the spot aimed at), "Cone", "Ring" (what a slam round him reaches). A combo hit with a `ProjectileSpeed` is a shot instead of a swing,
-- out of the hand on its `Side` (1 his right, -1 his left) of a weapon in each, or `Count` shots fanned over
-- `Spread` degrees, one out of each hand;
-- a combo hit's `Recover` is the seconds after its hit before the next. Combo hits may share one clip, each playing
-- only its part of it, from its `From` (its `Again` when the combo comes round to it) to its `Until` (seconds into it),
-- its `Hit` counted from the clip's start. A "Throw" lets go at its `Release` (or each of its
-- `Releases`), its motion played at its `Speed`, `Count` projectiles fanned over `Spread` degrees; each stops at the first enemy in its way, or with
-- `Pierce` strikes everyone it passes once; a shot of a weapon that flies itself back (Projectile.Returns) with a `Back`
-- strikes everyone on its way back too, with that share of its damage, once each and only once it has left those it was
-- still in as it turned (CombatService), a seeking one turning as far as its Range from where it left once it is
-- through its enemy; with `ShotsFrom = "Hand"` they are seen leaving the hand that holds his weapon
-- rather than where his shots leave him (HeroControls). With a `Seek` its projectiles turn on their way (`Turn`
-- radians a second, HeroKit.seek) each towards an enemy within its Range and `Angle` (degrees across, the cone
-- indicator's) with no wall between, heroes only while there is one, the nearest first and round again when there are
-- fewer (HeroKit.seekShare), each
-- striking for itself and through the others on its way to its own, or all towards the crosshair when there is none; they hang `Split` seconds where they split from
-- his weapon first, those of the fan's sides sliding out to his left and right (HeroControls). Its `Turns` (degrees to his right, one a release) turn each
-- release from the crosshair where its motion swings his weapon across, so they go where it points. A Throw's
-- `Summon` calls up fire round him in its motion till its Release (FireEffects.summon, HeroControls): from `From` a
-- ring of fire `Radius` studs round him and the part of his weapons named by its `Weapon` trailing fire, from
-- `Circle` `Flames` balls of fire circling him at `Height`, `Turns` times round, and from `Gather` gathering on that
-- part's tip, where his projectile leaves (his Projectile's `From`). A "Dash" without `Damage` only moves him, and `Trail = false` leaves out
-- the shadow along its way; its `Shot` is a projectile he lets go on the way, at `Release` seconds into its motion.
-- With a `Slash` those he passed are struck only when his weapon cuts, `Time` seconds into its motion (after `Move`),
-- together with everyone within its `Range` of where he lands.
-- A "Leap"'s `Swings` strike all round him before he lands, at each of their `Hits` (`Damage`, `Ratio`, `Range`),
-- or after it, holding him till `Busy`; without `Damage` his landing strikes no one and shows no shockwave, and its
-- `Radius` is where his swings reach round the spot. With `InPlace` its motion plays without its own travel over the
-- ground, as the game carries him; with a `Rise` the game lifts him as an Ascend does (HeroKit.lift) on his way, its
-- motion played `InPlace = "Grounded"`, so a clip that leaps high stays in his camera's view. A leap that lifts him
-- goes over the ground only from its `Takeoff`; with `Dive` straight from his hang at the spot, ever faster
-- (HeroKit.leapAlong). With `Wings` (WingEffects: `Span`, `Color`) wings of light carry him up, beating at its
-- `Flaps`, its motion played at `MotionSpeed` till its `Spin` takes over: that clip from `From`, again from there each
-- time it reaches `To` (`Loops` times), then on to its end, reaching its `Hit` as he lands (HeroControls).
-- A `Guard` (a Flurry's at its `Slam`, a Leap's where he lands) braces him: he takes `Share` less damage for `Time`
-- seconds (Damage.mitigated), with an iron sheen round him.
-- With `Mirror` a key's `Motion` plays left for right (Shared.Motion), its body only, not the pack's weapons.
-- A `Grounded` dash cast in the air (a jump pad's flight) brings him down to the ground below him in its windup and
-- charges along it, as a leap comes down (HeroKit.grounded).
-- A "Strike" keeps him where he stands and strikes the spot aimed at (up to `Range` away) at each of its `Strikes`
-- (seconds from the cast), everyone within `Radius` of it, from the sky (LightningEffects); his motion itself strikes
-- no one. A `Hold` plays its motion at `Speed` from `From` to `To` seconds into the clip, a moment drawn out. A
-- Strike's `Knockback` throws those its first strike reaches away from the spot. One that `Erupt`s strikes from the
-- ground instead (IceEffects, HeroControls): his Projectile that Returns goes into the ground at `Dive`, bursts up out
-- of it on the spot at the first strike on a pillar of ice `Height` studs tall, grown `Grow` times, which shatters at
-- `Shatter`, and comes back to his hand over `Back` seconds. One that `Roll`s sends his pair of Projectiles that Return
-- through the ground instead (RiftEffects, HeroControls): out of his hands at `From`, down into the ground before him
-- at `Release`, `Gap` studs apart, grown `Grow` times and sunk `Sink` of their height, rolling to the spot by the first
-- strike, cutting a rift, and back to his hands over `Back` seconds; they strike everyone within `Width` of either on
-- the way once for their own `Damage` and `Ratio`. A Strike's `Busy` keeps him in it till that many seconds, when its
-- motion goes on past its last strike.
-- A "Flurry" with `Zap` shoots lightning from the point of his weapon at each of its `Hits` (LightningEffects.zap),
-- each at one enemy the sweep reaches, the nearest `Targets` taking them in turn, heroes only while it reaches one
-- (HeroKit.zapTarget), or straight
-- ahead to its `Range` when it reaches no one. A Flurry's `Beam` is a laser beam `Width` studs thick from his upper
-- body along its sweep, from `From` to `To` seconds into its motion (HeroControls). A Flurry's `Orbit` sends his
-- Projectile that Returns out of his hand at `From` (out over `Out` seconds) to circle `Radius` studs round him at
-- `Height`, `Turns` times round at one speed (less than 0 the other way) with his spin in the clip, till `To` and back
-- over `Back` seconds; a pair (one in each hand) on opposite sides of him, the left one `Lag` seconds after the right;
-- its Hits reach all round him (Angle 360, Range a little past Radius). Every one of a Flurry's `Hits` from
-- its `Slam` on strikes the ground: SlamDamage all round him, SlamRadius studs, with a shockwave. Its `Pulses` (seconds
-- into its motion) are smaller waves through the ground after, each striking everyone within SlamRadius for
-- PulseDamage (with PulseRatio).
-- An "Ascend" plays its `Motion` and then its `Then`, lifting him off the ground meanwhile (HeroKit.lift), and lets
-- one projectile go at `Release`, `OrbScale` times his usual orb, which bursts over `Blast` studs where it stops.
-- A "Rain" lifts him as an Ascend does, its `Motion` played Grounded and its `Then` from `ThenAt`, and from `From` to
-- `To` seconds every `Every` strikes everyone within `Radius` of the spot aimed at as he cast it (up to `Range` away),
-- under falling laser beams (HeroControls).
-- A "Vanish" makes him unseen by his enemies for `Duration` seconds (his "Hidden" attribute, the client's Vanish), and
-- faint to his own team, till he attacks again; no hero's attack strikes him meanwhile. He stands still for its first `Cast`
-- seconds, its motion cut off at `Stop`, and then runs `Haste` times as fast while he stays unseen.
-- A "Fury" works him up: he stands for its first `Cast` seconds, its motion played at `Speed` and cut off at `Stop`
-- (seconds), and for `Duration`
-- seconds from the cast walks `Haste` times and swings his M1 combo `AttackSpeed` times as fast (Items, his actor's
-- "FuryHaste" and "FuryAttack"), and every hit of his strikes `Power` times as hard (his actor's "FuryPower",
-- Damage.outgoing), in a burning aura of its `Color` (his character's "Fury", FuryEffects). Bots use it
-- on a hero within its `Range`.
-- A "Snipe" brings up a rifle and looks through its scope; a click fires one bullet across the arena (Corvin's R).
-- `Projectile` is how his projectiles look in flight: a component of his pack, `Turn`ed to fly point first; with
-- `From` seen leaving the far end of that weapon or part of his weapons as the clip holds it, or that bone of them (a
-- kit's `ShotsFrom` may name another). With `Returns` the component is the weapon he holds itself: it leaves his hand,
-- comes back into it after it stops, and is not seen in his hand meanwhile; a pair of components (`{ right, left }`)
-- is a weapon in each hand, a fan's projectiles on his right side the first, on his left the second. `Frost` (a
-- colour) dresses it in icy starlight instead of a trail; `Stars` (a colour) leaves little stars behind it. With
-- `Fire` it is a ball of fire (FireEffects.fireball) instead of a component. With `ThroughAll` it flies on through the ground, walls and everything else in its
-- way, and seeks enemies behind them too. With `Gun`
-- they are a gun's
-- rounds (GunEffects: "Revolver", "Bomb", "Rifle"), with a flash at the barrel and a strike where they stop; a kit's
-- `Round` names its own.
--
-- In the armory his class's build is recommended (Config.ClassBuilds), or his own `Build` when he has one.
--
-- In the menu (the lobby): `Role` is his class (Config.Classes), `Description` his line on the cards. A `Starter`
-- hero is every player's from the start; one with a `Price` is sold for gems (Config.Gems) in the heroes' shop
-- (Shared.HeroShop),
-- and an `Exclusive` one only comes from the season pass (Config.Pass) and is never sold. The starters are one of
-- each class (owner, 2026-11-30): Mavorak, Rowan, Renka, Kaeda and Haldrek. `Showcase` is how he stands
-- on the menu's podium, in 3D in the hall (owner, 2026-10-28): the clip he holds there, the degrees he stands `Turn`ed
-- when that clip looks aside, and the colour of his aura, which with `Fire` burns under dark smoke and with `Dust` is
-- sand and dust thrown up round him, nothing of it glowing; his transformation
-- and the podium's runes take the same colour; with `Aura = false` he transforms in white and the runes stay the
-- podium's plain gold (owner, 2026-11-05).
-- Every hero gets one, a pose from his own pack as Shadowren's weapon pose. `Enter` is the move he makes when he lands
-- on the podium after the transformation (owner, 2026-10-31, each chosen on the podium), facing the camera: its clip
-- played at `Speed` `From` that many seconds in (its start without) `Until` that many (its end without), short so it
-- ends soon after the transformation's sound (owner, 2026-11-01), and `Then` either "Breathe" (he keeps that
-- frame, breathing) or "Pose" (he steps into his pose, the left foot in `Step` seconds and then the right in
-- `StepRight`, as long without, turning to his `Turn` as he steps, with no standing up from a crouch; with `Hold` he
-- first keeps that frame, breathing, that many seconds). With `Low` he stands no taller in it than in his pose.
Config.Heroes = {
	Shadowren = {
		Role = "Assassin",
		Description = "Strikes from the shadows and vanishes.",
		Price = 650,
		-- His entrance goes into the pose he keeps (owner, 2026-11-01); before, it was his looks at his daggers, both
		-- and then one: { Motion = "RA-SHD-072", From = 1.3, Until = 3.8, Then = "Pose", Step = 0.38, StepRight = 0.24 }.
		Showcase = {
			Motion = "RA-SHD-076",
			Enter = { Motion = "RA-SHD-075", Then = "Breathe" },
			Aura = Color3.fromRGB(146, 64, 236),
		},
		Health = 900,
		-- His kit deals physical damage, growing with Attack (each key's `Ratio` of it, Config.Items).
		Scales = "Attack",
		Look = {
			Shirt = 13403820292,
			Pants = 10703036251,
			HairAccessory = "123654118197750",
			FaceAccessory = "97583676955915",
			-- The face accessory is a mask round the whole head, so the head under it is hidden.
			HideHead = true,
			Skin = Color3.fromRGB(20, 20, 22),
		},
		-- The hero's painted portrait (Art/Portraits, Meshy image-to-image from a screenshot of the hero in the style of
		-- design 07's cards), the same for everyone who plays him; `Face` is the square round his head and shoulders, in
		-- the image's pixels, for the HUD.
		Portrait = { Image = "rbxassetid://71875745938433", Face = { 190, 40, 620 } },
		-- The ability bar's icons per key (Art/Icons/Shadowren, each a GenerateImage drawing on green in
		-- Art/Icons/keyed/Shadowren, keyed by Tools/key_icons.py --glow).
		Icons = {
			M1 = "rbxassetid://76266948792174",
			M2 = "rbxassetid://113004879139290",
			E = "rbxassetid://73253955950887",
			R = "rbxassetid://84723458776390",
			Dash = "rbxassetid://72946588578679",
		},
		-- His attacks' video in the heroes' cards, as Renka's (.local/recordings/shadowren/shadowren.mp4).
		Preview = {
			Video = PREVIEWS_2,
			From = 153.65,
			Length = 22.85,
			Starts = { M1 = 0, M2 = 5.55, E = 10.7, R = 14.37, Dash = 20.13 },
			Lines = {
				M1 = "Two quick dagger cuts, then a spin that strikes all around him.",
				M2 = "Leaps onto the spot and lands in a ring of shadow.",
				E = "Throws a shadow dagger at the first foe in its way.",
				R = "Fast sweeps before him, ending in a slam of shadow all around him.",
				Dash = "Lunges through the shadows, cutting everyone he passes.",
			},
		},
		Pack = "ShadowDuelist",
		Weapons = { "DaggerRight", "DaggerLeft" },
		-- His thrown dagger in flight (HeroControls): the pack's left dagger, spinning end over end in shadow.
		Projectile = {
			Component = "DaggerLeft",
			Spin = 22,
			Turn = CFrame.Angles(-math.pi / 2, 0, 0),
			Trail = { Color3.fromRGB(120, 60, 200), Color3.fromRGB(20, 10, 40) },
			Glow = Color3.fromRGB(120, 60, 200),
			Burst = true,
		},
		Motions = {
			Idle = "RA-SHD-015",
			Run = "RA-SHD-005",
			RunLeft = "RA-SHD-006",
			RunRight = "RA-SHD-007",
			Back = "RA-SHD-002",
			Takeoff = "RA-SHD-011",
			Air = "RA-SHD-012",
			Land = "RA-SHD-013",
			Death = "RA-SHD-033",
		},
		Kit = {
			M1 = {
				Kind = "Combo",
				Speed = 1.25,
				Ratio = 0.6,
				-- The combo starts again after this long without a swing.
				Reset = 1.5,
				Hits = {
					{ Motion = "RA-SHD-024", Hit = 0.40, Damage = 30, Range = 6, Angle = 110 },
					{ Motion = "RA-SHD-023", Hit = 0.35, Damage = 35, Range = 6, Angle = 110 },
					-- The turning sweep hits all round him.
					{ Motion = "RA-SHD-044", Hit = 1.13, Damage = 60, Range = 7, Angle = 360 },
				},
			},
			-- A leap to the spot aimed at, landing in a ring of damage.
			M2 = {
				Kind = "Leap",
				Motion = "RA-SHD-058",
				Indicator = "Zone",
				Cooldown = 7,
				Range = 14,
				Radius = 8,
				Damage = 90,
				Ratio = 1,
				-- He leaves the ground and lands at these times.
				Takeoff = 0.33,
				Land = 1.55,
			},
			-- A shadow dagger thrown from the left hand, which hits the first enemy in its way.
			E = {
				Kind = "Throw",
				Motion = "RA-SHD-035",
				Indicator = "Arrow",
				Cooldown = 8,
				Release = 0.4,
				ProjectileSpeed = 90,
				Range = 40,
				Width = 2,
				Damage = 110,
				Ratio = 1.1,
			},
			-- Fast sweeps in a cone ahead of him.
			R = {
				Kind = "Flurry",
				Motion = "RA-SHD-071",
				Indicator = "Cone",
				Cooldown = 40,
				Hits = { 0.27, 0.43, 0.60, 0.97, 1.57, 2.13 },
				-- He comes down from his leap and strikes the ground, in a shockwave of shadow: that hit, the kit's
				-- strongest, deals SlamDamage (with SlamRatio) all round him, SlamRadius studs (the shockwave's shade);
				-- the sweeps before it deal Damage in the cone where he faces at each.
				Slam = 2.13,
				SlamRadius = 12,
				SlamDamage = 120,
				SlamRatio = 1,
				Damage = 24,
				Ratio = 0.2,
				Range = 10,
				Angle = 70,
			},
			-- A low lunge through the shadows to where he aims (Shift), nicking every enemy he passes through once.
			Dash = {
				Kind = "Dash",
				Motion = "RA-SHD-059",
				Speed = 1.3,
				Cooldown = 5,
				Range = 16,
				Width = 4,
				Damage = 20,
				Ratio = 0.3,
				-- He moves from Start to Move seconds after the press, and the lunge fades out at Stop.
				Start = 0.04,
				Move = 0.34,
				Stop = 0.55,
			},
		},
	},
	Rowan = {
		Role = "Archer",
		Description = "Rains arrows on his foes from afar.",
		Starter = true,
		Showcase = {
			Motion = "RA-RNG-014",
			-- Drawing his bow (owner, 2026-11-01: shorter than the flourish he had).
			Enter = { Motion = "RA-RNG-016", Then = "Breathe" },
			Aura = Color3.fromRGB(110, 200, 120),
		},
		Health = 760,
		Scales = "Attack",
		Look = {
			Shirt = 6985101011,
			Pants = 102410804434863,
			HairAccessory = "136456876434698",
			-- An animated head with a cool, striking anime stare.
			Head = 71608108882725,
			Mood = 14618207727,
			Skin = Color3.fromRGB(232, 196, 168),
		},
		-- His bow drawn at the viewer in a sunset field, green wind round the arrow, his face from Play shots
		-- (Art/Portraits/concepts/rowan_face_sheet.png; Art/Portraits/rowan.png = concepts/rowan_v8_green.png,
		-- owner 2026-11-05).
		Portrait = { Image = "rbxassetid://87114919963570", Face = { 180, 20, 620 } },
		Icons = {
			M1 = "rbxassetid://74397042098977",
			M2 = "rbxassetid://94119815193611",
			E = "rbxassetid://113948018234539",
			R = "rbxassetid://117092938457390",
			-- Rowan himself hopping out of green wind (the bow alone of before: rbxassetid://104572602673907,
			-- Art/Icons/Rowan/Dash_bow.png).
			Dash = "rbxassetid://101776187267573",
		},
		-- His attacks' video in the heroes' cards, as Renka's (.local/recordings/rowan/final/rowan.mp4).
		Preview = {
			Video = PREVIEWS_1,
			From = 88.283,
			Length = 21.1,
			Starts = { M1 = 0, M2 = 5.67, E = 10.23, R = 14.18, Dash = 18.33 },
			Lines = {
				M1 = "Quick arrows at the foe in front of him.",
				M2 = "Draws his bow full and looses a heavy arrow through everyone in its line.",
				E = "Five arrows in quick succession at the foe ahead.",
				R = "A fan of seven arrows that fly through everyone before him.",
				Dash = "Dashes forward and shoots an arrow at the foe ahead.",
			},
		},
		Pack = "Ranger",
		-- The bow and the arrow are skinned to the pack's bones, the quiver is rigid on his back (Shared.Motion).
		Weapons = { "Bow", "Arrow", "Quiver" },
		-- His arrows in flight (HeroControls): the pack's arrow, point first (its +X), with a streak of leaf-green wind
		-- behind it and a soft green light, as on his icons.
		Projectile = {
			Component = "Arrow",
			Turn = CFrame.Angles(0, math.pi / 2, 0),
			Trail = { Color3.fromRGB(176, 236, 92), Color3.fromRGB(84, 160, 42) },
			TrailHalf = 0.18,
			TrailFade = 0.25,
			Glow = Color3.fromRGB(150, 230, 90),
		},
		Motions = {
			Idle = "RA-RNG-015",
			Run = "RA-RNG-005",
			RunLeft = "RA-RNG-006",
			RunRight = "RA-RNG-007",
			Back = "RA-RNG-002",
			Takeoff = "RA-RNG-011",
			Air = "RA-RNG-012",
			Land = "RA-RNG-013",
			Death = "RA-RNG-030",
		},
		-- The times below are when the pack's clips let the arrow go (its opacity), seconds at speed 1.
		Kit = {
			-- One shot per click, at the first enemy in its way. About three quarters of Shadowren's combo damage per
			-- second (48 against 67), as the price of hitting from 34 studs instead of 6.
			M1 = {
				Kind = "Combo",
				Speed = 0.8,
				Ratio = 0.5,
				Reset = 1.5,
				Hits = {
					{ Motion = "RA-RNG-036", Hit = 0.40, Damage = 30, Range = 34, ProjectileSpeed = 110, Width = 1.5 },
				},
			},
			-- A drawn-out heavy shot that goes through everyone in its line.
			M2 = {
				Kind = "Throw",
				Motion = "RA-RNG-040",
				Indicator = "Arrow",
				Cooldown = 8,
				Release = 0.867,
				ProjectileSpeed = 130,
				Range = 45,
				Width = 2,
				Pierce = true,
				Damage = 120,
				Ratio = 1.2,
			},
			-- Five arrows in quick turn, each where he aims as it goes. All five a little more than Shadowren's dagger
			-- (130 against 110), as they must all hit over more than a second.
			E = {
				Kind = "Throw",
				Motion = "RA-RNG-041",
				Indicator = "Arrow",
				Cooldown = 10,
				Releases = { 0.300, 0.633, 0.900, 1.100, 1.333 },
				ProjectileSpeed = 110,
				Range = 38,
				Width = 1.5,
				Damage = 26,
				Ratio = 0.25,
			},
			-- A somersault, and at its top a fan of arrows that each go through everyone they meet; each enemy is
			-- struck once, by the first arrow of the fan to reach him. Less on one enemy than Shadowren's ultimate
			-- (160 against 240), as it reaches many from afar.
			R = {
				Kind = "Throw",
				Motion = "RA-RNG-048",
				Indicator = "Cone",
				Cooldown = 40,
				Release = 0.967,
				Count = 7,
				Spread = 60,
				ProjectileSpeed = 100,
				Range = 40,
				Width = 2,
				Pierce = true,
				Damage = 160,
				Ratio = 1.2,
			},
			-- A quick hop to where he aims (Shift), shooting an arrow that way in the air.
			Dash = {
				Kind = "Dash",
				Motion = "RA-RNG-058",
				Speed = 1.2,
				Cooldown = 6,
				Range = 14,
				Width = 3,
				Trail = false,
				Start = 0.08,
				Move = 0.55,
				Stop = 0.7,
				Shot = { Release = 0.30, Damage = 35, Ratio = 0.4, Range = 34, ProjectileSpeed = 110, Width = 1.5 },
			},
		},
	},
	Mavorak = {
		Role = "Mage",
		Description = "Hurls dark magic from his staff.",
		Starter = true,
		-- His entrance draws his staff and he keeps its last frame, facing the camera (owner, 2026-11-01). Before, he
		-- stepped after it into his ready stance, which looks aside, turned (Turn) until his face nearly met the camera:
		-- { Motion = "RA-ELM-064", Speed = 0.6, Then = "Pose", Hold = 0.6, Step = 0.36, Low = true }.
		Showcase = {
			Motion = "RA-ELM-017",
			Turn = -28,
			Enter = { Motion = "RA-ELM-014", Then = "Breathe" },
			Aura = Color3.fromRGB(150, 70, 230),
		},
		Health = 720,
		-- His kit deals magic damage, growing with Magic (Config.Items).
		Scales = "Magic",
		Look = {
			Shirt = 2715706272,
			Pants = 2715707499,
			-- Long black hair falling from under his hood, as on his portrait.
			HairAccessory = "15796404798",
			HatAccessory = "127306972712760",
			BackAccessory = "13374923791",
			-- Rowan's skin under an animated head with purple cyber eyes in shadow.
			Head = 80336341746719,
			Mood = 14618207727,
			Skin = Color3.fromRGB(232, 196, 168),
		},
		Portrait = { Image = "rbxassetid://82768668500650", Face = { 235, 40, 620 } },
		-- The ability bar's icons per key (Art/Icons/Mavorak, each a GenerateImage drawing on green in
		-- Art/Icons/keyed/Mavorak, keyed by Tools/key_icons.py --glow).
		Icons = {
			M1 = "rbxassetid://131342780006544",
			M2 = "rbxassetid://95895466142267",
			E = "rbxassetid://126999387085945",
			R = "rbxassetid://113799512510557",
			Dash = "rbxassetid://134137025780012",
		},
		-- His attacks' video in the heroes' cards, as Renka's (.local/recordings/mavorak/final/mavorak.mp4).
		Preview = {
			Video = PREVIEWS_1,
			From = 63.683,
			Length = 24.6,
			Starts = { M1 = 0, M2 = 5.37, E = 10.57, R = 14.93, Dash = 21.88 },
			Lines = {
				M1 = "Three bolts of dark magic at the foe in front of him.",
				M2 = "Slams his staff down, blasting everyone around him.",
				E = "Hurls three bolts of dark magic, fanned out before him.",
				R = "Rises into the air, then crashes down in a blast on everyone around him.",
				Dash = "Dashes forward and fires a bolt of dark magic at the foe ahead.",
			},
		},
		Pack = "Elementalist",
		-- The staff hangs from his right hand (Tools/keyframe_pack.py).
		Weapons = { "Staff" },
		-- His spells in flight (HeroControls): a dark vortex.
		Projectile = {
			-- No ball but a dark vortex (owner 2026-10-30): two near-black vortices with violet arms turning against
			-- each other in crackling energy, about `Size` times 3.2 studs across, leaving dark smoke and violet
			-- sparks behind (HeroControls' projectileModel).
			Orb = { Size = 1.1, Color = Color3.fromRGB(150, 40, 255), Swirl = true },
			Trail = { Color3.fromRGB(140, 40, 230), Color3.fromRGB(10, 0, 20) },
			TrailHalf = 0.4,
			Glow = Color3.fromRGB(120, 30, 220),
			Burst = true,
		},
		Motions = {
			Idle = "RA-ELM-017",
			Run = "RA-ELM-005",
			RunLeft = "RA-ELM-006",
			RunRight = "RA-ELM-007",
			Back = "RA-ELM-002",
			Takeoff = "RA-ELM-011",
			Air = "RA-ELM-012",
			Land = "RA-ELM-013",
			Death = "RA-ELM-028",
		},
		-- The times are where the staff or a hand thrusts forward, or the staff strikes the ground, in the pack's
		-- clips (measured on the hero; the pack's sound markers fall there too).
		Kit = {
			-- Three orbs in turn, each at the first enemy in its way: a staff swing, a push of both hands and a
			-- sweeping cast, the last the hardest. A little under Rowan's damage a second (46 against 48), from a little
			-- less far: a mage's strength is in his spells (owner, 2026-10-30).
			--
			-- His Ratios are lower than the others' as Magic comes about twice as fast from items as Attack (Spell Tome
			-- 20 against Iron Sword's 10, Stormcrown 90 against Eclipse Edge's 55), so he grows as fast as they do.
			M1 = {
				Kind = "Combo",
				Speed = 1.2,
				Ratio = 0.35,
				Reset = 1.5,
				Hits = {
					{
						Motion = "RA-ELM-020",
						Hit = 0.30,
						Recover = 0.25,
						Damage = 26,
						Range = 30,
						ProjectileSpeed = 90,
						Width = 2,
					},
					{
						Motion = "RA-ELM-034",
						Hit = 0.37,
						Recover = 0.30,
						Damage = 30,
						Range = 30,
						ProjectileSpeed = 90,
						Width = 2,
					},
					{
						Motion = "RA-ELM-041",
						Hit = 0.45,
						Recover = 0.40,
						Damage = 40,
						Range = 30,
						ProjectileSpeed = 90,
						Width = 2,
					},
				},
			},
			-- He swings his staff up and strikes it into the ground: a shockwave of dark magic strikes everyone
			-- round him at once (owner, 2026-10-30), SlamRadius studs, as far as the shockwave's shade (Range).
			M2 = {
				Kind = "Flurry",
				Motion = "RA-ELM-053",
				Indicator = "Ring",
				Cooldown = 9,
				Hits = { 0.75 },
				Slam = 0.75,
				SlamRadius = 12,
				SlamDamage = 120,
				SlamRatio = 0.8,
				Damage = 120,
				Ratio = 0.8,
				Range = 12,
				Angle = 360,
			},
			-- Three orbs fanned out ahead of him: strong on a group, mostly one of them on a single foe.
			E = {
				Kind = "Throw",
				Motion = "RA-ELM-062",
				Indicator = "Cone",
				Cooldown = 10,
				Release = 0.53,
				Count = 3,
				Spread = 30,
				ProjectileSpeed = 90,
				Range = 34,
				Width = 2,
				Damage = 80,
				Ratio = 0.5,
			},
			-- He rises into the air (Motion), gathers a great orb over his head while he hangs there (Then) and
			-- hurls it where he aims (owner, 2026-10-30): it bursts at the first enemy, wall or floor it meets, or at
			-- the end of its range, striking everyone within Blast studs of it.
			R = {
				Kind = "Ascend",
				Motion = "RA-ELM-050",
				Then = "RA-ELM-060",
				Indicator = "Arrow",
				Cooldown = 40,
				-- He rises Rise studs from RiseStart to RiseEnd seconds after the cast, comes down from Fall and
				-- stands again at Land; the orb leaves his hands at Release, as he flings his arms open (Then's 1.70
				-- seconds, its fastest move, owner 2026-10-30).
				Rise = 6,
				RiseStart = 0.1,
				RiseEnd = 1.1,
				Release = 3.0,
				Fall = 3.95,
				Land = 4.35,
				ProjectileSpeed = 70,
				Range = 45,
				Width = 4,
				-- How much larger than his other orbs it is.
				OrbScale = 4,
				Blast = 10,
				-- The game's hardest blow, to everyone in the blast, as he hangs still for three seconds before it
				-- and anyone can step out of its way (owner, 2026-10-30): more than Shadowren's 240 on one foe.
				Damage = 320,
				Ratio = 1,
			},
			-- A quick blink to where he aims (Shift), in a trail of shadow, letting one orb go that way as his hands
			-- rise (owner 2026-10-30); as much as Rowan's arrow in his hop.
			Dash = {
				Kind = "Dash",
				Motion = "RA-ELM-050",
				Speed = 1.5,
				Cooldown = 6,
				Range = 14,
				Width = 3,
				Start = 0.05,
				Move = 0.3,
				Stop = 0.5,
				Shot = { Release = 0.30, Damage = 35, Ratio = 0.25, Range = 30, ProjectileSpeed = 90, Width = 2 },
			},
		},
	},
	-- A grim reaper with a great scythe (owner, 2026-10-31). His keys are the owner's first choice from the pack, to
	-- be changed once he has seen every clip in the showroom (Tools/Showroom/scythe_wielder_showroom.luau).
	Mortael = {
		Role = "Warrior",
		Description = "Reaps all around him with his great scythe.",
		Price = 850,
		-- Facing ahead with his scythe held low beside him (owner, 2026-10-31; RA-SCW-015 before).
		-- Facing ahead with his scythe held low beside him (owner, 2026-10-31; RA-SCW-015 before).
		Showcase = {
			Motion = "RA-SCW-014",
			Enter = { Motion = "RA-SCW-064", From = 4.4, Until = 6.5, Then = "Breathe" },
			Aura = Color3.fromRGB(255, 104, 24),
			Fire = true,
		},
		-- His leaps land in fire and his dash leaves a trail of it, instead of shadow (FireEffects).
		Effects = "Fire",
		-- A warrior stands in the fight: more than the assassin's 900.
		Health = 1100,
		Scales = "Attack",
		Look = {
			Shirt = 108579446832597,
			Pants = 112462572964483,
			-- A skull under a hood, which covers the whole head.
			HatAccessory = "133981153383131",
			BackAccessory = "86936824034786",
			HideHead = true,
			Skin = Color3.fromRGB(222, 214, 196),
		},
		Portrait = { Image = "rbxassetid://90289952486206", Face = { 100, 30, 620 } },
		-- The ability bar's icons per key (Art/Icons/Mortael, each a GenerateImage drawing on green in
		-- Art/Icons/keyed/Mortael, keyed by Tools/key_icons.py --glow).
		Icons = {
			M1 = "rbxassetid://111241458886845",
			M2 = "rbxassetid://81040759913794",
			E = "rbxassetid://92512918709031",
			R = "rbxassetid://97464825397698",
			Dash = "rbxassetid://115904017856160",
		},
		-- His attacks' video in the heroes' cards, as Renka's (.local/recordings/mortael/mortael.mp4).
		Preview = {
			Video = PREVIEWS_2,
			From = 125.083,
			Length = 28.567,
			Starts = { M1 = 0, M2 = 6.07, E = 11.28, R = 17.23, Dash = 25.1 },
			Lines = {
				M1 = "Three wide, heavy sweeps of his scythe.",
				M2 = "Four wide sweeps of his scythe before him.",
				E = "Cuts all around him, then leaps high and comes down scythe first.",
				R = "Spins up a ring of fire around him and hurls it as a great fireball.",
				Dash = "A leaping cut to the spot that leaves a trail of fire.",
			},
		},
		Pack = "ScytheWielder",
		-- The scythe is rigid, its shaft and blade each on a Motor6D from the root part (Shared.Motion).
		Weapons = { "Scythe" },
		-- The parts of his weapons that burn (HeroLook): the scythe's blade.
		Burning = { "Scythe02" },
		-- His R's fireball (FireEffects.fireball), seen leaving his blade's tip, where its fire gathered.
		Projectile = { From = "Scythe02", Fire = true },
		Motions = {
			Idle = "RA-SCW-015",
			Run = "RA-SCW-005",
			RunLeft = "RA-SCW-006",
			RunRight = "RA-SCW-007",
			Back = "RA-SCW-002",
			Takeoff = "RA-SCW-011",
			Air = "RA-SCW-012",
			Land = "RA-SCW-013",
			Death = "RA-SCW-033",
		},
		-- The times are where the blade sweeps fastest in the pack's clips, and where the clips lift him off the ground
		-- and bring him down (measured on the pack's rig).
		Kit = {
			-- Three wide, heavy sweeps, each followed through before the next (Recover): about 0.85 seconds a swing
			-- against Shadowren's 0.45 (owner, 2026-10-31: a warrior, not an assassin), ending in a heavy blow. A little
			-- under Shadowren's damage a second (65 against 67), as the price of reaching 8 studs instead of 6, in wider arcs.
			M1 = {
				Kind = "Combo",
				Speed = 1,
				Ratio = 0.6,
				Reset = 1.8,
				Hits = {
					{ Motion = "RA-SCW-023", Hit = 0.40, Recover = 0.35, Damage = 45, Range = 8, Angle = 140 },
					{ Motion = "RA-SCW-024", Hit = 0.37, Recover = 0.35, Damage = 50, Range = 8, Angle = 120 },
					{ Motion = "RA-SCW-025", Hit = 0.43, Recover = 0.45, Damage = 80, Range = 8, Angle = 160 },
				},
			},
			-- Leaning into wide sweeps, four times past the front, the third the furthest (owner, 2026-10-31). The
			-- turning sweep all round him (RA-SCW-045: Hits 0.43, 1.0 and 1.9, Angle 360) was on E before.
			M2 = {
				Kind = "Flurry",
				Motion = "RA-SCW-038",
				Indicator = "Cone",
				Cooldown = 7,
				Hits = { 0.40, 1.20, 1.70, 2.60 },
				Damage = 30,
				Ratio = 0.35,
				Range = 9,
				Angle = 150,
			},
			-- A leap high into the air and down onto the spot aimed at, scythe first (086, his R before; owner,
			-- 2026-12-02: his E now, as strong as his E was, 035's short leap with an overhead sweep, which looked
			-- too much like it). Before he jumps he cuts and spins once all round him (the blade fastest at 0.35 and
			-- 0.75, about 9 studs out), which strike too, the two together as hard as 035's three cuts (44 and Ratio
			-- 0.44 against 45 and 0.45); he strikes the ground at 2.07 and bounces up once more before he stands. Its
			-- reach, landing and cooldown are 035's (12, 100 within 8, 8 s), not the R's (22, 240 within 12, 40 s).
			E = {
				Kind = "Leap",
				Motion = "RA-SCW-086",
				Indicator = "Zone",
				Cooldown = 8,
				Range = 12,
				Radius = 8,
				Damage = 100,
				Ratio = 1,
				Takeoff = 0.73,
				Land = 2.07,
				Swings = { Hits = { 0.35, 0.75 }, Damage = 22, Ratio = 0.22, Range = 9 },
			},
			-- His fire called up and hurled (062, owner 2026-12-02): he whirls his scythe round him, his blade
			-- trailing fire, as a ring of fire wakes on the ground round him (Summon), spins round twice (1.73 to
			-- 3.77 s) as balls of fire rise out of the ring and circle him, ever faster, and raises his scythe
			-- overhead (straight up at 3.83 s, held till 4.3), the fire spiralling up into its tip; there he lets the
			-- fireball go at the crosshair (Release), bursting at the first enemy, wall or floor over everyone within
			-- Blast studs. Played at 1.2 (owner, 2026-12-02: too long in coming at 1), it lets go 3.2 s after the
			-- cast; the times here are the clip's. A little harder than his leap on R before (240, Ratio 1.3, on
			-- everyone within 12 of where he landed, up to 22 away, after 2.07 s) for coming later, and under
			-- Mavorak's orb (320, Ratio 1, Blast 10, after 3 s in the air) at base: from as far off (40 against 45)
			-- and as slow (70), as long in coming (the fire round him warning everyone), so it can be stepped out of.
			R = {
				Kind = "Throw",
				Motion = "RA-SCW-062",
				Speed = 1.2,
				Indicator = "Arrow",
				Cooldown = 40,
				Release = 3.85,
				ProjectileSpeed = 70,
				Range = 40,
				Width = 4,
				OrbScale = 2,
				Blast = 10,
				Damage = 270,
				Ratio = 1.3,
				Summon = {
					Weapon = "Scythe02",
					From = 0.15,
					Circle = 1.7,
					Gather = 3.55,
					Radius = 5.5,
					Height = 2.4,
					Flames = 5,
					Turns = 2,
				},
			},
			-- A leaping cut to where he aims (Shift), striking everyone he passes through once, and those round where
			-- he lands, when his scythe cuts as he comes down (owner, 2026-11-01; its fastest stroke, 0.97 s into the
			-- motion). The pack has no dash, so it is the leap of RA-SCW-057, played a little faster; heavier and less
			-- often than Shadowren's. It leaves a trail of fire (FireEffects.dash).
			Dash = {
				Kind = "Dash",
				Motion = "RA-SCW-057",
				Speed = 1.2,
				Cooldown = 7,
				Range = 14,
				Width = 4,
				Damage = 25,
				Ratio = 0.3,
				Start = 0.5,
				Move = 0.8,
				Stop = 1.05,
				Slash = { Time = 0.97, Range = 7 },
			},
		},
	},
	-- Brontar, a crusader knight with a greatsword and golden lightning (owner, 2026-10-31; the RobloxAnimations
	-- Greatsword Knight pack): a warrior on Mortael's level, his attacks chosen by the owner in the showroom and timed
	-- on the pack's clips (Tools/clip_hits.py).
	Brontar = {
		Role = "Warrior",
		Description = "Cleaves through his foes with a greatsword.",
		Price = 750,
		-- On the podium in his idle with a golden aura, crackling as in the fight (owner, 2026-10-31).
		-- His entrance is the swing of his greatsword onto his shoulder, facing the camera.
		Showcase = {
			Motion = "RA-GSK-072",
			Enter = { Motion = "RA-GSK-070", From = 3.5, Until = 5, Then = "Breathe" },
			Aura = Color3.fromRGB(255, 205, 60),
		},
		-- His dash leaves a trail of yellow lightning, instead of shadow (LightningEffects).
		Effects = "Lightning",
		Health = 1100,
		Scales = "Attack",
		Look = {
			-- Crusader Armor (1.0), Crusader Helmet and Crusader Cape (White) from the catalog (owner, 2026-10-31). Also
			-- tried: the black knight, Dark Knight armour 13412229654, Royal Knight leggings 102797600975193, Black
			-- Medieval Helm 124914691152141 and Black Royal Knight's Cape 130118870017586, his eyes in the helm's visor
			-- (VisorEyes, Art/Faces/knight_visor_eyes.png, rbxassetid://103234325383880); Blue infinity studios' White
			-- and gold nightmare knight plate armor 96294780307568 and legs 140205637223366 with their White Abyssal
			-- Warlord Helmet 99389315979098.
			-- Kept for another hero (owner, 2026-10-31), Nexus Exchange Group's Plague Blessed set, rusty green with
			-- teal trims and bare arms:
			--   Layered = { { Id = 92775313494880, Type = Enum.AccessoryType.Jacket },
			--     { Id = 77796878473601, Type = Enum.AccessoryType.Pants } },
			--   HatAccessory = "122001710045857", BackAccessory = "130575010765083",
			--   ShouldersAccessory = "77222922391539,135262495813296",
			Layered = { { Id = 11462148792, Type = Enum.AccessoryType.DressSkirt } },
			HatAccessory = "11462150810",
			BackAccessory = "73112264371344",
			-- The plain head under the helm, which hides it (owner, 2026-11-03); the catalog's [Animated] Tired Anime
			-- Demon w/ Yellow Eyes 111545403653088 was not seen and needed its creator's leave.
			-- Glowing yellow eyes in his helm's slit as in his portrait (owner, 2026-10-31; Art/Faces/brontar_eyes.png).
			-- The slit is painted on, so each eye lies just in front of its half of the helm's front, which slopes back
			-- 28 degrees each way from a ridge 0.88 studs in front of the head's centre.
			VisorEyes = {
				Image = "rbxassetid://134346939973336",
				Pixels = { 1024, 256 },
				Width = 0.53,
				Aspect = 0.5,
				-- A little below the slit's top edge, as in the portrait (owner, 2026-10-31).
				Height = 0.31,
				Apart = 0.3,
				Depth = 0.75,
				Turn = 28,
				Glow = 3,
			},
			-- Small golden bolts crackle all over him now and then (LightningEffects; owner, 2026-10-31).
			Crackle = true,
			Skin = Color3.fromRGB(234, 184, 146),
		},
		-- A GenerateImage painting in the other heroes' blocky style from his Edit look (owner, 2026-11-23; the realistic
		-- knight before, rbxassetid://70793868914813, looked too much like AI: Art/Portraits/concepts/brontar_old.png).
		Portrait = { Image = "rbxassetid://120683276115735", Face = { 210, 20, 620 } },
		-- The ability bar's icons per key (Art/Icons/Brontar, each a GenerateImage drawing on magenta in
		-- Art/Icons/keyed/Brontar, keyed by Tools/key_icons.py --glow); his dash shows him, as every hero's does.
		Icons = {
			M1 = "rbxassetid://84467130339541",
			M2 = "rbxassetid://111972882999771",
			E = "rbxassetid://74206212358630",
			R = "rbxassetid://107528327381897",
			Dash = "rbxassetid://107224308098742",
		},
		-- His attacks' video in the heroes' cards, as Renka's (.local/recordings/brontar/brontar.mp4).
		Preview = {
			Video = PREVIEWS_2,
			From = 28.483,
			Length = 21.5,
			Starts = { M1 = 0, M2 = 4.75, E = 8.5, R = 12.25, Dash = 18.25 },
			Lines = {
				M1 = "Three heavy swings of his greatsword, the last the hardest.",
				M2 = "Two cuts down and a heavy third before him.",
				E = "Thrusts his sword ahead and shocks the nearest foes three times.",
				R = "Raises his sword and calls four bolts of lightning down on the spot.",
				Dash = "Charges ahead, striking everyone in his way.",
			},
		},
		Pack = "GreatswordKnight",
		-- The greatsword is held in his right hand as on the pack's rig (HeroLook).
		Weapons = { "Greatsword" },
		Motions = {
			Idle = "RA-GSK-015",
			Run = "RA-GSK-005",
			RunLeft = "RA-GSK-006",
			RunRight = "RA-GSK-007",
			Back = "RA-GSK-002",
			Takeoff = "RA-GSK-011",
			Air = "RA-GSK-012",
			Land = "RA-GSK-013",
			Death = "RA-GSK-033",
		},
		Kit = {
			M1 = {
				Kind = "Combo",
				Speed = 1,
				Ratio = 0.6,
				Reset = 1.8,
				Hits = {
					-- The hits where the sword's tip moves fastest (Tools/clip_hits.py).
					{ Motion = "RA-GSK-023", Hit = 0.35, Recover = 0.35, Damage = 45, Range = 8, Angle = 140 },
					{ Motion = "RA-GSK-024", Hit = 0.42, Recover = 0.35, Damage = 50, Range = 8, Angle = 120 },
					-- The finisher is Distant Challenge played 2.2 times as fast (owner, 2026-10-31: beautiful but too
					-- slow), so its blow at 0.98 seconds lands at 0.45, as quickly as the first two.
					{
						Motion = "RA-GSK-060",
						Speed = 2.2,
						Hit = 0.98,
						Recover = 0.45,
						Damage = 80,
						Range = 8,
						Angle = 160,
					},
				},
			},
			-- Rending Combination (owner, 2026-10-31): two cuts down and a heavy third (Tools/clip_hits.py), the sword
			-- reaching about 8.5 studs.
			M2 = {
				Kind = "Flurry",
				Motion = "RA-GSK-043",
				Indicator = "Cone",
				Cooldown = 7,
				Hits = { 0.22, 0.75, 1.32 },
				Damage = 40,
				-- Three cuts growing with Attack about as much as Mortael's four (1.35 against 1.4).
				Ratio = 0.45,
				Range = 9,
				Angle = 150,
			},
			-- Iron Resolve (owner, 2026-10-31): one wide sweep in front of him where he stands, the sword fastest at
			-- 0.38 seconds and reaching about 10.7 studs (Tools/clip_hits.py).
			E = {
				Kind = "Flurry",
				Motion = "RA-GSK-049",
				Indicator = "Cone",
				Cooldown = 8,
				-- Three shocks in quick succession from his sword's point (owner, 2026-10-31), while he holds it
				-- thrust straight ahead, its point 11 studs out, from 0.45 to 1.27 seconds into the clip
				-- (Tools/clip_hits.py); the 100 damage of the one swing before, split in three. They share themselves
				-- out over the nearest three enemies in front of him: one takes all three, two take two and one; heroes
				-- only while there is one (owner, 2026-12-09).
				Hits = { 0.5, 0.65, 0.8 },
				Damage = 35,
				Ratio = 0.35,
				Range = 30,
				Angle = 50,
				Zap = true,
				Targets = 3,
			},
			-- Dusk Finale (owner, 2026-10-31): he raises his sword and lightning falls from the sky on the spot aimed
			-- at; only the lightning strikes, not the swing before it. His sword points straight up from 1.2 to 1.65
			-- seconds into the clip (Tools/clip_hits.py), which plays at a quarter of its speed there, 1.8 seconds,
			-- while four bolts fall, each striking the whole ring. The ring on the ground warns of them until the last.
			R = {
				Kind = "Strike",
				Motion = "RA-GSK-068",
				Indicator = "Zone",
				Cooldown = 40,
				Range = 24,
				Radius = 9,
				Hold = { From = 1.2, To = 1.65, Speed = 0.25 },
				Strikes = { 1.35, 1.8, 2.25, 2.7 },
				Damage = 60,
				Ratio = 0.33,
			},
			Dash = {
				Kind = "Dash",
				Motion = "RA-GSK-056",
				Speed = 1.2,
				Cooldown = 7,
				Range = 14,
				Width = 4,
				Damage = 25,
				Ratio = 0.3,
				Start = 0.3,
				Move = 0.6,
				Stop = 0.9,
			},
		},
	},
	-- Jestrel, a black-and-white jester with a cane (owner, 2026-11-01; the RobloxAnimations Trickster Caster pack). His
	-- keys are a first choice from the pack, to be changed once the owner has seen every clip in the showroom
	-- (Workspace attribute "TestShowroom"); the times are where the cane moves fastest (Tools/clip_hits.py).
	Jestrel = {
		Role = "Mage",
		Description = "Plays tricks of white magic with his cane.",
		Exclusive = true,
		-- After the transformation he takes his alternate battle stance and keeps its last frame (owner, 2026-11-01; his
		-- battle idle and drawing his cane before, which ended with his arm before his face).
		Showcase = {
			Motion = "RA-TRC-014",
			Enter = { Motion = "RA-TRC-017", Then = "Breathe" },
			Aura = Color3.fromRGB(255, 255, 255),
		},
		Health = 720,
		Scales = "Magic",
		Look = {
			-- Nexus Exchange's Black and White jester (owner, 2026-11-01): the suit, its hat with the mask over the
			-- face, its capelet and the sickle and dagger at his waist, on white skin.
			Layered = { { Id = 79454159435378, Type = Enum.AccessoryType.Sweater } },
			HatAccessory = "100259652125268",
			NeckAccessory = "72940892303084",
			WaistAccessory = "104074162334362",
			Skin = Color3.fromRGB(242, 242, 242),
		},
		-- A wider square than the others' 620, as his head is painted larger: it shows as big as theirs.
		Portrait = { Image = "rbxassetid://71704831216780", Face = { 124, 0, 900 } },
		-- The ability bar's icons per key (Art/Icons/Jestrel, each a GenerateImage drawing on green in
		-- Art/Icons/keyed/Jestrel, keyed by Tools/key_icons.py --glow and made grey all over, as he is black and white).
		Icons = {
			M1 = "rbxassetid://76217395631624",
			M2 = "rbxassetid://132763788659992",
			E = "rbxassetid://131531613248744",
			R = "rbxassetid://99179165077080",
			Dash = "rbxassetid://124302067480481",
		},
		-- His attacks' video in the heroes' cards, as Renka's (.local/recordings/jestrel/jestrel.mp4).
		Preview = {
			Video = PREVIEWS_2,
			From = 72.383,
			Length = 30.433,
			Starts = { M1 = 0, M2 = 5.55, E = 12.02, R = 16.97, Dash = 24.67 },
			Lines = {
				M1 = "Three laser beams from his cane, the last the hardest.",
				M2 = "Strikes his cane into the ground twice, sending waves all around him.",
				E = "Raises his cane and fires six quick laser beams.",
				R = "Leaps high and rains laser beams down on a wide circle.",
				Dash = "Vanishes from his enemies' sight and runs faster.",
			},
		},
		Pack = "TricksterCaster",
		-- His slams strike the ground in white light, instead of shadow (ShadowEffects.Light; owner, 2026-11-01).
		Effects = "Light",
		-- The cane hangs from his right hand (Tools/keyframe_pack.py).
		Weapons = { "Cane" },
		-- Short white laser beams, all white as his aura (owner, 2026-11-01), seen leaving the point of his cane
		-- (FromWeapon: his client draws each from there onto the way the server sends it along).
		Projectile = {
			FromWeapon = true,
			Laser = { Length = 3.2, Width = 0.22, Color = Color3.fromRGB(255, 255, 255) },
			Trail = { Color3.fromRGB(255, 255, 255), Color3.fromRGB(215, 215, 225) },
			TrailHalf = 0.12,
			Glow = Color3.fromRGB(255, 255, 255),
			-- Each beam sheds sparkles and little card suits that linger in the air behind it (owner, 2026-11-01).
			Cards = true,
		},
		Motions = {
			Idle = "RA-TRC-015",
			Run = "RA-TRC-005",
			RunLeft = "RA-TRC-006",
			RunRight = "RA-TRC-007",
			Back = "RA-TRC-002",
			Takeoff = "RA-TRC-011",
			Air = "RA-TRC-012",
			Land = "RA-TRC-013",
			Death = "RA-TRC-031",
		},
		Kit = {
			-- Three laser beams in turn, each at the first enemy in its way (owner, 2026-11-01): a cane swing, a flick
			-- and a great thrust (RA-TRC-053), the last the hardest. Faster than Mavorak's orbs, as a laser is. All three
			-- go equally fast (owner): each hit's own Speed brings its beam 0.3 s after the click and the next click
			-- 0.25 s later.
			M1 = {
				Kind = "Combo",
				Speed = 1.2,
				Ratio = 0.35,
				Reset = 1.5,
				Hits = {
					{
						Motion = "RA-TRC-023",
						Speed = 0.78,
						Hit = 0.28,
						Recover = 0.234,
						Damage = 26,
						Range = 30,
						ProjectileSpeed = 150,
						Width = 1.5,
					},
					{
						Motion = "RA-TRC-034",
						Speed = 0.89,
						Hit = 0.32,
						Recover = 0.267,
						Damage = 30,
						Range = 30,
						ProjectileSpeed = 150,
						Width = 1.5,
					},
					{
						Motion = "RA-TRC-053",
						Speed = 1.333,
						Hit = 0.48,
						Recover = 0.4,
						Damage = 40,
						Range = 30,
						ProjectileSpeed = 150,
						Width = 1.5,
					},
				},
			},
			-- He strikes his cane down into the ground twice, as RA-TRC-041 does (owner, 2026-11-01): everyone round him
			-- is struck at both. While it stays planted after (till the clip ends, 3.33 s) small waves go out through the
			-- ground and strike everyone round him again (owner): 2 x 45 and 5 x 8, 130 in all, a little over Mavorak's
			-- 120 for one who stays in them all along.
			M2 = {
				Kind = "Flurry",
				Motion = "RA-TRC-041",
				Indicator = "Ring",
				Cooldown = 9,
				Hits = { 0.38, 1.05 },
				Slam = 0.38,
				SlamRadius = 12,
				SlamDamage = 45,
				SlamRatio = 0.3,
				Damage = 45,
				Ratio = 0.3,
				Range = 12,
				Angle = 360,
				Pulses = { 1.5, 1.95, 2.4, 2.85, 3.3 },
				PulseDamage = 8,
				PulseRatio = 0.05,
			},
			-- He raises his cane over his head (RA-TRC-046) and shoots laser beams as a bow shoots arrows (owner,
			-- 2026-11-01), from the fist that holds the cane (ShotsFrom), each where he aims as it goes: one at the
			-- cane's first jolt, then one at each of its five quick thrusts. A little more in all than Rowan's arrows
			-- (144 against 130), as they come from closer; half his Ratio, as Magic comes twice as fast (owner,
			-- 2026-11-01), so they stay as strong as his with full items.
			E = {
				Kind = "Throw",
				Motion = "RA-TRC-046",
				ShotsFrom = "Hand",
				Indicator = "Arrow",
				Cooldown = 11,
				Releases = { 0.9, 1.3, 1.5, 1.67, 1.83, 2.0 },
				ProjectileSpeed = 150,
				Range = 30,
				Width = 1.5,
				Damage = 24,
				Ratio = 0.1,
			},
			-- He leaps high up (RA-TRC-045 without its own 33-stud rise, Grounded: the game lifts him Rise studs), hangs
			-- there in his flourish (Then, RA-TRC-042 from ThenAt) leaning over to look down on it, and rains small laser
			-- beams on a wide circle round the spot aimed at (owner, 2026-11-01): from From to To seconds every Every
			-- seconds it strikes everyone in it, as much as Mavorak's great orb to one who stays in it all along (7 of 45).
			R = {
				Kind = "Rain",
				Motion = "RA-TRC-045",
				Then = "RA-TRC-042",
				ThenAt = 0.3,
				Indicator = "Zone",
				Cooldown = 40,
				Rise = 24,
				RiseStart = 0.07,
				RiseEnd = 0.3,
				Fall = 4.6,
				Land = 5.0,
				Range = 30,
				Radius = 14,
				From = 1.0,
				To = 4.0,
				Every = 0.5,
				Damage = 45,
				Ratio = 0.15,
			},
			-- No dash but a vanishing trick (owner, 2026-11-01): with a flick of his hand he is gone for his enemies for
			-- four seconds, and faint to himself and his team, running a quarter faster meanwhile.
			Dash = {
				Kind = "Vanish",
				Motion = "RA-TRC-040",
				Cooldown = 14,
				Duration = 4,
				Haste = 1.25,
				Cast = 0.25,
				Stop = 0.6,
			},
		},
	},
	-- Korrund, an iron-clad tank in hazard-striped power armour with a chainsaw axe and an iron fist (owner, 2026-11-03;
	-- the RobloxAnimations Wildguard pack, its axe-and-shield clips chosen by the owner: M1 the basic attacks 1 to 3, M2
	-- 057, E 058, R 056). The times are where the axe moves fastest and where the clips lift him and set him down
	-- (Tools/clip_hits.py).
	-- A tank: the most health and the least damage (AGENTS.md), against Mortael and Brontar, the warriors:
	--   Health 1500 against their 1100 and Shadowren's 900, and his Guard (25% less damage for 3 s after every M2, 40%
	--   for 5 s after his R), which keeps him in the fight.
	--   M1 about 45 damage a second (142 in 3.16 s, slower and harder blows) against their 65 to 71 and Shadowren's
	--   67, a little shorter (7 studs).
	--   His whole kit on one foe up close (M1 combo, M2, E, R) 432 against Brontar's 665 and Mortael's 765, so he
	--   kills slowly and survives long; his ratios are lower too (M1 0.53 a slower blow against 0.6, R 0.8 against
	--   1.3).
	Korrund = {
		Role = "Tank",
		Description = "Holds the line in iron and charges through his foes.",
		Price = 550,
		-- His entrance (owner, 2026-11-03: a short one of his own): he reaches back for his axe, swings it high over his
		-- head and settles into his battle stance with it, facing the camera.
		Showcase = {
			Motion = "RA-WGD-014",
			Enter = { Motion = "RA-WGD-016", From = 0.3, Then = "Breathe" },
			Aura = Color3.fromRGB(220, 36, 30),
		},
		-- His slams, shockwaves and charge strike in red, never violet (ShadowEffects.Red; owner, 2026-11-03).
		Effects = "Red",
		Health = 1500,
		Scales = "Attack",
		Look = {
			-- Nexus Exchange's Iron Eradicator (owner, 2026-11-03): its greaves, armour, iron fist on the left hand and
			-- helmet, and the same maker's Handheld Iron Chainsaw Axe in the right.
			Layered = {
				{ Id = 140171325535687, Type = Enum.AccessoryType.Pants },
				{ Id = 137609089658275, Type = Enum.AccessoryType.Sweater },
				{ Id = 107980357661881, Type = Enum.AccessoryType.Jacket },
				{ Id = 83433998996446, Type = Enum.AccessoryType.Jacket },
			},
			HatAccessory = "122552163634316",
			Skin = Color3.fromRGB(234, 184, 146),
			-- Tight black trousers under his greaves (owner, 2026-11-03), where the skin showed between their plates.
			Legs = Color3.fromRGB(22, 22, 24),
			-- The axe comes as layered clothing hung from the torso; held fast in his right hand instead (HeroLook): its
			-- haft (the mesh's Z, its wrapped grip at the +Z end) through the fist, the head forward and the blade down.
			Held = { Name = "Handheld Iron Chainsaw Axe", Hand = "RightHand", Grip = CFrame.new(0, -0.3, -1.3) },
		},
		-- Painted from a sheet of Play views of every part of him (Art/Portraits/concepts/korrund_sheet.png; owner,
		-- 2026-11-03): his bare right hand under the striped bracer holding the axe, plain shoulder plates, the iron fist
		-- with its four brass skulls (Art/Portraits/korrund.png).
		Portrait = { Image = "rbxassetid://81789107930980", Face = { 190, 20, 620 } },
		-- The ability bar's icons per key (Art/Icons/Korrund, each a GenerateImage drawing on green in
		-- Art/Icons/keyed/Korrund, keyed by Tools/key_icons.py --glow); his dash shows him, as every hero's does.
		Icons = {
			M1 = "rbxassetid://116965090015004",
			M2 = "rbxassetid://140726616248213",
			E = "rbxassetid://111935721720679",
			R = "rbxassetid://136038754142153",
			Dash = "rbxassetid://111595173340478",
		},
		-- His attacks' video in the heroes' cards, as Renka's (.local/recordings/korrund/final/korrund.mp4).
		Preview = {
			Video = PREVIEWS_1,
			From = 130.967,
			Length = 22.1,
			Starts = { M1 = 0, M2 = 6.05, E = 11.07, R = 15.03, Dash = 19.55 },
			Lines = {
				M1 = "Three heavy blows of his chainsaw axe at the foe in front of him.",
				M2 = "Slams the ground around him, then braces to take less damage for a while.",
				E = "Charges forward and cuts everyone where he stops.",
				R = "Leaps up and crashes down on everyone where he lands, then braces against damage.",
				Dash = "Charges forward, striking the foe he runs into.",
			},
		},
		Pack = "Wildguard",
		-- He holds his own axe and fist from the catalog (Look), so the pack's axe and shield are not shown.
		Weapons = {},
		Motions = {
			Idle = "RA-WGD-015",
			Run = "RA-WGD-005",
			RunLeft = "RA-WGD-006",
			RunRight = "RA-WGD-007",
			Back = "RA-WGD-002",
			Takeoff = "RA-WGD-011",
			Air = "RA-WGD-012",
			Land = "RA-WGD-013",
			Death = "RA-WGD-035",
		},
		Kit = {
			-- Three blows of axe and fist, each followed through before the next, the third the heaviest. Swung slower
			-- than the warriors' and harder each, so they feel heavy (owner, 2026-11-03), at the same damage a second
			-- as before (the ratio too: 0.45 at full speed).
			M1 = {
				Kind = "Combo",
				Speed = 0.85,
				Ratio = 0.53,
				Reset = 1.8,
				Hits = {
					{ Motion = "RA-WGD-025", Hit = 0.38, Recover = 0.4, Damage = 37, Range = 7, Angle = 140 },
					{ Motion = "RA-WGD-026", Hit = 0.38, Recover = 0.4, Damage = 42, Range = 7, Angle = 120 },
					{ Motion = "RA-WGD-027", Hit = 0.32, Recover = 0.5, Damage = 63, Range = 7, Angle = 160 },
				},
			},
			-- He jumps up with his axe over his head and slams it into the ground (057, down at 1.0 s): everyone round
			-- him is struck, and he braces in his armour after (Guard), less often than the warriors' M2 (9 s).
			M2 = {
				Kind = "Flurry",
				Motion = "RA-WGD-057",
				Indicator = "Ring",
				Cooldown = 9,
				Hits = { 1.0 },
				Slam = 1.0,
				SlamRadius = 10,
				SlamDamage = 80,
				SlamRatio = 0.4,
				Damage = 80,
				Ratio = 0.4,
				Range = 10,
				Angle = 360,
				Guard = { Share = 0.25, Time = 3 },
			},
			-- A shield charge (058) to where he aims: he winds up and storms 18 studs ahead (1.12 to 1.43 s into the
			-- clip, played 1.25 times as fast) through a wide lane. Played mirrored (Motion), so the blow at its end is
			-- struck with his iron fist rather than his axe (owner, 2026-11-03): when it lands (1.4 s into the clip)
			-- everyone he ran through and everyone round where he stops is struck once (Slash), so it reaches a group
			-- rather than the one foe in his way. In the air (a jump pad) he comes down first and charges along the
			-- ground, as his R does (Grounded; owner, 2026-11-03).
			E = {
				Kind = "Dash",
				Motion = "RA-WGD-058",
				Mirror = true,
				Grounded = true,
				Indicator = "Arrow",
				Speed = 1.25,
				Cooldown = 10,
				Range = 18,
				Width = 7,
				Damage = 60,
				Ratio = 0.4,
				Start = 0.9,
				Move = 1.15,
				Stop = 2.2,
				Slash = { Time = 1.4, Range = 8 },
			},
			-- A leap high up and down onto the spot aimed at, axe first (056: off the ground at 0.27 s, down at 1.1),
			-- the clip in place as the game carries him; where he lands he braces in his armour (Guard).
			R = {
				Kind = "Leap",
				Motion = "RA-WGD-056",
				InPlace = true,
				Indicator = "Zone",
				Cooldown = 40,
				Range = 16,
				Radius = 10,
				Damage = 150,
				Ratio = 0.8,
				Takeoff = 0.27,
				Land = 1.1,
				Guard = { Share = 0.4, Time = 5 },
			},
			-- The pack has no dash: a short burst of his sprint (008), slower to come back than the others' (9 s),
			-- barging into everyone he runs through once, a little softer than the warriors' (owner, 2026-11-03).
			Dash = {
				Kind = "Dash",
				Motion = "RA-WGD-008",
				Speed = 1.2,
				Cooldown = 9,
				Range = 12,
				Width = 4,
				Damage = 20,
				Ratio = 0.2,
				Start = 0.05,
				Move = 0.35,
				Stop = 0.5,
			},
		},
	},
	-- Kaeda (owner, 2026-11-03): the samurai, an assassin in a blue aura, with the Katana Swordsman pack. Her
	-- numbers set against Shadowren's, the other assassin, key by key: a little less health (880 to his 900); her combo
	-- as strong (126 to his 125 over three swings) but a stud longer with the katana; her M2 a kick and two cuts (96),
	-- a little more than his leap (90) as it comes a second later (8 s); her E a leap as strong as his thrown dagger
	-- (110), a second slower to come back (9 s) as it lands on a group; her R the most burst up close of any hero
	-- (four cuts of 30 and a slam of 140, to his six of 24 and 120); her dash his.
	Kaeda = {
		Role = "Assassin",
		Description = "Draws, cuts and is gone before the blade is seen.",
		Starter = true,
		Showcase = {
			Motion = "RA-KAT-080",
			-- Her weapon pose's entrance, 3.5 s long, played faster to end about when the others' do (2.7 s).
			Enter = { Motion = "RA-KAT-079", Speed = 1.3, Then = "Breathe" },
			Aura = Color3.fromRGB(40, 120, 255),
		},
		-- Her slams, shockwaves and dash trail strike in blue (ShadowEffects.Blue).
		Effects = "Blue",
		Health = 880,
		Scales = "Attack",
		Look = {
			Layered = {
				{ Id = 14229182778, Type = Enum.AccessoryType.Pants },
				{ Id = 14229518618, Type = Enum.AccessoryType.Jacket },
			},
			HairAccessory = "137533691447463",
			-- The anime face sits on the plain head, its smile taken off.
			FaceAccessory = "13549793554",
			BlankFace = true,
			Skin = Color3.fromRGB(234, 190, 150),
		},
		-- Painted from a sheet of Play views of her (Art/Portraits/concepts/kaeda_sheet.png): her katana raised over
		-- her shoulder in dark smoke (Art/Portraits/kaeda.png). Her eyes, nose and mouth are her face item's own
		-- (kaeda_face.png) laid on the painting under her fringe, the face lengthened below the nose to fit them: the
		-- painted ones were half-closed and the mouth too high (owner, 2026-11-03).
		Portrait = { Image = "rbxassetid://122602852609484", Face = { 170, 0, 680 } },
		-- The ability bar's icons per key (Art/Icons/Kaeda, each a GenerateImage drawing on a key colour in
		-- Art/Icons/keyed/Kaeda, keyed by Tools/key_icons.py, the effects with --glow); her dash shows her.
		Icons = {
			M1 = "rbxassetid://128402845134025",
			M2 = "rbxassetid://93734458529950",
			E = "rbxassetid://82139192734494",
			R = "rbxassetid://76683046055055",
			Dash = "rbxassetid://130312930580945",
		},
		-- Her attacks' video in the heroes' cards, as Renka's (.local/recordings/kaeda/final/kaeda.mp4).
		Preview = {
			Video = PREVIEWS_1,
			From = 43.567,
			Length = 20.117,
			Starts = { M1 = 0, M2 = 4.27, E = 8.47, R = 12.28, Dash = 17.25 },
			Lines = {
				M1 = "Three quick katana cuts at the foe in front of her.",
				M2 = "A kick and two katana cuts at everyone before her.",
				E = "Leaps up and strikes everyone where she lands.",
				R = "Four fast cuts at everyone before her, then a slam around her.",
				Dash = "Dashes forward, cutting the foe she passes.",
			},
		},
		Pack = "KatanaSwordsman",
		-- The pack's katana in her right hand and its scabbard at her hips, drawn and sheathed as the clips say.
		Weapons = { "Katana", "Scabbard" },
		Motions = {
			Idle = "RA-KAT-015",
			Run = "RA-KAT-005",
			RunLeft = "RA-KAT-006",
			RunRight = "RA-KAT-007",
			Back = "RA-KAT-002",
			Takeoff = "RA-KAT-011",
			Air = "RA-KAT-012",
			Land = "RA-KAT-013",
			Death = "RA-KAT-033",
		},
		Kit = {
			-- A cut down from overhead (023), a wide sweep from left to right (024) and a thrust straight ahead (025),
			-- the thrust the hardest and the narrowest; the times are where the katana's tip moves fastest in front.
			-- Each swings out before the next (Recover; owner 2026-11-03): without, her three cuts took 1.3 s, about 98
			-- damage a second, the most of any hero; with, 1.8 s and about 71, a little more than Shadowren's 67.
			M1 = {
				Kind = "Combo",
				Speed = 1.25,
				Ratio = 0.6,
				Reset = 1.5,
				Hits = {
					{ Motion = "RA-KAT-023", Hit = 0.38, Recover = 0.2, Damage = 32, Range = 7, Angle = 110 },
					{ Motion = "RA-KAT-024", Hit = 0.40, Recover = 0.2, Damage = 36, Range = 7, Angle = 150 },
					{ Motion = "RA-KAT-025", Hit = 0.38, Recover = 0.2, Damage = 58, Range = 8, Angle = 60 },
				},
			},
			-- A spinning kick (059, owner 2026-11-03; her foot at hip height ahead of her at 0.5 s), then a little hop
			-- into a wide sweep of her katana (1.15 s, about 8 studs out) and a low cut ahead (1.7 s).
			M2 = {
				Kind = "Flurry",
				Motion = "RA-KAT-059",
				Indicator = "Cone",
				Cooldown = 8,
				Hits = { 0.50, 1.15, 1.70 },
				Damage = 32,
				Ratio = 0.35,
				Range = 8,
				Angle = 150,
			},
			-- A leap high up (069: off the ground at 0.35 s) and down onto the spot aimed at, the katana first (down at
			-- 0.8 s), the clip in place as the game carries her.
			E = {
				Kind = "Leap",
				Motion = "RA-KAT-069",
				InPlace = true,
				Indicator = "Zone",
				Cooldown = 9,
				Range = 14,
				Radius = 8,
				Damage = 110,
				Ratio = 1.1,
				Takeoff = 0.35,
				Land = 0.8,
			},
			-- Four fast cuts in a cone ahead of her (066), then a short jump and a slam all round her as she comes
			-- down (1.8 s), the kit's strongest hit.
			R = {
				Kind = "Flurry",
				Motion = "RA-KAT-066",
				Indicator = "Cone",
				Cooldown = 40,
				Hits = { 0.43, 0.67, 0.90, 1.17, 1.80 },
				Slam = 1.80,
				SlamRadius = 12,
				SlamDamage = 140,
				SlamRatio = 1,
				Damage = 30,
				Ratio = 0.25,
				Range = 10,
				Angle = 80,
			},
			-- A low lunge (074, its cut early in it) to where she aims, nicking every enemy she passes through once.
			Dash = {
				Kind = "Dash",
				Motion = "RA-KAT-074",
				Speed = 1.3,
				Cooldown = 5,
				Range = 16,
				Width = 4,
				Damage = 20,
				Ratio = 0.3,
				Start = 0.06,
				Move = 0.34,
				Stop = 0.6,
			},
		},
	},
	-- Corvin (owner, 2026-11-04): the sniper, an archer in a ghillie suit with the Gunslinger pack. His numbers set
	-- against Rowan's, the other archer, key by key: a little less health (740 to his 760), as his ultimate reaches
	-- across the whole arena; his shots about as strong a second (47 to his 48), slower but harder (35 every 0.74 s
	-- to 30 every 0.62), faster in flight (150 to 110) and two studs longer; his seven quick shots swept across
	-- before him stronger together (182 to his heavy shot's 120) but one or two on one enemy, as Mavorak's fanned orbs
	-- (his heavy shot goes through everyone in its line); his bomb weaker on one (110 to his volley's 130) as it
	-- bursts over everyone round it; his leaping kick a little weaker (30 to 35) as it may strike several. His
	-- ultimate is one aimed bullet (Kind "Snipe"): the strongest single hit of any hero (240, 360 on the head,
	-- against Kaeda's 260 and Shadowren's 264 up close in several blows), as it strikes one enemy only, flies so he
	-- must lead a runner, slows him while he aims and shows a red line to where he aims.
	-- M2 and E are the owner's choice from the Play showroom. The times below are his shots in the pack's clips: the
	-- cracks in each clip's own recording (the sound pack's Sound Map, its "Effect" cues; the RA_Sound markers in
	-- the clips are mostly footsteps), where the revolver kicks up a frame later.
	Corvin = {
		Role = "Archer",
		Description = "Lies hidden in the grass and never misses twice.",
		Exclusive = true,
		Showcase = {
			Motion = "RA-GSL-069",
			Enter = { Motion = "RA-GSL-068", Then = "Breathe" },
			-- No aura round him on the podium (owner, 2026-11-04).
			Aura = false,
		},
		Health = 740,
		Scales = "Attack",
		Look = {
			Shirt = 8909256466,
			Pants = 13223051873,
			-- 1.0 Ghillie Suit - Green Jungle (Cosplay Box Store) over his clothes, its hood over his head.
			Layered = { { Id = 13905962208, Type = Enum.AccessoryType.Jacket } },
			-- Evaeko's Intimidating Face - Nougat on a hidden head, so the default head's eyes do not show through.
			FaceAccessory = "18150519164",
			HideHead = true,
			Skin = Color3.fromRGB(204, 142, 105),
		},
		-- Painted from a sheet of Play views of him and his weapons (Art/Portraits/concepts/corvin_sheet.png) with
		-- his face from a still doll in Edit, where no idle sinks it into his collar (owner, 2026-11-04: the first
		-- portraits' faces, corvin_v1 and v2, were wrong): his rifle on his shoulder, a glint on its scope
		-- (Art/Portraits/corvin.png = concepts/corvin_v3.png).
		Portrait = { Image = "rbxassetid://137323534490492", Face = { 185, 25, 700 } },
		-- The ability bar's icons per key (Art/Icons/Corvin, each a GenerateImage drawing on magenta in
		-- Art/Icons/keyed/Corvin from his weapons in Play, Art/Icons/concepts/Corvin, keyed by Tools/key_icons.py with
		-- --glow): his shots in gold as in a match, his bomb in fire; his dash shows him kicking. M1 is the pack's gun
		-- itself, drawn from its side in Edit (concepts/Corvin/gun_side_gold.png) and keyed without --glow, which ate
		-- its pinkish brass (owner, 2026-11-04: the first, keyed/Corvin/M1_revolver_old.jpg, was a revolver).
		Icons = {
			M1 = "rbxassetid://99910037025819",
			M2 = "rbxassetid://86034349121807",
			E = "rbxassetid://120191399955023",
			R = "rbxassetid://106343107467501",
			Dash = "rbxassetid://119322775683805",
		},
		-- His attacks' video in the heroes' cards, as Renka's (.local/recordings/corvin/corvin.mp4).
		Preview = {
			Video = PREVIEWS_2,
			From = 49.983,
			Length = 22.4,
			Starts = { M1 = 0, M2 = 4.5, E = 8.25, R = 12.75, Dash = 19.25 },
			Lines = {
				M1 = "Revolver shots at the first foe in their way.",
				M2 = "Seven quick shots as he sweeps his gun across.",
				E = "Fires a bomb round that bursts in fire where it hits.",
				R = "Looks through his rifle's scope for one heavy shot across the arena.",
				Dash = "A leaping kick that strikes where he lands.",
			},
		},
		Pack = "Gunslinger",
		-- His heavy rounds and bomb burst in fire (FireEffects.blast).
		Effects = "Fire",
		-- The pack's gun on his arm and the device at his side in every clip; the multitool, the scattergun and the
		-- rifle only in the clips that hold them (their opacity, Shared.Motion).
		Weapons = { "Gun", "SidearmDevice", "MultiTool", "Scattergun", "Rifle" },
		-- His bullets in flight (GunEffects, owner 2026-11-04): a revolver's round, seen leaving the gun's muzzle
		-- (`From`: the far end of the gun as he holds it); his bomb round and his rifle's bullet have their own (their
		-- kits' `Round`), each from the weapon its clip holds (their `ShotsFrom`).
		Projectile = {
			Gun = "Revolver",
			From = "Gun",
		},
		Motions = {
			Idle = "RA-GSL-015",
			Run = "RA-GSL-005",
			RunLeft = "RA-GSL-006",
			RunRight = "RA-GSL-007",
			Back = "RA-GSL-002",
			Takeoff = "RA-GSL-011",
			Air = "RA-GSL-012",
			Land = "RA-GSL-013",
			Death = "RA-GSL-030",
		},
		Kit = {
			-- One shot (087) over and over, no combo (owner, 2026-11-04), at the first enemy in its way. At Speed 1
			-- (0.65 s a shot) he fired faster than Rowan looses (0.62 s) and the clip looked hurried (owner,
			-- 2026-11-04); at 0.85 a shot takes 0.74 s with the pause after it, and 35 a shot keeps him about as strong
			-- a second as Rowan (47 against 48, both Ratio 0.5). Range 36, two more than Rowan's 34, for thinner shots
			-- (Width 1.2 to 1.5); his bullets fly at 150 as Jestrel's bolts do (Rowan's arrows 110).
			-- Held, he keeps his revolver up (owner, 2026-11-04): a shot within `Reset` seconds of the last one's
			-- start, before he lowers it, starts `Follow` seconds into the clip, where it is aimed, so it is not drawn
			-- again and its draw does not sound; the first shot is held back as long as the others come sooner, so
			-- they all follow 0.74 s apart.
			M1 = {
				Kind = "Combo",
				Speed = 0.85,
				Ratio = 0.5,
				Reset = 1.2,
				Follow = 0.27,
				Hits = {
					{
						Motion = "RA-GSL-087",
						Hit = 0.38,
						Recover = 0.15,
						Damage = 35,
						Range = 36,
						ProjectileSpeed = 150,
						Width = 1.2,
					},
				},
			},
			-- Seven quick shots off the multitool (033, owner 2026-11-04) as he swings it from his right across to his
			-- left, each from its muzzle and where it points then (owner, 2026-11-04): `Turns` is the bearing of its
			-- length at each release, measured on him in a match (its bone 011 poses it), 29° right to 82° left. So
			-- it sweeps a group rather than one enemy, and one enemy before him takes one or two. With 26 and Ratio
			-- 0.2 a shot it was the weakest M2 on one enemy by far, unused (owner, 2026-11-06): now each shot is as
			-- one of Mavorak's three fanned orbs grows (E: 80 and Ratio 0.5 an orb), 45 and Ratio 0.5, so one enemy
			-- takes 45 to 90 and a group up to 315.
			M2 = {
				Kind = "Throw",
				Motion = "RA-GSL-033",
				Indicator = "Cone",
				Cooldown = 8,
				Releases = { 0.748, 0.81, 0.856, 0.966, 1.07, 1.162, 1.23 },
				Turns = { 29, 2, -13, -46, -65, -75, -82 },
				ShotsFrom = "MultiTool",
				ProjectileSpeed = 150,
				Range = 40,
				Width = 1.5,
				Damage = 45,
				Ratio = 0.5,
			},
			-- A bomb round (045, owner 2026-11-04): one great slow round that bursts in fire where it hits, over
			-- everyone within 8 studs. As much as Shadowren's dagger on one enemy (110), but over several, so a
			-- lower Ratio (0.9 to 1.1) and 2 s longer to come back (10 to 8); it flies as slowly as that dagger and
			-- Mavorak's orbs (90), so it can be stepped away from.
			E = {
				Kind = "Throw",
				Motion = "RA-GSL-045",
				Round = "Bomb",
				ShotsFrom = "Scattergun",
				Indicator = "Arrow",
				Cooldown = 10,
				Release = 0.99,
				ProjectileSpeed = 90,
				Range = 40,
				Width = 2.5,
				OrbScale = 2.2,
				Blast = 8,
				Damage = 110,
				Ratio = 0.9,
			},
			-- The sniper shot (owner, 2026-11-04): R brings up the rifle (065, at `Raise` times its pace: in the clip
			-- it lies in his shoulder from 0.7 s) and he looks through its scope (HeroControls, Scope), the clip held
			-- `AimAt` seconds in. From `Ready` seconds, as soon as the rifle is up, a click fires (owner, 2026-11-04:
			-- at once, not after 0.9 s); `Hold`
			-- seconds after that it fires itself (a bot's after `BotHold`). The clip goes on from its kick (`Kick`) as
			-- he fires, and `Recover` seconds later he may act again. Meanwhile he walks at `WalkSpeed`, the camera
			-- zoomed to `Zoom` degrees, and everyone else sees a thin red line from him to where he aims. The bullet
			-- (`OrbScale` times his usual one, from the rifle) flies across the whole arena till it meets an enemy, a
			-- wall or the floor, and strikes `Headshot` times as hard on a hero's head (HeroKit.headshot). As much as
			-- Mortael's leap on one enemy (240, Ratio 1.3 as his), against Rowan's 160 to everyone in his fan and
			-- Mavorak's 320 round where his falls: one bullet, on one enemy, but from across the arena; a head takes
			-- 360, half a mage's health. Tried at 340 and 680 on the head, all but a kill from level 4, and back to
			-- this as unfair (owner, 2026-11-04): it grows with his level, rank and items, so later in a match a head
			-- may take all or nearly all. The red line everyone sees while he aims, the slow walk and the long
			-- cooldown are its price.
			R = {
				Kind = "Snipe",
				Motion = "RA-GSL-065",
				Round = "Rifle",
				Cooldown = 40,
				Raise = 3,
				Ready = 0.25,
				AimAt = 1.0,
				Hold = 4,
				BotHold = 1.2,
				Kick = 1.4,
				Recover = 0.6,
				WalkSpeed = 4,
				Zoom = 14,
				ProjectileSpeed = 320,
				Range = 1000,
				Width = 1,
				OrbScale = 1.6,
				ShotsFrom = "Rifle",
				Damage = 240,
				Ratio = 1.3,
				Headshot = 1.5,
			},
			-- A leaping kick to where he aims (Shift, 043, owner 2026-11-04): off the ground at 0.33 s of the clip, his
			-- right leg over and down at 0.83 s (the clip's loud strike, his foot furthest forward), down at 1.0 (at
			-- Speed 1.2 from 0.28 to 0.83 s), cut off before he spins his revolver. The kick strikes everyone he
			-- passed and within 6 studs of where he lands, as the Scythe Wielder's dash does (25 within 7): 30, a
			-- little less than the shot it had (35, one enemy), as it may strike several.
			Dash = {
				Kind = "Dash",
				Motion = "RA-GSL-043",
				Speed = 1.2,
				Cooldown = 6,
				Range = 14,
				Width = 3,
				Trail = false,
				Damage = 30,
				Ratio = 0.4,
				Start = 0.28,
				Move = 0.83,
				Stop = 1.1,
				Slash = { Time = 0.83, Range = 6 },
			},
		},
	},
	-- Haldrek (owner, 2026-11-05): a beast tank, the Beast Titan's head on Viking armour, with the RobloxAnimations
	-- Arena Fighter pack; his attacks chosen in the showroom, the sword fastest at the times below (Tools/clip_hits.py).
	Haldrek = {
		Role = "Tank",
		Description = "A beast of the north who shrugs off blows and stamps his foes flat.",
		Starter = true,
		-- His entrance: the pack's weapon pose, sword and shield raised, played a little faster so it ends soon
		-- after the transformation. No aura round him on the podium (owner, 2026-11-05: no aura).
		Showcase = {
			Motion = "RA-ARF-056",
			Enter = { Motion = "RA-ARF-055", Speed = 1.3, Then = "Breathe" },
			Aura = false,
		},
		Health = 1500,
		Scales = "Attack",
		Look = {
			-- R3demption Ugc's Beast Titan Head (a hair accessory). It is open at the back, so a plain head without a
			-- face fills it (owner, 2026-11-05), his whole body in the tan of the mask's face (its catalog picture's
			-- forehead and cheeks).
			HairAccessory = "90564049389483",
			BlankFace = true,
			-- Magic and Medieval's viking armour (alternative), and Blue infinity studios' Barbarian king shoulders
			-- and lynx fur cape.
			Shirt = 80990854645262,
			Pants = 128344217426150,
			ShouldersAccessory = "86670133750064,80354137910904",
			BackAccessory = "113570761386524",
			Skin = Color3.fromRGB(166, 136, 102),
		},
		-- Meshy's painting from his Edit sheet (Art/Portraits/concepts/haldrek_sheet.png): his thin striped horns,
		-- the sword upright before his plank shield (Art/Portraits/haldrek.png = concepts/haldrek_v1.png; v2's goat
		-- horns and round shield were not his).
		Portrait = { Image = "rbxassetid://120577193513027", Face = { 190, 45, 660 } },
		-- The ability bar's icons per key (Art/Icons/Haldrek, each a GenerateImage drawing on magenta in
		-- Art/Icons/keyed/Haldrek from his sword and shield in Edit, Art/Icons/concepts/Haldrek, keyed by
		-- Tools/key_icons.py --glow): his blows in sandy dust; his dash shows him.
		Icons = {
			M1 = "rbxassetid://133659705755264",
			M2 = "rbxassetid://116875743084209",
			E = "rbxassetid://108360445639753",
			R = "rbxassetid://129056945361620",
			Dash = "rbxassetid://107188406051734",
		},
		-- His attacks' video in the heroes' cards, as Renka's (.local/recordings/haldrek/final/haldrek.mp4).
		Preview = {
			Video = PREVIEWS_1,
			From = 21.867,
			Length = 21.7,
			Starts = { M1 = 0, M2 = 5.15, E = 10.2, R = 14.82, Dash = 19.03 },
			Lines = {
				M1 = "Three sword strikes at the foe in front of him.",
				M2 = "Two sword sweeps before him, then slams the ground around him.",
				E = "One great swing that knocks everyone before him far away.",
				R = "Four sword sweeps before him, then slams the ground around him.",
				Dash = "Charges forward, striking the foe he runs into.",
			},
		},
		Pack = "ArenaFighter",
		-- The pack's sword in his right hand and its shield on his left forearm, in every clip (ReplicatedStorage.
		-- ArenaFighter.Components, from the model uploaded by Tools/upload_model.py).
		Weapons = { "Sword", "Shield" },
		-- He has no aura: his slams, shockwaves and dash trail throw up sand and dust, nothing violet
		-- (ShadowEffects.Dust; owner, 2026-11-05).
		Effects = "Dust",
		Motions = {
			Idle = "RA-ARF-015",
			Run = "RA-ARF-005",
			RunLeft = "RA-ARF-006",
			RunRight = "RA-ARF-007",
			Back = "RA-ARF-002",
			Takeoff = "RA-ARF-011",
			Air = "RA-ARF-012",
			Land = "RA-ARF-013",
			Death = "RA-ARF-038",
		},
		Kit = {
			M1 = {
				Kind = "Combo",
				Speed = 0.85,
				Ratio = 0.53,
				Reset = 1.8,
				Hits = {
					{ Motion = "RA-ARF-027", Hit = 0.38, Recover = 0.4, Damage = 37, Range = 7, Angle = 140 },
					{ Motion = "RA-ARF-028", Hit = 0.38, Recover = 0.4, Damage = 42, Range = 7, Angle = 120 },
					{ Motion = "RA-ARF-029", Hit = 0.35, Recover = 0.5, Damage = 63, Range = 7, Angle = 160 },
				},
			},
			-- A low sweep of his sword before him (074, owner 2026-11-05: fastest at 0.32 s), then he leaps up and
			-- brings it down onto the ground (down at 1.48 s): the slam strikes everyone round him, harder than the
			-- sweep, as Korrund's M2 slam does (80).
			M2 = {
				Kind = "Flurry",
				Motion = "RA-ARF-074",
				Indicator = "Ring",
				Cooldown = 9,
				Hits = { 0.32, 1.48 },
				Slam = 1.48,
				SlamRadius = 10,
				SlamDamage = 80,
				SlamRatio = 0.4,
				Damage = 30,
				Ratio = 0.2,
				Range = 8,
				Angle = 150,
			},
			-- The blow of his charge (073) without the charge (owner, 2026-11-05): he stays where he stands, and his
			-- sword swinging up strikes everyone before him (0.92 s, its fastest swing in the clip, Tools/clip_hits.py),
			-- heroes and minions, and throws them away from him (Knockback: a little shorter than a jump pad's throw,
			-- 62 to 85 studs, but higher, 18 over the ground against its 13). Only the blow sounds (PackSounds'
			-- ChargeBlow).
			E = {
				Kind = "Flurry",
				Motion = "RA-ARF-073",
				InPlace = true,
				Indicator = "Cone",
				Cooldown = 10,
				Hits = { 0.92 },
				Damage = 70,
				Ratio = 0.45,
				Range = 9,
				Angle = 120,
				Knockback = { Distance = 44, Height = 18, Time = 1.15 },
			},
			R = {
				Kind = "Flurry",
				Motion = "RA-ARF-042",
				Indicator = "Cone",
				Cooldown = 40,
				Hits = { 0.25, 0.45, 1.05, 1.38 },
				-- The last blow strikes the ground (owner, 2026-11-05): everyone within SlamRadius, with its ring. About
				-- 180 in all, as a tank's (owner, 2026-11-05: 240 matched the warriors' and the sniper's R).
				Slam = 1.38,
				SlamRadius = 10,
				SlamDamage = 90,
				SlamRatio = 0.45,
				Damage = 30,
				Ratio = 0.15,
				Range = 9,
				Angle = 150,
			},
			Dash = {
				Kind = "Dash",
				Motion = "RA-ARF-008",
				Speed = 1.2,
				Cooldown = 9,
				Range = 12,
				Width = 4,
				Damage = 20,
				Ratio = 0.2,
				Start = 0.05,
				Move = 0.35,
				Stop = 0.5,
			},
		},
	},
	-- Renka (a working name; owner, 2026-11-06): a shrine guard with a spear, the RobloxAnimations Lancer pack. Her
	-- M2, E, R and dash are the owner's choice from the showroom, her M1 still a placeholder; the times are where the
	-- spear moves fastest and where the clips lift her and set her down (Tools/clip_hits.py).
	Renka = {
		Role = "Warrior",
		Description = "A shrine guard whose spear strikes before her foes are in reach.",
		Starter = true,
		Showcase = {
			Motion = "RA-LAN-074",
			-- Her entrance: the pack's Weapon pose — enter, which ends in her pose (owner, 2026-11-27: Battle Rally's
			-- sound was too much).
			Enter = { Motion = "RA-LAN-073", Then = "Breathe" },
			-- Her glowing red eyes, and the red of her hakama (owner, 2026-11-06).
			Aura = Color3.fromRGB(220, 36, 30),
		},
		Health = 1050,
		Scales = "Attack",
		Look = {
			-- Nexus Exchange's Shrine Maiden Robes (1.0), made for the blocky body.
			Layered = { { Id = 11642627029, Type = Enum.AccessoryType.Jacket } },
			HairAccessory = "134309143042240",
			-- minokumi's (GLOWING) Elegant Pretty Anime Girl Face Red: a dynamic head with glowing red eyes.
			Head = 109868268926203,
			Mood = 14618207727,
			Skin = Color3.fromRGB(240, 206, 176),
			Legs = Color3.fromRGB(58, 52, 50),
		},
		-- Her real face from Studio painted over in the portraits' style, so the head keeps its narrow egg shape
		-- (Art/Portraits/renka.png = concepts/renka_v4.png; owner, 2026-11-06).
		Portrait = { Image = "rbxassetid://87677763162516", Face = { 190, 20, 620 } },
		-- The ability bar's icons per key (Art/Icons/Renka, each a GenerateImage drawing on green in
		-- Art/Icons/keyed/Renka, keyed by Tools/key_icons.py --glow), crimson as her aura.
		Icons = {
			M1 = "rbxassetid://131321396441612",
			M2 = "rbxassetid://122756557890351",
			E = "rbxassetid://135667125466457",
			R = "rbxassetid://116565754580889",
			Dash = "rbxassetid://79190676541386",
		},
		-- Her attacks' video in the heroes' cards (Client.HeroPreview): M1, M2, E, R and Dash one after another
		-- (.local/recordings/renka/final/renka.mp4) in the shared video, each key's first second in her stretch, and
		-- what each does under it.
		Preview = {
			Video = PREVIEWS_1,
			From = 0,
			Length = 21.867,
			Starts = { M1 = 0, M2 = 4.52, E = 9.38, R = 13.48, Dash = 18.6 },
			Lines = {
				M1 = "Three quick spear strikes at the foe in front of her.",
				M2 = "Sweeps and twirls her spear, striking everyone around her four times.",
				E = "Vaults on her spear and strikes everyone where she lands.",
				R = "Dives from the sky spear first, then sweeps around her once.",
				Dash = "Vaults forward, striking everyone she passes.",
			},
		},
		Pack = "Lancer",
		-- The pack's spear in her left hand, in every clip (ReplicatedStorage.Lancer.Components; a placeholder until
		-- the spear's model is chosen).
		Weapons = { "Spear" },
		Effects = "Red",
		Motions = {
			Idle = "RA-LAN-015",
			Run = "RA-LAN-005",
			RunLeft = "RA-LAN-006",
			RunRight = "RA-LAN-007",
			Back = "RA-LAN-002",
			Takeoff = "RA-LAN-011",
			Air = "RA-LAN-012",
			Land = "RA-LAN-013",
			Death = "RA-LAN-033",
		},
		Kit = {
			M1 = {
				Kind = "Combo",
				Speed = 1,
				Ratio = 0.6,
				Reset = 1.8,
				Hits = {
					{ Motion = "RA-LAN-023", Hit = 0.35, Recover = 0.35, Damage = 45, Range = 9, Angle = 90 },
					{ Motion = "RA-LAN-024", Hit = 0.32, Recover = 0.35, Damage = 50, Range = 9, Angle = 110 },
					{ Motion = "RA-LAN-025", Hit = 0.38, Recover = 0.45, Damage = 70, Range = 9, Angle = 90 },
				},
			},
			-- Her spear swept once round her, twirled over her head and thrust out before her (046, owner 2026-11-06):
			-- four blows to everyone round her within the spear's reach (its tip at 0.25, 0.55, 0.85 and 1.25 s,
			-- Tools/clip_hits.py), 120 in all, about as much as Haldrek's M2 sweep and slam together (110).
			M2 = {
				Kind = "Flurry",
				Motion = "RA-LAN-046",
				Indicator = "Ring",
				Cooldown = 8,
				Hits = { 0.25, 0.55, 0.85, 1.25 },
				Damage = 30,
				Ratio = 0.25,
				Range = 9,
				Angle = 360,
			},
			-- She plants her spear in the ground and vaults on it onto the spot aimed at (049, owner 2026-11-06: the
			-- spear in the ground at 0.2 s, down at 0.5), the clip in place as the game carries her, and spins round
			-- once as she lands: her landing strikes everyone within 8 studs with its red shockwave (owner, 2026-11-06),
			-- and the spear at its fastest at 0.8 s strikes them again; 120 in all, a little less than Mortael's leap
			-- (145).
			E = {
				Kind = "Leap",
				Motion = "RA-LAN-049",
				InPlace = true,
				Indicator = "Zone",
				Cooldown = 8,
				Range = 14,
				Radius = 8,
				Damage = 50,
				Ratio = 0.5,
				Takeoff = 0.2,
				Land = 0.5,
				Busy = 0.87,
				Swings = { Hits = { 0.8 }, Damage = 70, Ratio = 0.7, Range = 8 },
			},
			-- She vaults high into the sky and dives spear first onto the spot aimed at (061, owner 2026-11-06),
			-- striking everyone round it, then sweeps her spear round her once (2.25 s); the sweep back after it
			-- (2.8 s) only brings her spear back and strikes no one, and she may act again as the first ends (owner,
			-- 2026-12-02: a little too strong, 30 less). The clip leaps 36 studs up and 18 back on its own, out of her
			-- camera's view: played Grounded, the game lifts her as high instead (Rise, from 0.42 to 0.9 s, diving
			-- from 0.93 to the ground at 1.18) and carries her there, as far as Mortael's leap (22). 230 in all on one
			-- foe, against Kaeda's 260.
			R = {
				Kind = "Leap",
				Motion = "RA-LAN-061",
				InPlace = "Grounded",
				Indicator = "Zone",
				Cooldown = 40,
				Range = 22,
				Radius = 12,
				Damage = 200,
				Ratio = 1.2,
				Takeoff = 0.42,
				Land = 1.18,
				Rise = 36,
				RiseStart = 0.42,
				RiseEnd = 0.9,
				Fall = 0.93,
				Dive = true,
				Busy = 2.3,
				Swings = { Hits = { 2.25 }, Damage = 30, Ratio = 0.15, Range = 9 },
			},
			-- A vault on her spear to where she aims (Shift, 052, owner 2026-11-06), as Corvin's leaping kick: off the
			-- ground at 0.05 s of the clip, high in the air, the spear swept out before her as she comes down (its
			-- fastest at 0.65 s, 7 studs out, Tools/clip_hits.py), down at 0.72. It strikes everyone she passed and
			-- within 8 studs of where she lands, as Mortael's dash does (25 within 7, the spear a stud longer).
			Dash = {
				Kind = "Dash",
				Motion = "RA-LAN-052",
				Speed = 1.2,
				Cooldown = 7,
				Range = 14,
				Width = 4,
				Damage = 25,
				Ratio = 0.3,
				Start = 0.05,
				Move = 0.72,
				Stop = 0.95,
				Slash = { Time = 0.65, Range = 8 },
			},
		},
	},
	-- Astryn (owner, 2026-11-14; Celune while it was made): a star mage of ice, neither he nor she, with a star globe,
	-- the RobloxAnimations Celestial Caster pack, its keys chosen by the owner in the showroom (Workspace attribute
	-- "TestShowroom").
	Astryn = {
		Role = "Mage",
		Description = "Reads the stars and casts them down on its foes.",
		Price = 550,
		Showcase = {
			Motion = "RA-CLC-014",
			-- Scorching Release as the transformation (owner, 2026-11-14).
			Enter = { Motion = "RA-CLC-052", Then = "Breathe" },
			-- Icy blue (owner, 2026-11-14).
			Aura = Color3.fromRGB(120, 210, 255),
		},
		Health = 720,
		Scales = "Magic",
		Look = {
			-- White leggings (DuckXander) under Nexus Exchange's Y2K Thigh High Boots Black (1.0), WhiteAsh's Long
			-- Hooded Anime Trench Coat (White) made for the Girl Torso it wears with its left and right sleeves, with XO
			-- UGC's White Royal Cape with Silver Chain and Fur Collar over it, Butterfly Affects' long white hair, the
			-- White Sheep Horns and UGC Particles' glowing silver cross (owner, 2026-11-14; the sleeves back on
			-- 2026-11-15, with Accessory Archive's silver arm chain with a cross round the right one).
			Layered = {
				{ Id = 91265282155947, Type = Enum.AccessoryType.Pants },
				{ Id = 11520098466, Type = Enum.AccessoryType.Pants },
			},
			Torso = 48474356,
			BackAccessory = "80426763291184,133370331462933",
			ShouldersAccessory = "98924467432096,123807930500393,75820296970431",
			-- The arm chain is made for a bare arm and sank into the sleeve (owner, 2026-11-15).
			Widen = { ["Arm Chain (Right)"] = 1.18 },
			HairAccessory = "92210156770376",
			HatAccessory = "16479820563",
			NeckAccessory = "132110007873570",
			-- The clips turn its head up to 38 degrees aside and 16 back, which swung its long hair through the cape
			-- (owner, 2026-11-14): it turns only a third of that.
			HeadTurn = 0.35,
			-- [Animated] Anime Girl Monochrome Shadowed Head.
			Head = 138725165243806,
			Mood = 14618207727,
			Skin = Color3.fromRGB(246, 218, 196),
		},
		Portrait = { Image = "rbxassetid://102750772571390", Face = { 205, 45, 620 } },
		-- The ability bar's icons per key (Art/Icons/Astryn, each a GenerateImage drawing on green in
		-- Art/Icons/keyed/Astryn, keyed by Tools/key_icons.py --glow).
		Icons = {
			M1 = "rbxassetid://138913662602710",
			M2 = "rbxassetid://93274072750445",
			E = "rbxassetid://115299689594266",
			R = "rbxassetid://80890338941681",
			Dash = "rbxassetid://130507130352870",
		},
		-- Its attacks' video in the heroes' cards, as Renka's (.local/recordings/astryn/final/astryn.mp4).
		Preview = {
			Video = PREVIEWS_1,
			From = 109.383,
			Length = 21.583,
			Starts = { M1 = 0, M2 = 5.35, E = 9, R = 13.52, Dash = 19.07 },
			Lines = {
				M1 = "Three throws of its star globe, flying through every foe in its way.",
				M2 = "Sends its globe circling around it, striking everyone close four times.",
				E = "Splits its globe into two seeking stars that each strike a foe.",
				R = "Sinks its globe into the ground and bursts a pillar of ice up under its foes.",
				Dash = "Dashes forward on a trail of icy light, striking the foe it passes.",
			},
		},
		Pack = "CelestialCaster",
		-- The pack's star globe in its left hand (Tools/keyframe_pack.py); not its card case on the back (owner,
		-- 2026-11-14).
		Weapons = { "StarGlobe" },
		-- Its weapons that slowly turn round their own axis in its hand, in radians a second (HeroLook, Shared.Motion):
		-- the star globe about once in five seconds (owner, 2026-11-14).
		Turning = { StarGlobe = 1.25 },
		-- Its slams, shockwaves and trails in icy blue (ShadowEffects.Ice).
		Effects = "Ice",
		-- The star globe itself is its shot: it flies from its hand at the foe and back into it, hidden in the hand
		-- meanwhile (Returns, HeroControls; owner, 2026-11-14), turning as it goes in icy starlight instead of a trail
		-- (Frost: a glow, a turning rune circle, frost mist, sparkles and the little stars it leaves behind).
		Projectile = {
			Component = "StarGlobe",
			Returns = true,
			-- On through the ground rather than turning back off it (owner, 2026-11-14), and through walls and
			-- everything else as well (owner, 2026-11-16).
			ThroughAll = true,
			Spin = 6,
			Frost = Color3.fromRGB(120, 210, 255),
			Glow = Color3.fromRGB(120, 210, 255),
		},
		Motions = {
			Idle = "RA-CLC-015",
			Run = "RA-CLC-005",
			RunLeft = "RA-CLC-006",
			RunRight = "RA-CLC-007",
			Back = "RA-CLC-002",
			Takeoff = "RA-CLC-011",
			Air = "RA-CLC-012",
			Land = "RA-CLC-013",
			Death = "RA-CLC-031",
		},
		-- A mage as Mavorak and Jestrel (owner, 2026-11-14): the same M2 and Ratios as theirs, its R a little under
		-- their 315 and 320, as it comes sooner (1.35 s against their 3) and throws those it strikes up. Its globes
		-- strike again on the way back and fly through walls, so its combo and E strike less on the way out (owner,
		-- 2026-11-16): 108 a combo with the way back against their 96, about 52 a second to their 46-48.
		Kit = {
			-- Three throws of the globe, each on through every enemy in its way (Pierce; owner, 2026-11-15: it turned
			-- back stiffly off the first) and back from the end of its reach, striking everyone on the way back again for
			-- half (Back; owner, 2026-11-15: once it has gone all the way through them), at its fastest push forward in the clip
			-- (Tools/clip_hits.py: 0.42, 0.33 and 0.37 s). All three go equally fast, at Mavorak's pace (owner,
			-- 2026-11-14: 1.72 s for the three): each hit's own Speed brings its globe 0.33 s after the click and the
			-- next click 0.245 s later. A heavy globe flies slower than Jestrel's laser and faster than Mavorak's orb.
			M1 = {
				Kind = "Combo",
				Speed = 1.2,
				Ratio = 0.35,
				Reset = 1.5,
				Hits = {
					{
						Motion = "RA-CLC-023",
						Speed = 1.06,
						Hit = 0.42,
						Recover = 0.31,
						Damage = 20,
						Range = 30,
						ProjectileSpeed = 120,
						Width = 1.5,
						Pierce = true,
						Back = 0.5,
					},
					{
						Motion = "RA-CLC-033",
						Speed = 0.83,
						Hit = 0.33,
						Recover = 0.245,
						Damage = 22,
						Range = 30,
						ProjectileSpeed = 120,
						Width = 1.5,
						Pierce = true,
						Back = 0.5,
					},
					{
						Motion = "RA-CLC-034",
						Speed = 0.93,
						Hit = 0.37,
						Recover = 0.275,
						Damage = 30,
						Range = 30,
						ProjectileSpeed = 120,
						Width = 1.5,
						Pierce = true,
						Back = 0.5,
					},
				},
			},
			-- Four blows of the circling globe, 120 in all as Mavorak's slam, on a smaller ring (9 studs to his 12).
			M2 = {
				Kind = "Flurry",
				-- The globe circles round Astryn through the clip's two spins, 0.07 to 0.63 s (owner, 2026-11-14).
				Motion = "RA-CLC-053",
				Indicator = "Ring",
				Cooldown = 9,
				Hits = { 0.2, 0.35, 0.5, 0.63 },
				Damage = 30,
				Ratio = 0.2,
				Range = 9,
				Angle = 360,
				Orbit = { From = 0.07, To = 0.63, Out = 0.12, Back = 0.35, Radius = 7, Height = 2.5, Turns = -2 },
			},
			E = {
				Kind = "Throw",
				-- As Astryn throws its arms open from over its head, 0.75 s in, the globe splits in two that fly out at
				-- once (owner, 2026-11-14), each seeking one of the two nearest enemies all round Astryn within its
				-- Range, whichever way it faces (owner, 2026-11-15; none: both to the crosshair; one: both at it), on
				-- through it straight to the end of the Range striking no one else, and back to the hand, striking
				-- everyone on the way back again for half as the M1's globe does (owner, 2026-11-16). 100 on the way out
				-- and up to 150 with the way back, as they hardly miss and fly through walls (owner, 2026-11-16).
				Motion = "RA-CLC-044",
				ShotsFrom = "Hand",
				Indicator = "Ring",
				Cooldown = 11,
				Release = 0.75,
				Count = 2,
				Spread = 50,
				-- The globe splits over Astryn's head, one sliding out to each side, for 0.2 s before they fly.
				Seek = { Angle = 360, Turn = 8, Split = 0.2 },
				ProjectileSpeed = 110,
				Range = 30,
				Width = 1.5,
				Pierce = true,
				Back = 0.5,
				Damage = 50,
				Ratio = 0.3,
			},
			R = {
				-- Frostroot Eruption (owner, 2026-11-14): as Astryn reaches down, 0.85 s in, the globe goes into the
				-- ground and races under it to the spot; as Astryn pulls its hands up, 1.35 s, it bursts up there on a
				-- pillar of ice, grown, throwing those on it up; the pillar shatters as the hands come down, 2.05 s.
				-- One hard blow as the pillar bursts up (owner, 2026-11-14).
				Kind = "Strike",
				Motion = "RA-CLC-050",
				Indicator = "Zone",
				Cooldown = 40,
				Range = 30,
				Radius = 9,
				Strikes = { 1.35 },
				Busy = 2.05,
				Damage = 280,
				Ratio = 0.9,
				Knockback = { Distance = 6, Height = 14, Time = 0.9 },
				Erupt = { Dive = 0.85, Shatter = 2.05, Back = 0.4, Height = 11, Grow = 3 },
			},
			Dash = {
				-- A real dash on its jump's push-off, drawn out, with a trail of its icy blue (owner, 2026-11-14).
				Kind = "Dash",
				Motion = "RA-CLC-011",
				Speed = 0.4,
				Cooldown = 7,
				Range = 14,
				Width = 3,
				Damage = 22,
				Ratio = 0.25,
				Start = 0.03,
				Move = 0.28,
				Stop = 0.4,
			},
		},
	},
	-- Kraeven (a working name; owner, 2026-11-20): a new assassin in a black beaked mask, a black jacket over a grey
	-- shirt and dark trousers, with the RobloxAnimations Twinblade Fighter pack. A test entry for now: his kit is a
	-- placeholder until the owner picks every key's motion in the showroom.
	Kraeven = {
		Role = "Assassin",
		Description = "A beaked mask in the dark, and then nothing.",
		Exclusive = true,
		Showcase = {
			Motion = "RA-TBF-075",
			Enter = { Motion = "RA-TBF-074", Then = "Breathe" },
			-- A black aura (owner, 2026-11-20): dark smoke round him (Lobby.Showcase).
			Aura = Color3.fromRGB(12, 12, 14),
		},
		-- Black smoke as his aura (owner, 2026-11-20): his dash, slams and the ultimate's landing (ShadowEffects.Smoke).
		Effects = "Smoke",
		Health = 880,
		Scales = "Attack",
		Look = {
			-- Extraterrestrial Productions' "Mike Dalton" mask, shirt and pants, one outfit.
			Shirt = 74148184639298,
			Pants = 102951813597332,
			HatAccessory = "81497634067503",
			-- On trial (owner, 2026-11-20): Muwii UGC's "Black Cape" and the "Plague Doctor Scarf".
			BackAccessory = "129261109820873",
			NeckAccessory = "11332941936",
			-- The mask wraps the whole head, so the head under it is hidden.
			HideHead = true,
			-- His hands the cool white-grey of his shirt's strip, as in his portrait (owner, 2026-11-20).
			Skin = Color3.fromRGB(205, 205, 212),
		},
		Portrait = { Image = "rbxassetid://119243757457995", Face = { 180, 40, 620 } },
		-- The ability bar's icons per key (Art/Icons/Kraeven, each a GenerateImage drawing on green in
		-- Art/Icons/keyed/Kraeven, keyed by Tools/key_icons.py --glow).
		Icons = {
			M1 = "rbxassetid://79306258063289",
			M2 = "rbxassetid://128120282904157",
			E = "rbxassetid://93728098920083",
			R = "rbxassetid://133321031021143",
			Dash = "rbxassetid://87285768801481",
		},
		-- His attacks' video in the heroes' cards, as Renka's (.local/recordings/kraeven/kraeven.mp4).
		Preview = {
			Video = PREVIEWS_2,
			From = 102.817,
			Length = 22.267,
			Starts = { M1 = 0, M2 = 4.7, E = 9.15, R = 14.15, Dash = 19.4 },
			Lines = {
				M1 = "Quick cuts with both swords.",
				M2 = "Twice round low, then a spinning hop that strikes all around him.",
				E = "Throws both swords through his foes and catches them on the way back.",
				R = "Spreads wings of light, rises high and dives spinning onto the spot.",
				Dash = "A quick dash through his foes.",
			},
		},
		Pack = "TwinbladeFighter",
		-- The pack's two swords, one in each hand, drawn and sheathed as the clips say.
		Weapons = { "SwordRight", "SwordLeft" },
		-- His swords themselves are his E's shots, each out of its own hand and back into it, tumbling end over end
		-- with a dark trail and black smoke behind them (`Smoke`: its colours, unlit).
		Projectile = {
			Component = { "SwordRight", "SwordLeft" },
			Returns = true,
			Spin = 18,
			Trail = { Color3.fromRGB(40, 38, 46), Color3.fromRGB(8, 8, 10) },
			Smoke = { Color3.fromRGB(34, 32, 40), Color3.fromRGB(6, 6, 8) },
		},
		Motions = {
			Idle = "RA-TBF-015",
			Run = "RA-TBF-005",
			RunLeft = "RA-TBF-006",
			RunRight = "RA-TBF-007",
			Back = "RA-TBF-002",
			Takeoff = "RA-TBF-011",
			Air = "RA-TBF-012",
			Land = "RA-TBF-013",
			Death = "RA-TBF-033",
		},
		-- His numbers set against the other assassins, Shadowren and Kaeda (owner, 2026-11-20): the same health as
		-- Kaeda, his combo and dash as theirs; what reaches round him or through a line of enemies a little weaker
		-- than their blows on one, and his ultimate, which strikes everyone where he lands, weaker on one than theirs
		-- (about 260) but a little stronger than a warrior's leap (Mortael's 240 over 12 studs), as it is seen coming.
		-- M1 and Dash are still placeholders until the owner picks their motions in the showroom: the pack's three
		-- basic attacks, each striking as its swing sounds loudest (its cue at 0.30 s, loudest 0.06 s on), as fast as
		-- Shadowren's and Kaeda's cuts, and one quick move, timed as their dashes.
		Kit = {
			M1 = {
				Kind = "Combo",
				Speed = 1.25,
				Ratio = 0.6,
				Reset = 1.5,
				Hits = {
					{ Motion = "RA-TBF-023", Hit = 0.36, Recover = 0.2, Damage = 30, Range = 7, Angle = 110 },
					{ Motion = "RA-TBF-024", Hit = 0.36, Recover = 0.2, Damage = 35, Range = 7, Angle = 110 },
					{ Motion = "RA-TBF-025", Hit = 0.36, Recover = 0.2, Damage = 60, Range = 7, Angle = 110 },
				},
			},
			-- Twice round low with both swords, then a spinning hop and both brought down as he lands (060, owner
			-- 2026-11-20; the tips fastest at 0.27, 0.62 and 1.13 s, measured on the pack's rig), in place: three blows
			-- to everyone round him, 90 in all, as Shadowren's leap (90) and a little less than Kaeda's three ahead of
			-- her (96), as it strikes all round him; a warrior's (Renka's four round her, 120) stronger.
			M2 = {
				Kind = "Flurry",
				Motion = "RA-TBF-060",
				Indicator = "Ring",
				Cooldown = 8,
				Hits = { 0.27, 0.62, 1.13 },
				Damage = 30,
				Ratio = 0.3,
				Range = 8,
				Angle = 360,
			},
			-- Both swords thrown at once where the swords leave his hands in the clip (044, owner 2026-11-20: gone from
			-- 0.58 to 1.52 s), on through everyone in their way to 24 studs out and back into his hands as the clip has
			-- them again (out at 60 and back at 48 a second, 0.9 s), striking again for half on the way back: 60 out
			-- (both swords strike each enemy once) and up to 120 to one who stays in their way, against Shadowren's one
			-- dagger of 110 from 40 studs out, as his reach only 24 studs and the most only if the enemy does not step
			-- aside.
			E = {
				Kind = "Throw",
				Motion = "RA-TBF-044",
				Indicator = "Arrow",
				Cooldown = 9,
				Release = 0.58,
				Count = 2,
				Spread = 8,
				ProjectileSpeed = 60,
				Range = 24,
				Width = 2,
				Pierce = true,
				Back = 0.5,
				Damage = 60,
				Ratio = 0.6,
			},
			-- Wings of see-through blue light (owner, 2026-11-20): two great wings burst out of his back, two beats lift
			-- him 34 studs up (Flaps), he hangs a moment, then dives straight at the spot aimed at, spinning round and round
			-- (055's spin from 0.73 to 0.90 s, twice over and on into its blow at 1.18 s) and comes down on it with
			-- both swords: one blow to everyone within 9 studs of where he lands, 230: less than Kaeda's and Shadowren's
			-- ultimates on one (260, 264, mostly on one), as it strikes all there, reaches 30 studs and is seen coming
			-- for two seconds; a little less round than Mortael's leap (240 over 12 studs).
			R = {
				Kind = "Leap",
				Motion = "RA-TBF-012",
				MotionSpeed = 0.65,
				InPlace = "Grounded",
				Indicator = "Zone",
				Cooldown = 40,
				Range = 30,
				Radius = 9,
				Damage = 230,
				Ratio = 1.2,
				Rise = 34,
				RiseStart = 0.25,
				RiseEnd = 1.15,
				Flaps = { 0.25, 0.7 },
				Fall = 1.41,
				Takeoff = 1.41,
				Land = 2.2,
				Dive = true,
				Busy = 2.6,
				Spin = { Motion = "RA-TBF-055", From = 0.73, To = 0.9, Hit = 1.18, Loops = 2 },
				Wings = { Span = 26, Color = Color3.fromRGB(80, 170, 255) },
			},
			Dash = {
				Kind = "Dash",
				Motion = "RA-TBF-063",
				Speed = 1.3,
				Cooldown = 5,
				Range = 16,
				Width = 4,
				Damage = 20,
				Ratio = 0.3,
				Start = 0.05,
				Move = 0.34,
				Stop = 0.6,
			},
		},
	},
	-- Bjorn (owner, 2026-11-23; Taurok, a working name, while he was a minotaur): a viking tank with the
	-- RobloxAnimations Greataxe Berserker pack and its greataxe; his M1 and dash the owner's (2026-11-23).
	Bjorn = {
		Role = "Tank",
		Description = "A bull of a man with an axe to match.",
		Price = 650,
		Showcase = {
			Motion = "RA-GBK-071",
			-- His weapon pose's own entrance, ending in the pose he holds; 3.3 s long, played faster to end about when
			-- the others' do (2.7 s).
			Enter = { Motion = "RA-GBK-070", Speed = 1.25, Then = "Breathe" },
			-- Red, as his fury's (owner, 2026-11-23).
			Aura = Color3.fromRGB(220, 36, 30),
		},
		Health = 1500,
		Scales = "Attack",
		Effects = "Red",
		Look = {
			-- II_Lion801's whole Viking of Valhalla set, helmet, chestplate, pauldrons and cape, with Exo's Clothing's
			-- Viking Pants, on UGC bodies' Muscle Blocky body in his brown (owner, 2026-11-23, of ten sets): a body
			-- no bigger than the plain one, so the armour sits on it. Before it: the Mighty Minotaur head on
			-- Clockset's Muscular Blocky body ("7c", 2026-11-20), whose thick arms the catalog armour stood off, and
			-- the Fur Undead King Cape, whose fur collar is one rigid piece with it.
			Torso = 95509766428762,
			LeftArm = 77247553431224,
			RightArm = 134754172076665,
			LeftLeg = 89563508650489,
			RightLeg = 87248574988494,
			HatAccessory = "8721962095",
			FrontAccessory = "8724021813",
			ShouldersAccessory = "8721847569,8721863142",
			BackAccessory = "8721937027",
			Pants = 5563249288,
			BlankFace = true,
			Skin = Color3.fromRGB(120, 80, 56),
		},
		-- No beard under his helmet: the white fur is his chestplate's collar.
		Portrait = { Image = "rbxassetid://129406166059463", Face = { 235, 60, 620 } },
		-- The ability bar's icons per key (Art/Icons/Bjorn, each a GenerateImage drawing on green in
		-- Art/Icons/keyed/Bjorn, keyed by Tools/key_icons.py --glow).
		Icons = {
			M1 = "rbxassetid://124684925092764",
			M2 = "rbxassetid://133215694527693",
			E = "rbxassetid://73464689401458",
			R = "rbxassetid://131789301706823",
			Dash = "rbxassetid://89506102957610",
		},
		-- His attacks' video in the heroes' cards, as Renka's (.local/recordings/bjorn/bjorn.mp4).
		Preview = {
			Video = PREVIEWS_2,
			From = 0,
			Length = 28.483,
			Starts = { M1 = 0, M2 = 5.45, E = 10.9, R = 15.65, Dash = 24.82 },
			Lines = {
				M1 = "Three heavy swings of his greataxe.",
				M2 = "Spins twice with his axe, then slams it into the ground.",
				E = "Two sweeps around him, then a hop onto the spot and a slam.",
				R = "Roars himself into a fury: he runs faster and swings faster and harder.",
				Dash = "Charges ahead, striking everyone in his way.",
			},
		},
		Pack = "GreataxeBerserker",
		-- The pack's greataxe in his right hand, drawn and put away as the clips say.
		Weapons = { "Greataxe" },
		Motions = {
			Idle = "RA-GBK-015",
			Run = "RA-GBK-005",
			RunLeft = "RA-GBK-006",
			RunRight = "RA-GBK-007",
			Back = "RA-GBK-002",
			Takeoff = "RA-GBK-011",
			Air = "RA-GBK-012",
			Land = "RA-GBK-013",
			Death = "RA-GBK-033",
		},
		Kit = {
			M1 = {
				Kind = "Combo",
				Speed = 0.85,
				Ratio = 0.53,
				Reset = 1.8,
				Hits = {
					{ Motion = "RA-GBK-023", Hit = 0.4, Recover = 0.4, Damage = 37, Range = 7, Angle = 140 },
					{ Motion = "RA-GBK-024", Hit = 0.4, Recover = 0.4, Damage = 42, Range = 7, Angle = 120 },
					{ Motion = "RA-GBK-025", Hit = 0.4, Recover = 0.5, Damage = 63, Range = 7, Angle = 160 },
				},
			},
			-- He spins round twice with his axe out (044, owner 2026-11-23: fastest at 0.62 and 0.88 s, 6 studs out),
			-- striking everyone round him each time, then brings it down onto the ground before him (1.47 s): the slam
			-- strikes everyone round him with its shockwave, harder, as Haldrek's and Korrund's M2 slams do (80).
			M2 = {
				Kind = "Flurry",
				Motion = "RA-GBK-044",
				Indicator = "Ring",
				Cooldown = 9,
				Hits = { 0.62, 0.88, 1.47 },
				Slam = 1.47,
				SlamRadius = 10,
				SlamDamage = 80,
				SlamRatio = 0.4,
				Damage = 20,
				Ratio = 0.15,
				Range = 8,
				Angle = 360,
			},
			-- Two sweeps round him (035, owner 2026-11-23: the axe fastest at 0.35 and 0.88 s), then a hop onto the
			-- spot aimed at (off the ground at 0.97 s) and the axe into the ground as he comes down (1.65 s), striking
			-- everyone round it with its shockwave; the clip in place as the game carries him. About 90 on one foe, more
			-- than the other tanks' E (60 to 70) for its sweeps landing only up close (owner, 2026-11-23, from 110).
			E = {
				Kind = "Leap",
				Motion = "RA-GBK-035",
				InPlace = true,
				Indicator = "Zone",
				Cooldown = 10,
				Range = 12,
				Radius = 8,
				Damage = 50,
				Ratio = 0.3,
				Takeoff = 0.97,
				Land = 1.65,
				Swings = { Hits = { 0.35, 0.88 }, Damage = 20, Ratio = 0.15, Range = 7 },
			},
			-- He roars himself into a fury (056, owner 2026-11-23, over 050): after it he runs half again and swings his
			-- M1 three quarters again as fast, every hit a quarter harder: some 400 more on one foe, against the other
			-- tanks' 150 to 210 of their R, a little overpowered by the owner's wish (2026-11-23), burning in a
			-- red aura like a super saiyan's. The roar plays nearly whole, a quarter faster, as long as the growl under
			-- it, sped up with it (owner, 2026-11-23: Tools/hero_sounds.py's `rate`), and his fury lasts seven seconds
			-- after it.
			R = {
				Kind = "Fury",
				Motion = "RA-GBK-056",
				Speed = 1.25,
				Cooldown = 40,
				Cast = 1.75,
				Stop = 1.9,
				Duration = 8.75,
				Haste = 1.5,
				AttackSpeed = 1.75,
				Power = 1.25,
				Color = Color3.fromRGB(235, 40, 30),
				Range = 10,
			},
			Dash = {
				Kind = "Dash",
				Motion = "RA-GBK-058",
				Speed = 1.2,
				Cooldown = 9,
				Range = 12,
				Width = 4,
				Damage = 20,
				Ratio = 0.2,
				Start = 0.05,
				Move = 0.35,
				Stop = 0.5,
			},
		},
	},
	-- Zahra (Bunny until 2026-11-24, owner): a veiled desert dancer with chakrams, with the RobloxAnimations Blade
	-- Dancer pack and its two chakrams.
	Zahra = {
		-- The third archer (owner, 2026-11-24), with her chakrams for arrows.
		Role = "Archer",
		Description = "Veiled steps, sharp rings.",
		Exclusive = true,
		-- On the podium she comes in with her chakrams (061, her first) and stays in its last frame (owner, 2026-11-27:
		-- every other entrance tried, 065, 064, 058 and 017, and stepping into another stance, was worse).
		-- Her aura the desert's dust her dash throws up, in its colour (ShadowEffects.Dust; owner, 2026-11-24).
		Showcase = {
			Motion = "RA-BLD-062",
			Enter = { Motion = "RA-BLD-061", Then = "Breathe" },
			Aura = Color3.fromRGB(190, 158, 112),
			Dust = true,
		},
		-- An archer's, as Corvin's (740) and Rowan's (760).
		Health = 750,
		Scales = "Attack",
		-- Sand and dust, as her aura (owner, 2026-11-24).
		Effects = "Dust",
		Look = {
			-- A desert dancer (owner, 2026-11-24, over a green corset, two onesies and a hooded robe): Bd Fashion's black
			-- and gold belly dancer sultana, Hiba UGC's Arabian hair with gold coins, Dynasty of Dragons' black face
			-- veil with its gold beads, and over it only minokumi's dark eyes of the serious casual anime face.
			Shirt = 112393415929653,
			Pants = 93810180906158,
			HairAccessory = "136166032337446",
			FaceAccessory = "108171657382323",
			Head = 110160949877175,
			Mood = 14618207727,
			-- As it comes, the veil covers half her eyes.
			Fit = { VeilMask = { Lower = 0.32 } },
			Skin = Color3.fromRGB(205, 160, 120),
		},
		-- Art/Portraits/zahra.png: a GenerateImage painting from a Play shot of her
		-- (Art/Portraits/concepts/zahra_ref.png) in the style of Kaeda's and Kraeven's portraits.
		Portrait = { Image = "rbxassetid://83931862455158", Face = { 175, 30, 620 } },
		-- The ability bar's icons per key (Art/Icons/Zahra, each a GenerateImage drawing on green in
		-- Art/Icons/keyed/Zahra, keyed by Tools/key_icons.py --glow --clamp).
		Icons = {
			M1 = "rbxassetid://97120064158736",
			M2 = "rbxassetid://107682184138690",
			E = "rbxassetid://100736174459177",
			R = "rbxassetid://125638782868598",
			Dash = "rbxassetid://139383292059489",
		},
		-- Her attacks' video in the heroes' cards, as Renka's (.local/recordings/zahra/zahra.mp4).
		Preview = {
			Video = PREVIEWS_2,
			From = 176.5,
			Length = 20.35,
			Starts = { M1 = 0, M2 = 5.02, E = 9.17, R = 13.07, Dash = 17.73 },
			Lines = {
				M1 = "Throws her chakrams through her foes and back.",
				M2 = "Her chakrams circle around her like saw blades.",
				E = "Throws both chakrams at once through everyone in their way.",
				R = "Rolls her giant chakrams through the ground onto the spot.",
				Dash = "Dashes ahead in a cloud of dust.",
			},
		},
		Pack = "BladeDancer",
		-- The pack's two chakrams, one in each hand, drawn and put away as the clips say.
		Weapons = { "ChakramRight", "ChakramLeft" },
		-- His chakrams themselves are his shots (owner, 2026-11-23: every attack throws them), each out of its own
		-- hand and back into it, rolling on edge as they fly, in the pack's own colours, with no glow or stars (owner,
		-- 2026-11-24: she has no aura) but a white trail, so her throws are seen (owner, 2026-11-24).
		Projectile = {
			Component = { "ChakramRight", "ChakramLeft" },
			Returns = true,
			Spin = 20,
			Turn = CFrame.Angles(0, math.pi / 2, 0),
			Trail = { Color3.fromRGB(255, 255, 255), Color3.fromRGB(200, 200, 205) },
		},
		Motions = {
			Idle = "RA-BLD-015",
			Run = "RA-BLD-005",
			RunLeft = "RA-BLD-006",
			RunRight = "RA-BLD-007",
			Back = "RA-BLD-002",
			Takeoff = "RA-BLD-011",
			Air = "RA-BLD-012",
			Land = "RA-BLD-013",
			Death = "RA-BLD-031",
		},
		Kit = {
			-- One clip, 038 (Chakram technique 6), cut into its first two throws (owner, 2026-11-24: not its third):
			-- each click plays one of them, the second from where she crouches down after the first (0.83 s) to the
			-- next crouch (1.5 s). Her right chakram rising out of the first crouch (0.47 s), her left out of the
			-- second (1.13 s), each on through every enemy in its way and back, striking again for half on the way
			-- back, as Astryn's globe. Each hit's Recover ends as its part does. Coming round again, the first starts
			-- at the clip's first crouch (0.2 s), the pose nearest where the second leaves her (owner, 2026-11-24: from
			-- the clip's start she rose and crouched again, as a throw that failed). About 42 a second held down (63
			-- with every chakram striking back), between Corvin's 33 and Rowan's 48: an archer's, from nearer (26 studs
			-- against their 34 and 36) but through a line and twice; scaling with her Attack a little under theirs.
			M1 = {
				Kind = "Combo",
				Speed = 1.2,
				Ratio = 0.4,
				Reset = 1.5,
				Hits = {
					{
						Motion = "RA-BLD-038",
						Again = 0.2,
						Until = 0.83,
						Hit = 0.47,
						Recover = 0.22,
						Damage = 22,
						Range = 26,
						ProjectileSpeed = 100,
						Width = 2,
						Pierce = true,
						Back = 0.5,
						Side = 1,
					},
					{
						Motion = "RA-BLD-038",
						From = 0.83,
						Until = 1.5,
						Hit = 1.13,
						Recover = 0.23,
						Damage = 24,
						Range = 26,
						ProjectileSpeed = 100,
						Width = 2,
						Pierce = true,
						Back = 0.5,
						Side = -1,
					},
				},
			},
			-- Twice round (045, Chakram technique 13; owner, 2026-11-24) with both chakrams out of her hands circling
			-- round her as saw blades, as the clip lets them go (her right at 0.33 s, her left at 0.47) and has them
			-- back (1.23 s): four blows to everyone round her as they go round, 100 in all, a little more than
			-- Kraeven's three (90), on a smaller ring.
			M2 = {
				Kind = "Flurry",
				Motion = "RA-BLD-045",
				Indicator = "Ring",
				Cooldown = 8,
				Hits = { 0.45, 0.65, 0.85, 1.05 },
				Damage = 25,
				Ratio = 0.25,
				Range = 8,
				Angle = 360,
				Orbit = {
					From = 0.33,
					Lag = 0.14,
					To = 0.9,
					Out = 0.12,
					Back = 0.33,
					Radius = 5.5,
					Height = 0.5,
					Turns = -1.5,
				},
			},
			-- Once round and both chakrams thrown at once (043, Chakram technique 11; owner, 2026-11-24), as the clip
			-- lets them go (0.8 s), side by side where she aims (owner, 2026-11-24: an archer's, not seeking enemies as
			-- Astryn's do), on through everyone in their way and back, striking again for half on the way back, as
			-- Kraeven's two swords: 55 out and up to 110 to one who stays in their way, against his 60 and 120.
			E = {
				Kind = "Throw",
				Motion = "RA-BLD-043",
				Indicator = "Arrow",
				Cooldown = 10,
				Release = 0.8,
				Count = 2,
				-- Close together, so both strike the one she aims at.
				Spread = 8,
				ProjectileSpeed = 100,
				Range = 28,
				Width = 2,
				Pierce = true,
				Back = 0.5,
				Damage = 55,
				Ratio = 0.55,
			},
			-- Both chakrams thrown down into the ground (053, Chakram ability 8; owner, 2026-11-24, after Astryn's
			-- Frostroot Eruption): out of her hands as the clip lifts them over her head (0.2 s), down into the ground
			-- before her as she throws them (0.4 s), grown five times, standing on edge half sunk, and rolling side by
			-- side to the spot aimed at, cutting a rift through the ground, slowly, so they look heavy (owner,
			-- 2026-11-24: in 0.35 s they rolled too fast); 60 to everyone they roll through and 200 as they strike
			-- the spot together (1.2 s), then back into her hands. 260 at most, as Kraeven's 230 and Kaeda's 260.
			R = {
				Kind = "Strike",
				Motion = "RA-BLD-053",
				Indicator = "Zone",
				Cooldown = 40,
				Range = 30,
				Radius = 8,
				Strikes = { 1.2 },
				Busy = 1.6,
				Damage = 200,
				Ratio = 1,
				Roll = {
					From = 0.2,
					Release = 0.4,
					Back = 0.4,
					Grow = 5,
					Gap = 4,
					Sink = 0.25,
					Width = 3,
					Damage = 60,
					Ratio = 0.3,
				},
			},
			Dash = {
				Kind = "Dash",
				Motion = "RA-BLD-055",
				Speed = 1.3,
				-- An archer's, as Corvin's and Rowan's.
				Cooldown = 6,
				Range = 14,
				Width = 4,
				Damage = 20,
				Ratio = 0.3,
				Start = 0.05,
				Move = 0.34,
				Stop = 0.6,
			},
		},
	},
}
-- A starter, so every player owns him.
Config.DefaultHero = "Kaeda"

-- A dead hero waits `Base` seconds and `PerLevel` more for every level past the first, so deaths cost more as the
-- match goes on; and `Streak` more for each time he died within `StreakWindow` seconds of his last death, at most
-- `StreakMax` more. Surviving StreakWindow seconds clears it.
-- A hero on one of his own team's spawn pads heals `Heal` of his health a second, in ticks of `Tick` seconds, unless
-- an enemy (a hero, a minion or a Master) hit him in the last `CombatPause` seconds, so he cannot camp there and heal
-- through a fight (owner, 2026-10-30; design 03).
Config.Pads = {
	Heal = 0.10,
	Tick = 1,
	CombatPause = 3,
}

-- The four portals (owner, 2026-11-02): a stone ring on a round pad beside each armory stall, between the stall and
-- the ruin on the gate's side, in two pairs that cross the arena: each joins one of Red's to the one of Blue's right
-- across the centre from it (`Spots`: where it stands, `At`, the spot its opening looks at, `Faces`: between the
-- team's two spawn pads on that side, so its heroes walk from their pads straight in, and the portal it leads `To`),
-- the kit's portal_ring at `Scale`. A hero, player or bot, who walks through a vortex, from either side, comes out of
-- the portal it leads to `Exit` studs past its ring, walking on the way he went (in from his own pads, out towards
-- the enemy's), and cannot go through again for `Again` seconds. Off (`Enabled`) since the owner found them not worth
-- their room in this small arena (2026-11-02); kept for a bigger map or another mode.
Config.Portals = {
	Enabled = false,
	Spots = {
		RedEast = { At = Vector3.new(76, 0, -69), Faces = Vector3.new(58, 0, -53), To = "BlueWest" },
		BlueWest = { At = Vector3.new(-76, 0, 69), Faces = Vector3.new(-58, 0, 53), To = "RedEast" },
		RedWest = { At = Vector3.new(-76, 0, -69), Faces = Vector3.new(-58, 0, -53), To = "BlueEast" },
		BlueEast = { At = Vector3.new(76, 0, 69), Faces = Vector3.new(58, 0, 53), To = "RedWest" },
	},
	Scale = 6,
	Exit = 4.5,
	Again = 1,
}

-- The arena's traps and ways (owner, 2026-11-02, the concepts in Art/Concepts/Gameplay), placed by ColosseumBuilder
-- on open sand here and there, not mirrored nor in line (owner: "een beetje random op lege plekken"), about as many on
-- each team's half, and run by HazardService, RuneGateService and the clients' views. Each can be switched off
-- (`Enabled`). A trap hurts every hero in it, of either team, by a share of his maximum health; minions and Masters
-- are not touched.

-- Two spike tiles on the lanes (`Spots`: where each lies, `At`, turned `Turn` degrees), `Width` studs: every `Every`
-- seconds its cracks glow `Warn` seconds, then its spikes stand `Height` studs up for `Up` seconds and strike each hero
-- on it once for `Damage` of his maximum health.
Config.Spikes = {
	Enabled = true,
	Spots = {
		{ At = Vector3.new(78, 0, 14), Turn = 17 },
		{ At = Vector3.new(-84, 0, -12), Turn = -9 },
	},
	Width = 10,
	Every = 9,
	Warn = 1.2,
	Up = 1,
	Height = 2.6,
	Damage = 0.12,
}

-- Two fire grates between the plateau and the cover (`Spots`), `Width` studs: every `Every` seconds, `Offset` after
-- the spikes so the two do not strike at once, a ring glows on it `Warn` seconds, then it burns `Burn` seconds,
-- hurting each hero within `Radius` of its middle by `Damage` of his maximum health every `Tick` seconds.
Config.FireGrates = {
	Enabled = true,
	Spots = { Vector3.new(40, 0, -10), Vector3.new(-38, 0, 20) },
	Width = 9,
	Every = 12,
	Offset = 6,
	Warn = 1.5,
	Burn = 2.5,
	Radius = 4.5,
	Damage = 0.05,
	Tick = 0.5,
}

-- Two net-thrower statues near the big side gates (`Spots`: where each stands, `At`, and the spot it aims at,
-- `Faces`, over open sand clear of the whole pillar by the gate, owner 2026-11-02), `Height` studs tall: a hero within `Reach` studs fires it (F), and after `Flight` seconds its net slows
-- every enemy of his team within `Range` studs in front of it, `Angle` degrees to either side, to `Slow` of his speed
-- for `Length` seconds. Then it reloads for `Cooldown` seconds, for both teams. Out of the game (owner, 2026-11-02).
Config.NetStatues = {
	Enabled = false,
	Spots = {
		{ At = Vector3.new(112, 0, 12), Faces = Vector3.new(70, 0, 24) },
		{ At = Vector3.new(-110, 0, -16), Faces = Vector3.new(-68, 0, -22) },
	},
	Height = 9,
	Reach = 10,
	Range = 36,
	Angle = 35,
	Flight = 0.5,
	Slow = 0.45,
	Length = 2.5,
	Cooldown = 25,
}

-- The Rune Gates, flat gold rune circles of `Width` studs in two pairs that cross the centre (`Spots`: where each
-- lies, `At`, and the gate it leads `To`): a hero, player or bot, who stands within `Middle` studs of a gate's middle
-- for `Channel` seconds comes out on the other, and cannot go through either again for `Again` seconds. Off
-- (`Enabled`) since the owner found their gold too faint on the sand (2026-11-02).
Config.RuneGates = {
	Enabled = false,
	Spots = {
		RedEast = { At = Vector3.new(34, 0, -34), To = "BlueWest" },
		BlueWest = { At = Vector3.new(-34, 0, 34), To = "RedEast" },
		RedWest = { At = Vector3.new(-34, 0, -34), To = "BlueEast" },
		BlueEast = { At = Vector3.new(34, 0, 34), To = "RedWest" },
	},
	Width = 10,
	Middle = 3,
	Channel = 0.8,
	Again = 4,
}

-- Six jump pads, three on each team's half, Red's Blue's turned half round the middle so it stays fair (owner,
-- 2026-11-02) (`Spots`: where each lies, `At`, and where it throws a hero, `To`, its arrows pointing there): from
-- before each throne onto the plateau, and from by each armory stall along the side into the other team's half, past
-- the inside of the whole pillar by the great door. `Width` studs: a hero who jumps onto one (walking onto it does
-- nothing) flies in an arc `Height` studs over the higher of its ends, low enough that from its top every hero's
-- shortest shot (30) still reaches 27 studs over the ground (owner, 2026-11-02), at `Speed` studs a second over the
-- ground but at least `Flight` seconds, and cannot jump again for `Again` seconds.
Config.JumpPads = {
	Enabled = true,
	Spots = {
		{ At = Vector3.new(-26, 0, 64), To = Vector3.new(-4, 0, 6) },
		{ At = Vector3.new(26, 0, -64), To = Vector3.new(4, 0, -6) },
		{ At = Vector3.new(80, 0, 64), To = Vector3.new(88, 0, -20) },
		{ At = Vector3.new(-80, 0, -64), To = Vector3.new(-88, 0, 20) },
		{ At = Vector3.new(-80, 0, 64), To = Vector3.new(-90, 0, -26) },
		{ At = Vector3.new(80, 0, -64), To = Vector3.new(90, 0, 26) },
	},
	Width = 8,
	Height = 13,
	Speed = 48,
	Flight = 1.4,
	Again = 1.5,
}

Config.Respawn = {
	Base = 6,
	PerLevel = 2.5,
	StreakWindow = 60,
	Streak = 3,
	StreakMax = 9,
}

-- Bots fill both teams up to `TeamSize` heroes, each picking in the draft the first hero of `Lineup` his team has
-- not picked yet (players' picks count too), else `Hero` (a player who leaves is played on by a bot with his hero),
-- each with its own hero's kit. A bot goes after an enemy hero anywhere in the
-- arena: the nearest one nobody of its team fights yet (no other bot chose him and no player of its team is within
-- `Taken` studs of him), and only when every one is taken the nearest of them, to help. With no enemy hero alive it
-- fights the nearest other enemy within `Sight` studs, else the nearest enemy minion, else waits at its lane's gate. It
-- plays as a person would, not
-- perfectly: after an ability, and on a new target, it waits `Reaction` seconds (between Min and Max) before its next
-- ability; between its swings it rests up to `Rest` seconds; what it shoots or throws leads its target by `Lead` of
-- the way and flies up to `Miss` studs beside that, near or far (owner, 2026-10-30: the archers missed everything with
-- 15 degrees and 0.2), kept on him till it lets go as a player keeps his crosshair on him, its leaps and dashes land up
-- to `Stray` studs from where it aimed. An
-- archer (a hero whose combo shoots, as Rowan) keeps `Keep` studs from an enemy hero, hops away from one within
-- `Flee`, looses his fan of arrows at a hero within `Fan` of its range, and into minions when 3 stand within `Crowd`
-- studs of the one he aims at. Only in the modes `Buys` lists (Config.Queue.Modes) does a bot shop, in every mode now
-- (owner, 2026-11-25; Ranked only from 2026-11-06; easier bots only in a training match, `Training`): at the armory it buys
-- its hero's build in
-- `Builds`, or else the one the armory recommends him (Config.ClassBuilds), in order, its parts first while the whole
-- is too dear, and it drinks a potion below `PotionAt` of its health.
-- It plays to kill the enemy Master (owner, 2026-11-25): an enemy hero within `Defend` studs of its own Master's zone
-- comes before every other; while its minions stand in a half of the enemy Master's zone and he is in that half, a bot
-- within `Siege` studs of that zone's middle goes to strike him, unless an enemy hero stands within `Sight` of it;
-- else, with no enemy hero that close, it kills the enemy minions within `Clear` studs, so its own get through, before
-- it goes after an enemy hero further off; and with no enemy left to fight it waits at the edge of the enemy zone, on
-- its own side, for its minions.
-- Each bot of a team plays its own lane (owner, 2026-11-25; BotService's LANES: the two sides, then the two through the
-- middle), so the minions are cleared quickly and the team gets to the enemy Master: with no enemy hero within
-- `Sight` it kills the enemy minions on its lane, then with over `Chance` of its health walks with the one of its
-- lane's minions nearest the enemy Master, `Escort` studs behind it, striking him as above; with its lane empty it
-- clears another lane's enemy minions, before it goes after an enemy hero further off.
-- Under `Retreat` of its health it goes back to heal till it has `Healed` of it (owner, 2026-11-25): by its armory
-- stall first when it carries fewer than `Potions` potions and can buy one, then onto its nearest spawn pad, which
-- heals (Config.Pads); but never out of a fight with a hero, where it fights on and drinks its potions (owner,
-- 2026-11-25). At the armory, alive or dead, it buys potions up to `Potions` before the rest of its build: as many
-- as it can carry (Config.Shop.Potion.Stack), drunk in a fight under `PotionAt` (owner, 2026-11-29). Out of a fight
-- with a hero, it steps over to its armory stall when it lies within `ShopTrip` studs and it can buy the next item of
-- its build, or has no potion left (owner, 2026-11-29).
-- A bot keeps on the enemy hero it fights, but when he has not hurt it in `Answer` seconds and another enemy hero
-- within `Sight` has, it turns on the one who hurt it last (owner, 2026-11-25).
-- The serpent (Config.Beast) comes before its lane, its minions and an enemy hero it only goes after (owner,
-- 2026-11-27: it matters most), but never its key (owner, 2026-12-15: they took it and let the serpent loose at once;
-- it is the players'). Only a fight with an enemy hero within `Sight` keeps it, while he or it struck
-- the other in the last `Busy` seconds, or one at its own Master.
-- A new player's first match is a training match (owner, 2026-12-09, as League's intro bots; QueueService): he and
-- three bots against four, every bot playing by `Training` over the rest (slower to answer, longer rests, wider
-- misses, fewer potions, going after an enemy hero only within `Hunt` studs, not across the arena), the bots of a
-- team without a player, and every bot hitting a player's hero, striking for `Damage` of what they would. Other new
-- players join it on either team while it starts (server Backfill).
Config.Bots = {
	Training = {
		Reaction = { Min = 2.4, Max = 4 },
		Rest = 1.8,
		Lead = 0.5,
		Miss = 4.5,
		Stray = 10,
		Potions = 1,
		PotionAt = 0.15,
		Hunt = 45,
		Damage = 0.6,
	},
	Answer = 3,
	Busy = 4,
	Retreat = 0.3,
	Healed = 0.9,
	Potions = 5,
	ShopTrip = 50,
	Defend = 10,
	Siege = 90,
	Clear = 40,
	Chance = 0.5,
	Escort = 6,
	TeamSize = 4,
	Hero = "Shadowren",
	-- Every hero at most once a team, the bots' at random (owner, 2026-11-01): each bot takes the first of these, shuffled
	-- per match and team (Shared.Lineup.botOrder), that its team does not play yet.
	Lineup = {
		"Shadowren",
		"Rowan",
		"Mavorak",
		"Brontar",
		"Mortael",
		"Jestrel",
		"Korrund",
		"Kaeda",
		"Corvin",
		"Haldrek",
		"Renka",
		"Astryn",
		"Kraeven",
		"Zahra",
	},
	Sight = 25,
	Taken = 20,
	Reaction = { Min = 1.3, Max = 2.6 },
	Rest = 0.9,
	Lead = 0.85,
	Miss = 2,
	Stray = 6,
	Keep = 18,
	Flee = 8,
	Fan = 0.6,
	Crowd = 8,
	Buys = { QuickPlay = true, Ranked = true },
	Builds = {
		Shadowren = {
			"IronSword",
			"HealthPotion",
			"HealthPotion",
			"Boots",
			"HuntersFang",
			"KnightsBlade",
			"Kingsbane",
			"SwiftBoots",
			"EclipseEdge",
			"Bloodthorn",
		},
	},
	PotionAt = 0.3,
}

-- Every hero walks `WalkSpeed`, and `AttackWalkSpeed` while a motion of his kit plays. Commands from a client for a
-- hit further than `Slack` studs beyond the server's ranges are ignored.
Config.Combat = {
	WalkSpeed = 16,
	AttackWalkSpeed = 5,
	Slack = 4,
	-- The sounds of every hit, for everyone on everything (HitFeedback), in turn, the first again after
	-- `HitSeriesReset` seconds without a hit: the Ranger pack's three body impacts, for every hero (owner,
	-- 2026-10-30; the Shadow Duelist pack holds the same ones). The other candidates stay in UiSound: "HitBody1",
	-- "HitBody2", "HitBody3" (Mixkit's three punches to the body), "HitPunch" (the single strong punch), "Hit", "HitLow",
	-- "HitRaw" (Tools/hit_sound.py), "HitGolf", "HitHeart".
	HitSounds = { "BodyImpact1", "BodyImpact2", "BodyImpact3" },
	HitSeriesReset = 1,
}

-- The arena's light, one of `Presets` by name: "Day" is the warm, sunny afternoon of the designs, "Cool" the same
-- afternoon a little darker, with less yellow and bluish shade and sky. `Flame` scales the braziers' lights
-- (brightness, reach), `Throne` those of the two braziers on each dais, beside the Master: softer, as they stand so
-- near him that his skin and white robe burned out white under the others' (owner, 2026-12-10).
Config.Lighting = {
	Preset = "Cool",
	Presets = {
		Day = {
			ClockTime = 14.2,
			Brightness = 3.2,
			Ambient = Color3.fromRGB(120, 110, 104),
			OutdoorAmbient = Color3.fromRGB(170, 160, 150),
			ColorShiftTop = Color3.new(0, 0, 0),
			EnvironmentDiffuseScale = 0.8,
			EnvironmentSpecularScale = 0.6,
			ShadowSoftness = 0.2,
			Exposure = 0,
			Atmosphere = {
				Density = 0.18,
				Offset = 0.05,
				Color = Color3.fromRGB(220, 230, 240),
				Decay = Color3.fromRGB(150, 170, 200),
				Glare = 0.2,
				Haze = 0.4,
			},
			Grade = { Saturation = 0.18, Contrast = 0.1, Brightness = 0.03, Tint = Color3.fromRGB(255, 250, 240) },
			Bloom = { Intensity = 0.5, Size = 24, Threshold = 1.4 },
			Flame = { Brightness = 1.4, Range = 6 },
			Throne = { Brightness = 0.5, Range = 4 },
		},
		Cool = {
			ClockTime = 15.6,
			Brightness = 2.5,
			Ambient = Color3.fromRGB(100, 104, 122),
			OutdoorAmbient = Color3.fromRGB(132, 138, 160),
			ColorShiftTop = Color3.fromRGB(225, 232, 255),
			EnvironmentDiffuseScale = 0.7,
			EnvironmentSpecularScale = 0.6,
			ShadowSoftness = 0.15,
			Exposure = -0.1,
			Atmosphere = {
				Density = 0.28,
				Offset = 0.08,
				Color = Color3.fromRGB(196, 208, 230),
				Decay = Color3.fromRGB(104, 118, 156),
				Glare = 0.1,
				Haze = 0.9,
			},
			Grade = { Saturation = 0.08, Contrast = 0.16, Brightness = -0.03, Tint = Color3.fromRGB(236, 241, 255) },
			Bloom = { Intensity = 0.6, Size = 24, Threshold = 1.25 },
			Flame = { Brightness = 2, Range = 7 },
			Throne = { Brightness = 0.7, Range = 4.5 },
		},
	},
	-- The storm the beast brings (client StormView; owner, 2026-12-03, after a video of a boss in another game): from
	-- the moment the ground starts to tremble the sky clouds over in `In` seconds, the light goes dark, cold and grey
	-- with blue fog that swallows the distance, and rain sets in; lightning flashes now and then, its thunder after
	-- it. From its death the sky clears again in `Out` seconds. The light and the fog go from the arena's preset to
	-- these; `Grade` is a grade of its own over the preset's (MatchGrade), from none. Dark and blue like the owner's
	-- screenshot of another game's storm, kept light enough to fight in. The sky is the arena's own, darkened by the
	-- fog's thick `Haze` (thick haze deepens to blue, so its `Color` is a warm grey): a sky can only be swapped, never
	-- faded, and every swap showed (owner, 2026-12-03: it has to be seamless).
	Storm = {
		In = 8,
		Out = 10,
		Brightness = 1,
		Ambient = Color3.fromRGB(60, 68, 88),
		OutdoorAmbient = Color3.fromRGB(70, 80, 104),
		ColorShiftTop = Color3.fromRGB(150, 165, 195),
		EnvironmentDiffuseScale = 0.6,
		-- Wet: what shines shines more.
		EnvironmentSpecularScale = 0.9,
		ShadowSoftness = 1,
		Exposure = -0.1,
		Atmosphere = {
			Density = 0.45,
			Offset = 0.1,
			Color = Color3.fromRGB(132, 124, 118),
			Decay = Color3.fromRGB(30, 42, 66),
			Glare = 0,
			Haze = 5,
		},
		Grade = { Saturation = -0.35, Contrast = 0.08, Brightness = 0, Tint = Color3.fromRGB(200, 214, 245) },
		-- A lightning flash: how bright the sky, the fog and the clouds light up (Color), the picture's brightening and
		-- the exposure's at its peak, and the seconds between flashes once the storm is full.
		Flash = {
			Color = Color3.fromRGB(214, 224, 255),
			Brightness = 0.22,
			Exposure = 0.9,
			Every = NumberRange.new(7, 15),
		},
	},
}

Config.Teams = {
	Blue = {
		Name = "Blue",
		Color = Color3.fromRGB(64, 132, 255),
		DarkColor = Color3.fromRGB(28, 52, 120),
	},
	Red = {
		Name = "Red",
		Color = Color3.fromRGB(235, 64, 64),
		DarkColor = Color3.fromRGB(110, 24, 24),
	},
}
Config.TeamOrder = { "Blue", "Red" }

-- The heroes' classes, in the order of the menu's and the armory's filters.
Config.Classes = { "Warrior", "Mage", "Archer", "Tank", "Assassin" }

-- Each class's build in buying order (Config.Items), as League's recommended items: the armory's Recommended tab shows
-- the build of the hero's class, or another class's when its filter is chosen. A hero's own `Build` (Config.Heroes)
-- goes before his class's.
Config.ClassBuilds = {
	Warrior = {
		"IronSword",
		"HealthPotion",
		"Boots",
		"GreatAxe",
		"IronBoots",
		"TowerShield",
		"ColossusMaul",
		"Bloodthorn",
		"EclipseEdge",
	},
	Mage = {
		"SpellTome",
		"HealthPotion",
		"Boots",
		"MagicStaff",
		"SageBoots",
		"Stormcrown",
		"EmberWand",
		"SoulfireStaff",
		"VoidScepter",
	},
	Archer = {
		"HuntingBow",
		"HealthPotion",
		"SwiftGloves",
		"HuntersQuiver",
		"Boots",
		"SwiftBoots",
		"KnightsBlade",
		"FarshotLongbow",
		"TempestString",
		"Kingsbane",
	},
	Tank = {
		"WarHelmet",
		"HealthPotion",
		"Boots",
		"BitterThorn",
		"BrambleMail",
		"IronBoots",
		"ThornwallAegis",
		"IronrootHeart",
		"CrownBulwark",
	},
	Assassin = {
		"IronSword",
		"HealthPotion",
		"Boots",
		"GreatAxe",
		"SandGlass",
		"SwiftBoots",
		"NightveilDagger",
		"EclipseEdge",
		"Kingsbane",
	},
}

-- The experience's places (Shared.Places): the lobby with the menu, where players come in and queue, and the match
-- place, whose reserved servers play one match each. Both carry the same code. They may be one place: its public
-- servers are then the lobby and its reserved servers the matches.
Config.Places = {
	Lobby = 78170556317933 :: number?,
	Match = 78170556317933,
}

-- The season, for the ranks and the pass: its number and when it ends (UTC).
Config.Season = {
	Number = 1,
	Ends = { year = 2027, month = 1, day = 31, hour = 23, min = 59, sec = 0 },
}

-- An update announced to every running server (server UpdateService, client UpdateBanner; owner, 2026-12-15): an
-- account of `Owners` types `/update <minutes>` (at most `MostMinutes`) in the chat of any server, or the agent
-- publishes {"at": <unix seconds>} through Open Cloud's MessagingService on `Topic`; `/update cancel` or
-- {"cancel": true} takes it back. Every server then shows a banner counting down to it and closes its queue, so no
-- match starts that the restart would cut. The owner restarts the servers himself (Creator Hub, Restart Servers for
-- Updates); a server still running `Grace` seconds after the time opens its queue again.
Config.Update = {
	-- mast3r (DraivoGames) and NoPanicEU.
	Owners = { 11859499496, 11931432876 },
	Topic = "Update",
	MostMinutes = 60,
	Grace = 900,
}

-- The game's Roblox badges (server BadgeAwards; owner, 2026-12-15, as Rivals has them): each one's badge id, made
-- through Open Cloud (legacy-badges), 0 for one not made yet (its icon: Art/Badges/v2/<name>.png, Tools/badge_art.py
-- store). Welcome on
-- coming in, and EarlyFighter too while `Early` is on (until the launch); FirstVictory a won match; MasterSlayer the
-- hero whose hit on the enemy Master was the last before he fell, at most `SlayerCredit` seconds before; SerpentTamer
-- letting the serpent loose with its key; MasterOf a hero's mastery at Config.Mastery.Title; RankedReady Ranked
-- unlocked (Shared.Ranks). The last three, and FirstVictory, also come to whoever already has them when he comes in.
Config.Badges = {
	Ids = {
		Welcome = 3873576355017141,
		EarlyFighter = 4222554974804297,
		FirstVictory = 2227206888404167,
		MasterSlayer = 2294030676569184,
		SerpentTamer = 946251296548255,
		MasterOf = 3855155323190999,
		RankedReady = 1285355425417211,
	},
	Early = true,
	SlayerCredit = 10,
}

-- A player's account (Shared.Account): what he starts with, and the account XP each level asks, `First` for the first
-- and `PerLevel` more for every one after it up to level `Plateau`, the same after it; there is no top level. The
-- accounts of `AlwaysWelcome` (by UserId) have their hero cleared every time they come into the lobby, so they always
-- see the welcome screen (Lobby.Welcome): none since 2026-11-27 (owner); others see it as a new player. The
-- accounts of `AlwaysNew` are new to the game again every time they come into the lobby from outside the game
-- (ProfileService): their next matches are their first, with its tips and bonus (Config.FirstMatch), to try them in
-- the real game; their totals and rank stay (owner, 2026-11-11): none since 2026-12-14 (NoPanicEU's from 2026-11-27,
-- owner). The
-- accounts of `AllHeroes` own every hero, a new
-- one as soon as it is in the game (ProfileService); those of
-- `AllEmotes` every emote, to try them all (owner, 2026-11-27).
Config.Account = {
	StartCoins = 500,
	First = 300,
	PerLevel = 50,
	Plateau = 30,
	AlwaysWelcome = {},
	AlwaysNew = {},
	-- mast3r (DraivoGames) and NoPanicEU (owner, 2026-12-03).
	AllHeroes = { 11859499496, 11931432876 },
	-- Accounts that lose their bought and earned heroes whenever they come in, to see the heroes as a new player does:
	-- mast3r from 2026-11-30 till 2026-12-03 (owner).
	NoHeroes = {},
	-- mast3r (DraivoGames) and NoPanicEU.
	AllEmotes = { 11859499496, 11931432876 },
}

-- The film mode for the trailer (client Film, server FilmService; owner, 2026-12-10): only the accounts of `Owners`
-- have it, in the real game; none since the trailer was done (owner, 2026-12-14: mast3r 11859499496 and NoPanicEU
-- 11931432876 had it), as its levels, ranks, swaps and sieges would be unfair in a match with players. `Toggle` turns it on and off (it stays on through teleports),
-- `Next` plays the next shot (after the last the first), `Again` the last one once more and `All` every next one in
-- turn, `Gap` seconds apart (for Tools/film.py, which records them and cuts them apart). In a match the heroes stay
-- on their pads after the cards while it is on, for at most `HoldMost` seconds, until its fly-over over the arena lets
-- them go. Only the heroes of `Cast` are filmed (owner, 2026-12-10): the bots of a match it is on in from the start
-- play them (Shared.Lineup.botOrder), its close-ups only show them and in the lobby they transform in this order. For
-- the fight's first `Duel` seconds those bots fight no enemy bot but the one of their own lane (BotService). For its
-- siege of Red's Master (FilmService) his most health is `Siege.Health` of his own, so the heroes fell him within the
-- shot, and his, his wardens', his minions' and his heroes' blows on their foes strike `Siege.Blow` as hard
-- (Damage.mitigated; owner, 2026-12-11: at their full blows the heroes of so early a match all fell within seconds;
-- with 0.14 the heroes of a filmed match, some minutes in, felled him in 12 seconds; at 0.3 blows his heroes, some
-- levels up on them, felled all four of them within 30 seconds).
-- For the trailer's gameplay (owner, 2026-12-13) it is turned on once the match has begun with the owner playing a
-- hero of his own: then the damage numbers and the bars over the heroes stay. `Swap` makes his hero the next of `Cast`
-- where he stands, with the share of health he had (FilmService, HeroService.swap), on or off, to film every hero in
-- a match or two.
Config.Film = {
	Owners = {},
	Toggle = Enum.KeyCode.P,
	Next = Enum.KeyCode.N,
	Again = Enum.KeyCode.J,
	All = Enum.KeyCode.K,
	Swap = Enum.KeyCode.C,
	Gap = 1.5,
	HoldMost = 600,
	-- Long enough for the duel shots (client Film's DUELS) after the fly-over and the stands.
	Duel = 90,
	Siege = { Health = 0.3, Blow = 0.15 },
	Cast = {
		"Shadowren",
		"Rowan",
		"Korrund",
		"Kaeda",
		"Corvin",
		"Renka",
		"Zahra",
		"Brontar",
		"Mortael",
		"Mavorak",
		"Kraeven",
		"Jestrel",
		"Haldrek",
		"Bjorn",
		"Astryn",
	},
}

-- Ranked (Shared.Ranks), as League of Legends (Docs/League_Reference.md): the tiers in order, the first `Divided` with
-- divisions IV to I of `DivisionLp` LP each; Legend above them with open LP, and Sunborn and Master the top `Top` of the
-- ladder among Legend's players. A player's first `Placements` matches only move his hidden rating (Elo, `K`, twice as
-- fast while placing, starting at `StartRating`); after them he is placed at the rank of his rating, at most at
-- `PlaceCap` (tier and division). A win then gives `Win` LP and a loss takes `Loss`, up to `Swing` more or less by how
-- far his rating stands above or below his rank's (one LP of swing per `SwingPer` rating), so at an even win rate he
-- stays where he is and only a better player climbs. LP over 100 rolls into the next division, LP under 0 into the one
-- below; after reaching a new tier he cannot drop out of it for `Shield` matches, and dropping out of a tier puts him
-- at one of `DemoteLp` (low, middle, high) by whether his rating stands `DemoteBand` below, near or above his new rank.
-- Ranked opens at account level `Level` after `QuickPlays` other matches, and once the game has `Heroes` heroes for
-- those who own that many. A new season (Config.Season, a year as League's) pays the `Gems` of the highest of
-- `SeasonRewards` his best tier reached, lowers his rank `Reset` divisions and asks his placements again, which then
-- place him no higher than that.
-- Each tier's `Colour` is its own (its name's on a dark plate, Widgets.tierColours), and its `Crest` the emblem
-- (Widgets.badge), as League's: a gem in a frame that grows with the tier, wings from Knight up and a crown on some
-- (the concept: Art/Icons/concepts/crest_concept_league.jpg). Each tier was drawn whole and again in parts (Cursor
-- GenerateImage on a key colour, Art/Icons/keyed/Crests); Tools/rank_crests.py fits the parts onto the whole drawing
-- and writes the layers into Art/Icons/Crests: `Body` (what stays still), `Wing` and `WingLeft` (the right wing on a
-- square centred on its root, where it turns, and its mirror), `Crown`, and `Shine` (the outline in white, for the
-- light sweeping over it). The layout gives, as fractions of the emblem's square, the right wing's root and its
-- square's size (the left one mirrored), the crown's middle and size, and the gem's middle and height; `Light` is the
-- gem's colour, which lights up at a promotion, and `Rays` the colour of a sunburst behind the emblem. `python3 Tools/rank_crests.py --check`
-- compares these numbers with the layers'.
Config.Ranked = {
	Tiers = {
		{
			Name = "Recruit",
			Colour = Color3.fromRGB(150, 150, 158),
			Crest = {
				Images = {
					Body = "rbxassetid://85266845151240",
					Shine = "rbxassetid://139711626382299",
				},
				Gem = { X = 0.4973, Y = 0.5013, Size = 0.5249 },
				Light = Color3.fromRGB(210, 220, 230),
			},
		},
		{
			Name = "Squire",
			Colour = Color3.fromRGB(200, 124, 66),
			Crest = {
				Images = {
					Body = "rbxassetid://127761519668296",
					Shine = "rbxassetid://128866587181400",
				},
				Gem = { X = 0.5, Y = 0.5197, Size = 0.4613 },
				Light = Color3.fromRGB(255, 176, 70),
			},
		},
		{
			Name = "Gladiator",
			Colour = Color3.fromRGB(86, 138, 214),
			Crest = {
				Images = {
					Body = "rbxassetid://93345210811537",
					Shine = "rbxassetid://126056830519572",
				},
				Gem = { X = 0.5044, Y = 0.5207, Size = 0.5062 },
				Light = Color3.fromRGB(100, 170, 255),
			},
		},
		{
			Name = "Knight",
			Colour = Color3.fromRGB(150, 182, 232),
			Crest = {
				Images = {
					Body = "rbxassetid://77071488414739",
					Shine = "rbxassetid://139799165996921",
					Wing = "rbxassetid://115591103602026",
					WingLeft = "rbxassetid://77494298491710",
				},
				Wing = { X = 0.7286, Y = 0.2871, Size = 1.0778 },
				Gem = { X = 0.4976, Y = 0.5306, Size = 0.3878 },
				Light = Color3.fromRGB(225, 240, 255),
			},
		},
		{
			Name = "Champion",
			Colour = Color3.fromRGB(242, 192, 64),
			Crest = {
				Images = {
					Body = "rbxassetid://88046008952075",
					Shine = "rbxassetid://116471510327987",
					Wing = "rbxassetid://118043062402798",
					WingLeft = "rbxassetid://112314972312051",
					Crown = "rbxassetid://100497241617488",
				},
				Wing = { X = 0.6773, Y = 0.3213, Size = 0.9194 },
				Crown = { X = 0.4988, Y = 0.164, Size = 0.3648 },
				Gem = { X = 0.5012, Y = 0.5401, Size = 0.4302 },
				Light = Color3.fromRGB(255, 70, 80),
			},
		},
		{
			Name = "Warlord",
			Colour = Color3.fromRGB(214, 60, 46),
			Crest = {
				Images = {
					Body = "rbxassetid://101935394862121",
					Shine = "rbxassetid://140545531818714",
					Wing = "rbxassetid://112030082771305",
					WingLeft = "rbxassetid://126172932739454",
				},
				Wing = { X = 0.7215, Y = 0.7154, Size = 1.3555 },
				Gem = { X = 0.5011, Y = 0.4994, Size = 0.4239 },
				Light = Color3.fromRGB(255, 120, 44),
			},
		},
		{
			Name = "Titan",
			Colour = Color3.fromRGB(46, 184, 172),
			Crest = {
				Images = {
					Body = "rbxassetid://138343276109681",
					Shine = "rbxassetid://121639732300134",
					Wing = "rbxassetid://106431017788470",
					WingLeft = "rbxassetid://96492431117029",
					Crown = "rbxassetid://118902287177281",
				},
				Wing = { X = 0.7427, Y = 0.2916, Size = 1.0169 },
				Crown = { X = 0.5005, Y = 0.1932, Size = 0.3549 },
				Gem = { X = 0.5038, Y = 0.5582, Size = 0.3699 },
				Light = Color3.fromRGB(90, 235, 225),
			},
		},
		{
			Name = "Legend",
			Colour = Color3.fromRGB(166, 96, 226),
			Crest = {
				Images = {
					Body = "rbxassetid://76782931798702",
					Shine = "rbxassetid://135130604933966",
					Wing = "rbxassetid://79725770156581",
					WingLeft = "rbxassetid://112334572970419",
					Crown = "rbxassetid://108517667718260",
				},
				Wing = { X = 0.6785, Y = 0.3389, Size = 0.8969 },
				Crown = { X = 0.4983, Y = 0.1893, Size = 0.3457 },
				Gem = { X = 0.5006, Y = 0.55, Size = 0.3824 },
				Light = Color3.fromRGB(196, 120, 255),
			},
		},
		{
			Name = "Sunborn",
			Colour = Color3.fromRGB(255, 160, 44),
			Top = 100,
			Crest = {
				Images = {
					Body = "rbxassetid://125691663367078",
					Shine = "rbxassetid://112033646096209",
					Wing = "rbxassetid://118010729328253",
					WingLeft = "rbxassetid://78248798351679",
					Crown = "rbxassetid://98902232992842",
				},
				Wing = { X = 0.6549, Y = 0.8059, Size = 1.529 },
				Crown = { X = 0.4989, Y = 0.1948, Size = 0.3514 },
				Gem = { X = 0.5005, Y = 0.5473, Size = 0.3699 },
				Light = Color3.fromRGB(255, 186, 70),
				Rays = Color3.fromRGB(255, 196, 90),
			},
		},
		{
			Name = "Master",
			Colour = Color3.fromRGB(34, 28, 32),
			Top = 10,
			Crest = {
				Images = {
					Body = "rbxassetid://125131061184971",
					Shine = "rbxassetid://114695706203729",
					Wing = "rbxassetid://139998618826533",
					WingLeft = "rbxassetid://129870317534914",
					Crown = "rbxassetid://101598241915939",
				},
				Wing = { X = 0.6521, Y = 0.3523, Size = 0.8645 },
				Crown = { X = 0.4989, Y = 0.1969, Size = 0.3279 },
				Gem = { X = 0.5005, Y = 0.5254, Size = 0.3457 },
				Light = Color3.fromRGB(255, 56, 64),
				Rays = Color3.fromRGB(255, 70, 60),
			},
		},
	},
	-- The emblem's light (Widgets.badge): the sunburst behind the top tiers, the gem's glow and the ring a promotion
	-- sends out (Tools/rank_crests.py draws them, white, for the tier's colours), and the twinkles round a living one's
	-- gem (white as well; once drawn there too, its file is no longer kept).
	CrestLight = {
		Glow = "rbxassetid://77415747608133",
		Rays = "rbxassetid://82823204615889",
		Ring = "rbxassetid://99475918052313",
		Sparkle = "rbxassetid://104974811816524",
	},
	Divided = 7,
	DivisionLp = 100,
	Win = 20,
	Loss = 20,
	Swing = 10,
	SwingPer = 20,
	K = 32,
	StartRating = 1000,
	Placements = 5,
	PlaceCap = { Tier = 7, Division = 3 },
	Shield = 10,
	DemoteLp = { 25, 50, 75 },
	DemoteBand = 100,
	Level = 15,
	QuickPlays = 10,
	Heroes = 8,
	Reset = 4,
	-- Every tier pays (owner, 2026-11-30).
	SeasonRewards = {
		{ Tier = 1, Gems = 25 },
		{ Tier = 2, Gems = 50 },
		{ Tier = 3, Gems = 100 },
		{ Tier = 4, Gems = 200 },
		{ Tier = 5, Gems = 300 },
		{ Tier = 6, Gems = 400 },
		{ Tier = 7, Gems = 500 },
		{ Tier = 8, Gems = 700 },
		{ Tier = 9, Gems = 1000 },
		{ Tier = 10, Gems = 1500 },
	},
}

-- The season pass (design 13, Shared.Pass), the BATTLE PASS: `Levels` levels of `XpPerLevel` pass XP each. Every
-- level has a reward on the free track and one on the premium track: a hero, an emote, a boost that doubles the
-- account and pass XP of the matches played in the next `Boost` seconds (free, at `BoostLevels`, so a new player
-- reaches Ranked's level sooner), or gems (Config.Gems; owner, 2026-11-30): `FreeGems` on the free track, about a
-- hundred in all, never a hero's price; `PremiumGems` on the premium track and `PremiumBigGems` at `BigLevels`, about
-- 700 in all, more than a hero's. The premium track is bought for each pass, for Robux (`Premium` on).
-- A pass runs `Weeks` weeks, apart from the ranked season (Config.Season; owner, 2026-11-03): from a Friday at `Hour`
-- o'clock Dutch time (summer time included) to the same hour `Weeks` weeks later, when the next begins. The first
-- begins at the launch, on the Friday `Launch` ({ year, month, day }; nil until the date is known); before it runs a
-- test pass, number 0, whose progress the first clears.
Config.Pass = {
	Weeks = 6,
	Hour = 16,
	Launch = nil :: { year: number, month: number, day: number }?,
	Levels = 30,
	XpPerLevel = 500,
	Boost = 3600,
	BoostLevels = { 1, 7, 10, 15, 20, 25 },
	FreeGems = 5,
	PremiumGems = 25,
	PremiumBigGems = 50,
	BigLevels = { 5, 10, 15, 25 },
	Premium = true,
	-- What the pass sells for Robux (owner, 2026-12-03, priced as other games' passes): each a Developer Product
	-- (`Product`, its icon Tools/ui_textures.py pass) for `Robux`, opening the pass's own track of the pass running when
	-- `Premium` and raising its level by `Levels` (Shared.Pass.buy, GemService). On screen it is the "battle pass",
	-- never "premium" (owner, 2026-12-03).
	Products = {
		Premium = { Robux = 599, Product = 3739075090, Premium = true, Levels = 0 },
	},
	-- Levels for Robux, bought by tapping a level not yet reached (owner, 2026-12-03, as Fortnite did): `SkipRobux`
	-- each, `Skips[n]` the Developer Product of n levels, as a product's price cannot change with what he buys. The
	-- bundle of the pass with ten levels (3739075205) is off sale.
	SkipRobux = 99,
	Skips = {
		3739075154,
		3739081363,
		3739081387,
		3739081419,
		3739081445,
		3739081467,
		3739081487,
		3739081506,
		3739081538,
		3739075178,
		3739081611,
		3739081630,
		3739081653,
		3739081671,
		3739081700,
		3739081719,
		3739081739,
		3739081760,
		3739081776,
		3739081827,
		3739081847,
		3739081866,
		3739081887,
		3739081908,
		3739081919,
		3739081936,
		3739081951,
		3739081973,
		3739081985,
	},
	-- Every pass has two heroes on each track (owner, 2026-11-30), `Exclusive` ones (Config.Heroes): one early and one
	-- at the last level, at `HeroLevels`, in order. `Heroes` names them by the pass's number as `Emotes` does, new
	-- heroes every pass. One he already owns pays `HeroGems` instead.
	HeroLevels = { Free = { 3, 30 }, Premium = { 1, 30 } },
	Heroes = {
		[0] = { Free = { "Zahra", "Corvin" }, Premium = { "Jestrel", "Kraeven" } },
		[1] = { Free = { "Zahra", "Corvin" }, Premium = { "Jestrel", "Kraeven" } },
	} :: { [number]: { Free: { string }, Premium: { string } } },
	HeroGems = 100,
	-- Every pass has emotes (Config.Emotes) at the same levels (owner, 2026-11-03): two on the free track, the second
	-- the cooler, and four on the premium track (owner, 2026-11-30: one more), the last the coolest, at `EmoteLevels`,
	-- in order. `Emotes` names them by the pass's number; the test pass has the first's. Each track's first is in the
	-- first seven levels, so the pass shows some variety as soon as it opens (owner, 2026-11-03).
	EmoteLevels = { Free = { 5, 24 }, Premium = { 3, 12, 20, 28 } },
	Emotes = {
		[0] = { Free = { "HeelToe", "SillyDance" }, Premium = { "Showtime", "Ritual", "Whirlwind", "Breakdance" } },
		[1] = { Free = { "HeelToe", "SillyDance" }, Premium = { "Showtime", "Ritual", "Whirlwind", "Breakdance" } },
	} :: { [number]: { Free: { string }, Premium: { string } } },
}

-- The emotes (owner, 2026-11-03): dances of the Dance Collection (Docs/Third_Party.md), played on any hero's body
-- (Motion.lend), in the lobby on the podium for the player himself and in a match for everyone, from the wheel (the
-- Play page's EMOTE button, or G held down in a match). A dance in a match ends when the hero moves, attacks, is hit
-- or dies, and another can only start `Cooldown` seconds after the last. Every player has the `Default` ones; the
-- others come from the passes (Config.Pass.Emotes). Each is its clip `Motion`, played once after its `Start` if it
-- has one (owner, 2026-11-27: all as Groove, none over and over).
-- Every dance of the pack is in `List` with its icon (owner, 2026-11-03), the ones of no pass yet kept for the next
-- passes in this order (two free, three premium each): pass 2 QuickStep, BunnyHop; Wiggle, Twirl, RingDance. Pass 3
-- SideShuffle, PumpIt; Flow, Hopscotch, Mambo. Pass 4 Swing, Festival; FireDance, FanDance, Spotlight. Pass 5 Jig,
-- Waltz; Harvest, Jive, PopStar. Ritual went to the first pass as its fourth premium one. Hype is the first match's own (`FirstMatch`, owner 2026-11-06,
-- Config.FirstMatch.Emote), earned only by playing it. Not to be used: 002 (the same as 003), 029 (as 017), 030 (as
-- 031) and the Pole Dance (032, made for a pole the pack does not have).
Config.Emotes = {
	Pack = "DanceCollection",
	-- How the pack's clips' ids begin.
	Prefix = "RA-DNC-",
	Cooldown = 3,
	-- The song each dances to while it lasts (EmoteSong; owner, 2026-11-27): Roblox's own licensed music from the
	-- Creator Store (APM Music's, Docs/Third_Party.md), looped, all electro funk and disco as Groove's (the owner's
	-- pick; songs to each dance's own style, waltz, jig and folk among them, were not), and all short edits of 20 to 35
	-- seconds as Groove's 20 (owner: whole songs of three minutes were too long).
	Songs = {
		BoxStep = "rbxassetid://1847784964", -- Fun Funk B
		HappyFeet = "rbxassetid://9038367978", -- Funky Disco Beats 15 Second (owner, 2026-11-27: another than Disco Dancing Party)
		Groove = "rbxassetid://1836161308", -- Fat Electro Funk
		HeelToe = "rbxassetid://1847513338", -- T Bolt Funk Steppers B
		SillyDance = "rbxassetid://1836161536", -- Electro Funk Fun (20 s)
		Showtime = "rbxassetid://1842869246", -- Shine Out (30 s)
		Whirlwind = "rbxassetid://1836029474", -- Electro Funk Journey
		Breakdance = "rbxassetid://1842829678", -- Funky Bass
		QuickStep = "rbxassetid://1847785003", -- Fun Funk D
		BunnyHop = "rbxassetid://1836161111", -- Electro Funk Fun
		Wiggle = "rbxassetid://1842829458", -- What The Funk
		Twirl = "rbxassetid://1847606805", -- Under The Disco Ball Remix D
		RingDance = "rbxassetid://1835908601", -- Disco Dancing Party (30 s)
		SideShuffle = "rbxassetid://1836491995", -- Funky House 30
		PumpIt = "rbxassetid://1844648736", -- Funky House 29
		Flow = "rbxassetid://9043499703", -- Living Easy (b 30)
		Hopscotch = "rbxassetid://1847513388", -- Seven League Boots B
		Mambo = "rbxassetid://1842581885", -- Funky House Groove
		Swing = "rbxassetid://1842869361", -- Funkadelic (30 s)
		Festival = "rbxassetid://9044574995", -- Shake the Dancefloor (a 30)
		FireDance = "rbxassetid://1842829648", -- Double Funk
		FanDance = "rbxassetid://9043499458", -- Holding On to Your Lies (b 30)
		Spotlight = "rbxassetid://1837552667", -- Disco Daze 30
		Jig = "rbxassetid://1842829619", -- Disco Funko
		Waltz = "rbxassetid://9043498837", -- Funking Around (b 30)
		Harvest = "rbxassetid://1842869314", -- 2nd Time Around (30 s)
		Jive = "rbxassetid://9040264101", -- Groove Move Move (30 s)
		PopStar = "rbxassetid://9042511918", -- Dance With You D
		Ritual = "rbxassetid://1842829403", -- Deep In Disco
		Hype = "rbxassetid://1836161075", -- Warm Electro Funk
	} :: { [string]: string },
	-- Each `Icon` is a glossy blocky dancer in its dance's pose with what goes with it (Art/Icons/Emotes, GenerateImage
	-- drawings in Art/Icons/keyed/Emotes keyed by Tools/key_icons.py; owner, 2026-11-03, as Fortnite's emote icons).
	List = {
		BoxStep = {
			Name = "Box Step",
			Motion = "RA-DNC-020",
			Default = true,
			Icon = "rbxassetid://100336373568030",
		},
		HappyFeet = {
			Name = "Happy Feet",
			Motion = "RA-DNC-014",
			Default = true,
			Icon = "rbxassetid://100104825191085",
		},
		Groove = {
			Name = "Groove",
			Motion = "RA-DNC-006",
			Default = true,
			Icon = "rbxassetid://88515609673302",
		},
		HeelToe = { Name = "Heel Toe", Motion = "RA-DNC-013", Icon = "rbxassetid://91002316015282" },
		SillyDance = { Name = "Silly Dance", Motion = "RA-DNC-034", Icon = "rbxassetid://71845450045834" },
		Showtime = { Name = "Showtime", Motion = "RA-DNC-001", Icon = "rbxassetid://104161225113628" },
		Whirlwind = { Name = "Whirlwind", Motion = "RA-DNC-037", Icon = "rbxassetid://76528981121165" },
		Breakdance = { Name = "Breakdance", Motion = "RA-DNC-018", Icon = "rbxassetid://122110952110177" },
		QuickStep = { Name = "Quick Step", Motion = "RA-DNC-024", Icon = "rbxassetid://79422362816680" },
		BunnyHop = { Name = "Bunny Hop", Motion = "RA-DNC-011", Icon = "rbxassetid://108917320781281" },
		Wiggle = { Name = "Wiggle", Motion = "RA-DNC-026", Icon = "rbxassetid://73510896905373" },
		Twirl = { Name = "Twirl", Motion = "RA-DNC-019", Icon = "rbxassetid://129171725606591" },
		RingDance = { Name = "Ring Dance", Motion = "RA-DNC-036", Icon = "rbxassetid://73059276737872" },
		SideShuffle = { Name = "Side Shuffle", Motion = "RA-DNC-027", Icon = "rbxassetid://104933756088995" },
		PumpIt = { Name = "Pump It", Motion = "RA-DNC-025", Icon = "rbxassetid://113096807041807" },
		Flow = { Name = "Flow", Motion = "RA-DNC-012", Icon = "rbxassetid://135135045433759" },
		Hopscotch = { Name = "Hopscotch", Motion = "RA-DNC-008", Icon = "rbxassetid://104936606573949" },
		Mambo = { Name = "Mambo", Motion = "RA-DNC-009", Icon = "rbxassetid://85205029111286" },
		Swing = { Name = "Swing", Motion = "RA-DNC-016", Icon = "rbxassetid://98760770740975" },
		Festival = { Name = "Festival", Motion = "RA-DNC-015", Icon = "rbxassetid://107982397866328" },
		FireDance = { Name = "Fire Dance", Motion = "RA-DNC-010", Icon = "rbxassetid://113047634611495" },
		FanDance = { Name = "Fan Dance", Motion = "RA-DNC-038", Icon = "rbxassetid://125803413954125" },
		Spotlight = {
			Name = "Spotlight",
			Start = "RA-DNC-017",
			Motion = "RA-DNC-028",
			Icon = "rbxassetid://84260007994705",
		},
		Jig = { Name = "Jig", Start = "RA-DNC-004", Motion = "RA-DNC-007", Icon = "rbxassetid://131118033601742" },
		Waltz = { Name = "Waltz", Start = "RA-DNC-023", Motion = "RA-DNC-022", Icon = "rbxassetid://76135050127236" },
		Harvest = {
			Name = "Harvest",
			Start = "RA-DNC-021",
			Motion = "RA-DNC-005",
			Icon = "rbxassetid://140364395956052",
		},
		Jive = { Name = "Jive", Motion = "RA-DNC-035", Icon = "rbxassetid://120389247525346" },
		PopStar = { Name = "Pop Star", Motion = "RA-DNC-033", Icon = "rbxassetid://91448674797318" },
		Ritual = { Name = "Ritual", Motion = "RA-DNC-031", Icon = "rbxassetid://80710475618836" },
		Hype = { Name = "Hype", Motion = "RA-DNC-003", FirstMatch = true, Icon = "rbxassetid://126812403157109" },
	} :: {
		[string]: {
			Name: string,
			Motion: string,
			Icon: string,
			Start: string?,
			Default: boolean?,
			FirstMatch: boolean?,
		},
	},
	-- How the collection lists them: the defaults first, then by the pass they came from.
	Order = {
		"BoxStep",
		"HappyFeet",
		"Groove",
		"HeelToe",
		"SillyDance",
		"Showtime",
		"Whirlwind",
		"Breakdance",
		"QuickStep",
		"BunnyHop",
		"Wiggle",
		"Twirl",
		"RingDance",
		"SideShuffle",
		"PumpIt",
		"Flow",
		"Hopscotch",
		"Mambo",
		"Swing",
		"Festival",
		"FireDance",
		"FanDance",
		"Spotlight",
		"Jig",
		"Waltz",
		"Harvest",
		"Jive",
		"PopStar",
		"Ritual",
		"Hype",
	},
	-- The wheel's slots (owner, 2026-11-03): the player chooses which of his emotes fill them (Profile.wheel); a new
	-- one takes an empty slot by itself, and once all are full it waits in his collection, marked new, for him to put
	-- it in in the lobby, where the wheel's last place is a + that opens the collection.
	Slots = 7,
}

-- What a match earns every player in it (MatchEnd): account XP and pass XP for a win or a loss, twice the XP while a
-- pass boost runs; no gems (owner, 2026-11-30: gems come from Robux and the pass). The grade (S+ to D-, as
-- League's) comes from a match score: kills, assists
-- and deaths count `Kill`, `Assist` and `Death`, the share of his team's damage to heroes `Damage`, to the enemy Master
-- `Master`, and every boost taken `Boost`; `Grades` are the least score of each grade. The best score of the winners
-- is the MVP.
Config.Rewards = {
	AccountXp = { Win = 200, Loss = 120 },
	PassXp = { Win = 150, Loss = 100 },
	Score = { Kill = 3, Assist = 1.5, Death = -1.5, Damage = 20, Master = 15, Boost = 3 },
	Grades = {
		{ "S+", 22 },
		{ "S", 19 },
		{ "S-", 16 },
		{ "A+", 14 },
		{ "A", 12 },
		{ "A-", 10 },
		{ "B+", 8.7 },
		{ "B", 7.3 },
		{ "B-", 6 },
		{ "C+", 4.7 },
		{ "C", 3.3 },
		{ "C-", 2 },
		{ "D+", 1 },
		{ "D", 0 },
		{ "D-", -math.huge },
	},
}

-- Hero mastery (Shared.Mastery), as League's champion mastery (Docs/League_Reference.md): every match with a hero
-- earns him the `Points` of the player's grade letter, `Sign` more or less for its plus or minus, and `Win` more for a
-- win. A level asks the points of `Steps` (to level 2, 3, ...; the last for every level after), and from level
-- `MarksFrom` also Marks of Mastery: one per level, `MarksTop` from level `Title` on. Marks come from the season's
-- milestones (`Track`: so many games at a grade or better earn so many marks), then from `Bonus` again and again; the
-- milestones and unused marks start over each season, the points and levels stay. There is no top level: the crest
-- (Assets.MasteryCrests) grows up to `Title`, where the hero's title unlocks ("Master of <hero>"), and shows the number
-- after it. A match lasts about half of League's game, so a level-10 hero takes about as many hours.
Config.Mastery = {
	Points = { S = 600, A = 500, B = 400, C = 300, D = 200 },
	Sign = 30,
	Win = 100,
	Steps = { 1800, 4200, 6600, 9000, 10000, 11000 },
	MarksFrom = 5,
	MarksTop = 2,
	Title = 10,
	Track = {
		{ Grade = "A-", Games = 1, Marks = 1 },
		{ Grade = "A-", Games = 1, Marks = 1 },
		{ Grade = "S-", Games = 1, Marks = 2 },
		{ Grade = "S-", Games = 1, Marks = 2 },
	},
	Bonus = { Grade = "S-", Games = 2, Marks = 1 },
}

-- The heroes' shop (design 12, Shared.HeroShop): the `Featured` heroes take turns as its Featured hero, each for
-- `FeaturedDays` days, and `Daily` others change every day, at midnight UTC: the Featured one not featured that day
-- always among them (owner, 2026-12-03: Mortael and Brontar always in the shop, a new Featured every day), the other
-- heroes for sale in turn.
Config.HeroShop = {
	Featured = { "Mortael", "Brontar" },
	FeaturedDays = 1,
	Daily = 4,
}

-- The gems (owner, 2026-11-30): the menu's money, bought for Robux in the shop's packs and won a few at a time in the
-- season pass (Config.Pass); a hero for sale costs his `Price` in gems, 450 to 850 (the cooler the dearer; owner,
-- 2026-11-30), about five to ten euros of Robux. Each pack is a
-- Developer Product (`Product`, its icon Tools/ui_textures.py gems' tiled heap) for `Robux`; the shop's card shows
-- `Image` (the same heap without the tile) and `Tag`, and GemService adds its gems. The coins every account had
-- before stay in its profile, worth nothing now.
Config.Gems = {
	Packs = {
		{ Gems = 100, Robux = 99, Product = 3737795248, Image = "rbxassetid://91527224714095" },
		{ Gems = 600, Robux = 549, Product = 3737795328, Image = "rbxassetid://121482254423707" },
		{ Gems = 1300, Robux = 1099, Product = 3737795335, Image = "rbxassetid://97794748353110", Tag = "POPULAR" },
		{ Gems = 2800, Robux = 2199, Product = 3737795348, Image = "rbxassetid://121436464491465", Tag = "BEST VALUE" },
	},
}

-- A player's first match ever (owner, 2026-11-07): a real match like any other, where the tips (client Tips) show him
-- the armory and his attacks; at its end it gives the emote `Emote` (MatchEnd). A tip he has not done comes back in
-- his next matches, up to his first `TipGames`.
Config.FirstMatch = {
	Emote = "Hype",
	TipGames = 3,
}

-- The queue (QueueService): parties of up to `PartySize` wait for a match of two teams of Config.HeroesPerTeam. Players
-- are matched within `Window` rating of the one who waited longest, `Grow` more for every second he waited. After
-- `FillAfter` seconds bots fill the empty places: in Quick Play always, in Ranked only once each team has `RankedHumans`
-- real players. A Quick Play match takes searchers into bots' places until `Backfill` seconds into its fight (server
-- Backfill).
Config.Queue = {
	Modes = { "QuickPlay", "Ranked" },
	PartySize = 4,
	Window = 150,
	Grow = 10,
	FillAfter = 30,
	RankedHumans = 2,
	Backfill = 240,
}
-- The draft (design 07, DraftService): the teams pick in `Order`, `Turn` seconds each; a bot picks after a moment
-- between `BotDelay`'s two. Each hero once per match, while the picker has an untaken one of his own. After the last
-- pick the heroes are shown for `Ready` seconds. The match waits `Arrive` seconds for its players to come in.
-- Without `Enabled` there is no draft: every player comes in as the hero he chose in the lobby (his favourite) and
-- the bots take theirs from Config.Bots.Lineup (DraftService.assign); the draft stays here to be switched back on.
Config.Draft = {
	Enabled = false,
	Order = { "Blue1", "Red1", "Red2", "Blue2", "Blue3", "Red3", "Red4", "Blue4" },
	Turn = 25,
	BotDelay = { 1.2, 2.5 },
	Ready = 4,
	Arrive = 30,
}

-- The end of a match (design 16): the camera holds on the fallen Master for `Hold` seconds before the results, and
-- after `Return` seconds everyone goes back to the lobby.
Config.MatchEnd = {
	Hold = 3,
	Return = 60,
}

return Config
