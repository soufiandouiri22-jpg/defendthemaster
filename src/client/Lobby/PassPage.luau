-- The season pass (design 13, Shared.Pass): on the left the season and when it ends, the player's pass level with its
-- XP, what the pass's own track holds and the one button that buys it for Robux (Config.Pass.Products.Premium, through
-- Roblox's prompt, what was bought coming from the server, GemService); in the middle seven levels at a time, each with
-- its free reward over the pass's one (claimed, ready to claim, or still to reach; the pass's ones locked until it is
-- bought; one not reached yet tapped to buy the levels up to it, Config.Pass.Skips), with arrows to page through the
-- thirty; on the right the last level's exclusive hero, or his silhouette until he is built. On screen the paid track
-- is "BATTLE PASS", never "premium" (owner, 2026-12-03).

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Assets = require(ReplicatedStorage.Shared.Assets)
local Config = require(ReplicatedStorage.Shared.Config)
local HeroPreview = require(script.Parent.Parent.HeroPreview)
local Pass = require(ReplicatedStorage.Shared.Pass)
local Profile = require(ReplicatedStorage.Shared.Profile)
local ProfileClient = require(script.Parent.Parent.ProfileClient)
local UiSound = require(script.Parent.Parent.UiSound)
local UiStyle = require(script.Parent.Parent.UiStyle)
local Widgets = require(script.Parent.Parent.Widgets)

local PassPage = {}

local C = UiStyle.Colors
local SHOWN = 7
local PURPLE = Widgets.Kinds.Purple
local REACHED = Color3.fromRGB(124, 214, 64)
-- The blocks' middle under the screen's: the middle of the room between the tab bar and the bottom.
local MIDDLE = Widgets.MenuBarBottom / 2
local PRODUCTS = Config.Pass.Products

local function now(): number
	return Workspace:GetServerTimeNow()
end

-- What a reward is in words, for the notice after claiming it (`owned`: whether he had its hero already).
local function describe(reward: Pass.Reward, owned: boolean): string
	local r = reward :: any
	if r.Hero then
		return if owned
			then "You own " .. r.Hero .. ": +" .. UiStyle.thousands(Config.Pass.HeroGems) .. " gems"
			else r.Hero .. " joins your heroes!"
	elseif r.Gems then
		return "+" .. UiStyle.thousands(r.Gems) .. " gems"
	elseif r.Boost then
		return "Double XP for " .. math.round(r.Boost / 60) .. " minutes"
	elseif r.Emote then
		return "New emote: " .. Config.Emotes.List[r.Emote].Name
	end
	return tostring(r.Hero)
end

-- `robux` with Robux's sign, in cream lettering edged dark, over a button's face.
local function robuxPrice(parent: Instance, robux: number, size: number)
	local price = Widgets.price(parent, robux, size, C.Cream, Assets.Robux)
	for _, d in price:GetDescendants() do
		if d:IsA("GuiObject") then
			d.ZIndex = 3
		end
		if d:IsA("TextLabel") then
			local edge = Instance.new("UIStroke")
			edge.Color = C.Edge
			edge.Thickness = 2.5
			edge.Parent = d
		end
	end
end

-- A purple button with `title` over a price of `robux` Robux.
local function priceButton(
	parent: Instance,
	title: string,
	robux: number,
	size: UDim2,
	position: UDim2,
	anchor: Vector2,
	titleSize: number
): TextButton
	local b = Widgets.button(parent, "", "Purple", size, position, anchor)
	local call = Widgets.label(b, title, titleSize, C.Cream, nil, C.Edge)
	call.Size = UDim2.new(1, -12, 0.55, 0)
	call.Position = UDim2.new(0, 6, 0.06, 0)
	call.ZIndex = 3
	local foot = UiStyle.frame(b, UDim2.fromScale(1, 0.34), UDim2.fromScale(0, 0.6))
	foot.BackgroundTransparency = 1
	robuxPrice(foot, robux, 32)
	return b
end

-- The season's card on the left. `buy` opens Roblox's prompt for a Developer Product.
local function seasonCard(page: Frame, buy: (product: number) -> ()): (data: Profile.Data) -> ()
	local _, inner =
		UiStyle.panel(page, UDim2.fromOffset(410, 740), UDim2.new(0, 40, 0.5, MIDDLE), Vector2.new(0, 0.5), 14, 5)
	local title = Widgets.label(inner, Pass.name((Pass.current(now()))), 50, C.Ink)
	title.Size = UDim2.new(1, 0, 0, 56)
	title.Position = UDim2.fromOffset(0, 22)
	local ends = Widgets.label(inner, "", 28, C.Ink)
	ends.Size = UDim2.new(1, 0, 0, 32)
	ends.Position = UDim2.fromOffset(0, 80)
	local rule = UiStyle.frame(inner, UDim2.new(1, -80, 0, 2), UDim2.fromOffset(40, 124))
	rule.BackgroundColor3 = C.GoldDark
	rule.BackgroundTransparency = 0.4

	-- The level on a shield of gold round dark brown.
	local shield = UiStyle.frame(inner, UDim2.fromOffset(230, 260), UDim2.new(0.5, 0, 0, 150), Vector2.new(0.5, 0))
	UiStyle.corner(shield, UDim.new(0.22, 0))
	UiStyle.gradient(shield, Color3.fromRGB(255, 214, 104), Color3.fromRGB(176, 108, 30))
	UiStyle.stroke(shield, C.Edge, 3)
	local face = UiStyle.frame(shield, UDim2.new(1, -28, 1, -28), UDim2.fromOffset(14, 14))
	UiStyle.corner(face, UDim.new(0.2, 0))
	UiStyle.gradient(face, Color3.fromRGB(92, 56, 28), Color3.fromRGB(40, 22, 10))
	local word = Widgets.label(face, "LEVEL", 38, C.Cream, nil, C.Edge)
	word.Size = UDim2.new(1, 0, 0, 44)
	word.Position = UDim2.fromOffset(0, 30)
	local number = Widgets.label(face, "1", 112, C.Xp, nil, C.Edge)
	number.Size = UDim2.new(1, 0, 0, 120)
	number.Position = UDim2.fromOffset(0, 78)

	local bar = UiStyle.bar(inner, UDim2.new(1, -70, 0, 44), UDim2.fromOffset(35, 440), C.Xp, C.XpDark)
	local xp = Widgets.label(bar.frame, "", 26, C.Cream, nil, C.Edge)
	xp.ZIndex = 3

	Widgets.every(ends, 30, function()
		local which, _, endsAt = Pass.current(now())
		title.Text = Pass.name(which)
		ends.Text = if endsAt then "ENDS IN " .. Pass.left(endsAt - now()) else "UNTIL THE LAUNCH"
	end)

	local function showLevel(data: Profile.Data)
		local level, into, need = Pass.level(data.Pass.Xp)
		number.Text = tostring(level)
		bar:set(if need > 0 then into / need else 1)
		xp.Text = if need > 0 then into .. " / " .. need .. " XP" else "MAX LEVEL"
	end

	if not Config.Pass.Premium then
		local premium, premiumText = Widgets.button(
			inner,
			"BATTLE PASS\nCOMING SOON",
			"Purple",
			UDim2.new(1, -60, 0, 150),
			UDim2.new(0.5, 0, 1, -30),
			Vector2.new(0.5, 1),
			38
		)
		premiumText.LineHeight = 1.1
		Widgets.enable(premium, false, "Purple")
		Widgets.paint(premium, "Purple")
		premium.Active = false
		Widgets.lock(premium, 40, UDim2.new(1, -14, 0, 12), Vector2.new(1, 0))
		return showLevel
	end

	-- What the pass's own track holds, under the bar; at the foot the one button that buys it, or a plate saying he
	-- has it.
	local heroes, emotes, gems = 0, 0, 0
	for level = 1, Config.Pass.Levels do
		local reward = Pass.premium(level) :: any
		if reward.Hero and Config.Heroes[reward.Hero] then
			heroes += 1
		elseif reward.Emote then
			emotes += 1
		elseif reward.Gems then
			gems += reward.Gems
		end
	end
	local perks = {}
	if heroes > 0 then
		table.insert(perks, heroes .. (if heroes == 1 then " EXCLUSIVE HERO" else " EXCLUSIVE HEROES"))
	end
	if emotes > 0 then
		table.insert(perks, emotes .. (if emotes == 1 then " EMOTE" else " EMOTES"))
	end
	table.insert(perks, UiStyle.thousands(gems) .. " GEMS")
	for i, perk in perks do
		local line = Widgets.label(inner, perk, 24, C.Ink)
		line.Size = UDim2.new(1, 0, 0, 28)
		line.Position = UDim2.fromOffset(0, 468 + i * 28)
	end

	local offer = PRODUCTS.Premium
	local passButton = priceButton(
		inner,
		"BUY BATTLE PASS",
		offer.Robux,
		UDim2.new(1, -60, 0, 108),
		UDim2.new(0.5, 0, 1, -24),
		Vector2.new(0.5, 1),
		36
	)
	passButton.Activated:Connect(function()
		if passButton.Active then
			buy(offer.Product)
		end
	end)
	local owned = Widgets.button(
		inner,
		"PASS OWNED ✓",
		"Purple",
		UDim2.new(1, -60, 0, 108),
		UDim2.new(0.5, 0, 1, -24),
		Vector2.new(0.5, 1),
		38
	)
	owned.Active = false

	return function(data: Profile.Data)
		showLevel(data)
		local has = data.Pass.Premium == true
		passButton.Visible = not has
		owned.Visible = has
	end
end

-- Gives `frame`'s fill (its UIGradient) the colours `top` to `bottom`.
local function recolour(frame: GuiObject, top: Color3, bottom: Color3)
	local fill = frame:FindFirstChildOfClass("UIGradient") :: UIGradient
	fill.Color = ColorSequence.new(top, bottom)
end

-- The last level's card on the right: the exclusive hero.
local function heroCard(page: Frame)
	local _, inner =
		UiStyle.panel(page, UDim2.fromOffset(260, 500), UDim2.new(1, -60, 0.5, MIDDLE), Vector2.new(1, 0.5), 14, 5)
	recolour(inner, PURPLE[1], PURPLE[2])
	local strip = Widgets.dark(inner, UDim2.new(1, -24, 0, 46), UDim2.new(0.5, 0, 0, 10), Vector2.new(0.5, 0), 8)
	Widgets.label(strip, "LEVEL " .. Config.Pass.Levels, 28, C.Cream)
	local picture = UiStyle.frame(inner, UDim2.new(1, -24, 0, 280), UDim2.fromOffset(12, 64))
	picture.BackgroundTransparency = 1
	picture.ClipsDescendants = true
	UiStyle.corner(picture, 8)
	local hero = (Pass.premium(Config.Pass.Levels) :: any).Hero
	local name, role
	if hero and Config.Heroes[hero] then
		Widgets.portrait(picture, hero, UDim2.fromScale(1, 1), nil, true)
		HeroPreview.attach(picture, hero)
		name, role = hero, string.upper(Config.Heroes[hero].Role or "")
	else
		local dark = UiStyle.frame(picture, UDim2.fromScale(1, 1))
		UiStyle.gradient(dark, Color3.fromRGB(46, 22, 72), Color3.fromRGB(14, 8, 22))
		Widgets.label(dark, "?", 180, Color3.fromRGB(120, 80, 170), nil, Color3.fromRGB(20, 10, 30))
		name, role = "???", "COMING SOON"
	end
	local nameText = Widgets.label(inner, name, 42, C.Cream, nil, C.Edge)
	nameText.Size = UDim2.new(1, 0, 0, 46)
	nameText.Position = UDim2.fromOffset(0, 270)
	nameText.ZIndex = 3
	local roleText = Widgets.label(inner, role, 26, C.Cream, nil, C.Edge)
	roleText.Size = UDim2.new(1, 0, 0, 30)
	roleText.Position = UDim2.fromOffset(0, 314)
	roleText.ZIndex = 3
	local ribbon = Widgets.dark(inner, UDim2.new(1, 10, 0, 48), UDim2.new(0.5, 0, 0, 360), Vector2.new(0.5, 0), 6)
	recolour(ribbon, Color3.fromRGB(255, 210, 100), Color3.fromRGB(196, 124, 34))
	Widgets.label(ribbon, "EXCLUSIVE HERO", 26, C.Ink)
	local never = Widgets.label(inner, "NEVER RETURNS", 24, C.Xp, nil, C.Edge)
	never.Size = UDim2.new(1, 0, 0, 30)
	never.Position = UDim2.fromOffset(0, 420)
end

function PassPage.build(page: Frame, api: any)
	-- While Roblox's prompt for a pass product is open or its purchase is on its way, what he had before it.
	local before: { premium: boolean, level: number }? = nil
	local function buy(product: number)
		local data = ProfileClient.get()
		if data then
			before = { premium = data.Pass.Premium == true, level = (Pass.level(data.Pass.Xp)) }
		end
		MarketplaceService:PromptProductPurchase(Players.LocalPlayer, product)
	end
	local showSeason = seasonCard(page, buy)
	heroCard(page)

	local track = UiStyle.frame(page, UDim2.new(1, -880, 0, 720), UDim2.new(0, 520, 0.5, MIDDLE), Vector2.new(0, 0.5))
	track.Name = "Track"
	track.BackgroundTransparency = 1

	-- The levels up to one not reached yet, opened by tapping its column (owner, 2026-12-03, as Fortnite did): a card
	-- under its number with the one button that buys them.
	local skipCard: Frame? = nil
	local function closeSkip()
		if skipCard then
			skipCard:Destroy()
			skipCard = nil
		end
	end
	local function openSkip(col: GuiObject, level: number, current: number)
		closeSkip()
		local count = level - current
		local offer = Pass.skip(count)
		if not offer then
			return
		end
		-- The page's own pixels: the screen's are the menu's UIScale times them.
		local scale = (api.gui:FindFirstChildOfClass("UIScale") :: UIScale).Scale
		local width = page.AbsoluteSize.X / scale
		local x = (col.AbsolutePosition.X + col.AbsoluteSize.X / 2 - page.AbsolutePosition.X) / scale
		local y = (col.AbsolutePosition.Y - page.AbsolutePosition.Y) / scale + 84
		local card, inner = UiStyle.panel(
			page,
			UDim2.fromOffset(340, 250),
			UDim2.fromOffset(math.clamp(x, 180, width - 180), y),
			Vector2.new(0.5, 0),
			14,
			5
		)
		card.Name = "Skip"
		skipCard = card
		local title = Widgets.label(inner, "REACH LEVEL " .. level, 32, C.Ink)
		title.Size = UDim2.new(1, -20, 0, 40)
		title.Position = UDim2.fromOffset(10, 16)
		local sub = Widgets.label(inner, "+" .. count .. (if count == 1 then " LEVEL" else " LEVELS"), 26, C.GoldDark)
		sub.Size = UDim2.new(1, 0, 0, 30)
		sub.Position = UDim2.fromOffset(0, 58)
		local skip = priceButton(
			inner,
			"BUY",
			offer.Robux,
			UDim2.new(1, -40, 0, 108),
			UDim2.new(0.5, 0, 1, -20),
			Vector2.new(0.5, 1),
			34
		)
		skip.Activated:Connect(function()
			if skip.Active then
				closeSkip()
				buy(offer.Product)
			end
		end)
		-- On the card's corner, clear of its title.
		local close = Widgets.button(
			card,
			"X",
			"Dark",
			UDim2.fromOffset(44, 44),
			UDim2.new(1, -4, 0, 4),
			Vector2.new(0.5, 0.5),
			24
		)
		close.Activated:Connect(closeSkip)
		card.ZIndex += 30
		for _, d in card:GetDescendants() do
			if d:IsA("GuiObject") then
				d.ZIndex += 30
			end
		end
	end
	local layout = Widgets.list(track, "Horizontal", 14)
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	local first = 1
	local placed = false

	local arrows = {}
	for _, side in { -1, 1 } do
		local arrow = Widgets.iconButton(
			page,
			Assets.MenuBack,
			60,
			if side < 0 then UDim2.new(0, 496, 0.5, MIDDLE) else UDim2.new(1, -336, 0.5, MIDDLE),
			Vector2.new(if side < 0 then 1 else 0, 0.5)
		)
		local icon = arrow:FindFirstChild("Icon") :: ImageLabel
		icon.Rotation = if side < 0 then 0 else 180
		arrows[side] = arrow
	end

	local function column(level: number, data: Profile.Data, current: number)
		local reached = level <= current
		local col = UiStyle.frame(track, UDim2.new(1 / SHOWN, -14, 1, 0))
		col.BackgroundTransparency = 1
		col.LayoutOrder = level

		-- The level's number on top, green once reached; the current level framed in gold.
		local head = Widgets.dark(col, UDim2.new(1, 0, 0, 74), nil, nil, 10)
		head.Name = "Head"
		local number = Widgets.label(head, tostring(level), 44, if reached then REACHED else C.Cream, nil, C.Edge)
		number.Name = "Level"
		if level == current then
			local edge = head:FindFirstChildOfClass("UIStroke") :: UIStroke
			edge.Color = C.Xp
			edge.Thickness = 4
		end

		-- One not reached yet is for sale: pointing at it turns its number into the price of getting there (a hint
		-- says so the first time, Hints), and tapping it opens the card that buys them.
		local skip = if reached then nil else Pass.skip(level - current)
		if skip then
			if level == current + 1 then
				col.Name = "Next"
			end
			local tag = UiStyle.frame(head, UDim2.fromScale(1, 1))
			tag.ZIndex = 2
			tag.Visible = false
			UiStyle.corner(tag, 10)
			UiStyle.gradient(tag, PURPLE[1], PURPLE[2])
			UiStyle.stroke(tag, PURPLE[3], 2.5)
			robuxPrice(tag, skip.Robux, 28)
			local hit = Instance.new("TextButton")
			hit.Text = ""
			hit.BackgroundTransparency = 1
			hit.AutoButtonColor = false
			hit.Size = UDim2.fromScale(1, 1)
			hit.ZIndex = 20
			hit.Parent = col
			Widgets.feel(hit)
			hit.MouseEnter:Connect(function()
				tag.Visible = true
			end)
			hit.MouseLeave:Connect(function()
				tag.Visible = false
			end)
			hit.Activated:Connect(function()
				openSkip(col, level, current)
			end)
		end

		-- A track's reward: claimed, ready to claim (a hero's portrait keeps its height, the claim button over its
		-- foot; anything else makes room for the button), or still to reach; the pass's one locked until it is bought.
		local function slot(trackName: string, y: number)
			local premium = trackName == "Premium"
			local open = not premium or data.Pass.Premium == true
			local claimed = (if premium then data.Pass.PremiumClaimed else data.Pass.Claimed)[tostring(level)] == true
			local reward = (if premium then Pass.premium(level) else Pass.free(level)) :: any
			local frame
			if premium then
				frame = UiStyle.frame(col, UDim2.new(1, 0, 0, 300), UDim2.fromOffset(0, y))
				UiStyle.corner(frame, 10)
				local dim = if open then 0 else 0.25
				UiStyle.gradient(
					frame,
					PURPLE[1]:Lerp(Color3.new(0, 0, 0), dim),
					PURPLE[2]:Lerp(Color3.new(0, 0, 0), dim + 0.15)
				)
				UiStyle.stroke(frame, PURPLE[3], 2.5)
			else
				frame = Widgets.dark(col, UDim2.new(1, 0, 0, 300), UDim2.fromOffset(0, y), nil, 10)
			end
			if level == current and open then
				local edge = frame:FindFirstChildOfClass("UIStroke") :: UIStroke
				edge.Color = C.Xp
				edge.Thickness = 4
			end
			local label = UiStyle.frame(frame, UDim2.new(1, -16, 0, 40), UDim2.fromOffset(8, 10))
			UiStyle.corner(label, 6)
			if premium then
				UiStyle.gradient(label, PURPLE[1], PURPLE[2])
				Widgets.label(label, "BATTLE PASS", 17, C.Cream, nil, C.Edge)
			else
				UiStyle.gradient(label, C.Cream, C.CreamDark)
				Widgets.label(label, "FREE", 26, C.Ink)
			end
			local claimable = open and reached and not claimed
			local portrait = reward.Hero ~= nil
			local box = UiStyle.frame(
				frame,
				UDim2.new(1, -16, 0, if claimable and not portrait then 172 else 220),
				UDim2.fromOffset(8, 62)
			)
			box.BackgroundTransparency = 1
			if claimed then
				local check = Widgets.label(box, "✓", 120, REACHED, nil, C.Edge)
				check.Size = UDim2.fromScale(1, 0.7)
				local text = Widgets.label(
					box,
					if reward.Gems then UiStyle.thousands(reward.Gems) else "CLAIMED",
					28,
					C.Cream,
					nil,
					C.Edge
				)
				text.Size = UDim2.fromScale(1, 0.24)
				text.Position = UDim2.fromScale(0, 0.68)
			elseif premium and reward.Hero == nil and level == Config.Pass.Levels then
				Widgets.label(box, "?", 110, Color3.fromRGB(170, 130, 220), nil, C.Edge)
			else
				Widgets.reward(box, if claimable then 44 else nil)(reward)
			end
			if portrait then
				HeroPreview.attach(box, reward.Hero)
			end
			if not open then
				Widgets.lock(frame, 30, UDim2.new(1, -8, 0, 56), Vector2.new(1, 0))
			end
			if not claimable then
				return
			end
			local claim = Widgets.button(
				frame,
				"CLAIM",
				"Green",
				UDim2.new(1, -16, 0, 50),
				UDim2.new(0.5, 0, 1, -8),
				Vector2.new(0.5, 1),
				26
			)
			Widgets.shimmer(claim)
			claim.Activated:Connect(function()
				if not claim.Active then
					return
				end
				claim.Active = false
				local hero = reward.Hero
				local owned = hero ~= nil and Profile.owns(data, hero)
				if reward.Gems or owned then
					api.gemsFrom(box)
				end
				local answer = api.ask("Claim", level, trackName)
				if answer.ok then
					UiSound.play("LevelUp", 0.6)
					api.notice(describe(reward, owned))
				else
					claim.Active = true
				end
			end)
		end
		slot("Free", 86)
		slot("Premium", 398)
	end

	local function render()
		local data = ProfileClient.get()
		if not data then
			return
		end
		showSeason(data)
		closeSkip()
		local current = (Pass.level(data.Pass.Xp))
		if before then
			if data.Pass.Premium and not before.premium then
				before = nil
				UiSound.play("Buy", 0.9)
				api.notice("Battle pass unlocked!")
			elseif current > before.level then
				local gained = current - before.level
				before = nil
				UiSound.play("Buy", 0.9)
				api.notice("+" .. gained .. (if gained == 1 then " level!" else " levels!"))
			end
		end
		if not placed then
			placed = true
			-- Open where the first reward waits, else at the current level.
			local focus = current
			for l = 1, current do
				local key = tostring(l)
				if not data.Pass.Claimed[key] or (data.Pass.Premium and not data.Pass.PremiumClaimed[key]) then
					focus = l
					break
				end
			end
			first = math.clamp(focus - 1, 1, Config.Pass.Levels - SHOWN + 1)
		end
		for _, child in track:GetChildren() do
			if child:IsA("GuiObject") then
				child:Destroy()
			end
		end
		for level = first, math.min(Config.Pass.Levels, first + SHOWN - 1) do
			column(level, data, current)
		end
		arrows[-1].Visible = first > 1
		arrows[1].Visible = first + SHOWN - 1 < Config.Pass.Levels
	end

	MarketplaceService.PromptProductPurchaseFinished:Connect(function(_, product, bought)
		if not bought and Pass.product(product) then
			before = nil
		end
	end)
	for side, arrow in arrows do
		arrow.Activated:Connect(function()
			first = math.clamp(first + side * SHOWN, 1, Config.Pass.Levels - SHOWN + 1)
			UiSound.play("Tab", 0.6)
			render()
		end)
	end
	ProfileClient.watch(render)
	return render
end

return PassPage
