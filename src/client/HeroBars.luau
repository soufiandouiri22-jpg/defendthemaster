-- The bar over every other hero's head (design 05): his health in his team's colour on this screen (Side: allies blue,
-- enemies red), the only thing that tells the teams apart, with his level in the round knob at its left end. A hero's bar goes when he dies (the "Combatant" tag
-- goes with his life). A boost's carrier (his "Boost" attribute, BoostService) has his bar raised over the boost
-- that turns over his head (BoostView), and the beast's key's ("SerpentKey", KeyView) over the key. While the film mode
-- films his own play his own hero has one too (HeroBars.own).

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Boosts = require(ReplicatedStorage.Shared.Boosts)
local BoostView = require(script.Parent.BoostView)
local KeyView = require(script.Parent.KeyView)
local Side = require(script.Parent.Side)
local UiStyle = require(script.Parent.UiStyle)

local HeroBars = {}

local C = UiStyle.Colors
local WIDTH, HEIGHT, KNOB = 132, 16, 28
-- The name over the bar (owner, 2026-11-02: friend and foe, so you see whom you kill); a bot goes by his hero, as on
-- the scoreboard.
local NAME = 18
-- The bar floats this many studs over the hero's root; while he carries a boost, `BOOSTED` over the top of the boost
-- (counted from the top of his head).
local OVER, BOOSTED = 4.4, 4.2
-- Only the heroes near enough to matter show their bars: further ones would crowd the screen. Through a sniper's scope
-- (Scope) every hero in sight shows his, so the shooter sees whose side the far ones are on (owner, 2026-11-04).
local NEAR, SCOPED = 75, 1000

local bars: { [Model]: BillboardGui } = {}
local reach = NEAR
-- Whether his own hero shows a bar too (HeroBars.own).
local mine = false

local function others(model: Instance): boolean
	return model ~= Players.LocalPlayer.Character or mine
end

local function levelOf(model: Model): number
	local owner = Players:GetPlayerFromCharacter(model)
	return (if owner then owner:GetAttribute("Level") else model:GetAttribute("Level")) or 1
end

local function build(model: Model)
	-- While the game loads, a hero's tag can arrive before its parts.
	local humanoid = model:WaitForChild("Humanoid", 10) :: Humanoid?
	local root = model:WaitForChild("HumanoidRootPart", 10) :: BasePart?
	if
		bars[model]
		or not humanoid
		or not root
		or not CollectionService:HasTag(model, "Combatant")
		or not others(model)
	then
		return
	end
	local team = Side.shown(model:GetAttribute("Team"))
	local colour = C[team]

	local gui = Instance.new("BillboardGui")
	gui.Name = "HeroBar"
	gui.Size = UDim2.fromOffset(WIDTH + KNOB / 2, KNOB + NAME)
	-- The bar stays where it was before the name came over it.
	gui.SizeOffset = Vector2.new(0, NAME / 2 / (KNOB + NAME))
	gui.LightInfluence = 0
	gui.MaxDistance = reach
	gui.Adornee = root

	local bar = UiStyle.bar(
		gui,
		UDim2.fromOffset(WIDTH, HEIGHT),
		UDim2.new(0, KNOB / 2, 1, -KNOB / 2),
		colour:Lerp(Color3.new(1, 1, 1), 0.2),
		colour:Lerp(C[team .. "Dark"], 0.4),
		Vector2.new(0, 0.5),
		nil,
		C.Trail
	);
	(bar.frame:FindFirstChildOfClass("UIStroke") :: UIStroke).Thickness = 2
	local knob = UiStyle.frame(gui, UDim2.fromOffset(KNOB, KNOB))
	knob.Position = UDim2.new(0, 0, 1, -KNOB)
	knob.BackgroundColor3 = colour
	knob.ZIndex = 2
	UiStyle.corner(knob, UDim.new(0.5, 0))
	UiStyle.gradient(knob, Color3.new(1, 1, 1), Color3.fromRGB(170, 170, 170))
	UiStyle.stroke(knob, C.Edge, 2)
	local level = UiStyle.text(knob, "1", 17, C.Cream, C.Edge)
	level.Size = UDim2.fromScale(1, 1)
	level.ZIndex = 3

	local owner = Players:GetPlayerFromCharacter(model)
	-- A bot's is its player's name (Shared.BotNames, BotService).
	local label = if owner then owner.DisplayName else model:GetAttribute("DisplayName") or model:GetAttribute("Hero")
	local name = UiStyle.text(gui, label or "", 16, C.Cream, C.Edge)
	name.Size = UDim2.new(1, 0, 0, NAME)
	name.TextTruncate = Enum.TextTruncate.AtEnd

	local function update()
		bar:set(if humanoid.MaxHealth > 0 then humanoid.Health / humanoid.MaxHealth else 0)
		level.Text = tostring(levelOf(model))
		local boost = if model:GetAttribute("Boost") == true then Boosts.current() else nil
		local key = model:GetAttribute("SerpentKey") == true
		local worn = (if boost then BoostView.wornTop(boost) else 0) + (if key then KeyView.wornTop() else 0)
		gui.StudsOffsetWorldSpace = Vector3.new(0, if boost or key then BOOSTED + worn else OVER, 0)
	end
	humanoid.HealthChanged:Connect(update)
	humanoid:GetPropertyChangedSignal("MaxHealth"):Connect(update)
	model:GetAttributeChangedSignal("Boost"):Connect(update)
	model:GetAttributeChangedSignal("SerpentKey"):Connect(update)
	if owner then
		owner:GetAttributeChangedSignal("Level"):Connect(update)
	else
		model:GetAttributeChangedSignal("Level"):Connect(update)
	end
	update()
	gui.Parent = model
	bars[model] = gui
end

local function add(instance: Instance)
	if instance:IsA("Model") and instance:GetAttribute("Hero") and others(instance) then
		task.spawn(build, instance)
	end
end

local function remove(instance: Instance)
	local gui = bars[instance :: Model]
	if gui then
		gui:Destroy()
		bars[instance :: Model] = nil
	end
end

-- Whether he looks through a sniper's scope now.
function HeroBars.scoped(on: boolean)
	reach = if on then SCOPED else NEAR
	for _, gui in bars do
		gui.MaxDistance = reach
	end
end

-- Whether his own hero shows a bar over his head as well, as the others' (the film mode filming his play, Film).
function HeroBars.own(on: boolean)
	mine = on
	local character = Players.LocalPlayer.Character
	if not character then
		return
	elseif on then
		add(character)
	else
		remove(character)
	end
end

function HeroBars.start()
	CollectionService:GetInstanceAddedSignal("Combatant"):Connect(add)
	CollectionService:GetInstanceRemovedSignal("Combatant"):Connect(remove)
	for _, instance in CollectionService:GetTagged("Combatant") do
		add(instance)
	end
end

return HeroBars
