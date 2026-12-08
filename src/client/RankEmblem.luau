-- A rank's emblem (Widgets.badge; Config.Ranked.Tiers' Crest), as League's: its layers on a square, the wings behind
-- the frame round their roots and the crown over it, and from RAYS reference pixels up the top tiers' sunburst behind
-- it. It stands still (owner, 2026-12-06: only moving when the rank is won), but for a living one (owner, 2026-12-08:
-- the Ranked page's own rank): its gem's light breathes, a light sweeps over it now and then, twinkles flash round the
-- gem, the wings sway a little and the sunburst turns, every motion a turn or a fade so it never steps from pixel to
-- pixel (the crown stays put: its float did), and only while it is on the screen. RankEmblem.ceremony plays the
-- promotion on one: it springs up, the wings unfold, the crown drops on, the gem lights up and a ring of light goes
-- out.
-- Like the single picture it replaced, the emblem is an ImageLabel: its ImageTransparency and ImageColor3 (PlayerCard
-- fades an unranked player's) go to its layers, and its "Tier" attribute changes the tier.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.Config)
local Ranks = require(ReplicatedStorage.Shared.Ranks)
local UiSound = require(script.Parent.UiSound)

local RankEmblem = {}

local LIGHT = Config.Ranked.CrestLight
local WHITE = Color3.new(1, 1, 1)
-- The sunburst: from what size it is drawn, its size against the emblem's and its transparency.
local RAYS, RAYS_SIZE, RAYS_SHOWN = 120, 1.3, 0.35
-- A living emblem: the wings' sway either way in degrees and its time; the gem's light, its size against the gem's,
-- its transparency in the middle of its breath, how far that goes and its time; a light sweeping over it every
-- SHINE_EVERY seconds for SHINE_TIME; the sunburst's turn in degrees a second; and TWINKLES twinkles, each flashing for
-- TWINKLE_TIME every TWINKLE_EVERY at a new place round the gem.
local SWAY, SWAY_TIME = 2.5, 3.4
local GLOW_SIZE, GLOW, GLOW_BREATH, GLOW_TIME = 1.6, 0.6, 0.22, 2.6
local SHINE_EVERY, SHINE_TIME = 5, 0.9
local RAYS_TURN = 7
local TWINKLES, TWINKLE_EVERY, TWINKLE_TIME, TWINKLE_SIZE = 2, 2.2, 0.7, 0.16
local GOLDEN = math.pi * (3 - math.sqrt(5))
-- The ceremony: the wings grow out from their roots behind the frame, from FOLDED of their size and turned FOLD
-- degrees in (a wide turn alone shows them as other shapes beside the frame, where a root sits low as Sunborn's);
-- how high the crown starts, how dark the frame stands till the gem lights up and when that happens, and the gem's
-- flash of light against the gem's size.
local FOLDED, FOLD = 0.2, 20
local DROP, DARK, LIGHT_UP = 0.3, Color3.fromRGB(70, 66, 74), 1.05
local FLASH = 3.5

type Emblem = {
	root: ImageLabel,
	crest: any,
	layers: { GuiObject },
	body: ImageLabel,
	wings: { ImageLabel }?,
	crown: ImageLabel?,
	rays: ImageLabel?,
	large: boolean,
	alive: boolean,
	glow: ImageLabel?,
	shine: ImageLabel?,
	sweep: UIGradient?,
	twinkles: { ImageLabel },
	busy: boolean,
	shown: boolean,
	checked: number,
}

local emblems: { [ImageLabel]: Emblem } = setmetatable({} :: any, { __mode = "k" })
local loop: RBXScriptConnection? = nil

local function tween(object: Instance, seconds: number, goal: { [string]: any }, style: Enum.EasingStyle?)
	local t = TweenService:Create(
		object,
		TweenInfo.new(seconds, style or Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		goal
	)
	t:Play()
	return t
end

local function layer(e: Emblem, name: string, image: string, size: number, x: number, y: number, z: number): ImageLabel
	local l = Instance.new("ImageLabel")
	l.Name = name
	l.BackgroundTransparency = 1
	l.Image = image
	l.AnchorPoint = Vector2.new(0.5, 0.5)
	l.Position = UDim2.fromScale(x, y)
	l.Size = UDim2.fromScale(size, size)
	l.ZIndex = e.root.ZIndex + z
	l:SetAttribute("Z", z)
	l.Parent = e.root
	table.insert(e.layers, l)
	return l
end

-- A layer that lives `seconds`, gone from the emblem's after.
local function passing(e: Emblem, l: ImageLabel, seconds: number)
	task.delay(seconds, function()
		local at = table.find(e.layers, l)
		if at then
			table.remove(e.layers, at)
		end
		l:Destroy()
	end)
end

-- Whether `gui` is drawn: it and everything round it visible, on a screen that is on.
local function onScreen(gui: GuiObject): boolean
	local at: Instance? = gui
	while at do
		if at:IsA("GuiObject") and not at.Visible then
			return false
		elseif at:IsA("LayerCollector") then
			return at.Enabled
		end
		at = at.Parent
	end
	return false
end

-- The parts in the root's transparency and colour; the light only on an emblem not faded.
local function dress(e: Emblem)
	local alpha, colour = e.root.ImageTransparency, e.root.ImageColor3
	for _, l in { e.body, e.crown, table.unpack(e.wings or {}) } do
		l.ImageTransparency = alpha
		l.ImageColor3 = colour
	end
	local lit = alpha == 0
	if e.rays then
		e.rays.Visible = lit
	end
	if e.glow then
		e.glow.Visible = lit
	end
	if e.shine then
		e.shine.Visible = false
	end
	for _, twinkle in e.twinkles do
		twinkle.Visible = false
	end
end

-- A living emblem at clock `t`.
local function live(e: Emblem, t: number)
	local crest = e.crest
	if e.wings then
		local sway = SWAY * math.sin(t * 2 * math.pi / SWAY_TIME)
		e.wings[1].Rotation = sway
		e.wings[2].Rotation = -sway
	end
	if e.glow then
		e.glow.ImageTransparency = GLOW + GLOW_BREATH * math.cos(t * 2 * math.pi / GLOW_TIME)
	end
	if e.rays then
		e.rays.Rotation = (t * RAYS_TURN) % 360
	end
	local shine, sweep = e.shine, e.sweep
	if shine and sweep then
		local p = (t % SHINE_EVERY) / SHINE_TIME
		shine.Visible = p < 1
		if p < 1 then
			sweep.Offset = Vector2.new(-1 + (1 - math.cos(p * math.pi)), 0)
		end
	end
	local gem = crest.Gem
	for i, twinkle in e.twinkles do
		local cycle = t / TWINKLE_EVERY + i / TWINKLES
		local n = math.floor(cycle)
		local p = (cycle - n) * TWINKLE_EVERY / TWINKLE_TIME
		twinkle.Visible = p < 1
		if p < 1 then
			local angle = n * GOLDEN + i * 2.1
			local reach = gem.Size * (0.5 + 0.3 * ((n * 0.618) % 1))
			twinkle.Position = UDim2.fromScale(gem.X + reach * math.cos(angle), gem.Y + reach * 0.9 * math.sin(angle))
			local grow = math.sin(p * math.pi)
			twinkle.Size = UDim2.fromScale(TWINKLE_SIZE * grow, TWINKLE_SIZE * grow)
			twinkle.Rotation = 45 * p
		end
	end
end

local function step()
	local now = os.clock()
	for root, e in emblems do
		if not e.alive then
			continue
		end
		if now >= e.checked then
			e.checked = now + 0.5
			e.shown = onScreen(root)
		end
		if e.shown and not e.busy and root.ImageTransparency == 0 then
			live(e, now)
		end
	end
end

-- The layers of the root's tier, the old ones gone.
local function build(e: Emblem, tier: number)
	for _, l in e.layers do
		l:Destroy()
	end
	table.clear(e.layers)
	table.clear(e.twinkles)
	e.wings, e.crown, e.rays, e.glow, e.shine, e.sweep = nil, nil, nil, nil, nil, nil
	local crest = Ranks.crest(tier)
	local images = crest.Images
	e.crest = crest
	if e.large and crest.Rays then
		local rays = layer(e, "Rays", LIGHT.Rays, RAYS_SIZE, 0.5, crest.Gem.Y, 0)
		rays.ImageColor3 = crest.Rays
		rays.ImageTransparency = RAYS_SHOWN
		e.rays = rays
	end
	if images.Wing then
		local w = crest.Wing
		e.wings = {
			layer(e, "WingRight", images.Wing, w.Size, w.X, w.Y, 1),
			layer(e, "WingLeft", images.WingLeft, w.Size, 1 - w.X, w.Y, 1),
		}
	end
	e.body = layer(e, "Body", images.Body, 1, 0.5, 0.5, 2)
	if e.alive then
		local gem = crest.Gem
		local glow = layer(e, "Glow", LIGHT.Glow, gem.Size * GLOW_SIZE, gem.X, gem.Y, 3)
		glow.ImageColor3 = crest.Light
		glow.ImageTransparency = GLOW
		e.glow = glow
	end
	if images.Crown then
		local c = crest.Crown
		e.crown = layer(e, "Crown", images.Crown, c.Size, c.X, c.Y, 4)
	end
	if e.alive then
		local shine = layer(e, "Sweep", images.Shine, 1, 0.5, 0.5, 5)
		local sweep = Instance.new("UIGradient")
		sweep.Rotation = 25
		sweep.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.4, 1),
			NumberSequenceKeypoint.new(0.5, 0.35),
			NumberSequenceKeypoint.new(0.6, 1),
			NumberSequenceKeypoint.new(1, 1),
		})
		sweep.Parent = shine
		e.shine, e.sweep = shine, sweep
		for i = 1, TWINKLES do
			local twinkle = layer(e, "Twinkle", LIGHT.Sparkle, 0, crest.Gem.X, crest.Gem.Y, 6)
			twinkle.ImageColor3 = crest.Light:Lerp(WHITE, 0.6)
			e.twinkles[i] = twinkle
		end
	end
	dress(e)
end

-- An emblem of `tier`, `size` reference pixels square; with `alive` it moves (RankEmblem's header).
function RankEmblem.new(
	parent: Instance,
	tier: number,
	size: number,
	position: UDim2?,
	anchor: Vector2?,
	alive: boolean?
): ImageLabel
	local root = Instance.new("ImageLabel")
	root.Name = "Badge"
	root.BackgroundTransparency = 1
	root.Size = UDim2.fromOffset(size, size)
	root.Position = position or UDim2.new()
	root.AnchorPoint = anchor or Vector2.zero
	local e: Emblem = {
		root = root,
		crest = nil,
		layers = {},
		body = nil :: any,
		large = size >= RAYS,
		alive = alive == true,
		twinkles = {},
		busy = false,
		shown = false,
		checked = 0,
	}
	emblems[root] = e
	build(e, tier)
	root.Parent = parent
	root:SetAttribute("Tier", tier)
	root:GetAttributeChangedSignal("Tier"):Connect(function()
		build(e, root:GetAttribute("Tier") :: number)
	end)
	root:GetPropertyChangedSignal("ImageTransparency"):Connect(function()
		dress(e)
	end)
	root:GetPropertyChangedSignal("ImageColor3"):Connect(function()
		dress(e)
	end)
	root:GetPropertyChangedSignal("ZIndex"):Connect(function()
		for _, l in e.layers do
			l.ZIndex = root.ZIndex + (l:GetAttribute("Z") :: number)
		end
	end)
	root.Destroying:Connect(function()
		emblems[root] = nil
	end)
	if e.alive and not loop then
		loop = RunService.Heartbeat:Connect(step)
	end
	return root
end

-- A ring of light going out from the gem.
local function ring(e: Emblem, delay: number, reach: number)
	task.delay(delay, function()
		local gem = e.crest.Gem
		local r = layer(e, "Ring", LIGHT.Ring, gem.Size, gem.X, gem.Y, 6)
		r.ImageColor3 = e.crest.Light:Lerp(WHITE, 0.4)
		tween(r, 0.7, { Size = UDim2.fromScale(reach, reach), ImageTransparency = 1 })
		passing(e, r, 0.75)
	end)
end

-- Plays the promotion on emblem `root` (RankEmblem.new), with `heard` its sounds at each step (UiSound's Promo
-- cues); returns how long it takes and when the gem lights up.
function RankEmblem.ceremony(root: ImageLabel, heard: boolean?): (number, number)
	local e = emblems[root]
	if not e then
		return 0, 0
	end
	local function sound(name: string, at: number)
		if heard then
			task.delay(at, UiSound.play, name)
		end
	end
	e.busy = true
	dress(e)
	if e.glow then
		e.glow.Visible = false
	end
	local crest = e.crest
	sound("PromoRise", 0)
	sound("PromoBlast", LIGHT_UP)
	local scale = root:FindFirstChildOfClass("UIScale") or Instance.new("UIScale")
	scale.Scale = 0.3
	scale.Parent = root
	tween(scale, 0.5, { Scale = 1 }, Enum.EasingStyle.Back)

	e.body.ImageTransparency = 1
	e.body.ImageColor3 = DARK
	tween(e.body, 0.25, { ImageTransparency = 0 })
	if e.rays then
		e.rays.ImageTransparency = 1
	end
	local wings = e.wings
	if wings then
		local full = wings[1].Size
		for i, wing in wings do
			local side = if i == 1 then -1 else 1
			wing.Size = UDim2.fromScale(full.X.Scale * FOLDED, full.Y.Scale * FOLDED)
			wing.Rotation = FOLD * side
			wing.ImageTransparency = 1
			wing.ImageColor3 = DARK
			task.delay(0.3, function()
				tween(wing, 0.15, { ImageTransparency = 0 })
				tween(wing, 0.6, { Size = full, Rotation = 0 }, Enum.EasingStyle.Back)
			end)
		end
	end
	local crown = e.crown
	if crown then
		local c = crest.Crown
		crown.Position = UDim2.fromScale(c.X, c.Y - DROP)
		crown.ImageTransparency = 1
		crown.ImageColor3 = DARK
		task.delay(0.75, function()
			tween(crown, 0.4, { Position = UDim2.fromScale(c.X, c.Y) }, Enum.EasingStyle.Back)
			tween(crown, 0.15, { ImageTransparency = 0 })
		end)
	end

	task.delay(LIGHT_UP, function()
		if not root.Parent then
			return
		end
		for _, l in { e.body, e.crown, table.unpack(e.wings or {}) } do
			tween(l, 0.35, { ImageColor3 = WHITE })
		end
		-- The emblem's outline in white, fading off it, and the gem's light going out from it and away.
		local shine = layer(e, "Shine", crest.Images.Shine, 1, 0.5, 0.5, 5)
		tween(shine, 0.6, { ImageTransparency = 1 })
		passing(e, shine, 0.65)
		local gem = crest.Gem
		local glow = layer(e, "Glow", LIGHT.Glow, gem.Size * FLASH, gem.X, gem.Y, 3)
		glow.ImageColor3 = crest.Light
		tween(glow, 1.1, { Size = UDim2.fromScale(gem.Size * 1.6, gem.Size * 1.6), ImageTransparency = 1 })
		passing(e, glow, 1.15)
		if e.rays then
			tween(e.rays, 0.8, { ImageTransparency = RAYS_SHOWN })
		end
		ring(e, 0, 1.7)
		ring(e, 0.15, 1.3)
	end)

	local length = LIGHT_UP + 0.9
	task.delay(length, function()
		e.busy = false
		dress(e)
	end)
	return length, LIGHT_UP
end

return RankEmblem
