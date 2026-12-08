-- Where the touch controls stand (TouchHud), after Wild Rift's layout: the joystick in the bottom left; in the bottom
-- right the big attack button with the abilities in a quarter circle round it (M2 lowest, then E, the ultimate R on
-- top), the dash and the potion low beside it, the jump in the corner over it. Each one's middle is measured in the
-- touch controls' units (Touch.scale) from its side of the screen and from the bottom, as in its corner; the player
-- moves and sizes them in the HUD editor (TouchLayout.editor, from the settings), which the profile keeps
-- (Settings.TouchLayout, the edge in TouchEdge).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local Profile = require(ReplicatedStorage.Shared.Profile)
local Preferences = require(script.Parent.Preferences)
local Touch = require(script.Parent.Touch)
local UiSound = require(script.Parent.UiSound)
local UiStyle = require(script.Parent.UiStyle)
local Widgets = require(script.Parent.Widgets)

local TouchLayout = {}

local C = UiStyle.Colors

export type Spot = { left: boolean, x: number, y: number, size: number }

TouchLayout.DEFAULTS = {
	Joystick = { left = true, x = 330, y = 300, size = 340 },
	Attack = { left = false, x = 220, y = 210, size = 260 },
	M2 = { left = false, x = 510, y = 270, size = 165 },
	E = { left = false, x = 440, y = 465, size = 165 },
	R = { left = false, x = 250, y = 535, size = 175 },
	Dash = { left = false, x = 450, y = 95, size = 130 },
	Jump = { left = false, x = 85, y = 440, size = 120 },
	Potion = { left = false, x = 625, y = 95, size = 110 },
} :: { [string]: Spot }

-- What the editor calls each one.
TouchLayout.NAMES = {
	Joystick = "MOVE",
	Attack = "ATTACK",
	M2 = "M2",
	E = "E",
	R = "ULTIMATE",
	Dash = "DASH",
	Jump = "JUMP",
	Potion = "POTION",
}

-- The farthest the edge setting (TouchEdge, 0 to 1) moves everything in from the sides.
local EDGE = 120
-- An icon's share of a disc's face: the square inside its circle is 1 / sqrt(2) of it.
local ICON = 0.7

-- Where `id` stands with `layout` (the saved one by default) and `edge` (TouchEdge): its middle from its side and the
-- bottom, and its size.
function TouchLayout.spot(id: string, layout: any?, edge: number?): Spot
	local base = TouchLayout.DEFAULTS[id]
	local moved = (layout or Preferences.get("TouchLayout") or {})[id]
	local inward = (edge or Preferences.get("TouchEdge") or 0) * EDGE
	local x, y, size = base.x, base.y, base.size
	if typeof(moved) == "table" then
		x, y = moved.X or x, moved.Y or y
		size = base.size * (moved.S or 1)
	end
	return { left = base.left, x = x + inward, y = y, size = size }
end

-- The position of a spot's middle in a touch screen (anchor 0.5, 0.5).
function TouchLayout.position(spot: Spot): UDim2
	return if spot.left then UDim2.new(0, spot.x, 1, -spot.y) else UDim2.new(1, -spot.x, 1, -spot.y)
end

-- A round button of the touch controls in the HUD's look: a gold ring round a dark face, `size` across. What is on
-- the face keeps to the circle by its own shape, not by a CanvasGroup's clipping: a phone short of graphics memory
-- draws a CanvasGroup as a plain frame, clipped square, and an icon's corners stood out of the circle (owner,
-- 2026-12-08).
function TouchLayout.disc(parent: Instance, name: string, size: number): (Frame, Frame)
	local ring = UiStyle.frame(parent, UDim2.fromOffset(size, size), nil, Vector2.new(0.5, 0.5))
	ring.Name = name
	UiStyle.corner(ring, UDim.new(0.5, 0))
	UiStyle.gradient(ring, C.Gold, C.GoldDark)
	UiStyle.stroke(ring, C.Edge, 3)
	local face = Instance.new("Frame")
	face.Name = "Face"
	face.AnchorPoint = Vector2.new(0.5, 0.5)
	face.Position = UDim2.fromScale(0.5, 0.5)
	face.Size = UDim2.new(1, -12, 1, -12)
	face.BackgroundColor3 = Color3.new(1, 1, 1)
	face.BorderSizePixel = 0
	face.Parent = ring
	UiStyle.corner(face, UDim.new(0.5, 0))
	UiStyle.gradient(face, Color3.fromRGB(96, 66, 40), Color3.fromRGB(44, 28, 16))
	return ring, face
end

-- A word over a disc's face, `size` high.
function TouchLayout.word(face: Instance, text: string, size: number): TextLabel
	local label = UiStyle.text(face, text, size, C.Cream, C.Edge)
	label.Size = UDim2.fromScale(1, 1)
	label.ZIndex = 4
	return label
end

-- An icon on a disc's face, as large as a square inside its circle: an ability's picture reaches into its corners.
function TouchLayout.icon(face: Instance, image: string): ImageLabel
	local icon = Instance.new("ImageLabel")
	icon.Name = "Icon"
	icon.BackgroundTransparency = 1
	icon.Image = image
	icon.ScaleType = Enum.ScaleType.Fit
	icon.Size = UDim2.fromScale(ICON, ICON)
	icon.Position = UDim2.fromScale(0.5, 0.5)
	icon.AnchorPoint = Vector2.new(0.5, 0.5)
	icon.ZIndex = 2
	icon.Parent = face
	return icon
end

-- What a disc shows of `id` in the editor: the icons of the hero he played last for his attacks and the potion's,
-- else its name; whether it is an icon.
local function dress(face: Frame, id: string, size: number): boolean
	local hero = Config.Heroes[Players.LocalPlayer:GetAttribute("LastHero") or ""]
	local image = hero and hero.Icons and hero.Icons[if id == "Attack" then "M1" else id]
	if id == "Potion" and Config.Items.HealthPotion then
		image = Config.Items.HealthPotion.Icon
	end
	if image then
		TouchLayout.icon(face, image)
		return true
	end
	TouchLayout.word(face, TouchLayout.NAMES[id], math.floor(size * 0.2))
	return false
end

-- The HUD editor (from the settings, Lobby.SettingsPage), as Wild Rift's: every button where `layout` and `edge` have
-- it, on a dark screen, dragged to move it; the one last touched is lit and the size slider is its; the edge slider
-- moves everything in from the sides. RESET puts all back as it was made, CANCEL leaves without a change, DONE hands
-- the new layout and edge to `done` (the settings' SAVE keeps them).
function TouchLayout.editor(layout: any, edge: number, done: (layout: any, edge: number) -> ())
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
	local working: { [string]: { X: number, Y: number, S: number } } = {}
	for _, id in Profile.TOUCH_BUTTONS do
		local spot = TouchLayout.spot(id, layout, 0)
		working[id] = { X = spot.x, Y = spot.y, S = spot.size / TouchLayout.DEFAULTS[id].size }
	end
	local inward = edge
	local picked = "Attack"
	local connections: { RBXScriptConnection } = {}

	-- The dark screen, the buttons over it at their size in a match, and the panel over those.
	local back = Instance.new("ScreenGui")
	back.Name = "TouchEditor"
	back.ResetOnSpawn = false
	back.IgnoreGuiInset = true
	back.Parent = playerGui
	back.DisplayOrder = 40
	local veil = Widgets.veil(back, 0.12)
	veil.BackgroundColor3 = Color3.fromRGB(24, 18, 12)
	local field = Instance.new("ScreenGui")
	field.Name = "TouchEditorButtons"
	field.ResetOnSpawn = false
	field.IgnoreGuiInset = true
	field.Parent = playerGui
	field.DisplayOrder = 41
	Touch.scaled(field)
	local top = UiStyle.screen("TouchEditorPanel", playerGui, 42)

	local discs: { [string]: Frame } = {}
	local function place()
		for id, ring in discs do
			local spot = TouchLayout.spot(id, working, inward)
			ring.Position = TouchLayout.position(spot)
			ring.Size = UDim2.fromOffset(spot.size, spot.size)
			local stroke = ring:FindFirstChildOfClass("UIStroke") :: UIStroke
			stroke.Color = if id == picked then Color3.fromRGB(255, 244, 200) else C.Edge
			stroke.Thickness = if id == picked then 6 else 3
			-- The one being moved over the others.
			ring.ZIndex = if id == picked then 2 else 1
		end
	end

	local _, panel =
		UiStyle.panel(top, UDim2.fromOffset(1120, 250), UDim2.new(0.5, 0, 0, 24), Vector2.new(0.5, 0), 18, 6)
	local title = Widgets.label(panel, "EDIT TOUCH HUD", 40, C.Ink)
	title.Size = UDim2.new(1, 0, 0, 50)
	title.Position = UDim2.fromOffset(0, 8)
	local sizeLabel = Widgets.label(panel, "", 26, C.Ink, "Left")
	sizeLabel.Size = UDim2.fromOffset(330, 36)
	sizeLabel.Position = UDim2.fromOffset(30, 66)
	local sizes = Profile.TOUCH_SIZES
	local _, setSize = Widgets.slider(panel, UDim2.fromOffset(330, 22), UDim2.fromOffset(370, 74), 0.5, function(v)
		working[picked].S = sizes.Min + (sizes.Max - sizes.Min) * v
		place()
	end)
	local edgeLabel = Widgets.label(panel, "EDGE", 26, C.Ink, "Left")
	edgeLabel.Size = UDim2.fromOffset(110, 36)
	edgeLabel.Position = UDim2.fromOffset(750, 66)
	local _, setEdge = Widgets.slider(panel, UDim2.fromOffset(220, 22), UDim2.fromOffset(860, 74), inward, function(v)
		inward = v
		place()
	end)
	local function pick(id: string)
		picked = id
		sizeLabel.Text = "SIZE: " .. TouchLayout.NAMES[id]
		setSize((working[id].S - sizes.Min) / (sizes.Max - sizes.Min))
		place()
	end

	-- A button follows the finger (or the mouse) that took it, from where it was taken.
	local dragging: { input: InputObject, id: string, from: Vector2, start: Vector2 }? = nil
	for _, id in Profile.TOUCH_BUTTONS do
		local spot = TouchLayout.spot(id, working, inward)
		local ring, face = TouchLayout.disc(field, id, spot.size)
		-- Its name under it where its face shows an icon.
		if dress(face, id, spot.size) then
			local name = UiStyle.text(ring, TouchLayout.NAMES[id], 26, C.Cream, C.Edge)
			name.Size = UDim2.new(1, 0, 0, 30)
			name.Position = UDim2.new(0, 0, 1, 6)
		end
		local hit = Instance.new("TextButton")
		hit.Text = ""
		hit.BackgroundTransparency = 1
		hit.Size = UDim2.fromScale(1, 1)
		hit.ZIndex = 6
		hit.Parent = ring
		discs[id] = ring
		hit.InputBegan:Connect(function(input)
			local kind = input.UserInputType
			if kind == Enum.UserInputType.Touch or kind == Enum.UserInputType.MouseButton1 then
				local at = Vector2.new(input.Position.X, input.Position.Y)
				dragging = { input = input, id = id, from = at, start = Vector2.new(working[id].X, working[id].Y) }
				UiSound.play("Pick", 0.6)
				pick(id)
			end
		end)
	end
	local function follows(input: InputObject): boolean
		local d = dragging
		if not d then
			return false
		end
		return input == d.input
			or (
				d.input.UserInputType == Enum.UserInputType.MouseButton1
				and input.UserInputType == Enum.UserInputType.MouseMovement
			)
	end
	table.insert(
		connections,
		UserInputService.InputChanged:Connect(function(input)
			local d = dragging
			if not d or not follows(input) then
				return
			end
			local moved = (Vector2.new(input.Position.X, input.Position.Y) - d.from) / Touch.scale()
			local side = if TouchLayout.DEFAULTS[d.id].left then 1 else -1
			working[d.id].X = math.clamp(d.start.X + moved.X * side, 0, Profile.TOUCH_REACH)
			working[d.id].Y = math.clamp(d.start.Y - moved.Y, 0, Profile.TOUCH_REACH)
			place()
		end)
	)
	table.insert(
		connections,
		UserInputService.InputEnded:Connect(function(input)
			local d = dragging
			if d and (input == d.input or input.UserInputType == d.input.UserInputType) then
				dragging = nil
			end
		end)
	)
	local camera = Workspace.CurrentCamera
	if camera then
		table.insert(connections, camera:GetPropertyChangedSignal("ViewportSize"):Connect(place))
	end

	local function shut()
		for _, connection in connections do
			connection:Disconnect()
		end
		back:Destroy()
		field:Destroy()
		top:Destroy()
	end
	local reset = Widgets.button(
		panel,
		"RESET",
		"Blue",
		UDim2.fromOffset(260, 88),
		UDim2.new(0, 30, 1, -18),
		Vector2.new(0, 1),
		32
	)
	local cancel = Widgets.button(
		panel,
		"CANCEL",
		"Dark",
		UDim2.fromOffset(260, 88),
		UDim2.new(0.5, 0, 1, -18),
		Vector2.new(0.5, 1),
		32
	)
	local finish = Widgets.button(
		panel,
		"DONE",
		"Green",
		UDim2.fromOffset(260, 88),
		UDim2.new(1, -30, 1, -18),
		Vector2.new(1, 1),
		36
	)
	reset.Activated:Connect(function()
		for id, base in TouchLayout.DEFAULTS do
			working[id] = { X = base.x, Y = base.y, S = 1 }
		end
		inward = 0
		setEdge(0)
		pick(picked)
	end)
	cancel.Activated:Connect(shut)
	finish.Activated:Connect(function()
		-- Only what was moved or sized is kept; the rest follows the layout as made.
		local saved = {}
		for id, w in working do
			local base = TouchLayout.DEFAULTS[id]
			if math.abs(w.X - base.x) > 0.5 or math.abs(w.Y - base.y) > 0.5 or math.abs(w.S - 1) > 0.005 then
				saved[id] = { X = math.round(w.X), Y = math.round(w.Y), S = math.round(w.S * 100) / 100 }
			end
		end
		shut()
		done(saved, inward)
	end)
	pick(picked)
end

return TouchLayout
