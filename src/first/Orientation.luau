-- Defend The Master is played sideways (owner, 2026-12-08), the way Roblox's sideways games are (owner, 2026-12-09):
-- StarterGui's ScreenOrientation is LandscapeSensor, either way round and never upright, and the PlayerGui's is asked
-- for the same from the client's first line (LoadingScreen). The game has no screen of its own to turn the phone and
-- no timer turning it: with the device's rotation lock on Roblox turns the screen itself while loading. At the end of
-- loading Roblox lays StarterGui's own back over the screen without the PlayerGui's changing (the log, 2026-12-09), so
-- StarterGui following the device (Sensor) stood a screen the game had turned upright again. Until it has turned the loading screen
-- is plain black (Loading.show), so only black turns. The log (Trace) marks the screen standing upright on starting
-- and turning sideways, after how long.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Trace = require(script.Parent:WaitForChild("Trace"))

local Orientation = {}

-- How long the client waits at most for the screen's real size on starting (the first frames have none).
local SIZE_WAIT = 2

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

local function sized(): boolean
	local camera = Workspace.CurrentCamera
	return camera ~= nil and camera.ViewportSize.X > 1 and camera.ViewportSize.Y > 1
end

-- For the log: by touch a screen upright once it has its size, and how long after that it turned sideways.
local function watch()
	local since = os.clock()
	while not sized() and os.clock() - since < SIZE_WAIT do
		task.wait()
	end
	if not Orientation.upright() then
		return
	end
	local upright = os.clock()
	Trace.mark("orientation.upright")
	local camera = Workspace.CurrentCamera
	if not camera then
		return
	end
	local turned: RBXScriptConnection
	turned = camera:GetPropertyChangedSignal("ViewportSize"):Connect(function()
		if not Orientation.upright() then
			turned:Disconnect()
			Trace.mark("orientation.sideways", { after = math.floor((os.clock() - upright) * 10) / 10 })
		end
	end)
end

function Orientation.start()
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui") :: PlayerGui
	playerGui.ScreenOrientation = Enum.ScreenOrientation.LandscapeSensor
	if Orientation.touch() then
		task.spawn(watch)
	end
end

return Orientation
