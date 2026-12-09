-- On a phone or tablet (Touch) the world is drawn lighter, as Roblox's performance guide asks (fewer lights, no
-- shadows from lights, fewer effects over the whole screen), so it runs cooler; the desktop stays as it is. Over the
-- screen only the place's own bloom (the lobby's, the arena's) and no sun rays; in the arena the lamps that only light
-- the scene (tagged "DecorLight": the braziers, the spawn pads' runes, the jump pads) stay off, their fire and glow
-- showing as before; no light casts a shadow. The lobby's lamps stay on: its hall is lit by them alone.
-- The arena's Meshy pieces, each some 11,000 triangles however small, are drawn lighter on a phone (owner,
-- 2026-12-08: the desktop stays as it is): at about half, the stands' top pieces, only ever seen far off, at about a
-- quarter. ReplicatedStorage.MobileKit holds them, simplified from Art/Models/Colosseum by Tools/mobile_kit.py, each
-- marked with the MeshId of the piece it stands in for ("Heavy"). Over every such piece a copy of its light one stands, only on this screen, and the piece
-- itself is hidden here (LocalTransparencyModifier); it stays the server's, for walking, aiming and the camera.

local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Touch = require(script.Parent.Touch)

local MobileGraphics = {}

-- The light pieces by the MeshId of the heavy ones, and the copy standing over each heavy piece shown.
local lightOf: { [string]: MeshPart } = {}
local copies: { [MeshPart]: MeshPart } = {}
local holder: Folder? = nil

-- The blooms the lobby and the arena are built with (LobbyBuilder, ColosseumBuilder); with one of them there, any
-- other is a second pass over the screen.
local OWN_BLOOM = { LobbyBloom = true, MatchBloom = true }

local function blooms()
	local own = false
	for _, child in Lighting:GetChildren() do
		if child:IsA("BloomEffect") and OWN_BLOOM[child.Name] then
			own = true
		end
	end
	for _, child in Lighting:GetChildren() do
		local extraBloom = child:IsA("BloomEffect") and own and not OWN_BLOOM[child.Name]
		if extraBloom or child:IsA("SunRaysEffect") then
			(child :: PostEffect).Enabled = false
		end
	end
end

local function light(instance: Instance)
	if instance:IsA("Light") then
		instance.Shadows = false
		if CollectionService:HasTag(instance, "DecorLight") then
			instance.Enabled = false
		end
	end
end

-- Shows `part` by its light piece, if it has one: a copy over it as it stands, and it hidden here.
local function lighten(part: Instance)
	if not part:IsA("MeshPart") or copies[part] then
		return
	end
	local template = lightOf[part.MeshId]
	local folder = holder
	if not template or not folder or part.MeshSize.Magnitude == 0 then
		return
	end
	local copy = template:Clone()
	-- The piece's own texture, which the light one's simplifying kept the layout of: a team piece's is swapped for the
	-- other team's on some screens (Side).
	local function fit()
		copy.Size = part.Size * template.MeshSize / part.MeshSize
		copy.CFrame = part.CFrame
		copy.TextureID = part.TextureID
		copy.Color = part.Color
		copy.Material = part.Material
		copy.Transparency = part.Transparency
		copy.CastShadow = part.CastShadow
	end
	fit()
	copy.Parent = folder
	part.LocalTransparencyModifier = 1
	copies[part] = copy
	local watched = {}
	for _, name in { "Size", "CFrame", "TextureID", "Color", "Material", "Transparency", "CastShadow" } do
		table.insert(watched, part:GetPropertyChangedSignal(name):Connect(fit))
	end
	table.insert(
		watched,
		part.AncestryChanged:Connect(function()
			if part:IsDescendantOf(Workspace) then
				return
			end
			for _, connection in watched do
				connection:Disconnect()
			end
			copies[part] = nil
			copy:Destroy()
		end)
	)
end

local function lightKit()
	local kit = ReplicatedStorage:FindFirstChild("MobileKit")
	if not kit then
		return
	end
	for _, template in kit:GetChildren() do
		local heavy = template:GetAttribute("Heavy")
		if template:IsA("MeshPart") and type(heavy) == "string" then
			lightOf[heavy] = template
		end
	end
	local folder = Instance.new("Folder")
	folder.Name = "MobileKit"
	folder.Parent = Workspace
	holder = folder
end

function MobileGraphics.start()
	if not Touch.on() then
		return
	end
	blooms()
	Lighting.ChildAdded:Connect(blooms)
	lightKit()
	for _, d in Workspace:GetDescendants() do
		light(d)
		lighten(d)
	end
	Workspace.DescendantAdded:Connect(function(d)
		light(d)
		lighten(d)
	end)
	CollectionService:GetInstanceAddedSignal("DecorLight"):Connect(light)
end

return MobileGraphics
