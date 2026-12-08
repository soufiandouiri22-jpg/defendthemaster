-- Whether the game is played by touch: a phone or tablet without a keyboard, where Wild Rift's controls (TouchHud)
-- stand in for the keys and the mouse, and the HUD and the menu make room for the thumbs. With a keyboard the desktop
-- controls stay, also on a tablet. Studio's Workspace attribute "TestTouch" turns it on with a mouse and keyboard too,
-- to see the touch layout there (Studio's device emulator gives real touches).

local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Touch = {}

-- The touch controls' scale: the HUD's 1080-high design units against the screen's points, so the buttons are a
-- thumb's size on every phone and tablet and a larger screen gains room rather than larger buttons.
local LOW, HIGH = 0.34, 0.46

function Touch.on(): boolean
	if RunService:IsStudio() and Workspace:GetAttribute("TestTouch") == true then
		return true
	end
	return UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
end

-- `desktop` with a mouse and keys, `touch` by touch (a tip's words, a key's name).
function Touch.either<T>(desktop: T, touch: T): T
	return if Touch.on() then touch else desktop
end

function Touch.scale(): number
	local camera = Workspace.CurrentCamera
	local height = if camera then camera.ViewportSize.Y else 1080
	return math.clamp(height / 1080, LOW, HIGH)
end

-- Fits `gui` to the screen at Touch.scale, inside the screen's safe area (clear of a notch and rounded corners).
function Touch.scaled(gui: ScreenGui)
	gui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
	local scale = Instance.new("UIScale")
	scale.Parent = gui
	local function fit()
		scale.Scale = Touch.scale()
	end
	fit()
	local camera = Workspace.CurrentCamera
	if camera then
		camera:GetPropertyChangedSignal("ViewportSize"):Connect(fit)
	end
end

return Touch
