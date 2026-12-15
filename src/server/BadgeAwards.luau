-- The game's Roblox badges (Config.Badges), given here on the server: Welcome and EarlyFighter when a player comes in,
-- FirstVictory, MasterOf and RankedReady from his saved data whenever it changes (so also when he comes in with them
-- already earned), MasterSlayer from CombatService's hits on a Master and SerpentTamer from BeastService.release.
-- Which of them he already has is asked once when he comes in (CheckUserBadgesAsync); badges given meanwhile wait for
-- that answer, and a badge is never asked for twice in one session unless giving it failed.

local BadgeService = game:GetService("BadgeService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Profile = require(ReplicatedStorage.Shared.Profile)
local Ranks = require(ReplicatedStorage.Shared.Ranks)
local ProfileService = require(script.Parent.ProfileService)
local TraceService = require(script.Parent.TraceService)

local BadgeAwards = {}

local SETTINGS = Config.Badges

type State = {
	-- Badge ids he has or was given; nil until CheckUserBadgesAsync answered.
	owned: { [number]: boolean }?,
	waiting: { string },
}

local states: { [Player]: State } = {}
-- The last player whose hit struck each Master, and when.
local struck: { [Model]: { player: Player, at: number } } = {}
local watched: { [Model]: boolean } = {}

local function give(player: Player, name: string, owned: { [number]: boolean })
	local id = SETTINGS.Ids[name]
	if not id or id == 0 or owned[id] then
		return
	end
	owned[id] = true
	local ok, result = pcall(BadgeService.AwardBadgeAsync, BadgeService, player.UserId, id)
	local given = ok and result == true
	if not given then
		owned[id] = nil
	end
	TraceService.mark(
		"badge.award",
		{ badge = name, given = given, err = if ok then nil else tostring(result) },
		player
	)
end

-- Gives `player` the badge `name` (a key of Config.Badges.Ids) unless he has it or it is not made yet.
function BadgeAwards.award(player: Player, name: string)
	local state = states[player]
	if not state then
		return
	end
	local owned = state.owned
	if owned then
		task.spawn(give, player, name, owned)
	elseif not table.find(state.waiting, name) then
		table.insert(state.waiting, name)
	end
end

-- `player`'s hero struck the Master `master`; the last blow, or the last hit SlayerCredit seconds before he fell,
-- earns MasterSlayer.
function BadgeAwards.masterStruck(player: Player, master: Model)
	local humanoid = master:FindFirstChildOfClass("Humanoid")
	if not humanoid then
		return
	end
	struck[master] = { player = player, at = os.clock() }
	if humanoid.Health <= 0 then
		BadgeAwards.award(player, "MasterSlayer")
		return
	end
	if watched[master] then
		return
	end
	watched[master] = true
	humanoid.Died:Once(function()
		local last = struck[master]
		if last and os.clock() - last.at <= SETTINGS.SlayerCredit and last.player.Parent == Players then
			BadgeAwards.award(last.player, "MasterSlayer")
		end
	end)
	master.Destroying:Once(function()
		struck[master] = nil
		watched[master] = nil
	end)
end

local function fromData(player: Player, data: Profile.Data)
	if data.Stats.Wins > 0 then
		BadgeAwards.award(player, "FirstVictory")
	end
	for _, entry in data.Mastery or {} do
		if entry.Level >= Config.Mastery.Title then
			BadgeAwards.award(player, "MasterOf")
			break
		end
	end
	if Ranks.unlocked(data) then
		BadgeAwards.award(player, "RankedReady")
	end
end

local function joined(player: Player)
	local state: State = { owned = nil, waiting = {} }
	states[player] = state
	BadgeAwards.award(player, "Welcome")
	if SETTINGS.Early then
		BadgeAwards.award(player, "EarlyFighter")
	end
	local ids = {}
	for _, id in SETTINGS.Ids do
		if id ~= 0 then
			table.insert(ids, id)
		end
	end
	local owned: { [number]: boolean } = {}
	if #ids > 0 then
		local ok, has = pcall(BadgeService.CheckUserBadgesAsync, BadgeService, player.UserId, ids)
		if ok then
			for _, id in has do
				owned[id] = true
			end
		end
	end
	if states[player] ~= state then
		return
	end
	state.owned = owned
	for _, name in state.waiting do
		task.spawn(give, player, name, owned)
	end
	state.waiting = {}
end

function BadgeAwards.start()
	Players.PlayerAdded:Connect(joined)
	for _, player in Players:GetPlayers() do
		task.spawn(joined, player)
	end
	Players.PlayerRemoving:Connect(function(player)
		states[player] = nil
	end)
	ProfileService.onChanged(fromData)
end

return BadgeAwards
