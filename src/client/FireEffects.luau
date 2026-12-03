-- Mortael's fire on the client (Config.Heroes[hero].Effects = "Fire"), where Shadowren's shadow would be
-- (ShadowEffects): the trail of his dash, the shockwave where he lands from a leap, the burst of a fiery bomb
-- (Corvin's heavy rounds), and the fire his R calls up round him and hurls as a fireball (summon, fireball). The
-- shockwave: a white-hot flash, two rings of fire racing out over the
-- ground, a fireball thrown up, flames rising round its edge, embers flung out and falling back, dark smoke climbing
-- from the middle, and a scorch mark that glows and slowly cools.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Assets = require(ReplicatedStorage.Shared.Assets)

local FireEffects = {}

local HOT = Color3.fromRGB(255, 236, 170)
local FLAME = Color3.fromRGB(255, 118, 28)
local EMBER = Color3.fromRGB(200, 40, 10)
local SCORCH = Color3.fromRGB(34, 14, 6)
local FIRE = "rbxasset://textures/particles/fire_main.dds"
local SMOKE = "rbxasset://textures/particles/smoke_main.dds"
local SPARK = "rbxasset://textures/particles/sparkles_main.dds"

local function effects(): Folder
	local folder = Workspace:FindFirstChild("Effects") :: Folder?
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = "Effects"
		folder.Parent = Workspace
	end
	return folder :: Folder
end

local function holder(at: Vector3, size: Vector3): Part
	local part = Instance.new("Part")
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Transparency = 1
	part.Size = size
	part.Position = at
	part.Parent = effects()
	return part
end

-- A flat image on the ground at `at`, `size` studs across.
local function decal(at: Vector3, image: string, colour: Color3, transparency: number, size: number): (Part, ImageLabel)
	local part = holder(at + Vector3.new(0, 0.15, 0), Vector3.new(size, 0.05, size))
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Top
	gui.LightInfluence = 0
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 20
	gui.Adornee = part
	local label = Instance.new("ImageLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Image = image
	label.ImageColor3 = colour
	label.ImageTransparency = transparency
	label.Parent = gui
	gui.Parent = part
	return part, label
end

local function flames(): ColorSequence
	return ColorSequence.new({
		ColorSequenceKeypoint.new(0, HOT),
		ColorSequenceKeypoint.new(0.35, FLAME),
		ColorSequenceKeypoint.new(1, EMBER),
	})
end

-- The trail of a dash from `from` to `to` (on the ground) over `duration` seconds: a burst of flame where he leaves,
-- flames and embers along the way as he passes, and a puff of fire where he arrives. No marks on the ground (owner,
-- 2026-10-31: the scorched rings went).
function FireEffects.dash(from: Vector3, to: Vector3, duration: number)
	local steps = 14
	for i = 0, steps do
		local alpha = i / steps
		task.delay(duration * alpha, function()
			local at = from:Lerp(to, alpha)
			local ends = i == 0 or i == steps

			local part = holder(at + Vector3.new(0, 1, 0), Vector3.new(1.5, 1.5, 1.5))
			-- Deeper than the blast's flames: many small ones close together glare white on light ground.
			local fire = Instance.new("ParticleEmitter")
			fire.Texture = FIRE
			fire.Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 170, 60)),
				ColorSequenceKeypoint.new(0.4, FLAME),
				ColorSequenceKeypoint.new(1, EMBER),
			})
			fire.LightEmission = 0.6
			fire.LightInfluence = 0
			fire.Size = NumberSequence.new({
				NumberSequenceKeypoint.new(0, if ends then 2.2 else 1.4),
				NumberSequenceKeypoint.new(0.4, if ends then 3.2 else 2),
				NumberSequenceKeypoint.new(1, 0),
			})
			fire.Transparency =
				NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(1, 1) })
			fire.Lifetime = NumberRange.new(0.3, 0.55)
			fire.Speed = NumberRange.new(2, if ends then 9 else 4)
			fire.SpreadAngle = Vector2.new(if ends then 80 else 30, if ends then 80 else 30)
			fire.EmissionDirection = Enum.NormalId.Top
			fire.Acceleration = Vector3.new(0, 10, 0)
			fire.RotSpeed = NumberRange.new(-160, 160)
			fire.Rotation = NumberRange.new(0, 360)
			fire.Enabled = false
			fire.Parent = part
			fire:Emit(if ends then 18 else 4)

			local embers = Instance.new("ParticleEmitter")
			embers.Texture = SPARK
			embers.Color = ColorSequence.new(HOT, FLAME)
			embers.LightEmission = 1
			embers.LightInfluence = 0
			embers.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 0) })
			embers.Lifetime = NumberRange.new(0.5, 0.9)
			embers.Speed = NumberRange.new(5, if ends then 16 else 9)
			embers.SpreadAngle = Vector2.new(60, 60)
			embers.EmissionDirection = Enum.NormalId.Top
			embers.Acceleration = Vector3.new(0, -24, 0)
			embers.Enabled = false
			embers.Parent = part
			embers:Emit(if ends then 16 else 4)

			if ends then
				local light = Instance.new("PointLight")
				light.Color = FLAME
				light.Range = 14
				light.Brightness = 4
				light.Parent = part
				TweenService:Create(light, TweenInfo.new(0.4), { Brightness = 0 }):Play()
			end

			task.delay(1.5, function()
				part:Destroy()
			end)
		end)
	end
end

-- The shockwave of a leap's landing on the ground at `ground`, reaching `radius` studs.
function FireEffects.shockwave(ground: Vector3, radius: number)
	local quick = TweenInfo.new(0.4, Enum.EasingStyle.Quart, Enum.EasingDirection.Out)

	-- Two rings, white-hot and then flame, the second a little later and further.
	for i, delay in { 0, 0.1 } do
		task.delay(delay, function()
			local size = radius * (if i == 1 then 1.8 else 2.5)
			local ring, label = decal(ground, Assets.IndicatorRing, if i == 1 then HOT else FLAME, 0, 2)
			TweenService:Create(ring, quick, { Size = Vector3.new(size, 0.05, size) }):Play()
			TweenService:Create(label, TweenInfo.new(0.6), { ImageTransparency = 1 }):Play()
			task.delay(0.7, function()
				ring:Destroy()
			end)
		end)
	end

	-- The scorch mark, and over it the ground's glow, which dies first.
	local scorch, scorchLabel = decal(ground, Assets.IndicatorDisc, SCORCH, 0.1, radius * 2)
	scorch.Size = Vector3.new(radius * 0.6, 0.05, radius * 0.6)
	TweenService:Create(scorch, quick, { Size = Vector3.new(radius * 2, 0.05, radius * 2) }):Play()
	TweenService:Create(scorchLabel, TweenInfo.new(2.6, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
		ImageTransparency = 1,
	}):Play()
	local glow, glowLabel = decal(ground + Vector3.new(0, 0.02, 0), Assets.IndicatorDisc, FLAME, 0.35, radius * 1.4)
	glow.Size = Vector3.new(radius * 0.5, 0.05, radius * 0.5)
	TweenService:Create(glow, quick, { Size = Vector3.new(radius * 1.4, 0.05, radius * 1.4) }):Play()
	TweenService:Create(glowLabel, TweenInfo.new(1.2), { ImageTransparency = 1 }):Play()

	local centre = holder(ground + Vector3.new(0, 1, 0), Vector3.new(radius * 0.6, 0.5, radius * 0.6))

	-- The fireball thrown up and out.
	local burst = Instance.new("ParticleEmitter")
	burst.Texture = FIRE
	burst.Color = flames()
	burst.LightEmission = 1
	burst.LightInfluence = 0
	burst.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 2.5),
		NumberSequenceKeypoint.new(0.4, 4.5),
		NumberSequenceKeypoint.new(1, 0),
	})
	burst.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(1, 1) })
	burst.Lifetime = NumberRange.new(0.4, 0.8)
	burst.Speed = NumberRange.new(10, 24)
	burst.SpreadAngle = Vector2.new(70, 70)
	burst.EmissionDirection = Enum.NormalId.Top
	burst.Acceleration = Vector3.new(0, 12, 0)
	burst.Drag = 3
	burst.RotSpeed = NumberRange.new(-200, 200)
	burst.Rotation = NumberRange.new(0, 360)
	burst.Enabled = false
	burst.Parent = centre
	burst:Emit(50)

	-- Embers flung out, falling back.
	local embers = Instance.new("ParticleEmitter")
	embers.Texture = SPARK
	embers.Color = ColorSequence.new(HOT, FLAME)
	embers.LightEmission = 1
	embers.LightInfluence = 0
	embers.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(1, 0) })
	embers.Lifetime = NumberRange.new(0.7, 1.3)
	embers.Speed = NumberRange.new(16, 34)
	embers.SpreadAngle = Vector2.new(45, 45)
	embers.EmissionDirection = Enum.NormalId.Top
	embers.Acceleration = Vector3.new(0, -36, 0)
	embers.Enabled = false
	embers.Parent = centre
	embers:Emit(60)

	-- Dark smoke climbing from the middle.
	local smoke = Instance.new("ParticleEmitter")
	smoke.Texture = SMOKE
	smoke.Color = ColorSequence.new(Color3.fromRGB(60, 44, 36), Color3.fromRGB(14, 10, 8))
	smoke.LightInfluence = 0.4
	smoke.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 3), NumberSequenceKeypoint.new(1, 7) })
	smoke.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.15, 0.35),
		NumberSequenceKeypoint.new(1, 1),
	})
	smoke.Lifetime = NumberRange.new(1.2, 1.8)
	smoke.Speed = NumberRange.new(4, 10)
	smoke.SpreadAngle = Vector2.new(60, 60)
	smoke.EmissionDirection = Enum.NormalId.Top
	smoke.Acceleration = Vector3.new(0, 4, 0)
	smoke.Drag = 1.5
	smoke.RotSpeed = NumberRange.new(-40, 40)
	smoke.Rotation = NumberRange.new(0, 360)
	smoke.Enabled = false
	smoke.Parent = centre
	smoke:Emit(26)

	-- Flames rising round the edge of the blast for a moment.
	local edge = holder(ground + Vector3.new(0, 0.6, 0), Vector3.new(radius * 1.6, 1, radius * 1.6))
	local wall = Instance.new("ParticleEmitter")
	wall.Texture = FIRE
	wall.Color = flames()
	wall.LightEmission = 1
	wall.LightInfluence = 0
	wall.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1.2),
		NumberSequenceKeypoint.new(0.4, 2.2),
		NumberSequenceKeypoint.new(1, 0),
	})
	wall.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(1, 1) })
	wall.Lifetime = NumberRange.new(0.35, 0.6)
	wall.Speed = NumberRange.new(4, 8)
	wall.EmissionDirection = Enum.NormalId.Top
	wall.Acceleration = Vector3.new(0, 10, 0)
	wall.RotSpeed = NumberRange.new(-120, 120)
	wall.Rotation = NumberRange.new(0, 360)
	wall.Shape = Enum.ParticleEmitterShape.Cylinder
	wall.ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface
	wall.Rate = 160
	wall.Parent = edge
	task.delay(0.6, function()
		wall.Enabled = false
	end)

	local light = Instance.new("PointLight")
	light.Color = FLAME
	light.Range = radius * 2.5
	light.Brightness = 6
	light.Parent = centre
	TweenService:Create(light, TweenInfo.new(0.7), { Brightness = 0 }):Play()

	task.delay(2.8, function()
		scorch:Destroy()
		glow:Destroy()
		centre:Destroy()
		edge:Destroy()
	end)
end

-- A bomb bursting in the air at `at`, reaching `radius` studs (Corvin's heavy rounds): a white-hot flash, a fireball
-- thrown out every way, embers flung out and falling, and dark smoke rolling out after it.
function FireEffects.blast(at: Vector3, radius: number)
	local centre = holder(at, Vector3.new(1, 1, 1))

	local flash = Instance.new("ParticleEmitter")
	flash.Texture = SPARK
	flash.Color = ColorSequence.new(HOT)
	flash.LightEmission = 1
	flash.LightInfluence = 0
	flash.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, radius * 1.4), NumberSequenceKeypoint.new(1, 0) })
	flash.Lifetime = NumberRange.new(0.15)
	flash.Speed = NumberRange.new(0)
	flash.Enabled = false
	flash.Parent = centre
	flash:Emit(2)

	local ball = Instance.new("ParticleEmitter")
	ball.Texture = FIRE
	ball.Color = flames()
	ball.LightEmission = 1
	ball.LightInfluence = 0
	ball.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, radius * 0.35),
		NumberSequenceKeypoint.new(0.35, radius * 0.6),
		NumberSequenceKeypoint.new(1, 0),
	})
	ball.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(1, 1) })
	ball.Lifetime = NumberRange.new(0.35, 0.65)
	ball.Speed = NumberRange.new(radius * 1.5, radius * 3)
	ball.SpreadAngle = Vector2.new(180, 180)
	ball.Drag = 5
	ball.Acceleration = Vector3.new(0, 8, 0)
	ball.RotSpeed = NumberRange.new(-200, 200)
	ball.Rotation = NumberRange.new(0, 360)
	ball.Enabled = false
	ball.Parent = centre
	ball:Emit(45)

	local embers = Instance.new("ParticleEmitter")
	embers.Texture = SPARK
	embers.Color = ColorSequence.new(HOT, FLAME)
	embers.LightEmission = 1
	embers.LightInfluence = 0
	embers.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(1, 0) })
	embers.Lifetime = NumberRange.new(0.6, 1.1)
	embers.Speed = NumberRange.new(radius * 3, radius * 6)
	embers.SpreadAngle = Vector2.new(180, 180)
	embers.Drag = 2
	embers.Acceleration = Vector3.new(0, -36, 0)
	embers.Enabled = false
	embers.Parent = centre
	embers:Emit(50)

	local smoke = Instance.new("ParticleEmitter")
	smoke.Texture = SMOKE
	smoke.Color = ColorSequence.new(Color3.fromRGB(60, 44, 36), Color3.fromRGB(14, 10, 8))
	smoke.LightInfluence = 0.4
	smoke.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, radius * 0.4),
		NumberSequenceKeypoint.new(1, radius * 1.1),
	})
	smoke.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.15, 0.4),
		NumberSequenceKeypoint.new(1, 1),
	})
	smoke.Lifetime = NumberRange.new(1, 1.6)
	smoke.Speed = NumberRange.new(radius * 0.8, radius * 1.6)
	smoke.SpreadAngle = Vector2.new(180, 180)
	smoke.Drag = 3
	smoke.Acceleration = Vector3.new(0, 3, 0)
	smoke.RotSpeed = NumberRange.new(-40, 40)
	smoke.Rotation = NumberRange.new(0, 360)
	smoke.Enabled = false
	smoke.Parent = centre
	smoke:Emit(22)

	local light = Instance.new("PointLight")
	light.Color = FLAME
	light.Range = radius * 2.5
	light.Brightness = 6
	light.Parent = centre
	TweenService:Create(light, TweenInfo.new(0.6), { Brightness = 0 }):Play()

	task.delay(2, function()
		centre:Destroy()
	end)
end

-- A great ball of fire in flight, `scale` times its usual size (a kit's OrbScale): a white-hot core in churning
-- flames that stay round it, a wake of flames, embers and dark smoke behind it, a fiery streak and its glow. Its
-- "Linger" is how long what it shed stays once it stops (HeroControls' retire).
function FireEffects.fireball(scale: number): Part
	local ball = Instance.new("Part")
	ball.Shape = Enum.PartType.Ball
	ball.Size = Vector3.one * 1.3 * scale
	ball.Material = Enum.Material.Neon
	ball.Color = HOT
	ball.CastShadow = false
	ball:SetAttribute("Linger", 1.2)

	local core = Instance.new("ParticleEmitter")
	core.Texture = FIRE
	core.Color = flames()
	core.LightEmission = 1
	core.LightInfluence = 0
	core.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 2.2 * scale),
		NumberSequenceKeypoint.new(0.4, 2.8 * scale),
		NumberSequenceKeypoint.new(1, 0.6 * scale),
	})
	core.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(1, 1) })
	core.Lifetime = NumberRange.new(0.2, 0.35)
	core.Rate = 90
	core.Speed = NumberRange.new(0.5, 1.5)
	core.SpreadAngle = Vector2.new(180, 180)
	core.RotSpeed = NumberRange.new(-260, 260)
	core.Rotation = NumberRange.new(0, 360)
	core.LockedToPart = true
	core.Parent = ball

	local wake = Instance.new("ParticleEmitter")
	wake.Texture = FIRE
	wake.Color = flames()
	wake.LightEmission = 0.8
	wake.LightInfluence = 0
	wake.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 2 * scale),
		NumberSequenceKeypoint.new(0.3, 2.4 * scale),
		NumberSequenceKeypoint.new(1, 0),
	})
	wake.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.15), NumberSequenceKeypoint.new(1, 1) })
	wake.Lifetime = NumberRange.new(0.3, 0.55)
	wake.Rate = 140
	wake.Speed = NumberRange.new(1, 3)
	wake.SpreadAngle = Vector2.new(180, 180)
	wake.Acceleration = Vector3.new(0, 6, 0)
	wake.RotSpeed = NumberRange.new(-200, 200)
	wake.Rotation = NumberRange.new(0, 360)
	wake.Parent = ball

	local embers = Instance.new("ParticleEmitter")
	embers.Texture = SPARK
	embers.Color = ColorSequence.new(HOT, FLAME)
	embers.LightEmission = 1
	embers.LightInfluence = 0
	embers.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.45 * scale), NumberSequenceKeypoint.new(1, 0) })
	embers.Lifetime = NumberRange.new(0.5, 0.9)
	embers.Rate = 80
	embers.Speed = NumberRange.new(2, 6)
	embers.SpreadAngle = Vector2.new(180, 180)
	embers.Acceleration = Vector3.new(0, -14, 0)
	embers.Parent = ball

	local smoke = Instance.new("ParticleEmitter")
	smoke.Texture = SMOKE
	smoke.Color = ColorSequence.new(Color3.fromRGB(60, 44, 36), Color3.fromRGB(14, 10, 8))
	smoke.LightInfluence = 0.4
	smoke.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1 * scale),
		NumberSequenceKeypoint.new(1, 2.6 * scale),
	})
	-- Thin: seen from above, a thick wake of smoke hides the ball it trails.
	smoke.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.75),
		NumberSequenceKeypoint.new(1, 1),
	})
	smoke.Lifetime = NumberRange.new(0.6, 0.9)
	smoke.Rate = 18
	smoke.Speed = NumberRange.new(0.5, 1.5)
	smoke.SpreadAngle = Vector2.new(180, 180)
	smoke.Acceleration = Vector3.new(0, 3, 0)
	smoke.Rotation = NumberRange.new(0, 360)
	smoke.RotSpeed = NumberRange.new(-40, 40)
	smoke.Parent = ball

	local a0 = Instance.new("Attachment")
	a0.Position = Vector3.new(0, 0.55 * scale, 0)
	a0.Parent = ball
	local a1 = Instance.new("Attachment")
	a1.Position = Vector3.new(0, -0.55 * scale, 0)
	a1.Parent = ball
	local streak = Instance.new("Trail")
	streak.Attachment0, streak.Attachment1 = a0, a1
	streak.Lifetime = 0.22
	streak.Color = ColorSequence.new(HOT, FLAME)
	streak.Transparency = NumberSequence.new(0.2, 1)
	streak.LightEmission = 1
	streak.FaceCamera = true
	streak.Parent = ball

	local light = Instance.new("PointLight")
	light.Color = FLAME
	light.Range = 6 * scale
	light.Brightness = 1.5
	light.Parent = ball
	return ball
end

-- What FireEffects.summon calls the fire up round: his root part, the blade it trails from, and, asked every frame,
-- the ground under him, his blade's tip and whether his motion still plays.
export type Summoner = {
	root: BasePart,
	blade: BasePart?,
	ground: () -> Vector3,
	tip: () -> Vector3,
	going: () -> boolean,
}

-- How long the summoned fire's balls take to rise out of the ring, and how long the whole dies down after.
local SUMMON_RISE = 0.35
local SUMMON_FADE = 0.7

-- The summoned fire's colours, deeper than the blast's (as the dash's).
local function deep(): ColorSequence
	return ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 170, 60)),
		ColorSequenceKeypoint.new(0.4, FLAME),
		ColorSequenceKeypoint.new(1, EMBER),
	})
end

-- A flame emitter of `parent`'s, for the summoned fire: its flames `size` studs across, spread every way, burning
-- `rate` a second, or none till it is told. Deeper than the blast's flames and glowing less, as the dash's: many
-- close together, burning for seconds, glare white on light ground.
local function burning(parent: Instance, size: number, rate: number, lifetime: number): ParticleEmitter
	local fire = Instance.new("ParticleEmitter")
	fire.Texture = FIRE
	fire.Color = deep()
	fire.LightEmission = 0.55
	fire.LightInfluence = 0
	fire.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, size),
		NumberSequenceKeypoint.new(0.35, size * 1.3),
		NumberSequenceKeypoint.new(1, 0),
	})
	fire.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(1, 1) })
	fire.Lifetime = NumberRange.new(lifetime * 0.7, lifetime)
	fire.Rate = rate
	fire.Speed = NumberRange.new(0.5, 2)
	fire.SpreadAngle = Vector2.new(180, 180)
	fire.Acceleration = Vector3.new(0, 5, 0)
	fire.RotSpeed = NumberRange.new(-220, 220)
	fire.Rotation = NumberRange.new(0, 360)
	fire.Parent = parent
	return fire
end

-- A fiery ribbon between two attachments `half` studs either way along `axis` of `part`.
local function ribbon(part: BasePart, axis: Vector3, half: number, lifetime: number): Trail
	local a0 = Instance.new("Attachment")
	a0.Position = axis * half
	a0.Parent = part
	local a1 = Instance.new("Attachment")
	a1.Position = -axis * half
	a1.Parent = part
	local trail = Instance.new("Trail")
	trail.Attachment0, trail.Attachment1 = a0, a1
	trail.Lifetime = lifetime
	trail.Color = deep()
	trail.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.2),
		NumberSequenceKeypoint.new(0.5, 0.6),
		NumberSequenceKeypoint.new(1, 1),
	})
	trail.LightEmission = 0.6
	trail.LightInfluence = 0
	trail.FaceCamera = false
	trail.Parent = part
	return trail
end

-- The fire a Throw's `Summon` (Mortael's R, owner 2026-12-02) calls up as he whirls his scythe and spins, and
-- gathers on it as he raises it, `release` seconds from the cast, when his fireball takes over (fireball). From
-- `From` seconds from the cast (as all its times) a ring of fire wakes on the ground round him, `Radius` studs, flames licking up
-- its edge, embers rising and its glow growing, and his blade trails fire as it whirls; from `Circle`, as he
-- starts to spin, `Flames` balls of fire rise out of the ring and circle him at `Height`, as he spins (`Turns` times
-- round by `Gather`, ever faster, drawing in and growing); from `Gather` they spiral up into his blade's tip, where a
-- ball of fire swells till he lets it go, and the ring flares up and dies down. Cut short, all of it dies down.
function FireEffects.summon(summon: any, release: number, scale: number, on: Summoner)
	local started = os.clock()
	local radius = summon.Radius
	local parts: { BasePart } = {}
	local emitters: { ParticleEmitter } = {}
	local trails: { Trail } = {}

	local ground = on.ground()
	local ring, ringLabel = decal(ground, Assets.IndicatorRing, FLAME, 1, 2)
	local glow, glowLabel = decal(ground + Vector3.new(0, 0.02, 0), Assets.IndicatorDisc, FLAME, 1, 2)
	table.insert(parts, ring)
	table.insert(parts, glow)

	-- Flames licking up round the ring's edge, and embers rising out of it, both burning hotter as he calls them.
	local edge = holder(ground + Vector3.new(0, 0.5, 0), Vector3.new(radius * 2, 0.5, radius * 2))
	table.insert(parts, edge)
	local wall = burning(edge, 1.6, 0, 0.6)
	wall.LightEmission = 0.7
	wall.Speed = NumberRange.new(4, 9)
	wall.SpreadAngle = Vector2.new(8, 8)
	wall.EmissionDirection = Enum.NormalId.Top
	wall.Acceleration = Vector3.new(0, 9, 0)
	wall.Shape = Enum.ParticleEmitterShape.Cylinder
	wall.ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface
	local rising = Instance.new("ParticleEmitter")
	rising.Texture = SPARK
	rising.Color = ColorSequence.new(HOT, FLAME)
	rising.LightEmission = 1
	rising.LightInfluence = 0
	rising.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.4), NumberSequenceKeypoint.new(1, 0) })
	rising.Lifetime = NumberRange.new(0.8, 1.4)
	rising.Rate = 0
	rising.Speed = NumberRange.new(2, 6)
	rising.SpreadAngle = Vector2.new(25, 25)
	rising.EmissionDirection = Enum.NormalId.Top
	rising.Acceleration = Vector3.new(0, 4, 0)
	rising.Shape = Enum.ParticleEmitterShape.Cylinder
	rising.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	rising.Parent = edge
	table.insert(emitters, wall)
	table.insert(emitters, rising)
	local light = Instance.new("PointLight")
	light.Color = FLAME
	light.Range = radius * 2
	light.Brightness = 0
	light.Parent = edge

	-- His blade trailing fire as it whirls: a ribbon along its length, and flames shed off it.
	local blade = on.blade
	local bladeTrail: Trail?, bladeFire: ParticleEmitter? = nil, nil
	if blade then
		local size = blade.Size
		local axis = if size.X >= size.Y and size.X >= size.Z
			then Vector3.xAxis
			elseif size.Y >= size.Z then Vector3.yAxis
			else Vector3.zAxis
		bladeTrail = ribbon(blade, axis, math.max(size.X, size.Y, size.Z) * 0.45, 0.32)
		bladeFire = burning(blade, 1.2, 0, 0.4)
		table.insert(trails, bladeTrail :: Trail)
		table.insert(emitters, bladeFire :: ParticleEmitter)
	end

	-- The balls of fire circling him, each a glowing core in flames with a fiery tail behind it, facing the camera as
	-- it is mostly seen from above, where a tail standing up is a thin line.
	local balls: { { part: BasePart, fire: ParticleEmitter, tail: ParticleEmitter, trail: Trail, from: number } } = {}
	for i = 1, summon.Flames do
		local part = holder(ground, Vector3.one * 0.8)
		part.Shape = Enum.PartType.Ball
		part.Material = Enum.Material.Neon
		part.Color = Color3.fromRGB(255, 130, 40)
		-- Hot and glowing as the fireball's, not deep: few and small, they do not glare.
		local fire = burning(part, 1.4, 0, 0.4)
		fire.Color = flames()
		fire.LightEmission = 0.9
		fire.LockedToPart = true
		fire.Speed = NumberRange.new(0.3, 1)
		local tail = burning(part, 1.1, 0, 0.5)
		tail.LightEmission = 0.75
		local trail = ribbon(part, Vector3.yAxis, 0.5, 0.35)
		trail.FaceCamera = true
		trail.Enabled = false
		table.insert(emitters, tail)
		table.insert(parts, part)
		table.insert(emitters, fire)
		table.insert(trails, trail)
		table.insert(
			balls,
			{ part = part, fire = fire, tail = tail, trail = trail, from = 2 * math.pi * (i - 1) / summon.Flames }
		)
	end

	-- The ball of fire swelling on his blade's tip till it is the fireball he lets go, `scale` times its usual size
	-- (fireball): a white-hot core in hot flames. Deep flames as big as these, packed this close, are a dark red cloud.
	local swell = holder(on.tip(), Vector3.one * 0.3)
	swell.Shape = Enum.PartType.Ball
	swell.Material = Enum.Material.Neon
	swell.Color = HOT
	local swellFire = burning(swell, 1.5, 0, 0.3)
	swellFire.Color = flames()
	swellFire.LightEmission = 1
	swellFire.LockedToPart = true
	swellFire.Speed = NumberRange.new(0.3, 1)
	local swellLight = Instance.new("PointLight")
	swellLight.Color = FLAME
	swellLight.Range = 0
	swellLight.Brightness = 1.5
	swellLight.Parent = swell
	table.insert(parts, swell)
	table.insert(emitters, swellFire)

	local circling = summon.Gather - summon.Circle
	-- Round him `Turns` times over `circling` seconds, speeding up: the angle at `u` of the way, and the speed it ends at.
	local function around(u: number): number
		return summon.Turns * 2 * math.pi * (0.35 * u + 0.65 * u * u)
	end
	local fastest = summon.Turns * 2 * math.pi * 1.65 / circling

	local ended = false
	local connection: RBXScriptConnection
	local function finish(flare: boolean)
		if ended then
			return
		end
		ended = true
		connection:Disconnect()
		if flare then
			wall:Emit(70)
			rising:Emit(60)
			local burst = burning(swell, 1.8, 0, 0.3)
			burst.Color = flames()
			burst.LightEmission = 1
			burst.Speed = NumberRange.new(4, 10)
			burst:Emit(18)
			table.insert(emitters, burst)
		end
		for _, e in emitters do
			e.Enabled = false
		end
		for _, t in trails do
			t.Enabled = false
		end
		for _, b in balls do
			b.part.Transparency = 1
		end
		swell.Transparency = 1
		local fade = TweenInfo.new(if flare then SUMMON_FADE else 0.25)
		TweenService:Create(ringLabel, fade, { ImageTransparency = 1 }):Play()
		TweenService:Create(glowLabel, fade, { ImageTransparency = 1 }):Play()
		TweenService:Create(light, fade, { Brightness = 0 }):Play()
		TweenService:Create(swellLight, fade, { Brightness = 0 }):Play()
		task.delay(SUMMON_FADE + 1, function()
			for _, part in parts do
				part:Destroy()
			end
			if bladeTrail and bladeFire then
				for _, d in { bladeTrail.Attachment0, bladeTrail.Attachment1, bladeTrail, bladeFire } :: { Instance? } do
					if d then
						d:Destroy()
					end
				end
			end
		end)
	end

	connection = RunService.RenderStepped:Connect(function()
		local t = os.clock() - started
		if t >= release then
			finish(true)
			return
		end
		if not on.going() then
			finish(false)
			return
		end
		local feet = on.ground()
		local centre = Vector3.new(on.root.Position.X, feet.Y, on.root.Position.Z)

		-- The ring wakes from From, spreading out to its Radius, and burns hotter till he lets go.
		local awake = math.clamp((t - summon.From) / 0.6, 0, 1)
		local heat = math.clamp((t - summon.From) / (release - summon.From), 0, 1)
		local across = radius * 2 * (0.3 + 0.7 * (1 - (1 - awake) ^ 3))
		ring.CFrame = CFrame.new(centre + Vector3.new(0, 0.15, 0))
		ring.Size = Vector3.new(across, 0.05, across)
		glow.CFrame = CFrame.new(centre + Vector3.new(0, 0.17, 0))
		glow.Size = Vector3.new(across * 0.95, 0.05, across * 0.95)
		ringLabel.ImageTransparency = 1 - awake * (0.45 + 0.4 * heat)
		glowLabel.ImageTransparency = 1 - awake * (0.1 + 0.2 * heat)
		edge.CFrame = CFrame.new(centre + Vector3.new(0, 0.5, 0))
		edge.Size = Vector3.new(across, 0.5, across)
		wall.Rate = if awake > 0 then 40 + 110 * heat else 0
		rising.Rate = if awake > 0 then 15 + 45 * heat else 0
		light.Brightness = awake * (0.3 + 0.9 * heat)
		if bladeTrail and bladeFire then
			bladeTrail.Enabled = t >= summon.From
			bladeFire.Rate = if t >= summon.From then 30 + 50 * heat else 0
		end

		-- The balls of fire: rising out of the ring from Circle, circling him as he spins, then into his blade's tip.
		local tip = on.tip()
		for _, b in balls do
			if t < summon.Circle then
				continue
			end
			local spin, distance, height, grow
			if t < summon.Gather then
				local u = (t - summon.Circle) / circling
				spin = b.from + around(u)
				distance = radius * (0.95 - 0.2 * u)
				local up = math.min((t - summon.Circle) / SUMMON_RISE, 1)
				height = summon.Height * (1 - (1 - up) ^ 2) + 0.25 * math.sin(t * 7 + b.from)
				grow = 0.6 + 0.6 * u
			else
				spin = b.from + around(1) + fastest * (t - summon.Gather)
				distance = radius * 0.75
				height = summon.Height
				grow = 1.2
			end
			local onRing = centre + Vector3.new(-math.sin(spin) * distance, height, -math.cos(spin) * distance)
			local position = onRing
			if t >= summon.Gather then
				local v = math.clamp((t - summon.Gather) / (release - summon.Gather), 0, 1)
				position = onRing:Lerp(tip, v * v * (3 - 2 * v))
				grow = 1.2 * (1 - 0.6 * v)
			end
			b.part.CFrame = CFrame.new(position)
			b.part.Size = Vector3.one * 0.5 * grow
			b.part.Transparency = 0
			b.trail.Enabled = true
			b.fire.Rate = 60
			b.fire.Size = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1.8 * grow),
				NumberSequenceKeypoint.new(0.35, 2.3 * grow),
				NumberSequenceKeypoint.new(1, 0),
			})
			b.tail.Rate = 45
		end

		-- The ball on his blade's tip swells as they come into it.
		swell.CFrame = CFrame.new(tip)
		if t >= summon.Gather then
			local v = math.clamp((t - summon.Gather) / (release - summon.Gather), 0, 1)
			swell.Size = Vector3.one * math.max(0.3, 1.3 * scale * v)
			swell.Transparency = 0
			swellFire.Rate = 50 + 40 * v
			swellFire.Size = NumberSequence.new({
				NumberSequenceKeypoint.new(0, (0.8 + 1.4 * v) * scale),
				NumberSequenceKeypoint.new(0.4, (1 + 1.8 * v) * scale),
				NumberSequenceKeypoint.new(1, 0.3 * scale),
			})
			swellLight.Range = 4 + 8 * v
		end
	end)
end

return FireEffects
