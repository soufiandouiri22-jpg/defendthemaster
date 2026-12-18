-- The bots (Config.Bots): AI heroes that fill both teams up to TeamSize, as many fewer on a team as it has players. A
-- bot is an Actor (a Configuration in ServerStorage.Bots) whose hero the server moves: it plays to kill the enemy
-- Master (Config.Bots): the enemy's serpent let loose at its Master before all; then an enemy hero it fights or one at
-- its own Master; then the serpent (never its key, the players'); near the enemy Master while its minions stand at him and no enemy hero is close, him; with no enemy hero close, its own lane (LANES): it clears the enemy minions on it
-- and walks with its lane's minions to the enemy Master, else clears another lane's; else it goes after an enemy hero
-- no one of its team fights yet, anywhere in the arena, and helps with one only when all are taken; with none alive it
-- fights the other enemies, and with none left
-- waits at the enemy zone's edge for its minions. It keeps out of the enemy Master's zone, where his wardens would shoot it
-- (Config.Wardens), and goes for nobody in it, unless its team's minions stand in it. It fights with its own hero's whole kit through CombatService, as a player
-- would: a fighter up close goes in with it, an archer keeps his distance; with a person's reaction time, rests and
-- misses (Config.Bots), not perfectly. It levels up as players do and spends its points itself; in a mode Buys lists
-- (every mode now) it buys its hero's build at the armory (ShopService: at its stall in the buy phase, and while dead),
-- all the potions it can carry, and drinks them in a fight; out of one with a hero it steps over to its armory nearby
-- when it can buy its next item or has no potion left; low on health and out of a fight with a hero it goes back to heal on
-- its spawn pad, by the armory for a potion when it has none. It comes back on a
-- spawn pad after it dies. It plays the hero the draft picked for its place (BotService.start), and a bot that takes over
-- from a player who left plays his hero on from where he stood, with all it carried (CARRIED), and gives it back to him
-- should he come back (takeBack).

local CollectionService = game:GetService("CollectionService")
local PathfindingService = game:GetService("PathfindingService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local BotNames = require(ReplicatedStorage.Shared.BotNames)
local Config = require(ReplicatedStorage.Shared.Config)
local HeroKit = require(ReplicatedStorage.Shared.HeroKit)
local Items = require(ReplicatedStorage.Shared.Items)
local Leveling = require(ReplicatedStorage.Shared.Leveling)
local Profile = require(ReplicatedStorage.Shared.Profile)
local Actors = require(script.Parent.Actors)
local CombatService = require(script.Parent.CombatService)
local DraftService = require(script.Parent.DraftService)
local Economy = require(script.Parent.Economy)
local HeroService = require(script.Parent.HeroService)
local MatchService = require(script.Parent.MatchService)
local MatchSetup = require(script.Parent.MatchSetup)
local ProfileService = require(script.Parent.ProfileService)
local ProgressService = require(script.Parent.ProgressService)
local ShopService = require(script.Parent.ShopService)
local TraceService = require(script.Parent.TraceService)

local BotService = {}

-- Config.Bots, in a training match with its Training over it (BotService.start).
local SETTINGS: any = Config.Bots
local TICK = 0.1
-- How often a bot works out its way round the walls again, and how far its goal may move before it does sooner; with
-- no way found, how soon it tries again.
local PATH_REFRESH, PATH_SLACK, PATH_RETRY = 2, 6, 0.5
-- A bot that gains less than STUCK_STEP studs in STUCK_TIME seconds walking takes a path for DETOUR seconds.
local STUCK_TIME, STUCK_STEP, DETOUR = 1, 1, 3
-- How far above or below it a bot counts an enemy as level with it.
local RISE = 3
-- How many studs past the gap where it would change how it moves in a fight (walk up, step beside, back off) a bot
-- keeps on as it moves, and how many seconds at least it keeps on so.
local SLACK, HOLD = 2.5, 0.5
-- How many seconds at least a bot keeps going for what it chose, unless it must turn (think).
local COMMIT = 1.5

-- A leap or dash under way: the server carries the bot from `from` to `to`, as a player's client carries him.
type Move = {
	started: number,
	from: Vector3,
	to: Vector3,
	takeoff: number,
	land: number,
	sharp: boolean,
	-- An Ascend's kit, which holds him in the air where he cast it instead (HeroKit.lift), or a leap's with a Rise,
	-- which lifts him as high as he goes from `from` to `to`.
	lift: any?,
	-- Thrown away by a blow (CombatService's knock): how high the arc goes over the way.
	height: number?,
}

type Bot = {
	actor: Configuration,
	team: string,
	hero: string,
	-- The lane it plays (LANES).
	lane: number,
	active: boolean,
	character: Model?,
	humanoid: Humanoid?,
	root: BasePart?,
	path: { PathWaypoint },
	waypoint: number,
	pathGoal: Vector3?,
	pathAt: number,
	finding: boolean,
	move: Move?,
	-- Where it stood STUCK_TIME ago and where it headed then, and until when it takes a path even where the way looks
	-- clear.
	checkAt: number,
	checkFrom: Vector3,
	checkGoal: Vector3?,
	detourUntil: number,
	-- Until when it holds its next ability and its next swing, and the enemy hero it last turned on.
	calmUntil: number,
	swingAt: number,
	focus: Instance?,
	-- The enemy hero it goes after, and the one at its own Master it defends against (raider).
	prey: Instance?,
	defending: Instance?,
	-- Which way it steps around a target it already has in range (circle), whether it steps now or stands and fights,
	-- and till when.
	circle: number,
	stepping: boolean,
	circleAt: number,
	-- What it fights this tick, and the one its attack under way keeps aiming at.
	aimFor: Instance?,
	-- What it last chose to go for, as what (think's "doing"), kept till when (COMMIT).
	goingFor: Instance?,
	goingDoing: string,
	goingUntil: number,
	aiming: Aiming?,
	-- Whether it went back to heal (Config.Bots: under Retreat of its health, till Healed), and whether it walked over
	-- to its armory last it chose (think).
	healing: boolean,
	shopping: boolean,
	-- How it moves in its fight: "walk" up to its target, "circle" beside him, "back" away from him; and since when.
	mode: string,
	modeAt: number,
	-- What it last marked in the game's log (report), when, and how often what it does changed since.
	reportKey: string,
	reportedAt: number,
	changes: number,
	-- What it watches itself for (watch): where it stood when, what it did since when, its last changes of mind, and
	-- when it last marked each oddity.
	watchFrom: Vector3?,
	watchAt: number,
	watchKey: string,
	flips: { { at: number, key: string } },
	oddAt: { [string]: number },
	-- The player it plays on for (heirs), and where its hero first comes in with what share of its health.
	replaces: number?,
	arrive: { at: CFrame, health: number }?,
}

-- An attack under way that follows its target till it strikes or lets go (Bot.aiming): `speed` of what it shoots,
-- if anything, and `side`, how far to one side it misses (-1 to 1, of Miss), chosen once per attack.
type Aiming = {
	target: Instance,
	speed: number?,
	side: number,
}

type Target = {
	instance: Instance,
	position: Vector3,
	radius: number,
	velocity: Vector3,
	hero: boolean,
}

local bots: { Bot } = {}
local folder: Folder
local stalls: { [string]: { Vector3 } } = {}
-- Per team the middles of its spawn pads, which heal (PadService), how near one a bot waits to heal, and how near one
-- it fights back what struck it there, and how much further the one it fights there holds it (retreat); and how far
-- past Sight the hero it fights stays its own (sighted).
local pads: { [string]: { Vector3 } } = {}
local PAD_NEAR, PAD_FIGHT, PAD_SLACK, PREY_SLACK = 3, 12, 6, 8
local made = 0
-- How many bots each team had, for the next one's name (Shared.BotNames, its "DisplayName").
local named: { [string]: number } = {}
-- Per team the heroes still to be played by its next bots.
local waiting: { [string]: { string } } = {}
-- What a hero carries through the match (his gold, level, points, ranks, items and score), which the bot that plays
-- on for a player who left takes over, and gives back to him should he come back, as League of Legends' champion
-- waits for its player (Docs/League_Reference.md).
local CARRIED = {
	"Coins",
	"Level",
	"Xp",
	"Points",
	"Kills",
	"Deaths",
	"Assists",
	"HeroDamage",
	"MasterDamage",
	"Boosts",
	"KillsSinceDeath",
	"DeathsSinceKill",
	"DeathStreak",
	"LastDeath",
}
for _, key in Config.Progress.Upgrades do
	table.insert(CARRIED, "Rank" .. key)
end
for i = 1, Config.Shop.Slots do
	table.insert(CARRIED, "Item" .. i)
	table.insert(CARRIED, "Count" .. i)
end
-- Per team the players who left, newest first, for its next bots to play on for: who, his hero, what it carried, and
-- where it stood with what share of its health (nil when it was dead).
type Heir = { userId: number, hero: string, state: { [string]: any }, at: CFrame?, health: number? }
local heirs: { [string]: { Heir } } = {}
-- Players who came back and wait for the bot playing them to be alive to take over from it; not counted yet.
local pending: { [Player]: boolean } = {}
local walls = RaycastParams.new()
walls.FilterType = Enum.RaycastFilterType.Exclude
-- Per team the middle of its Master's zone, which its wardens shoot into (Config.Wardens), and whether the other
-- team's minions stand in it now: then its wardens burn no hero. A bot keeps WARDEN_MARGIN studs out of an enemy zone
-- without them, and goes for nobody in it.
local fronts: { [string]: Vector3 } = {}
local covered: { [string]: boolean } = {}
local WARDEN_MARGIN = 6
-- A zone counts as covered till COVER_HOLD seconds after the last of those minions left it or died, so minions fighting
-- on its edge do not send the bots in and out of it every tick.
local COVER_HOLD = 1
local coveredAt: { [string]: number } = {}
-- The lanes (MinionService's "Lane" of a minion: 1 and 4 down the sides, 2 and 3 through the middle), in the order a
-- team's bots take them: each bot its own, which it clears of enemy minions and pushes on the enemy Master with its
-- own (owner, 2026-11-25).
local LANES = { 1, 4, 2, 3 }
-- What every bot does goes into the game's log (TraceService; Tools/trace.py --kind bot): marked when it changes, at
-- most once every REPORT_GAP seconds a bot, and every REPORT_EVERY seconds while it stays the same.
local REPORT_GAP, REPORT_EVERY = 0.5, 10
-- How much further out than Defend an enemy hero it defends against already may go before it lets him be, and from how
-- far it leaves him to a bot of its team nearer him (raider).
local DEFEND_SLACK, DEFEND_FAR = 15, 60
-- What a bot watches itself for (watch, "bot.odd"): going under WATCH_STEP studs in WATCH_TIME seconds while it means
-- to walk, and FLAP_COUNT changes of what it does or whom in FLAP_TIME seconds; each oddity at most every ODD_GAP.
local WATCH_TIME, WATCH_STEP = 4, 3
local FLAP_COUNT, FLAP_TIME = 6, 6
local ODD_GAP = 15
-- What a bot does standing still, as it should: never stuck then. Not going back to heal or to buy, which it walks to
-- and is watched in (it stands still for them only on its pad or by its stall, where it does not mean to walk).
local STILL = { dead = true, cards = true, wait = true, leap = true, filmOut = true, filmWait = true }

-- A minion's root is moved by the server, not by physics, so its velocity is measured from where it was a moment ago.
local seen: { [BasePart]: { at: Vector3, time: number, velocity: Vector3 } } = setmetatable({}, { __mode = "k" }) :: any
local function track(root: BasePart): Vector3
	local now = os.clock()
	local last = seen[root]
	if not last then
		seen[root] = { at = root.Position, time = now, velocity = Vector3.zero }
		return Vector3.zero
	end
	local passed = now - last.time
	if passed >= 0.1 then
		last.velocity = if passed < 1 then (root.Position - last.at) / passed else Vector3.zero
		last.at, last.time = root.Position, now
	end
	return last.velocity
end

local function alive(b: Bot): boolean
	return b.character ~= nil and b.character.Parent ~= nil and b.humanoid ~= nil and b.humanoid.Health > 0
end

-- Marks in the game's log something odd `b` does ("bot.odd": `why`, with `data`), at most once every ODD_GAP seconds
-- for each `why`, so the matches show where the bots lose their way (owner, 2026-11-29).
local function odd(b: Bot, why: string, data: { [string]: any }?)
	local now = os.clock()
	if now - (b.oddAt[why] or -math.huge) < ODD_GAP then
		return
	end
	b.oddAt[why] = now
	local root = b.root
	local mark: { [string]: any } = {
		why = why,
		hero = b.hero,
		team = b.team,
		at = if root then `{math.round(root.Position.X)},{math.round(root.Position.Z)}` else nil,
		health = if b.humanoid and b.humanoid.MaxHealth > 0
			then math.round(b.humanoid.Health / b.humanoid.MaxHealth * 100)
			else nil,
	}
	for key, value in data or {} do
		mark[key] = value
	end
	TraceService.mark("bot.odd", mark)
end

-- The enemies of `team` within `reach` studs of `from`: heroes, and the rest (minions, Masters).
local function enemiesNear(team: string, from: Vector3, reach: number): ({ Target }, { Target })
	local heroes, others = {}, {}
	for _, model in CollectionService:GetTagged("Combatant") do
		-- A vanished hero (CombatService's Vanish) is unseen.
		if not model:IsA("Model") or model:GetAttribute("Team") == team or model:GetAttribute("Hidden") then
			continue
		end
		local humanoid = model:FindFirstChildOfClass("Humanoid")
		local living = if humanoid then humanoid.Health > 0 else (model:GetAttribute("Health") or 0) > 0
		local position = model:GetPivot().Position
		if living and HeroKit.flat(position - from).Magnitude <= reach then
			local root = model:FindFirstChild("HumanoidRootPart") :: BasePart?
			local target: Target = {
				instance = model,
				position = position,
				radius = model:GetAttribute("Radius") or 1.5,
				velocity = if root then root.AssemblyLinearVelocity else Vector3.zero,
				hero = model:GetAttribute("Hero") ~= nil,
			}
			table.insert(if target.hero then heroes else others, target)
		end
	end
	local minions = Workspace:FindFirstChild("Minions")
	if minions then
		for _, root in minions:GetChildren() do
			if
				root:IsA("BasePart")
				and root:GetAttribute("Team") ~= team
				and not root:GetAttribute("Dead")
				and HeroKit.flat(root.Position - from).Magnitude <= reach
			then
				table.insert(others, {
					instance = root,
					position = root.Position,
					radius = Config.Minions.Radius,
					velocity = track(root),
					hero = false,
				})
			end
		end
	end
	return heroes, others
end

-- Whether `position` lies within WARDEN_MARGIN (or `margin`) of the zone of `b`'s enemy Master while none of `b`'s
-- minions stand in it.
local function guarded(b: Bot, position: Vector3, margin: number?): boolean
	local enemy = MatchService.enemyOf(b.team)
	local front = fronts[enemy]
	return front ~= nil
		and not covered[enemy]
		and HeroKit.flat(position - front).Magnitude <= Config.Master.Zone + (margin or WARDEN_MARGIN)
end

-- `list` without what stands in `b`'s guarded enemy zone.
local function unguarded(b: Bot, list: { Target }): { Target }
	local kept = {}
	for _, t in list do
		if not guarded(b, t.position) then
			table.insert(kept, t)
		end
	end
	return kept
end

-- Whether each team's Master's zone holds the other team's minions, or did COVER_HOLD seconds ago.
local function cover(now: number)
	local inside: { [string]: boolean } = {}
	local minions = Workspace:FindFirstChild("Minions")
	for _, root in if minions then minions:GetChildren() else {} do
		local team = root:GetAttribute("Team")
		local enemy = if typeof(team) == "string" then MatchService.enemyOf(team) else nil
		local front = enemy and fronts[enemy]
		if
			front
			and root:IsA("BasePart")
			and not root:GetAttribute("Dead")
			and HeroKit.flat(root.Position - front).Magnitude <= Config.Master.Zone
		then
			inside[enemy :: string] = true
		end
	end
	for team in fronts do
		if inside[team] then
			coveredAt[team] = now
		end
		covered[team] = now - (coveredAt[team] or -math.huge) <= COVER_HOLD
	end
end

local function nearest(list: { Target }, from: Vector3): Target?
	local best: Target? = nil
	local bestDistance = math.huge
	for _, t in list do
		local distance = HeroKit.flat(t.position - from).Magnitude
		if distance < bestDistance then
			best, bestDistance = t, distance
		end
	end
	return best
end

-- Whether nothing of the arena stands between `from` and `to`. The cast starts a little behind `from`, since it misses
-- what it starts in (a wall the hero leans on).
local function clear(from: Vector3, to: Vector3): boolean
	local offset = HeroKit.flat(to - from)
	if offset.Magnitude < 0.5 then
		return true
	end
	local back = offset.Unit * 1.5
	return Workspace:Spherecast(from - back, 1.2, offset + back, walls) == nil
end

-- The way from the middle of the zone at `front` (its dais's front) through `at` out onto the sand: from behind the
-- dais's front, straight out to the arena's middle, never on towards the wall behind the throne (owner, 2026-12-11:
-- Kraeven, on Red's dais, headed behind the throne to leave the zone and stood stuck there under the wardens).
local function outward(front: Vector3, at: Vector3): Vector3
	local wall = HeroKit.flat(front).Unit
	local out = HeroKit.flat(at - front)
	return if out.Magnitude > 0.1 and out:Dot(wall) <= 0 then out.Unit else -wall
end

-- `goal`, or where `b` stops short of it outside the enemy zone that it lies in (guarded), on that zone's edge, so a bot
-- that backs off, steps aside or goes for someone by the zone keeps out of it instead of walking in and out again.
local function outside(b: Bot, goal: Vector3): Vector3
	if not guarded(b, goal) then
		return goal
	end
	local front = fronts[MatchService.enemyOf(b.team)]
	local at = if HeroKit.flat(goal - front).Magnitude < 0.1 then (b.root :: BasePart).Position else goal
	return front + outward(front, at) * (Config.Master.Zone + WARDEN_MARGIN + 1.5)
end

-- Where `b` heads for `goal` when the straight way there runs into its guarded enemy zone: ROUND further round the
-- zone's edge, the shorter way, ROUND_OUT outside it, so it goes round the zone instead of turning back at its edge
-- every few steps (owner, 2026-11-29).
local ROUND, ROUND_OUT = math.rad(25), 3
local function around(b: Bot, goal: Vector3): Vector3
	local enemy = MatchService.enemyOf(b.team)
	local front = fronts[enemy]
	if not front or covered[enemy] then
		return goal
	end
	local from = HeroKit.flat((b.root :: BasePart).Position - front)
	local to = HeroKit.flat(goal - front)
	local way = to - from
	local along = if way.Magnitude > 0.1 then math.clamp(-from:Dot(way) / way:Dot(way), 0, 1) else 0
	local edge = Config.Master.Zone + WARDEN_MARGIN
	if (from + way * along).Magnitude > edge then
		return goal
	end
	local at = math.atan2(from.Z, from.X)
	local turn = (math.atan2(to.Z, to.X) - at + math.pi) % (2 * math.pi) - math.pi
	local angle = at + math.sign(turn) * math.min(math.abs(turn), ROUND)
	local spot = front + Vector3.new(math.cos(angle), 0, math.sin(angle)) * (edge + ROUND_OUT)
	return Vector3.new(spot.X, goal.Y, spot.Z)
end

-- Walks the bot towards `goal`, keeping out of a guarded enemy zone (outside, around): straight when nothing is in the
-- way, else along a path round the walls.
local function walkTo(b: Bot, goal: Vector3, now: number)
	goal = around(b, outside(b, goal))
	local root, humanoid = b.root :: BasePart, b.humanoid :: Humanoid
	local flatGoal = Vector3.new(goal.X, root.Position.Y, goal.Z)
	if HeroKit.flat(goal - root.Position).Magnitude < 1.5 then
		humanoid:Move(Vector3.zero)
		return
	end
	-- Stuck too when it heads for the same goal and comes no nearer, so one that slides and hops against a wall's corner
	-- takes a path round it (owner, 2026-11-29: Corvin stood two minutes against a broken pillar, walking back to heal).
	if now - b.checkAt >= STUCK_TIME then
		local moved = HeroKit.flat(root.Position - b.checkFrom).Magnitude
		local same = b.checkGoal and HeroKit.flat(b.checkGoal - goal).Magnitude < PATH_SLACK
		local nearer = HeroKit.flat(goal - b.checkFrom).Magnitude - HeroKit.flat(goal - root.Position).Magnitude
		if moved < STUCK_STEP or (same and nearer < STUCK_STEP) then
			b.detourUntil = now + DETOUR
		end
		b.checkAt, b.checkFrom, b.checkGoal = now, root.Position, goal
	end
	if now >= b.detourUntil and clear(root.Position, flatGoal) then
		b.path = {}
		humanoid:MoveTo(flatGoal)
		return
	end
	local stale = (#b.path == 0 and now - b.pathAt > PATH_RETRY)
		or not b.pathGoal
		or (b.pathGoal - goal).Magnitude > PATH_SLACK
		or now - b.pathAt > PATH_REFRESH
	if stale and not b.finding then
		b.finding = true
		b.pathGoal = goal
		b.pathAt = now
		local from = root.Position
		task.spawn(function()
			local path = PathfindingService:CreatePath({
				AgentRadius = 2,
				AgentHeight = 5,
				AgentCanJump = true,
				WaypointSpacing = 6,
			})
			local ok = pcall(function()
				path:ComputeAsync(from, goal)
			end)
			if ok and path.Status == Enum.PathStatus.Success then
				b.path = path:GetWaypoints()
				b.waypoint = math.min(2, #b.path)
			else
				-- Straight at its goal then, not along its path to where it went before.
				b.path = {}
				odd(b, "noPath", {
					to = `{math.round(goal.X)},{math.round(goal.Z)}`,
					status = if ok then path.Status.Name else "error",
				})
			end
			b.finding = false
		end)
	end
	local waypoint = b.path[b.waypoint]
	if waypoint and HeroKit.flat(waypoint.Position - root.Position).Magnitude < 3 then
		b.waypoint += 1
		waypoint = b.path[b.waypoint]
	end
	if waypoint then
		if waypoint.Action == Enum.PathWaypointAction.Jump then
			humanoid.Jump = true
		end
		humanoid:MoveTo(waypoint.Position)
	else
		humanoid:MoveTo(flatGoal)
	end
end

-- How a bot that already has its range moves round `target`, as a player strafes: it steps CIRCLE_STEP seconds round
-- him at the gap it keeps (CIRCLE_ARC studs of the round ahead at a time), now one way, now the other, then stands
-- and fights for CIRCLE_REST seconds or so; one that stands in him (the serpent's body) steps out first (owner,
-- 2026-12-11: stepping ten studs aside by turns, the bots ran to and fro, Bjorn across the serpent).
local CIRCLE_STEP, CIRCLE_REST, CIRCLE_ARC, CIRCLE_OUT = 0.7, { 0.6, 1.4 }, 8, 1.5
local function circle(b: Bot, target: Target, now: number)
	local root, humanoid = b.root :: BasePart, b.humanoid :: Humanoid
	local offset = HeroKit.flat(root.Position - target.position)
	local out = if offset.Magnitude > 0.1 then offset.Unit else -HeroKit.flat(root.CFrame.LookVector)
	if out.Magnitude < 0.1 then
		out = Vector3.zAxis
	end
	-- Never nearer than CIRCLE_OUT past his edge, and out of him well past where walkTo stops short of its goal.
	local round = math.max(offset.Magnitude, target.radius + CIRCLE_OUT)
	if offset.Magnitude < target.radius then
		walkTo(b, target.position + out * (target.radius + CIRCLE_OUT + 2), now)
		return
	end
	if now >= b.circleAt then
		b.stepping = not b.stepping
		if b.stepping then
			b.circle = if math.random() < 0.6 then -b.circle else b.circle
			b.circleAt = now + CIRCLE_STEP
		else
			b.circleAt = now + CIRCLE_REST[1] + math.random() * (CIRCLE_REST[2] - CIRCLE_REST[1])
		end
	end
	if not b.stepping then
		humanoid:Move(Vector3.zero)
		return
	end
	local turn = math.min(CIRCLE_ARC / round, math.rad(50)) * b.circle
	local spot = target.position + CFrame.Angles(0, turn, 0):VectorToWorldSpace(out) * round
	walkTo(b, Vector3.new(spot.X, root.Position.Y, spot.Z), now)
end

-- How `b` moves in its fight: `wanted`, unless it began to move otherwise less than HOLD seconds ago.
local function settle(b: Bot, wanted: string, now: number): string
	if wanted ~= b.mode and now - b.modeAt >= HOLD then
		b.mode, b.modeAt = wanted, now
	end
	return b.mode
end

-- What turns a bot to its aim and holds an ascending one up: constraints, as the server's own CFrame set on the bot
-- reached the players in steps (owner, 2026-11-01: Rowan and Jestrel moved laggy, turned to every shot ten times a
-- second), a constraint's motion as smoothly as any physics. The turn is not rigid but swift, at most TURN_SPEED
-- radians a second: rigid, it snapped to each new aim of a bot's TICK, ten jerks a second, most of all in Mavorak's
-- hang in the air turning after a foe (owner, 2026-12-12).
local TURN_SPEED, TURN_RESPONSE = 14, 60
local function constraint(root: BasePart, name: string, class: string): any
	local found = root:FindFirstChild(name)
	if found then
		return found
	end
	local at = Instance.new("Attachment")
	at.Name = name .. "At"
	at.Parent = root
	local align = Instance.new(class) :: any
	align.Name = name
	align.Mode = if class == "AlignPosition"
		then Enum.PositionAlignmentMode.OneAttachment
		else Enum.OrientationAlignmentMode.OneAttachment
	align.Attachment0 = at
	if class == "AlignOrientation" then
		align.RigidityEnabled = false
		align.MaxTorque = math.huge
		align.MaxAngularVelocity = TURN_SPEED
		align.Responsiveness = TURN_RESPONSE
	else
		align.RigidityEnabled = true
	end
	align.Enabled = false
	align.Parent = root
	return align
end

local function holder(root: BasePart): AlignPosition
	return constraint(root, "BotLift", "AlignPosition")
end

local function letGo(root: BasePart?)
	local align = root and root:FindFirstChild("BotLift") :: AlignPosition?
	if align then
		align.Enabled = false
	end
end

-- Turns the bot to `aim` and keeps it so (its humanoid no longer turning it the way it walks) till `unface`.
local function face(b: Bot, aim: Vector3)
	local root, humanoid = b.root :: BasePart, b.humanoid :: Humanoid
	local turn = constraint(root, "BotTurn", "AlignOrientation") :: AlignOrientation
	turn.CFrame = CFrame.lookAt(Vector3.zero, HeroKit.direction(root.Position, aim, root.CFrame.LookVector))
	turn.Enabled = true
	humanoid.AutoRotate = false
end

local function unface(b: Bot)
	local root, humanoid = b.root, b.humanoid
	local turn = root and root:FindFirstChild("BotTurn") :: AlignOrientation?
	if turn and turn.Enabled then
		turn.Enabled = false
	end
	if humanoid then
		humanoid.AutoRotate = true
	end
end

-- Uses `key` towards `aim`, facing it; for a leap or dash the server then carries the bot to where it lands.
local function use(b: Bot, key: string, aim: Vector3): boolean
	if not CombatService.ready(b.actor, key) then
		return false
	end
	local root = b.root :: BasePart
	face(b, aim)
	local ok, landing = CombatService.act(b.actor, key, aim)
	local kit = Config.Heroes[b.hero].Kit[key]
	if ok and b.aimFor then
		local shot = if kit.Kind == "Combo" then kit.Hits[1] else kit.Shot or kit
		b.aiming = { target = b.aimFor, speed = shot.ProjectileSpeed, side = math.random() * 2 - 1 }
	end
	if ok and (kit.Kind == "Ascend" or kit.Kind == "Rain") then
		b.move = { started = os.clock(), from = root.Position, to = root.Position, takeoff = 0, land = 0, lift = kit }
		b.path = {}
	elseif ok and landing then
		local dash = kit.Kind == "Dash"
		b.move = {
			started = os.clock(),
			from = root.Position,
			to = landing,
			takeoff = if dash then kit.Start else kit.Takeoff,
			land = if dash then kit.Move else kit.Land,
			sharp = dash,
			lift = if kit.Rise then kit else nil,
		}
		b.path = {}
	end
	return ok
end

local function reaction(): number
	return SETTINGS.Reaction.Min + math.random() * (SETTINGS.Reaction.Max - SETTINGS.Reaction.Min)
end

-- An ability the bot could use now, once it has waited its reaction time since the last.
local function maybe(b: Bot, key: string, aim: Vector3, now: number): boolean
	if now < b.calmUntil or not use(b, key, aim) then
		return false
	end
	b.calmUntil = now + reaction()
	return true
end

-- Somewhere up to Stray studs from `at`, where a leap or dash aimed at it lands.
local function stray(at: Vector3): Vector3
	local angle = math.random() * 2 * math.pi
	return at + Vector3.new(math.cos(angle), 0, math.sin(angle)) * (math.random() * SETTINGS.Stray)
end

-- How far `target` is from the bot, from edge to edge: round, and up or down past RISE studs, so a bot under an enemy on a
-- ledge goes up to him rather than swinging from below where its strikes do not reach (CombatService).
local function gapTo(root: BasePart, target: Target): number
	local rise = math.max(0, math.abs(target.position.Y - root.Position.Y) - RISE)
	local round = HeroKit.flat(target.position - root.Position).Magnitude
	return math.sqrt(round * round + rise * rise) - target.radius
end

-- `at` turned round `from` so it passes up to Miss studs beside it either way, near or far (`side` of Miss, else
-- anywhere in it): where a shot or a thrown dagger flies.
local function miss(from: Vector3, at: Vector3, side: number?): Vector3
	local distance = math.max(HeroKit.flat(at - from).Magnitude, 1)
	local turn = CFrame.Angles(0, math.atan2((side or math.random() * 2 - 1) * SETTINGS.Miss, distance), 0)
	return from + turn:VectorToWorldSpace(at - from)
end

-- Where a projectile flying `speed` studs a second, shot at `target` `gap` studs away, is aimed: ahead of him by Lead
-- of the way he walks meanwhile, and up to Miss studs beside that.
local function aimAt(from: Vector3, target: Target, gap: number, speed: number, side: number?): Vector3
	return miss(from, target.position + HeroKit.flat(target.velocity) * (gap / speed * SETTINGS.Lead), side)
end

-- Where `instance` (a hero or a Master, else a minion's root) is now, while it lives.
local function targetOf(instance: Instance): Target?
	if not instance.Parent then
		return nil
	end
	if instance:IsA("BasePart") then
		if instance:GetAttribute("Dead") then
			return nil
		end
		return {
			instance = instance,
			position = instance.Position,
			radius = Config.Minions.Radius,
			velocity = track(instance),
			hero = false,
		}
	end
	local model = instance :: Model
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	if
		model:GetAttribute("Hidden")
		or not (if humanoid then humanoid.Health > 0 else (model:GetAttribute("Health") or 0) > 0)
	then
		return nil
	end
	local root = model:FindFirstChild("HumanoidRootPart") :: BasePart?
	return {
		instance = model,
		position = model:GetPivot().Position,
		radius = model:GetAttribute("Radius") or 1.5,
		velocity = if root then root.AssemblyLinearVelocity else Vector3.zero,
		hero = model:GetAttribute("Hero") ~= nil,
	}
end

-- Keeps the bot's attack under way on its target till it strikes or lets go, as a player keeps his crosshair on him:
-- most of all an attack that takes long to let go (Mavorak's ultimate hangs three seconds), which would otherwise go
-- where its target stood when it began. It faces him meanwhile, unless a leap or dash carries it.
local function follow(b: Bot)
	local aiming, root, humanoid = b.aiming, b.root, b.humanoid
	if not aiming or not root or not humanoid or not alive(b) then
		b.aiming = nil
		unface(b)
		return
	end
	local target = targetOf(aiming.target)
	local aim = if target
		then (if aiming.speed
			then aimAt(root.Position, target, gapTo(root, target), aiming.speed, aiming.side)
			else target.position)
		else nil
	if not aim or not CombatService.aim(b.actor, aim) then
		b.aiming = nil
		unface(b)
		return
	end
	if b.move and not b.move.lift then
		return
	end
	face(b, aim)
end

-- Whether `key` of the kit flies at its target: a throw, a sniper's bullet, or a flurry whose lightning does.
local function ranged(ability: any): boolean
	return ability.Kind == "Throw" or ability.Kind == "Snipe" or (ability.Kind == "Flurry" and ability.Zap == true)
end

-- Uses `key` of a close fighter's kit on `target` `gap` studs away when it reaches him, after its kind: a throw or a
-- flurry's lightning flies at him (leading him) when no wall is between, a leap lands by him, a flurry sweeps where he
-- stands and a strike falls there.
local function strike(b: Bot, key: string, target: Target, gap: number, now: number): boolean
	local root = b.root :: BasePart
	local ability = Config.Heroes[b.hero].Kit[key]
	if not ability then
		return false
	end
	if ranged(ability) then
		if gap > ability.Range - 4 or not clear(HeroKit.muzzle(root.Position), target.position) then
			return false
		end
		local aim = if ability.ProjectileSpeed
			then aimAt(root.Position, target, gap, ability.ProjectileSpeed)
			else target.position
		return maybe(b, key, aim, now)
	elseif ability.Kind == "Leap" then
		return gap >= 5 and gap <= ability.Range - 2 and maybe(b, key, stray(target.position), now)
	elseif ability.Kind == "Dash" then
		-- A charge (Korrund's E) runs through him, so it aims at where he stands.
		return gap >= 4 and gap <= ability.Range - 4 and maybe(b, key, target.position, now)
	elseif ability.Kind == "Flurry" then
		return gap <= ability.Range - 1 and maybe(b, key, target.position, now)
	elseif ability.Kind == "Strike" or ability.Kind == "Rain" then
		return gap <= ability.Range - 2 and maybe(b, key, target.position, now)
	elseif ability.Kind == "Fury" then
		-- A fury (Bjorn's R) speeds him up for the fight beside him.
		return gap <= ability.Range and maybe(b, key, target.position, now)
	end
	return false
end

-- A fighter up close (Shadowren, Mortael, Brontar): his abilities on heroes as each reaches (strike), the dash to
-- close in, the combo in reach; on minions his ultimate into a crowd and what flies at them from afar.
local function brawl(b: Bot, target: Target, others: { Target }, now: number)
	local root = b.root :: BasePart
	local kit = Config.Heroes[b.hero].Kit
	local gap = gapTo(root, target)
	local used = false
	-- The serpent it fights as a hero, with its whole kit.
	if target.hero or target.instance:GetAttribute("Beast") then
		used = strike(b, "R", target, gap, now)
			or strike(b, "M2", target, gap, now)
			or strike(b, "E", target, gap, now)
			or (
				kit.Dash.Range
				and gap >= 7
				and gap <= kit.Dash.Range - 2
				and maybe(b, "Dash", stray(target.position), now)
			)
	else
		local reach = kit.R.Radius or kit.R.Range
		local crowd = 0
		for _, other in others do
			if HeroKit.flat(other.position - target.position).Magnitude <= reach then
				crowd += 1
			end
		end
		used = (crowd >= 3 and strike(b, "R", target, gap, now))
			or (gap > 6 and ranged(kit.E) and strike(b, "E", target, gap, now))
	end
	if not used and gap <= kit.M1.Hits[1].Range - 0.5 and now >= b.swingAt and use(b, "M1", target.position) then
		b.swingAt = now + math.random() * SETTINGS.Rest
	end
	-- Each way it moves holds till the gap is clearly past where the other begins (SLACK), so a bot on the line does not
	-- turn between them every tick.
	local wanted = if gap > (if b.mode == "circle" then 3 + SLACK else 3) then "walk" else "circle"
	if settle(b, wanted, now) == "walk" then
		walkTo(b, target.position, now)
	else
		circle(b, target, now)
	end
end

-- A fighter from afar (Rowan or Mavorak, whose combos shoot), who keeps his distance (Config.Bots): he hops away from
-- a hero who comes within Flee, looses his ultimate, his heavy shot (or slams a hero beside him) and his volley at
-- heroes in reach, the ultimate also into a crowd, and his shots at anything in reach; he walks up while out of reach
-- or behind a wall, and backs off from a hero within Keep.
local function shoot(b: Bot, target: Target, others: { Target }, now: number)
	local root = b.root :: BasePart
	local kit = Config.Heroes[b.hero].Kit
	local shot = kit.M1.Hits[1]
	local offset = HeroKit.flat(target.position - root.Position)
	local gap = gapTo(root, target)
	-- Seen from where its shots leave, as they fly: from its root a spawn pad (2.2 high) stood in the way, so it walked
	-- up and backed off by turns without a shot (owner, 2026-11-29).
	local open = clear(HeroKit.muzzle(root.Position), target.position)
	local away = if offset.Magnitude > 0.1 then -offset.Unit else -root.CFrame.LookVector
	local used = false
	-- The serpent it fights as a hero, with its whole kit, and keeps as far from.
	local big = target.hero or target.instance:GetAttribute("Beast") ~= nil
	if big then
		-- A vanishing trick (Kind "Vanish") goes nowhere: it only hides him from the hero who came too close.
		used = (gap <= SETTINGS.Flee and maybe(b, "Dash", root.Position + away * (kit.Dash.Range or 0), now))
			-- A rain of beams (Kind "Rain") falls where he stands, no shot that needs leading.
			or (open and gap <= kit.R.Range * SETTINGS.Fan and maybe(
				b,
				"R",
				if kit.R.ProjectileSpeed
					then aimAt(root.Position, target, gap, kit.R.ProjectileSpeed)
					else target.position,
				now
			))
			or (kit.M2.Slam and gap <= kit.M2.SlamRadius - 2 and maybe(b, "M2", target.position, now))
			-- A ring of blows round him with no slam (Astryn's circling globe) strikes him once he is in it.
			or (not kit.M2.Slam and not kit.M2.ProjectileSpeed and gap <= kit.M2.Range - 2 and maybe(
				b,
				"M2",
				target.position,
				now
			))
			or (kit.M2.ProjectileSpeed and open and gap <= kit.M2.Range - 4 and maybe(
				b,
				"M2",
				aimAt(root.Position, target, gap, kit.M2.ProjectileSpeed),
				now
			))
			-- A laser beam (a Flurry's Beam) is held on him, no shot that needs leading.
			or (
				open
				and gap <= kit.E.Range - 4
				and maybe(
					b,
					"E",
					if kit.E.ProjectileSpeed
						then aimAt(root.Position, target, gap, kit.E.ProjectileSpeed)
						else target.position,
					now
				)
			)
	else
		local crowd = 0
		for _, other in others do
			if HeroKit.flat(other.position - target.position).Magnitude <= SETTINGS.Crowd then
				crowd += 1
			end
		end
		-- A sniper's one bullet is kept for heroes.
		used = open
			and crowd >= 3
			and kit.R.Kind ~= "Snipe"
			and gap <= kit.R.Range * SETTINGS.Fan
			and maybe(b, "R", target.position, now)
	end
	local aim = aimAt(root.Position, target, gap, shot.ProjectileSpeed)
	if not used and open and gap <= shot.Range - 0.5 and now >= b.swingAt and use(b, "M1", aim) then
		b.swingAt = now + math.random() * SETTINGS.Rest
	end
	local wanted = if not open or gap > shot.Range - 4 - (if b.mode == "walk" then SLACK else 0)
		then "walk"
		elseif big and gap < SETTINGS.Keep + (if b.mode == "back" then SLACK else 0) then "back"
		else "circle"
	local mode = settle(b, wanted, now)
	if mode == "walk" then
		walkTo(b, target.position, now)
	elseif mode == "back" then
		walkTo(b, root.Position + away * 8, now)
	else
		circle(b, target, now)
	end
end

local function fight(b: Bot, target: Target, others: { Target }, now: number)
	if Config.Heroes[b.hero].Kit.M1.Hits[1].ProjectileSpeed then
		shoot(b, target, others, now)
	else
		brawl(b, target, others, now)
	end
end

-- Where `lane` passes the arena's middle line: down a side through the gate, else beside the plateau.
local function laneGate(lane: number): Vector3
	local side = if lane <= 2 then 1 else -1
	local across = if lane == 1 or lane == 4 then Config.Minions.LaneRadius else Config.Minions.Middle.Around
	return Vector3.new(side * across, 0, 0)
end

-- The nearest enemy minion of `enemies` to `from`, on `lane` if one is given; nil when there is none.
local function minionOf(enemies: { Target }, from: Vector3, lane: number?): Target?
	local minions = {}
	for _, t in enemies do
		if t.instance:IsA("BasePart") and (lane == nil or t.instance:GetAttribute("Lane") == lane) then
			table.insert(minions, t)
		end
	end
	return nearest(minions, from)
end

-- Walks the bot, with nothing to fight, to the edge of the enemy Master's zone where its lane comes in, to wait there
-- for its minions.
local function advance(b: Bot, now: number)
	local gate = laneGate(b.lane)
	local front = fronts[MatchService.enemyOf(b.team)]
	if not front then
		walkTo(b, gate, now)
		return
	end
	local out = HeroKit.flat(gate - front)
	walkTo(b, front + out.Unit * (Config.Master.Zone + WARDEN_MARGIN + 4), now)
end

-- `heroes` within Sight of `from`, and `prey` (the hero it fights) PREY_SLACK past it, so one on Sight's edge does not
-- turn it between him and its minions every tick (owner, 2026-12-11: the bots went to and fro).
local function sighted(heroes: { Target }, from: Vector3, prey: Instance?): { Target }
	local near = {}
	for _, hero in heroes do
		local reach = SETTINGS.Sight + (if prey ~= nil and hero.instance == prey then PREY_SLACK else 0)
		if HeroKit.flat(hero.position - from).Magnitude <= reach then
			table.insert(near, hero)
		end
	end
	return near
end

-- The nearest enemy minion of `enemies` within Clear studs of `from`, so its own minions get through; nil when none is.
local function clearing(enemies: { Target }, from: Vector3): Target?
	local minions = {}
	for _, t in enemies do
		if t.instance:IsA("BasePart") and HeroKit.flat(t.position - from).Magnitude <= SETTINGS.Clear then
			table.insert(minions, t)
		end
	end
	return nearest(minions, from)
end

-- Where `b` walks with its lane's minions on the enemy Master while it has over Chance of its health (Config.Bots),
-- Escort studs behind the one of them nearest him; nil when its lane has none of them alive.
local function push(b: Bot): Vector3?
	local humanoid = b.humanoid :: Humanoid
	local front = fronts[MatchService.enemyOf(b.team)]
	if not front or humanoid.Health < SETTINGS.Chance * humanoid.MaxHealth then
		return nil
	end
	local lead: Vector3? = nil
	local leadGap = math.huge
	local minions = Workspace:FindFirstChild("Minions")
	for _, root in if minions then minions:GetChildren() else {} do
		if
			root:IsA("BasePart")
			and root:GetAttribute("Team") == b.team
			and root:GetAttribute("Lane") == b.lane
			and not root:GetAttribute("Dead")
		then
			local gap = HeroKit.flat(root.Position - front).Magnitude
			if gap < leadGap then
				lead, leadGap = root.Position, gap
			end
		end
	end
	if not lead then
		return nil
	end
	local ahead = HeroKit.flat(front - lead)
	return if ahead.Magnitude > 0.1 then lead - ahead.Unit * SETTINGS.Escort else lead
end

-- The enemy hero `b` fights, while he is in `heroes` within Sight of it: once it fights one it picks no other till he
-- dies, vanishes or gets away (owner, 2026-11-25), unless he has not hurt it in Answer seconds while another of them
-- has: then it turns on the one who hurt it last (owner, 2026-11-25). Nil when it fights none.
local function engaged(b: Bot, heroes: { Target }, now: number): Target?
	local current: Target? = nil
	local currentAt = -math.huge
	local answer: Target? = nil
	local answerAt = now - SETTINGS.Answer
	for _, hero in sighted(heroes, (b.root :: BasePart).Position, b.prey) do
		local owner = Actors.owner(hero.instance :: Model)
		local at = owner and ProgressService.hurtBy(b.character :: Model, owner) or -math.huge
		if hero.instance == b.prey then
			current, currentAt = hero, at
		end
		if at >= answerAt then
			answer, answerAt = hero, at
		end
	end
	if current and currentAt >= now - SETTINGS.Answer then
		return current
	end
	return answer or current
end

-- Whether `b` and the enemy hero `hero` fight: he or it struck the other in the last Busy seconds.
local function busy(b: Bot, hero: Target, now: number): boolean
	local owner = Actors.owner(hero.instance :: Model)
	local by = owner and ProgressService.hurtBy(b.character :: Model, owner)
	local on = ProgressService.hurtBy(hero.instance :: Model, b.actor)
	return math.max(by or -math.huge, on or -math.huge) >= now - SETTINGS.Busy
end

-- The enemy hero of `heroes` within Sight `b` fights (busy), the one it fought already first; nil when none.
local function fighting(b: Bot, heroes: { Target }, now: number): Target?
	local fought = engaged(b, heroes, now)
	if fought and busy(b, fought, now) then
		return fought
	end
	for _, hero in sighted(heroes, (b.root :: BasePart).Position, b.prey) do
		if busy(b, hero, now) then
			return hero
		end
	end
	return nil
end

-- Whether `b`, DEFEND_FAR or more from the enemy `hero` at its own Master, leaves him to a bot of its team nearer him.
local function leftToOthers(b: Bot, hero: Target, from: Vector3): boolean
	local gap = HeroKit.flat(hero.position - from).Magnitude
	if gap < DEFEND_FAR then
		return false
	end
	for _, other in bots do
		if
			other ~= b
			and other.team == b.team
			and alive(other)
			and HeroKit.flat(hero.position - (other.root :: BasePart).Position).Magnitude < gap
		then
			return true
		end
	end
	return false
end

-- The enemy hero at `b`'s own Master, within Defend studs of his zone, nearest to `b`; the one it defends against
-- already till he is DEFEND_SLACK studs further out (owner, 2026-11-29: one on the edge turned it between him and a
-- minion by it every tick), and none it leaves to a bot of its team nearer him (leftToOthers). Nil when none is.
local function raider(b: Bot, heroes: { Target }): Target?
	local own = fronts[b.team]
	if not own then
		return nil
	end
	local from = (b.root :: BasePart).Position
	local raiders = {}
	for _, hero in heroes do
		local reach = Config.Master.Zone + SETTINGS.Defend + (if hero.instance == b.defending then DEFEND_SLACK else 0)
		if HeroKit.flat(hero.position - own).Magnitude <= reach and not leftToOthers(b, hero, from) then
			table.insert(raiders, hero)
		end
	end
	local found = nearest(raiders, from)
	b.defending = if found then found.instance else nil
	return found
end

-- The enemy Master, when `b` is within Siege studs of his zone's middle and its minions stand in that zone
-- (`enemies` holds only what its wardens would not burn it for, `unguarded`); else nil.
local function siege(b: Bot, enemies: { Target }): Target?
	local front = fronts[MatchService.enemyOf(b.team)]
	if not front or HeroKit.flat((b.root :: BasePart).Position - front).Magnitude > SETTINGS.Siege then
		return nil
	end
	for _, t in enemies do
		if t.instance:GetAttribute("Master") then
			return t
		end
	end
	return nil
end

-- Whether a living player's hero of `team` stands within Taken studs of `hero`.
local function playerNear(team: string, hero: Target): boolean
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if
			character
			and humanoid
			and humanoid.Health > 0
			and character:GetAttribute("Team") == team
			and HeroKit.flat(character:GetPivot().Position - hero.position).Magnitude <= SETTINGS.Taken
		then
			return true
		end
	end
	return false
end

-- Whether `b` is in the film mode's opening: in a match the film mode is on in from the start (server FilmService's
-- "FilmCast"), the fight's first Config.Film.Duel seconds, each bot down its own lane and fighting there no enemy bot but
-- the one of that lane, so the opening has a fight of one against one on every lane, two of them through the middle
-- (owner, 2026-12-10).
local fightSince: number? = nil
-- How far its Master comes down before his siege begins (think), how near him his own team fights his foes, and how far
-- before him it stands with none there (not at him, where it found no way: owner, 2026-12-11).
local SIEGE_DOWN, SIEGE_GUARD, SIEGE_BY = 4, 40, 7
-- The team whose Master's siege has begun (think).
local siegeOpen: string? = nil
local function duelling(): boolean
	if Workspace:GetAttribute("FilmCast") ~= true then
		return false
	end
	fightSince = fightSince or os.clock()
	return os.clock() - (fightSince :: number) <= Config.Film.Duel
end

-- Of `heroes`, those `b` may fight from `from`: in the film mode's opening (duelling) only the enemy bot of its lane
-- and the players, once within Sight, so it goes down its lane first; with that bot down, all, so it fights on by the
-- others rather than stand waiting for him (owner, 2026-12-10).
local function rivals(b: Bot, heroes: { Target }, from: Vector3): { Target }
	if not duelling() then
		return heroes
	end
	local rivalUp = false
	for _, other in bots do
		if other.team ~= b.team and other.lane == b.lane and alive(other) then
			rivalUp = true
			break
		end
	end
	if not rivalUp then
		return heroes
	end
	local kept = {}
	for _, hero in heroes do
		local rival = HeroKit.flat(hero.position - from).Magnitude <= SETTINGS.Sight + PREY_SLACK
		for _, other in bots do
			if rival and other.character == hero.instance then
				rival = other.lane == b.lane
				break
			end
		end
		if rival then
			table.insert(kept, hero)
		end
	end
	return kept
end

-- The enemy hero `b` goes after, of `heroes` (Config.Bots): the one it chose while nobody else of its team fights him
-- too or no free one is left, else the nearest free one, else the nearest to help; in a training match only one within
-- Hunt studs.
local function choosePrey(b: Bot, heroes: { Target }): Target?
	local root = b.root :: BasePart
	if SETTINGS.Hunt then
		local near = {}
		for _, hero in heroes do
			if HeroKit.flat(hero.position - root.Position).Magnitude <= SETTINGS.Hunt then
				table.insert(near, hero)
			end
		end
		heroes = near
	end
	local free = {}
	local current: Target? = nil
	for _, hero in heroes do
		if hero.instance == b.prey then
			current = hero
		end
		local taken = playerNear(b.team, hero)
		for _, other in bots do
			if taken then
				break
			end
			taken = other ~= b and other.team == b.team and other.prey == hero.instance and alive(other)
		end
		if not taken then
			table.insert(free, hero)
		end
	end
	local choice = if current and (#free == 0 or table.find(free, current))
		then current
		else nearest(free, root.Position) or nearest(heroes, root.Position)
	b.prey = if choice then choice.instance else nil
	return choice
end

-- Spends the bot's points: the ultimate when it may, else the lower of its other ranks.
local function spend(b: Bot)
	while (b.actor:GetAttribute("Points") or 0) > 0 do
		local order = { "R", "M2", "E" }
		if Leveling.rank(b.actor :: any, "E") < Leveling.rank(b.actor :: any, "M2") then
			order = { "R", "E", "M2" }
		end
		local raised = false
		for _, key in order do
			if ProgressService.raise(b.actor, key) then
				raised = true
				break
			end
		end
		if not raised then
			break
		end
	end
end

-- The parts of `id` the bot lacks, at every depth, with the ones it holds (`pool`) taken out as they are counted.
local function missingParts(id: string, pool: { string }, out: { string })
	for _, part in Config.Items[id].From or {} do
		local found = table.find(pool, part)
		if found then
			table.remove(pool, found)
		else
			table.insert(out, part)
			missingParts(part, pool, out)
		end
	end
end

-- Whether the bots shop in this match's mode (Config.Bots.Buys).
local function buys(): boolean
	return SETTINGS.Buys[MatchSetup.mode()] == true
end

-- At the armory the bot buys the next item of its hero's build (Config.Bots.Builds, else the one the armory
-- recommends him), or while that is too dear the dearest part of it it can afford; an item it cannot carry is passed
-- over.
local function shop(b: Bot)
	if not ShopService.atShop(b.actor) then
		return
	end
	-- Potions again once it has fewer than Potions, before the rest of its build.
	if Items.count(b.actor, "HealthPotion") < SETTINGS.Potions and Items.check(b.actor, "HealthPotion") then
		ShopService.buy(b.actor, "HealthPotion")
		return
	end
	local step = b.actor:GetAttribute("BuildStep") or 1
	local id = (SETTINGS.Builds[b.hero] or Items.build(b.hero, nil))[step]
	if not id then
		return
	end
	local ok, why = Items.check(b.actor, id)
	if ok then
		ShopService.buy(b.actor, id)
		b.actor:SetAttribute("BuildStep", step + 1)
		return
	elseif why ~= "Not enough coins" then
		b.actor:SetAttribute("BuildStep", step + 1)
		return
	end
	local pool = {}
	for _, slot in Items.bag(b.actor) do
		table.insert(pool, slot.id)
	end
	local parts = {}
	missingParts(id, pool, parts)
	table.sort(parts, function(x, y)
		return Config.Items[x].Cost > Config.Items[y].Cost
	end)
	for _, part in parts do
		if Items.check(b.actor, part) then
			ShopService.buy(b.actor, part)
			return
		end
	end
end

-- Whether `b` can buy something worth a trip to its armory: the next item of its build, or a potion when it has none.
local function wantsShop(b: Bot): boolean
	if Items.count(b.actor, "HealthPotion") == 0 and Items.check(b.actor, "HealthPotion") then
		return true
	end
	local step = b.actor:GetAttribute("BuildStep") or 1
	local id = (SETTINGS.Builds[b.hero] or Items.build(b.hero, nil))[step]
	return id ~= nil and id ~= "HealthPotion" and (Items.check(b.actor, id))
end

-- A bot drinks a potion when it is low and none is healing it.
local function drink(b: Bot)
	local humanoid = b.humanoid :: Humanoid
	local ends = b.actor:GetAttribute("PotionUntil") or 0
	if
		humanoid.Health < humanoid.MaxHealth * SETTINGS.PotionAt
		and ends <= Workspace:GetServerTimeNow()
		and Items.count(b.actor, "HealthPotion") > 0
	then
		ShopService.drink(b.actor)
	end
end

-- The nearest of the bot's team's armory stalls.
local function nearestStall(b: Bot, from: Vector3): Vector3?
	local best, bestGap = nil, math.huge
	for _, spot in stalls[b.team] or {} do
		local gap = HeroKit.flat(spot - from).Magnitude
		if gap < bestGap then
			best, bestGap = spot, gap
		end
	end
	return best
end

-- Sends `b` back to heal under Retreat of its health, till Healed (Config.Bots): by its armory stall first when it has
-- fewer than Potions potions and can buy one, then to its nearest spawn pad, where it waits. Never out of a fight with a
-- hero (one it may fight that it fights, as think has it, or one hurt it in the last Config.Pads.CombatPause seconds):
-- there it fights on and drinks its potions. On the pad it fights back whatever hurt it in the last CombatPause
-- seconds, a minion too, since the pad does not heal it till then. Whether it went back this tick, and what it fights by
-- its pad instead.
local function retreat(b: Bot, root: BasePart, now: number): (boolean, Target?)
	local humanoid = b.humanoid :: Humanoid
	if humanoid.Health < SETTINGS.Retreat * humanoid.MaxHealth then
		b.healing = true
	elseif humanoid.Health >= SETTINGS.Healed * humanoid.MaxHealth then
		b.healing = false
	end
	if not b.healing then
		return false
	end
	local hurt = ProgressService.heroHurtAt(humanoid.Parent :: Model)
	if hurt and os.clock() - hurt < Config.Pads.CombatPause then
		return false
	end
	-- Held by the fight with a hero think would go on with (fighting), not by any hero near, so the two agree (owner,
	-- 2026-12-11: another lane's hero near, or one it did not fight by the serpent, kept it from going back while think
	-- sent it elsewhere, back and forth).
	local heroes = enemiesNear(b.team, root.Position, SETTINGS.Sight + PREY_SLACK)
	if fighting(b, unguarded(b, rivals(b, heroes, root.Position)), now) then
		return false
	end
	local goal: Vector3? = nil
	if
		buys()
		and Items.count(b.actor, "HealthPotion") < SETTINGS.Potions
		and Items.check(b.actor, "HealthPotion")
		and not ShopService.atShop(b.actor)
	then
		goal = nearestStall(b, root.Position)
	end
	if not goal then
		local best, bestGap = nil, math.huge
		for _, pad in pads[b.team] or {} do
			local gap = HeroKit.flat(pad - root.Position).Magnitude
			if gap < bestGap then
				best, bestGap = pad, gap
			end
		end
		if not best then
			return false
		end
		-- By its pad it fights the nearest enemy within PAD_FIGHT of it, or within Sight once struck, till that is
		-- gone, so it does not step on and off its pad (owner, 2026-11-29: bots stumbled right before their pad); the
		-- one it fights there holds it PAD_SLACK further, from its pad and from it (owner, 2026-12-11: stepping out to
		-- one on that edge took it past it, and back to its pad, to and fro).
		local fought = b.aimFor
		local slack = if fought then PAD_SLACK else 0
		if bestGap <= PAD_FIGHT + slack then
			local struck = ProgressService.hurtAt(humanoid.Parent :: Model)
			local reach = if struck and os.clock() - struck < Config.Pads.CombatPause then SETTINGS.Sight else PAD_FIGHT
			local _, near = enemiesNear(b.team, root.Position, reach + slack)
			local foe, fresh = nil, {}
			for _, t in near do
				if t.instance == fought then
					foe = t
				elseif HeroKit.flat(t.position - root.Position).Magnitude <= reach then
					table.insert(fresh, t)
				end
			end
			if not foe and bestGap <= PAD_FIGHT then
				foe = nearest(fresh, root.Position)
			end
			if foe then
				return false, foe
			end
		end
		if bestGap <= PAD_NEAR then
			b.aimFor = nil
			humanoid:Move(Vector3.zero)
			return true
		end
		goal = best
	end
	b.aimFor = nil
	walkTo(b, goal :: Vector3, now)
	return true
end

-- What the bot does this tick, for the log (report), and what it fights, if anything.
local function think(b: Bot, now: number): (string, Target?)
	-- Under the match's cards, before the buy phase, the bots wait on their pads like everyone (HeroService.release).
	if Workspace:GetAttribute("Phase") == "Waiting" then
		return "cards", nil
	end
	-- Once a Master fell the match is over: the bots stand where they are (owner, 2026-12-11: they fought on after it).
	if Workspace:GetAttribute("Phase") == "Ended" then
		b.prey, b.aimFor = nil, nil
		if b.humanoid then
			b.humanoid:Move(Vector3.zero)
		end
		return "ended", nil
	end
	if not alive(b) then
		b.prey = nil
		if buys() then
			shop(b)
		end
		return "dead", nil
	end
	if b.move then
		return "leap", nil
	end
	-- The film mode's siege (BotService.siege): both teams wait where they stand till its Master first came down
	-- SIEGE_DOWN studs past his dais's front onto the sand, before the camera shows them (Film's siege; owner,
	-- 2026-12-11: running up to him, they fought him by his throne, and fighting each other meanwhile they drew the
	-- fight up onto his dais). Then his foes all go for him, and his own team guards him: it fights the foes within
	-- SIEGE_GUARD studs of him, their heroes first, each the one it fights till he is gone (owner, 2026-12-11: a big
	-- fight of the whole team on him, his own defending him, not two heroes felling him alone; turning to whoever was
	-- nearest, they changed foes every second).
	local sieged = Workspace:GetAttribute("FilmSiege")
	local body = b.humanoid :: Humanoid
	if not sieged then
		siegeOpen = nil
	else
		local masters = Workspace:FindFirstChild("Masters")
		local master = masters and masters:FindFirstChild(sieged .. "Master") :: Model?
		local front = fronts[sieged]
		local at = master and master:GetPivot().Position
		if at and front and HeroKit.flat(at - front):Dot(-front.Unit) >= SIEGE_DOWN then
			siegeOpen = sieged
		end
		if not at or not front or siegeOpen ~= sieged then
			b.prey, b.aimFor = nil, nil
			body:Move(Vector3.zero)
			return "filmWait", nil
		end
		local from = (b.root :: BasePart).Position
		if sieged == b.team then
			local heroes, near = enemiesNear(b.team, at, SIEGE_GUARD)
			local minions = {}
			for _, t in near do
				if t.instance:IsA("BasePart") then
					table.insert(minions, t)
				end
			end
			local foe = fighting(b, heroes, now)
			for _, t in if foe then {} else heroes do
				if t.instance == b.prey then
					foe = t
				end
			end
			foe = foe or nearest(heroes, from)
			for _, t in if foe then {} else minions do
				if t.instance == b.aimFor then
					foe = t
				end
			end
			foe = foe or nearest(minions, from)
			b.prey = if foe and foe.hero then foe.instance else nil
			b.aimFor = if foe then foe.instance else nil
			if foe then
				fight(b, foe, minions, now)
			else
				walkTo(b, at - HeroKit.flat(front).Unit * SIEGE_BY, now)
			end
			return "filmGuard", foe
		end
		local _, others = enemiesNear(b.team, from, math.huge)
		for _, t in others do
			if t.instance == master then
				b.prey, b.aimFor = nil, t.instance
				fight(b, t, others, now)
				return "filmSiege", t
			end
		end
	end
	spend(b)
	if buys() then
		shop(b)
		drink(b)
	end
	local root = b.root :: BasePart
	-- In the buy phase a bot that buys walks to its armory stall and shops there; the others wait on their pad.
	if not MatchService.fighting() then
		local stall = buys() and nearestStall(b, root.Position)
		if stall and not ShopService.atShop(b.actor) then
			walkTo(b, stall, now)
		else
			(b.humanoid :: Humanoid):Move(Vector3.zero)
		end
		return "buy", nil
	end
	-- Out of an enemy zone its wardens would shoot it in, before anything else.
	local enemyFront = fronts[MatchService.enemyOf(b.team)]
	if enemyFront and guarded(b, root.Position) then
		b.aimFor = nil
		walkTo(b, enemyFront + outward(enemyFront, root.Position) * (Config.Master.Zone + WARDEN_MARGIN + 4), now)
		return "leaveZone", nil
	end
	local back, padFoe = retreat(b, root, now)
	if back then
		return "heal", nil
	end
	-- Out of a fight with a hero, over to its armory stall nearby when it has something to buy there (Config.Bots);
	-- not while it goes back to heal, which sends it there itself for potions (owner, 2026-11-29: struck by its pad, it
	-- went off to buy an item and back to the pad, again and again). It sets off with no enemy hero within PREY_SLACK past
	-- Sight, and goes on till one comes within Sight (owner, 2026-12-11: one on Sight's edge turned it between the stall
	-- and the serpent, to and fro).
	local stall = buys() and nearestStall(b, root.Position)
	local quiet = SETTINGS.Sight + (if b.shopping then 0 else PREY_SLACK)
	b.shopping = false
	if
		stall
		and not b.healing
		and HeroKit.flat(stall - root.Position).Magnitude <= SETTINGS.ShopTrip
		and not ShopService.atShop(b.actor)
		and #(enemiesNear(b.team, root.Position, quiet)) == 0
		and wantsShop(b)
	then
		b.aimFor, b.shopping = nil, true
		walkTo(b, stall, now)
		return "shop", nil
	end
	local all, enemies = enemiesNear(b.team, root.Position, math.huge)
	all = rivals(b, all, root.Position)
	local heroes = unguarded(b, all)
	enemies = unguarded(b, enemies)
	-- The hero it fights stays its own on the zone's edge till he is in the zone itself, so one who walks along the
	-- edge does not come and go every tick; it fights him from outside (walkTo).
	for _, hero in all do
		if hero.instance == b.prey and not table.find(heroes, hero) and not guarded(b, hero.position, 0) then
			table.insert(heroes, hero)
		end
	end
	local others = {}
	for _, t in enemies do
		if HeroKit.flat(t.position - root.Position).Magnitude <= SETTINGS.Sight then
			table.insert(others, t)
		end
	end
	local doing = "hero"
	-- The enemy's serpent, let loose at its Master, before anything else, wherever it is (owner, 2026-11-27).
	local target = nil
	local serpent = nil
	for _, t in enemies do
		if t.instance:GetAttribute("Beast") then
			if t.instance:GetAttribute("Released") then
				target = t
				doing = "serpent"
			else
				serpent = t
			end
		end
	end
	-- Out of a fight with an enemy hero, the serpent itself before all else; its key is left to the players
	-- (Config.Bots).
	local urgent = target ~= nil
	if not target then
		target = fighting(b, heroes, now) or raider(b, heroes)
		urgent = target ~= nil
		if not target and serpent then
			target = serpent
			doing = "beast"
		end
	end
	target = target or engaged(b, heroes, now) or raider(b, heroes)
	if not target and padFoe then
		target = padFoe
		doing = "pad"
		urgent = true
	end
	if doing == "serpent" or doing == "beast" then
		b.prey = nil
	elseif target then
		b.prey = target.instance
	elseif not nearest(sighted(heroes, root.Position, b.prey), root.Position) then
		-- With no enemy hero near, its lane (owner, 2026-11-25): the enemy Master once its minions stand at him, the
		-- enemy minions close to it, then those anywhere on its lane; then on with its lane's minions; then the
		-- enemy minions of another lane, before an enemy hero further off.
		target = siege(b, enemies)
		doing = "siege"
		if not target then
			target = clearing(enemies, root.Position) or minionOf(enemies, root.Position, b.lane)
			doing = "clear"
		end
		local escort = if target then nil else push(b)
		if escort then
			b.aimFor = nil
			walkTo(b, escort, now)
			return "push", nil
		end
		if not target and not duelling() then
			target = minionOf(enemies, root.Position)
			doing = "help"
		end
	end
	if not target then
		target = choosePrey(b, heroes)
		doing = "hero"
	end
	if not target then
		target = nearest(others, root.Position)
		doing = "near"
	end
	-- What it goes for, unless it must (a hero it fights, one at its own Master, the serpent let loose, a foe by its
	-- pad), it keeps COMMIT seconds before it changes to anything else, while that lives where it may go for it (owner,
	-- 2026-12-11: between a hero on the edge of its sight and its lane's minions it changed every tick, to and fro).
	if target and not urgent and b.goingFor and target.instance ~= b.goingFor and now < b.goingUntil then
		local kept = targetOf(b.goingFor)
		local allowed = kept ~= nil and not guarded(b, kept.position)
		if kept and kept.hero then
			allowed = false
			for _, hero in heroes do
				allowed = allowed or hero.instance == kept.instance
			end
		end
		if kept and allowed then
			target, doing = kept, b.goingDoing
			b.prey = if kept.hero then kept.instance else nil
		end
	end
	if target and target.instance ~= b.goingFor then
		b.goingFor, b.goingDoing, b.goingUntil = target.instance, doing, now + COMMIT
	end
	b.aimFor = if target then target.instance else nil
	-- A hero it turns on gets a moment before the first ability, as a person needs to see him coming.
	if target and target.hero and target.instance ~= b.focus then
		b.calmUntil = math.max(b.calmUntil, now + reaction())
	end
	b.focus = if target and target.hero then target.instance else b.focus
	if target then
		fight(b, target, others, now)
		return doing, target
	end
	advance(b, now)
	return "wait", nil
end

-- How the log names `target`.
local function nameOf(target: Target?): string
	return if not target
		then "-"
		elseif target.instance:IsA("BasePart") then `minion{target.instance:GetAttribute("Lane") or ""}`
		elseif target.instance:GetAttribute("Master") then "Master"
		else target.instance.Name
end

-- Marks in the game's log what `b` does (`doing`, on `target`), when it changed or REPORT_EVERY seconds went by.
local function report(b: Bot, doing: string, target: Target?, now: number)
	local root = b.root
	local name = nameOf(target)
	local mode = if target
		then b.mode .. (if b.mode == "circle" then (if b.circle > 0 then "R" else "L") else "")
		else ""
	local key = `{doing}|{name}|{mode}`
	if key ~= b.reportKey then
		b.changes += 1
	end
	if (key == b.reportKey and now - b.reportedAt < REPORT_EVERY) or now - b.reportedAt < REPORT_GAP then
		return
	end
	local front = fronts[MatchService.enemyOf(b.team)]
	local humanoid = b.humanoid
	TraceService.mark("bot." .. doing, {
		hero = b.hero,
		team = b.team,
		lane = b.lane,
		target = name,
		mode = mode,
		gap = if target and root then math.round(gapTo(root, target)) else nil,
		at = if root then `{math.round(root.Position.X)},{math.round(root.Position.Z)}` else nil,
		zone = if root and front then math.round(HeroKit.flat(root.Position - front).Magnitude) else nil,
		covered = covered[MatchService.enemyOf(b.team)] == true,
		health = if humanoid and humanoid.MaxHealth > 0
			then math.round(humanoid.Health / humanoid.MaxHealth * 100)
			else nil,
		changes = b.changes,
	})
	b.reportKey, b.reportedAt, b.changes = key, now, 0
end

-- Watches `b` for losing its way ("bot.odd"): stuck, going nowhere for WATCH_TIME while it means to walk, or flapping,
-- changing what it does or whom FLAP_COUNT times in FLAP_TIME, with what it changed between.
local function watch(b: Bot, doing: string, target: Target?, now: number)
	local root, humanoid = b.root, b.humanoid
	if not root or not humanoid or doing == "dead" then
		b.watchFrom, b.watchAt = nil, now
		table.clear(b.flips)
		return
	end
	local name = nameOf(target)
	local key = `{doing}:{name}`
	if key ~= b.watchKey then
		b.watchKey = key
		table.insert(b.flips, { at = now, key = key })
		while b.flips[1] and now - b.flips[1].at > FLAP_TIME do
			table.remove(b.flips, 1)
		end
		if #b.flips >= FLAP_COUNT then
			local keys = {}
			for _, flip in b.flips do
				table.insert(keys, flip.key)
			end
			odd(b, "flap", { between = table.concat(keys, " "), seconds = math.round(now - b.flips[1].at) })
			table.clear(b.flips)
		end
	end
	local from = b.watchFrom
	if
		not from
		or STILL[doing]
		or HeroKit.flat(root.Position - from).Magnitude >= WATCH_STEP
		or humanoid.MoveDirection.Magnitude < 0.1
	then
		b.watchFrom, b.watchAt = root.Position, now
	elseif now - b.watchAt >= WATCH_TIME then
		odd(b, "stuck", {
			doing = doing,
			target = name,
			gap = if target then math.round(gapTo(root, target)) else nil,
			seconds = math.round(now - b.watchAt),
		})
		b.watchFrom, b.watchAt = root.Position, now
	end
end

-- Carries a leaping or dashing bot along, or holds an ascending one up, as HeroControls does the player's hero.
local function carry(b: Bot, now: number)
	-- Held against an enemy's charge (HeroKit.heldAt) it goes along at his front, its own move cut short.
	local body, character = b.root, b.character
	local at = body and character and alive(b) and HeroKit.heldAt(character, body.Position.Y)
	if body and at then
		letGo(body)
		b.move = { started = now, from = at, to = at, takeoff = 0, land = 0.05 }
		b.path, b.aiming = {}, nil
		body.CFrame = CFrame.new(at) * body.CFrame.Rotation
		body.AssemblyLinearVelocity = Vector3.zero
		return
	end
	local m = b.move
	if not m then
		return
	end
	local root = b.root
	if not alive(b) or not root then
		letGo(root)
		b.move = nil
		return
	end
	local t = now - m.started
	if m.lift then
		local align = holder(root)
		local along = math.clamp((t - m.takeoff) / math.max(m.land - m.takeoff, 1e-3), 0, 1)
		local under = m.from:Lerp(m.to, HeroKit.leapAlong(m.lift, along))
		local up = under + Vector3.new(0, HeroKit.lift(m.lift, t), 0)
		if t < m.lift.Fall then
			align.Position = up
			align.Enabled = true
			return
		end
		-- The fall is too fast for the constraint to follow: let go of it, it fell slowly from half way up, landing
		-- well after the slam everyone sees where he lands (owner, 2026-11-30).
		align.Enabled = false
		root.CFrame = CFrame.new(if t >= m.lift.Land then m.to else up) * root.CFrame.Rotation
		root.AssemblyLinearVelocity = Vector3.zero
		if t >= m.lift.Land then
			b.move = nil
		end
		return
	end
	letGo(root)
	if t < m.takeoff then
		return
	end
	local share = math.clamp((t - m.takeoff) / (m.land - m.takeoff), 0, 1)
	local alpha = if m.sharp then 1 - (1 - share) ^ 2 else share * share * (3 - 2 * share)
	local rise = if m.height then Vector3.new(0, m.height * 4 * share * (1 - share), 0) else Vector3.zero
	root.CFrame = CFrame.new(m.from:Lerp(m.to, alpha) + rise) * root.CFrame.Rotation
	root.AssemblyLinearVelocity = Vector3.zero
	if alpha >= 1 then
		b.move = nil
	end
end

local function spawnHero(b: Bot)
	if not b.active then
		return
	end
	local hero = b.hero
	local character =
		Players:CreateHumanoidModelFromDescription(HeroService.description(hero), Enum.HumanoidRigType.R15)
	if not b.active then
		character:Destroy()
		return
	end
	character.Name = hero
	-- The name over its head (client HeroBars).
	character:SetAttribute("DisplayName", b.actor:GetAttribute("DisplayName"))
	local humanoid = HeroService.prepare(character, hero, b.team, b.actor)
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not humanoid or not root then
		character:Destroy()
		return
	end
	character:PivotTo(HeroService.pad(b.team))
	local arrive = b.arrive
	if arrive then
		b.arrive = nil
		character:PivotTo(arrive.at)
		humanoid.Health = math.max(1, humanoid.MaxHealth * arrive.health)
	end
	character.Parent = Workspace
	root:SetNetworkOwner(nil)
	b.character, b.humanoid, b.root = character, humanoid, root
	b.path, b.waypoint, b.pathGoal, b.move = {}, 1, nil, nil
	b.healing = false
	b.checkAt, b.checkFrom, b.checkGoal, b.detourUntil = os.clock(), root.Position, nil, 0
	Actors.setCharacter(b.actor, character)
	CombatService.track(b.actor, character)
	HeroService.enlist(character)
	humanoid.Died:Connect(function()
		HeroService.discharge(character)
		task.wait(ProgressService.heroDied(character, b.actor, character:GetPivot().Position))
		character:Destroy()
		if b.active and b.character == character then
			spawnHero(b)
		end
	end)
end

local function addBot(team: string)
	made += 1
	named[team] = (named[team] or 0) + 1
	local actor = Instance.new("Configuration")
	actor.Name = string.format("%s bot %d", team, made)
	actor:SetAttribute("Team", team)
	actor:SetAttribute("DisplayName", (BotNames.of(MatchSetup.seed(), team, named[team])))
	local heir = heirs[team] and table.remove(heirs[team], 1)
	for key, value in if heir then heir.state else {} do
		actor:SetAttribute(key, value)
	end
	ProgressService.join(actor)
	Economy.join(actor)
	actor.Parent = folder
	Actors.addBot(actor)
	local taken = {}
	for _, other in bots do
		if other.team == team then
			taken[other.lane] = true
		end
	end
	local lane = LANES[1]
	for _, free in LANES do
		if not taken[free] then
			lane = free
			break
		end
	end
	local queued = waiting[team]
	local hero = if heir
		then heir.hero
		elseif queued and #queued > 0 then table.remove(queued, 1) :: string
		else SETTINGS.Hero
	if not Config.Heroes[hero] then
		hero = SETTINGS.Hero
	end
	local b: Bot = {
		actor = actor,
		team = team,
		hero = hero,
		lane = lane,
		active = true,
		character = nil,
		humanoid = nil,
		root = nil,
		path = {},
		waypoint = 1,
		pathGoal = nil,
		pathAt = 0,
		finding = false,
		move = nil,
		checkAt = 0,
		checkFrom = Vector3.zero,
		detourUntil = 0,
		calmUntil = 0,
		swingAt = 0,
		focus = nil,
		prey = nil,
		defending = nil,
		healing = false,
		shopping = false,
		circle = if math.random() < 0.5 then 1 else -1,
		stepping = false,
		circleAt = 0,
		aimFor = nil,
		goingFor = nil,
		goingDoing = "",
		goingUntil = 0,
		aiming = nil,
		mode = "walk",
		modeAt = 0,
		reportKey = "",
		reportedAt = -math.huge,
		changes = 0,
		watchFrom = nil,
		watchAt = 0,
		watchKey = "",
		flips = {},
		oddAt = {},
		replaces = if heir then heir.userId else nil,
		arrive = if heir and heir.at and heir.health then { at = heir.at, health = heir.health } else nil,
	}
	table.insert(bots, b)
	task.spawn(spawnHero, b)
end

local function removeBot(b: Bot)
	b.active = false
	local index = table.find(bots, b)
	if index then
		table.remove(bots, index)
	end
	if b.character then
		HeroService.discharge(b.character)
		b.character:Destroy()
	end
	CombatService.forget(b.actor)
	Actors.removeBot(b.actor)
	b.actor:Destroy()
end

-- Every team has TeamSize heroes: as many bots as it lacks players (by their "Team", MatchSetup), the film mode's
-- owner left out of the match not counted ("FilmBench", server FilmService). A player who leaves is played on by a new
-- bot (heirs).
local function balance()
	for _, team in Config.TeamOrder do
		local players = 0
		for _, player in Players:GetPlayers() do
			if player:GetAttribute("Team") == team and not pending[player] and not player:GetAttribute("FilmBench") then
				players += 1
			end
		end
		local wanted = math.max(0, SETTINGS.TeamSize - players)
		local mine = {}
		for _, b in bots do
			if b.team == team then
				table.insert(mine, b)
			end
		end
		for _ = #mine + 1, wanted do
			addBot(team)
		end
		for i = #mine, wanted + 1, -1 do
			removeBot(mine[i])
		end
	end
end

-- What one the queue sent in to take a bot's place (Backfill) does not take over from it: its score is its own.
local SCORE = {
	Kills = true,
	Deaths = true,
	Assists = true,
	HeroDamage = true,
	MasterDamage = true,
	KillsSinceDeath = true,
	DeathsSinceKill = true,
	DeathStreak = true,
	LastDeath = true,
}

-- Whether someone of `team` other than `except` plays `hero`.
local function playing(team: string, hero: string, except: Bot): boolean
	for _, other in bots do
		if other ~= except and other.team == team and other.hero == hero then
			return true
		end
	end
	for _, player in Players:GetPlayers() do
		if player:GetAttribute("Team") == team and player:GetAttribute("Hero") == hero then
			return true
		end
	end
	return false
end

-- A player who comes into the match takes over from a bot of his team: the one playing on for him since he left
-- (heirs), else one playing no one, else any. He gets its hero with all it carries, where it stands with its share of
-- health; while it is dead he waits for it to come back, as League's reconnecting player waits out his death. One the
-- queue sent in (Backfill), who had no place in the match, plays his own hero instead where nobody of his team plays
-- it, with the bot's level, gold and items but not its score.
local function takeBack(player: Player)
	-- The match lets one the queue sent in only once it read him in its record (MatchSetup).
	local since = os.clock()
	while player.Parent and player:GetAttribute("Team") == nil and MatchSetup.queued() and os.clock() - since < 15 do
		task.wait(0.25)
	end
	local team = player:GetAttribute("Team")
	if typeof(team) ~= "string" then
		return
	end
	local b: Bot? = nil
	local mine: Bot? = nil
	-- One who left before the bots came out finds his place's hero with a bot playing no one.
	local picked = DraftService.heroOf(player)
	local own: string? = nil
	if not picked then
		local data = ProfileService.await(player, 10)
		own = if data then Profile.showcase(data) else nil
		picked = own
	end
	while player.Parent do
		local free, any = nil, nil
		mine = nil
		for _, other in bots do
			if other.team == team then
				if other.replaces == player.UserId then
					mine = other
				elseif not other.replaces and (not free or other.hero == picked) then
					free = other
				end
				any = other
			end
		end
		b = mine or free or any
		if not b then
			break
		end
		pending[player] = true
		while player.Parent and b.active and not alive(b) do
			task.wait(0.25)
		end
		if b.active then
			break
		end
	end
	pending[player] = nil
	if not player.Parent or not b or not b.active then
		balance()
		return
	end
	local joining = own ~= nil and b ~= mine
	-- Before the bot's items and ranks, so his tips know they are not his doing (client Tips).
	if joining then
		player:SetAttribute("Joined", true)
	end
	for _, key in CARRIED do
		if not (joining and SCORE[key]) then
			player:SetAttribute(key, b.actor:GetAttribute(key))
		end
	end
	local humanoid = b.humanoid :: Humanoid
	HeroService.arrive(player, (b.character :: Model):GetPivot(), humanoid.Health / math.max(humanoid.MaxHealth, 1))
	local hero = b.hero
	if joining and own and Config.Heroes[own] and not playing(team, own, b) then
		hero = own
	end
	TraceService.mark(
		"leaver.takeback",
		{ hero = hero, bot = b.hero, team = team, own = b == mine, joining = joining },
		player
	)
	removeBot(b)
	player:SetAttribute("Hero", hero)
	balance()
end

-- The film mode's siege of `team`'s Master (server FilmService, the Workspace attribute "FilmSiege" while it lasts;
-- owner, 2026-12-11: for the trailer a real fight of the heroes on him, down on the sand, not the serpent's headbutt):
-- the bots of his foes stand round before his dais's front, SIEGE_RING studs off on the sand of his zone (within
-- Config.Master.Zone, so he comes out for them) and SIEGE_SPREAD degrees apart, his own team's between them and him, GUARD_RING studs off and GUARD_SPREAD degrees apart,
-- facing each other, to fight there once he came down (think), all at their full health. His dais's front and the
-- flat way from it to the arena's middle, nil when there is none.
local SIEGE_RING, SIEGE_SPREAD = 30, 22
local GUARD_RING, GUARD_SPREAD = 12, 34
function BotService.siege(team: string): (Vector3?, Vector3?)
	local front = fronts[team]
	if not front then
		return nil, nil
	end
	local out = HeroKit.flat(-front)
	out = if out.Magnitude > 0.1 then out.Unit else Vector3.zAxis
	local foes, own = {}, {}
	for _, b in bots do
		if b.active then
			table.insert(if b.team == team then own else foes, b)
		end
	end
	-- One dead comes back there now rather than at his pad after his wait (owner, 2026-12-11: all eight in the shot).
	local function place(b: Bot, at: Vector3, look: Vector3)
		if not alive(b) or not b.root then
			b.arrive = { at = CFrame.lookAt(at + Vector3.yAxis * 3, look + Vector3.yAxis * 3), health = 1 }
			task.spawn(spawnHero, b)
			return
		end
		local humanoid, root, character = b.humanoid :: Humanoid, b.root :: BasePart, b.character :: Model
		local lift = Vector3.yAxis * (humanoid.HipHeight + root.Size.Y / 2)
		b.move, b.path, b.aiming = nil, {}, nil
		character:PivotTo(CFrame.lookAt(at + lift, look + lift))
		root.AssemblyLinearVelocity = Vector3.zero
		humanoid.Health = humanoid.MaxHealth
	end
	for i, b in foes do
		local turn = CFrame.Angles(0, math.rad((i - (#foes + 1) / 2) * SIEGE_SPREAD), 0)
		place(b, front + turn:VectorToWorldSpace(out) * SIEGE_RING, front)
	end
	for i, b in own do
		local turn = CFrame.Angles(0, math.rad((i - (#own + 1) / 2) * GUARD_SPREAD), 0)
		local at = front + turn:VectorToWorldSpace(out) * GUARD_RING
		place(b, at, at + out)
	end
	TraceService.mark("film.siege", { team = team, foes = #foes, own = #own })
	return front, out
end

export type Layout = {
	daisFront: { [string]: Vector3 },
	shops: { [string]: { CFrame } },
	map: Folder,
}

-- `heroes`: per team the heroes the draft picked for its bots' places.
function BotService.start(layout: Layout, heroes: { [string]: { string } }?)
	if MatchSetup.training() then
		local easy = table.clone(Config.Bots) :: any
		for key, value in Config.Bots.Training do
			easy[key] = value
		end
		SETTINGS = easy
	end
	for team, list in heroes or {} do
		waiting[team] = table.clone(list)
	end
	for team, front in layout.daisFront do
		fronts[team] = HeroKit.flat(front)
	end
	for team, list in layout.shops do
		stalls[team] = {}
		for _, spot in list do
			table.insert(stalls[team], spot.Position)
		end
	end
	for _, model in layout.map:GetDescendants() do
		local team = model:GetAttribute("Team")
		if model:IsA("Model") and model.Name == "SpawnPad" and typeof(team) == "string" then
			pads[team] = pads[team] or {}
			table.insert(pads[team], model:GetBoundingBox().Position)
		end
	end
	folder = Instance.new("Folder")
	folder.Name = "Bots"
	folder.Parent = ServerStorage

	-- A bot knocked away flies from where it is, its own leap or dash cut short, and thinks again once down.
	CombatService.carryBot = function(actor: Instance, to: Vector3, height: number, length: number)
		for _, b in bots do
			if b.actor == actor and b.root and alive(b) then
				b.move = {
					started = os.clock(),
					from = b.root.Position,
					to = to,
					takeoff = 0,
					land = length,
					sharp = true,
					height = height,
				}
				b.path, b.aiming = {}, nil
				return
			end
		end
	end

	Players.PlayerAdded:Connect(function(player)
		task.defer(takeBack, player)
	end)
	Players.PlayerRemoving:Connect(function(player)
		pending[player] = nil
		local team, hero = player:GetAttribute("Team"), player:GetAttribute("Hero")
		if typeof(team) == "string" and typeof(hero) == "string" then
			local state = {}
			for _, key in CARRIED do
				state[key] = player:GetAttribute(key)
			end
			local character = player.Character
			local humanoid = character and character:FindFirstChildOfClass("Humanoid")
			local standing = character ~= nil
				and humanoid ~= nil
				and humanoid.Health > 0
				and humanoid.MaxHealth > 0
				and character:GetAttribute("Hero") ~= nil
			heirs[team] = heirs[team] or {}
			table.insert(heirs[team], 1, {
				userId = player.UserId,
				hero = hero,
				state = state,
				at = if standing then (character :: Model):GetPivot() else nil,
				health = if standing then (humanoid :: Humanoid).Health / (humanoid :: Humanoid).MaxHealth else nil,
			})
		end
		task.defer(balance)
	end)
	balance()

	local elapsed = 0
	RunService.Heartbeat:Connect(function(dt)
		local now = os.clock()
		for _, b in bots do
			carry(b, now)
		end
		elapsed += dt
		if elapsed < TICK then
			return
		end
		elapsed = math.min(elapsed - TICK, TICK)
		walls.FilterDescendantsInstances = HeroKit.leapIgnore()
		cover(now)
		-- One bot's error is reported but never stops the others, which all think in this one loop: an error in it
		-- once stood every bot after it still while it lasted.
		for _, b in table.clone(bots) do
			local ok, problem = xpcall(function()
				follow(b)
				local doing, target = think(b, now)
				report(b, doing, target, now)
				watch(b, doing, target, now)
			end, debug.traceback)
			if not ok then
				task.spawn(error, problem, 0)
			end
		end
	end)
end

return BotService
