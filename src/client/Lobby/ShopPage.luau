-- The heroes' shop (design 12, Shared.HeroShop): on the left the Featured hero large, with how long until the next and
-- his price; on the right the Daily heroes in a row of tall cards, with how long until they change, and under them the
-- gem packs (Config.Gems), each its heap of gems, its tag and its price in Robux. Heroes are bought for gems; one the
-- player owns stays, marked owned. Without heroes for sale the places say that new heroes are coming. A pack's
-- purchase is Roblox's prompt; the gems come from the server (GemService), with a notice when they arrive.

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Assets = require(ReplicatedStorage.Shared.Assets)
local Config = require(ReplicatedStorage.Shared.Config)
local HeroPreview = require(script.Parent.Parent.HeroPreview)
local HeroShop = require(ReplicatedStorage.Shared.HeroShop)
local Profile = require(ReplicatedStorage.Shared.Profile)
local ProfileClient = require(script.Parent.Parent.ProfileClient)
local UiSound = require(script.Parent.Parent.UiSound)
local UiStyle = require(script.Parent.Parent.UiStyle)
local Widgets = require(script.Parent.Parent.Widgets)
local HeroesPage = require(script.Parent.HeroesPage)

local ShopPage = {}

local C = UiStyle.Colors
local GREEN = Widgets.Kinds.Green
-- The right side's two panels: the daily heroes' height, then the gap to the gems' panel under it.
local DAILY_H = 452
local GAP = 18
local CARD_GAP = 16

local function now(): number
	return math.floor(Workspace:GetServerTimeNow())
end

-- A small dark pill with a clock's lettering (the time left).
local function timer(parent: Instance, size: UDim2, position: UDim2, anchor: Vector2?): TextLabel
	local pill = Widgets.dark(parent, size, position, anchor, size.Y.Offset // 2)
	local text = Widgets.label(pill, "", math.floor(size.Y.Offset * 0.5), C.Cream)
	return text
end

-- A panel's title on the left of its strip, with an icon before it when given.
local function title(inner: Frame, value: string, icon: string?)
	local text = inner:FindFirstChild("Title", true) :: TextLabel
	text.Text = value
	text.TextXAlignment = Enum.TextXAlignment.Left
	text.Position = UDim2.fromOffset(if icon then 70 else 28, 0)
	if icon then
		local image = Instance.new("ImageLabel")
		image.BackgroundTransparency = 1
		image.Image = icon
		image.ScaleType = Enum.ScaleType.Fit
		image.Size = UDim2.fromOffset(40, 40)
		image.Position = UDim2.new(0, 22, 0.5, 0)
		image.AnchorPoint = Vector2.new(0, 0.5)
		image.Parent = text.Parent
	end
end

-- Lays `parent`'s places (`place`) in a row, CARD_GAP apart.
local function row(parent: Instance)
	local layout = Widgets.list(parent, "Horizontal", CARD_GAP)
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
end

-- One of `count` places side by side in a `row`.
local function place(parent: Instance, count: number, order: number): Frame
	local f = UiStyle.frame(parent, UDim2.new(1 / count, -CARD_GAP * (count - 1) / count, 1, 0))
	f.LayoutOrder = order
	f.BackgroundTransparency = 1
	return f
end

-- A dark fade from clear to `alpha` dark over `parent`, from `from` (a share of its height) to its foot.
local function shade(parent: Instance, from: number, alpha: number): Frame
	local f = UiStyle.frame(parent, UDim2.fromScale(1, 1))
	f.BackgroundColor3 = Color3.fromRGB(14, 8, 4)
	f.ZIndex = 2
	UiStyle.corner(f, 8)
	local g = Instance.new("UIGradient")
	g.Rotation = 90
	g.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(from, 1),
		NumberSequenceKeypoint.new(1, 1 - alpha),
	})
	g.Parent = f
	return f
end

-- An empty place: a dark silhouette with a question mark and `text` under it.
local function empty(parent: Instance, text: string, big: boolean)
	local holder = UiStyle.frame(parent, UDim2.fromScale(1, 1))
	UiStyle.corner(holder, 10)
	UiStyle.gradient(holder, Color3.fromRGB(70, 58, 50), Color3.fromRGB(30, 24, 22))
	UiStyle.stroke(holder, C.Edge, 3)
	local mark = Widgets.label(holder, "?", if big then 260 else 130, Color3.fromRGB(116, 100, 88))
	mark.Size = UDim2.fromScale(1, 0.75)
	local note = Widgets.label(holder, text, if big then 40 else 26, C.Cream, nil, C.Edge)
	note.Size = UDim2.new(1, -20, 0.25, 0)
	note.Position = UDim2.new(0, 10, 0.72, 0)
	note.TextWrapped = true
end

-- Gives every lettering under `root` an edge and lifts it over the button's shine.
local function inked(root: Instance, textSize: number)
	for _, d in root:GetDescendants() do
		if d:IsA("TextLabel") or d:IsA("ImageLabel") then
			d.ZIndex = 3
		end
		if d:IsA("TextLabel") then
			local edge = Instance.new("UIStroke")
			edge.Color = C.Edge
			edge.Thickness = math.max(2, textSize / 12)
			edge.Parent = d
		end
	end
end

-- Raises `root` and everything in it `by` layers (the menu's layers are global), over a portrait's shade.
local function lift(root: GuiObject, by: number)
	root.ZIndex += by
	for _, d in root:GetDescendants() do
		if d:IsA("GuiObject") then
			d.ZIndex += by
		end
	end
end

-- A hero's card: the hover cue as a gem pack's (Widgets.feel) and his attacks' card (HeroPreview) under the mouse.
local function heroHover(card: GuiObject, hero: string)
	card.MouseEnter:Connect(function()
		UiSound.play("Hover", 0.6)
	end)
	HeroPreview.attach(card, hero)
end

function ShopPage.build(page: Frame, api: any)
	local middle = Widgets.middle(page, 820)
	-- Featured.
	local _, featuredInner, featuredBody =
		Widgets.panel(middle, UDim2.fromOffset(700, 820), UDim2.fromOffset(40, 0), nil, "", 38)
	title(featuredInner, "FEATURED")
	local featuredClock = timer(featuredInner, UDim2.fromOffset(270, 44), UDim2.new(1, -22, 0, 4), Vector2.new(1, 0))
	local featuredHolder = UiStyle.frame(featuredBody, UDim2.new(1, -28, 1, -14), UDim2.fromOffset(14, 0))
	featuredHolder.BackgroundTransparency = 1

	local side = UiStyle.frame(middle, UDim2.new(1, -820, 0, 820), UDim2.new(1, -40, 0, 0), Vector2.new(1, 0))
	side.BackgroundTransparency = 1

	-- Daily.
	local _, dailyInner, dailyBody =
		Widgets.panel(side, UDim2.new(1, 0, 0, DAILY_H), UDim2.fromOffset(0, 0), nil, "", 38)
	title(dailyInner, "DAILY HEROES")
	local dailyClock = timer(dailyInner, UDim2.fromOffset(360, 44), UDim2.new(1, -22, 0, 4), Vector2.new(1, 0))
	local dailyRow = UiStyle.frame(dailyBody, UDim2.new(1, -28, 1, -14), UDim2.fromOffset(14, 0))
	dailyRow.BackgroundTransparency = 1
	row(dailyRow)

	-- Gems.
	local _, gemsInner, gemsBody =
		Widgets.panel(side, UDim2.new(1, 0, 0, 820 - DAILY_H - GAP), UDim2.fromOffset(0, DAILY_H + GAP), nil, "", 38)
	gemsInner.Name = "Gems"
	title(gemsInner, "GEMS", Assets.HudGem)
	local gemsRow = UiStyle.frame(gemsBody, UDim2.new(1, -28, 1, -14), UDim2.fromOffset(14, 0))
	gemsRow.BackgroundTransparency = 1
	row(gemsRow)

	local offer = HeroShop.offer(now())

	local function buyButton(
		parent: Instance,
		hero: string,
		data: Profile.Data,
		size: UDim2,
		position: UDim2,
		anchor: Vector2,
		textSize: number
	)
		if Profile.owns(data, hero) then
			local b, text = Widgets.button(parent, "✓ OWNED", "Green", size, position, anchor, textSize)
			Widgets.enable(b, false, "Green")
			Widgets.paint(b, "Green")
			lift(b, 3)
			return b, text
		end
		local b, text = Widgets.button(parent, "", "Gold", size, position, anchor, textSize)
		text.Text = ""
		local price = Widgets.price(b, Config.Heroes[hero].Price or 0, textSize, C.Cream)
		price.ZIndex = 3
		inked(price, textSize)
		lift(b, 3)
		b.Activated:Connect(function()
			HeroesPage.buy(api, hero)
		end)
		return b, text
	end

	local function showFeatured(data: Profile.Data)
		for _, child in featuredHolder:GetChildren() do
			child:Destroy()
		end
		local hero = offer.featured
		if not hero then
			empty(featuredHolder, "NEW HEROES ARRIVE SOON", true)
			return
		end
		local settings = Config.Heroes[hero]
		local picture = Widgets.portrait(featuredHolder, hero, UDim2.fromScale(1, 1))
		heroHover(picture, hero)
		UiStyle.corner(picture, 10)
		UiStyle.stroke(picture, C.Edge, 3)
		shade(picture, 0.5, 0.75)
		local name = Widgets.label(picture, hero, 84, C.Cream, nil, C.Edge)
		name.Size = UDim2.new(1, 0, 0, 90)
		name.Position = UDim2.new(0, 0, 1, -270)
		name.ZIndex = 3
		local role = Widgets.label(
			picture,
			string.upper(settings.Role or ""),
			36,
			Widgets.roleColour(settings.Role),
			nil,
			C.Edge
		)
		role.Size = UDim2.new(1, 0, 0, 40)
		role.Position = UDim2.new(0, 0, 1, -184)
		role.ZIndex = 3
		buyButton(picture, hero, data, UDim2.new(1, -60, 0, 100), UDim2.new(0.5, 0, 1, -24), Vector2.new(0.5, 1), 48)
	end

	-- A daily hero: his portrait the whole card, his name and class over its foot, and his price under them.
	local function dailyCard(hero: string?, order: number, data: Profile.Data)
		local card = place(dailyRow, Config.HeroShop.Daily, order)
		if not hero then
			empty(card, "COMING SOON", false)
			return
		end
		local settings = Config.Heroes[hero]
		local frame = UiStyle.frame(card, UDim2.fromScale(1, 1))
		heroHover(frame, hero)
		UiStyle.corner(frame, 12)
		UiStyle.gradient(frame, C.Gold, C.GoldDark)
		UiStyle.stroke(frame, C.Edge, 2.5)
		local picture = Widgets.portrait(frame, hero, UDim2.new(1, -8, 1, -8), UDim2.fromOffset(4, 4))
		UiStyle.corner(picture, 9)
		shade(picture, 0.42, 0.85)
		local name = Widgets.label(picture, hero, 40, C.Cream, nil, C.Edge)
		name.Size = UDim2.new(1, -12, 0, 44)
		name.Position = UDim2.new(0, 6, 1, -150)
		name.ZIndex = 3
		name.TextScaled = true
		local fit = Instance.new("UITextSizeConstraint")
		fit.MaxTextSize = 40
		fit.Parent = name
		local role = Widgets.label(
			picture,
			string.upper(settings.Role or ""),
			24,
			Widgets.roleColour(settings.Role),
			nil,
			C.Edge
		)
		role.Size = UDim2.new(1, 0, 0, 28)
		role.Position = UDim2.new(0, 0, 1, -106)
		role.ZIndex = 3
		buyButton(picture, hero, data, UDim2.new(1, -20, 0, 62), UDim2.new(0.5, 0, 1, -10), Vector2.new(0.5, 1), 32)
	end

	-- What the player bought, until its gems are in his data.
	local waiting: number? = nil

	-- A gem pack: how many gems over its heap on a deep purple card, its tag hanging on the card's top edge, and its
	-- price in Robux on the button at its foot.
	local function packCard(pack: any, order: number)
		local card = place(gemsRow, #Config.Gems.Packs, order)
		local function buy()
			waiting = pack.Gems
			api.gemsFrom(card)
			MarketplaceService:PromptProductPurchase(Players.LocalPlayer, pack.Product)
		end
		local b = Instance.new("TextButton")
		b.AutoButtonColor = false
		b.Text = ""
		b.Size = UDim2.fromScale(1, 1)
		b.BackgroundColor3 = Color3.new(1, 1, 1)
		b.BorderSizePixel = 0
		b.Name = "Pack" .. order
		b.Parent = card
		UiStyle.corner(b, 12)
		UiStyle.gradient(b, C.Gold, C.GoldDark)
		UiStyle.stroke(b, C.Edge, 2.5)
		local back = UiStyle.frame(b, UDim2.new(1, -8, 1, -8), UDim2.fromOffset(4, 4))
		UiStyle.corner(back, 9)
		UiStyle.gradient(back, Color3.fromRGB(96, 52, 168), Color3.fromRGB(28, 12, 58))
		back.ClipsDescendants = true
		local heap = Instance.new("ImageLabel")
		heap.BackgroundTransparency = 1
		heap.Image = pack.Image
		heap.ScaleType = Enum.ScaleType.Fit
		heap.Size = UDim2.new(1, -24, 1, -128)
		heap.Position = UDim2.new(0.5, 0, 0, 64)
		heap.AnchorPoint = Vector2.new(0.5, 0)
		heap.ZIndex = 2
		heap.Parent = back
		local count = Widgets.label(back, UiStyle.thousands(pack.Gems), 44, C.Cream, nil, C.Edge)
		count.Size = UDim2.new(1, 0, 0, 48)
		count.Position = UDim2.fromOffset(0, 18)
		count.ZIndex = 3
		local price =
			Widgets.button(back, "", "Green", UDim2.new(1, -16, 0, 50), UDim2.new(0.5, 0, 1, -8), Vector2.new(0.5, 1))
		local robux = Widgets.price(price, pack.Robux, 30, C.Cream, Assets.Robux)
		inked(robux, 30)
		for _, d in robux:GetDescendants() do
			if d:IsA("UIStroke") then
				d.Color = GREEN[3]
			end
		end
		lift(price, 2)
		price.Activated:Connect(buy)
		if pack.Tag then
			local best = order == #Config.Gems.Packs
			local kind = if best then GREEN else Widgets.Kinds.Gold
			local tag = UiStyle.frame(card, UDim2.new(0.62, 0, 0, 30), UDim2.new(0.5, 0, 0, -10), Vector2.new(0.5, 0))
			tag.ZIndex = 6
			UiStyle.corner(tag, 15)
			UiStyle.gradient(tag, kind[1], kind[2])
			UiStyle.stroke(tag, kind[3], 2.5)
			local text = Widgets.label(tag, pack.Tag, 20, C.Cream, nil, kind[3])
			text.ZIndex = 7
		end
		Widgets.feel(b)
		b.Activated:Connect(buy)
	end
	for i, pack in Config.Gems.Packs do
		packCard(pack, i)
	end
	MarketplaceService.PromptProductPurchaseFinished:Connect(function(_, _, bought)
		if not bought then
			waiting = nil
			api.gemsFrom(nil)
		end
	end)

	local gems = (ProfileClient.get() or {} :: any).Gems
	ProfileClient.watch(function(data)
		local had = gems
		gems = data.Gems or 0
		if waiting and had and gems > had then
			waiting = nil
			UiSound.play("Buy", 0.9)
			api.notice("+" .. UiStyle.thousands(gems - had) .. " gems!")
		end
	end)

	local function render()
		local data = ProfileClient.get()
		if not data then
			return
		end
		offer = HeroShop.offer(now())
		showFeatured(data)
		for _, child in dailyRow:GetChildren() do
			if child:IsA("GuiObject") then
				child:Destroy()
			end
		end
		for i = 1, Config.HeroShop.Daily do
			dailyCard(offer.daily[i], i, data)
		end
	end

	Widgets.every(featuredClock, 1, function()
		local t = now()
		featuredClock.Text = "NEW IN " .. Widgets.left(offer.featuredEnds - t)
		dailyClock.Text = "REFRESHES IN " .. Widgets.left(offer.dailyEnds - t)
		if t >= offer.dailyEnds then
			render()
		end
	end)
	ProfileClient.watch(render)
	return render
end

return ShopPage
