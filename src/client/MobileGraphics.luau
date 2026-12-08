-- On a phone or tablet (Touch) the world is drawn lighter, as Roblox's performance guide asks (fewer lights, no
-- shadows from lights, fewer effects over the whole screen), so it runs cooler; the desktop stays as it is. Over the
-- screen only the place's own bloom (the lobby's, the arena's) and no sun rays; in the arena the lamps that only light
-- the scene (tagged "DecorLight": the braziers, the spawn pads' runes, the jump pads) stay off, their fire and glow
-- showing as before; no light casts a shadow. The lobby's lamps stay on: its hall is lit by them alone.

local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local Workspace = game:GetService("Workspace")

local Touch = require(script.Parent.Touch)

local MobileGraphics = {}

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

function MobileGraphics.start()
	if not Touch.on() then
		return
	end
	blooms()
	Lighting.ChildAdded:Connect(blooms)
	for _, d in Workspace:GetDescendants() do
		light(d)
	end
	Workspace.DescendantAdded:Connect(light)
	CollectionService:GetInstanceAddedSignal("DecorLight"):Connect(light)
end

return MobileGraphics
