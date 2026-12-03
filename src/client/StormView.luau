-- The storm the beast brings (Config.Lighting.Storm; owner, 2026-12-03, after a video of a boss in another game), by
-- Workspace.Beast's "Phase" (BeastService): from the moment the ground starts to tremble ("Rumble") the weather turns
-- over `In` seconds, in the order a real storm comes in: the fog thickens and the sky darkens to one overcast sheet
-- first (thick grey haze over the arena's own sky: a sky can only be swapped, and every swap showed), then the light
-- goes dark, cold and grey, then the rain sets in, heavier and heavier, with its sound; and the music crossfades to
-- the storm's own (Music.storm), a horror scream or a paranormal swell over it now and then. As it bursts out of the ground the
-- sky flashes; once the storm is full lightning flashes every `Flash.Every` seconds, now and then a bolt far off, its
-- thunder after it, close or rolling far. From its death ("Dead", or gone) it all goes back over `Out` seconds, the
-- rain first, the sky last, and the arena's own light is back exactly as it was. Only this client's view: the
-- server's light stays the preset's. One let loose by its key ("Released") brings no storm (owner, 2026-12-03).
--
-- The rain is buildthomas's Rain module (Lib/Rain, Docs/Third_Party.md; owner, 2026-12-03, after drops of our own
-- looked blurry and blocky): streaks round the camera, splashes where they land, none under a roof. Its own sound is
-- kept silent for ours.

local ContentProvider = game:GetService("ContentProvider")
local Debris = game:GetService("Debris")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local Workspace = game:GetService("Workspace")

local Assets = require(ReplicatedStorage.Shared.Assets)
local Config = require(ReplicatedStorage.Shared.Config)
local Music = require(script.Parent.Music)
local Preferences = require(script.Parent.Preferences)
local RainEffect = require(script.Parent.Rain)

local StormView = {}

local STORM = Config.Lighting.Storm
local FLASH = STORM.Flash
-- The storm's stages as shares of its way in (and out, backwards): the sky and fog over the first SKY of it, the
-- light from LIGHT[1] to LIGHT[2], the rain from RAIN on.
local SKY, LIGHT, RAIN = 0.7, { 0.1, 0.9 }, 0.35
-- The music's crossfade, as a share of the storm's way in, and of its way out.
local MUSIC_IN, MUSIC_OUT = 0.75, 0.8
-- The rain's colour, how much the light darkens it, and the way it falls (a little slanted in the wind).
local DROP = Color3.fromRGB(214, 222, 238)
local DROP_LIT = 0.4
local FALL = Vector3.new(0.12, -1, 0.06).Unit
-- Its cries over the music (Music.storm) now and then, by turns (owner, 2026-12-03): the scream, a little quieter
-- than the music, and the paranormal swell as loud as it at its loudest (the swell's top some 3 dB under the
-- scream's); each its sound, from where in it, how loud and how long it lasts. The seconds after the storm is full
-- before the first, the scream (just after its roar: the ground's rumble, its landing and its roar first, unmasked;
-- owner, 2026-12-03: it came late), then the seconds between one and the next.
local CRIES = {
	{ id = Assets.StormScream, from = Assets.StormScreamFrom, volume = 0.35, lasts = 20 },
	{ id = Assets.StormSwell, from = 0, volume = 0.5, lasts = 13 },
}
local CRY_FIRST, CRY_EVERY = 5, NumberRange.new(12, 18)
-- How loud the rain is at its full, and the thunder close by and far off.
local RAIN_VOLUME, NEAR_VOLUME, FAR_VOLUME = 0.75, 1.3, 1.8
-- A flash's flicker: each pulse's start (seconds), height and fall (the share left after a second is e^(-1/fall)).
local PULSES = { { 0, 1, 0.05 }, { 0.11, 0.55, 0.06 }, { 0.21, 0.9, 0.28 } }
local FLASH_LENGTH = 1.4
-- How many flashes in a hundred show a bolt far off and thunder close by, how far off the bolt is, how high it starts
-- and how wide its zigzag goes; the seconds before the thunder of a close one and of a far one.
local BOLT_CHANCE, BOLT_FAR, BOLT_HIGH, BOLT_JAG = 40, NumberRange.new(240, 330), 220, 22
local NEAR_DELAY, FAR_DELAY = NumberRange.new(0.2, 0.5), NumberRange.new(1.2, 2.6)
local BOLT = Color3.fromRGB(222, 232, 255)

type Saved = {
	lighting: { [string]: any },
	atmosphere: Atmosphere?,
	air: { [string]: any },
	sky: Sky?,
	sun: number,
	rays: SunRaysEffect?,
	rayIntensity: number,
}
type Flash = { at: number, strength: number, bolt: { BasePart } }
type Rain = {
	folder: Folder,
	sound: Sound,
	amount: number,
	floor: number,
	floorAt: number,
}

-- The arena's light's settings the storm changes, by the storm's names for them.
local LIGHT_KEYS = {
	Brightness = "Brightness",
	Ambient = "Ambient",
	OutdoorAmbient = "OutdoorAmbient",
	ColorShiftTop = "ColorShift_Top",
	EnvironmentDiffuseScale = "EnvironmentDiffuseScale",
	EnvironmentSpecularScale = "EnvironmentSpecularScale",
	ShadowSoftness = "ShadowSoftness",
	Exposure = "ExposureCompensation",
}

local rng = Random.new()
-- How far the storm is (0 clear, 1 full) and where it goes.
local level, want = 0, 0
local saved: Saved? = nil
local grade: ColorCorrectionEffect? = nil
local rain: Rain? = nil
local flashes: { Flash } = {}
local nextFlash = math.huge
local nextCry, cries = math.huge, 1
local current: Model? = nil

local function smooth(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end

local function stage(from: number, to: number): number
	return smooth((level - from) / (to - from))
end

local function mix(a: any, b: any, t: number): any
	if typeof(a) == "Color3" then
		return (a :: Color3):Lerp(b, t)
	end
	return a + (b - a) * t
end

local function save(): Saved
	local lighting = {}
	for _, property in LIGHT_KEYS do
		lighting[property] = (Lighting :: any)[property]
	end
	local atmosphere = Lighting:FindFirstChildOfClass("Atmosphere")
	local air = {}
	if atmosphere then
		for property in STORM.Atmosphere do
			air[property] = (atmosphere :: any)[property]
		end
	end
	local sky = Lighting:FindFirstChildOfClass("Sky")
	local rays = Lighting:FindFirstChildOfClass("SunRaysEffect")
	return {
		lighting = lighting,
		atmosphere = atmosphere,
		air = air,
		sky = sky,
		sun = if sky then sky.SunAngularSize else 0,
		rays = rays,
		rayIntensity = if rays then rays.Intensity else 0,
	}
end

local function makeRain(): Rain
	local folder = Instance.new("Folder")
	folder.Name = "Storm"
	folder.Parent = Workspace
	local sound = Instance.new("Sound")
	sound.Name = "Rain"
	sound.SoundId = Assets.Rain
	sound.Looped = true
	sound.Volume = 0
	sound.SoundGroup = Preferences.group("Effects")
	sound.Parent = SoundService
	sound:Play()
	RainEffect:SetColor(DROP)
	RainEffect:SetLightInfluence(DROP_LIT)
	RainEffect:SetDirection(FALL)
	RainEffect:SetVolume(0)
	RainEffect:SetIntensityRatio(0)
	RainEffect:Enable()
	return {
		folder = folder,
		sound = sound,
		amount = 0,
		floor = 0,
		floorAt = -math.huge,
	}
end

-- The floor under the camera, looked for now and then.
local function floorUnder(r: Rain, at: Vector3): number
	local now = os.clock()
	if now - r.floorAt < 0.25 then
		return r.floor
	end
	r.floorAt = now
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local skip: { Instance } = { r.folder }
	for _, name in { "Beast", "Effects" } do
		local found = Workspace:FindFirstChild(name)
		if found then
			table.insert(skip, found)
		end
	end
	local character = game:GetService("Players").LocalPlayer.Character
	if character then
		table.insert(skip, character)
	end
	params.FilterDescendantsInstances = skip
	local hit = Workspace:Raycast(at, Vector3.new(0, -200, 0), params)
	if hit then
		r.floor = hit.Position.Y
	end
	return r.floor
end

local function placeRain(r: Rain, amount: number)
	local camera = Workspace.CurrentCamera
	if camera then
		floorUnder(r, camera.CFrame.Position)
	end
	if math.abs(amount - r.amount) > 0.005 or (amount == 0) ~= (r.amount == 0) then
		r.amount = amount
		RainEffect:SetIntensityRatio(amount)
	end
	r.sound.Volume = RAIN_VOLUME * amount
end

-- How bright a flash is `t` seconds after it began.
local function flicker(t: number): number
	local most = 0
	for _, pulse in PULSES do
		local since = t - pulse[1]
		if since >= 0 then
			local rise = math.clamp(since / 0.02, 0, 1)
			most = math.max(most, pulse[2] * rise * math.exp(-since / pulse[3]))
		end
	end
	return most
end

local function cry()
	local one = CRIES[cries]
	cries = cries % #CRIES + 1
	local s = Instance.new("Sound")
	s.SoundId = one.id
	s.TimePosition = one.from
	s.Volume = one.volume
	s.SoundGroup = Preferences.group("Music")
	s.Parent = SoundService
	s:Play()
	Debris:AddItem(s, one.lasts)
end

local function thunder(close: boolean)
	local s = Instance.new("Sound")
	s.SoundId = if close then Assets.ThunderNear else Assets.ThunderFar
	s.TimePosition = if close then 0 else Assets.ThunderFarFrom
	s.Volume = if close then NEAR_VOLUME else FAR_VOLUME
	s.PlaybackSpeed = rng:NextNumber(0.88, 1.04)
	s.SoundGroup = Preferences.group("Effects")
	s.Parent = SoundService
	s:Play()
	Debris:AddItem(s, 14)
end

-- A bolt far off in front of the camera, from high in the clouds down to the horizon: a zigzag of neon with a fork.
local function bolt(): { BasePart }
	local camera = Workspace.CurrentCamera
	local r = rain
	if not camera or not r then
		return {}
	end
	local look = camera.CFrame.LookVector * Vector3.new(1, 0, 1)
	if look.Magnitude < 0.01 then
		look = Vector3.new(0, 0, -1)
	end
	local way = CFrame.Angles(0, math.rad(rng:NextNumber(-35, 35)), 0):VectorToWorldSpace(look.Unit)
	local ground = camera.CFrame.Position + way * rng:NextNumber(BOLT_FAR.Min, BOLT_FAR.Max)
	ground = Vector3.new(ground.X, r.floor - 10, ground.Z)
	local top = ground + Vector3.new(rng:NextNumber(-40, 40), BOLT_HIGH, rng:NextNumber(-40, 40))
	local parts: { BasePart } = {}
	local function line(from: Vector3, to: Vector3, steps: number, width: number, jag: number)
		local last = from
		for i = 1, steps do
			local along = from:Lerp(to, i / steps)
			local point = if i == steps
				then to
				else along + Vector3.new(
					rng:NextNumber(-jag, jag),
					rng:NextNumber(-jag, jag) * 0.3,
					rng:NextNumber(-jag, jag)
				)
			local p = Instance.new("Part")
			p.Anchored = true
			p.CanCollide = false
			p.CanQuery = false
			p.CanTouch = false
			p.CastShadow = false
			p.Material = Enum.Material.Neon
			p.Color = BOLT
			p.Transparency = 1
			p.Size = Vector3.new(width, width, (point - last).Magnitude + width)
			p.CFrame = CFrame.lookAt((last + point) / 2, point)
			p.Parent = r.folder
			table.insert(parts, p)
			last = point
		end
	end
	line(top, ground, 12, 2.2, BOLT_JAG)
	local fork = parts[rng:NextInteger(3, 6)].Position
	line(
		fork,
		fork + Vector3.new(rng:NextNumber(-60, 60), -rng:NextNumber(70, 110), rng:NextNumber(-60, 60)),
		6,
		1.2,
		12
	)
	return parts
end

local function flashNow(strength: number, withThunder: boolean)
	local big = withThunder and rng:NextInteger(1, 100) <= BOLT_CHANCE
	table.insert(flashes, { at = os.clock(), strength = strength, bolt = if big then bolt() else {} })
	if withThunder then
		local pause = if big then NEAR_DELAY else FAR_DELAY
		task.delay(rng:NextNumber(pause.Min, pause.Max), thunder, big)
	end
end

-- How bright the flashes are now, the bolts shown as bright as theirs and the finished ones cleared.
local function flashing(): number
	local now = os.clock()
	local most = 0
	for i = #flashes, 1, -1 do
		local f = flashes[i]
		local t = now - f.at
		if t > FLASH_LENGTH then
			for _, p in f.bolt do
				p:Destroy()
			end
			table.remove(flashes, i)
		else
			local bright = flicker(t) * f.strength
			most = math.max(most, bright)
			for _, p in f.bolt do
				p.Transparency = 1 - math.clamp(bright * 1.6, 0, 1)
			end
		end
	end
	return most
end

local function apply(s: Saved, flash: number)
	local sky, light, wet = stage(0, SKY), stage(LIGHT[1], LIGHT[2]), stage(RAIN, 1)
	for key, property in LIGHT_KEYS do
		(Lighting :: any)[property] = mix(s.lighting[property], (STORM :: any)[key], light)
	end
	Lighting.ExposureCompensation += FLASH.Exposure * flash
	Lighting.OutdoorAmbient = Lighting.OutdoorAmbient:Lerp(FLASH.Color, 0.35 * flash)
	local atmosphere = s.atmosphere
	if atmosphere then
		for property, value in STORM.Atmosphere do
			(atmosphere :: any)[property] = mix(s.air[property], value, sky)
		end
		atmosphere.Color = atmosphere.Color:Lerp(FLASH.Color, 0.75 * flash)
		atmosphere.Decay = atmosphere.Decay:Lerp(FLASH.Color, 0.5 * flash)
	end
	if s.sky then
		s.sky.SunAngularSize = mix(s.sun, 0, sky)
	end
	if s.rays then
		s.rays.Intensity = mix(s.rayIntensity, 0, sky)
	end
	local g = grade :: ColorCorrectionEffect
	g.Saturation = STORM.Grade.Saturation * light
	g.Contrast = STORM.Grade.Contrast * light
	g.Brightness = STORM.Grade.Brightness * light + FLASH.Brightness * flash
	g.TintColor = Color3.new(1, 1, 1):Lerp(STORM.Grade.Tint, light)
	if rain then
		placeRain(rain, wet)
	end
end

local function restore(s: Saved)
	for property, value in s.lighting do
		(Lighting :: any)[property] = value
	end
	if s.atmosphere then
		for property, value in s.air do
			(s.atmosphere :: any)[property] = value
		end
	end
	if s.rays then
		s.rays.Intensity = s.rayIntensity
	end
	if s.sky then
		s.sky.SunAngularSize = s.sun
	end
end

local function step(dt: number)
	local way = if want > level then dt / STORM.In else -dt / STORM.Out
	level = math.clamp(level + way, 0, 1)
	if want > 0 and level >= 0.98 and os.clock() >= nextFlash then
		flashNow(1, true)
		nextFlash = os.clock() + rng:NextNumber(FLASH.Every.Min, FLASH.Every.Max)
	end
	if want > 0 and os.clock() >= nextCry then
		cry()
		nextCry = os.clock() + rng:NextNumber(CRY_EVERY.Min, CRY_EVERY.Max)
	end
	local flash = flashing()
	if level > 0 or flash > 0 then
		if not saved then
			saved = save()
			local g = Instance.new("ColorCorrectionEffect")
			g.Name = "StormGrade"
			g.Parent = Lighting
			grade = g
			rain = makeRain()
		end
		apply(saved :: Saved, flash)
	elseif saved then
		restore(saved)
		saved = nil
		if grade then
			grade:Destroy()
			grade = nil
		end
		if rain then
			RainEffect:Disable()
			rain.folder:Destroy()
			rain.sound:Destroy()
			rain = nil
		end
	end
end

local function storm(on: boolean)
	local target = if on then 1 else 0
	if target == want then
		return
	end
	want = target
	if on then
		nextFlash = os.clock() + STORM.In + rng:NextNumber(FLASH.Every.Min, FLASH.Every.Max) * 0.5
		nextCry, cries = os.clock() + STORM.In + CRY_FIRST, 1
		Music.storm(true, STORM.In * MUSIC_IN)
	else
		nextFlash = math.huge
		nextCry = math.huge
		Music.storm(false, STORM.Out * MUSIC_OUT)
	end
end

local function watch(beast: Model)
	current = beast
	local function update()
		if current ~= beast then
			return
		end
		local phase = beast:GetAttribute("Phase")
		storm(phase ~= "Dead" and beast:IsDescendantOf(Workspace) and not beast:GetAttribute("Released"))
		-- The sky flashes as it bursts out of the ground.
		if phase == "Flying" and level > 0.4 then
			flashNow(0.8, false)
		end
	end
	beast:GetAttributeChangedSignal("Phase"):Connect(update)
	beast.AncestryChanged:Connect(update)
	update()
end

function StormView.start()
	local function found(child: Instance)
		if child.Name == "Beast" and child:IsA("Model") then
			watch(child)
		end
	end
	-- Its cries loaded ahead.
	task.spawn(function()
		local ahead = {}
		for _, one in CRIES do
			local s = Instance.new("Sound")
			s.SoundId = one.id
			table.insert(ahead, s)
		end
		ContentProvider:PreloadAsync(ahead)
	end)
	Workspace.ChildAdded:Connect(found)
	local existing = Workspace:FindFirstChild("Beast")
	if existing then
		found(existing)
	end
	RunService:BindToRenderStep("Storm", Enum.RenderPriority.Camera.Value + 1, step)
end

return StormView
