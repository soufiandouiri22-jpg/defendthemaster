-- The camera over the hero's right shoulder (design 05): the mouse is held in the middle of the screen and turns the
-- camera, the hero faces where the camera looks, and the crosshair in the middle (design 09) marks what he aims at.
-- The scroll wheel zooms; through a sniper's scope (HeroCamera.scope) it looks from his eyes, zoomed in. HeroCamera.aim() is the point under the crosshair (far along the look at the sky), up and
-- down too, which every attack aims at (owner, 2026-10-29): a shot or swing hits what the crosshair is on. While his
-- hero is dead it follows his killer until he is back (watch), the mouse still turning it; once the one it follows falls
-- too, a living enemy hero picked at random (owner, 2026-11-03). By touch a finger dragged over the screen turns it
-- instead of the mouse (HeroCamera.turn, from TouchHud), and a tap's aim assist may hold the aim on a foe for an attack
-- (HeroCamera.assist).

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local HeroKit = require(game:GetService("ReplicatedStorage").Shared.HeroKit)
local Preferences = require(script.Parent.Preferences)
local Touch = require(script.Parent.Touch)

local HeroCamera = {}

-- Degrees the camera turns per pixel the mouse moves, at the usual speed (the player's own: Preferences.sensitivity),
-- and per point a finger moves over a touch screen (Preferences.touchSensitivity).
local SENSITIVITY = 0.22
local TOUCH_SENSITIVITY = 0.32
local PITCH_MIN, PITCH_MAX = -55, 35
local ZOOM_MIN, ZOOM_MAX = 7, 20
-- Where the camera looks from, relative to the root part: over the right shoulder, a little up.
local SHOULDER = Vector3.new(2.2, 1.5, 0)
-- How quickly the hero turns to where the camera looks (the share of the way per 1/60 s).
local TURN = 0.35
-- How far along the look the aim point sits when the crosshair points at the sky: past every kit's range.
local AIM_ALONG = 200
local AIM_REACH = 400
-- Through a sniper's scope (HeroCamera.scope): the camera at his eyes, this high above the root part, easing in and
-- out over SCOPE_EASE seconds; the crosshair sees across the whole arena; the view sways a little, by SWAY degrees.
local EYE = 1.6
local SCOPE_EASE = 0.22
local SCOPE_REACH = 1200
local SWAY = 0.12
local NORMAL_FOV = 70

local player = Players.LocalPlayer
local yaw, pitch, zoom = 0, -12, 12
local aimPoint = Vector3.zero
local aimInstance: Instance? = nil
local enabled = true
-- How many hold the mouse free (HeroCamera.free).
local frees = 0
local shakeStrength, shakeTime, shakeLeft = 0, 0, 0
-- How far the camera has moved from where it was to the one it follows now (0 to 1), over FOLLOW_EASE seconds.
local following = 0
local FOLLOW_EASE = 0.6
-- Whom the camera follows while his hero is dead, where it came from to him, and the point it was round last frame.
local watched: Model? = nil
local watchFrom = Vector3.zero
local lastAround: Vector3? = nil
-- The scope's field of view while he looks through it, how far in it the camera is (0 to 1), and whether his own
-- hero is hidden for it.
local scopeFov: number? = nil
local zoomFov = NORMAL_FOV
local scoping = 0
local hidden = false
-- Whether the hero turns to the point under the crosshair now rather than along the camera's look (HeroCamera.faceAimWhile).
local facingAim: (() -> boolean)? = nil
-- How far down the camera looks for Studio's attack videos; the same for every hero's videos.
local REEL_PITCH = -40
-- There it rises with him as he goes more than REEL_HOP studs up (owner, 2026-12-02: Kraeven's dive spun above the
-- picture), over about REEL_RISE seconds, so a high leap stays in the picture and a hop leaves it still.
local REEL_HOP, REEL_RISE = 3, 0.08
-- About how far his head stands over his root part.
local REEL_HEAD = 1.5
local reelLift = 0

local camRay = RaycastParams.new()
camRay.FilterType = Enum.RaycastFilterType.Exclude
local aimRay = RaycastParams.new()
aimRay.FilterType = Enum.RaycastFilterType.Exclude

-- What the crosshair looks through: the hero himself, the effects, and everyone on his team (heroes, bots, minions and
-- his Master), as every shot flies through them (owner, 2026-11-02), so it finds the enemy behind one.
local function aimIgnore(character: Model): { Instance }
	local ignore: { Instance } = { character }
	local effects = Workspace:FindFirstChild("Effects")
	if effects then
		table.insert(ignore, effects)
	end
	local team = character:GetAttribute("Team")
	if not team then
		return ignore
	end
	local function add(instance: Instance)
		if instance ~= character and instance:GetAttribute("Team") == team then
			table.insert(ignore, instance)
		end
	end
	for _, other in Players:GetPlayers() do
		if other.Character then
			add(other.Character)
		end
	end
	for _, model in CollectionService:GetTagged("Combatant") do
		add(model)
	end
	for _, name in { "Minions", "MinionViews", "Masters" } do
		local folder = Workspace:FindFirstChild(name)
		if folder then
			for _, child in folder:GetChildren() do
				add(child)
			end
		end
	end
	return ignore
end

-- What a tap's aim assist holds the aim on (HeroCamera.assist): a point and the foe there, or nothing.
local assist: (() -> (Vector3?, Instance?))? = nil

function HeroCamera.aim(): Vector3
	if assist then
		local at = assist()
		if at then
			return at
		end
	end
	return aimPoint
end

-- Lets `provider` hold the aim, while it gives a point, on that point instead of the one under the crosshair, and
-- the target on what it gives with it (TouchAim: a foe locked by a tap); nil lets the crosshair aim again.
function HeroCamera.assist(provider: (() -> (Vector3?, Instance?))?)
	assist = provider
end

-- While `test` says so (his attack plays, HeroControls), the hero turns to the point under the crosshair, as every
-- attack turns him at its start, instead of along the camera's look: from over his shoulder the two part by up to
-- some 20 degrees, and turning him back each time shook him at every hit of a combo (owner, 2026-11-24).
function HeroCamera.faceAimWhile(test: () -> boolean)
	facingAim = test
end

-- The instance under the crosshair (a part of a character or a minion's view), if any.
function HeroCamera.target(): Instance?
	if assist then
		local at, instance = assist()
		if at then
			return instance
		end
	end
	return aimInstance
end

-- The point and what is under the crosshair itself, whatever the aim assist holds.
function HeroCamera.crosshair(): (Vector3, Instance?)
	return aimPoint, aimInstance
end

function HeroCamera.yaw(): number
	return yaw
end

function HeroCamera.pitch(): number
	return pitch
end

-- Turns the camera `dx` and `dy` points' worth of a finger's drag (TouchHud), as the mouse turns it.
function HeroCamera.turn(dx: number, dy: number)
	if not enabled then
		return
	end
	local zoomed = if scoping > 0 then Workspace.CurrentCamera.FieldOfView / NORMAL_FOV else 1
	local speed = TOUCH_SENSITIVITY * Preferences.touchSensitivity() * zoomed
	yaw -= dx * speed
	pitch = math.clamp(pitch - dy * speed, PITCH_MIN, PITCH_MAX)
end

-- Turns the camera by `degreesYaw` and `degreesPitch` (the touch aim's pull towards a foe, TouchAim).
function HeroCamera.turnBy(degreesYaw: number, degreesPitch: number)
	if not enabled then
		return
	end
	yaw += degreesYaw
	pitch = math.clamp(pitch + degreesPitch, PITCH_MIN, PITCH_MAX)
end

-- Shakes the camera for `duration` seconds, `strength` studs at first and fading out.
function HeroCamera.shake(strength: number, duration: number)
	shakeStrength, shakeTime, shakeLeft = strength, duration, duration
end

-- Looks through a sniper's scope zoomed to `fov` degrees, or (nil) back over the shoulder.
function HeroCamera.scope(fov: number?)
	scopeFov = fov
end

-- How far the camera is into the scope: 0 over the shoulder, 1 through it.
function HeroCamera.scoping(): number
	return scoping
end

-- Lets the mouse go (a menu is open) or takes it back.
function HeroCamera.setEnabled(on: boolean)
	enabled = on
end

-- Whether the camera has the mouse (no menu open, nothing holding it free).
function HeroCamera.isEnabled(): boolean
	return enabled and frees == 0
end

-- Whether a menu has the camera (the shop, the emote wheel, the versus and end screens), apart from what only frees
-- the mouse (the chat, the scoreboard).
function HeroCamera.held(): boolean
	return not enabled
end

-- Lets the mouse go until the returned function is called, beside the menus' setEnabled, so the chat and the
-- scoreboard (client Chat, Scoreboard) can free it while the shop has it free too without either taking it back.
function HeroCamera.free(): () -> ()
	frees += 1
	local done = false
	return function()
		if not done then
			done = true
			frees -= 1
		end
	end
end

local function rootOf(model: Model): BasePart?
	local part = model:FindFirstChild("HumanoidRootPart") or model.PrimaryPart
	return if part and part:IsA("BasePart") then part else nil
end

-- Whether `model` is in the world, standing (a Master without a Humanoid always is) and has a root part.
local function standing(model: Instance?): boolean
	if not model or not model:IsA("Model") or not model:IsDescendantOf(Workspace) or not rootOf(model) then
		return false
	end
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	return humanoid == nil or humanoid.Health > 0
end

-- The enemy heroes of `character` standing, players' and bots'.
local function enemies(character: Model): { Model }
	local team = character:GetAttribute("Team")
	local found: { Model } = {}
	local seen: { [Model]: boolean } = {}
	local function add(model: Instance?)
		if
			model
			and model:IsA("Model")
			and not seen[model]
			and model:GetAttribute("Hero") ~= nil
			and model:GetAttribute("Team") ~= nil
			and model:GetAttribute("Team") ~= team
			and standing(model)
		then
			seen[model] = true
			table.insert(found, model)
		end
	end
	for _, other in Players:GetPlayers() do
		add(other.Character)
	end
	for _, model in CollectionService:GetTagged("Combatant") do
		add(model)
	end
	return found
end

-- Dead, the camera follows whoever killed him (the "Killer" his body carries, ProgressService.heroDied: the enemy hero
-- or the Master) until he is back; when that one falls or is gone, a standing enemy hero at random, and so on. Without
-- a killer, or with no enemy standing, it stays on his own body.
local function watch(character: Model): Model?
	if standing(watched) then
		return watched
	end
	local value = character:FindFirstChild("Killer")
	local killer = if value and value:IsA("ObjectValue") then value.Value else nil
	if not killer then
		return nil
	end
	if standing(killer) then
		return killer :: Model
	end
	local options = enemies(character)
	return if #options > 0 then options[math.random(#options)] else nil
end

-- Where the line from `from` along `direction` (a unit) first meets the beast's body within `reach` studs: the
-- upright cylinder the server strikes (HeroKit.body), as its hit box is not there for rays (BeastService).
local function beastHit(beast: Model, from: Vector3, direction: Vector3, reach: number): Vector3?
	local body = HeroKit.body(beast)
	if not body then
		return nil
	end
	local o = HeroKit.flat(from - body.position)
	local d = HeroKit.flat(direction)
	local a, b, c = d:Dot(d), 2 * o:Dot(d), o:Dot(o) - body.radius * body.radius
	local function within(t: number): Vector3?
		local at = from + direction * t
		if t >= 0 and t <= reach and at.Y >= body.bottom and at.Y <= body.top then
			return at
		end
		return nil
	end
	if a > 1e-6 then
		local disc = b * b - 4 * a * c
		if disc >= 0 then
			local side = within(math.max((-b - math.sqrt(disc)) / (2 * a), 0))
			if side then
				return side
			end
		end
	end
	if math.abs(direction.Y) > 1e-6 then
		local t = (body.top - from.Y) / direction.Y
		local at = from + direction * t
		if t >= 0 and t <= reach and HeroKit.flat(at - body.position).Magnitude <= body.radius then
			return at
		end
	end
	return nil
end

local function update(dt: number)
	local camera = Workspace.CurrentCamera
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	-- Held only by a hero with no menu open: without one (the draft, the end of a match) the mouse is free. By touch
	-- there is no mouse to hold.
	UserInputService.MouseBehavior = if HeroCamera.isEnabled()
			and root
			and humanoid
			and not Touch.on()
		then Enum.MouseBehavior.LockCenter
		else Enum.MouseBehavior.Default
	if not root or not humanoid then
		return
	end
	camera.CameraType = Enum.CameraType.Scriptable

	local target = if humanoid.Health <= 0 then watch(character) else nil
	if target ~= watched then
		watched = target
		watchFrom = lastAround or root.Position
		following = 0
	end
	local followed = if watched then rootOf(watched) else nil
	following = if followed then math.min(1, following + dt / FOLLOW_EASE) else 0
	local around = root.Position
	if followed then
		around = watchFrom:Lerp(followed.Position, following * following * (3 - 2 * following))
	end
	-- Studio's attack videos (server TestGround's "TestReel"): straight behind the hero, as far out as the wheel goes,
	-- held still round one spot before the minions ("TestReelView"), looking his way ("TestReelYaw"), so every take
	-- is framed alike.
	local reelView, reelYaw = Workspace:GetAttribute("TestReelView"), Workspace:GetAttribute("TestReelYaw")
	local reel = RunService:IsStudio()
		and Workspace:GetAttribute("TestReel") ~= nil
		and typeof(reelView) == "Vector3"
		and type(reelYaw) == "number"
	if reel then
		local view = reelView :: Vector3
		-- A leap whose clip lifts him off his root part (Mortael's) rises with his head.
		local head = (character :: Model):FindFirstChild("Head") :: BasePart?
		local up = math.max(root.Position.Y, if head then head.Position.Y - REEL_HEAD else -math.huge)
		local goal = math.max(0, up - view.Y - REEL_HOP)
		reelLift += (goal - reelLift) * (1 - math.exp(-dt / REEL_RISE))
		around = view + Vector3.new(0, reelLift, 0)
		yaw, pitch, zoom = reelYaw :: number, REEL_PITCH, ZOOM_MAX
	end
	lastAround = around
	-- There his scope looks from his eyes at the row's middle ("TestReelRow"), a stud under his root's height, where
	-- the minions' bodies are (owner, 2026-12-02: Corvin's ultimate is to be seen through it).
	local reelRow = Workspace:GetAttribute("TestReelRow")
	local reelLook = if reel and typeof(reelRow) == "Vector3" then reelRow - Vector3.new(0, 1, 0) else nil
	local inScope = if scopeFov and humanoid.Health > 0 then 1 else 0
	local was = scoping
	scoping = if inScope > scoping
		then math.min(inScope, scoping + dt / SCOPE_EASE)
		else math.max(inScope, scoping - dt / SCOPE_EASE)
	local ease = scoping * scoping * (3 - 2 * scoping)
	if scopeFov then
		zoomFov = scopeFov
	end
	if scoping > 0 or was > 0 then
		camera.FieldOfView = NORMAL_FOV + (zoomFov - NORMAL_FOV) * ease
	end
	if (ease > 0.5) ~= hidden then
		hidden = ease > 0.5
		for _, part in (character :: Model):GetDescendants() do
			if part:IsA("BasePart") or part:IsA("Decal") then
				part.LocalTransparencyModifier = if hidden then 1 else 0
			end
		end
	end
	local clock = os.clock()
	local swayYaw = ease * SWAY * math.sin(clock * 1.3)
	local swayPitch = ease * SWAY * math.sin(clock * 1.9 + 1)
	local rotation = CFrame.Angles(0, math.rad(yaw + swayYaw), 0) * CFrame.Angles(math.rad(pitch + swayPitch), 0, 0)
	local focus = around
		+ rotation:VectorToWorldSpace(Vector3.new(if reel then 0 else SHOULDER.X, 0, 0))
		+ Vector3.new(0, SHOULDER.Y, 0)
	local back = rotation.LookVector * -zoom
	local exclude = HeroKit.leapIgnore()
	if followed then
		exclude = table.clone(exclude)
		table.insert(exclude, followed.Parent :: Instance)
	end
	camRay.FilterDescendantsInstances = exclude
	local hit = Workspace:Spherecast(focus, 0.6, back, camRay)
	local distance = if hit then math.max(1.5, hit.Distance - 0.2) else zoom
	local shake = Vector3.zero
	if shakeLeft > 0 then
		shakeLeft = math.max(0, shakeLeft - dt)
		local amount = shakeStrength * (shakeLeft / shakeTime) ^ 2
		shake = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 2 * amount
	end
	local shoulder = CFrame.new(focus + rotation.LookVector * -distance + shake) * rotation
	local eyes = CFrame.new(around + Vector3.new(0, EYE, 0) + shake) * rotation
	if reelLook then
		local from = root.Position + Vector3.new(0, EYE, 0)
		eyes = CFrame.lookAt(from + shake, reelLook)
			* CFrame.Angles(math.rad(swayPitch), 0, 0)
			* CFrame.Angles(0, math.rad(swayYaw), 0)
	end
	camera.CFrame = if ease > 0 then shoulder:Lerp(eyes, ease) else shoulder
	camera.Focus = CFrame.new(focus)

	if humanoid.Health > 0 and not humanoid.Sit then
		humanoid.AutoRotate = false
		local _, current, _ = root.CFrame:ToEulerAnglesYXZ()
		local goal = math.rad(yaw)
		local toAim = HeroKit.flat(HeroCamera.aim() - root.Position)
		if facingAim and facingAim() and toAim.Magnitude > 1 then
			goal = math.atan2(-toAim.X, -toAim.Z)
		end
		local delta = (goal - current + math.pi) % (2 * math.pi) - math.pi
		local turned = current + delta * (1 - (1 - TURN) ^ (dt * 60))
		root.CFrame = CFrame.new(root.Position) * CFrame.Angles(0, turned, 0)
	end

	aimRay.FilterDescendantsInstances = aimIgnore(character)
	local centre = camera.ViewportSize / 2
	local ray = camera:ViewportPointToRay(centre.X, centre.Y)
	-- The ray starts level with the hero, so nothing between the camera and him (a banner, a pillar's edge) is aimed at.
	local start = math.max(0, (HeroKit.muzzle(root.Position) - ray.Origin):Dot(ray.Direction))
	local from = ray.Origin + ray.Direction * start
	local scoped = scoping > 0.5
	local reach = if scoped then SCOPE_REACH else AIM_REACH
	local result = Workspace:Raycast(from, ray.Direction * reach, aimRay)
	aimInstance = if result then result.Instance else nil
	-- The point under the crosshair, else one far along the camera's line: the hero stands left of that line, so
	-- aiming along the look from him would fly past what the crosshair is on.
	aimPoint = if result then result.Position else from + ray.Direction * (if scoped then SCOPE_REACH else AIM_ALONG)
	local beast = Workspace:FindFirstChild("Beast")
	if beast and beast:IsA("Model") and (beast:GetAttribute("Health") or 0) > 0 then
		local at = beastHit(beast, from, ray.Direction, if result then result.Distance else reach)
		if at then
			aimInstance, aimPoint = beast, at
		end
	end
	local reelAim = Workspace:GetAttribute("TestReelAim")
	if reel and typeof(reelAim) == "Vector3" and not scoped then
		aimInstance, aimPoint = nil, reelAim
	end
end

function HeroCamera.start()
	UserInputService.InputChanged:Connect(function(input, processed)
		-- A touch screen's fingers turn it through HeroCamera.turn alone.
		if
			input.UserInputType == Enum.UserInputType.MouseMovement
			and HeroCamera.isEnabled()
			and (UserInputService.MouseEnabled or not Touch.on())
		then
			-- Through a scope the mouse turns the view as much less as it is zoomed.
			local zoomed = if scoping > 0 then Workspace.CurrentCamera.FieldOfView / NORMAL_FOV else 1
			local speed = SENSITIVITY * Preferences.sensitivity() * zoomed
			yaw -= input.Delta.X * speed
			pitch = math.clamp(pitch - input.Delta.Y * speed, PITCH_MIN, PITCH_MAX)
		elseif input.UserInputType == Enum.UserInputType.MouseWheel and not processed then
			zoom = math.clamp(zoom - input.Position.Z * 1.5, ZOOM_MIN, ZOOM_MAX)
		end
	end)
	player.CharacterAdded:Connect(function(character)
		local root = character:WaitForChild("HumanoidRootPart") :: BasePart
		local _, y, _ = root.CFrame:ToEulerAnglesYXZ()
		yaw = math.deg(y)
	end)
	RunService:BindToRenderStep("HeroCamera", Enum.RenderPriority.Camera.Value + 1, update)
end

return HeroCamera
