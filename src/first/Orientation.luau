-- Defend The Master is played sideways (owner, 2026-12-08), and by touch the player turns it so himself: the game
-- never turns the screen on its own while he holds it upright (owner: "het draaien zelf zie je niet"). From the
-- client's first line (LoadingScreen) the screen follows the device (Sensor, as StarterGui's own ScreenOrientation),
-- and while it stands upright a screen over everything shows a phone turning on its side over TURN YOUR PHONE; the
-- loading screen under it is plain black meanwhile (Loading.show). Once he has turned it, it stays sideways
-- (LandscapeSensor: either way round, never upright again, so a phone held up in a match does not turn it). With the
-- device's rotation lock on the screen does not follow it (owner, 2026-12-08: his is locked), but its motion sensor
-- still reads: the moment gravity says it is held on its side the game turns the screen, so it still turns with his
-- hand. Without a motion sensor it turns after FORCE seconds upright, and with one after LATE (a phone lying flat
-- reads neither way). Roblox's own join screen before all this is the app's, which no game reaches. The log (Trace)
-- marks the screen standing upright and turning sideways, after how long and by what: the device, the tilt or the
-- timer.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Trace = require(script.Parent:WaitForChild("Trace"))

local Orientation = {}

-- How long the screen stands upright before the turn screen shows (not for a moment's size on joining), and before the
-- game turns it itself without a motion sensor and with one.
local SETTLE, FORCE, LATE = 0.25, 3, 8
-- Held on its side: gravity pulls along the device's short side (X) more than TILT of its whole and more than along its
-- long side; read every TILT_EVERY seconds while the screen stands upright.
local TILT, TILT_EVERY = 0.6, 0.1
-- Over every screen, the loading screen (1000) and the mouse's gauntlet (2000) included.
local ORDER = 3000
-- The phone on the turn screen in shares of the screen's width: its size, its middle's height in shares of the
-- screen's height, and how it turns (degrees, seconds, and the pause at either end). Round it the loading screen's soft
-- light (Loading's LIGHT) and a gold arc that fades along its length and turns with it, both as wide as LIGHT and ARC;
-- the heights of the words under it and their sizes.
local PHONE = Vector2.new(0.26, 0.48)
local PHONE_AT = 0.38
local LIGHT, LIGHT_IMAGE = 1.1, "rbxassetid://87753297282222"
local ARC, ARC_EDGE = 0.66, 5
local TITLE_AT, TITLE_HIGH = 0.66, 0.13
local LINE_AT, LINE_HIGH = 0.745, 0.065
local TURN, TURN_TIME, TURN_PAUSE = -90, 0.75, 0.6
local CREAM = Color3.fromRGB(252, 242, 214)
local EDGE = Color3.fromRGB(70, 42, 20)
local GOLD = Color3.fromRGB(255, 214, 90)
local GOLD_DARK = Color3.fromRGB(200, 120, 20)

local screen: ScreenGui? = nil
local spins: { Tween } = {}
local serial = 0

-- Whether the game is played by touch, as the client's Touch.on (which ReplicatedFirst cannot reach).
function Orientation.touch(): boolean
	if RunService:IsStudio() and Workspace:GetAttribute("TestTouch") == true then
		return true
	end
	return UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
end

-- Whether the screen stands upright: taller than wide.
function Orientation.upright(): boolean
	local camera = Workspace.CurrentCamera
	local size = if camera then camera.ViewportSize else Vector2.zero
	return size.Y > size.X
end

local function text(parent: Instance, words: string, y: number, high: number, colour: Color3, edge: number)
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.Position = UDim2.fromScale(0.5, y)
	label.SizeConstraint = Enum.SizeConstraint.RelativeXX
	label.Size = UDim2.fromScale(0.86, high)
	label.Font = Enum.Font.FredokaOne
	label.Text = words
	label.TextScaled = true
	label.TextColor3 = colour
	label.Parent = parent
	local stroke = Instance.new("UIStroke")
	stroke.Color = EDGE
	stroke.Thickness = edge
	stroke.LineJoinMode = Enum.LineJoinMode.Round
	stroke.Parent = label
end

local function corner(parent: Instance, radius: number)
	local round = Instance.new("UICorner")
	round.CornerRadius = UDim.new(radius, 0)
	round.Parent = parent
end

-- A square in shares of `parent`'s width round `x`, `y` of it.
local function square(parent: Instance, class: string, x: number, y: number, size: number): any
	local item = Instance.new(class)
	item.BackgroundTransparency = 1
	item.AnchorPoint = Vector2.new(0.5, 0.5)
	item.Position = UDim2.fromScale(x, y)
	item.SizeConstraint = Enum.SizeConstraint.RelativeXX
	item.Size = UDim2.fromScale(size, size)
	item.Parent = parent
	return item
end

-- Round the phone two arcs of gold dots, each growing and brightening towards its head, the way it turns (left, so
-- against the clock), as the turn sign on a phone's own button.
local function arcs(parent: Instance)
	local holder = square(parent, "Frame", 0.5, PHONE_AT, ARC)
	holder.Name = "Arcs"
	local dots = 8
	for _, from in { -8, 172 } do
		for i = 1, dots do
			local share = (i - 1) / (dots - 1)
			local angle = math.rad(from - share * 74)
			local size = 0.022 + 0.026 * share + (if i == dots then 0.018 else 0)
			local dot = square(holder, "Frame", 0.5 + 0.5 * math.cos(angle), 0.5 + 0.5 * math.sin(angle), size)
			dot.BackgroundTransparency = 0.8 - 0.8 * share
			dot.BackgroundColor3 = GOLD
			corner(dot, 0.5)
		end
	end
	return holder
end

-- The turn screen: black, taking every touch, with the phone (gold screen, dark body with its speaker, a light edge)
-- in the loading screen's light and between its arcs, over the words.
local function build(playerGui: PlayerGui): ScreenGui
	local gui = Instance.new("ScreenGui")
	gui.Name = "TurnDevice"
	gui.IgnoreGuiInset = true
	gui.ScreenInsets = Enum.ScreenInsets.None
	gui.ResetOnSpawn = false
	gui.DisplayOrder = ORDER
	gui.Enabled = false
	local back = Instance.new("TextButton")
	back.Text = ""
	back.AutoButtonColor = false
	back.Selectable = false
	back.Size = UDim2.fromScale(1, 1)
	back.BackgroundColor3 = Color3.new(0, 0, 0)
	back.BorderSizePixel = 0
	back.Parent = gui

	local light = square(back, "ImageLabel", 0.5, PHONE_AT, LIGHT)
	light.Image = LIGHT_IMAGE
	light.ImageTransparency = 0.8
	arcs(back)
	local phone = Instance.new("Frame")
	phone.Name = "Phone"
	phone.AnchorPoint = Vector2.new(0.5, 0.5)
	phone.Position = UDim2.fromScale(0.5, PHONE_AT)
	phone.SizeConstraint = Enum.SizeConstraint.RelativeXX
	phone.Size = UDim2.fromScale(PHONE.X, PHONE.Y)
	phone.BackgroundColor3 = Color3.fromRGB(46, 34, 26)
	phone.Parent = back
	corner(phone, 0.2)
	local rim = Instance.new("UIStroke")
	rim.Color = CREAM
	rim.Thickness = ARC_EDGE
	rim.Parent = phone
	local speaker = Instance.new("Frame")
	speaker.AnchorPoint = Vector2.new(0.5, 0.5)
	speaker.Position = UDim2.fromScale(0.5, 0.032)
	speaker.Size = UDim2.fromScale(0.3, 0.018)
	speaker.BackgroundColor3 = CREAM
	speaker.BackgroundTransparency = 0.4
	speaker.ZIndex = 2
	speaker.Parent = phone
	corner(speaker, 0.5)
	local glass = Instance.new("Frame")
	glass.AnchorPoint = Vector2.new(0.5, 0.5)
	glass.Position = UDim2.fromScale(0.5, 0.5)
	glass.Size = UDim2.fromScale(0.84, 0.88)
	glass.BackgroundColor3 = Color3.new(1, 1, 1)
	glass.Parent = phone
	corner(glass, 0.14)
	local shine = Instance.new("UIGradient")
	shine.Rotation = 90
	shine.Color = ColorSequence.new(GOLD, GOLD_DARK)
	shine.Parent = glass

	text(back, "TURN YOUR PHONE", TITLE_AT, TITLE_HIGH, Color3.new(1, 1, 1), 5)
	text(back, "Defend The Master is played sideways", LINE_AT, LINE_HIGH, CREAM, 3)

	gui.Parent = playerGui
	return gui
end

local function show(playerGui: PlayerGui)
	local gui = screen or build(playerGui)
	screen = gui
	if gui.Enabled then
		return
	end
	gui.Enabled = true
	local info = TweenInfo.new(TURN_TIME, Enum.EasingStyle.Back, Enum.EasingDirection.InOut, -1, true, TURN_PAUSE)
	for _, name in { "Phone", "Arcs" } do
		local item = gui:FindFirstChild(name, true) :: Frame
		item.Rotation = 0
		local spin = TweenService:Create(item, info, { Rotation = TURN })
		spin:Play()
		table.insert(spins, spin)
	end
end

local function hide()
	for _, spin in spins do
		spin:Cancel()
	end
	table.clear(spins)
	if screen then
		screen.Enabled = false
	end
end

-- Whether the device is held on its side, by its motion sensor's gravity.
local function tilted(): boolean
	if not UserInputService.AccelerometerEnabled then
		return false
	end
	local ok, gravity = pcall(UserInputService.GetDeviceGravity, UserInputService)
	if not ok or not gravity then
		return false
	end
	local pull = gravity.Position
	return math.abs(pull.X) > TILT and math.abs(pull.X) > math.abs(pull.Y)
end

-- By touch lets the screen follow the device and shows the turn screen while it stands upright, until it is sideways
-- and stays so; any other device is sideways at once.
function Orientation.start()
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui") :: PlayerGui
	if not Orientation.touch() then
		playerGui.ScreenOrientation = Enum.ScreenOrientation.LandscapeSensor
		return
	end
	playerGui.ScreenOrientation = Enum.ScreenOrientation.Sensor
	-- For the log: since when the screen stands upright, and what turned it: the device, the tilt or the timer.
	local uprightSince: number? = nil
	local by = "device"
	local function sideways()
		playerGui.ScreenOrientation = Enum.ScreenOrientation.LandscapeSensor
	end
	local function check()
		serial += 1
		local mine = serial
		if not Orientation.upright() then
			hide()
			sideways()
			if uprightSince then
				Trace.mark("orientation.sideways", {
					after = math.floor((os.clock() - uprightSince) * 10) / 10,
					by = by,
				})
				uprightSince = nil
			end
			return
		end
		if not uprightSince then
			uprightSince, by = os.clock(), "device"
			Trace.mark("orientation.upright", { sensor = UserInputService.AccelerometerEnabled })
		end
		task.delay(SETTLE, function()
			if mine == serial and Orientation.upright() then
				show(playerGui)
			end
		end)
		task.spawn(function()
			while mine == serial and Orientation.upright() do
				if tilted() then
					by = "tilt"
					sideways()
					return
				end
				task.wait(TILT_EVERY)
			end
		end)
		task.delay(if UserInputService.AccelerometerEnabled then LATE else FORCE, function()
			if mine == serial and Orientation.upright() then
				by = "timer"
				sideways()
			end
		end)
	end
	local watched: RBXScriptConnection? = nil
	local function watch()
		if watched then
			watched:Disconnect()
		end
		local camera = Workspace.CurrentCamera
		watched = if camera then camera:GetPropertyChangedSignal("ViewportSize"):Connect(check) else nil
		check()
	end
	Workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(watch)
	watch()
end

return Orientation
