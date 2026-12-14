-- The film mode for the trailer (Config.Film; owner, 2026-12-10), for the accounts of Config.Film.Owners alone, in
-- the real game, filmed with a screen recording (Tools/film.py). Its key (Toggle) turns it on and off; it stays on
-- through teleports (a teleport setting). While on, nothing of the interface shows (our screens, Roblox's own, the
-- mouse, the bars and numbers over heads, the prompts, the tips' way), no music plays (Preferences.silence: the sounds
-- do), and the player counts as active (LeaverService). Next plays the next shot of the place's list (after its last
-- the first), Again the last once more, All every next one in turn; after a shot the camera holds its last frame.
-- Roblox's own buttons at the top no script can hide (Tools/film.py cuts them off). Each shot is marked in the
-- game's log ("film.shot"), by which Tools/film.py cuts the recording apart. Only the heroes of Config.Film.Cast are
-- filmed; in a match it is on in from the start its owner plays no hero, a bot plays his place (FilmService). In the
-- lobby each in turn transforms on the podium (Lobby.Showcase, with its flash and his name across the screen). In a
-- match, in this order, as some change the match: Mortael's leap at the camera in slow motion, three takes, while the
-- arena is still empty; the heroes on their pads after the cards (the
-- server holds them there, FilmService) one after another along each team's row, then each up close; a fly-over of
-- the arena, which lets them go; along the stands; the fights through the middle at the start (BotService's
-- opening); each Master on his throne (FilmService sets him there, should foes have woken him), from where nothing
-- stands before him; a calm wide one, for the logo; the serpent out of the ground, from afar and from close by
-- (FilmService has it come now); its storm; Shadowren's face in it, closing in; one let loose at Red's Master on
-- his throne; and Red's Master falling, which ends the match.
-- Turned on once a match has begun with the owner playing a hero of his own, it films his play: the bars over the
-- heroes (his own as well, HeroBars.own), the damage numbers and the calls of kills and boosts stay; it puts him at
-- the top level with every ability at its top rank and none of his cooldowns, and it does not go on into the next
-- match. Swap, on or off, makes his hero the next of Config.Film.Cast where he stands (FilmService).

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedFirst = game:GetService("ReplicatedFirst")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local TeleportService = game:GetService("TeleportService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local HeroKit = require(ReplicatedStorage.Shared.HeroKit)
local Loading = require(ReplicatedFirst:WaitForChild("Loading"))
local Trace = require(ReplicatedFirst:WaitForChild("Trace"))
local Motion = require(ReplicatedStorage.Shared.Motion)
local FireEffects = require(script.Parent.FireEffects)
local HeroBars = require(script.Parent.HeroBars)
local Preferences = require(script.Parent.Preferences)

local Film = {}

-- What the lobby's podium does for it (Lobby.Showcase).
export type Podium = {
	transform: (hero: string) -> (),
	view: (x: number, fov: number?, seconds: number?, up: number?) -> (),
}

type Wait = (seconds: number) -> boolean
-- `ready` sets up off camera what the shot needs, before its mark, so its cut leaves that out.
type Shot = { name: string, run: (wait: Wait) -> (), ready: ((wait: Wait) -> ())? }
type View = (seconds: number, dt: number) -> (CFrame, number)

local SETTINGS = Config.Film
local SETTING = "FilmMode"
local UP = Vector3.yAxis
-- The screens that stay: the transformation's flash and the hero's name across the screen are part of its shot.
local KEEP = { Transform = true, TransformFlash = true }
-- The bars over heads (HeroBars, MinionView, BeastView); every board with words (damage numbers, labels) goes too.
local BARS = { HeroBar = true, HealthBar = true, BeastBar = true }
-- The boards and screens that stay while it films the owner's own play: the bars over the heroes (HeroBars), the
-- damage numbers (HitFeedback), the calls of kills, streaks and boosts taken (KillFeed) and who killed him
-- (KilledBy), and a sniper's scope with its HEADSHOT (Scope; owner, 2026-12-14: for Rowan's snipe shots).
local PLAYING = { HeroBar = true, HitNumber = true, KillFeed = true, KilledBy = true, Scope = true }
-- How often it tells the server the player is still there (LeaverService), in seconds.
local ACTIVE_EVERY = 10
-- What the camera lets go to after it: the hero camera's field of view (HeroCamera).
local NORMAL_FOV = 70

local player = Players.LocalPlayer
local on = false
local inMatch = false
-- Whether it was turned on with the match begun and the owner playing a hero of his own (Config.Film).
local gameplay = false
local shots: { Shot } = {}
local index = 0
local playing = 0
local view: View? = nil
local viewSince = 0
local held: { cf: CFrame, fov: number }? = nil
local remote: RemoteEvent? = nil
-- The screens and boards it hid, with whether they would show without it, and what it changed itself.
local wanted: { [Instance]: boolean } = {}
local own: { [Instance]: number } = {}
local connections: { RBXScriptConnection } = {}
-- The tips' way to their goal (Tips.Path), taken out while on.
local TIPS_PATH = "TipsPath"
-- What it took out of the world while on, with where it was.
local parked: { [Instance]: Instance } = {}

local function park(item: Instance)
	if item.Parent then
		parked[item] = item.Parent :: Instance
		item.Parent = nil
	end
end

local function unpark(item: Instance)
	local parent = parked[item]
	parked[item] = nil
	if parent and parent.Parent then
		item.Parent = parent
	end
end

local function ease(a: number): number
	a = math.clamp(a, 0, 1)
	return a * a * (3 - 2 * a)
end

local function ask(action: string, value: any?)
	if remote then
		remote:FireServer(action, value)
	end
end

-- Hides `item` while on, keeping what its own code wants of it for afterwards.
local function hideOne(item: Instance)
	if wanted[item] ~= nil then
		return
	end
	local gui = item :: any
	wanted[item] = gui.Enabled
	table.insert(
		connections,
		item:GetPropertyChangedSignal("Enabled"):Connect(function()
			if wanted[item] == nil then
				return
			end
			if gui.Enabled then
				wanted[item] = true
				own[item] = (own[item] or 0) + 1
				gui.Enabled = false
			elseif (own[item] or 0) > 0 then
				own[item] -= 1
			else
				wanted[item] = false
			end
		end)
	)
	if gui.Enabled then
		own[item] = (own[item] or 0) + 1
		gui.Enabled = false
	end
end

local function hidden(item: Instance): boolean
	if (item:IsA("ScreenGui") or item:IsA("BillboardGui")) and gameplay and PLAYING[item.Name] then
		return false
	elseif item:IsA("ScreenGui") then
		return not KEEP[item.Name]
	elseif item:IsA("BillboardGui") then
		return BARS[item.Name] == true or item:FindFirstChildWhichIsA("TextLabel", true) ~= nil
	end
	return item:IsA("ProximityPrompt")
end

local function hide(item: Instance)
	if hidden(item) then
		hideOne(item)
	elseif item.Name == TIPS_PATH and item.Parent == Workspace then
		-- Its line turns its beams on and off every frame, so it is taken out of the world whole.
		park(item)
	end
end

local function cover(on_: boolean)
	pcall(StarterGui.SetCoreGuiEnabled, StarterGui, Enum.CoreGuiType.All, not on_)
	pcall(StarterGui.SetCore, StarterGui, "TopbarEnabled", not on_)
	if not on_ then
		-- The game keeps these of Roblox's own off (Lobby.Menu, Scoreboard, Hud).
		for _, kind in { Enum.CoreGuiType.PlayerList, Enum.CoreGuiType.Backpack, Enum.CoreGuiType.Health } do
			pcall(StarterGui.SetCoreGuiEnabled, StarterGui, kind, false)
		end
	end
	Loading.hidePointer(on_)
	Preferences.silence(on_)
end

local function setOn(value: boolean)
	if value == on then
		return
	end
	on = value
	local phase = Workspace:GetAttribute("Phase")
	gameplay = value and inMatch and (phase == "Buy" or phase == "Fight") and not player:GetAttribute("FilmBench")
	-- Filming his own play does not go on into the next match, which would leave him out of it.
	pcall(TeleportService.SetTeleportSetting, TeleportService, SETTING, value and not gameplay)
	Trace.mark(if value then "film.on" else "film.off", { gameplay = gameplay })
	cover(value)
	-- Before the fight the heroes stay on their pads after the cards for its first shots.
	if not value or Workspace:GetAttribute("Phase") == "Waiting" then
		ask("Hold", value)
	end
	if gameplay then
		ask("Max")
	end
	HeroBars.own(gameplay)
	if value then
		local playerGui = player:WaitForChild("PlayerGui")
		for _, item in playerGui:GetChildren() do
			hide(item)
		end
		for _, item in Workspace:GetDescendants() do
			hide(item)
		end
		table.insert(connections, playerGui.ChildAdded:Connect(hide))
		table.insert(
			connections,
			Workspace.DescendantAdded:Connect(function(item)
				-- A board's words come into it after it.
				task.defer(function()
					if on and item.Parent then
						hide(item)
					end
				end)
			end)
		)
		return
	end
	playing += 1
	view, held = nil, nil
	for _, connection in connections do
		connection:Disconnect()
	end
	table.clear(connections)
	for item, was in wanted do
		if item.Parent then
			(item :: any).Enabled = was
		end
	end
	table.clear(wanted)
	table.clear(own)
	for item in parked do
		unpark(item)
	end
	Workspace.CurrentCamera.FieldOfView = NORMAL_FOV
end

-- Plays shot `i` of the list, in place of one playing, and with `onwards` every one after it in turn, SETTINGS.Gap
-- seconds apart.
local function play(i: number, onwards: boolean?)
	if not shots[i] then
		return
	end
	playing += 1
	local token = playing
	local function wait(seconds: number): boolean
		task.wait(seconds)
		return playing == token
	end
	task.spawn(function()
		for n = i, if onwards then #shots else i do
			local shot = shots[n]
			index = n
			if shot.ready then
				shot.ready(wait)
				if playing ~= token then
					return
				end
			end
			Trace.mark("film.shot", { name = shot.name, n = n })
			shot.run(wait)
			if playing ~= token or (n < #shots and onwards and not wait(SETTINGS.Gap)) then
				return
			end
		end
		if onwards then
			Trace.mark("film.done")
		end
	end)
end

-- The camera follows `f` from now.
local function film(f: View)
	view, viewSince = f, os.clock()
end

-- From `fromAt` looking at `fromLook` to `toAt` looking at `toLook`, the field of view from `fovFrom` to `fovTo`.
local function glide(
	fromAt: Vector3,
	toAt: Vector3,
	fromLook: Vector3,
	toLook: Vector3,
	fovFrom: number,
	fovTo: number,
	seconds: number
)
	film(function(t)
		local a = ease(t / seconds)
		return CFrame.lookAt(fromAt:Lerp(toAt, a), fromLook:Lerp(toLook, a)), fovFrom + (fovTo - fovFrom) * a
	end)
end

-- The arena's middle between the thrones (MatchService's; a Master awake walks off his), the way from Blue's to Red's,
-- and the way across it.
local function arena(): (Vector3, Vector3, Vector3)
	local b: Vector3? = Workspace:GetAttribute("ThroneBlue")
	local r: Vector3? = Workspace:GetAttribute("ThroneRed")
	if not b or not r then
		local masters = Workspace:FindFirstChild("Masters")
		local blue = masters and masters:FindFirstChild("BlueMaster")
		local red = masters and masters:FindFirstChild("RedMaster")
		b = if blue and blue:IsA("Model") then blue:GetPivot().Position else nil
		r = if red and red:IsA("Model") then red:GetPivot().Position else nil
	end
	local centre, axis = Vector3.zero, Vector3.new(0, 0, -1)
	if b and r then
		centre = HeroKit.flat((b + r) / 2)
		axis = HeroKit.flat(r - b).Unit
	end
	return centre, axis, Vector3.new(-axis.Z, 0, axis.X)
end

-- A point of the arena at `degrees` round its middle (0 towards Red's Master, 90 across), `radius` out, `height` up.
local function around(degrees: number, radius: number, height: number): Vector3
	local centre, axis, side = arena()
	local a = math.rad(degrees)
	return centre + (axis * math.cos(a) + side * math.sin(a)) * radius + UP * height
end

-- `model`'s feet, its height and the flat way it faces.
local function body(model: Model): (Vector3, number, Vector3)
	local box, size = model:GetBoundingBox()
	local look = HeroKit.flat(model:GetPivot().LookVector)
	return box.Position - UP * size.Y / 2, size.Y, if look.Magnitude > 0.01 then look.Unit else Vector3.zAxis
end

-- The heroes in the arena, of `team` or all, in a row across the arena.
local function heroes(team: string?): { Model }
	local _, _, side = arena()
	local list, seen = {}, {}
	local function add(model: Instance)
		if
			model:IsA("Model")
			and not seen[model]
			and model:GetAttribute("Hero")
			and model:FindFirstChild("HumanoidRootPart")
			and model:IsDescendantOf(Workspace)
			and (team == nil or model:GetAttribute("Team") == team)
		then
			seen[model] = true
			table.insert(list, model)
		end
	end
	for _, model in CollectionService:GetTagged("Combatant") do
		add(model)
	end
	for _, model in Workspace:GetChildren() do
		add(model)
	end
	table.sort(list, function(a, b)
		return a:GetPivot().Position:Dot(side) < b:GetPivot().Position:Dot(side)
	end)
	return list
end

local function master(team: string): Model?
	local masters = Workspace:FindFirstChild("Masters")
	local model = masters and masters:FindFirstChild(team .. "Master")
	return if model and model:IsA("Model") then model else nil
end

-- The beast that comes after `old` (Workspace.Beast, BeastService), within `seconds`.
local function nextBeast(old: Instance?, seconds: number): Model?
	local deadline = os.clock() + seconds
	while os.clock() < deadline do
		local beast = Workspace:FindFirstChild("Beast")
		if beast and beast ~= old and beast:IsA("Model") and beast:GetAttribute("Land") then
			return beast
		end
		task.wait()
	end
	return nil
end

-- `team`'s heroes standing on their pads, one after another across the arena: the camera stops before each a moment,
-- straight in front of him, and glides on to the next.
local PAD_EACH = 2.6
local function pads(team: string): Shot
	return {
		name = "pads_" .. team,
		run = function(wait)
			local stops = {}
			for _, model in heroes(team) do
				local feet, high, front = body(model)
				table.insert(stops, {
					at = feet + front * (high * 1.3 + 4) + UP * high * 0.7,
					look = feet + UP * high * 0.6,
				})
			end
			if #stops == 0 then
				return
			end
			local total = PAD_EACH * #stops
			film(function(t)
				local k = math.clamp(math.floor(t / PAD_EACH) + 1, 1, #stops)
				local here, after = stops[k], stops[math.min(k + 1, #stops)]
				local u = math.clamp(t / PAD_EACH - (k - 1), 0, 1)
				local go = if k < #stops then ease(math.max(0, (u - 0.5) / 0.5)) else 0
				local at, look = here.at:Lerp(after.at, go), here.look:Lerp(after.look, go)
				local right = HeroKit.flat(look - at).Unit:Cross(UP)
				return CFrame.lookAt(at + right * (t / total - 0.5) * 3, look), 50
			end)
			wait(total)
		end,
	}
end

-- Hero `n` (Blue's first, then Red's) up close on his pad, the camera turning a little round him.
local function closeUp(n: number): Shot
	return {
		name = "hero_" .. n,
		run = function(wait)
			local list = {}
			for _, team in Config.TeamOrder do
				for _, model in heroes(team) do
					if table.find(Config.Film.Cast, model:GetAttribute("Hero")) then
						table.insert(list, model)
					end
				end
			end
			local model = list[n]
			if not model then
				return
			end
			local feet, high, front = body(model)
			local right = Vector3.new(-front.Z, 0, front.X)
			local target = feet + UP * high * 0.72
			local distance = high * 1.4 + 3
			film(function(t)
				local a = math.rad(-25 + 40 * ease(t / 4))
				local at = target + (front * math.cos(a) + right * math.sin(a)) * distance + UP * high * 0.05
				return CFrame.lookAt(at, target), 38
			end)
			wait(4)
		end,
	}
end

local function flyOver(): Shot
	return {
		name = "flyover",
		run = function(wait)
			ask("Hold", false)
			local centre = arena()
			film(function(t)
				-- Between the daises' back walls, which stand in the picture's side from further round.
				local a = 245 + 60 * ease(t / 12)
				return CFrame.lookAt(around(a, 150, 80), centre + UP * 2), 48
			end)
			wait(12)
		end,
	}
end

local function stands(): Shot
	return {
		name = "stands",
		run = function(wait)
			-- Clear of Red's dais, its trees and armoury stall (up to 40 degrees).
			film(function(t)
				local a = 50 + 30 * ease(t / 8)
				return CFrame.lookAt(around(a, 100, 10), around(a + 15, 150, 22)), 60
			end)
			wait(8)
		end,
	}
end

-- The map's decoration (ColosseumBuilder's) and the beast's body (BeastView) are out of rays (CanQuery off), yet stand
-- in the picture: while `check` runs, they count for rays too.
local SEEN = { Map = true, BeastView = true }
local function seeingAll(check: () -> ())
	local turned = {}
	for _, holder in Workspace:GetChildren() do
		if SEEN[holder.Name] then
			for _, part in holder:GetDescendants() do
				if part:IsA("BasePart") and not part.CanQuery and part.Transparency < 0.9 then
					part.CanQuery = true
					table.insert(turned, part)
				end
			end
		end
	end
	local ok, problem = pcall(check)
	for _, part in turned do
		part.CanQuery = false
	end
	if not ok then
		error(problem)
	end
end

-- Whether nothing to be seen stands between `from` and `to`, but `ignore`.
local function clearLine(from: Vector3, to: Vector3, ignore: { Instance }): boolean
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local skip = table.clone(ignore)
	for _ = 1, 8 do
		params.FilterDescendantsInstances = skip
		local hit = Workspace:Raycast(from, to - from, params)
		if not hit then
			return true
		end
		if hit.Instance.Transparency < 0.9 then
			return false
		end
		table.insert(skip, hit.Instance)
	end
	return false
end

-- Whether the camera at `at` has nothing to be seen right before it (within ROOM studs), but `ignore`.
local ROOM = 7
local function roomy(at: Vector3, ignore: { Instance }): boolean
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = ignore
	for _, part in Workspace:GetPartBoundsInRadius(at, ROOM, params) do
		-- The ground under it is no matter.
		local below = part:IsA("Terrain") or part.Position.Y + part.Size.Y / 2 < at.Y - 1.5
		if part.Transparency < 0.9 and not below then
			return false
		end
	end
	return true
end

-- Whether the camera may film `target` from `at`: nothing between them, nothing right before it, and nothing near it
-- to either side of the picture (over the first FRAME_NEAR of the way, towards FRAME_SIDE of it out to each side).
local FRAME_SIDE, FRAME_NEAR = 0.4, 0.6
local function openShot(target: Vector3, at: Vector3, ignore: { Instance }): boolean
	if not roomy(at, ignore) or not clearLine(target, at, ignore) then
		return false
	end
	local way = target - at
	local right = HeroKit.flat(way)
	if right.Magnitude < 0.1 then
		return true
	end
	right = right.Unit:Cross(UP) * way.Magnitude * FRAME_SIDE
	for _, side in { right, -right } do
		if not clearLine(at, at + (way + side) * FRAME_NEAR, ignore) then
			return false
		end
	end
	return true
end

-- The flat way out from `target` nearest `front`, and how high over it, from where the camera may film it at each of
-- `reaches` studs (the lowest of `ups` first), so a stone, statue or the beast before a Master does not fill the shot.
local function openWay(
	target: Vector3,
	front: Vector3,
	reaches: { number },
	ups: { number },
	ignore: { Instance }
): (Vector3, number)
	local foundWay, foundUp = front, ups[1]
	seeingAll(function()
		for _, up in ups do
			for _, turn in { 0, 20, -20, 40, -40, 60, -60 } do
				local way = CFrame.fromAxisAngle(UP, math.rad(turn)):VectorToWorldSpace(front)
				local open = true
				for _, reach in reaches do
					open = open and openShot(target, target + way * reach + UP * up, ignore)
				end
				if open then
					foundWay, foundUp = way, up
					return
				end
			end
		end
	end)
	return foundWay, foundUp
end

-- Has `team`'s Master set on his throne (FilmService), as foes near may have woken him, and waits till he sits there.
local SEAT_MOST, SIT_SETTLE = 3, 0.6
local function seat(team: string, wait: Wait)
	ask("Seat", team)
	local model = master(team)
	local deadline = os.clock() + SEAT_MOST
	while model and model:GetAttribute("State") ~= "Seated" and os.clock() < deadline do
		if not wait(0.1) then
			return
		end
	end
	wait(SIT_SETTLE)
end

local function throne(team: string): Shot
	return {
		name = "master_" .. team,
		ready = function(wait)
			seat(team, wait)
		end,
		run = function(wait)
			local model = master(team)
			if not model then
				return
			end
			local feet, high, facing = body(model)
			local target = feet + UP * high * 0.75
			local ignore: { Instance } = heroes()
			table.insert(ignore, model)
			local front, up = openWay(target, facing, { high * 3.4, high * 2 }, { high * 0.15, high * 0.6 }, ignore)
			glide(
				target + front * high * 3.4 + UP * up,
				target + front * high * 2 + UP * up / 3,
				target - UP * high * 0.1,
				target,
				40,
				40,
				7
			)
			wait(7)
		end,
	}
end

local function wide(): Shot
	return {
		name = "wide",
		run = function(wait)
			-- From the side, within the arena's wall (behind a dais its back wall fills the picture's bottom), both
			-- Masters in the picture.
			local centre = arena()
			glide(around(96, 118, 48), around(90, 110, 42), centre + UP * 4, centre + UP * 4, 62, 62, 9)
			wait(9)
		end,
	}
end

-- The fights at the start (BotService's opening while the film mode is on): one pair of foes fighting at a time, the
-- closest together through the arena's middle first (within DUEL_NEAR of it), else anywhere, filmed from beside the
-- line between them, on its side away from the middle when they are in it (so the middle's plateau stands behind
-- them, not before the camera) and towards it when not (the stands behind them), DUEL_BACK studs off and DUEL_SPREAD
-- more for every stud between them, going DUEL_TURN degrees round them over the shot, low, and rising to the first of
-- DUEL_HEIGHTS over them from where nothing stands between (the plateau, the cover, another hero passing before it).
-- When one of them falls, or they part, the next pair, the camera gliding over to them. Before it, up to DUEL_AWAIT
-- seconds for a first pair, as the bots come from their pads after the buy phase. DUELS of these shots in turn, each
-- of a pair none of whom an earlier one showed while there is one (owner, 2026-12-12: one fight only in the one shot).
local DUEL_NEAR, DUEL_PAIR, DUEL_PART = 45, 25, 32
local DUELS = 4
local DUEL_HEIGHTS = { 5, 9, 14, 20, 28 }
local DUEL_BACK, DUEL_SPREAD, DUEL_TURN = 16, 0.9, 25
local DUEL_RISE, DUEL_GLIDE, DUEL_FOLLOW = 2.5, 2, 3
local DUEL_SECONDS, DUEL_AWAIT = 12, 15
-- Each hero's ultimate under way (Net.HeroMotion's R) till when, the spot it takes him to or strikes, and as high as
-- its Rise takes him over where he cast it: the duel keeps its pair through it however far it takes him, and steps
-- back till he and those are in the picture whole, from the cast on, before he is up (owner, 2026-12-12: Jestrel's
-- went up out of it). DUEL_BODY studs over and under each root, DUEL_ROOM times as tall as that, in the field of view
-- DUEL_FOV (Tools/film.py cuts off the top of the picture). Meanwhile the camera follows DUEL_QUICK times as fast: a
-- Rain takes him up in a quarter of a second.
type Ult = { till: number, spot: Vector3?, high: Vector3? }
local ults: { [Model]: Ult } = {}
local DUEL_BODY, DUEL_ROOM, DUEL_FOV, DUEL_QUICK = 3.5, 1.4, 50, 4

local function ulting(model: Model): Ult?
	local u = ults[model]
	return if u and os.clock() < u.till then u else nil
end

local function standing(model: Model): boolean
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	return humanoid ~= nil and humanoid.Health > 0 and model:IsDescendantOf(Workspace)
end

-- The heroes the duel shots of this run showed so far.
local duelled: { [Model]: boolean } = {}

local function duelPair(fresh: boolean?): { Model }?
	local centre = arena()
	local best, bestScore = nil, math.huge
	for _, blue in heroes("Blue") do
		for _, red in heroes("Red") do
			if standing(blue) and standing(red) and not (fresh and (duelled[blue] or duelled[red])) then
				local a, b = blue:GetPivot().Position, red:GetPivot().Position
				local apart = HeroKit.flat(a - b).Magnitude
				local out = HeroKit.flat((a + b) / 2 - centre).Magnitude
				local score = apart + 0.3 * out + if out > DUEL_NEAR then 1000 else 0
				if apart <= DUEL_PAIR and score < bestScore then
					best, bestScore = { blue, red }, score
				end
			end
		end
	end
	if not best and fresh then
		return duelPair()
	end
	return best
end

local function duel(n: number): Shot
	return {
		name = "duel_" .. n,
		ready = function(wait)
			if n == 1 then
				table.clear(duelled)
			end
			local deadline = os.clock() + DUEL_AWAIT
			while not duelPair(true) and os.clock() < deadline do
				if not wait(0.2) then
					return
				end
			end
		end,
		run = function(wait)
			local centre = arena()
			local pair: { Model }? = nil
			local across = Vector3.zero
			local at: Vector3? = nil
			local look: Vector3? = nil
			local lift = DUEL_HEIGHTS[1]
			film(function(t, dt)
				local current = pair
				if
					not current
					or not standing(current[1])
					or not standing(current[2])
					or (
						HeroKit.flat(current[1]:GetPivot().Position - current[2]:GetPivot().Position).Magnitude
							> DUEL_PART
						and not ulting(current[1])
						and not ulting(current[2])
					)
				then
					current = duelPair(true)
					pair = current
					if current then
						duelled[current[1]], duelled[current[2]] = true, true
						local a, b = current[1]:GetPivot().Position, current[2]:GetPivot().Position
						local line = HeroKit.flat(b - a)
						line = if line.Magnitude > 0.5 then line.Unit else select(2, arena())
						across = Vector3.new(-line.Z, 0, line.X)
						local out = HeroKit.flat((a + b) / 2 - centre)
						if (across:Dot(out) < 0) == (out.Magnitude <= DUEL_NEAR) then
							across = -across
						end
					end
				end
				if not current then
					-- None fighting (yet): over the arena from its side, clear of the plateau.
					if not at then
						return CFrame.lookAt(around(90, 100, 30), centre + UP * 4), 55
					end
					return CFrame.lookAt(at, look :: Vector3), 50
				end
				local a, b = current[1]:GetPivot().Position, current[2]:GetPivot().Position
				local lo, hi = a:Min(b), a:Max(b)
				for _, model in current do
					local u = ulting(model)
					if u and u.spot then
						lo, hi = lo:Min(u.spot), hi:Max(u.spot)
					end
					if u and u.high then
						lo, hi = lo:Min(u.high), hi:Max(u.high)
					end
				end
				lo -= UP * DUEL_BODY
				hi += UP * DUEL_BODY
				local mid = Vector3.new((lo.X + hi.X) / 2, math.min(a.Y, b.Y), (lo.Z + hi.Z) / 2)
				local frame = (lo + hi) / 2
				local span = HeroKit.flat(hi - lo).Magnitude
				local back = math.max(
					DUEL_BACK + span * DUEL_SPREAD,
					(hi.Y - lo.Y) / 2 * DUEL_ROOM / math.tan(math.rad(DUEL_FOV / 2))
				)
				local turn = CFrame.fromAxisAngle(UP, math.rad(DUEL_TURN * (ease(t / DUEL_SECONDS) - 0.5)))
				local base = mid + turn:VectorToWorldSpace(across) * back
				local rise = DUEL_HEIGHTS[#DUEL_HEIGHTS]
				seeingAll(function()
					for _, height in DUEL_HEIGHTS do
						if roomy(base + UP * height, current) and clearLine(mid, base + UP * height, current) then
							rise = height
							break
						end
					end
				end)
				local quick = if ulting(current[1]) or ulting(current[2]) then DUEL_QUICK else 1
				lift += (rise - lift) * (1 - math.exp(-dt * DUEL_RISE * quick))
				local want = base + UP * lift
				at = if at then at:Lerp(want, 1 - math.exp(-dt * DUEL_GLIDE * quick)) else want
				look = if look then look:Lerp(frame, 1 - math.exp(-dt * DUEL_FOLLOW * quick)) else frame
				return CFrame.lookAt(at :: Vector3, look :: Vector3), DUEL_FOV
			end)
			wait(DUEL_SECONDS)
		end,
	}
end

-- The serpent out of the ground (it comes now), from the arena's middle side of its way, `near` from close by and
-- low, looking up at it.
local function serpent(near: boolean): Shot
	return {
		name = if near then "serpent_near" else "serpent_far",
		run = function(wait)
			local old = Workspace:FindFirstChild("Beast")
			ask("Serpent")
			local beast = nextBeast(old, 5)
			if not beast then
				return
			end
			local centre = arena()
			local hole: Vector3 = beast:GetAttribute("Hole") or beast:GetPivot().Position
			local land: Vector3 = beast:GetAttribute("Land") or hole
			local way = HeroKit.flat(land - hole)
			way = if way.Magnitude > 0.5 then way.Unit else select(3, arena())
			local across = Vector3.new(-way.Z, 0, way.X)
			if across:Dot(centre - hole) < 0 then
				across = -across
			end
			-- From its side of the arena's middle first, else ever further round it (it may come up by a dais), nearer and
			-- higher when walls, statues or trees stand in the way: the first spot from where it is open, else the first
			-- from where at least nothing stands between.
			local ignore: { Instance } = heroes()
			table.insert(ignore, beast)
			for _, holder in Workspace:GetChildren() do
				if holder.Name == "BeastView" then
					table.insert(ignore, holder)
				end
			end
			local middle = (hole + land) / 2
			local look = if near then land + UP * 16 else middle + UP * 13
			local function places(side: Vector3, scale: number, lift: number): (Vector3, Vector3)
				if near then
					return land + side * 52 * scale - way * 8 + UP * (3 + lift),
						land + side * 45 * scale + UP * (3 + lift)
				end
				return middle + side * 85 * scale + UP * (26 + lift), middle + side * 70 * scale + UP * (22 + lift)
			end
			local from, to = places(across, if near then 1 else 0.75, 0)
			seeingAll(function()
				local second: { Vector3 }? = nil
				for _, turn in { 0, 30, -30, 60, -60, 90, -90, 120, -120, 150, -150, 180 } do
					local side = CFrame.fromAxisAngle(UP, math.rad(turn)):VectorToWorldSpace(across)
					for _, scale in if near then { 1, 0.75, 0.55 } else { 0.75, 0.6, 0.45 } do
						for _, lift in if near then { 0, 6 } else { 0, 10 } do
							local a, b = places(side, scale, lift)
							if openShot(look, a, ignore) and openShot(look, b, ignore) then
								from, to = a, b
								return
							elseif not second and clearLine(look, a, ignore) and clearLine(look, b, ignore) then
								second = { a, b }
							end
						end
					end
				end
				if second then
					from, to = second[1], second[2]
				end
			end)
			if near then
				glide(from, to, land + UP * 12, land + UP * 20, 62, 62, 13)
			else
				glide(from, to, hole + UP * 10, land + UP * 16, 55, 55, 13)
			end
			wait(13)
		end,
	}
end

local function storm(): Shot
	return {
		name = "storm",
		run = function(wait)
			local beast = Workspace:FindFirstChild("Beast")
			if not beast or beast:GetAttribute("Phase") == "Dead" or beast:GetAttribute("Released") then
				ask("Serpent")
				if not wait(4) then
					return
				end
			end
			local centre = arena()
			film(function(t)
				local a = 100 + 30 * ease(t / 9)
				return CFrame.lookAt(around(a, 135, 46), centre + UP * 8), 58
			end)
			wait(9)
		end,
	}
end

-- Red's Master besieged (FilmService's "Siege"): he comes down off his throne onto the sand of his zone, where all of
-- Blue's heroes go for him and his own guard him, Blue's minions pushed in on him in waves, his wardens burning them,
-- till he falls under the heroes' blows (owner, 2026-12-11: a big fight of the whole team on him down on the sand,
-- rather than the serpent's headbutt, a fall from his throne or two heroes felling him alone). It starts once he
-- fights SIEGE_DOWN studs or more off his throne (at most SIEGE_WAIT seconds on). The camera stands SIEGE_REACH studs
-- from him towards the arena's middle, SIEGE_UP over the sand with a field of SIEGE_FIELD degrees, so the whole fight
-- is in it, going round SIEGE_TURN degrees a second from SIEGE_FROM; once he falls it goes down to FALL_REACH studs off
-- and FALL_UP over the sand over FALL_BACK seconds. Should he stand SIEGE_MOST seconds, he is felled.
local SIEGE_DOWN, SIEGE_WAIT = 26, 12
local SIEGE_MOST, SIEGE_AFTER = 40, 6
local SIEGE_FROM, SIEGE_TURN = -30, 2
local SIEGE_REACH, SIEGE_UP, SIEGE_FIELD = 40, 22, 66
local FALL_BACK, FALL_FOLLOW, FALL_REACH, FALL_UP = 3, 3, 32, 12
local function siege(): Shot
	return {
		name = "siege",
		ready = function(wait)
			ask("Siege", "Red")
			local model = master("Red")
			local home: Vector3? = Workspace:GetAttribute("ThroneRed")
			local deadline = os.clock() + SIEGE_WAIT
			while model and home and os.clock() < deadline do
				local down = HeroKit.flat(model:GetPivot().Position - home).Magnitude >= SIEGE_DOWN
				if down and model:GetAttribute("State") == "Fight" then
					return
				end
				if not wait(0.1) then
					return
				end
			end
		end,
		run = function(wait)
			local model = master("Red")
			local humanoid = model and model:FindFirstChildOfClass("Humanoid")
			if not model or not humanoid then
				return
			end
			local _, axis = arena()
			local torso = model:FindFirstChild("UpperTorso") :: BasePart?
			local look = model:GetPivot().Position
			local at: Vector3? = nil
			local way = -axis
			local fellAt: number? = nil
			local fellFrom: Vector3? = nil
			film(function(t, dt)
				local middle = if torso then torso.Position else model:GetPivot().Position
				if not fellAt then
					way = CFrame.fromAxisAngle(UP, math.rad(SIEGE_FROM + SIEGE_TURN * t)):VectorToWorldSpace(-axis)
				end
				local want = HeroKit.flat(middle) + way * SIEGE_REACH + UP * SIEGE_UP
				if fellAt then
					fellFrom = fellFrom or at
					local low = HeroKit.flat(middle) + way * FALL_REACH + UP * FALL_UP
					want = (fellFrom :: Vector3):Lerp(low, ease((t - fellAt) / FALL_BACK))
				end
				at = if at then at:Lerp(want, 1 - math.exp(-dt * 2)) else want
				look = look:Lerp(middle, 1 - math.exp(-dt * FALL_FOLLOW))
				return CFrame.lookAt(at :: Vector3, look), SIEGE_FIELD
			end)
			local since = os.clock()
			while humanoid.Health > 0 and model:GetAttribute("State") ~= "Dead" and os.clock() - since < SIEGE_MOST do
				if not wait(0.1) then
					return
				end
			end
			if humanoid.Health > 0 and model:GetAttribute("State") ~= "Dead" then
				ask("Fall", "Red")
			end
			fellAt = os.clock() - viewSince
			wait(SIEGE_AFTER)
		end,
	}
end

-- The first hero of the arena playing `hero`.
local function cast(hero: string): Model?
	for _, model in heroes() do
		if model:GetAttribute("Hero") == hero then
			return model
		end
	end
	return nil
end

-- A copy of `model` in the world on this screen alone, its root anchored at `at`: without its tags and attributes
-- none of the game's own systems see it (Showroom), without its scripts, sounds, boards and Highlight (a hit's white
-- flash, caught at the moment of cloning), going through nothing; its particles and trails `slow` times as fast.
local function copyOf(model: Model, at: CFrame, slow: number): Model
	local archivable = model.Archivable
	model.Archivable = true
	local copy = model:Clone()
	model.Archivable = archivable
	for _, item in copy:GetDescendants() do
		for _, tag in item:GetTags() do
			item:RemoveTag(tag)
		end
		if item:IsA("LuaSourceContainer") or item:IsA("BillboardGui") or item:IsA("Sound") or item:IsA("Highlight") then
			item:Destroy()
		elseif item:IsA("BasePart") then
			item.CanCollide, item.CanQuery, item.CanTouch = false, false, false
		elseif item:IsA("ParticleEmitter") then
			item.TimeScale = slow
		elseif item:IsA("Trail") then
			item.Lifetime /= slow
		end
	end
	for _, tag in copy:GetTags() do
		copy:RemoveTag(tag)
	end
	for attribute in copy:GetAttributes() do
		copy:SetAttribute(attribute, nil)
	end
	copy.Name = "FilmCopy"
	local root = copy:FindFirstChild("HumanoidRootPart") :: BasePart
	local humanoid = copy:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
		humanoid.EvaluateStateMachine = false
	end
	root.Anchored = true
	copy:PivotTo(at * root.CFrame:ToObjectSpace(copy:GetPivot()))
	copy.ChildAdded:Connect(function(child)
		if child:IsA("BillboardGui") then
			task.defer(child.Destroy, child)
		end
	end)
	copy.Parent = Workspace
	return copy
end

-- Mortael's leap (his E) at the camera, from where his foe stands (owner, 2026-12-13: him in the air with his scythe
-- raised, coming down on the camera as on a foe). A copy of him on this screen alone (none of the game's own systems
-- see it) plays the leap LEAP_SLOW times as fast, so its slow motion is the game's own rather than frames made up
-- afterwards, as it moves him from where he leaps to where he lands as the game does (HeroControls' leap), his fire
-- (particles and trails) slowed with him; the trailer speeds it up again where it wants. The camera stands `back`
-- studs beyond where he lands, `eye` over the ground, following his head. Each take leaps from the first open spot of
-- LEAP_SPOTS (degrees round the arena's middle and out from it, with the way he leaps: in towards the middle or out at
-- the stands), on sand level enough and with nothing before the camera. Its field of view narrows as he goes further
-- off, so `frame` studs round his head fill the picture's height (between LEAP_FOV degrees), up high as well as close
-- by. While the heroes hold on their pads at the
-- start the arena is empty, so these come first.
local LEAP_SLOW = 0.25
local LEAP_SPOTS = { { 90, 55 }, { -90, 55 }, { 60, 60 }, { 120, 60 }, { 90, 35 }, { -90, 35 }, { 0, 45 }, { 180, 45 } }
local LEAP_LEVEL, LEAP_HOLD, LEAP_WIDE = 1.5, 1.5, 6
local LEAP_FOV, LEAP_ABOVE, LEAP_FOLLOW = { 26, 75 }, 1, 6
local function leapAt(take: string, back: number, eye: number, frame: number, inwards: boolean): Shot
	local puppet: Model? = nil
	local motion: Motion.Motion? = nil
	local started: number? = nil
	local function clear()
		if puppet then
			puppet:Destroy()
		end
		puppet, motion, started = nil, nil, nil
	end
	local settings = Config.Heroes.Mortael
	local kit = settings.Kit.E
	local from, to, ground, way = Vector3.zero, Vector3.zero, Vector3.zero, Vector3.zAxis
	return {
		name = "leap_" .. take,
		ready = function(wait)
			clear()
			local model = cast("Mortael")
			local root = model and model:FindFirstChild("HumanoidRootPart") :: BasePart?
			local humanoid = model and model:FindFirstChildOfClass("Humanoid")
			if not model or not root or not humanoid then
				return
			end
			local height = humanoid.HipHeight + root.Size.Y / 2
			local centre = arena()
			local ignore = HeroKit.leapIgnore()
			local params = RaycastParams.new()
			params.FilterType = Enum.RaycastFilterType.Exclude
			params.FilterDescendantsInstances = ignore
			local function floor(at: Vector3): Vector3?
				local hit = Workspace:Raycast(Vector3.new(at.X, centre.Y + 60, at.Z), Vector3.new(0, -120, 0), params)
				return hit and hit.Position
			end
			local found = false
			seeingAll(function()
				for _, spot in LEAP_SPOTS do
					local landing = around(spot[1], spot[2], 0)
					local out = HeroKit.flat(landing - centre).Unit
					local leapWay = if inwards then -out else out
					local land, start = floor(landing), floor(landing - leapWay * (kit.Range - 1))
					local victim = land and land + leapWay * back + UP * eye
					local across = leapWay:Cross(UP) * LEAP_WIDE
					-- So low the floor's own parts stand within `roomy`'s reach: lines to him and the picture's sides.
					if
						land
						and start
						and victim
						and math.abs(land.Y - start.Y) < LEAP_LEVEL
						and clearLine(victim, start + UP * height * 2, ignore)
						and clearLine(victim, start + across + UP * height, ignore)
						and clearLine(victim, start - across + UP * height, ignore)
						and clearLine(victim, land + UP * 12, ignore)
					then
						from, to, ground, way = start + UP * height, land + UP * height, land, leapWay
						found = true
						return
					end
				end
			end)
			if not found then
				return
			end
			local copy = copyOf(model, CFrame.lookAt(from, from + way), LEAP_SLOW)
			local copyRoot = copy:FindFirstChild("HumanoidRootPart") :: BasePart
			puppet = copy
			motion = Motion.new(copy, settings.Pack)
			motion:setBase(settings.Motions.Idle, 1)
			started = nil
			local victim = ground + way * back + UP * eye
			local head = copy:FindFirstChild("Head") :: BasePart?
			local look = if head then head.Position else from
			local facing = CFrame.lookAt(from, from + way).Rotation
			local function framing(at: Vector3): number
				local half = math.deg(math.atan(frame / 2 / math.max((at - victim).Magnitude, 0.1)))
				return math.clamp(2 * half, LEAP_FOV[1], LEAP_FOV[2])
			end
			local fov = framing(look)
			film(function(_, dt)
				if copy.Parent and motion then
					local t = if started then (os.clock() - started) * LEAP_SLOW else 0
					local along = math.clamp((t - kit.Takeoff) / (kit.Land - kit.Takeoff), 0, 1)
					copyRoot.CFrame = facing + from:Lerp(to, ease(along))
					motion:step(dt)
					local aim = (if head then head.Position else copyRoot.Position) + UP * LEAP_ABOVE
					look = look:Lerp(aim, 1 - math.exp(-dt * LEAP_FOLLOW))
					fov += (framing(look) - fov) * (1 - math.exp(-dt * LEAP_FOLLOW))
				end
				return CFrame.lookAt(victim, look), fov
			end)
			if not wait(0.6) then
				clear()
			end
		end,
		run = function(wait)
			if not puppet or not motion then
				return
			end
			local length = Motion.meta(settings.Pack, kit.Motion).duration
			motion:play(kit.Motion, LEAP_SLOW, nil, kit.InPlace)
			started = os.clock()
			local landed = false
			while os.clock() - (started :: number) < length / LEAP_SLOW + LEAP_HOLD do
				if not landed and (os.clock() - (started :: number)) * LEAP_SLOW >= kit.Land then
					landed = true
					FireEffects.shockwave(ground, kit.Radius)
				end
				if not wait(0) then
					break
				end
			end
			clear()
		end,
	}
end

-- `hero` on the plateau in the middle in the storm (owner, 2026-12-13: Shadowren's face, for snap zooms on the
-- trailer's beats, from his head and shoulders to his eyes, which light up on the last), in his pose of the lobby's
-- podium, which faces his front and shows his face (in his battle stance his head is bowed and turned aside). A copy
-- of him on this screen alone stands FACE_OFF studs off the plateau's middle across the arena, facing out from it
-- FACE_TURN degrees aside, with the boost floating over its middle taken out of the world on this screen for the
-- while; the camera stands FACE_BACK studs before him, FACE_LOW under his head, by the plateau's edge, and holds each
-- of FACE_FRAMES in turn for FACE_HOLD seconds, cut straight from one to the next: `frame` studs round the point
-- `below` studs under his head's middle filling the picture's height, closing in by FACE_PUSH of it over the hold.
-- On the last a light in FACE_GLOW's colour comes up before his eyes, to `brightness` over `rise` seconds. Without
-- the storm under way it brings the serpent first and waits FACE_STORM seconds for the storm to come in, before
-- its mark.
local FACE_OFF, FACE_TURN, FACE_BACK, FACE_LOW = 6, 50, 11, 1
local FACE_HOLD, FACE_PUSH, FACE_STORM = 1.6, 0.05, 10
local FACE_EYES = 0.13
local FACE_FRAMES = {
	{ frame = 3.4, below = 0.7 },
	{ frame = 1.6, below = 0 },
	{ frame = 0.95, below = FACE_EYES },
	{ frame = 0.6, below = FACE_EYES },
}
local FACE_GLOW = { color = Color3.fromRGB(255, 36, 24), brightness = 8, range = 4, ahead = 0.25, rise = 0.35 }
local function faceIn(hero: string): Shot
	local puppet: Model? = nil
	local boost: Instance? = nil
	local function clear()
		if puppet then
			puppet:Destroy()
		end
		puppet = nil
		if boost then
			unpark(boost)
		end
		boost = nil
	end
	local settings = Config.Heroes[hero]
	return {
		name = "face_" .. hero,
		ready = function(wait)
			clear()
			local beast = Workspace:FindFirstChild("Beast")
			if not beast or beast:GetAttribute("Phase") == "Dead" or beast:GetAttribute("Released") then
				ask("Serpent")
				if not wait(FACE_STORM) then
					return
				end
			end
			local model = cast(hero)
			local root = model and model:FindFirstChild("HumanoidRootPart") :: BasePart?
			local humanoid = model and model:FindFirstChildOfClass("Humanoid")
			if not model or not root or not humanoid then
				return
			end
			local centre, _, side = arena()
			local params = RaycastParams.new()
			params.FilterType = Enum.RaycastFilterType.Exclude
			params.FilterDescendantsInstances = HeroKit.leapIgnore()
			local spot = centre - side * FACE_OFF
			local way = CFrame.fromAxisAngle(UP, math.rad(FACE_TURN)):VectorToWorldSpace(-side)
			-- Not seeing all: the beast's body may arch over the plateau.
			local hit = Workspace:Raycast(spot + UP * 60, Vector3.new(0, -120, 0), params)
			local feet = if hit then hit.Position else spot
			local height = humanoid.HipHeight + root.Size.Y / 2
			local copy = copyOf(model, CFrame.lookAt(feet + UP * height, feet + UP * height + way), 1)
			puppet = copy
			local motion = Motion.new(copy, settings.Pack)
			local showcase = settings.Showcase or {}
			motion:setBase(showcase.Motion or settings.Motions.Idle, 1)
			local enter = showcase.Enter
			if enter and enter.Then == "Breathe" then
				motion:play(
					enter.Motion,
					1,
					enter.Until or Motion.meta(settings.Pack, enter.Motion).duration,
					true,
					true
				)
				motion:setSpeed(0)
				motion:breathe()
			end
			local effects = Workspace:FindFirstChild("BoostEffects")
			if effects then
				park(effects)
				boost = effects
			end
			local head = copy:FindFirstChild("Head") :: BasePart?
			local glow: PointLight? = nil
			if head then
				local front = Instance.new("Attachment")
				front.Position = Vector3.new(0, -FACE_EYES, -(head.Size.Z / 2 + FACE_GLOW.ahead))
				front.Parent = head
				local light = Instance.new("PointLight")
				light.Color = FACE_GLOW.color
				light.Range = FACE_GLOW.range
				light.Brightness = 0
				light.Shadows = false
				light.Parent = front
				glow = light
			end
			film(function(t, dt)
				if copy.Parent then
					motion:step(dt)
				end
				-- His head as the pose has it (it takes a frame to come on him), breathing with him.
				local eye = if head then head.Position else feet + UP * height * 2
				local at = eye + way * FACE_BACK - UP * FACE_LOW
				local k = math.clamp(math.floor(t / FACE_HOLD) + 1, 1, #FACE_FRAMES)
				local hold = FACE_FRAMES[k]
				local u = math.clamp(t / FACE_HOLD - (k - 1), 0, 1)
				if glow then
					local lit = if k == #FACE_FRAMES then ease(u * FACE_HOLD / FACE_GLOW.rise) else 0
					glow.Brightness = FACE_GLOW.brightness * lit
				end
				local target = eye - UP * hold.below
				local frame = hold.frame * (1 - FACE_PUSH * ease(u))
				local fov = 2 * math.deg(math.atan(frame / 2 / (target - at).Magnitude))
				return CFrame.lookAt(at, target), fov
			end)
			if not wait(0.6) then
				clear()
			end
		end,
		run = function(wait)
			if not puppet then
				return
			end
			-- The holds count from the mark: the camera starts over at the first.
			film(view :: View)
			wait(FACE_HOLD * #FACE_FRAMES)
			clear()
		end,
	}
end

local function lobbyShots(podium: Podium): { Shot }
	local list = {}
	for _, hero in Config.Film.Cast do
		table.insert(list, {
			name = "transform_" .. hero,
			run = function(wait)
				podium.view(0.5, nil, 0.6)
				if wait(0.8) then
					podium.transform(hero)
					wait(2)
				end
			end,
		})
	end
	return list
end

local function matchShots(): { Shot }
	local list = {
		leapAt("near", 8, 3, 9, true),
		leapAt("low", 10, 1.8, 11, true),
		leapAt("over", 7, 4, 8, false),
		pads("Blue"),
		pads("Red"),
	}
	for n = 1, 2 * Config.HeroesPerTeam do
		table.insert(list, closeUp(n))
	end
	table.insert(list, flyOver())
	table.insert(list, stands())
	for n = 1, DUELS do
		table.insert(list, duel(n))
	end
	for _, shot in
		{
			throne("Blue"),
			throne("Red"),
			wide(),
			serpent(false),
			serpent(true),
			storm(),
			faceIn("Shadowren"),
			siege(),
		}
	do
		table.insert(list, shot)
	end
	return list
end

local function step(dt: number)
	if not on then
		return
	end
	local camera = Workspace.CurrentCamera
	if view then
		local cf, fov = view(os.clock() - viewSince, dt)
		held = { cf = cf, fov = fov }
	end
	if held then
		camera.CameraType = Enum.CameraType.Scriptable
		camera.CFrame = held.cf
		camera.FieldOfView = held.fov
	end
end

-- For the accounts of Config.Film.Owners: in the lobby with its `podium`, in a match without.
function Film.start(podium: Podium?)
	if not table.find(SETTINGS.Owners, player.UserId) then
		return
	end
	shots = if podium then lobbyShots(podium) else matchShots()
	inMatch = podium == nil
	if not podium then
		local net = ReplicatedStorage:WaitForChild("Net")
		remote = net:WaitForChild("Film", 30) :: RemoteEvent?
		local active = net:WaitForChild("Active", 30) :: RemoteEvent?
		local motion = net:WaitForChild("HeroMotion", 30) :: RemoteEvent?
		if motion then
			motion.OnClientEvent:Connect(function(character, key, _, landing)
				if key ~= "R" or typeof(character) ~= "Instance" or not character:IsA("Model") then
					return
				end
				local settings = Config.Heroes[character:GetAttribute("Hero") or ""]
				local kit = settings and settings.Kit.R
				if kit then
					ults[character] = {
						till = os.clock() + math.max(kit.Land or 0, kit.Busy or 0, kit.Move or 0, 2) + 1,
						spot = if typeof(landing) == "Vector3" then landing else nil,
						high = if kit.Rise then character:GetPivot().Position + UP * kit.Rise else nil,
					}
				end
			end)
		end
		task.spawn(function()
			while active do
				task.wait(ACTIVE_EVERY)
				if on then
					active:FireServer()
				end
			end
		end)
	end
	UserInputService.InputBegan:Connect(function(input, processed)
		if processed then
			return
		end
		if input.KeyCode == SETTINGS.Toggle then
			setOn(not on)
		elseif on and input.KeyCode == SETTINGS.Next then
			play(index % #shots + 1)
		elseif on and input.KeyCode == SETTINGS.Again then
			play(math.max(1, index))
		elseif on and input.KeyCode == SETTINGS.All then
			play(index % #shots + 1, true)
		elseif input.KeyCode == SETTINGS.Swap then
			ask("Swap")
		end
	end)
	RunService:BindToRenderStep("Film", Enum.RenderPriority.Camera.Value + 10, step)
	local ok, saved = pcall(TeleportService.GetTeleportSetting, TeleportService, SETTING)
	if ok and saved == true then
		setOn(true)
	end
end

return Film
