-- The crowd's avatars (Config.Crowd): one plain R15 avatar for each of its hairs, made once at the start and put in
-- ReplicatedStorage.Crowd, which every client stands copies of in the stands (client Crowd). They keep no Humanoid
-- (their parts' colours are their clothes, the client's), no scripts, nothing that collides, is struck or casts a
-- shadow, and none of what an avatar is made with for its physics, clothes and face: only their parts and their hair
-- on plain joints, and an Animator to cheer with.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)

local CrowdService = {}

-- What an avatar is made with that a still one in the stands needs none of.
local NEEDLESS = {
	"Humanoid",
	"BodyColors",
	"Script",
	"LocalScript",
	"Attachment",
	"BallSocketConstraint",
	"NoCollisionConstraint",
	"ValueBase",
	"WrapTarget",
	"FaceControls",
	"Camera",
}

local function needless(d: Instance): boolean
	for _, class in NEEDLESS do
		if d:IsA(class) then
			return true
		end
	end
	return false
end

local function strip(model: Model)
	-- Its joints as Motor6Ds, which the Animator poses without the physics an AnimationConstraint is solved with.
	for _, joint in model:GetDescendants() do
		if joint:IsA("AnimationConstraint") then
			local a0, a1 = joint.Attachment0, joint.Attachment1
			if a0 and a1 and a0.Parent and a1.Parent then
				local motor = Instance.new("Motor6D")
				motor.Name = joint.Name
				motor.Part0 = a0.Parent :: BasePart
				motor.Part1 = a1.Parent :: BasePart
				motor.C0 = a0.CFrame
				motor.C1 = a1.CFrame
				motor.Parent = a1.Parent
			end
			joint:Destroy()
		end
	end
	for _, d in model:GetDescendants() do
		if d.Parent and needless(d) then
			d:Destroy()
		end
	end
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = d.Name == "HumanoidRootPart"
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
			d.CastShadow = false
			d.Massless = true
		end
	end
	-- A plain head in the skin's colour with the classic smile, as the crowd of the game's thumbnail has: the dynamic
	-- head's own picture would cover the colour the client gives it.
	local head = model:FindFirstChild("Head")
	if head and head:IsA("MeshPart") then
		head.TextureID = ""
		local face = Instance.new("Decal")
		face.Name = "face"
		face.Texture = "rbxasset://textures/face.png"
		face.Parent = head
	end
	local controller = Instance.new("AnimationController")
	Instance.new("Animator").Parent = controller
	controller.Parent = model
end

function CrowdService.start()
	task.spawn(function()
		local folder = Instance.new("Folder")
		folder.Name = "Crowd"
		for i, hair in Config.Crowd.Hairs do
			local description = Instance.new("HumanoidDescription")
			description.HairAccessory = if hair ~= 0 then tostring(hair) else ""
			local ok, model =
				pcall(Players.CreateHumanoidModelFromDescription, Players, description, Enum.HumanoidRigType.R15)
			if ok and model and model.PrimaryPart then
				strip(model)
				model.Name = "Spectator" .. i
				model.Parent = folder
			else
				warn("[CrowdService] no avatar with hair", hair, model)
			end
		end
		-- Whole, so a client never stands a crowd of only the first few.
		folder.Parent = ReplicatedStorage
	end)
end

return CrowdService
