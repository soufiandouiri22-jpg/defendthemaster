-- A player's saved data (ProfileService keeps it in a ProfileStore): his gems (Config.Gems) and XP, the heroes he owns
-- and his favourite, his rank (Shared.Ranks), his mastery of each hero he played (Shared.Mastery), his season pass, his
-- totals and his settings. The coins of a match (Config.Economy) are the match's own and are never saved; the account
-- coins of before the gems stay, unused.

local Config = require(script.Parent.Config)
local Leavers = require(script.Parent.Leavers)

local Profile = {}

export type Settings = {
	Master: number,
	Music: number,
	Effects: number,
	Interface: number,
	MenuMusic: boolean,
	-- The sun's shadows: with a mouse and keys, and by touch on their own (client Preferences), so a phone can run
	-- cooler without them; on at first there too (owner, 2026-12-09: off they cost a phone a sixth less of its GPU's
	-- time, but looked flat).
	Shadows: boolean,
	TouchShadows: boolean,
	DamageNumbers: boolean,
	-- Whether the chat shows at all, and whether he is in its ALL channel with the other team (client Chat, server
	-- ChatService).
	Chat: boolean,
	AllChat: boolean,
	-- The mouse's speed on the camera, as the slider stands (Preferences.sensitivity: the middle is the usual speed).
	Sensitivity: number,
	-- By touch (client TouchHud): a finger's speed on the camera, as Sensitivity; what a tap on an attack aims at
	-- (TAP_AIM); whom it picks (TARGET); whether the joystick comes where the thumb lands (JOYSTICK); how far the
	-- buttons stand in from the screen's sides (0 to 1); and where each button was moved to in the HUD editor, by its
	-- id (TouchLayout), in the touch controls' units from its corner, with its size.
	TouchSensitivity: number,
	TapAim: string,
	Target: string,
	Joystick: string,
	TouchEdge: number,
	TouchLayout: { [string]: { X: number, Y: number, S: number } },
}

-- The choices of the settings that are words, the first each one's default.
Profile.TAP_AIM = { "Auto", "Crosshair" }
Profile.TARGET = { "Closest", "LowestShare", "LowestHealth" }
Profile.JOYSTICK = { "Floating", "Fixed" }
Profile.CHOICES = { TapAim = Profile.TAP_AIM, Target = Profile.TARGET, Joystick = Profile.JOYSTICK }
-- The touch buttons the HUD editor moves (TouchLayout), how far from their corner and how much smaller or larger.
Profile.TOUCH_BUTTONS = { "Joystick", "Attack", "M2", "E", "R", "Dash", "Jump", "Potion" }
Profile.TOUCH_REACH = 2400
Profile.TOUCH_SIZES = NumberRange.new(0.6, 1.6)

export type Data = {
	Coins: number,
	Gems: number,
	-- The Robux purchases already paid out (GemService), by PurchaseId, with when: Roblox can ask again.
	Purchases: { [string]: number },
	Xp: number,
	Heroes: { [string]: boolean },
	-- Set on every profile made since the starters were cut to five; a profile without it is older and is given the
	-- heroes everyone had before (ProfileService).
	KeptHeroes: boolean?,
	-- Set on every profile made since the shadows came back on by touch; a profile without it has them put on there
	-- once (ProfileService).
	ShadowsBack: boolean?,
	-- The emotes earned (Config.Emotes; the defaults are everyone's without being here).
	Emotes: { [string]: boolean },
	-- The emotes he put in the wheel's slots, in their order (Profile.wheel fills the rest), and those earned that he
	-- has seen in the lobby's wheel since (until then they are new).
	Wheel: { string },
	SeenEmotes: { [string]: boolean },
	Favourite: string,
	Welcomed: boolean,
	-- The one-time tips he has had: those of his first matches (client Tips) and of the lobby after them (Lobby.Hints).
	SeenHints: { [string]: boolean },
	-- His Stats.Games when he was made new to the game again to test it (Config.Account.AlwaysNew, Studio's
	-- TestNewPlayer); nil for everyone else (Profile.newGames).
	NewAt: number?,
	LastHero: string,
	Rank: any,
	-- The new tier a match brought him (or the tier his placements ended in) that he has yet to see crowned in the
	-- lobby (server MatchEnd, client Lobby.Promotion).
	Promotion: { Tier: number, Placed: boolean }?,
	Mastery: { [string]: any },
	-- The pass he plays (Shared.Pass's number, 0 the test pass before the launch), his progress in it, whether he
	-- bought its premium track and the rewards he claimed on each track.
	Pass: {
		Number: number,
		Xp: number,
		Claimed: { [string]: boolean },
		BoostUntil: number,
		Premium: boolean,
		PremiumClaimed: { [string]: boolean },
	},
	Stats: { Games: number, Wins: number, Kills: number, Deaths: number, Assists: number, Mvps: number },
	Settings: Settings,
	-- His record of leaving matches (Shared.Leavers), what his last leave left for its match to take back, and
	-- whether he has yet to be told of his last strike (a plain string in a profile from before 2026-12-11).
	Leaver: any,
	LeaverOpen: any?,
	LeaverTell: (Leavers.Tell | string)?,
	-- The match from the queue he is in, or left while it runs (MatchSetup): its server's PrivateServerId and the
	-- access code to come back to it with (QueueService's Reconnect).
	Match: { Id: string, Code: string, At: number }?,
}

function Profile.template(): Data
	return {
		Coins = Config.Account.StartCoins,
		Gems = 0,
		Purchases = {},
		Xp = 0,
		Heroes = {},
		KeptHeroes = true,
		ShadowsBack = true,
		Emotes = {},
		Wheel = {},
		SeenEmotes = {},
		Favourite = "",
		Welcomed = false,
		SeenHints = {},
		LastHero = "",
		Rank = {
			Season = Config.Season.Number,
			Tier = 1,
			Division = 4,
			Lp = 0,
			Rating = Config.Ranked.StartRating,
			Wins = 0,
			Losses = 0,
			Games = 0,
			Shield = 0,
			Peak = 1,
			Placements = 0,
			Ceiling = -1,
		},
		Mastery = {},
		Pass = { Number = 0, Xp = 0, Claimed = {}, BoostUntil = 0, Premium = false, PremiumClaimed = {} },
		Stats = { Games = 0, Wins = 0, Kills = 0, Deaths = 0, Assists = 0, Mvps = 0 },
		Settings = Profile.defaultSettings(),
		Leaver = Leavers.new(),
	}
end

function Profile.defaultSettings(): Settings
	return {
		Master = 1,
		Music = 1,
		Effects = 1,
		Interface = 1,
		MenuMusic = true,
		Shadows = true,
		TouchShadows = true,
		DamageNumbers = true,
		Chat = true,
		AllChat = true,
		Sensitivity = 0.5,
		TouchSensitivity = 0.5,
		TapAim = Profile.TAP_AIM[1],
		Target = Profile.TARGET[1],
		Joystick = Profile.JOYSTICK[1],
		TouchEdge = 0,
		TouchLayout = {},
	}
end

-- How many matches `data` has played as a new player: all of them, or since he was made new again (NewAt). His first
-- match pays its bonus (MatchEnd) and his first matches show their tips (client Tips, Lobby.Hints).
function Profile.newGames(data: Data): number
	return math.max(0, data.Stats.Games - (data.NewAt or 0))
end

-- Whether `data`'s player searching alone for `mode` gets a training match (QueueService, Config.Bots.Training): his
-- first match, in Quick Play.
function Profile.training(data: Data, mode: string, partySize: number): boolean
	return mode == "QuickPlay" and partySize == 1 and Profile.newGames(data) == 0
end

-- Whether `data` owns `hero`: every starter hero, and those bought or earned.
function Profile.owns(data: Data, hero: string): boolean
	local settings = Config.Heroes[hero]
	return settings ~= nil and (settings.Starter == true or data.Heroes[hero] == true)
end

-- The heroes `data` owns, by name.
function Profile.owned(data: Data): { string }
	local list = {}
	for name in Config.Heroes do
		if Profile.owns(data, name) then
			table.insert(list, name)
		end
	end
	table.sort(list)
	return list
end

-- Whether `data` has emote `id`: every default, and those earned.
function Profile.hasEmote(data: Data, id: string): boolean
	local emote = Config.Emotes.List[id]
	return emote ~= nil and (emote.Default == true or (data.Emotes or {})[id] == true)
end

-- The emotes `data` has, in the collection's order (Config.Emotes.Order).
function Profile.emotes(data: Data): { string }
	local list = {}
	for _, id in Config.Emotes.Order do
		if Profile.hasEmote(data, id) then
			table.insert(list, id)
		end
	end
	return list
end

-- The emotes in `data`'s wheel, slot by slot: those he put there that he still has, then, while slots are left, the
-- others he has in the collection's order.
function Profile.wheel(data: Data): { string }
	local list = {}
	for _, id in data.Wheel or {} do
		if #list < Config.Emotes.Slots and Profile.hasEmote(data, id) and not table.find(list, id) then
			table.insert(list, id)
		end
	end
	for _, id in Profile.emotes(data) do
		if #list < Config.Emotes.Slots and not table.find(list, id) then
			table.insert(list, id)
		end
	end
	return list
end

-- Whether emote `id` is new to `data`: earned and not yet seen in the lobby's wheel.
function Profile.newEmote(data: Data, id: string): boolean
	local emote = Config.Emotes.List[id]
	return emote ~= nil and not emote.Default and (data.Emotes or {})[id] == true and not (data.SeenEmotes or {})[id]
end

-- The hero on the menu's podium: the favourite, else the last one played, else the default.
function Profile.showcase(data: Data): string
	for _, name in { data.Favourite, data.LastHero } do
		if name ~= "" and Profile.owns(data, name) then
			return name
		end
	end
	return Config.DefaultHero
end

return Profile
