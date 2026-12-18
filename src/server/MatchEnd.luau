-- The end of a match (design 16, Config.Rewards). When a Master falls (MatchService.onFinished) every hero gets a match
-- score from his kills, assists and deaths, his share of his team's damage to heroes ("HeroDamage", CombatService)
-- and to the enemy Master ("MasterDamage") and the boosts he took ("Boosts", BoostService), and from it a grade
-- (S+ to D-); the winners' best is the MVP. Every player then earns his account XP and pass XP (twice the XP
-- while his pass boost runs), and in Ranked his LP (Shared.Ranks, against the enemies' rating) with the ladder told;
-- it is saved at once and sent to him (Net.MatchEnd "Result"), with every hero's line for the scoreboard. A player who leaves a match from the queue before its
-- end loses it. A player's first match ever gives an emote as well (Config.FirstMatch). After the end "PlayAgain" queues the player for the next match in this one's mode from here
-- (QueueService, owner 2026-11-01), with those of his party who pressed it too: once all of it still here did, or
-- PARTY_WAIT seconds after the first (meanwhile "Again" "Waiting"); "Cancel" takes him out again, and the others search
-- on. "Menu" sends him back to the lobby, and after Config.MatchEnd.Return seconds everyone still here who is not
-- searching goes back, each party together.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TeleportService = game:GetService("TeleportService")
local Workspace = game:GetService("Workspace")

local Account = require(ReplicatedStorage.Shared.Account)
local Config = require(ReplicatedStorage.Shared.Config)
local Mastery = require(ReplicatedStorage.Shared.Mastery)
local Pass = require(ReplicatedStorage.Shared.Pass)
local Places = require(ReplicatedStorage.Shared.Places)
local Profile = require(ReplicatedStorage.Shared.Profile)
local Leavers = require(ReplicatedStorage.Shared.Leavers)
local Ranks = require(ReplicatedStorage.Shared.Ranks)
local Actors = require(script.Parent.Actors)
local Ladder = require(script.Parent.Ladder)
local MatchService = require(script.Parent.MatchService)
local MatchSetup = require(script.Parent.MatchSetup)
local ProfileService = require(script.Parent.ProfileService)
local QueueService = require(script.Parent.QueueService)
local Remote = require(script.Parent.Remote)
local TraceService = require(script.Parent.TraceService)

local MatchEnd = {}

local SETTINGS = Config.Rewards
local PARTY_WAIT = 20

type Line = {
	actor: Instance,
	team: string,
	hero: string,
	kills: number,
	deaths: number,
	assists: number,
	damage: number,
	score: number,
	grade: string,
}

local event: RemoteEvent
local results: { [number]: any } = {}
-- Who has had his result or his loss, so nobody is paid twice.
local settled: { [number]: boolean } = {}
-- The leavers of this match (Shared.Leavers), by id, with their team, and those of them who came back.
local flagged: { [number]: string } = {}
local returned: { [number]: boolean } = {}
local over = false
local closing = false
local leaving: { [Player]: boolean } = {}
-- When each player pressed Play Again (till he cancels), and the ids each searches with, its leader first.
local pressed: { [number]: number } = {}
local groupOf: { [number]: { number } } = {}

local function count(actor: Instance, key: string): number
	return tonumber(actor:GetAttribute(key)) or 0
end

local function heroOf(actor: Instance): string
	local character = Actors.character(actor)
	local hero = character and character:GetAttribute("Hero") or actor:GetAttribute("Hero")
	return if typeof(hero) == "string" and Config.Heroes[hero] then hero else Config.DefaultHero
end

local function gradeOf(score: number): string
	for _, step in SETTINGS.Grades do
		if score >= step[2] then
			return step[1]
		end
	end
	return "D-"
end

-- Every hero's line, and the MVP among the winners.
local function lines(winner: string): ({ Line }, Line?)
	local totals: { [string]: { hero: number, master: number } } = {}
	local actors = Actors.all()
	for _, actor in actors do
		local team = actor:GetAttribute("Team")
		if typeof(team) == "string" then
			totals[team] = totals[team] or { hero = 0, master = 0 }
			totals[team].hero += count(actor, "HeroDamage")
			totals[team].master += count(actor, "MasterDamage")
		end
	end
	local list: { Line } = {}
	local mvp: Line? = nil
	local weights = SETTINGS.Score
	for _, actor in actors do
		local team = actor:GetAttribute("Team")
		if typeof(team) == "string" then
			local total = totals[team]
			local damage = count(actor, "HeroDamage")
			local share = if total.hero > 0 then damage / total.hero else 0
			local masterShare = if total.master > 0 then count(actor, "MasterDamage") / total.master else 0
			local score = count(actor, "Kills") * weights.Kill
				+ count(actor, "Assists") * weights.Assist
				+ count(actor, "Deaths") * weights.Death
				+ share * weights.Damage
				+ masterShare * weights.Master
				+ count(actor, "Boosts") * weights.Boost
			local line: Line = {
				actor = actor,
				team = team,
				hero = heroOf(actor),
				kills = count(actor, "Kills"),
				deaths = count(actor, "Deaths"),
				assists = count(actor, "Assists"),
				damage = math.round(damage),
				score = score,
				grade = gradeOf(score),
			}
			table.insert(list, line)
			if team == winner and score > 0 and (not mvp or score > mvp.score) then
				mvp = line
			end
		end
	end
	return list, mvp
end

-- The average rating of `player`'s enemies who are players; his own when they are all bots.
local function against(player: Player, data: Profile.Data): number
	local team = player:GetAttribute("Team")
	local sum, n = 0, 0
	for _, other in Players:GetPlayers() do
		local theirs = other:GetAttribute("Team")
		local otherData = ProfileService.get(other)
		if theirs and theirs ~= team and otherData then
			sum += otherData.Rank.Rating
			n += 1
		end
	end
	return if n > 0 then sum / n else data.Rank.Rating
end

local function rankView(rank: any): any
	return { tier = rank.Tier, division = rank.Division, lp = rank.Lp }
end

-- Pays `player` for the match and saves it; returns what he got, for his screen. His first match ever also gives
-- Config.FirstMatch's emote. A match `long` enough counts off one of his delayed searches (Shared.Leavers); a ranked
-- loss `behind` a leaver of his team gives him his LP back, once a week.
local function reward(player: Player, line: Line?, won: boolean, mvp: boolean, long: boolean, behind: boolean): any
	local key = if won then "Win" else "Loss"
	local grade = if line then line.grade else "D-"
	local ranked = MatchSetup.mode() == "Ranked"
	return ProfileService.update(player, function(data)
		local now = os.time()
		data.Match = nil
		if long then
			Leavers.counted(data.Leaver)
		end
		-- A pass that began during the match gets its XP.
		Pass.refresh(data)
		local boosted = data.Pass.BoostUntil > os.time()
		local times = if boosted then 2 else 1
		local accountXp = SETTINGS.AccountXp[key] * times
		local passXp = SETTINGS.PassXp[key] * times
		local accountBefore = Account.level(data.Xp)
		local passBefore = Pass.level(data.Pass.Xp)
		local rankBefore = rankView(data.Rank)
		local change: Ranks.Change? = nil
		local refunded = 0
		if ranked then
			local before = table.clone(data.Rank)
			change = Ranks.apply(data.Rank, won, against(player, data), Leavers.lp(data.Leaver))
			local c = change :: Ranks.Change
			if behind and not won and not c.placing and c.lp < 0 and Leavers.canRefund(data.Leaver, now) then
				refunded = -c.lp
				data.Rank.Tier, data.Rank.Division = before.Tier, before.Division
				data.Rank.Lp, data.Rank.Shield = before.Lp, before.Shield
				c.lp, c.demoted = 0, false
				data.Leaver.Refund = now
				TraceService.mark("leaver.refund", { lp = refunded }, player)
			end
			-- Crowned back in the lobby (Lobby.Promotion); falling under it before he gets there takes it back.
			local waiting = data.Promotion
			if c.placed or data.Rank.Tier > before.Tier then
				data.Promotion = { Tier = data.Rank.Tier, Placed = c.placed or (waiting ~= nil and waiting.Placed) }
			elseif waiting and data.Rank.Tier < waiting.Tier then
				data.Promotion = nil
			end
		end
		local first = Profile.newGames(data) == 0
		if first then
			data.Emotes[Config.FirstMatch.Emote] = true
			TraceService.mark("firstmatch.done", { won = won }, player)
		end
		data.Xp += accountXp
		data.Pass.Xp += passXp
		data.Stats.Games += 1
		if won then
			data.Stats.Wins += 1
		end
		if line then
			data.Stats.Kills += line.kills
			data.Stats.Deaths += line.deaths
			data.Stats.Assists += line.assists
		end
		if mvp then
			data.Stats.Mvps += 1
		end
		local hero = if line then line.hero else heroOf(player)
		local entry = Mastery.entry(data, hero)
		local gain = Mastery.play(entry, grade, won)
		local accountLevel, accountInto, accountNeed = Account.level(data.Xp)
		local passLevel, passInto, passNeed = Pass.level(data.Pass.Xp)
		return {
			firstMatch = first,
			emote = if first then Config.FirstMatch.Emote else nil,
			accountXp = accountXp,
			passXp = passXp,
			boosted = boosted,
			accountBefore = accountBefore,
			account = { level = accountLevel, into = accountInto, need = accountNeed },
			passBefore = passBefore,
			pass = { level = passLevel, into = passInto, need = passNeed },
			ranked = ranked,
			rankBefore = rankBefore,
			rank = rankView(data.Rank),
			lp = if change then change.lp else 0,
			refunded = refunded,
			promoted = change ~= nil and change.promoted,
			demoted = change ~= nil and change.demoted,
			placing = change ~= nil and change.placing,
			placed = change ~= nil and change.placed,
			placements = data.Rank.Placements,
			mastery = {
				hero = hero,
				points = gain.points,
				levelBefore = gain.levelBefore,
				marks = gain.marks,
				milestone = gain.milestone,
				view = Mastery.view(entry),
			},
		}
	end)
end

-- What a leaver back for a lost end sees, as `reward`'s with nothing gained: his loss was counted when he left.
local function unpaid(player: Player, line: Line?): any
	local data = ProfileService.get(player)
	if not data then
		return nil
	end
	local hero = if line then line.hero else heroOf(player)
	local accountLevel, accountInto, accountNeed = Account.level(data.Xp)
	local passLevel, passInto, passNeed = Pass.level(data.Pass.Xp)
	local ranked = MatchSetup.mode() == "Ranked"
	return {
		firstMatch = false,
		left = true,
		accountXp = 0,
		passXp = 0,
		boosted = false,
		accountBefore = accountLevel,
		account = { level = accountLevel, into = accountInto, need = accountNeed },
		passBefore = passLevel,
		pass = { level = passLevel, into = passInto, need = passNeed },
		ranked = ranked,
		rankBefore = rankView(data.Rank),
		rank = rankView(data.Rank),
		lp = 0,
		refunded = 0,
		promoted = false,
		demoted = false,
		placing = false,
		placed = false,
		placements = data.Rank.Placements,
		mastery = {
			hero = hero,
			points = 0,
			levelBefore = (Mastery.entry(data, hero)).Level,
			marks = 0,
			milestone = nil,
			view = Mastery.view(Mastery.entry(data, hero)),
		},
	}
end

-- `player`'s mastery level of `hero`, for the others to see.
local function masteryOf(player: Player, hero: string): number?
	local data = ProfileService.get(player)
	local entry = data and data.Mastery and data.Mastery[hero]
	return if entry then entry.Level else nil
end

-- Every hero's line as the clients show it: by team, the winners first, each team by its score.
local function board(list: { Line }, winner: string, mvp: Line?): { any }
	local sorted = table.clone(list)
	table.sort(sorted, function(a, b)
		if a.team ~= b.team then
			return a.team == winner
		end
		return a.score > b.score
	end)
	local rows = {}
	for _, line in sorted do
		local human = line.actor:IsA("Player")
		local player = line.actor :: Player
		table.insert(rows, {
			userId = if human then player.UserId else 0,
			name = if human then player.DisplayName else line.actor:GetAttribute("DisplayName") or "Bot",
			team = line.team,
			hero = line.hero,
			kills = line.kills,
			deaths = line.deaths,
			assists = line.assists,
			damage = line.damage,
			grade = line.grade,
			mvp = line == mvp,
			shown = if human then player:GetAttribute("RankShown") else nil,
			division = if human then player:GetAttribute("RankDivision") else nil,
			mastery = if human then masteryOf(player, line.hero) else nil,
		})
	end
	return rows
end

-- He left, came back and his team won: his leave counts for nothing.
local function forgive(player: Player)
	ProfileService.update(player, function(data)
		local open = data.LeaverOpen
		if not open or open.Match ~= game.PrivateServerId then
			return
		end
		data.Leaver = open.Record
		data.Rank = open.Rank
		data.Stats.Games = open.Games
		data.LeaverOpen = nil
		data.LeaverTell = nil
		TraceService.mark("leaver.forgiven", nil, player)
	end)
	settled[player.UserId] = nil
	flagged[player.UserId] = nil
end

-- Whether `player`, on a team that lost, had a leaver of the match on his team from outside his party.
local function leftBehind(player: Player, team: string): boolean
	local party = MatchSetup.partyOf(player.UserId)
	for id, theirs in flagged do
		if theirs == team and id ~= player.UserId and not table.find(party, id) then
			return true
		end
	end
	return false
end

local function finish(winner: string)
	over = true
	MatchSetup.finished()
	local list, mvp = lines(winner)
	local started = Workspace:GetAttribute("MatchStart") or Workspace:GetServerTimeNow()
	local ended = Workspace:GetAttribute("MatchEnd") or Workspace:GetServerTimeNow()
	local base: any = {
		winner = winner,
		mode = MatchSetup.mode(),
		score = {
			Blue = Workspace:GetAttribute("ScoreBlue") or 0,
			Red = Workspace:GetAttribute("ScoreRed") or 0,
		},
		duration = math.max(0, ended - started),
		mvpName = if mvp
			then (if mvp.actor:IsA("Player")
				then (mvp.actor :: Player).DisplayName
				else mvp.actor:GetAttribute("DisplayName") or mvp.hero)
			else nil,
		mvpHero = if mvp then mvp.hero else nil,
		returnAt = Workspace:GetServerTimeNow() + Config.MatchEnd.Return,
	}
	-- Everyone is paid first, so the board shows each player's mastery after this match.
	local paid: { { player: Player, line: Line?, team: string, won: boolean, mvp: boolean, got: any } } = {}
	local long = base.duration >= Config.Leavers.Counts
	for _, player in Players:GetPlayers() do
		if settled[player.UserId] and returned[player.UserId] and player:GetAttribute("Team") == winner then
			forgive(player)
		end
	end
	for _, player in Players:GetPlayers() do
		if not settled[player.UserId] then
			settled[player.UserId] = true
			local line: Line? = nil
			for _, l in list do
				if l.actor == player then
					line = l
				end
			end
			local team = player:GetAttribute("Team") or "Blue"
			local won = team == winner
			local isMvp = mvp ~= nil and mvp.actor == player
			local got = reward(player, line, won, isMvp, long, not won and leftBehind(player, team))
			local data = ProfileService.get(player)
			if got and got.ranked and data then
				Ladder.submit(player, data.Rank)
			end
			table.insert(paid, { player = player, line = line, team = team, won = won, mvp = isMvp, got = got })
		elseif returned[player.UserId] and not results[player.UserId] then
			-- Back for the end but his team lost: his loss stands, he sees the end with nothing for it.
			local line: Line? = nil
			for _, l in list do
				if l.actor == player then
					line = l
				end
			end
			local got = unpaid(player, line)
			table.insert(paid, {
				player = player,
				line = line,
				team = player:GetAttribute("Team") or "Blue",
				won = false,
				mvp = false,
				got = got,
			})
		end
	end
	base.players = board(list, winner, mvp)
	for _, entry in paid do
		local player, line = entry.player, entry.line
		local result = table.clone(base)
		result.team = entry.team
		result.won = entry.won
		result.mvp = entry.mvp
		result.hero = if line then line.hero else heroOf(player)
		result.kills = if line then line.kills else 0
		result.deaths = if line then line.deaths else 0
		result.assists = if line then line.assists else 0
		result.damage = if line then line.damage else 0
		result.grade = if line then line.grade else "D-"
		result.rewards = entry.got
		results[player.UserId] = result
		event:FireClient(player, "Result", result)
	end
end

-- A player who leaves a match from the queue before its end (or is removed for being idle, LeaverService) loses it,
-- in Ranked as well, and has a strike (Shared.Leavers); what it changed is kept (LeaverOpen) for finish to take back
-- should he come back and his team win. A server shutting down strikes nobody, nor does leaving a training match
-- (owner, 2026-12-09), which then is not counted either: his next match is a training match again.
local function left(player: Player, data: Profile.Data)
	if over or closing or settled[player.UserId] or not MatchSetup.queued() or MatchSetup.training() then
		return
	end
	-- From the loading screen on ("Waiting"), as League counts a leave from its loading screen.
	if Workspace:GetAttribute("Phase") == "Ended" then
		return
	end
	settled[player.UserId] = true
	flagged[player.UserId] = player:GetAttribute("Team") or "Blue"
	local now = os.time()
	local ranked = MatchSetup.mode() == "Ranked"
	-- Left once already (on a server of it that went down), what that leave changed is taken back with this one's.
	local open = data.LeaverOpen
	if not open or open.Match ~= game.PrivateServerId then
		data.LeaverOpen = {
			Match = game.PrivateServerId,
			Record = Leavers.copy(data.Leaver),
			Rank = table.clone(data.Rank),
			Games = data.Stats.Games,
		}
	end
	data.Stats.Games += 1
	if ranked then
		Ranks.apply(data.Rank, false, against(player, data), Leavers.lp(data.Leaver))
		Ladder.submit(player, data.Rank)
		if data.Promotion and data.Rank.Tier < data.Promotion.Tier then
			data.Promotion = nil
		end
	end
	local kind = Leavers.strike(data.Leaver, now, ranked)
	data.LeaverTell = Leavers.told(data.Leaver, kind, now)
	TraceService.mark("leaver.strike", { kind = kind, strikes = data.Leaver.Strikes, ranked = ranked }, player)
end

-- Sends `players` (one party) back to the lobby together.
local function back(players: { Player })
	if #players == 0 then
		return
	end
	if not Places.canTeleport() then
		for _, player in players do
			event:FireClient(
				player,
				"Notice",
				"Going back to the lobby only works in the published game: in Studio, play the lobby place itself."
			)
		end
		return
	end
	local ids = {}
	for _, player in players do
		leaving[player] = true
	end
	local party = MatchSetup.partyOf(players[1].UserId)
	for _, id in party do
		table.insert(ids, id)
	end
	local options = Instance.new("TeleportOptions")
	options:SetTeleportData({ party = party[1], members = ids })
	for attempt = 1, 3 do
		local ok, err =
			pcall(TeleportService.TeleportAsync, TeleportService, Config.Places.Lobby :: number, players, options)
		if ok then
			TraceService.mark("match.teleport", { players = #players, attempt = attempt })
			return
		end
		warn("[MatchEnd] teleport failed:", err)
		task.wait(attempt * 2)
	end
	for _, player in players do
		leaving[player] = nil
		event:FireClient(player, "Notice", "Could not go back to the lobby. Try again.")
	end
end

-- Where `id`'s search stands: "Idle", "Delayed", "Searching" or "Found".
local function searchOf(id: number): string
	local group = groupOf[id]
	return if group then QueueService.state(group[1]) else "Idle"
end

-- Whether `player` waits for his party or searches, so is not sent back to the lobby.
local function busy(player: Player): boolean
	return pressed[player.UserId] ~= nil or searchOf(player.UserId) ~= "Idle"
end

local function tellAgain(ids: { number }, payload: any)
	for _, id in ids do
		local player = Players:GetPlayerByUserId(id)
		if player then
			event:FireClient(player, "Again", payload)
		end
	end
end

local function same(a: { number }, b: { number }): boolean
	if #a ~= #b then
		return false
	end
	for _, id in a do
		if not table.find(b, id) then
			return false
		end
	end
	return true
end

-- The party `player` searches with (QueueService), as its leader's id and its members here.
function MatchEnd.partyOf(player: Player): (number, { Player })
	local ids = groupOf[player.UserId] or { player.UserId }
	local members = {}
	for _, id in ids do
		local member = Players:GetPlayerByUserId(id)
		if member then
			table.insert(members, member)
		end
	end
	return ids[1], members
end

-- Queues those of `party` (its ids from the match's record) still here who pressed Play Again: once all of them did,
-- or PARTY_WAIT seconds after the first; anew when one of them leaves, cancels, presses later or the search fell through.
local function regroup(party: { number })
	local current: { number }? = nil
	local ready: { number } = {}
	local others, first = 0, math.huge
	for _, id in party do
		local player = Players:GetPlayerByUserId(id)
		local state = searchOf(id)
		if not player or leaving[player] or state == "Found" then
			continue
		end
		if state == "Searching" or state == "Delayed" then
			current = groupOf[id]
		end
		if pressed[id] then
			table.insert(ready, id)
			first = math.min(first, pressed[id])
		else
			others += 1
		end
	end
	if current and same(current, ready) then
		return
	end
	if current then
		QueueService.cancel(current[1])
		for _, id in current do
			groupOf[id] = nil
		end
	end
	if #ready == 0 then
		return
	end
	if not current and others > 0 and os.clock() - first < PARTY_WAIT then
		tellAgain(ready, { state = "Waiting", ready = #ready, of = #ready + others })
		return
	end
	for _, id in ready do
		groupOf[id] = ready
	end
	QueueService.join(Players:GetPlayerByUserId(ready[1]) :: Player, MatchSetup.mode())
	if QueueService.state(ready[1]) == "Idle" then
		for _, id in ready do
			pressed[id] = nil
			groupOf[id] = nil
		end
		tellAgain(ready, { state = "Idle" })
	end
end

-- Everyone still here who does not search back to the lobby, each party in one go.
local function sendAll()
	local groups: { [number]: { Player } } = {}
	for _, player in Players:GetPlayers() do
		if not leaving[player] and not busy(player) then
			local key = MatchSetup.partyOf(player.UserId)[1]
			groups[key] = groups[key] or {}
			table.insert(groups[key], player)
		end
	end
	for _, group in groups do
		task.spawn(back, group)
	end
end

function MatchEnd.start()
	event = Remote.event("MatchEnd", 2, function(player, action)
		if action == "Hello" then
			if results[player.UserId] then
				event:FireClient(player, "Result", results[player.UserId])
			end
		elseif not over or leaving[player] or searchOf(player.UserId) == "Found" then
			return
		elseif action == "PlayAgain" then
			pressed[player.UserId] = pressed[player.UserId] or os.clock()
			regroup(MatchSetup.partyOf(player.UserId))
		elseif action == "Cancel" then
			pressed[player.UserId] = nil
			regroup(MatchSetup.partyOf(player.UserId))
			event:FireClient(player, "Again", { state = "Idle" })
		elseif action == "Menu" then
			if busy(player) then
				pressed[player.UserId] = nil
				regroup(MatchSetup.partyOf(player.UserId))
			end
			back({ player })
		end
	end)
	MatchService.onFinished(function(winner)
		finish(winner)
		task.spawn(function()
			while true do
				task.wait(1)
				local seen: { [number]: boolean } = {}
				for id in pressed do
					local party = MatchSetup.partyOf(id)
					if not seen[party[1]] then
						seen[party[1]] = true
						regroup(party)
					end
				end
			end
		end)
		task.wait(Config.MatchEnd.Return)
		sendAll()
	end)
	ProfileService.onLeaving(left)
	Players.PlayerAdded:Connect(function(player)
		if flagged[player.UserId] then
			returned[player.UserId] = true
		end
	end)
	game:BindToClose(function()
		closing = true
	end)
	TeleportService.TeleportInitFailed:Connect(function(player)
		if leaving[player] then
			leaving[player] = nil
			event:FireClient(player, "Notice", "Could not go back to the lobby. Try again.")
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		leaving[player] = nil
		pressed[player.UserId] = nil
		groupOf[player.UserId] = nil
	end)
end

return MatchEnd
