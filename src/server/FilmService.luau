-- The film mode's side on a match's server (client Film, Config.Film; owner, 2026-12-10, for the trailer): what only
-- the accounts of Config.Film.Owners may ask through Net.Film. "Hold" (on or off) keeps the heroes standing on their
-- pads after the cards, for the shots of them there, the Workspace attribute "FilmHold" while it does, and asked before
-- the bots come out it makes them play Config.Film.Cast (the attribute "FilmCast", Shared.Lineup, DraftService.recast)
-- and leaves the owner who asked out of the match, a bot playing his place with one of them (the player attribute
-- "FilmBench": DraftService, BotService, HeroService), so no hero of his stands idle in the shots while he films;
-- "Serpent" brings the beast out of the ground now (BeastService.summon); "Seat" sets a team's Master on his throne
-- and keeps him there SEAT seconds (MasterService.seat), so foes near do not wake him during his shots, at his full
-- health, so the heroes striking him meanwhile do not fell him before his siege; "Siege" has a team's Master besieged
-- (the Workspace attribute "FilmSiege", BotService.siege): the beast gone, his most health Config.Film.Siege.Health of
-- his own, he stays seated no longer, the bots of his foes stand round before him on the sand of his zone and his own
-- between them and him, their minions pushed in on him in two waves, which his wardens burn, and his own coming out to
-- meet them, so he comes down off his throne and the whole of both teams fight there till he falls, which ends the
-- match as any fall; "Fall" fells a team's Master, should they not; "Swap" makes the owner's own hero the next of
-- Config.Film.Cast where he stands (HeroService.swap); "Max", once the match has begun, puts him at the top level with
-- every ability at its top rank (ProgressService.max) and none of his cooldowns (the player attribute
-- "FilmNoCooldown", Shared.Leveling), so he films every hero at its full strength.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local BeastService = require(script.Parent.BeastService)
local BotService = require(script.Parent.BotService)
local DraftService = require(script.Parent.DraftService)
local HeroService = require(script.Parent.HeroService)
local MasterService = require(script.Parent.MasterService)
local MatchService = require(script.Parent.MatchService)
local MinionService = require(script.Parent.MinionService)
local ProgressService = require(script.Parent.ProgressService)
local Remote = require(script.Parent.Remote)
local TraceService = require(script.Parent.TraceService)

local FilmService = {}

local SETTINGS = Config.Film
-- Long enough for a Master's own shot, and for Red's through the shots after it till his siege.
local SEAT = 45
-- The siege's minions, half Melee and half Spitter: two waves of SIEGE_WAVE of the foes' SIEGE_AGAIN seconds apart,
-- SIEGE_SPREAD degrees apart round the dais's front, walking in from SIEGE_FROM studs off it to SIEGE_TO, and one of
-- GUARD_WAVE of the Master's own coming out from GUARD_FROM to GUARD_TO to meet them. Waves of 8 hid the heroes from
-- the camera (owner, 2026-12-12).
local SIEGE_WAVE, SIEGE_AGAIN, SIEGE_SPREAD, SIEGE_FROM, SIEGE_TO = 4, 7, 12, 54, 8
local GUARD_WAVE, GUARD_SPREAD, GUARD_FROM, GUARD_TO = 6, 18, 4, 20

local function owner(player: Player): boolean
	return table.find(SETTINGS.Owners, player.UserId) ~= nil
end

local function team(value: any): string?
	return if typeof(value) == "string" and table.find(Config.TeamOrder, value) then value else nil
end

local function masterHumanoid(side: string): Humanoid?
	local masters = Workspace:FindFirstChild("Masters")
	local master = masters and masters:FindFirstChild(side .. "Master")
	return master and master:FindFirstChildOfClass("Humanoid")
end

-- Waits while the film mode holds the heroes on their pads, at most HoldMost seconds, or until no owner is left.
function FilmService.awaitHold()
	local since = os.clock()
	while Workspace:GetAttribute("FilmHold") and os.clock() - since < SETTINGS.HoldMost do
		task.wait(0.2)
	end
	Workspace:SetAttribute("FilmHold", nil)
end

-- In Studio a match with the Workspace attribute "FilmCast" set beforehand plays as one the film mode was on in from
-- the lobby: its owners are left out of it as well (before the bots come out).
function FilmService.studioCast()
	if not RunService:IsStudio() or Workspace:GetAttribute("FilmCast") ~= true then
		return
	end
	for _, player in Players:GetPlayers() do
		if owner(player) then
			player:SetAttribute("FilmBench", true)
		end
	end
	DraftService.recast()
end

function FilmService.start()
	Remote.event("Film", 4, function(player, action, value)
		if not owner(player) then
			return
		end
		TraceService.mark("film.ask", { action = tostring(action), value = tostring(value) }, player)
		if action == "Hold" then
			Workspace:SetAttribute("FilmHold", if value == true then true else nil)
			if value == true and not Workspace:GetAttribute("FilmCast") then
				if DraftService.recastable() then
					player:SetAttribute("FilmBench", true)
				end
				Workspace:SetAttribute("FilmCast", true)
				DraftService.recast()
			end
		elseif action == "Serpent" then
			BeastService.summon()
		elseif action == "Seat" and team(value) then
			local humanoid = masterHumanoid(value)
			if humanoid and humanoid.Health > 0 then
				Workspace:SetAttribute("FilmSiege", nil)
				humanoid.Health = humanoid.MaxHealth
				MasterService.seat(value, SEAT)
			end
		elseif action == "Siege" and team(value) then
			local humanoid = masterHumanoid(value)
			if humanoid and humanoid.Health > 0 then
				BeastService.clear()
				humanoid.MaxHealth = Config.Master.Health * SETTINGS.Siege.Health
				humanoid.Health = humanoid.MaxHealth
				MasterService.seat(value, 0)
				Workspace:SetAttribute("FilmSiege", value)
				local front, out = BotService.siege(value)
				if front and out then
					local foe = MatchService.enemyOf(value)
					local function push(side: string, count: number, spread: number, from: number, to: number)
						for i = 1, count do
							local turn = CFrame.Angles(0, math.rad((i - (count + 1) / 2) * spread), 0)
							local way = turn:VectorToWorldSpace(out)
							local face = if side == foe then -way else way
							local kind = if i % 2 == 0 then "Spitter" else "Melee"
							MinionService.spawnAt(side, kind, front + way * from, face, front + way * to)
						end
					end
					push(foe, SIEGE_WAVE, SIEGE_SPREAD, SIEGE_FROM, SIEGE_TO)
					push(value, GUARD_WAVE, GUARD_SPREAD, GUARD_FROM, GUARD_TO)
					task.delay(SIEGE_AGAIN, function()
						if Workspace:GetAttribute("FilmSiege") == value and Workspace:GetAttribute("Winner") == nil then
							push(foe, SIEGE_WAVE, SIEGE_SPREAD, SIEGE_FROM, SIEGE_TO)
						end
					end)
				end
			end
		elseif action == "Swap" then
			local character = player.Character
			local current = character and character:GetAttribute("Hero")
			local at = table.find(SETTINGS.Cast, current) or 0
			HeroService.swap(player, SETTINGS.Cast[at % #SETTINGS.Cast + 1])
		elseif action == "Max" then
			local phase = Workspace:GetAttribute("Phase")
			if (phase == "Buy" or phase == "Fight") and not player:GetAttribute("FilmBench") then
				ProgressService.max(player)
				player:SetAttribute("FilmNoCooldown", true)
			end
		elseif action == "Fall" and team(value) then
			local humanoid = masterHumanoid(value)
			if humanoid and humanoid.Health > 0 then
				humanoid:TakeDamage(humanoid.Health + 1)
			end
		end
	end)
	Players.PlayerRemoving:Connect(function()
		task.defer(function()
			for _, player in Players:GetPlayers() do
				if owner(player) then
					return
				end
			end
			Workspace:SetAttribute("FilmHold", nil)
		end)
	end)
end

return FilmService
