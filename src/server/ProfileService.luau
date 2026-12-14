-- Every player's saved data (Shared.Profile) in a ProfileStore (Lib/ProfileStore, Docs/Third_Party.md), in the lobby
-- and in a match alike: the store keeps one session per player, so his data is never open on two servers when he is
-- sent from one place to the other. Without DataStore access (Studio without API access) ProfileStore keeps it in
-- memory for the session. Only the server changes it (ProfileService.update), and every change goes to the player's
-- client (Net.Profile). What other players see of him (his level and rank) he carries as attributes.
-- A new ranked season (Config.Season) pays the rank's season reward and lowers his rank when he comes in; a new pass
-- (Shared.Pass, every Config.Pass.Weeks weeks) starts his pass over when he comes in or the moment it begins.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Account = require(ReplicatedStorage.Shared.Account)
local Config = require(ReplicatedStorage.Shared.Config)
local Pass = require(ReplicatedStorage.Shared.Pass)
local Places = require(ReplicatedStorage.Shared.Places)
local Profile = require(ReplicatedStorage.Shared.Profile)
local Ranks = require(ReplicatedStorage.Shared.Ranks)
local Ladder = require(script.Parent.Ladder)
local ProfileStore = require(script.Parent.ProfileStore)
local Remote = require(script.Parent.Remote)

local ProfileService = {}

local STORE = "Players_v1"
-- How often the players here are checked for a new pass that began while they play.
local PASS_CHECK = 30

local store = ProfileStore.New(STORE, Profile.template())
local sessions: { [Player]: any } = {}
local waiting: { [Player]: { thread } } = {}
local leaving: { (player: Player, data: Profile.Data) -> () } = {}
local changed: { (player: Player, data: Profile.Data) -> () } = {}
local push: RemoteEvent

-- The tier others see on `player`, nil while he plays his placements (unranked).
local function shown(player: Player, rank: any): number?
	if not Ranks.placed(rank) then
		return nil
	end
	return Ranks.shown(rank, Ladder.position(player.UserId))
end

local function publish(player: Player, data: Profile.Data)
	player:SetAttribute("AccountLevel", (Account.level(data.Xp)))
	player:SetAttribute("RankTier", data.Rank.Tier)
	player:SetAttribute("RankDivision", data.Rank.Division)
	player:SetAttribute("RankLp", data.Rank.Lp)
	player:SetAttribute("RankShown", shown(player, data.Rank))
	player:SetAttribute("RankPlacements", data.Rank.Placements)
	player:SetAttribute("RankPosition", Ladder.position(player.UserId))
	player:SetAttribute("RankWins", data.Rank.Wins)
	player:SetAttribute("RankLosses", data.Rank.Losses)
	player:SetAttribute("RankPeak", data.Rank.Peak)
	-- His career for the profile card others open on him (PlayerCard).
	player:SetAttribute("CareerGames", data.Stats.Games)
	player:SetAttribute("CareerWins", data.Stats.Wins)
	player:SetAttribute("CareerMvps", data.Stats.Mvps)
	-- The hero he will play in a match without a draft and his mastery of him, for his card while the match loads.
	local hero = Profile.showcase(data)
	local mastery = data.Mastery[hero]
	player:SetAttribute("Showcase", hero)
	player:SetAttribute("ShowcaseMastery", if mastery then mastery.Level else 0)
	push:FireClient(player, data)
	for _, callback in changed do
		task.spawn(callback, player, data)
	end
end

-- A new ranked season pays the season reward of the best tier `data` reached and lowers its rank (a promotion not yet
-- crowned goes with it); a new pass starts
-- its pass over (Shared.Pass).
local function newSeason(data: Profile.Data)
	local season = Config.Season.Number
	local rank = data.Rank
	if rank.Season < season then
		local gems = 0
		for _, reward in Config.Ranked.SeasonRewards do
			if rank.Peak >= reward.Tier then
				gems = reward.Gems
			end
		end
		data.Gems += gems
		Ranks.reset(rank)
		rank.Season = season
		data.Promotion = nil
	end
	Pass.refresh(data)
end

-- A profile from before the welcome screen (Lobby.Welcome) has its favourite cleared once, so its player chooses his
-- hero there like a new one; he keeps everything else. Config.Account.AlwaysWelcome's have it cleared in every lobby.
local function welcome(player: Player, data: Profile.Data)
	if not data.Welcomed then
		data.Favourite = ""
		data.Welcomed = true
	end
	if Places.isLobby() and table.find(Config.Account.AlwaysWelcome, player.UserId) then
		data.Favourite = ""
	end
end

-- Makes a player new to the game again, to try what a new player meets (the first match's tips and bonus, client Tips
-- and Config.FirstMatch, and the lobby's hints after it): his matches from now on count as his first (Profile.newGames),
-- no tip is seen and the first match's emote is gone; his totals, rank and everything else stay. In Studio with the
-- Workspace attribute TestNewPlayer every player, whenever he comes in; in the game the accounts of
-- Config.Account.AlwaysNew, whenever they come into the lobby from outside the game (not back from a match).
local function makeNew(player: Player, data: Profile.Data)
	local fresh = Places.isLobby() and player:GetJoinData().TeleportData == nil
	local always = if RunService:IsStudio()
		then Workspace:GetAttribute("TestNewPlayer") == true
		else table.find(Config.Account.AlwaysNew, player.UserId) ~= nil
	local new = always and (fresh or RunService:IsStudio())
	-- One no longer made new is past his first matches again.
	if not always then
		data.NewAt = nil
	end
	if new then
		data.NewAt = data.Stats.Games
		data.SeenHints = {}
		data.Emotes[Config.FirstMatch.Emote] = nil
		data.SeenEmotes[Config.FirstMatch.Emote] = nil
	end
end

-- In Studio with the Workspace attribute TestEmotes, every player has every emote, none seen and his wheel as it
-- fills by itself, to try the wheel and the collection.
local function testEmotes(data: Profile.Data)
	if RunService:IsStudio() and Workspace:GetAttribute("TestEmotes") == true then
		for id, emote in Config.Emotes.List do
			if not emote.Default then
				data.Emotes[id] = true
			end
		end
		data.SeenEmotes = {}
		data.Wheel = {}
	end
end

-- In Studio with the Workspace attribute TestPassLevel (a level), every player's pass stands at that level with
-- nothing claimed and its premium track not bought, to try claiming and buying.
local function testPass(data: Profile.Data)
	local level = Workspace:GetAttribute("TestPassLevel")
	if RunService:IsStudio() and typeof(level) == "number" then
		data.Pass.Xp = (math.clamp(level, 1, Config.Pass.Levels) - 1) * Config.Pass.XpPerLevel
		data.Pass.Claimed = {}
		data.Pass.Premium = false
		data.Pass.PremiumClaimed = {}
	end
end

-- In Studio with the Workspace attribute TestPromotion (a tier), every player comes in with that tier's promotion to
-- see in the lobby (Lobby.Promotion), and with TestPlaced as well, as the end of his placements.
local function testPromotion(data: Profile.Data)
	local tier = Workspace:GetAttribute("TestPromotion")
	if RunService:IsStudio() and typeof(tier) == "number" then
		data.Promotion = {
			Tier = math.clamp(math.floor(tier), 1, #Config.Ranked.Tiers),
			Placed = Workspace:GetAttribute("TestPlaced") == true,
		}
	end
end

-- Every player's heroes before the starters were cut to five (owner, 2026-11-30): a profile from before then keeps
-- them, so nobody loses a hero he played. Run before Reconcile, which would set KeptHeroes from the template.
local FORMER_STARTERS = {
	"Shadowren",
	"Rowan",
	"Mavorak",
	"Mortael",
	"Brontar",
	"Jestrel",
	"Korrund",
	"Kaeda",
	"Corvin",
	"Haldrek",
	"Renka",
	"Astryn",
	"Kraeven",
	"Zahra",
}
local function keepHeroes(data: Profile.Data)
	if data.KeptHeroes == nil then
		for _, name in FORMER_STARTERS do
			data.Heroes[name] = true
		end
		data.KeptHeroes = true
	end
end

-- A profile older than ShadowsBack may have saved its settings while the shadows were off by touch at first (2026-12-09,
-- for two hours): they come on again there once (owner, 2026-12-11: on by default on every device).
local function shadowsBack(data: Profile.Data)
	if data.ShadowsBack == nil then
		if data.Settings then
			data.Settings.TouchShadows = true
		end
		data.ShadowsBack = true
	end
end

-- The accounts of Config.Account.AllHeroes own every hero, new ones too, whenever they come in.
local function allHeroes(player: Player, data: Profile.Data)
	if table.find(Config.Account.AllHeroes, player.UserId) then
		for name in Config.Heroes do
			data.Heroes[name] = true
		end
	end
end

-- The accounts of Config.Account.NoHeroes own only the starters, whenever they come in.
local function noHeroes(player: Player, data: Profile.Data)
	if table.find(Config.Account.NoHeroes, player.UserId) then
		data.Heroes = {}
	end
end

-- The accounts of Config.Account.AllEmotes own every emote, the first match's too, whenever they come in, to try them
-- all (owner, 2026-11-27).
local function allEmotes(player: Player, data: Profile.Data)
	if table.find(Config.Account.AllEmotes, player.UserId) then
		for id, emote in Config.Emotes.List do
			if not emote.Default then
				data.Emotes[id] = true
			end
		end
	end
end

local function load(player: Player)
	local profile = store:StartSessionAsync("Player_" .. player.UserId, {
		Cancel = function()
			return player.Parent ~= Players
		end,
	})
	if not profile then
		if player.Parent == Players then
			player:Kick("Your data could not be loaded. Please rejoin.")
		end
		return
	end
	profile:AddUserId(player.UserId)
	keepHeroes(profile.Data)
	shadowsBack(profile.Data)
	profile:Reconcile()
	profile.OnSessionEnd:Connect(function()
		sessions[player] = nil
		if player.Parent == Players then
			player:Kick("Your data was opened on another server. Please rejoin.")
		end
	end)
	if player.Parent ~= Players then
		profile:EndSession()
		return
	end
	newSeason(profile.Data)
	welcome(player, profile.Data)
	makeNew(player, profile.Data)
	allHeroes(player, profile.Data)
	noHeroes(player, profile.Data)
	allEmotes(player, profile.Data)
	testEmotes(profile.Data)
	testPass(profile.Data)
	testPromotion(profile.Data)
	sessions[player] = profile
	player:SetAttribute("ProfileLoaded", true)
	publish(player, profile.Data)
	for _, thread in waiting[player] or {} do
		task.spawn(thread)
	end
	waiting[player] = nil
end

-- `player`'s data, or nil while it loads.
function ProfileService.get(player: Player): Profile.Data?
	local profile = sessions[player]
	return profile and profile.Data
end

-- `player`'s data, waiting up to `timeout` seconds for it to load.
function ProfileService.await(player: Player, timeout: number?): Profile.Data?
	local data = ProfileService.get(player)
	if data or player.Parent ~= Players then
		return data
	end
	local thread = coroutine.running()
	waiting[player] = waiting[player] or {}
	table.insert(waiting[player], thread)
	task.delay(timeout or 30, function()
		local list = waiting[player]
		local index = list and table.find(list, thread)
		if index then
			table.remove(list :: { thread }, index)
			task.spawn(thread)
		end
	end)
	coroutine.yield()
	return ProfileService.get(player)
end

-- Changes `player`'s data by `change` and tells his client; returns what `change` returns, or nil without data.
function ProfileService.update<T>(player: Player, change: (data: Profile.Data) -> T): T?
	local profile = sessions[player]
	if not profile or not profile:IsActive() then
		return nil
	end
	local result = change(profile.Data)
	publish(player, profile.Data)
	return result
end

-- Saves `player`'s data now rather than at the next autosave (after a purchase).
function ProfileService.save(player: Player)
	local profile = sessions[player]
	if profile and profile:IsActive() then
		profile:Save()
	end
end

-- Runs `callback` with a player's data as he leaves, before it is saved and let go.
function ProfileService.onLeaving(callback: (player: Player, data: Profile.Data) -> ())
	table.insert(leaving, callback)
end

-- Runs `callback` whenever a player's data changed.
function ProfileService.onChanged(callback: (player: Player, data: Profile.Data) -> ())
	table.insert(changed, callback)
end

function ProfileService.start()
	push = Remote.event("Profile", 4, function(player)
		local data = ProfileService.get(player)
		if data then
			push:FireClient(player, data)
		end
	end)
	Ladder.onRefreshed(function()
		for player, profile in sessions do
			local rank = profile.Data.Rank
			player:SetAttribute("RankShown", shown(player, rank))
			player:SetAttribute("RankPosition", Ladder.position(player.UserId))
		end
	end)
	Players.PlayerAdded:Connect(load)
	for _, player in Players:GetPlayers() do
		task.spawn(load, player)
	end
	task.spawn(function()
		while true do
			task.wait(PASS_CHECK)
			local number = Pass.current()
			for player, profile in sessions do
				if profile.Data.Pass.Number ~= number then
					ProfileService.update(player, Pass.refresh)
				end
			end
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		local profile = sessions[player]
		if not profile then
			return
		end
		for _, callback in leaving do
			local ok, err = pcall(callback, player, profile.Data)
			if not ok then
				warn("[ProfileService] leaving:", err)
			end
		end
		sessions[player] = nil
		profile:EndSession()
	end)
end

return ProfileService
