-- The crowd cheering in the stands (Config.Crowd), only on this screen: copies of the server's plain avatars
-- (ReplicatedStorage.Crowd, server CrowdService) on a share of the spots along the tiers that show over the podium
-- wall, facing the sand, each dressed in his own colours (a part's colour is his clothing): some looping a cheer or a
-- wave at their own pace and moment, the others standing still in a pose. Fewer by touch. Nothing of them collides, is
-- struck or casts a shadow. Their cheering sounds all along (Config.Crowd.Sound), louder near the stands.

local ContentProvider = game:GetService("ContentProvider")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Assets = require(ReplicatedStorage.Shared.Assets)
local Config = require(ReplicatedStorage.Shared.Config)
local Preferences = require(script.Parent.Preferences)
local Touch = require(script.Parent.Touch)

local Crowd = {}

local SETTINGS = Config.Crowd

-- The tiers' treads on the stands piece (its front, the low side, towards the sand), as shares of its depth from the
-- front (the tread's middle) and of its height: measured on Art/Models/Colosseum/stairs.glb's up-facing faces. Not the
-- two lowest, hidden behind the podium wall, nor the walk under the arcade at the top.
local TIERS = {
	{ Depth = 0.215, Height = 0.2954 },
	{ Depth = 0.308, Height = 0.3882 },
	{ Depth = 0.392, Height = 0.4853 },
	{ Depth = 0.488, Height = 0.5821 },
	{ Depth = 0.578, Height = 0.6737 },
	{ Depth = 0.668, Height = 0.7661 },
}
-- A raised edge runs up each side of the piece over its outer eighth (from 0.12 and 0.87 of its width on): the tiers
-- are stood on within this share of its width of its middle, either way.
local TREAD_HALF = 0.36
-- How far a spectator may stand from his spot, along the tier and towards its back, and turn from the sand (degrees).
local JITTER, BACK, TURN = 0.3, 0.3, 20
-- The still ones' poses: how far each arm is raised out to the side from hanging (degrees).
local POSES = {
	{ Left = 8, Right = 8 },
	{ Left = 150, Right = 150 },
	{ Left = 8, Right = 160 },
	{ Left = 160, Right = 8 },
}

local SKIN = {
	Color3.fromRGB(255, 204, 153),
	Color3.fromRGB(234, 184, 146),
	Color3.fromRGB(204, 142, 105),
	Color3.fromRGB(160, 102, 70),
	Color3.fromRGB(124, 80, 56),
	Color3.fromRGB(86, 58, 44),
}
-- Plain cloth, as the people of the game's thumbnail wear: undyed and earthen, and here and there the colour of the
-- half they sit on (blue south, red north, as the podium's banners).
local CLOTH = {
	Color3.fromRGB(196, 178, 140),
	Color3.fromRGB(150, 120, 86),
	Color3.fromRGB(110, 84, 60),
	Color3.fromRGB(226, 218, 196),
	Color3.fromRGB(122, 128, 84),
	Color3.fromRGB(96, 104, 120),
	Color3.fromRGB(176, 142, 70),
	Color3.fromRGB(110, 86, 130),
}
local TEAM_CLOTH = { Blue = Color3.fromRGB(52, 84, 160), Red = Color3.fromRGB(160, 40, 40) }
local TEAM_SHARE = 0.22
local TROUSERS = {
	Color3.fromRGB(86, 66, 48),
	Color3.fromRGB(60, 52, 46),
	Color3.fromRGB(120, 100, 72),
	Color3.fromRGB(70, 74, 84),
}
local SHOES = Color3.fromRGB(46, 36, 30)

-- The parts each colour goes on; the lower arms are bare on some.
local SKIN_PARTS = { "Head", "LeftHand", "RightHand" }
local SHIRT_PARTS = { "UpperTorso", "LowerTorso", "LeftUpperArm", "RightUpperArm" }
local SLEEVES = { "LeftLowerArm", "RightLowerArm" }
local LEGS = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg" }
local FEET = { "LeftFoot", "RightFoot" }

local random = Random.new(1211)

local function pick<T>(list: { T }): T
	return list[random:NextInteger(1, #list)]
end

local function paint(model: Model, names: { string }, colour: Color3)
	for _, name in names do
		local part = model:FindFirstChild(name)
		if part and part:IsA("BasePart") then
			part.Color = colour
		end
	end
end

-- How high a template's root stands over the soles of its feet.
local function rootHeight(template: Model): number
	local root = template.PrimaryPart :: BasePart
	local lowest = math.huge
	for _, name in FEET do
		local foot = template:FindFirstChild(name)
		if foot and foot:IsA("BasePart") then
			lowest = math.min(lowest, foot.Position.Y - foot.Size.Y / 2)
		end
	end
	return if lowest < math.huge then root.Position.Y - lowest else 3
end

local function motionsFrom(): ({ Animation }, number)
	local animations, total = {}, 0
	for _, motion in SETTINGS.Motions do
		local animation = Instance.new("Animation")
		animation.AnimationId = motion.Id
		table.insert(animations, animation)
		total += motion.Weight
	end
	return animations, total
end

local function pickMotion(animations: { Animation }, total: number): Animation
	local roll = random:NextNumber(0, total)
	for i, motion in SETTINGS.Motions do
		roll -= motion.Weight
		if roll <= 0 then
			return animations[i]
		end
	end
	return animations[#animations]
end

local function pose(model: Model)
	local held = pick(POSES)
	local left = model:FindFirstChild("LeftShoulder", true)
	local right = model:FindFirstChild("RightShoulder", true)
	if left and left:IsA("Motor6D") then
		left.Transform = CFrame.Angles(0, 0, -math.rad(held.Left))
	end
	if right and right:IsA("Motor6D") then
		right.Transform = CFrame.Angles(0, 0, math.rad(held.Right))
	end
end

local function cheer(model: Model, animation: Animation)
	local controller = model:FindFirstChildOfClass("AnimationController")
	local animator = controller and controller:FindFirstChildOfClass("Animator")
	if not animator then
		return
	end
	local track = animator:LoadAnimation(animation)
	track.Looped = true
	track:Play(0, 1, random:NextNumber(0.85, 1.15))
	if track.Length > 0 then
		track.TimePosition = random:NextNumber(0, track.Length)
	end
end

local function build(templates: { Model }, stands: { Model })
	local animations, total = motionsFrom()
	pcall(ContentProvider.PreloadAsync, ContentProvider, animations)
	local heights = {}
	for _, template in templates do
		heights[template] = rootHeight(template)
	end
	local share = if Touch.on() then SETTINGS.TouchShare else SETTINGS.Share
	local step = math.rad(360 / #stands)
	local folder = Instance.new("Folder")
	folder.Name = "Crowd"
	folder.Parent = Workspace
	for _, piece in stands do
		local part = piece.PrimaryPart
		if not part then
			continue
		end
		local size = part.Size
		for _, tier in TIERS do
			local middle = part.CFrame
				* CFrame.new(0, -size.Y / 2 + tier.Height * size.Y, -size.Z / 2 + tier.Depth * size.Z)
			-- Within the tread, and within the piece's own section where it overlaps its neighbours at the front.
			local radius = Vector3.new(middle.X, 0, middle.Z).Magnitude
			local width = math.min(2 * TREAD_HALF * size.X, 2 * radius * math.sin(step / 2) - SETTINGS.Spacing / 2)
			local spots = math.floor(width / SETTINGS.Spacing)
			for k = 1, spots do
				if random:NextNumber() >= share then
					continue
				end
				local along = (k - (spots + 1) / 2) * SETTINGS.Spacing + random:NextNumber(-JITTER, JITTER)
				local feet = middle * CFrame.new(along, 0, random:NextNumber(0, BACK))
				local template = pick(templates)
				local model = template:Clone()
				local at = feet.Position + Vector3.new(0, heights[template], 0)
				model:PivotTo(
					CFrame.lookAt(at, Vector3.new(0, at.Y, 0))
						* CFrame.Angles(0, math.rad(random:NextNumber(-TURN, TURN)), 0)
				)
				local skin = pick(SKIN)
				local team = if feet.Z > 0 then "Blue" else "Red"
				local cloth = if random:NextNumber() < TEAM_SHARE then TEAM_CLOTH[team] else pick(CLOTH)
				paint(model, SKIN_PARTS, skin)
				paint(model, SHIRT_PARTS, cloth)
				paint(model, SLEEVES, if random:NextNumber() < 0.5 then skin else cloth)
				paint(model, LEGS, pick(TROUSERS))
				paint(model, FEET, SHOES)
				model.Parent = folder
				if random:NextNumber() < SETTINGS.Cheering then
					cheer(model, pickMotion(animations, total))
				else
					pose(model)
				end
			end
		end
	end
end

-- Seconds the cheering fades in over once it has loaded.
local CHEER_FADE = 2

-- One loop of the cheering at `volume`, from `parent` (flat in SoundService), each from its own moment in the
-- recording so they never sound as one.
local function cheerLoop(parent: Instance, volume: number, from: number): Sound
	local sound = Instance.new("Sound")
	sound.SoundId = Assets.CrowdCheer
	sound.Looped = true
	sound.Volume = 0
	sound.SoundGroup = Preferences.group("Effects")
	sound.Parent = parent
	local function go()
		sound.TimePosition = from * sound.TimeLength
		sound:Play()
		TweenService:Create(sound, TweenInfo.new(CHEER_FADE), { Volume = volume }):Play()
	end
	if sound.IsLoaded then
		go()
	else
		sound.Loaded:Once(go)
	end
	return sound
end

-- The crowd's cheering: flat everywhere, and from spots spread evenly along the stands' middle tier.
local function cheering(stands: { Model })
	local settings = SETTINGS.Sound
	cheerLoop(SoundService, settings.Bed, 0)
	local around = table.clone(stands)
	table.sort(around, function(a, b)
		local pa, pb = a:GetPivot().Position, b:GetPivot().Position
		return math.atan2(pa.Z, pa.X) < math.atan2(pb.Z, pb.X)
	end)
	local voices = math.min(settings.Voices, #around)
	local middle = TIERS[math.ceil(#TIERS / 2)]
	for k = 1, voices do
		local piece = around[math.floor((k - 1) * #around / voices) + 1]
		local part = piece.PrimaryPart
		if not part then
			continue
		end
		local size = part.Size
		local spot = Instance.new("Attachment")
		spot.Name = "CrowdCheer"
		local height, depth = -size.Y / 2 + middle.Height * size.Y, -size.Z / 2 + middle.Depth * size.Z
		spot.WorldPosition = (part.CFrame * CFrame.new(0, height, depth)).Position
		spot.Parent = Workspace.Terrain
		local sound = cheerLoop(spot, settings.Near, k / (voices + 1))
		sound.RollOffMode = Enum.RollOffMode.Linear
		sound.RollOffMinDistance = settings.Full
		sound.RollOffMaxDistance = settings.Gone
	end
end

-- Once the arena and the server's avatars are there.
function Crowd.start()
	local map = Workspace:WaitForChild("Map")
	local standsFolder = map:WaitForChild("Stands")
	local kit = ReplicatedStorage:WaitForChild("Crowd")
	local templates: { Model } = {}
	for _, child in kit:GetChildren() do
		if child:IsA("Model") and child.PrimaryPart then
			table.insert(templates, child)
		end
	end
	local stands: { Model } = {}
	for _, child in standsFolder:GetChildren() do
		if child:IsA("Model") then
			table.insert(stands, child)
		end
	end
	if #templates > 0 and #stands > 0 then
		build(templates, stands)
	end
	if #stands > 0 then
		cheering(stands)
	end
end

return Crowd
