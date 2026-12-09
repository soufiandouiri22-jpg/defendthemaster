-- The aim help by touch (TouchHud), as the settings' TAP AIMING has it (Settings.TapAim):
-- * "Auto", Wild Rift's: a tap on an attack locks the aim (HeroCamera.assist) on the best foe in its reach in a cone
--   round the crosshair, where nothing stands in between, picked by TARGET (Settings.Target: the closest, the lowest
--   share of his health, or the least health); the attack goes to him and, as on desktop, every hit of it follows the
--   aim to the end. An enemy hero there goes before every minion, Master and beast, as Wild Rift's champions do
--   (owner, 2026-12-09: an E went to a minion by the hero walked up to). Held, the attack button keeps the lock on whom
--   it picks, until a hero comes in reach of one locked on something else. Without a foe the crosshair aims.
-- * "Crosshair": a tap goes exactly where the crosshair is, as a click does; only while a finger turns the camera, a
--   foe close to the crosshair slows it a little and draws it a little towards him.
-- A gold ring marks the foe locked on.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Assets = require(ReplicatedStorage.Shared.Assets)
local HeroKit = require(ReplicatedStorage.Shared.HeroKit)
local HeroCamera = require(script.Parent.HeroCamera)
local HeroControls = require(script.Parent.HeroControls)
local Preferences = require(script.Parent.Preferences)
local Vanish = require(script.Parent.Vanish)

local TouchAim = {}

-- The cone round the crosshair a tap looks for a foe in (degrees either side), and how far past an attack's reach.
local CONE = 40
local SLACK = 2
-- An attack with no reach of its own (a buff) looks this far.
local REACH = 30
-- Seconds the lock outlasts the tap, for the cast to go out; while the attack plays it holds on.
local HOLD = 0.35
-- The crosshair's pull: within PULL_CONE degrees of a foe in PULL_REACH studs, a finger turns the camera at PULL_SLOW
-- of its speed, and every point it moves draws the crosshair PULL of the way to him.
local PULL_CONE, PULL_REACH, PULL_SLOW, PULL = 7, 120, 0.6, 0.004

local player = Players.LocalPlayer
local extents: { [Model]: { number } } = setmetatable({}, { __mode = "k" }) :: any
local sight = RaycastParams.new()
sight.FilterType = Enum.RaycastFilterType.Exclude

-- The foe locked on, until when at least.
local locked: Instance? = nil
local lockedUntil = 0

local function root(): BasePart?
	local character = player.Character
	local part = character and character:FindFirstChild("HumanoidRootPart")
	return if part and part:IsA("BasePart") then part else nil
end

-- Whether `instance` (a minion's root part, a Combatant) still stands to be hit.
local function standing(instance: Instance): boolean
	if not instance:IsDescendantOf(Workspace) then
		return false
	end
	if instance:IsA("BasePart") then
		return not instance:GetAttribute("Dead")
	end
	local humanoid = instance:FindFirstChildOfClass("Humanoid")
	return if humanoid then humanoid.Health > 0 else (instance:GetAttribute("Health") or 0) > 0
end

-- The middle of `instance`'s body, which the aim goes to.
local function middle(instance: Instance): Vector3?
	local body = HeroKit.body(instance, extents)
	if not body then
		return nil
	end
	return Vector3.new(body.position.X, (body.bottom + body.top) / 2, body.position.Z)
end

-- His share of his health and how much he has.
local function health(instance: Instance): (number, number)
	local humanoid = instance:FindFirstChildOfClass("Humanoid")
	if humanoid then
		return humanoid.Health / math.max(1, humanoid.MaxHealth), humanoid.Health
	end
	local now = instance:GetAttribute("Health") or 0
	return now / math.max(1, instance:GetAttribute("MaxHealth") or now), now
end

local hero = HeroKit.hero

-- The best foe within `reach` studs of him and `cone` degrees of the camera's look that he can see, by `rule`; a hero
-- before any other.
local function pick(reach: number, cone: number, rule: string): Instance?
	local character = player.Character
	local from = root()
	local camera = Workspace.CurrentCamera
	if not character or not from or not camera then
		return nil
	end
	local team = character:GetAttribute("Team")
	if not team then
		return nil
	end
	local look = camera.CFrame.LookVector
	local eye = HeroKit.muzzle(from.Position)
	sight.FilterDescendantsInstances = HeroKit.leapIgnore()
	local best, bestScore = nil, math.huge
	for _, foe in HeroKit.foes(team, extents) do
		local instance = foe.instance
		local model = if instance:IsA("Model") then instance else nil
		local at = middle(instance)
		if not at or (model and Vanish.unseen(model)) then
			continue
		end
		local apart = HeroKit.flat(at - from.Position).Magnitude - foe.body.radius
		local toward = at - camera.CFrame.Position
		if apart > reach + SLACK or toward.Magnitude < 0.01 then
			continue
		end
		local angle = math.deg(math.acos(math.clamp(look:Dot(toward.Unit), -1, 1)))
		if angle > cone or Workspace:Raycast(eye, at - eye, sight) then
			continue
		end
		local share, left = health(instance)
		local score = if rule == "LowestShare" then share elseif rule == "LowestHealth" then left else apart
		-- The nearer the crosshair, the better among equals; anything but a hero after every hero, more than any
		-- health or distance.
		score += angle * 1e-4 + (if hero(instance) then 0 else 1e9)
		if score < bestScore then
			best, bestScore = instance, score
		end
	end
	return best
end

local function tapAuto(): boolean
	return Preferences.get("TapAim") ~= "Crosshair"
end

-- A tap on `key`'s attack: with Auto, the aim locks on the best foe in its reach for the cast. Whether one was found.
function TouchAim.tap(key: string): boolean
	if not tapAuto() then
		return false
	end
	local foe = pick(HeroControls.reach(key) or REACH, CONE, Preferences.get("Target") or "Closest")
	locked, lockedUntil = foe, os.clock() + HOLD
	return foe ~= nil
end

-- While the attack button is held, with Auto: the lock stays on whom it picked while he is in reach, else on the next;
-- a lock on anything but a hero goes over to a hero come in reach.
function TouchAim.holding()
	if not tapAuto() then
		return
	end
	local now = os.clock()
	local reach = HeroControls.reach("M1") or REACH
	local current = locked
	local from = root()
	local keep = current ~= nil and standing(current) and from ~= nil
	if keep then
		local at = middle(current :: Instance)
		keep = at ~= nil and HeroKit.flat((at :: Vector3) - (from :: BasePart).Position).Magnitude <= reach + SLACK * 2
	end
	if not keep then
		locked = pick(reach, CONE, Preferences.get("Target") or "Closest")
	elseif not hero(current :: Instance) then
		local better = pick(reach, CONE, Preferences.get("Target") or "Closest")
		if better and hero(better) then
			locked = better
		end
	end
	lockedUntil = now + HOLD
end

-- Lets the lock go.
function TouchAim.free()
	locked = nil
end

-- What a finger's drag of `delta` points on the camera comes to with the crosshair's pull ("Crosshair"): slower near
-- a foe, drawing towards him.
function TouchAim.drag(delta: Vector2): Vector2
	if tapAuto() or delta.Magnitude < 0.01 then
		return delta
	end
	local foe = pick(PULL_REACH, PULL_CONE, "Closest")
	local at = foe and middle(foe)
	local camera = Workspace.CurrentCamera
	if not at or not camera then
		return delta
	end
	local toward = (at - camera.CFrame.Position).Unit
	local yaw = math.deg(math.atan2(-toward.X, -toward.Z))
	local pitch = math.deg(math.asin(math.clamp(toward.Y, -1, 1)))
	local share = math.min(1, delta.Magnitude * PULL)
	local turn = (yaw - HeroCamera.yaw() + 180) % 360 - 180
	HeroCamera.turnBy(turn * share, (pitch - HeroCamera.pitch()) * share)
	return delta * PULL_SLOW
end

function TouchAim.start(gui: ScreenGui)
	local ring = Instance.new("ImageLabel")
	ring.Name = "Locked"
	ring.BackgroundTransparency = 1
	ring.Image = Assets.CrosshairEnemy
	ring.ImageColor3 = Color3.fromRGB(255, 214, 80)
	ring.Size = UDim2.fromOffset(150, 150)
	ring.AnchorPoint = Vector2.new(0.5, 0.5)
	ring.Visible = false
	ring.Parent = gui
	HeroCamera.assist(function()
		local foe = locked
		if not foe then
			return nil, nil
		end
		if not standing(foe) or (os.clock() > lockedUntil and not HeroControls.busy()) then
			locked = nil
			return nil, nil
		end
		return middle(foe), foe
	end)
	RunService.RenderStepped:Connect(function()
		local foe = locked
		local at = foe and middle(foe)
		local camera = Workspace.CurrentCamera
		if not at or not camera then
			ring.Visible = false
			return
		end
		local point, onScreen = camera:WorldToViewportPoint(at)
		ring.Visible = onScreen
		-- The viewport counts from the screen's top, AbsolutePosition from under the topbar; this screen sits inside
		-- the safe area at the touch scale.
		local scale = (gui:FindFirstChildOfClass("UIScale") :: UIScale).Scale
		local corner = gui.AbsolutePosition + GuiService:GetGuiInset()
		ring.Position = UDim2.fromOffset((point.X - corner.X) / scale, (point.Y - corner.Y) / scale)
		ring.Rotation = (os.clock() * 90) % 360
	end)
end

return TouchAim
