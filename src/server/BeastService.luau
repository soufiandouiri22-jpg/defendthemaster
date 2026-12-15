-- The beast (Config.Beast): once in a match, `At` seconds into the fight, it comes out of the ground at a spot chosen
-- only then, on the line between the two halves and clear of everything built there. The server keeps it as the model
-- Workspace.Beast, one invisible anchored part `Radius` studs round its coil's middle, whose attributes the clients
-- show it by (BeastView): "Hole" (where the ground opens), "Land" (where its pivot lands), "Burst" (the server time
-- the ground bursts, `Rumble` seconds after it came), "Centre" (its coil's middle on the ground), "Look" (the flat way
-- its head faces), "Moving" (while it slithers), "Bite" (the server time its last bite began), "Growl" (the server
-- time its last growl began), "Health" and "MaxHealth", and "Phase" ("Rumble" until the burst, "Flying" until it
-- lands, "Out" while it roars, "Fight", then "Dead" from the server time "DiedAt").
-- Its landing throws every hero and minion within `Slam` studs `Throw` studs away from it. Landed, it carries the
-- "Combatant" tag, the "Beast" attribute and the team "Neutral", so every hero's attacks strike it (CombatService),
-- and fights there as League's Rift Herald, going for the nearest hero near it by itself; the minions leave it be
-- (MinionService).
-- Slain, it leaves its key (Config.Beast.Key), whose state is on Workspace for the clients (KeyView): "SerpentKey"
-- ("Dropped" or "Carried"), "SerpentKeySpot" (where it floats while dropped), "SerpentKeyFor" (the only team that may
-- take it while dropped, none for anyone), "SerpentKeyTeam" (its carrier's team) and "SerpentKeyEnds" (the server time
-- it is gone, once taken); its carrier's player or bot and his hero have the attribute "SerpentKey". The carrier lets
-- the beast loose (Net.SerpentRelease, BeastService.release): it comes out beside him for his team ("Team", and
-- "Released"), with its own "Rumble" and "Flight", charges the enemy Master and headbutts him ("Ram", the server time
-- the headbutt began).
-- What it does goes into the game's log (TraceService; Tools/trace.py --kind beast): "beast.come", "beast.fight",
-- "beast.dead", every bite ("beast.hit"), and what it does each moment ("beast.chase", "beast.blocked", ...) with whom
-- it goes for, how far he is, where its head would come down from him and who struck it since; the key's "key.*".
-- In Studio the Workspace attribute "TestBeastAt" brings it that many seconds into a match instead of `At`.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local HeroKit = require(ReplicatedStorage.Shared.HeroKit)
local Actors = require(script.Parent.Actors)
local BadgeAwards = require(script.Parent.BadgeAwards)
local CombatService = require(script.Parent.CombatService)
local Damage = require(script.Parent.Damage)
local Remote = require(script.Parent.Remote)
local ProgressService = require(script.Parent.ProgressService)
local TestGround = require(script.Parent.TestGround)
local TraceService = require(script.Parent.TraceService)

local BeastService = {}

local SETTINGS = Config.Beast
local BITE = SETTINGS.Bite
local GROWL = SETTINGS.Growl
-- How far round the hole nothing built may stand, and how often a spot is tried. Where it lands nothing may stand
-- within CLEAR_BODY studs of its body, from its tail to its head before it (the spots BODY_AT studs along its look
-- from its coil's middle; owner, 2026-11-27: it came up half in the plateau).
local CLEAR_HOLE, TRIES = SETTINGS.Hole + 4, 200
local CLEAR_BODY, BODY_AT = 10, { -23, -10, 0, 10, 21, 34 }
-- How high and how long the landing throws.
local THROW_HEIGHT, THROW_TIME = 6, 0.55
-- The hit box's height.
local HEIGHT = 20
-- It bites only once it faces its target within this angle (radians).
local FACING = math.rad(35)
-- It sends a new "Look" once it turned this far (radians) from the last one sent, and a new "Centre" once it moved this
-- many studs.
local LOOK_STEP, CENTRE_STEP = math.rad(1.5), 0.6
-- It slithers only while it faces where it goes within this angle (radians), and circles towards the point this far
-- (radians) ahead of it round its circle.
local CRAWL_ANGLE, ROAM_AHEAD = math.rad(70), 0.6
-- From a target too close for its bite, under its neck or in its coils, it jerks back in one slide that slows as it
-- ends, its head swinging at most RECOIL_TURN (radians) towards him, till its head comes down where he stood, and
-- strikes at once: the slide lasts RECOIL_TIME seconds and one more for every RECOIL_SPEED studs. Gone from there by
-- then, he is not struck, and it lies RECOIL_REST seconds before it can strike or jerk back again. Till it jerks back it
-- turns to him only while he stands within RECOIL_HOLD (radians) of its look (owner, 2026-11-27: back a stretch and
-- strike, not turning round, not sliding along as he walks).
local RECOIL_TURN, RECOIL_TIME, RECOIL_SPEED = math.rad(60), 0.3, 70
local RECOIL_REST, RECOIL_HOLD = 0.6, math.rad(90)
local CORNER_RETRY = 0.5
local MIDDLE = SETTINGS.Middle
-- What of the map stands higher than this above the floor stops it; on its circle it turns back at most this often
-- (seconds).
local STANDS, TURN_BACK = 3, 1.5
-- The ways (radians off its look) it tries, hunting, when something stands right before it; it turns that way and
-- slithers on so for this many seconds after it turned before it turns back to its target.
local SWERVES = { math.rad(45), math.rad(-45), math.rad(85), math.rad(-85) }
local AROUND = 0.6
-- How it finds its way round what stands in the arena (owner, 2026-11-27: it swerved to and fro by the crates and
-- seemed to stand still): a grid of CELL studs over AREA (half its width and depth) round the middle, a cell shut
-- where its coil could not lie (what stands up within CLEARANCE of it), searched for the shortest way to its target
-- (at most SEARCH cells) every REPLAN seconds, or sooner once he moved REPLAN_MOVE studs; it heads for the furthest
-- point of that way it sees straight.
local CELL, AREA = 3, Vector2.new(150, 130)
local CLEARANCE = SETTINGS.Radius * 0.6 + 1
local REPLAN, REPLAN_MOVE, SEARCH = 0.5, 6, 6000
-- It goes for another who struck it once he stands SWITCH studs nearer than the one it fights (owner, 2026-11-27: it
-- chased an archer behind the crates while others struck it at its head).
local SWITCH = 10
-- A hero's root stands this high over his feet.
local ROOT_HEIGHT = 3
-- What it does is marked when it changes, at most once every REPORT_GAP seconds, and every REPORT_EVERY seconds while
-- it stays the same.
local REPORT_GAP, REPORT_EVERY = 0.5, 3
-- What it watches itself for (watch, "beast.odd"): going under WATCH_STEP studs in WATCH_TIME seconds after a target
-- out of reach, no bite for NO_BITE seconds while its target stands within NEAR, MISSES bites in a row on no one, and
-- SWITCHES changes of whom it fights in SWITCH_TIME seconds; each oddity at most every ODD_GAP (owner, 2026-11-29).
local WATCH_TIME, WATCH_STEP = 4, 3
local NO_BITE, NEAR = 6, 30
local MISSES = 3
local SWITCHES, SWITCH_TIME = 4, 10
local ODD_GAP = 15

type Recoil = {
	from: Vector3,
	to: Vector3,
	look: Vector3,
	-- How far it turns from `look` meanwhile (radians).
	turn: number,
	start: number,
	length: number,
}

type Beast = {
	model: Model,
	body: BasePart,
	centre: Vector3,
	map: Instance,
	-- The middle of the circle it slithers round while no one fights it, and when it last turned back on it.
	home: Vector3,
	turnedAt: number,
	-- The way it took round what stood before it, till `aroundTill`.
	around: Vector3?,
	aroundTill: number,
	-- Its way to its target round what stands (route): the points, the one it heads for, when and to where it was
	-- found.
	path: { Vector3 }?,
	waypoint: number,
	pathAt: number,
	pathGoal: Vector3,
	hunting: boolean,
	sentCentre: Vector3,
	moving: boolean,
	-- Till when its bite holds it still.
	biting: number,
	-- Its slide back from a target too close for its bite (`recoil`), and since when it had no room for one (it snaps
	-- at him where he stands instead).
	recoil: Recoil?,
	cornered: number?,
	front: number,
	look: Vector3,
	sent: Vector3,
	struck: { [Model]: number },
	lastStriker: Model?,
	-- The hero it fights now, whom it stays on while it holds on to him.
	target: Model?,
	calmSince: number,
	nextBite: number,
	nextGrowl: number,
	-- Let loose by a key's carrier: for his team, at the enemy Master; and whether its headbutt came.
	released: boolean,
	master: Model?,
	rammed: boolean,
	-- Till when its headbutt's lunge carries it on.
	lunging: number,
	-- For the log: what it does now, why when it is held up, who struck it how often since it was last marked, what
	-- and when that was, and since when it fights.
	doing: string,
	why: string?,
	strikers: { [string]: number },
	reportKey: string,
	reportedAt: number,
	fightAt: number,
	-- What it watches itself for (watch): where it lay when, since when its target stands by it, when it last bit,
	-- its bites in a row that struck no one, when it last changed whom it fights, and when it marked each oddity.
	watchFrom: Vector3,
	watchAt: number,
	nearSince: number?,
	bitAt: number,
	misses: number,
	switches: { number },
	oddAt: { [string]: number },
}

type Hero = { actor: Instance, character: Model, root: BasePart, humanoid: Humanoid, team: string }

-- Who lets a beast loose: his team, where he stands and the Master it goes for.
type Release = { team: string, from: Vector3, master: Model }

local rng = Random.new()
local hitEvent: RemoteEvent
local current: Beast? = nil
-- Whether it came this match already (or, on the test ground, TestBeast was changed to bring it).
local came = false
local KEY, RELEASE = SETTINGS.Key, SETTINGS.Release
local keyCarrier: Hero? = nil
local arena: Instance

-- Whether nothing of the map but its floor stands within `radius` studs of `at`.
local function clear(map: Instance, at: Vector3, radius: number): boolean
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { map }
	local floor = map:FindFirstChild("Floor")
	local centre = map:FindFirstChild("Centre")
	for _, part in Workspace:GetPartBoundsInRadius(at + Vector3.new(0, 4, 0), radius, params) do
		local paving = centre and part.Parent == centre and part:IsA("Part")
		if not (floor and part:IsDescendantOf(floor)) and not paving then
			return false
		end
	end
	return true
end

-- A hole and its landing in the arena: on the line between the halves (Z = 0), either side of the middle, where
-- nothing stands round the hole nor round its body once landed (its coil's middle `offset` from its pivot, facing
-- `front`); with none such, the one where least stands.
local function arenaSpot(map: Instance, offset: Vector3, front: number): (Vector3, Vector3)
	local hole, land, least = Vector3.new(SETTINGS.To, 0, 0), Vector3.new(SETTINGS.To - SETTINGS.Leap, 0, 0), math.huge
	for _ = 1, TRIES do
		local side = if rng:NextNumber() < 0.5 then -1 else 1
		local at = Vector3.new(
			side * rng:NextNumber(SETTINGS.From, SETTINGS.To),
			0,
			rng:NextNumber(-SETTINGS.Off, SETTINGS.Off)
		)
		local way = HeroKit.flat(-at).Unit
		local landAt = at + way * SETTINGS.Leap
		local centre = landAt + CFrame.lookAt(Vector3.zero, -way * front):VectorToWorldSpace(offset)
		local blocked = if clear(map, at, CLEAR_HOLE) then 0 else 1
		for _, along in BODY_AT do
			if not clear(map, centre + way * along, CLEAR_BODY) then
				blocked += 1
			end
		end
		if blocked == 0 then
			return at, landAt
		elseif blocked < least then
			hole, land, least = at, landAt, blocked
		end
	end
	return hole, land
end

-- Its landing at `at` throws every hero and minion near, but those of `team` (whose carrier let it loose).
local function slam(at: Vector3, team: string?)
	local targets: { Instance } = {}
	for _, model in CollectionService:GetTagged("Combatant") do
		if model:IsA("Model") and model:GetAttribute("Hero") and model:GetAttribute("Team") ~= team then
			table.insert(targets, model)
		end
	end
	local minions = Workspace:FindFirstChild("Minions")
	for _, root in if minions then minions:GetChildren() else {} do
		if root:IsA("BasePart") and not root:GetAttribute("Dead") and root:GetAttribute("Team") ~= team then
			table.insert(targets, root)
		end
	end
	for _, target in targets do
		local position = if target:IsA("BasePart") then target.Position else (target :: Model):GetPivot().Position
		local away = HeroKit.flat(position - at)
		if away.Magnitude <= SETTINGS.Slam then
			local way = if away.Magnitude > 0.1 then away.Unit else Vector3.xAxis
			local reach = SETTINGS.Throw * (1 - 0.5 * away.Magnitude / SETTINGS.Slam)
			CombatService.carry(
				target,
				HeroKit.dashEnd(position, way, reach, HeroKit.leapIgnore()),
				THROW_HEIGHT,
				THROW_TIME
			)
		end
	end
end

-- The way its pivot faces when its head faces `look`.
local function facing(b: Beast, look: Vector3): CFrame
	return CFrame.lookAt(Vector3.zero, -look * b.front)
end

-- Where its head comes down when it strikes facing `look`.
local function strikeAt(b: Beast, look: Vector3): Vector3
	return b.centre + look * BITE.Reach
end

local function living(model: Model): Humanoid?
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	return if humanoid and humanoid.Health > 0 and not model:GetAttribute("Hidden") then humanoid else nil
end

-- The heroes standing within `reach` studs of `at` (flat, to their edge).
local function heroesNear(at: Vector3, reach: number): { Model }
	local found = {}
	for _, model in CollectionService:GetTagged("Combatant") do
		if model:IsA("Model") and model:GetAttribute("Hero") and living(model) then
			local radius = model:GetAttribute("Radius") or 1.5
			if HeroKit.flat(model:GetPivot().Position - at).Magnitude <= reach + radius then
				table.insert(found, model)
			end
		end
	end
	return found
end

-- Whether it goes for a hero: while he struck it within `Grudge` seconds or stands within `Aggro`.
local function holds(b: Beast, model: Model, now: number): boolean
	if not model.Parent or not living(model) then
		return false
	end
	return now - (b.struck[model] or -math.huge) <= SETTINGS.Grudge
		or HeroKit.flat(model:GetPivot().Position - b.centre).Magnitude <= SETTINGS.Aggro
end

-- The hero it goes for, of those it holds on to: the one it fights, till another stands SWITCH studs nearer; else the
-- nearest.
local function choose(b: Beast, now: number): Model?
	for model in b.struck do
		if not model.Parent then
			b.struck[model] = nil
		end
	end
	local best, bestGap = nil, math.huge
	for _, model in CollectionService:GetTagged("Combatant") do
		if model:IsA("Model") and model:GetAttribute("Hero") and holds(b, model, now) then
			local gap = HeroKit.flat(model:GetPivot().Position - b.centre).Magnitude
			if gap < bestGap then
				best, bestGap = model, gap
			end
		end
	end
	local fought = b.target
	-- Through its bite and its slide back it keeps the one it strikes at (owner, 2026-11-29: turning midway to one
	-- behind it, it bit the air).
	if fought and (now < b.biting or b.recoil ~= nil) and holds(b, fought, now) then
		return fought
	end
	if fought and fought ~= best and holds(b, fought, now) then
		local gap = HeroKit.flat(fought:GetPivot().Position - b.centre).Magnitude
		if gap < bestGap + SWITCH then
			return fought
		end
	end
	if fought and best and best ~= fought then
		table.insert(b.switches, now)
	end
	b.target = best
	return best
end

-- The point it slithers to on its circle round `home` while no one fights it.
local function roamGoal(b: Beast): Vector3
	local from = HeroKit.flat(b.centre - b.home)
	local at = if from.Magnitude > 0.1 then math.atan2(from.Z, from.X) else 0
	local radius = SETTINGS.Roam.Radius
	return b.home + Vector3.new(math.cos(at + ROAM_AHEAD) * radius, 0, math.sin(at + ROAM_AHEAD) * radius)
end

-- A circle's middle moved so that all of the circle lies within the middle.
local function keepIn(home: Vector3): Vector3
	local radius = SETTINGS.Roam.Radius
	local x, z = math.max(MIDDLE.X - radius, 0), math.max(MIDDLE.Z - radius, 0)
	return Vector3.new(math.clamp(home.X, -x, x), 0, math.clamp(home.Z, -z, z))
end

-- A circle with it on its edge, turning the way it faces.
local function circleHere(b: Beast)
	b.home = keepIn(b.centre + Vector3.new(-b.look.Z, 0, b.look.X) * SETTINGS.Roam.Radius)
end

-- Whether `part` of the map stands up from the floor (`floor`, the map's Floor), its top as it lies turned (the
-- middle's round paving is a cylinder on its side; owner, 2026-11-27: it took it for a wall 26 studs high).
local function stands(part: BasePart, floor: Instance?): boolean
	if not part.CanCollide or (floor and part:IsDescendantOf(floor)) then
		return false
	end
	local cf, size = part.CFrame, part.Size
	local half = math.abs(cf.RightVector.Y) * size.X
		+ math.abs(cf.UpVector.Y) * size.Y
		+ math.abs(cf.LookVector.Y) * size.Z
	return part.Position.Y + half / 2 > STANDS
end

-- What of the map stands up from the floor before its coil at `at`, going `way`.
local function standing(b: Beast, at: Vector3, way: Vector3): { BasePart }
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { b.map }
	local floor = b.map:FindFirstChild("Floor")
	local ahead = at + way * (SETTINGS.Radius * 0.5) + Vector3.new(0, STANDS + 4, 0)
	local found = {}
	for _, part in Workspace:GetPartBoundsInRadius(ahead, SETTINGS.Radius * 0.6, params) do
		if stands(part, floor) then
			table.insert(found, part)
		end
	end
	return found
end

-- The grid it finds its way on (CELL, AREA): which cells are shut, row by row; nil till it is laid out.
type Grid = { nx: number, nz: number, shut: { [number]: boolean } }
local grid: Grid? = nil
local laying = false
local NEIGHBOURS = {
	{ 1, 0, 1 },
	{ -1, 0, 1 },
	{ 0, 1, 1 },
	{ 0, -1, 1 },
	{ 1, 1, math.sqrt(2) },
	{ 1, -1, math.sqrt(2) },
	{ -1, 1, math.sqrt(2) },
	{ -1, -1, math.sqrt(2) },
}

local function cellOf(at: Vector3): (number, number)
	return math.floor((at.X + AREA.X) / CELL), math.floor((at.Z + AREA.Y) / CELL)
end

local function cellAt(ix: number, iz: number): Vector3
	return Vector3.new((ix + 0.5) * CELL - AREA.X, 0, (iz + 0.5) * CELL - AREA.Y)
end

-- Whether the cell is shut; outside the grid nothing is.
local function shut(g: Grid, ix: number, iz: number): boolean
	return ix >= 0 and iz >= 0 and ix < g.nx and iz < g.nz and g.shut[iz * g.nx + ix] == true
end

-- Lays the grid out over `map`, a few hundred cells a frame.
local function layGrid(map: Instance)
	if grid or laying then
		return
	end
	laying = true
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { map }
	local floor = map:FindFirstChild("Floor")
	local g: Grid = { nx = math.ceil(AREA.X * 2 / CELL), nz = math.ceil(AREA.Y * 2 / CELL), shut = {} }
	for iz = 0, g.nz - 1 do
		for ix = 0, g.nx - 1 do
			local at = cellAt(ix, iz) + Vector3.new(0, STANDS + 4, 0)
			for _, part in Workspace:GetPartBoundsInRadius(at, CLEARANCE, params) do
				if stands(part, floor) then
					g.shut[iz * g.nx + ix] = true
					break
				end
			end
		end
		if iz % 4 == 0 then
			task.wait()
		end
	end
	grid = g
	laying = false
end

-- Whether its coil can go straight from `from` to `to` on the grid; out of the shut cells it starts in it may.
local function straight(g: Grid, from: Vector3, to: Vector3): boolean
	local way = HeroKit.flat(to - from)
	local steps = math.ceil(way.Magnitude / (CELL * 0.5))
	local leaving = shut(g, cellOf(from))
	for i = 1, steps do
		local blocked = shut(g, cellOf(from + way * (i / steps)))
		if blocked and not leaving then
			return false
		end
		leaving = leaving and blocked
	end
	return true
end

local function push(heap: { { number } }, item: { number })
	table.insert(heap, item)
	local i = #heap
	while i > 1 do
		local up = i // 2
		if heap[up][1] <= heap[i][1] then
			break
		end
		heap[up], heap[i] = heap[i], heap[up]
		i = up
	end
end

local function pop(heap: { { number } }): { number }
	local top = heap[1]
	local last = table.remove(heap) :: { number }
	if #heap > 0 then
		heap[1] = last
		local i = 1
		while true do
			local left, right, least = i * 2, i * 2 + 1, i
			if left <= #heap and heap[left][1] < heap[least][1] then
				least = left
			end
			if right <= #heap and heap[right][1] < heap[least][1] then
				least = right
			end
			if least == i then
				break
			end
			heap[least], heap[i] = heap[i], heap[least]
			i = least
		end
	end
	return top
end

-- The shortest way on the grid from `from` till within `near` studs of `goal` (A*, corners not cut), as the middles of
-- its cells after the first; when there is none within SEARCH cells, the way to where it comes nearest. Nil when it is
-- there already.
local function findWay(g: Grid, from: Vector3, goal: Vector3, near: number): { Vector3 }?
	local nx = g.nx
	local sx, sz = cellOf(from)
	if sx < 0 or sz < 0 or sx >= nx or sz >= g.nz then
		return nil
	end
	local gx, gz = (goal.X + AREA.X) / CELL - 0.5, (goal.Z + AREA.Y) / CELL - 0.5
	local function guess(ix: number, iz: number): number
		local dx, dz = math.abs(ix - gx), math.abs(iz - gz)
		return math.max(dx, dz) + (math.sqrt(2) - 1) * math.min(dx, dz)
	end
	local start = sz * nx + sx
	local cost, back, closed = { [start] = 0 }, {}, {}
	local heap = { { guess(sx, sz), start } }
	local best, bestGuess = start, guess(sx, sz)
	local reached = nil
	local count = 0
	while #heap > 0 and count < SEARCH do
		local index = pop(heap)[2]
		if not closed[index] then
			closed[index] = true
			count += 1
			local ix, iz = index % nx, index // nx
			local left = guess(ix, iz)
			if left < bestGuess then
				best, bestGuess = index, left
			end
			if math.sqrt((ix - gx) ^ 2 + (iz - gz) ^ 2) * CELL <= near then
				reached = index
				break
			end
			for _, n in NEIGHBOURS do
				local jx, jz = ix + n[1], iz + n[2]
				local diagonal = n[1] ~= 0 and n[2] ~= 0
				if
					jx >= 0
					and jz >= 0
					and jx < nx
					and jz < g.nz
					and not shut(g, jx, jz)
					and not (diagonal and (shut(g, jx, iz) or shut(g, ix, jz)))
				then
					local j = jz * nx + jx
					local through = cost[index] + n[3]
					if not closed[j] and through < (cost[j] or math.huge) then
						cost[j], back[j] = through, index
						push(heap, { through + guess(jx, jz), j })
					end
				end
			end
		end
	end
	local last = reached or best
	if last == start then
		return nil
	end
	local way = {}
	local index = last
	while index ~= start do
		table.insert(way, 1, cellAt(index % nx, index // nx))
		index = back[index]
	end
	return way
end

-- Which way it heads for `goal`: nil while it can go straight at him, else to the furthest point of its way round
-- what stands that it sees straight (findWay, found again every REPLAN seconds or once he moved REPLAN_MOVE studs).
local function route(b: Beast, goal: Vector3, now: number): Vector3?
	local g = grid
	local flatGoal = Vector3.new(goal.X, b.centre.Y, goal.Z)
	local short = HeroKit.flat(flatGoal - b.centre)
	if not g or short.Magnitude <= BITE.Reach then
		b.path = nil
		return nil
	end
	-- Only the stretch till its head comes down on him needs to be open.
	local stop = flatGoal - short.Unit * BITE.Reach
	if straight(g, b.centre, stop) then
		b.path = nil
		return nil
	end
	if not b.path or now - b.pathAt >= REPLAN or HeroKit.flat(goal - b.pathGoal).Magnitude > REPLAN_MOVE then
		b.path = findWay(g, b.centre, flatGoal, BITE.Reach)
		b.waypoint, b.pathAt, b.pathGoal = 1, now, goal
	end
	local path = b.path
	if not path then
		return nil
	end
	while
		b.waypoint < #path
		and (
			HeroKit.flat(path[b.waypoint] - b.centre).Magnitude < CELL * 1.5
			or straight(g, b.centre, path[b.waypoint + 1])
		)
	do
		b.waypoint += 1
	end
	local toward = HeroKit.flat(path[b.waypoint] - b.centre)
	return if toward.Magnitude > 0.1 then toward else nil
end

-- Whether its coil may lie at `at`, going `way`: with nothing of the map standing up from the floor before it, and
-- while it `roams` not further out of the middle than it is (a hunt may lead it anywhere). Out of what it already lies
-- in it may always go (owner, 2026-11-27: stuck in the plateau it struck back at no one). When it may not, what stops
-- it, for the log.
local function free(b: Beast, at: Vector3, way: Vector3, roams: boolean): (boolean, string?)
	local outX, outZ = math.abs(at.X) > MIDDLE.X, math.abs(at.Z) > MIDDLE.Z
	if
		roams and ((outX and math.abs(at.X) > math.abs(b.centre.X)) or (outZ and math.abs(at.Z) > math.abs(b.centre.Z)))
	then
		return false, "middle"
	end
	local inside: { [BasePart]: boolean }? = nil
	for _, part in standing(b, at, way) do
		if not inside then
			inside = {}
			for _, there in standing(b, b.centre, way) do
				(inside :: { [BasePart]: boolean })[there] = true
			end
		end
		local from = part.Position
		if
			not (inside :: { [BasePart]: boolean })[part]
			or HeroKit.flat(at - from).Magnitude <= HeroKit.flat(b.centre - from).Magnitude
		then
			return false, `{if part.Parent then part.Parent.Name .. "." else ""}{part.Name}`
		end
	end
	return true
end

local function nameOf(model: Model?): string
	return if model then model.Name else "-"
end

-- Marks what it does (`b.doing`) on `target` in the game's log: when it changed, or REPORT_EVERY seconds went by.
local function report(b: Beast, target: Model?, now: number)
	local key = `{b.doing}|{nameOf(target)}`
	if (key == b.reportKey and now - b.reportedAt < REPORT_EVERY) or now - b.reportedAt < REPORT_GAP then
		return
	end
	local model = b.model
	local data: { [string]: any } = {
		target = nameOf(target),
		at = `{math.round(b.centre.X)},{math.round(b.centre.Z)}`,
		health = math.round((model:GetAttribute("Health") or 0) / (model:GetAttribute("MaxHealth") or 1) * 100),
		why = b.why,
	}
	if target then
		local position = target:GetPivot().Position
		local way = HeroKit.flat(position - b.centre)
		data.team = target:GetAttribute("Team")
		data.gap = math.round(way.Magnitude)
		data.off = math.round(HeroKit.flat(position - strikeAt(b, b.look)).Magnitude)
		data.rise = math.round(position.Y - ROOT_HEIGHT - b.centre.Y)
		if way.Magnitude > 0.1 then
			data.angle = math.round(math.deg(math.atan2(b.look:Cross(way.Unit).Y, b.look:Dot(way.Unit))))
		end
	end
	local struck = {}
	for name, hits in b.strikers do
		table.insert(struck, `{name}x{hits}`)
	end
	if #struck > 0 then
		table.sort(struck)
		data.struck = table.concat(struck, " ")
	end
	TraceService.mark("beast." .. b.doing, data)
	b.reportKey, b.reportedAt, b.strikers = key, now, {}
end

-- Its bite: on every hero where its head comes down, or round `at` when it snaps at one too close.
local function bite(b: Beast, at: Vector3?)
	local hit = {}
	for _, model in heroesNear(at or strikeAt(b, b.look), BITE.Radius) do
		local humanoid = living(model)
		if humanoid then
			local amount = math.round(Damage.mitigated(model, BITE.Damage, false, nil))
			hitEvent:FireAllClients(model, amount, model:GetPivot().Position, nil)
			ProgressService.hurtByWarden(model, b.model, "Beast")
			humanoid:TakeDamage(amount)
			table.insert(hit, `{model.Name}-{amount}`)
		end
	end
	local target = b.target
	b.misses = if #hit > 0 then 0 else b.misses + 1
	TraceService.mark("beast.hit", {
		hit = if #hit > 0 then table.concat(hit, " ") else "none",
		target = nameOf(target),
		off = if target and target.Parent
			then math.round(HeroKit.flat(target:GetPivot().Position - strikeAt(b, b.look)).Magnitude)
			else nil,
	})
end

-- It strikes: its Attack clip, and its bite once its head comes down (round `at` when it snaps at one too close).
local function startBite(b: Beast, now: number, at: Vector3?)
	local model = b.model
	b.bitAt = now
	b.nextBite = now + BITE.Every
	b.biting = now + BITE.Length
	model:SetAttribute("Look", b.look)
	b.sent = b.look
	model:SetAttribute("Bite", Workspace:GetServerTimeNow())
	task.delay(BITE.Hit, function()
		if model.Parent and model:GetAttribute("Phase") == "Fight" then
			bite(b, at)
		end
	end)
end

-- How far its coil gets along `path` before what stands stops it, in steps of 2 studs.
local function slides(b: Beast, path: Vector3): number
	local length = path.Magnitude
	if length <= 0.1 then
		return length
	end
	local way = path.Unit
	local done = 0
	while done < length do
		local further = math.min(done + 2, length)
		if not free(b, b.centre + way * further, way, false) then
			break
		end
		done = further
	end
	return done
end

-- Its slide back from a target too close at `goal`, so its head comes down where he stands: straight back, its head
-- swinging at most RECOIL_TURN towards him, else, with something behind it, back aslant or aside (RECOIL_WAYS off the
-- way to him; owner, 2026-11-27: backed against the cover it never struck). Nil when it has no room for any.
local RECOIL_WAYS = { 0, 25, -25, 50, -50, 75, -75, 100, -100 }
local function recoil(b: Beast, goal: Vector3, now: number): Recoil?
	local him = HeroKit.flat(goal - b.centre)
	local toHim = if him.Magnitude > 0.1 then him.Unit else b.look
	local angle = math.atan2(b.look:Cross(toHim).Y, b.look:Dot(toHim))
	local looks = { CFrame.Angles(0, math.clamp(angle, -RECOIL_TURN, RECOIL_TURN), 0):VectorToWorldSpace(b.look) }
	for _, off in RECOIL_WAYS do
		table.insert(looks, CFrame.Angles(0, math.rad(off), 0):VectorToWorldSpace(toHim))
	end
	for _, look in looks do
		local path = him - look * BITE.Reach
		local done = slides(b, path)
		if done >= path.Magnitude - 0.5 then
			return {
				from = b.centre,
				to = b.centre + path,
				look = b.look,
				turn = math.atan2(b.look:Cross(look).Y, b.look:Dot(look)),
				start = now,
				length = RECOIL_TIME + done / RECOIL_SPEED,
			}
		end
	end
	return nil
end

local function heroes(): { Hero }
	local all = {}
	for _, actor in Actors.all() do
		local character = Actors.character(actor)
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		local team = character and character:GetAttribute("Team")
		if character and root and root:IsA("BasePart") and humanoid and humanoid.Health > 0 and team then
			table.insert(all, { actor = actor, character = character, root = root, humanoid = humanoid, team = team })
		end
	end
	return all
end

-- The floor under `at`, from the map.
local function floorUnder(at: Vector3): Vector3
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { arena }
	local hit = Workspace:Raycast(at + Vector3.new(0, 2, 0), Vector3.new(0, -60, 0), params)
	return if hit then hit.Position else Vector3.new(at.X, 0, at.Z)
end

-- The key falls at `at`, for `team` alone to take, or (nil) for anyone.
local function dropKey(at: Vector3, team: string?)
	TraceService.mark("key.drop", { at = `{math.round(at.X)},{math.round(at.Z)}`, team = team or "any" })
	Workspace:SetAttribute("SerpentKey", "Dropped")
	Workspace:SetAttribute("SerpentKeySpot", floorUnder(at) + Vector3.new(0, KEY.Float, 0))
	Workspace:SetAttribute("SerpentKeyFor", team)
	Workspace:SetAttribute("SerpentKeyTeam", nil)
end

local function letKeyGo()
	local hero = keyCarrier
	if hero then
		hero.actor:SetAttribute("SerpentKey", nil)
		if hero.character.Parent then
			hero.character:SetAttribute("SerpentKey", nil)
		end
	end
	keyCarrier = nil
	Workspace:SetAttribute("SerpentKeyTeam", nil)
end

local function clearKey()
	letKeyGo()
	for _, name in { "SerpentKey", "SerpentKeySpot", "SerpentKeyFor", "SerpentKeyEnds" } do
		Workspace:SetAttribute(name, nil)
	end
end

local function takeKey(hero: Hero)
	TraceService.mark("key.take", { hero = hero.character.Name, team = hero.team, bot = not hero.actor:IsA("Player") })
	keyCarrier = hero
	hero.actor:SetAttribute("SerpentKey", true)
	hero.character:SetAttribute("SerpentKey", true)
	if not Workspace:GetAttribute("SerpentKeyEnds") then
		Workspace:SetAttribute("SerpentKeyEnds", Workspace:GetServerTimeNow() + KEY.Lasts)
	end
	Workspace:SetAttribute("SerpentKey", "Carried")
	Workspace:SetAttribute("SerpentKeySpot", nil)
	Workspace:SetAttribute("SerpentKeyFor", nil)
	Workspace:SetAttribute("SerpentKeyTeam", hero.team)
end

-- The key's life: gone when its time is up, falling where its carrier fell, taken by the nearest player's hero allowed
-- who touches it (within `Reach`, his feet near the floor under it); never by a bot's (Config.Beast).
local function keyStep()
	local state = Workspace:GetAttribute("SerpentKey")
	if not state then
		return
	end
	local ends = Workspace:GetAttribute("SerpentKeyEnds")
	if ends and Workspace:GetServerTimeNow() >= ends then
		TraceService.mark("key.expire", { state = state })
		clearKey()
		return
	end
	if state == "Carried" then
		local hero = keyCarrier
		if not hero then
			clearKey()
			return
		end
		local alive = hero.character.Parent ~= nil
			and Actors.character(hero.actor) == hero.character
			and hero.humanoid.Health > 0
		if not alive then
			local at = hero.root.Position
			TraceService.mark("key.fall", { hero = hero.character.Name, team = hero.team })
			letKeyGo()
			dropKey(at, nil)
		end
	elseif state == "Dropped" then
		local spot = Workspace:GetAttribute("SerpentKeySpot")
		if typeof(spot) ~= "Vector3" then
			return
		end
		local only = Workspace:GetAttribute("SerpentKeyFor")
		local floor = spot.Y - KEY.Float
		local nearest: Hero? = nil
		local best = KEY.Reach
		for _, hero in heroes() do
			local distance = HeroKit.flat(hero.root.Position - spot).Magnitude
			if
				hero.actor:IsA("Player")
				and (only == nil or hero.team == only)
				and distance <= best
				and math.abs(hero.root.Position.Y - ROOT_HEIGHT - floor) < 4
			then
				nearest, best = hero, distance
			end
		end
		if nearest then
			takeKey(nearest)
		end
	end
end

local function die(b: Beast)
	local model = b.model
	CollectionService:RemoveTag(model, "Combatant")
	model:SetAttribute("Health", 0)
	model:SetAttribute("DiedAt", Workspace:GetServerTimeNow())
	model:SetAttribute("Phase", "Dead")
	local killer = b.lastStriker
	local team = if killer then killer:GetAttribute("Team") else nil
	if team then
		model:SetAttribute("KillerTeam", team)
	end
	TraceService.mark("beast.dead", {
		by = nameOf(killer),
		team = team,
		released = b.released,
		lived = math.round(os.clock() - b.fightAt),
	})
	-- Its key is anyone's to take, as the Eye of the Herald is (owner, 2026-11-29).
	if not b.released then
		clearKey()
		dropKey(b.centre, nil)
	end
	task.delay(SETTINGS.Dying, function()
		if model.Parent then
			model:Destroy()
		end
	end)
end

-- Its blow on the Master: `amount` off his health, the damage shown as every hit's.
local function strike(b: Beast, amount: number)
	local master = b.master
	local humanoid = master and master:FindFirstChildOfClass("Humanoid")
	if not master or not humanoid or humanoid.Health <= 0 or not b.model.Parent then
		return
	end
	if b.model:GetAttribute("Phase") ~= "Fight" then
		return
	end
	hitEvent:FireAllClients(master, amount, master:GetPivot().Position, nil)
	humanoid:TakeDamage(amount)
end

-- Let loose: straight at the enemy Master through everything, the headbutt once its head reaches him, then its
-- bites; from the headbutt on it wanes.
local function charge(b: Beast, dt: number, now: number)
	local model, master = b.model, b.master
	if b.rammed then
		local health = (model:GetAttribute("Health") or 0) - RELEASE.Health * RELEASE.Decay * dt
		model:SetAttribute("Health", math.max(0, health))
	end
	local humanoid = master and master:FindFirstChildOfClass("Humanoid")
	if not master or not master.Parent or not humanoid or humanoid.Health <= 0 then
		return
	end
	local goal = master:GetPivot().Position
	local want = HeroKit.flat(goal - b.centre)
	if want.Magnitude < 0.1 then
		return
	end
	want = want.Unit
	local angle = math.atan2(b.look:Cross(want).Y, b.look:Dot(want))
	local turn = math.clamp(angle, -RELEASE.Turn * dt, RELEASE.Turn * dt)
	b.look = CFrame.Angles(0, turn, 0):VectorToWorldSpace(b.look)
	if math.acos(math.clamp(b.look:Dot(b.sent), -1, 1)) >= LOOK_STEP then
		b.sent = b.look
		model:SetAttribute("Look", b.look)
	end
	-- Its head comes down on his front. The headbutt starts on the way, as far off as it slithers while its head comes
	-- down, and it slithers on meanwhile, so its head strikes him as it reaches him (owner, 2026-12-03: it stopped first).
	local gap = HeroKit.flat(goal - b.centre).Magnitude - (BITE.Reach + (master:GetAttribute("Radius") or 3))
	local reach = if b.rammed then 0 else RELEASE.Speed * BITE.Hit
	local moving = false
	if gap > 0 and (now >= b.biting or now < b.lunging) and math.abs(angle) <= CRAWL_ANGLE then
		b.centre += b.look * math.min(RELEASE.Speed * dt, gap)
		moving = true
		b.body.CFrame = CFrame.lookAt(b.centre, b.centre + b.look) + Vector3.new(0, HEIGHT / 2, 0)
		if (b.centre - b.sentCentre).Magnitude >= CENTRE_STEP then
			b.sentCentre = b.centre
			model:SetAttribute("Centre", b.centre)
		end
	end
	if moving ~= b.moving then
		b.moving = moving
		model:SetAttribute("Centre", b.centre)
		b.sentCentre = b.centre
		model:SetAttribute("Moving", moving)
	end
	if gap <= reach and now >= b.nextBite and math.abs(angle) <= FACING then
		local ram = not b.rammed
		b.rammed = true
		b.nextBite = now + RELEASE.Every
		b.biting = now + BITE.Length
		if ram then
			b.lunging = now + BITE.Hit
		end
		model:SetAttribute("Look", b.look)
		b.sent = b.look
		local at = Workspace:GetServerTimeNow()
		if ram then
			model:SetAttribute("Ram", at)
		end
		model:SetAttribute("Bite", at)
		local blow = if ram then math.round(RELEASE.Ram * humanoid.MaxHealth) else RELEASE.Hit
		task.delay(BITE.Hit, strike, b, blow)
		TraceService.mark("beast.ram", { first = ram, blow = blow, team = model:GetAttribute("Team") })
	end
	b.doing = if moving then "charge" elseif gap > 0 then "chargeTurn" else "atMaster"
	b.why = nil
	report(b, master, now)
end

local function step(b: Beast, dt: number)
	local model = b.model
	if not model.Parent then
		current = nil
		return
	end
	local health = model:GetAttribute("Health") or 0
	if health <= 0 then
		current = nil
		die(b)
		return
	end
	if model:GetAttribute("Phase") ~= "Fight" then
		return
	end
	local now = os.clock()
	if b.released then
		charge(b, dt, now)
		return
	end
	local target = choose(b, now)
	if target then
		b.calmSince = now
	elseif b.hunting then
		circleHere(b)
	end
	b.hunting = target ~= nil
	if now >= b.nextGrowl then
		local every = if target then GROWL.Fight else GROWL.Calm
		b.nextGrowl = now + rng:NextNumber(every.Min, every.Max)
		model:SetAttribute("Growl", Workspace:GetServerTimeNow())
	end
	local goal = if target then target:GetPivot().Position else roamGoal(b)
	-- It turns and strikes to where he will be as its head comes down, walking on as he walks (owner, 2026-12-03: it
	-- bit where no one stood).
	local root = if target then target.PrimaryPart else nil
	local ahead = goal + (if root then HeroKit.flat(root.AssemblyLinearVelocity) * BITE.Hit else Vector3.zero)
	-- Right in its coils' middle he is straight before it.
	local aim = HeroKit.flat(goal - b.centre)
	if target and aim.Magnitude <= 0.1 then
		aim = b.look
	end
	-- A target closer than its head comes down, under its neck or in its coils, it jerks back from and strikes, once
	-- its bite is nearly ready; till then it lies still (owner, 2026-11-26: not as if he pushed it).
	local close = target ~= nil and HeroKit.flat(goal - b.centre).Magnitude < BITE.Reach - BITE.Radius
	-- With no room to slide back it snaps at him where he stands, once it faces him, and looks for room again a
	-- moment later (CORNER_RETRY).
	if not close then
		b.cornered = nil
	end
	local cornered = b.cornered
	if
		target
		and close
		and not b.recoil
		and now >= b.biting
		and now >= b.nextBite - RECOIL_TIME
		and not (cornered and now - cornered < CORNER_RETRY)
	then
		b.recoil = recoil(b, goal, now)
		b.cornered = if b.recoil then nil else now
	elseif not target then
		b.recoil = nil
	end
	local slide = b.recoil
	if target and slide then
		local t = math.min((now - slide.start) / slide.length, 1)
		local eased = 1 - (1 - t) ^ 3
		b.centre = slide.from:Lerp(slide.to, eased)
		b.look = CFrame.Angles(0, slide.turn * eased, 0):VectorToWorldSpace(slide.look)
		b.body.CFrame = CFrame.lookAt(b.centre, b.centre + b.look) + Vector3.new(0, HEIGHT / 2, 0)
		if (b.centre - b.sentCentre).Magnitude >= CENTRE_STEP then
			b.sentCentre = b.centre
			model:SetAttribute("Centre", b.centre)
		end
		if math.acos(math.clamp(b.look:Dot(b.sent), -1, 1)) >= LOOK_STEP then
			b.sent = b.look
			model:SetAttribute("Look", b.look)
		end
		if t >= 1 then
			b.recoil = nil
			model:SetAttribute("Centre", b.centre)
			b.sentCentre = b.centre
			if HeroKit.flat(goal - strikeAt(b, b.look)).Magnitude <= BITE.Radius then
				startBite(b, now)
				b.doing = "recoilBite"
			else
				b.nextBite = math.max(b.nextBite, now + RECOIL_REST)
				b.doing = "recoilMiss"
			end
		else
			b.doing = "recoil"
		end
		b.why = nil
		if b.moving then
			b.moving = false
			model:SetAttribute("Moving", false)
		end
		report(b, target, now)
		return
	end
	local want = HeroKit.flat(ahead - b.centre)
	local routed = if target then route(b, goal, now) else nil
	if routed then
		want = routed
	end
	local around = b.around
	if around and target and now < b.aroundTill then
		want = around
	else
		b.around = nil
	end
	local moving = false
	local doing, why = "still", nil
	if want.Magnitude > 0.1 then
		want = want.Unit
		local angle = math.atan2(b.look:Cross(want).Y, b.look:Dot(want))
		-- Right behind it, one way round, or it would waver between the two.
		if math.abs(angle) > math.pi - 0.05 then
			angle = math.pi
		end
		-- One too close and far round it it does not turn round for; its slide back swings it towards him. With no
		-- room for that it turns to him.
		if close and math.abs(angle) > RECOIL_HOLD and not b.cornered then
			angle = 0
		end
		local turn = math.clamp(angle, -SETTINGS.Turn * dt, SETTINGS.Turn * dt)
		b.look = CFrame.Angles(0, turn, 0):VectorToWorldSpace(b.look)
		if math.acos(math.clamp(b.look:Dot(b.sent), -1, 1)) >= LOOK_STEP then
			b.sent = b.look
			model:SetAttribute("Look", b.look)
		end
		-- It slithers after its target till its head comes down on him, and round its circle when it has none; not
		-- while it bites.
		local gap = if target then aim.Magnitude - BITE.Reach else math.huge
		local speed = if target then SETTINGS.Speed else SETTINGS.Roam.Speed
		doing = if now < b.biting then "biting" elseif close then "close" elseif gap <= 0 then "inReach" else "turn"
		if gap > 0 and now >= b.biting and math.abs(angle) <= CRAWL_ANGLE then
			local length = math.min(speed * dt, gap)
			local next = b.centre + b.look * length
			-- Hunting, it turns round what stands in its way and slithers on that way a while.
			if target and not b.around and not free(b, next, b.look, false) then
				for _, swerve in SWERVES do
					local side = CFrame.Angles(0, swerve, 0):VectorToWorldSpace(b.look)
					if free(b, b.centre + side * length, side, false) then
						b.around = side
						b.aroundTill = now + math.abs(swerve) / SETTINGS.Turn + AROUND
						break
					end
				end
			end
			local open, stop = free(b, next, b.look, target == nil)
			if open then
				b.centre = next
				moving = true
				doing = if not target then "roam" elseif b.around then "swerve" elseif routed then "path" else "chase"
				b.body.CFrame = CFrame.lookAt(b.centre, b.centre + b.look) + Vector3.new(0, HEIGHT / 2, 0)
				if (b.centre - b.sentCentre).Magnitude >= CENTRE_STEP then
					b.sentCentre = b.centre
					model:SetAttribute("Centre", b.centre)
				end
			else
				doing, why = if target then "blocked" else "roamBlocked", stop
			end
			if not open and not target and now - b.turnedAt >= TURN_BACK then
				-- The circle the other way round, away from what stopped it.
				b.turnedAt = now
				b.home = keepIn(b.centre * 2 - b.home)
			end
		end
	end
	if moving ~= b.moving then
		b.moving = moving
		model:SetAttribute("Centre", b.centre)
		b.sentCentre = b.centre
		model:SetAttribute("Moving", moving)
	end
	b.doing, b.why = if not target and doing == "turn" then "roamTurn" else doing, why
	if not target then
		local most = model:GetAttribute("MaxHealth") or SETTINGS.Health
		if now - b.calmSince >= SETTINGS.Calm and health < most then
			model:SetAttribute("Health", math.min(most, health + most * SETTINGS.Heal * dt))
		end
		report(b, nil, now)
		return
	end

	-- It strikes once its head would come down on him; it keeps turning to him till it does. Held up by what stands
	-- between them, it strikes once he is anywhere its head comes down (owner, 2026-11-27: on the plateau he was
	-- not struck back). Another it holds on to standing where its head comes down it strikes as well.
	local aimed = if moving then BITE.Aim else BITE.Radius
	local under = HeroKit.flat(ahead - strikeAt(b, b.look)).Magnitude <= aimed
	if now >= b.nextBite and not under then
		for _, other in heroesNear(strikeAt(b, b.look), BITE.Radius * 0.6) do
			if other ~= target and holds(b, other, now) then
				under = true
				break
			end
		end
	end
	if now >= b.nextBite and under then
		startBite(b, now)
		b.doing = "bite"
	elseif now >= b.nextBite and b.cornered and close then
		local him = HeroKit.flat(goal - b.centre)
		if him.Magnitude <= 0.1 or b.look:Dot(him.Unit) >= math.cos(FACING) then
			startBite(b, now, Vector3.new(goal.X, b.centre.Y, goal.Z))
			b.doing = "snap"
		end
	end
	report(b, target, now)
end

-- Its coil's middle from its pivot in its pivot's frame, flat, at its Scale (ReplicatedStorage.Beast's bounds).
local function coilOffset(): (Vector3, number)
	local template = ReplicatedStorage:FindFirstChild("Beast")
	if not template or not template:IsA("Model") then
		return Vector3.zero, 1
	end
	local box = template:GetBoundingBox()
	local offset = template:GetPivot():PointToObjectSpace(box.Position) * SETTINGS.Scale
	local front = template:GetAttribute("Front")
	return Vector3.new(offset.X, 0, offset.Z), if front == -1 then -1 else 1
end

-- There is only ever one: a new one takes the old one's place (on the test ground, TestBeast). Let loose by `release`,
-- it comes out beside its carrier, a little towards the Master it goes for.
local function come(map: Instance, release: Release?)
	came = true
	task.spawn(layGrid, map)
	local old = Workspace:FindFirstChild("Beast")
	if old then
		old:Destroy()
	end
	current = nil
	local hole, land
	local rumble, flight, wake = SETTINGS.Rumble, SETTINGS.Flight, SETTINGS.Wake
	local offset, front = coilOffset()
	if release then
		local way = HeroKit.flat(release.master:GetPivot().Position - release.from).Unit
		hole = floorUnder(release.from + Vector3.new(-way.Z, 0, way.X) * (SETTINGS.Hole + 4))
		hole = Vector3.new(hole.X, 0, hole.Z)
		land = hole + way * RELEASE.Leap
		rumble, flight, wake = RELEASE.Rumble, RELEASE.Flight, RELEASE.Wake
	else
		hole, land = arenaSpot(map, offset, front)
	end
	local way = HeroKit.flat(land - hole).Unit
	local b: Beast = {
		model = Instance.new("Model"),
		body = Instance.new("Part"),
		centre = land,
		map = map,
		home = land,
		turnedAt = 0,
		around = nil,
		aroundTill = 0,
		path = nil,
		waypoint = 1,
		pathAt = -math.huge,
		pathGoal = land,
		hunting = false,
		sentCentre = land,
		moving = false,
		biting = 0,
		lunging = 0,
		recoil = nil,
		front = front,
		look = way,
		sent = way,
		struck = {},
		lastStriker = nil,
		target = nil,
		calmSince = 0,
		nextBite = 0,
		nextGrowl = math.huge,
		released = release ~= nil,
		master = if release then release.master else nil,
		rammed = false,
		doing = "out",
		why = nil,
		strikers = {},
		reportKey = "",
		reportedAt = -math.huge,
		fightAt = os.clock(),
		watchFrom = land,
		watchAt = os.clock(),
		nearSince = nil,
		bitAt = os.clock(),
		misses = 0,
		switches = {},
		oddAt = {},
	}
	b.centre = land + facing(b, way):VectorToWorldSpace(offset)
	b.sentCentre = b.centre
	circleHere(b)

	local model, body = b.model, b.body
	model.Name = "Beast"
	body.Name = "Body"
	body.Anchored = true
	body.CanCollide = false
	body.CanQuery = false
	body.CanTouch = false
	body.Transparency = 1
	body.Size = Vector3.new(SETTINGS.Radius * 2, HEIGHT, SETTINGS.Radius * 2)
	body.CFrame = CFrame.lookAt(b.centre, b.centre + way) + Vector3.new(0, HEIGHT / 2, 0)
	body.Parent = model
	model.PrimaryPart = body
	local health = if release then RELEASE.Health else SETTINGS.Health
	model:SetAttribute("Beast", true)
	model:SetAttribute("Team", if release then release.team else "Neutral")
	model:SetAttribute("Released", if release then true else nil)
	model:SetAttribute("Radius", SETTINGS.Radius)
	model:SetAttribute("Health", health)
	model:SetAttribute("MaxHealth", health)
	model:SetAttribute("Hole", hole)
	model:SetAttribute("Land", land)
	model:SetAttribute("Centre", b.centre)
	model:SetAttribute("Look", way)
	model:SetAttribute("Rumble", rumble)
	model:SetAttribute("Flight", flight)
	model:SetAttribute("Burst", Workspace:GetServerTimeNow() + rumble)
	model:SetAttribute("Phase", "Rumble")
	model.Parent = Workspace
	TraceService.mark("beast.come", {
		hole = `{math.round(hole.X)},{math.round(hole.Z)}`,
		centre = `{math.round(b.centre.X)},{math.round(b.centre.Z)}`,
		team = if release then release.team else nil,
	})
	task.wait(rumble)
	if not model.Parent then
		return
	end
	model:SetAttribute("Phase", "Flying")
	task.wait(flight)
	if not model.Parent then
		return
	end
	model:SetAttribute("Phase", "Out")
	CollectionService:AddTag(model, "Combatant")
	current = b
	slam(land, if release then release.team else nil)
	task.wait(wake)
	if model.Parent and model:GetAttribute("Phase") == "Out" then
		b.calmSince = os.clock()
		b.fightAt = os.clock()
		b.nextGrowl = os.clock() + rng:NextNumber(GROWL.Fight.Min, GROWL.Fight.Max)
		model:SetAttribute("Phase", "Fight")
		TraceService.mark("beast.fight", { heroes = #heroesNear(b.centre, SETTINGS.Aggro) })
	end
end

local function enemyMaster(team: string): Model?
	for _, model in CollectionService:GetTagged("Combatant") do
		if model:IsA("Model") and model:GetAttribute("Master") and model:GetAttribute("Team") ~= team then
			local humanoid = model:FindFirstChildOfClass("Humanoid")
			if humanoid and humanoid.Health > 0 then
				return model
			end
		end
	end
	return nil
end

-- The key's carrier `actor` (a player or bot) lets the beast loose at the enemy Master: not while another beast is
-- about. Whether it came.
function BeastService.release(actor: Instance): boolean
	local hero = keyCarrier
	if not hero or hero.actor ~= actor or hero.humanoid.Health <= 0 or Workspace:GetAttribute("Winner") ~= nil then
		return false
	end
	local old = Workspace:FindFirstChild("Beast")
	if old and old:GetAttribute("Phase") ~= "Dead" then
		return false
	end
	local master = enemyMaster(hero.team)
	if not master then
		return false
	end
	local from = hero.root.Position
	TraceService.mark("key.release", { hero = hero.character.Name, team = hero.team })
	if actor:IsA("Player") then
		BadgeAwards.award(actor, "SerpentTamer")
	end
	clearKey()
	task.spawn(come, arena, { team = hero.team, from = from, master = master })
	return true
end

-- For the film mode (FilmService): the beast comes out of the arena's ground now, as at its time, in place of one about.
function BeastService.summon()
	task.spawn(come, arena)
end

-- For the film mode's siege (FilmService): the beast goes, so it keeps out of the fight.
function BeastService.clear()
	local model = Workspace:FindFirstChild("Beast")
	if model then
		model:Destroy()
	end
	current = nil
end

-- The fight's start, then `At` seconds, then the beast; on the test ground TestBeast's seconds after the first hero
-- stands there.
local function schedule(map: Instance, testing: boolean)
	local early = if RunService:IsStudio() then Workspace:GetAttribute("TestBeastAt") else nil
	local wait = if testing
		then Workspace:GetAttribute("TestBeast")
		elseif type(early) == "number" then early
		else SETTINGS.At
	if type(wait) ~= "number" then
		return
	end
	while Workspace:GetAttribute("MatchStart") == nil do
		task.wait(0.5)
	end
	local at = Workspace:GetAttribute("MatchStart") + wait
	local function heroOut(): boolean
		for _, model in CollectionService:GetTagged("Combatant") do
			if model:GetAttribute("Hero") and model:FindFirstChild("HumanoidRootPart") then
				return true
			end
		end
		return false
	end
	if testing then
		while not heroOut() do
			task.wait(0.25)
		end
		at = Workspace:GetServerTimeNow() + wait
	end
	while Workspace:GetServerTimeNow() < at do
		task.wait(0.25)
	end
	if Workspace:GetAttribute("Winner") == nil and not came then
		come(map)
	end
end

-- Marks in the game's log something odd it does ("beast.odd": `why`, with `data`), at most once every ODD_GAP seconds
-- for each `why`.
local function odd(b: Beast, why: string, now: number, data: { [string]: any })
	if now - (b.oddAt[why] or -math.huge) < ODD_GAP then
		return
	end
	b.oddAt[why] = now
	data.why = why
	data.doing = b.doing
	data.target = nameOf(b.target)
	data.at = `{math.round(b.centre.X)},{math.round(b.centre.Z)}`
	TraceService.mark("beast.odd", data)
end

-- Watches it for losing its way ("beast.odd"): stuck after a target out of reach, no bite on a target by it, bites
-- on no one, or changing whom it fights again and again.
local function watch(b: Beast)
	local now = os.clock()
	local target = b.target
	if not b.model.Parent or b.model:GetAttribute("Phase") ~= "Fight" or b.released or not target then
		b.watchFrom, b.watchAt, b.nearSince = b.centre, now, nil
		return
	end
	local gap = HeroKit.flat(target:GetPivot().Position - b.centre).Magnitude
	if gap <= BITE.Reach + BITE.Radius or (b.centre - b.watchFrom).Magnitude >= WATCH_STEP or b.recoil then
		b.watchFrom, b.watchAt = b.centre, now
	elseif now - b.watchAt >= WATCH_TIME then
		odd(b, "stuck", now, { gap = math.round(gap), blocked = b.why, seconds = math.round(now - b.watchAt) })
		b.watchFrom, b.watchAt = b.centre, now
	end
	if gap > NEAR then
		b.nearSince = nil
	elseif not b.nearSince then
		b.nearSince = now
	elseif now - b.nearSince >= NO_BITE and now - b.bitAt >= NO_BITE then
		odd(b, "noBite", now, {
			gap = math.round(gap),
			off = math.round(HeroKit.flat(target:GetPivot().Position - strikeAt(b, b.look)).Magnitude),
			seconds = math.round(now - b.bitAt),
		})
	end
	if b.misses >= MISSES then
		odd(b, "misses", now, { misses = b.misses })
		b.misses = 0
	end
	while b.switches[1] and now - b.switches[1] > SWITCH_TIME do
		table.remove(b.switches, 1)
	end
	if #b.switches >= SWITCHES then
		odd(b, "flap", now, { switches = #b.switches })
		table.clear(b.switches)
	end
end

export type Layout = {
	map: Folder,
}

function BeastService.start(layout: Layout)
	arena = layout.map
	hitEvent = ReplicatedStorage:WaitForChild("Net"):WaitForChild("HeroHit") :: RemoteEvent
	Remote.event("SerpentRelease", 2, function(player)
		BeastService.release(player)
	end)
	task.spawn(function()
		while true do
			keyStep()
			task.wait(0.1)
		end
	end)
	CombatService.beastStruck = function(character: Model)
		local b = current
		if b then
			b.struck[character] = os.clock()
			b.strikers[character.Name] = (b.strikers[character.Name] or 0) + 1
			b.lastStriker = character
			b.target = b.target or character
			b.calmSince = os.clock()
		end
	end
	RunService.Heartbeat:Connect(function(dt)
		local b = current
		if b then
			step(b, dt)
			watch(b)
		end
	end)

	local testing = TestGround.on()
	task.spawn(schedule, layout.map, testing)
	-- On the test ground every new TestBeast brings it again that many seconds later, to be watched once more.
	if testing then
		Workspace:GetAttributeChangedSignal("TestBeast"):Connect(function()
			came = true
			local old = Workspace:FindFirstChild("Beast")
			if old then
				old:Destroy()
			end
			current = nil
			local wait = Workspace:GetAttribute("TestBeast")
			if type(wait) == "number" then
				task.delay(wait, come, layout.map)
			end
		end)
	end
end

return BeastService
