-- The geometry of the heroes' kits (Config.Heroes[hero].Kit), the same on the server, which decides every hit, and on
-- the client, which shows where it will land.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local Config = require(script.Parent.Config)

local HeroKit = {}

function HeroKit.flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

-- Where an enemy hero or minion `target` held against a charging hero stands (a kit's Carry, CombatService): its
-- "Held" ObjectValue names the hero, its Ahead attribute how far before his middle it is held and its Side how far
-- to his right, short of any wall between (the arena's invisible bounds too). The point over the ground (at
-- `height`) and the hero's facing, or nil when it is not held.
function HeroKit.heldAt(target: Instance, height: number): (Vector3?, Vector3?)
	local tag = target:FindFirstChild("Held")
	local by = tag and tag:IsA("ObjectValue") and tag.Value
	local root = by and by:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not tag or not root then
		return nil, nil
	end
	local look = HeroKit.flat(root.CFrame.LookVector)
	look = if look.Magnitude > 0.01 then look.Unit else Vector3.zAxis
	local side = tag:GetAttribute("Side") or 0
	local ignore = HeroKit.leapIgnore()
	local at = HeroKit.dashEnd(root.Position, look, tag:GetAttribute("Ahead") or 3, ignore)
	if math.abs(side) > 0.05 then
		at = HeroKit.dashEnd(at, look:Cross(Vector3.yAxis) * math.sign(side), math.abs(side), ignore)
	end
	return Vector3.new(at.X, height, at.Z), look
end

-- The times a Throw lets go, in order, in seconds from the cast: its `Releases`, or its one `Release`, its motion
-- played at its `Speed`.
function HeroKit.releases(kit: any): { number }
	local speed = kit.Speed or 1
	local times = {}
	for i, time in kit.Releases or { kit.Release } do
		times[i] = time / speed
	end
	return times
end

-- How high an Ascend (`kit`) holds the hero above where he cast it, `t` seconds after: easing up from RiseStart to
-- RiseEnd, hanging at Rise, and easing down from Fall to Land; with `Dive` falling ever faster till he hits the ground.
-- With `Flaps` (seconds) each beat of his wings lifts him an equal share, eased up from it to the next beat (the last
-- to RiseEnd), so he rises in surges.
function HeroKit.lift(kit: any, t: number): number
	local function ease(a: number): number
		a = math.clamp(a, 0, 1)
		return a * a * (3 - 2 * a)
	end
	if t < kit.Fall then
		if kit.Flaps then
			local up = 0
			for i, at in kit.Flaps do
				local nextAt = kit.Flaps[i + 1] or kit.RiseEnd
				up += ease((t - at) / (nextAt - at)) / #kit.Flaps
			end
			return kit.Rise * up
		end
		return kit.Rise * ease((t - kit.RiseStart) / (kit.RiseEnd - kit.RiseStart))
	end
	local fall = math.clamp((t - kit.Fall) / (kit.Land - kit.Fall), 0, 1)
	return kit.Rise * (1 - if kit.Dive then fall * fall else ease(fall))
end

-- How far along from where he leapt to where he lands a leap that lifts him (`kit`, its Rise) has carried him over
-- the ground, `along` the share of its time from its Takeoff to its Land: eased in and out, or with `Dive` ever faster
-- as he falls, so a dive from his hang goes straight at the spot.
function HeroKit.leapAlong(kit: any, along: number): number
	along = math.clamp(along, 0, 1)
	return if kit.Dive then along * along else along * along * (3 - 2 * along)
end

-- Whether the hits of `kit` go where the crosshair points as each lands or leaves his hand rather than where it
-- pointed at the cast, so turning while the attack plays hits whoever he turns to: every swing, throw, shot and sweep
-- does. A leap lands on, and a strike from the sky falls on, the spot chosen at its cast and a dash keeps its path;
-- only a dash's shot follows.
function HeroKit.follows(kit: any): boolean
	if kit.Kind == "Leap" or kit.Kind == "Strike" or kit.Kind == "Rain" then
		return false
	elseif kit.Kind == "Dash" then
		return kit.Shot ~= nil
	end
	return true
end

-- The flat direction from `from` towards `to`; `fallback` when they stand on one spot.
function HeroKit.direction(from: Vector3, to: Vector3, fallback: Vector3): Vector3
	local offset = HeroKit.flat(to - from)
	if offset.Magnitude < 0.05 then
		return HeroKit.flat(fallback).Unit
	end
	return offset.Unit
end

-- Where a hero's projectiles leave him and his strikes are measured from, his root part at `root`: a little above it.
function HeroKit.muzzle(root: Vector3): Vector3
	return root + Vector3.new(0, 0.6, 0)
end

-- The direction from `from` towards `to`, upwards and downwards as well as round, as every swing, shot and throw goes
-- where the player looks (owner, 2026-10-29); `fallback` when they are on one spot.
function HeroKit.aimDirection(from: Vector3, to: Vector3, fallback: Vector3): Vector3
	local offset = to - from
	if offset.Magnitude < 0.05 then
		return fallback.Unit
	end
	return offset.Unit
end

-- The point of an upright target's axis, through `position` from the height `bottom` to `top`, nearest to the line
-- from `origin` along the unit `direction` (or to `origin` where the target stands behind it).
function HeroKit.axisPoint(origin: Vector3, direction: Vector3, position: Vector3, bottom: number, top: number): Vector3
	local w = origin - Vector3.new(position.X, 0, position.Z)
	local tilt = direction.Y
	local square = 1 - tilt * tilt
	local height = if square > 1e-4 then (w.Y - tilt * direction:Dot(w)) / square else origin.Y
	height = math.clamp(height, bottom, top)
	local point = Vector3.new(position.X, height, position.Z)
	if (point - origin):Dot(direction) < 0 then
		point = Vector3.new(position.X, math.clamp(origin.Y, bottom, top), position.Z)
	end
	return point
end

-- Whether a target of `radius` at `position` is in the cone from `origin` along `direction`, `range` studs to the
-- target's edge and `angle` degrees wide (360 all round). Given the heights the target reaches from `bottom` to `top`,
-- the cone points where `direction` does, up and down too, measured to the point of the target's upright axis nearest
-- its line; without them it lies flat.
function HeroKit.inCone(
	origin: Vector3,
	direction: Vector3,
	range: number,
	angle: number,
	position: Vector3,
	radius: number,
	bottom: number?,
	top: number?
): boolean
	local offset = HeroKit.flat(position - origin)
	if bottom and top then
		local point = if angle >= 360
			then Vector3.new(position.X, math.clamp(origin.Y, bottom, top), position.Z)
			else HeroKit.axisPoint(origin, direction, position, bottom, top)
		offset = point - origin
	end
	local distance = offset.Magnitude
	if distance - radius > range then
		return false
	end
	if angle >= 360 or distance <= radius + 0.5 then
		return true
	end
	local spread = math.rad(angle / 2) + math.asin(math.clamp(radius / distance, 0, 1))
	return math.acos(math.clamp(offset.Unit:Dot(direction), -1, 1)) <= spread
end

-- The nearest distance from the flat point `p` to the flat segment from `a` to `b`, and how far along it that is (0-1).
function HeroKit.segmentDistance(a: Vector3, b: Vector3, p: Vector3): (number, number)
	local ab, ap = HeroKit.flat(b - a), HeroKit.flat(p - a)
	local length = ab:Dot(ab)
	local t = if length > 0 then math.clamp(ap:Dot(ab) / length, 0, 1) else 0
	return (ap - ab * t).Magnitude, t
end

-- A fighter as every hit sees it: where it stands, how wide it is, and the heights its body reaches from `bottom` to
-- `top`.
export type Body = { position: Vector3, radius: number, bottom: number, top: number }

-- The body of a minion's root part (Workspace.Minions) or a Combatant model. `extents` keeps a model's heights round
-- its pivot as first measured, as its bounding box moves with its animation.
function HeroKit.body(instance: Instance, extents: { [Model]: { number } }?): Body?
	if instance:IsA("BasePart") then
		local position = instance.Position
		local half = Config.Minions.Height / 2
		return {
			position = position,
			radius = Config.Minions.Radius,
			bottom = position.Y - half,
			top = position.Y + half,
		}
	elseif instance:IsA("Model") then
		local position = instance:GetPivot().Position
		local extent = extents and extents[instance]
		if not extent then
			local box, size = instance:GetBoundingBox()
			extent = { box.Position.Y - size.Y / 2 - position.Y, box.Position.Y + size.Y / 2 - position.Y }
			if extents then
				extents[instance] = extent
			end
		end
		return {
			position = position,
			radius = instance:GetAttribute("Radius") or 1.5,
			bottom = position.Y + extent[1],
			top = position.Y + extent[2],
		}
	end
	return nil
end

-- Where a projectile leaves a hero whose muzzle (HeroKit.muzzle) is at `muzzle`, flying along `direction`.
function HeroKit.shotOrigin(muzzle: Vector3, direction: Vector3): Vector3
	return muzzle + direction * 1.5
end
-- Where along its way from `from` to `to` (0-1) a projectile `width` studs wide touches `body`, if it does: within its
-- width of the body's edge, at a height the body reaches.
function HeroKit.shotTouch(from: Vector3, to: Vector3, width: number, body: Body): number?
	local distance, along = HeroKit.segmentDistance(from, to, body.position)
	local height = from.Y + (to.Y - from.Y) * along
	local half = width / 2
	if distance <= body.radius + half and height >= body.bottom - half and height <= body.top + half then
		return along
	end
	return nil
end

-- Whether a bullet flying from `from` to `to` goes through the part `head` (a Snipe's `Headshot`): the head itself,
-- not a height on the body, so a hat, a hood or a weapon held up does not count (owner, 2026-11-04). Asked on the
-- shooter's client, where the head is where it is drawn (CombatService's headChecks). The bullet's own line, not its
-- Width: that wide (a stud) it would graze the chin from the upper chest, while the rifle's round is a thin streak
-- (GunEffects).
local headRay = RaycastParams.new()
headRay.FilterType = Enum.RaycastFilterType.Include

function HeroKit.headshot(from: Vector3, to: Vector3, head: BasePart): boolean
	headRay.FilterDescendantsInstances = { head }
	return Workspace:Raycast(from, to - from, headRay) ~= nil
end

-- Whether `hit`, one of a hero's combo hits (Kit.M1.Hits), struck from a hero whose root part is at `root` towards
-- `aim` (`facing` when he aims at himself), reaches `body`: a swing as CombatService's strikeCone measures it, a shot
-- anywhere on the way it flies as its stepProjectiles does. Walls in a shot's way are left to the caller.
function HeroKit.hitReaches(hit: any, root: Vector3, aim: Vector3, facing: Vector3, body: Body): boolean
	local muzzle = HeroKit.muzzle(root)
	local direction = HeroKit.aimDirection(muzzle, aim, facing)
	if not hit.ProjectileSpeed then
		return HeroKit.inCone(
			muzzle,
			direction,
			hit.Range,
			hit.Angle,
			body.position,
			body.radius,
			body.bottom,
			body.top
		)
	end
	local from = HeroKit.shotOrigin(muzzle, direction)
	return HeroKit.shotTouch(from, from + direction * hit.Range, hit.Width, body) ~= nil
end

-- A fighter a hit may strike, with its body.
export type Foe = { instance: Instance, body: Body }

-- Every living fighter not of `team` that hits strike: the minions (their root parts in Workspace.Minions) and the
-- Combatants (heroes, Masters). `extents` as for HeroKit.body.
function HeroKit.foes(team: string, extents: { [Model]: { number } }?): { Foe }
	local found = {}
	local minions = Workspace:FindFirstChild("Minions")
	if minions then
		for _, root in minions:GetChildren() do
			if root:IsA("BasePart") and root:GetAttribute("Team") ~= team and not root:GetAttribute("Dead") then
				table.insert(found, { instance = root, body = HeroKit.body(root) :: Body })
			end
		end
	end
	for _, model in CollectionService:GetTagged("Combatant") do
		if model:IsA("Model") and model:GetAttribute("Team") ~= team then
			local humanoid = model:FindFirstChildOfClass("Humanoid")
			if if humanoid then humanoid.Health > 0 else (model:GetAttribute("Health") or 0) > 0 then
				table.insert(found, { instance = model, body = HeroKit.body(model, extents) :: Body })
			end
		end
	end
	return found
end

-- Whether a swing from `origin` along `direction`, `range` studs to the target's edge and `angle` degrees wide (360
-- all round), strikes `body`, at the heights its body reaches.
function HeroKit.swingStrikes(origin: Vector3, direction: Vector3, range: number, angle: number, body: Body): boolean
	return HeroKit.inCone(origin, direction, range, angle, body.position, body.radius, body.bottom, body.top)
end

-- Whether a leap's landing at `landing` strikes `body`: within `radius` studs of its edge, all round.
function HeroKit.landingStrikes(landing: Vector3, radius: number, body: Body): boolean
	return HeroKit.flat(body.position - landing).Magnitude - body.radius <= radius
end

-- How fast a weapon that flies itself (Projectile.Returns) comes back into the hand, against its speed out: the same
-- on the server, which strikes with it on the way back (a shot's `Back`), and on the clients, which draw it.
HeroKit.RETURN_SPEED = 0.8

-- Whether `character`'s hero's projectiles fly on through the ground, walls and everything else in their way
-- (Config's Projectile.ThroughAll).
function HeroKit.throughAll(character: Model): boolean
	local settings = Config.Heroes[character:GetAttribute("Hero") or ""]
	return settings ~= nil and settings.Projectile ~= nil and settings.Projectile.ThroughAll == true
end

-- Within how many studs a seeking shot turns twice as hard, and harder still nearer.
local SEEK_CLOSE = 12

-- A seeking shot's way (a Throw's `Seek`) flying along `direction` from `from`, turned towards `to` over `dt` seconds
-- at `turn` radians a second, turning harder the nearer it is so it cannot circle round its enemy: the same on the
-- server, which strikes with it, and on the clients, which draw it.
function HeroKit.seek(direction: Vector3, from: Vector3, to: Vector3, turn: number, dt: number): Vector3
	local want = to - from
	local distance = want.Magnitude
	if distance < 0.05 then
		return direction
	end
	want = want.Unit
	local most = turn * dt * (1 + SEEK_CLOSE / math.max(distance, 1))
	local angle = math.acos(math.clamp(direction:Dot(want), -1, 1))
	if angle <= most then
		return want
	end
	local axis = direction:Cross(want)
	if axis.Magnitude < 1e-4 then
		axis = Vector3.yAxis
	end
	return CFrame.fromAxisAngle(axis.Unit, most):VectorToWorldSpace(direction)
end

-- Which of `count` seeking shots goes at which of `targets` (nearest first): one each while there are enough, round
-- again from the nearest when there are fewer (two of three at the nearer of two, all at one); none when there is none.
function HeroKit.seekShare<T>(targets: { T }, count: number): { T? }
	local share = {}
	for n = 1, count do
		share[n] = if #targets > 0 then targets[(n - 1) % #targets + 1] else nil
	end
	return share
end

-- The directions of a fan of `count` projectiles over `spread` degrees round `direction` (round the vertical).
function HeroKit.fan(direction: Vector3, count: number, spread: number): { Vector3 }
	local directions = {}
	for n = 1, count do
		local offset = if count > 1 then -spread / 2 + spread * (n - 1) / (count - 1) else 0
		table.insert(directions, CFrame.fromAxisAngle(Vector3.yAxis, math.rad(offset)):VectorToWorldSpace(direction))
	end
	return directions
end

-- Where a Throw's (`kit`) `n`th release goes, aimed along `direction`: turned round the vertical by its `Turns` (degrees
-- to his right) where its motion swings his weapon across as it lets go.
function HeroKit.turned(kit: any, n: number, direction: Vector3): Vector3
	local turn = kit.Turns and kit.Turns[n]
	return if turn
		then CFrame.fromAxisAngle(Vector3.yAxis, math.rad(-turn)):VectorToWorldSpace(direction)
		else direction
end

-- Where combo `kit`'s hit `hit` starts and ends in its clip of `duration` seconds, at speed 1, `following` on from the
-- last hit or not; and whether it is cut out of one clip with the others (its `From` and `Until`), playing only its
-- own part of it, from its `Again` instead when the combo comes round to it (past the clip's lead-in from standing,
-- where the last hit left him). Else it starts part-way in following on (the kit's `Follow`, the weapon still up)
-- and plays to the clip's end.
function HeroKit.comboPart(kit: any, hit: any, following: boolean, duration: number): (number, number, boolean)
	if hit.From or hit.Until or hit.Again then
		return if following and hit.Again then hit.Again else hit.From or 0, hit.Until or duration, true
	end
	return if following and kit.Follow then kit.Follow else 0, duration, false
end

-- When a Flurry (`kit`) has struck for the last time, seconds into it: its last hit, pulse or the end of its beam. He
-- may act again just after (owner, 2026-11-06), as after every other ability, or as the motion ends if that comes
-- first; the rest of its motion plays out unless he does.
function HeroKit.flurryEnd(kit: any): number
	local last = kit.Hits[#kit.Hits]
	if kit.Pulses then
		last = math.max(last, kit.Pulses[#kit.Pulses])
	end
	if kit.Beam then
		last = math.max(last, kit.Beam.To)
	end
	return last
end

-- What one strike of a Flurry (`kit`) at `time` seconds into it reaches: a sweep along the crosshair (Range, Angle),
-- or from its Slam on the slam all round him (SlamRadius); and whether it is the slam.
function HeroKit.flurryStrike(kit: any, time: number): (number, number, boolean)
	local slam = kit.Slam ~= nil and time >= kit.Slam
	return if slam then kit.SlamRadius else kit.Range, if slam then 360 else kit.Angle, slam
end

-- Whether `instance` is a hero, a player's or a bot's (not a minion, Master or beast).
function HeroKit.hero(instance: Instance): boolean
	return instance:IsA("Model") and instance:GetAttribute("Hero") ~= nil
end

-- Which of the enemies a Zap flurry's (`kit`) `hit`th shock (from 1) reaches, `instances` at `positions`, it strikes
-- (an index into them), seen from `origin`: the nearest `kit.Targets` of them take its shocks in turn, nearest first,
-- so one enemy takes them all and two share them, the nearer taking the extra one. Heroes only while it reaches one
-- (owner, 2026-12-09: Brontar's shocks went to the minions by the hero). Nil when it reaches no one.
function HeroKit.zapTarget(
	kit: any,
	hit: number,
	origin: Vector3,
	positions: { Vector3 },
	instances: { Instance }
): number?
	local heroes = false
	for _, instance in instances do
		heroes = heroes or HeroKit.hero(instance)
	end
	local order = {}
	for i in positions do
		if not heroes or HeroKit.hero(instances[i]) then
			table.insert(order, i)
		end
	end
	if #order == 0 then
		return nil
	end
	table.sort(order, function(a, b)
		return (positions[a] - origin).Magnitude < (positions[b] - origin).Magnitude
	end)
	return order[(hit - 1) % math.min(#order, kit.Targets or #order) + 1]
end

-- Whether a projectile bursting at `at` strikes `body`: within `reach` studs of its edge round, and of its heights.
function HeroKit.burstStrikes(at: Vector3, reach: number, body: Body): boolean
	return HeroKit.flat(body.position - at).Magnitude <= reach + body.radius
		and at.Y >= body.bottom - reach
		and at.Y <= body.top + reach
end

-- A projectile's way: where it leaves and where it stops (at the end of its range, or a wall the caller found).
export type Shot = { from: Vector3, to: Vector3 }

-- The ways of the projectiles of a Throw or an Ascend (`kit`) cast by a hero whose root part is at `root` towards `aim`
-- (`facing` when he aims at himself): each fan's projectiles from where he lets them go (an Ascend's from where it has
-- lifted him), as far as they fly; of one whose releases turn (`Turns`), each release's.
function HeroKit.shots(kit: any, root: Vector3, aim: Vector3, facing: Vector3): { Shot }
	if kit.Kind == "Ascend" then
		root += Vector3.new(0, HeroKit.lift(kit, kit.Release), 0)
	end
	local muzzle = HeroKit.muzzle(root)
	local aimed = HeroKit.aimDirection(muzzle, aim, facing)
	local ways = {}
	for n = 1, if kit.Turns then #kit.Turns else 1 do
		for _, direction in HeroKit.fan(HeroKit.turned(kit, n, aimed), kit.Count or 1, kit.Spread or 0) do
			local from = HeroKit.shotOrigin(muzzle, direction)
			table.insert(ways, { from = from, to = from + direction * kit.Range })
		end
	end
	return ways
end

-- Where an ability (`kit`) aimed now by a hero whose root part is at `root`, `height` studs above the ground, towards
-- `aim` (`facing` when he aims at himself) would land and fly: a leap's landing, or its projectiles' ways up to the
-- first wall in each (rays that pass through `exclude`, HeroKit.leapIgnore).
function HeroKit.aimed(
	kit: any,
	root: Vector3,
	aim: Vector3,
	facing: Vector3,
	height: number,
	exclude: { Instance }
): (Vector3?, { Shot }?)
	if kit.Kind == "Leap" or kit.Kind == "Strike" or kit.Kind == "Rain" then
		return HeroKit.leapLanding(root, aim, kit.Range, height, exclude), nil
	elseif kit.Kind == "Throw" or kit.Kind == "Ascend" then
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.FilterDescendantsInstances = exclude
		local ways = HeroKit.shots(kit, root, aim, facing)
		for _, way in ways do
			local wall = Workspace:Raycast(way.from, way.to - way.from, params)
			if wall then
				way.to = wall.Position
			end
		end
		return nil, ways
	end
	return nil, nil
end

-- Whether an ability aimed now (a Leap, Throw, Flurry or Ascend, `kit`) strikes `body` where it stands, as
-- CombatService.act lands it: a leap's ring round `landing`, the projectiles' `shots` (both HeroKit.aimed), or the
-- flurry's sweeps and slam from the hero's root part at
-- `root` towards `aim`; a projectile with a Blast also bursts where it stops.
function HeroKit.abilityStrikes(
	kit: any,
	root: Vector3,
	aim: Vector3,
	facing: Vector3,
	landing: Vector3?,
	shots: { Shot }?,
	body: Body
): boolean
	if kit.Kind == "Leap" or kit.Kind == "Strike" or kit.Kind == "Rain" then
		return landing ~= nil and HeroKit.landingStrikes(landing, kit.Radius, body)
	elseif kit.Kind == "Throw" or kit.Kind == "Ascend" then
		for _, shot in shots or {} do
			if
				HeroKit.shotTouch(shot.from, shot.to, kit.Width, body)
				or (kit.Blast and HeroKit.burstStrikes(shot.to, kit.Blast, body))
			then
				return true
			end
		end
		return false
	elseif kit.Kind == "Flurry" then
		local muzzle = HeroKit.muzzle(root)
		local direction = HeroKit.aimDirection(muzzle, aim, facing)
		for _, time in kit.Hits do
			local range, angle = HeroKit.flurryStrike(kit, time)
			if HeroKit.swingStrikes(muzzle, direction, range, angle, body) then
				return true
			end
		end
	end
	return false
end

-- Where a dash from `from` (the root part) `range` studs along the flat `direction` ends: short of the first wall in
-- its way, at the same height (falling afterwards is left to the hero's physics).
function HeroKit.dashEnd(from: Vector3, direction: Vector3, range: number, exclude: { Instance }): Vector3
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = exclude
	local wall = Workspace:Spherecast(from, 1.1, direction * range, params)
	local distance = if wall then math.max(0, wall.Distance - 0.5) else range
	return from + direction * distance
end

-- What the rays of a leap pass through: everyone who fights, and the clients' effects.
function HeroKit.leapIgnore(): { Instance }
	local ignore: { Instance } = {}
	for _, name in { "Minions", "Effects", "MinionViews" } do
		local folder = Workspace:FindFirstChild(name)
		if folder then
			table.insert(ignore, folder)
		end
	end
	for _, model in CollectionService:GetTagged("Combatant") do
		table.insert(ignore, model)
	end
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(ignore, player.Character)
		end
	end
	return ignore
end

-- How high a leap clears above the root part, so it goes over what stands low (the spawn pads, crates, low cover)
-- and onto the bases' daises; how far above or below where he leapt from he may land; and the steepest ground (the
-- up-pointing share of its normal) he lands on.
local LEAP_LIFT = 7
local LEAP_UP, LEAP_DOWN = 9, 14
local LEAP_FLAT = 0.7
-- How far down a hero in the air (a jump pad's flight) looks for the ground he aims from.
local AIR_DEPTH = 200
-- He lands only where he can stand: the ground this far round the spot on each side lies within FOOTING_STEP of it,
-- so not on a shrub, a statue's head or a brazier.
local FOOTING, FOOTING_STEP = 1.5, 2.5
local FOOTING_SIDES = {
	Vector3.new(FOOTING, 0, 0),
	Vector3.new(-FOOTING, 0, 0),
	Vector3.new(0, 0, FOOTING),
	Vector3.new(0, 0, -FOOTING),
}

-- Where a hero whose root part is at `from`, `height` studs above the ground, would stand on the ground below him:
-- `from` itself unless he is in the air (a jump pad's flight). `exclude` are the instances the ray ignores.
function HeroKit.grounded(from: Vector3, height: number, exclude: { Instance }): Vector3
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = exclude
	params.RespectCanCollide = true
	local floor = Workspace:Raycast(from, Vector3.new(0, -AIR_DEPTH, 0), params)
	if floor and floor.Position.Y < from.Y - height - 1 then
		return Vector3.new(from.X, floor.Position.Y + height, from.Z)
	end
	return from
end

-- Where a hero whose root part is at `from`, `height` studs above the ground, lands when leaping towards `aim` at most
-- `range` studs: the furthest spot on that line he can clear at the leap's height, with ground below it no more than
-- LEAP_UP above or LEAP_DOWN below where he stands; without such a spot he still goes that way along the ground until
-- something stops him (HeroKit.dashEnd). In the air he aims as from where he would stand on the ground below him, so
-- a leap brings him down and a strike or a rain falls on the ground. `exclude` are the instances the rays ignore
-- (characters, minions).
function HeroKit.leapLanding(from: Vector3, aim: Vector3, range: number, height: number, exclude: { Instance }): Vector3
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = exclude
	params.RespectCanCollide = true
	from = HeroKit.grounded(from, height, exclude)
	local direction = HeroKit.direction(from, aim, Vector3.zAxis)
	local distance = math.min(range, HeroKit.flat(aim - from).Magnitude)
	local ground = from.Y - height
	-- Up first, as far as nothing overhead stops him.
	local roof = Workspace:Spherecast(from, 1.1, Vector3.new(0, LEAP_LIFT, 0), params)
	local top = from + Vector3.new(0, if roof then math.max(0, roof.Distance - 0.5) else LEAP_LIFT, 0)
	local depth = (top.Y - ground) + LEAP_DOWN + 1
	local d = distance
	while d > 0.5 do
		local spot = top + direction * d
		local wall = Workspace:Spherecast(top, 1.1, direction * d, params)
		if not wall then
			local below = Workspace:Raycast(spot, Vector3.new(0, -depth, 0), params)
			if below and below.Normal.Y >= LEAP_FLAT then
				local rise = below.Position.Y - ground
				local steady = true
				for _, side in FOOTING_SIDES do
					local foot = Workspace:Raycast(spot + side, Vector3.new(0, -depth, 0), params)
					if not foot or math.abs(foot.Position.Y - below.Position.Y) > FOOTING_STEP then
						steady = false
						break
					end
				end
				if steady and rise <= LEAP_UP and rise >= -LEAP_DOWN then
					return Vector3.new(spot.X, below.Position.Y + height, spot.Z)
				end
			end
		end
		d -= 1
	end
	return HeroKit.dashEnd(from, direction, distance, exclude)
end

return HeroKit
