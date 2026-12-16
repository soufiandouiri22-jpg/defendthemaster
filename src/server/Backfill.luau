-- Players who search for Quick Play take bots' places in a match under way (owner, 2026-12-15: while few play,
-- everyone met only bots). A Quick Play match from the queue offers the places of its teams no player holds in the
-- MemoryStore sorted map "Backfill_QuickPlay" (a training match in "Backfill_Training", for other new players only)
-- from its buy phase until Config.Queue.Backfill seconds into the fight, newest first. The matchmaker (QueueService)
-- takes such places for a party before it queues it, on the team with the fewest players in it: atomically in the
-- match's record (MatchSetup's "Matches"), so no place is taken twice, which lets the party in there (MatchSetup's
-- admit), where each takes over from a bot, with all it carries (BotService's takeBack).

local MemoryStoreService = game:GetService("MemoryStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local MatchSetup = require(script.Parent.MatchSetup)
local TraceService = require(script.Parent.TraceService)
local UpdateService = require(script.Parent.UpdateService)

local Backfill = {}

-- How often a match renews its offer, and how long one lives without that; how long the record lives after a lobby
-- added players to it (the match renews it, MatchSetup).
local OFFER_EVERY, OFFER_LIFE = 10, 30
local RECORD_LIFE = 120
local LOOK_AT = 20

-- A match's offer: its server, access code, and per team its free places and the players in it now.
export type Offer = {
	id: string,
	code: string,
	free: { [string]: number },
	humans: { [string]: number },
}

local function offers(kind: string): MemoryStoreSortedMap
	return MemoryStoreService:GetSortedMap("Backfill_" .. kind)
end

local function humans(): { [string]: number }
	local count = {}
	for _, team in Config.TeamOrder do
		count[team] = 0
	end
	for _, player in Players:GetPlayers() do
		local team = player:GetAttribute("Team")
		if typeof(team) == "string" and count[team] then
			count[team] += 1
		end
	end
	return count
end

-- Whether the match still takes players: in its buy phase or early in its fight, not ending, nor its server.
local function open(): boolean
	local phase = Workspace:GetAttribute("Phase")
	local started = Workspace:GetAttribute("MatchStart")
	return (phase == "Buy" or phase == "Fight")
		and Workspace:GetAttribute("Winner") == nil
		and not UpdateService.pending()
		and (typeof(started) ~= "number" or Workspace:GetServerTimeNow() - started <= Config.Queue.Backfill)
end

-- In a match: offers its free places while it is open.
function Backfill.start()
	local code = MatchSetup.code()
	if not code or MatchSetup.mode() ~= "QuickPlay" then
		return
	end
	local training = MatchSetup.training()
	local map = offers(if training then "Training" else "QuickPlay")
	local key = game.PrivateServerId
	task.spawn(function()
		local listed = false
		while true do
			local phase = Workspace:GetAttribute("Phase")
			local now = humans()
			local free, any = {}, false
			for _, team in Config.TeamOrder do
				free[team] = MatchSetup.free(team)
				any = any or free[team] > 0
			end
			if open() and any then
				local offer: Offer = { id = key, code = code :: string, free = free, humans = now }
				local started = Workspace:GetAttribute("MatchStart")
				local sortKey =
					math.floor(if typeof(started) == "number" then started else Workspace:GetServerTimeNow())
				listed = pcall(map.SetAsync, map, key, offer, OFFER_LIFE, sortKey) or listed
			elseif listed then
				listed = not pcall(map.RemoveAsync, map, key)
			end
			if phase == "Ended" and not listed then
				return
			end
			task.wait(OFFER_EVERY)
		end
	end)
end

-- The open matches searchers for `kind` ("QuickPlay" or "Training") may join, newest first.
function Backfill.offers(kind: string): { Offer }
	local map = offers(kind)
	local ok, items = pcall(map.GetRangeAsync, map, Enum.SortDirection.Descending, LOOK_AT)
	local list = {}
	if ok and items then
		for _, item in items do
			local offer = item.value
			if typeof(offer) == "table" and offer.id ~= game.PrivateServerId and typeof(offer.code) == "string" then
				table.insert(list, offer)
			end
		end
	end
	return list
end

-- Takes places in one of `list`'s matches for the party `ids`, all on one team, the one with the fewest players in it.
-- The match's access code, or nil when none has room for it.
function Backfill.claim(list: { Offer }, ids: { number }): string?
	local matches = MemoryStoreService:GetHashMap("Matches")
	for _, offer in list do
		local teams = {}
		for _, team in Config.TeamOrder do
			if (offer.free[team] or 0) >= #ids then
				table.insert(teams, team)
			end
		end
		-- Places taken by players still on their way count as theirs already.
		table.sort(teams, function(a, b)
			if offer.free[a] ~= offer.free[b] then
				return offer.free[a] > offer.free[b]
			end
			return (offer.humans[a] or 0) < (offer.humans[b] or 0)
		end)
		for _, team in teams do
			local taken = false
			local ok = pcall(matches.UpdateAsync, matches, offer.id, function(record)
				taken = false
				if typeof(record) ~= "table" or typeof(record.teams) ~= "table" then
					return nil
				end
				for _, members in record.teams do
					for _, id in ids do
						if table.find(members, id) then
							return nil
						end
					end
				end
				local members = record.teams[team] or {}
				if #members + #ids > Config.HeroesPerTeam then
					return nil
				end
				for _, id in ids do
					table.insert(members, id)
				end
				record.teams[team] = members
				record.parties = record.parties or {}
				table.insert(record.parties, ids)
				taken = true
				return record
			end, RECORD_LIFE)
			if ok and taken then
				offer.free[team] -= #ids
				offer.humans[team] = (offer.humans[team] or 0) + #ids
				TraceService.mark("backfill.claim", { players = #ids, team = team, match = offer.id })
				return offer.code
			end
		end
	end
	return nil
end

return Backfill
