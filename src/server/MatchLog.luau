-- The match's course in the game's log (TraceService; Tools/trace.py --kind match), to fine-tune it from outside
-- (owner, 2026-11-29): every HERO_EVERY seconds of the fight every hero's standing ("match.hero": his level, coins,
-- kills, deaths, assists, damage to heroes and Masters, and what he carries and its worth), every MASTER_EVERY
-- seconds both Masters' health and how many minions each team has ("match.masters"), its end ("match.end"), and a hero
-- hanging in the air ("hero.float").
-- Every kill is ProgressService's "hero.kill", every purchase ShopService's "shop.buy".

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local Items = require(ReplicatedStorage.Shared.Items)
local Actors = require(script.Parent.Actors)
local MatchService = require(script.Parent.MatchService)
local TraceService = require(script.Parent.TraceService)

local MatchLog = {}

local HERO_EVERY, MASTER_EVERY = 60, 30
-- A hero more than FLOAT_HIGH studs over the ground for FLOAT_TIME seconds, longer than any leap, flight or jump pad
-- holds him up (the longest, Jestrel's R, 5), is marked ("hero.float", at most every FLOAT_GAP seconds each) with who stands by him, looked for every
-- FLOAT_EVERY seconds (owner, 2026-11-29: two heroes fighting rose slowly into the air).
local FLOAT_HIGH, FLOAT_TIME, FLOAT_GAP, FLOAT_EVERY, FLOAT_NEAR = 3, 6, 15, 0.5, 6

local function percent(team: string): number?
	local health, most = Workspace:GetAttribute("Master" .. team), Workspace:GetAttribute("MasterMax" .. team)
	return if health and most and most > 0 then math.round(health / most * 100) else nil
end

local function heroes()
	for _, actor in Actors.all() do
		local character = Actors.character(actor)
		local bag, worth = {}, 0
		for _, slot in Items.bag(actor) do
			table.insert(bag, if slot.count > 1 then `{slot.id}x{slot.count}` else slot.id)
			worth += Config.Items[slot.id].Cost * slot.count
		end
		TraceService.mark("match.hero", {
			hero = if character then character:GetAttribute("Hero") else nil,
			name = if character then character.Name else actor.Name,
			team = actor:GetAttribute("Team"),
			bot = not actor:IsA("Player"),
			level = actor:GetAttribute("Level"),
			coins = actor:GetAttribute("Coins"),
			kills = actor:GetAttribute("Kills") or 0,
			deaths = actor:GetAttribute("Deaths") or 0,
			assists = actor:GetAttribute("Assists") or 0,
			heroDamage = math.round(actor:GetAttribute("HeroDamage") or 0),
			masterDamage = math.round(actor:GetAttribute("MasterDamage") or 0),
			items = table.concat(bag, " "),
			worth = worth,
		})
	end
end

local function masters()
	local minions = { Blue = 0, Red = 0 }
	local folder = Workspace:FindFirstChild("Minions")
	for _, root in if folder then folder:GetChildren() else {} do
		local team = root:GetAttribute("Team")
		if minions[team] and not root:GetAttribute("Dead") then
			minions[team] += 1
		end
	end
	TraceService.mark("match.masters", {
		Blue = percent("Blue"),
		Red = percent("Red"),
		minionsBlue = minions.Blue,
		minionsRed = minions.Red,
	})
end

-- Since when each hero is high over the ground, and when he was last marked so.
local aloftSince: { [Model]: number } = {}
local floatMarked: { [Model]: number } = {}

local function floating()
	local now = os.clock()
	local characters = {}
	for _, actor in Actors.all() do
		local character = Actors.character(actor)
		if character and character.Parent then
			table.insert(characters, character)
		end
	end
	local down = RaycastParams.new()
	down.FilterType = Enum.RaycastFilterType.Exclude
	down.FilterDescendantsInstances = characters
	local seen = {}
	for _, character in characters do
		local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local humanoid = character:FindFirstChildOfClass("Humanoid")
		if not root or not humanoid or humanoid.Health <= 0 then
			continue
		end
		seen[character] = true
		local hit = Workspace:Raycast(root.Position, Vector3.new(0, -60, 0), down)
		local high = (if hit then hit.Distance else 60) - humanoid.HipHeight - root.Size.Y / 2
		if high <= FLOAT_HIGH then
			aloftSince[character] = nil
			continue
		end
		aloftSince[character] = aloftSince[character] or now
		if now - aloftSince[character] >= FLOAT_TIME and now - (floatMarked[character] or -math.huge) >= FLOAT_GAP then
			floatMarked[character] = now
			local near = {}
			for _, other in characters do
				local otherRoot = other:FindFirstChild("HumanoidRootPart") :: BasePart?
				if
					other ~= character
					and otherRoot
					and (otherRoot.Position - root.Position).Magnitude <= FLOAT_NEAR
				then
					table.insert(near, other.Name)
				end
			end
			TraceService.mark("hero.float", {
				name = character.Name,
				hero = character:GetAttribute("Hero"),
				high = math.round(high),
				seconds = math.round(now - aloftSince[character]),
				at = `{math.round(root.Position.X)},{math.round(root.Position.Z)}`,
				near = if #near > 0 then table.concat(near, " ") else nil,
			})
		end
	end
	for character in aloftSince do
		if not seen[character] then
			aloftSince[character] = nil
		end
	end
	for character in floatMarked do
		if not character.Parent then
			floatMarked[character] = nil
		end
	end
end

function MatchLog.start()
	MatchService.onFinished(function(winner)
		local start = Workspace:GetAttribute("FightAt")
		heroes()
		masters()
		TraceService.mark("match.end", {
			winner = winner,
			minutes = if start then math.round((Workspace:GetServerTimeNow() - start) / 6) / 10 else nil,
			Blue = Workspace:GetAttribute("ScoreBlue"),
			Red = Workspace:GetAttribute("ScoreRed"),
		})
	end)
	task.spawn(function()
		MatchService.awaitFight()
		local beat = 0
		while Workspace:GetAttribute("Winner") == nil do
			task.wait(MASTER_EVERY)
			beat += MASTER_EVERY
			masters()
			if beat % HERO_EVERY == 0 then
				heroes()
			end
		end
	end)
	task.spawn(function()
		MatchService.awaitFight()
		while Workspace:GetAttribute("Winner") == nil do
			task.wait(FLOAT_EVERY)
			floating()
		end
	end)
end

return MatchLog
