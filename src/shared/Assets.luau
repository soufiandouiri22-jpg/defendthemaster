-- The images the game uploaded itself (drawn by Tools/ui_textures.py into Art/UI/ and uploaded through Studio).
return {
	IndicatorDisc = "rbxassetid://73051491375364",
	IndicatorRing = "rbxassetid://139229762314134",
	IndicatorCone = "rbxassetid://81107745868411",
	IndicatorArrowShaft = "rbxassetid://114442048137970",
	IndicatorArrowHead = "rbxassetid://91862876852796",
	CrosshairNeutral = "rbxassetid://128336196823656",
	CrosshairEnemy = "rbxassetid://107422997181186",
	CrosshairAlly = "rbxassetid://129075895576362",
	-- The sniper's scope (client Scope, Tools/scope_textures.py): the eyepiece's housing round the lens and its
	-- crosshair.
	ScopeHousing = "rbxassetid://86077005689186",
	ScopeReticle = "rbxassetid://86616302978212",
	-- Corvin's shots (client GunEffects, Tools/gun_textures.py): the muzzle flash, a soft glow, a tracer's streak
	-- and a spark, the last three white to be tinted. The glow also lights the knight statues' eyes (ColosseumBuilder).
	GunFlash = "rbxassetid://79208491765154",
	GunGlow = "rbxassetid://140221199714929",
	GunStreak = "rbxassetid://104828619030557",
	GunSpark = "rbxassetid://106607602154187",
	-- The mouse pointer everywhere (client Pointer): a gold gauntlet pointing to the top-left, keyed from
	-- Art/Icons/keyed/Pointer and cut close round it (Art/UI/Pointer/PointerGold_tight.png, 211 by 238).
	Pointer = "rbxassetid://124420581695634",
	-- The same as Roblox's own mouse shows it over the chat (client Pointer): 70 high as the gauntlet is drawn, its
	-- fingertip in the middle of a 136 square (Art/UI/Pointer/PointerGold_system.png).
	PointerSystem = "rbxassetid://77791542090276",
	-- The tips' key prompts (client Tips.Prompts; GenerateImage keyed from Art/Icons/keyed/Tutorial into
	-- Art/Icons/Tutorial, 256 square): an ivory keycap with a blank top for the letter over it, a wide one for Shift
	-- and Space (sliced at KeyWideSlice to stretch), and the mouse with its left or right button lit gold.
	KeyCap = "rbxassetid://80349645523817",
	KeyWide = "rbxassetid://123699824033914",
	KeyWideSlice = Rect.new(84, 60, 172, 200),
	MouseLeft = "rbxassetid://135839741049379",
	MouseRight = "rbxassetid://102054997810498",
	-- The tips' gold arrow pointing up at a goal (Tips.Path: over it, and round the screen's middle while it is out of
	-- sight; Tools/ui_textures.py tutorial).
	TutorialEdgeArrow = "rbxassetid://92633877175141",
	HudCrown = "rbxassetid://101598854323035",
	HudCoin = "rbxassetid://127769238687652",
	-- The menu's gem, as the coin is drawn (Tools/ui_textures.py gems).
	HudGem = "rbxassetid://114265800914116",
	-- Roblox's own Robux sign, in the client's content.
	Robux = "rbxasset://textures/ui/common/robux.png",
	-- Over a party's heroes in the lobby (Lobby.Showcase): the leader's gold crown and a ready member's tick
	-- (Tools/ui_textures.py party).
	PartyCrown = "rbxassetid://123206691893801",
	PartyTick = "rbxassetid://101628083735213",
	-- The menu's icons (one GenerateImage sheet in design 13's look, Art/Icons/concepts/menu_icons_sheet.jpg, cut by
	-- Tools/cut_icons.py into Art/Icons/Menu): the back arrow, the settings gear, the pass's double-XP potion, the
	-- ladder's trophy and the padlock of what is locked.
	MenuBack = "rbxassetid://120094976844168",
	MenuGear = "rbxassetid://122274012051947",
	MenuBoost = "rbxassetid://114387804158897",
	MenuTrophy = "rbxassetid://94424280113656",
	MenuLock = "rbxassetid://127375543575027",
	-- An emote (Config.Emotes): two gold notes, GenerateImage with the trophy as the style (Art/Icons/keyed/Menu/emote.jpg,
	-- keyed by Tools/key_icons.py into Art/Icons/Menu/emote.png).
	MenuEmote = "rbxassetid://131454714076812",
	-- The hero mastery crests, level 1 to 10, each with an empty plate for the level (two Meshy sheets in the
	-- logo's style, Art/Icons/concepts/mastery_crests_*, cut into Art/Icons/Mastery), and the grade seals by letter
	-- (Art/Icons/concepts/grade_seals_sheet.png, cut by Tools/cut_icons.py into Art/Icons/Grades).
	MasteryCrests = {
		"rbxassetid://104991296629094",
		"rbxassetid://133438180299995",
		"rbxassetid://93941773947056",
		"rbxassetid://77986656348925",
		"rbxassetid://78495572122757",
		"rbxassetid://120904976759375",
		"rbxassetid://95419663770597",
		"rbxassetid://87515712746283",
		"rbxassetid://138571839930861",
		"rbxassetid://98368399916607",
	},
	-- Where each crest's picture starts under the top of its square, as a part of its height.
	MasteryCrestTops = { 0.105, 0.105, 0.047, 0.047, 0.273, 0.047, 0.047, 0.047, 0.047, 0.121 },
	GradeSeals = {
		S = "rbxassetid://134692970944818",
		A = "rbxassetid://121349763981518",
		B = "rbxassetid://137751335648155",
		C = "rbxassetid://121373275704254",
		D = "rbxassetid://119212802355380",
	},
	-- The end of a match's titles in the logo's style (Art/UI/MatchEnd, cut from Art/UI/concepts).
	Victory = "rbxassetid://136548236195039",
	Defeat = "rbxassetid://83527390608420",
	-- The top bar of design 05 (Tools/ui_textures.py): each team's crown, and the score board with the clock's tab.
	HudCrownBlue = "rbxassetid://127147223279087",
	HudCrownRed = "rbxassetid://75076385558157",
	HudScoreboard = "rbxassetid://135647770824642",
	-- The arena from straight above (Play, camera 380 studs up), MAP_REACH studs from the centre to the edge.
	HudMinimap = "rbxassetid://113866338742572",
	-- Mavorak's orb (Tools/orb_textures.py, Art/VFX): the dark vortex, the energy crackling round it, and its glow.
	OrbVortex = "rbxassetid://88154175742294",
	OrbWisps = "rbxassetid://118394014691190",
	OrbGlow = "rbxassetid://113973773269405",
	-- The portals' vortex (Tools/portal_textures.py, Art/VFX): the filled swirl, its bright arms, its glow and the rim
	-- along the stones.
	PortalSwirl = "rbxassetid://90106843626407",
	PortalStreaks = "rbxassetid://130459725696535",
	PortalGlow = "rbxassetid://136247537255358",
	PortalRim = "rbxassetid://140092266379335",
	-- The four card suits Jestrel's beams shed, cut from the owner's sheet by Tools/card_textures.py (Art/VFX/cards),
	-- white to be tinted: heart, diamond, club, spade.
	CardSuits = {
		"rbxassetid://128439793580448",
		"rbxassetid://116515231786380",
		"rbxassetid://121924066385951",
		"rbxassetid://78103116029703",
	},
	-- The four-pointed twinkle they shed with them (the same tool's star).
	CardStar = "rbxassetid://103517245836916",
	-- The spawn pads' rune circle and the ring that sweeps out at a respawn (Tools/pad_textures.py), white to be tinted.
	PadRunes = "rbxassetid://96305253371811",
	PadRing = "rbxassetid://88093541402245",
	-- The sandstone blocks over the throne rooms' backwall, a seamless tile (ColosseumBuilder, Tools/backwall_texture.py).
	BackwallFace = "rbxassetid://95761923058929",
	-- The match music, a seamless loop (Art/Music/determined_pursuit_loop.wav, uploaded by Tools/upload_audio.py).
	Music = "rbxassetid://97712677913218",
	-- The crowd in the stands cheering all match long (client Crowd), Pro Sound Effects' "Crowd Cheer And Applause 2", a
	-- constant fight crowd's loop from Roblox's licensed library (Docs/Third_Party.md).
	CrowdCheer = "rbxassetid://9112766203",
	-- The lobby's music until a match starts, "Ancient God" by Gary Boudreaux (CC BY 4.0, Docs/Third_Party.md), a loop
	-- (Art/Music/ancient_god_loop.wav, uploaded by Tools/upload_audio.py).
	MenuMusic = "rbxassetid://103026116508266",
	-- The buy phase's sounds, Roblox's licensed library (Docs/Third_Party.md): the dark drum sting under "Purchase your
	-- items!", the timpani of the last three seconds, and the deep boom of "FIGHT!".
	BuySting = "rbxassetid://1842178392",
	CountTick = "rbxassetid://1846284931",
	FightBoom = "rbxassetid://9125484526",
	-- The bigger kills' sting (triple kill, shutdown), the first roll of a tribal drum sting from the same library.
	DrumSting = "rbxassetid://1836741188",
	-- The end of a match: a war drum fanfare for the winners, a dark orchestral sting for the losers, from the same
	-- library (picked by the owner on the test ground, 2026-10-28).
	VictorySting = "rbxassetid://1842104084",
	DefeatSting = "rbxassetid://1841258852",
	-- The interface's and the arena's cues (UiSound), from the same library (Docs/Third_Party.md): Roblox's own
	-- interface set, Pro Sound Effects' recordings and an APM boom.
	UiHover = "rbxassetid://10066931761",
	UiSelect = "rbxassetid://10128760939",
	UiSwipe = "rbxassetid://10128766965",
	UiBack = "rbxassetid://10066914500",
	ClothSwing = "rbxassetid://9114369924",
	PaperHandling = "rbxassetid://9125723307",
	ChainMail = "rbxassetid://9113759193",
	CoinJingle = "rbxassetid://9113849492",
	CoinBounce = "rbxassetid://9113848469",
	WoodThud = "rbxassetid://9126267420",
	MagicTwirl = "rbxassetid://9125644310",
	MagicGlow = "rbxassetid://9116394545",
	MagicExit = "rbxassetid://9125635650",
	FallingShimmer = "rbxassetid://9116418035",
	PowerClunk = "rbxassetid://9117885276",
	CorkPull = "rbxassetid://9113944349",
	SwordDraw = "rbxassetid://9119742466",
	EvilBell = "rbxassetid://9114352428",
	FireWhoosh = "rbxassetid://9114446852",
	FireBurst = "rbxassetid://9114443884",
	RockKnock = "rbxassetid://9118608925",
	RockBreak = "rbxassetid://9118588165",
	GlassShards = "rbxassetid://9114591567",
	DeepThud = "rbxassetid://1843025759",
	ZapAttack = "rbxassetid://9120985853",
	Thunder = "rbxassetid://9116282875",
	-- A new rank's ceremony in the lobby (Lobby.Promotion), the owner's picks on an audition board (2026-12-06), from
	-- the same library (Docs/Third_Party.md): Pro Sound Effects' magic drawn in as the emblem comes together, APM's
	-- orchestral hit "Bigger Than Big 9" as its gem lights up, and Roblox's second select click that takes it away.
	PromoGather = "rbxassetid://9120747619",
	PromoOrchestra = "rbxassetid://1846901578",
	UiSelect2 = "rbxassetid://10066968815",
	-- The crow's two caws as Kraeven's wings burst out for his ultimate: the last two of Dragon Studio's "Creepy Crow
	-- Caw" (Pixabay 322991, Docs/Third_Party.md), cut and uploaded with Tools/upload_audio.py (owner's pick, 2026-11-20).
	CrowCaw = "rbxassetid://113703778726136",
	-- The wardens' beam (WardenView): gregorquendel's "Laser Charge" (Pixabay 175727, Docs/Third_Party.md), its burst
	-- from 0.3 to 1 s run into its full beam from 3 to 6.3 s, whose last 0.25 s fade into its start so it loops from
	-- `WardenLaserLoop` to the end, cut and uploaded with Tools/upload_audio.py (owner's pick, 2026-11-25).
	WardenLaser = "rbxassetid://136879281458413",
	WardenLaserLoop = { 0.83, 3.88 },
	-- The beast coming out of the ground (BeastView), Pro Sound Effects' recordings in Roblox's licensed library
	-- (Docs/Third_Party.md): an avalanche's rumble growing stronger, its rocks bursting, and a giant monster's roars.
	BeastRumble = "rbxassetid://9113222895",
	BeastBurst = "rbxassetid://9113218938",
	BeastRoar = "rbxassetid://9113987603",
	-- Its growls now and then, all its own voice (owner, 2026-12-03: other recordings did not go with its roar): the
	-- calls in the same monster's second recording, "Creature Vocal Giant Crab Monster Roars 2". Each: the sound, from
	-- where and for how many seconds in it, and how much louder than the others (the low one is quiet).
	BeastGrowls = {
		{ "rbxassetid://9113987614", 0.4, 2.3, 1 },
		{ "rbxassetid://9113987614", 2.5, 3.5, 1.8 },
		{ "rbxassetid://9113987614", 20.4, 3.2, 1 },
	},
	-- Its dying cry (owner, 2026-11-26): Pro Sound Effects' "Lion Roar Painful Bellows Cries Whines Gargle 1", played
	-- lower (BeastView's DEATH_PITCH) so it sounds as big as the beast.
	BeastDeath = "rbxassetid://9125628598",
	-- The storm the beast brings (StormView, Music.storm; owner, 2026-12-03), from Roblox's licensed library
	-- (Docs/Third_Party.md): its music, Universfield's "Dark Horror Soundscape" from Pixabay (the owner's pick, heard
	-- all along), looped over its full middle `StormMusicLoop` (the two ends overlapping; it swells in over its first
	-- ten seconds and dies away over its last eight); Pro Sound Effects' steady heavy rain on grass
	-- ("Rain Heavy Rainfall Grass Wooden Roof 2", a loop); its "Thunder Sharp Booming Strikes Rumbling 4" for a strike
	-- close by and "Thunder And Rain 1" from `ThunderFarFrom` for a far one rolling.
	-- The beast's landing (BeastView; owner, 2026-12-03: a real bang, then a gust of smoke over the whole arena), Pro
	-- Sound Effects': "Earthquake Explosion 1" for the bang, "Wind Whoosh Sonic Boom Low End Impact 1" for its blast,
	-- "Whoosh By Howling Wind Light Rumbling 12" for the gust as it passes, loudest `LandGustPeak` seconds in.
	LandBoom = "rbxassetid://9114224354",
	LandBlast = "rbxassetid://9120769331",
	LandGust = "rbxassetid://9120698415",
	LandGustPeak = 1.3,
	StormMusic = "rbxassetid://92740479213659",
	-- Quiet under it, soundreality's "Horror Rumble Winds" from Pixabay, its steady middle looped (Tools/storm_winds.py).
	-- Over it now and then, by turns, jusatti890's "Scream Horror SFX", building to a scream about fourteen seconds in,
	-- gone by twenty-two, played from its last run-up (`StormScreamFrom`, a quiet moment), and alesiadavina's
	-- "Paranormal Horror Sound Effect 1 Vol 003", a swell, loudest about four seconds in, gone by seven; both from
	-- Pixabay, the owner's picks.
	StormWinds = "rbxassetid://130450248033493",
	StormSwell = "rbxassetid://138169260481843",
	StormScream = "rbxassetid://101010327327196",
	StormScreamFrom = 11,
	StormMusicLoop = { 10, 61 },
	Rain = "rbxassetid://9112853563",
	ThunderNear = "rbxassetid://9120021794",
	ThunderFar = "rbxassetid://9120015808",
	ThunderFarFrom = 5.2,
	-- Candidates for the sound of every hit (Config.Combat.HitSounds): the game's own dry crunches, wide,
	-- deeper, and deeper with a sharp crack (Art/Sounds/Hit.wav, HitLow.wav and HitRaw.wav, made and uploaded by
	-- Tools/hit_sound.py; the owner's picks, 2026-10-29).
	Hit = "rbxassetid://96114235299258",
	HitLow = "rbxassetid://77946331051858",
	HitRaw = "rbxassetid://76988880908631",
	-- The owner's candidates from Mixkit (Docs/Third_Party.md), trimmed to their hit (Vendor/Mixkit): a golf ball struck,
	-- a deep heartbeat impact, a strong punch.
	HitGolf = "rbxassetid://119602961103716",
	HitHeart = "rbxassetid://132916240819217",
	HitPunch = "rbxassetid://126348049371560",
	-- Mixkit's strong punches to the body (2198): its three punches one after the other, each brought level with
	-- HitPunch's loudest 50 ms, with a tenth of a second between them (Vendor/Mixkit/HitBody.wav; UiSound's HitBody1-3).
	HitBody = "rbxassetid://109409924861160",
	-- The Ranger Sounds pack's body impacts of its "Hit reaction - forward" (clothing profile 6, its three variations),
	-- one after the other, levelled to the punch as it last played, a tenth of a second apart
	-- (Vendor/Ranger/HitBodyImpact.wav; UiSound's BodyImpact1-3).
	HitBodyImpact = "rbxassetid://136739364884117",
}
