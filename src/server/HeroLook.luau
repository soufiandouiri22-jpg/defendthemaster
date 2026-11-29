-- How a hero looks (Config.Heroes[hero].Look): his avatar from catalog items in the proportions of his animation pack's
-- rig, his head hidden under a mask, and the pack's weapons bound to his root part or his hand as on the pack's rig. For the
-- heroes in a match (HeroService, BotService) and on the lobby's podium (Lobby.ShowcaseService).

local AssetService = game:GetService("AssetService")
local HttpService = game:GetService("HttpService")
local PhysicsService = game:GetService("PhysicsService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Motion = require(ReplicatedStorage.Shared.Motion)

local HeroLook = {}

-- The heroes' collision group: they go through each other, as in League (owner, 2026-11-29: two heroes fighting
-- pressed into each other climbed on each other and rose slowly into the air), and meet all else.
HeroLook.Group = "Heroes"
if not PhysicsService:IsCollisionGroupRegistered(HeroLook.Group) then
	PhysicsService:RegisterCollisionGroup(HeroLook.Group)
end
PhysicsService:CollisionGroupSetCollidable(HeroLook.Group, HeroLook.Group, false)

local BODY_COLOURS = { "HeadColor", "TorsoColor", "LeftArmColor", "RightArmColor", "LeftLegColor", "RightLegColor" }

-- How much wider a plain forearm and shin are made (HeroLook.dress), as the Master's forearms (MasterService).
local CUFF = 1.03

-- The avatar of the hero `name`.
function HeroLook.description(name: string): HumanoidDescription
	local look = Config.Heroes[name].Look
	local description = Instance.new("HumanoidDescription")
	description.Shirt = look.Shirt or 0
	description.Pants = look.Pants or 0
	description.HairAccessory = look.HairAccessory or ""
	description.FaceAccessory = look.FaceAccessory or ""
	description.HatAccessory = look.HatAccessory or ""
	description.BackAccessory = look.BackAccessory or ""
	description.FrontAccessory = look.FrontAccessory or ""
	description.ShouldersAccessory = look.ShouldersAccessory or ""
	description.NeckAccessory = look.NeckAccessory or ""
	description.WaistAccessory = look.WaistAccessory or ""
	-- Layered clothing (a 3D jacket or armour that wraps round the body), worn in the order listed.
	if look.Layered then
		local layered = {}
		for order, item in look.Layered do
			table.insert(layered, { AssetId = item.Id, AccessoryType = item.Type, IsLayered = true, Order = order })
		end
		description:SetAccessories(layered, false)
	end
	-- A dynamic head from the catalog with its own animated face, and the mood it plays.
	description.Head = look.Head or 0
	description.MoodAnimation = look.Mood or 0
	-- A torso from the catalog, for rigid clothing made to fit one (the Girl Torso under Astryn's coat).
	description.Torso = look.Torso or 0
	-- Arms and legs from the catalog, a body bundle's own (Muscular Blocky's thick arms and legs).
	description.LeftArm = look.LeftArm or 0
	description.RightArm = look.RightArm or 0
	description.LeftLeg = look.LeftLeg or 0
	description.RightLeg = look.RightLeg or 0
	for _, part in BODY_COLOURS do
		(description :: any)[part] = look.Skin
	end
	-- Legs of their own colour: tight trousers under what he wears over them.
	if look.Legs then
		description.LeftLegColor = look.Legs
		description.RightLegColor = look.Legs
	end
	-- The proportions of the animation packs' rigs.
	description.BodyTypeScale = 0
	description.ProportionScale = 0
	return description
end

-- Sets the weapon part `part` on fire, a quieter copy of his dash's trail (FireEffects.dash, owner 2026-10-31): the
-- same flames and embers, smaller and fewer, left behind as it swings, with a little smoke and a glow.
local function burn(part: BasePart)
	local flames = Instance.new("ParticleEmitter")
	flames.Name = "Flames"
	flames.Texture = "rbxasset://textures/particles/fire_main.dds"
	flames.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 170, 60)),
		ColorSequenceKeypoint.new(0.4, Color3.fromRGB(255, 118, 28)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(200, 40, 10)),
	})
	flames.LightEmission = 0.6
	flames.LightInfluence = 0
	flames.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.8),
		NumberSequenceKeypoint.new(0.4, 1.2),
		NumberSequenceKeypoint.new(1, 0),
	})
	flames.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(1, 1),
	})
	flames.Lifetime = NumberRange.new(0.3, 0.55)
	flames.Rate = 50
	flames.Speed = NumberRange.new(0.5, 1.5)
	flames.SpreadAngle = Vector2.new(180, 180)
	flames.Acceleration = Vector3.new(0, 10, 0)
	flames.RotSpeed = NumberRange.new(-160, 160)
	flames.Rotation = NumberRange.new(0, 360)
	flames.Shape = Enum.ParticleEmitterShape.Box
	flames.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	flames.Parent = part

	local embers = Instance.new("ParticleEmitter")
	embers.Name = "Embers"
	embers.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	embers.Color = ColorSequence.new(Color3.fromRGB(255, 236, 170), Color3.fromRGB(255, 118, 28))
	embers.LightEmission = 1
	embers.LightInfluence = 0
	embers.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.25), NumberSequenceKeypoint.new(1, 0) })
	embers.Lifetime = NumberRange.new(0.5, 0.9)
	embers.Rate = 10
	embers.Speed = NumberRange.new(2, 5)
	embers.SpreadAngle = Vector2.new(180, 180)
	embers.Acceleration = Vector3.new(0, -24, 0)
	embers.Parent = part

	local smoke = Instance.new("ParticleEmitter")
	smoke.Name = "Smoke"
	smoke.Texture = "rbxasset://textures/particles/smoke_main.dds"
	smoke.Color = ColorSequence.new(Color3.fromRGB(72, 60, 52), Color3.fromRGB(32, 26, 22))
	smoke.LightInfluence = 0.4
	smoke.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(1, 1.6) })
	smoke.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.2, 0.7),
		NumberSequenceKeypoint.new(1, 1),
	})
	smoke.Lifetime = NumberRange.new(0.8, 1.3)
	smoke.Rate = 6
	smoke.Speed = NumberRange.new(0.5, 1.2)
	smoke.Acceleration = Vector3.new(0, 3, 0)
	smoke.Parent = part

	local light = Instance.new("PointLight")
	light.Name = "Glow"
	light.Color = Color3.fromRGB(255, 118, 28)
	light.Brightness = 1.2
	light.Range = 8
	light.Parent = part
end

local function arm(character: Model, hero: string)
	local settings = Config.Heroes[hero]
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not settings.Pack or not root then
		return
	end
	-- A keyframe pack (Tools/keyframe_pack.py) has its components beside its rig, and its weapon held in a hand. The
	-- newest packs (the Katana Swordsman) have each weapon as a part on the rig itself, on a joint of its own to a body
	-- part (its Configuration's props).
	local pack = ReplicatedStorage[settings.Pack]
	local config = HttpService:JSONDecode(pack.ComponentPlayer.Configuration.Value)
	local components = pack.Rig:FindFirstChild("Components") or pack:FindFirstChild("Components") or pack.Rig
	local held = {}
	if not pack.Rig:FindFirstChild("Components") then
		for _, weapon in config.weapons or { config.weapon } do
			held[weapon.name] = weapon
		end
	end
	local joints = {}
	for _, prop in config.props or {} do
		joints[prop.name] = prop
	end
	local shift = Motion.rootShift(character)
	local folder = Instance.new("Folder")
	folder.Name = "Weapons"
	for _, name in settings.Weapons or {} do
		local weapon = components[name]:Clone()
		local parts = weapon:GetDescendants()
		table.insert(parts, weapon)
		for _, d in parts do
			if d:IsA("BasePart") then
				d.Anchored = false
				d.CanCollide = false
				d.CanQuery = false
				d.CanTouch = false
				d.Massless = true
				d.CastShadow = true
			elseif d:IsA("Motor6D") and d.Name == "ComponentBinding" and held[weapon.Name] then
				-- Held in his own hand (or on his forearm) as on the pack's rig, so it never drifts from it.
				local grip = held[weapon.Name]
				d.Part0 = character:FindFirstChild(grip.parent) :: BasePart
				d.C0 = CFrame.new(table.unpack(grip.c0))
				d.C1 = CFrame.new(table.unpack(grip.c1))
			elseif (d:IsA("Weld") or d:IsA("Motor6D")) and d.Name == "ComponentBinding" then
				-- A skinned component hangs from a Weld, a rigid one (the Ranger's quiver) from a Motor6D the clips
				-- turn; both bind to the pack rig's root part, which becomes the hero's.
				d.Part0 = root
				d.C0 = shift * d.C0
			end
			if d:IsA("BasePart") and table.find(settings.Burning or {}, d.Name) then
				burn(d)
			end
		end
		local joint = joints[name]
		if joint and weapon:IsA("BasePart") then
			-- Shared.Motion poses it on this joint, from the body part it hangs from as on the pack's rig.
			local binding = Instance.new("Motor6D")
			binding.Name = "ComponentBinding"
			binding.Part0 = character:FindFirstChild(joint.part0) :: BasePart
			binding.Part1 = weapon
			binding.C0 = CFrame.new(table.unpack(joint.c0))
			binding.C1 = CFrame.new(table.unpack(joint.c1))
			binding.Parent = weapon
		end
		-- Shared.Motion turns it slowly round its own axis on top of what the clips do.
		weapon:SetAttribute("Turning", settings.Turning and settings.Turning[name])
		weapon.Parent = folder
	end
	folder.Parent = character
	for _, d in folder:GetDescendants() do
		if d:IsA("JointInstance") and not (d.Part0 and d.Part0:IsDescendantOf(character)) then
			warn("[HeroLook] a weapon of", hero, "is not bound to the hero:", d:GetFullName())
		end
	end
end

local rigidMeshes: { [string]: MeshPart } = {}

-- A catalog accessory worn as layered clothing, but meant to be held (Look.Held: the accessory named `Name` in the hand
-- `Hand`, at `Grip` from it): its mesh made again as a plain mesh part, welded to the hand so it follows the hand in
-- every clip, and the accessory taken off. The mesh is skinned, so a part of it straight under the character is drawn
-- on his bones wherever its weld puts it; inside a model of its own ("Held") it is drawn where it is.
local function hold(character: Model, held: { Name: string, Hand: string, Grip: CFrame })
	local accessory = character:FindFirstChild("Accessory (" .. held.Name .. ")")
	local handle = accessory and accessory:FindFirstChild("Handle") :: MeshPart?
	local hand = character:FindFirstChild(held.Hand) :: BasePart?
	if not handle or not handle:IsA("MeshPart") or not hand then
		warn("[HeroLook] cannot hold", held.Name, "in", held.Hand)
		return
	end
	local rigid = rigidMeshes[handle.MeshId]
	if not rigid then
		local ok, made = pcall(function()
			return AssetService:CreateMeshPartAsync(Content.fromUri(handle.MeshId))
		end)
		if not ok then
			warn("[HeroLook] cannot make", held.Name, "rigid:", made)
			return
		end
		rigid = made :: MeshPart
		rigidMeshes[handle.MeshId] = rigid
	end
	local part = rigid:Clone()
	part.Name = held.Name
	part.Size = handle.Size
	part.Anchored = false
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Massless = true
	local look = handle:FindFirstChildOfClass("SurfaceAppearance")
	if look then
		look:Clone().Parent = part
	end
	part.CFrame = hand.CFrame * held.Grip
	local weld = Instance.new("Weld")
	weld.Part0 = hand
	weld.Part1 = part
	weld.C0 = held.Grip
	weld.Parent = part
	local model = Instance.new("Model")
	model.Name = "Held"
	part.Parent = model
	model.Parent = character
	accessory:Destroy()
end

-- Gives the hero body `character` the look of `hero` beyond his avatar: his head hidden under a mask, or its painted
-- face taken off and his own face painted on, his held catalog weapon, and his weapons.
function HeroLook.dress(character: Model, hero: string)
	character:SetAttribute("Hero", hero)
	local look = Config.Heroes[hero].Look
	-- Long hair that would swing through a cape: the head turns only this much of what the clips turn it
	-- (Shared.Motion).
	character:SetAttribute("HeadTurn", look.HeadTurn)
	local head = character:FindFirstChild("Head")
	if look.HideHead and head and head:IsA("BasePart") then
		-- Nothing of his face is drawn on a hidden head.
		head.Transparency = 1
		head = nil
	end
	if look.BlankFace and head and head:IsA("MeshPart") then
		head.TextureID = ""
		-- The plain R15 head's smile is a Decal, under a face accessory that brings the face instead.
		for _, face in head:GetChildren() do
			if face:IsA("Decal") then
				face:Destroy()
			end
		end
	end
	local visor = look.VisorEyes
	if visor and head and head:IsA("BasePart") then
		-- Eyes (a picture) on a plate in his helm's visor, `Height` studs above the head's centre and `Depth` in front
		-- of it, where the helm hides the eyes the face has lower down. With `Apart` each half of the picture (`Pixels`
		-- wide and high) has its own plate, `Apart` studs to either side and turned `Turn` degrees outwards, lying on a
		-- helm whose front comes to a point. With `Glow` they shine that many times brighter than white, unlit, so the
		-- bloom makes them glow.
		local sides = if visor.Apart then { 1, -1 } else { 0 }
		for i, side in sides do
			local plate = Instance.new("Part")
			plate.Name = "VisorEyes"
			plate.Size = Vector3.new(visor.Width, visor.Width * visor.Aspect, 0.012)
			plate.Transparency = 1
			plate.CanCollide = false
			plate.CanQuery = false
			plate.CanTouch = false
			plate.Massless = true
			plate.CastShadow = false
			plate.CFrame = head.CFrame
				* CFrame.new(side * (visor.Apart or 0), visor.Height, -visor.Depth)
				* CFrame.Angles(0, -side * math.rad(visor.Turn or 0), 0)
			local gui = Instance.new("SurfaceGui")
			gui.Face = Enum.NormalId.Front
			gui.LightInfluence = if visor.Glow then 0 else 1
			gui.Brightness = visor.Glow or 1
			gui.CanvasSize = Vector2.new(512, 512 * visor.Aspect)
			local picture = Instance.new("ImageLabel")
			picture.Size = UDim2.fromScale(1, 1)
			picture.BackgroundTransparency = 1
			picture.Image = visor.Image
			if side ~= 0 then
				-- The picture's left half shows on the plate on the head's +X, which is on the left seen from the front.
				local half = Vector2.new(visor.Pixels[1] / 2, visor.Pixels[2])
				picture.ImageRectSize = half
				picture.ImageRectOffset = Vector2.new((i - 1) * half.X, 0)
			end
			picture.Parent = gui
			gui.Parent = plate
			local weld = Instance.new("WeldConstraint")
			weld.Part0 = head
			weld.Part1 = plate
			weld.Parent = plate
			plate.Parent = head
		end
	end
	local mouth = look.Mouth
	if mouth and head and head:IsA("BasePart") then
		-- A strip in the middle of the face, `Height` studs from the head's centre, sunk halfway into its front.
		local strip = Instance.new("Part")
		strip.Name = "Mouth"
		strip.Size = Vector3.new(mouth.Length, mouth.Thickness, 0.012)
		strip.Color = mouth.Colour
		strip.Material = Enum.Material.SmoothPlastic
		strip.CanCollide = false
		strip.CanQuery = false
		strip.CanTouch = false
		strip.Massless = true
		strip.CastShadow = false
		strip.CFrame = head.CFrame * CFrame.new(0, mouth.Height, -head.Size.Z / 2)
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = head
		weld.Part1 = strip
		weld.Parent = strip
		strip.Parent = head
	end
	local eyes = look.Eyes
	if eyes and head and head:IsA("BasePart") then
		-- Each eye a picture (Tools/face_eyes.py) on a thin plate, `Apart` studs to the side and `Height` from the head's
		-- centre, sunk halfway into the face and turned with its curve; his left eye is on the head's -X.
		local radius = head.Size.X / 2
		for side, image in { [-1] = eyes.Left, [1] = eyes.Right } do
			local x = side * eyes.Apart
			local plate = Instance.new("Part")
			plate.Name = if side < 0 then "LeftEye" else "RightEye"
			plate.Size = Vector3.new(eyes.Width, eyes.Width * eyes.Aspect, 0.012)
			plate.Transparency = 1
			plate.CanCollide = false
			plate.CanQuery = false
			plate.CanTouch = false
			plate.Massless = true
			plate.CastShadow = false
			local depth = math.sqrt(math.max(radius * radius - x * x, 0)) * head.Size.Z / head.Size.X
			plate.CFrame = head.CFrame
				* CFrame.new(x, eyes.Height, -depth)
				* CFrame.Angles(0, -math.asin(math.clamp(x / radius, -1, 1)), 0)
			local decal = Instance.new("Decal")
			decal.Texture = image
			decal.Face = Enum.NormalId.Front
			decal.Parent = plate
			local weld = Instance.new("WeldConstraint")
			weld.Part0 = head
			weld.Part1 = plate
			weld.Parent = plate
			plate.Parent = head
		end
	end
	local brows = look.Brows
	if brows and head and head:IsA("BasePart") then
		-- A strip above each eye, `Apart` studs to the side and `Height` from the head's centre, sunk into the face
		-- and turned with its curve, its inner end `Tilt` degrees lower than its outer end.
		local radius = head.Size.X / 2
		for _, side in { -1, 1 } do
			local x = side * brows.Apart
			local strip = Instance.new("Part")
			strip.Name = if side < 0 then "LeftBrow" else "RightBrow"
			strip.Size = Vector3.new(brows.Length, brows.Thickness, 0.012)
			strip.Color = brows.Colour
			strip.Material = Enum.Material.SmoothPlastic
			strip.CanCollide = false
			strip.CanQuery = false
			strip.CanTouch = false
			strip.Massless = true
			strip.CastShadow = false
			local depth = math.sqrt(math.max(radius * radius - x * x, 0)) * head.Size.Z / head.Size.X
			strip.CFrame = head.CFrame
				* CFrame.new(x, brows.Height, -depth)
				* CFrame.Angles(0, -math.asin(math.clamp(x / radius, -1, 1)), side * math.rad(brows.Tilt))
			local weld = Instance.new("WeldConstraint")
			weld.Part0 = head
			weld.Part1 = strip
			weld.Parent = strip
			strip.Parent = head
		end
	end
	-- A catalog accessory that sits too tight over the clothes under it (an arm chain over a sleeve) is made this much
	-- wider round the limb, its height kept (Look.Widen, by the accessory's name).
	for name, wider in look.Widen or {} do
		local accessory = character:FindFirstChild("Accessory (" .. name .. ")")
		local handle = accessory and accessory:FindFirstChild("Handle")
		if handle and handle:IsA("BasePart") then
			handle.Size = Vector3.new(handle.Size.X * wider, handle.Size.Y, handle.Size.Z * wider)
		end
	end
	-- A catalog accessory made for a slimmer body (a fur collar on thick arms) is made `Scale` times bigger all
	-- round and hangs `Lower` studs lower (Look.Fit, by the accessory's name, with or without "Accessory (…)").
	for name, fit in look.Fit or {} do
		local accessory = character:FindFirstChild("Accessory (" .. name .. ")") or character:FindFirstChild(name)
		local handle = accessory and accessory:FindFirstChild("Handle")
		local attachment = handle and handle:FindFirstChildOfClass("Attachment")
		if handle and handle:IsA("BasePart") and attachment then
			local scale = fit.Scale or 1
			handle.Size *= scale
			attachment.Position = attachment.Position * scale + Vector3.new(0, fit.Lower or 0, 0)
			local weld = handle:FindFirstChild("AccessoryWeld")
			if weld and weld:IsA("Weld") then
				if weld.Part0 == handle then
					weld.C0 = attachment.CFrame
				else
					weld.C1 = attachment.CFrame
				end
			end
		end
	end
	-- The plain R15 limbs are all as wide as each other, so where an elbow or a knee bends round its hinge (or a wrist or
	-- an ankle), the two parts' sides share one plane where they overlap and flicker between their clothes: each plain
	-- forearm and shin grows this much wider, closing round the upper limb, the hand and the foot.
	for _, limb in
		{
			{ "LeftArm", "LeftLowerArm" },
			{ "RightArm", "RightLowerArm" },
			{ "LeftLeg", "LeftLowerLeg" },
			{ "RightLeg", "RightLowerLeg" },
		}
	do
		local part = character:FindFirstChild(limb[2])
		if not (look :: any)[limb[1]] and part and part:IsA("BasePart") then
			part.Size = Vector3.new(part.Size.X * CUFF, part.Size.Y, part.Size.Z * CUFF)
		end
	end
	if look.Held then
		hold(character, look.Held)
	end
	arm(character, hero)
	for _, part in character:GetDescendants() do
		if part:IsA("BasePart") then
			part.CollisionGroup = HeroLook.Group
		end
	end
	character.DescendantAdded:Connect(function(part)
		if part:IsA("BasePart") then
			part.CollisionGroup = HeroLook.Group
		end
	end)
end

return HeroLook
