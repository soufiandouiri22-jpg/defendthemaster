-- This client's part of the game's log (TraceService, read with Tools/trace.py): what happened when, from the first
-- frame on. It lives in ReplicatedFirst so the loading screen can log too; what it marks waits here until the server's
-- Net.Trace is there and then goes over every SEND seconds, stamped with the server's clock. On its own it marks the
-- client's errors and warnings, the screen and device, every click on a free mouse (where it went), the mouse's
-- behaviour as it changes, every STATS seconds the frame rate, ping and memory, what the memory is spent on (Memory) and
-- what a frame costs (RENDER),
-- every other time what the world and this player's screens hold, and every frame the screen stood still (HITCH).

local GuiService = game:GetService("GuiService")
local LogService = game:GetService("LogService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ScriptContext = game:GetService("ScriptContext")
local Stats = game:GetService("Stats")
local TeleportService = game:GetService("TeleportService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Memory = require(script.Parent:WaitForChild("Memory"))

local Trace = {}

-- How often the marks go to the server, how many at once, and how many this client may mark in all.
local SEND, BATCH, MOST = 1, 40, 3000
-- How often the frame rate, ping and memory are marked, and how many warnings and clicks are marked at most.
local STATS, WARNINGS, CLICKS = 30, 200, 400
-- What a frame costs (Stats), read every RENDER_EVERY seconds and marked every STATS seconds as the mean of those
-- reads ("client.render"), to tell what makes a phone work hard and warm: the whole frame, the render's CPU and GPU
-- time and physics' (milliseconds, in TIMES), and the draw calls and triangles of the world, its shadows and the
-- screens.
local RENDER_EVERY = 1
local RENDER = {
	frame = "FrameTime",
	cpu = "RenderCPUFrameTime",
	gpu = "RenderGPUFrameTime",
	physics = "PhysicsStepTime",
	calls = "SceneDrawcallCount",
	triangles = "SceneTriangleCount",
	shadowCalls = "ShadowsDrawcallCount",
	screenCalls = "UI2DDrawcallCount",
	screenTriangles = "UI2DTriangleCount",
}
local TIMES = { frame = true, cpu = true, gpu = true, physics = true }
-- A frame longer than HITCH seconds, the screen standing still, is marked ("client.hitch") with what was marked in the
-- RECENT seconds before it and the memory then; at most every HITCH_GAP seconds, HITCHES times in all (owner,
-- 2026-11-29: the picture stood still while the sound went on).
local HITCH, RECENT, HITCH_GAP, HITCHES = 0.25, 2, 3, 150

local START = os.clock()
local queue: { any } = {}
local marked = 0
local started = false
-- The last kinds marked, and when (os.clock), for what went before a hitch.
local recent: { { at: number, kind: string } } = {}

local function now(): number
	local ok, time = pcall(Workspace.GetServerTimeNow, Workspace)
	return if ok and time > 0 then time else DateTime.now().UnixTimestampMillis / 1000
end

-- Marks `kind` (a short dotted name, "loading.stage") with `data` (a flat table of numbers, booleans and short
-- strings) at this moment.
function Trace.mark(kind: string, data: { [string]: any }?)
	if marked >= MOST then
		return
	end
	marked += 1
	table.insert(queue, { t = now(), c = math.floor((os.clock() - START) * 1000) / 1000, k = kind, d = data })
	table.insert(recent, { at = os.clock(), kind = kind })
	if #recent > 12 then
		table.remove(recent, 1)
	end
end

-- The path of `item` from its ScreenGui down, for the log.
local function path(item: Instance): string
	local names = {}
	local at: Instance? = item
	while at and not at:IsA("PlayerGui") and #names < 6 do
		table.insert(names, 1, at.Name)
		at = at.Parent
	end
	return table.concat(names, ".")
end

-- Starts marking on its own and sending; once only.
function Trace.start()
	if started then
		return
	end
	started = true
	local camera = Workspace.CurrentCamera
	Trace.mark("client.start", {
		screen = if camera then `{camera.ViewportSize.X}x{camera.ViewportSize.Y}` else nil,
		mouse = UserInputService.MouseEnabled,
		touch = UserInputService.TouchEnabled,
		pad = UserInputService.GamepadEnabled,
		place = game.PlaceVersion,
	})

	ScriptContext.Error:Connect(function(message, stack, origin)
		Trace.mark("error", {
			message = string.sub(message, 1, 300),
			stack = string.sub(stack, 1, 300),
			script = if origin then origin:GetFullName() else nil,
		})
	end)
	local warnings = 0
	LogService.MessageOut:Connect(function(message, kind)
		if kind == Enum.MessageType.MessageWarning and warnings < WARNINGS then
			warnings += 1
			Trace.mark("warning", { message = string.sub(message, 1, 300) })
		end
	end)

	local clicks = 0
	UserInputService.InputBegan:Connect(function(input, processed)
		if
			input.UserInputType ~= Enum.UserInputType.MouseButton1
			or UserInputService.MouseBehavior == Enum.MouseBehavior.LockCenter
			or clicks >= CLICKS
		then
			return
		end
		clicks += 1
		local at = UserInputService:GetMouseLocation()
		local playerGui = Players.LocalPlayer:FindFirstChild("PlayerGui") :: PlayerGui?
		local inset = GuiService:GetGuiInset()
		local under = if playerGui then playerGui:GetGuiObjectsAtPosition(at.X - inset.X, at.Y - inset.Y) else {}
		-- What lies under the mouse's own picture (Loading.pointer's gauntlet).
		local top = nil
		for _, item in under do
			local gui = item:FindFirstAncestorWhichIsA("LayerCollector")
			if not gui or gui.Name ~= "Pointer" then
				top = item
				break
			end
		end
		Trace.mark("click", {
			x = math.floor(at.X),
			y = math.floor(at.Y),
			processed = processed,
			top = if top then path(top) else nil,
		})
	end)
	TeleportService.TeleportInitFailed:Connect(function(_, result, message)
		Trace.mark("teleport.failed", { result = result.Name, message = string.sub(message, 1, 300) })
	end)
	UserInputService:GetPropertyChangedSignal("MouseBehavior"):Connect(function()
		Trace.mark("mouse.behavior", { to = UserInputService.MouseBehavior.Name })
	end)

	task.spawn(function()
		local frames = 0
		local since = os.clock()
		local last, hitchAt, hitches = os.clock(), -math.huge, 0
		RunService.RenderStepped:Connect(function()
			frames += 1
			local clock = os.clock()
			local frame = clock - last
			last = clock
			if frame >= HITCH and clock - hitchAt >= HITCH_GAP and hitches < HITCHES then
				hitchAt, hitches = clock, hitches + 1
				local before = {}
				for _, entry in recent do
					if clock - frame - entry.at <= RECENT then
						table.insert(before, entry.kind)
					end
				end
				Trace.mark("client.hitch", {
					ms = math.round(frame * 1000),
					lua = math.round(gcinfo() / 1024),
					memory = math.floor(Stats:GetTotalMemoryUsageMb()),
					before = if #before > 0 then table.concat(before, " ") else nil,
				})
			end
		end)
		local round = 0
		while true do
			task.wait(STATS)
			local fps = frames / (os.clock() - since)
			frames, since = 0, os.clock()
			Trace.mark("client.stats", {
				fps = math.floor(fps + 0.5),
				ping = math.floor(Players.LocalPlayer:GetNetworkPing() * 1000),
				memory = math.floor(Stats:GetTotalMemoryUsageMb()),
			})
			Trace.mark("client.memory", Memory.sample())
			round += 1
			if round % 2 == 0 then
				local objects = Memory.objects(Workspace)
				local playerGui = Players.LocalPlayer:FindFirstChild("PlayerGui")
				objects.screens = if playerGui then #playerGui:GetDescendants() else 0
				Trace.mark("client.objects", objects)
			end
		end
	end)

	task.spawn(function()
		local sums: { [string]: number } = {}
		local reads, since = 0, os.clock()
		while true do
			task.wait(RENDER_EVERY)
			for name, property in RENDER do
				local ok, value = pcall(function()
					return (Stats :: any)[property]
				end)
				if ok and typeof(value) == "number" then
					sums[name] = (sums[name] or 0) + value
				end
			end
			reads += 1
			if os.clock() - since >= STATS then
				local data = {}
				for name, sum in sums do
					local mean = sum / reads
					data[name] = if TIMES[name] then math.round(mean * 10000) / 10 else math.round(mean)
				end
				Trace.mark("client.render", data)
				table.clear(sums)
				reads, since = 0, os.clock()
			end
		end
	end)

	task.spawn(function()
		local net = ReplicatedStorage:WaitForChild("Net", math.huge)
		local remote = net:WaitForChild("Trace", math.huge) :: RemoteEvent
		while true do
			if #queue > 0 then
				local batch = table.move(queue, 1, math.min(#queue, BATCH), 1, {})
				queue = table.move(queue, #batch + 1, #queue, 1, {})
				remote:FireServer(batch)
			end
			task.wait(SEND)
		end
	end)
end

return Trace
