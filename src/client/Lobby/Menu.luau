-- The lobby's menu (designs 10 to 15 and 17) over the hall (Lobby.Showcase): the tab bar at the top (Play, Heroes,
-- Shop, Pass, Ranked) with a back arrow on the left and the gems (to the shop) and the settings on the right, and under it the
-- page of the chosen tab; the ladder (Leaderboard) opens from the Ranked page, the settings over everything. Away
-- from Play a dark veil lies over the hall and the chat is hidden (owner, 2026-12-08). Notices (what the server answered) slide in under the tab bar; gems that
-- come in fly into the gems' pill (owner, 2026-11-30). A player
-- without a hero starts on the welcome screen (Lobby.Welcome); becoming a hero there or on the heroes page plays his
-- transformation on the podium (Showcase.transform) with the menu out of the way. After the player's first match
-- the Play page shows its one-time hints (Lobby.Hints); back from a match that brought a new tier, its ceremony comes
-- over the menu first (Lobby.Promotion).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local TweenService = game:GetService("TweenService")

local Assets = require(ReplicatedStorage.Shared.Assets)
local Chat = require(script.Parent.Parent.Chat)
local EmoteWheel = require(script.Parent.Parent.EmoteWheel)
local HeroPreview = require(script.Parent.Parent.HeroPreview)
local Pass = require(ReplicatedStorage.Shared.Pass)
local Profile = require(ReplicatedStorage.Shared.Profile)
local ProfileClient = require(script.Parent.Parent.ProfileClient)
local UiSound = require(script.Parent.Parent.UiSound)
local UiStyle = require(script.Parent.Parent.UiStyle)
local Widgets = require(script.Parent.Parent.Widgets)
local Showcase = require(script.Parent.Showcase)

local Menu = {}

local C = UiStyle.Colors
local TABS = { "Play", "Heroes", "Shop", "Pass", "Ranked" }
-- The pages by name, each a module in this folder with `build(frame, menu)` that may return a function run whenever
-- the page opens.
local PAGES = {
	Play = "PlayPage",
	Heroes = "HeroesPage",
	Shop = "ShopPage",
	Pass = "PassPage",
	Ranked = "RankedPage",
	Leaderboard = "LeaderboardPage",
}
-- The tab each page belongs to.
local TAB_OF = { Leaderboard = "Ranked" }
-- Gems coming in: how many fly (one per 40, within these), how long they burst out and fly home, and how long
-- `gemsFrom` holds for the next gems (a purchase's prompt can take a while).
local GEMS_FEW, GEMS_MANY, GEMS_BURST, GEMS_FLIGHT = 6, 16, 0.35, 0.55
local GEMS_FROM_FOR = 60

export type Api = {
	go: (page: string) -> (),
	notice: (text: string, bad: boolean?) -> (),
	settings: () -> (),
	data: () -> Profile.Data?,
	ask: (action: string, ...any) -> ProfileClient.Answer,
	gui: ScreenGui,
	-- Shows or hides the menu itself (the tab bar, the pages, the vignette), for the welcome screen and a
	-- transformation.
	chrome: (visible: boolean) -> (),
	-- Opens the welcome screen (Lobby.Welcome).
	welcome: () -> (),
	-- Makes `hero` the player's hero and, when the server agrees, runs `before` (yielding), goes to the Play page and
	-- plays the transformation on the podium; true when he became him.
	become: (hero: string, before: (() -> ())?) -> boolean,
	-- Where the next gems that come in burst from (a pack, a reward), or nil for the middle of the screen.
	gemsFrom: (object: GuiObject?) -> (),
}

function Menu.start()
	pcall(StarterGui.SetCoreGuiEnabled, StarterGui, Enum.CoreGuiType.PlayerList, false)
	pcall(StarterGui.SetCoreGuiEnabled, StarterGui, Enum.CoreGuiType.Backpack, false)
	pcall(StarterGui.SetCoreGuiEnabled, StarterGui, Enum.CoreGuiType.Health, false)
	task.spawn(Showcase.start)
	HeroPreview.start()

	local player = Players.LocalPlayer
	local gui = UiStyle.screen("Menu", player:WaitForChild("PlayerGui"), 10)

	local veil = UiStyle.frame(gui, UDim2.fromScale(1, 1))
	veil.BackgroundColor3 = Color3.fromRGB(16, 10, 6)
	veil.BackgroundTransparency = 1
	veil.ZIndex = 0
	local vignette = UiStyle.frame(gui, UDim2.fromScale(1, 1))
	vignette.BackgroundColor3 = Color3.new(0, 0, 0)
	vignette.ZIndex = 0
	local fade = Instance.new("UIGradient")
	fade.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.35),
		NumberSequenceKeypoint.new(0.22, 1),
		NumberSequenceKeypoint.new(0.78, 1),
		NumberSequenceKeypoint.new(1, 0.35),
	})
	fade.Parent = vignette

	local pages = UiStyle.frame(gui, UDim2.fromScale(1, 1))
	pages.BackgroundTransparency = 1
	pages.Name = "Pages"

	local top = UiStyle.frame(gui, UDim2.new(1, 0, 0, 110))
	top.BackgroundTransparency = 1
	top.Name = "Top"
	top.ZIndex = 5

	local frames: { [string]: Frame } = {}
	local opened: { [string]: (() -> ())? } = {}
	local current = ""
	local api: Api

	local setTab: (name: string) -> ()
	-- Left of the tab bar: the top left corner is Roblox's own buttons.
	local back = Widgets.iconButton(top, Assets.MenuBack, 64, UDim2.new(0.5, -396, 0, 22), Vector2.new(1, 0))
	back.Name = "Back"
	back.Visible = false

	local noticeFrame = UiStyle.frame(gui, UDim2.fromOffset(640, 56), UDim2.new(0.5, 0, 0, -70), Vector2.new(0.5, 0))
	noticeFrame.ZIndex = 50
	UiStyle.corner(noticeFrame, 12)
	UiStyle.gradient(noticeFrame, Widgets.Colors.Brown, Widgets.Colors.BrownDark)
	local noticeStroke = UiStyle.stroke(noticeFrame, C.Gold, 2.5)
	local noticeText = Widgets.label(noticeFrame, "", 26, C.Cream)
	noticeText.ZIndex = 51
	local noticeAt = 0

	-- The pass level he had reached when he last opened the Pass page, and the PASS tab's NEW for rewards past it.
	local passSeen = 0
	local showPassNew: (visiting: boolean?) -> () = function() end
	-- Lets the chat back once he is on the Play page again.
	local chatBack: (() -> ())? = nil

	local function go(name: string)
		local module = PAGES[name] and script.Parent:FindFirstChild(PAGES[name])
		if not module or name == current then
			return
		end
		if current ~= "" then
			UiSound.play("Tab", 0.7)
		end
		current = name
		if name == "Pass" then
			showPassNew(true)
		end
		if name == "Play" and chatBack then
			chatBack()
			chatBack = nil
		elseif name ~= "Play" and not chatBack then
			chatBack = Chat.hold()
		end
		for page, frame in frames do
			frame.Visible = page == name
		end
		if not frames[name] then
			local frame = UiStyle.frame(pages, UDim2.fromScale(1, 1))
			frame.BackgroundTransparency = 1
			frame.Name = name
			frames[name] = frame
			opened[name] = (require(module :: ModuleScript) :: any).build(frame, api)
		end
		local onOpen = opened[name]
		if onOpen then
			task.spawn(onOpen)
		end
		setTab(TAB_OF[name] or name)
		back.Visible = name ~= "Play"
		TweenService:Create(veil, TweenInfo.new(0.25), { BackgroundTransparency = if name == "Play" then 1 else 0.35 })
			:Play()
	end

	local settingsPage: any = nil
	local becoming = false
	local gemsFrom: { object: GuiObject, at: number }? = nil
	api =
		{
			go = go,
			notice = function(text: string, bad: boolean?)
				noticeText.Text = text
				noticeStroke.Color = if bad then Widgets.Colors.Bad else C.Gold
				UiSound.play(if bad then "Denied" else "Pick", 0.7)
				noticeAt = os.clock()
				local at = noticeAt
				TweenService:Create(
					noticeFrame,
					TweenInfo.new(0.25, Enum.EasingStyle.Back),
					{ Position = UDim2.new(0.5, 0, 0, 108) }
				):Play()
				task.delay(3, function()
					if noticeAt == at then
						TweenService:Create(noticeFrame, TweenInfo.new(0.25), { Position = UDim2.new(0.5, 0, 0, -70) })
							:Play()
					end
				end)
			end,
			settings = function()
				if not settingsPage then
					settingsPage = require(script.Parent.SettingsPage)
				end
				settingsPage.open(gui, api)
			end,
			data = ProfileClient.get,
			ask = function(action: string, ...: any): ProfileClient.Answer
				local answer = ProfileClient.ask(action, ...)
				if not answer.ok and answer.error then
					api.notice(answer.error, true)
				end
				return answer
			end,
			gui = gui,
			chrome = function(visible: boolean)
				top.Visible = visible
				pages.Visible = visible
				vignette.Visible = visible
			end,
			welcome = function()
				require(script.Parent.Welcome).open(api)
			end,
			become = function(hero: string, before: (() -> ())?): boolean
				if becoming then
					return false
				end
				becoming = true
				Showcase.hold(true)
				local answer = api.ask("Favourite", hero)
				if not answer.ok then
					Showcase.hold(false)
					becoming = false
					return false
				end
				if before then
					before()
				end
				go("Play")
				api.chrome(false)
				Showcase.view(0.5, nil, 0.6)
				task.wait(0.45)
				Showcase.transform(hero)
				Showcase.hold(false)
				api.chrome(true)
				becoming = false
				return true
			end,
			gemsFrom = function(object: GuiObject?)
				gemsFrom = if object then { object = object, at = os.clock() } else nil
			end,
		}

	local tabBar, select =
		Widgets.tabs(top, TABS, UDim2.fromOffset(760, 64), UDim2.new(0.5, 0, 0, 22), Vector2.new(0.5, 0), go)
	setTab = select
	-- The PASS tab says NEW while a level he reached holds a reward he has not claimed (Lobby.PassPage), till he opens
	-- the page (owner, 2026-12-07); a level reached after that brings it back.
	local passNew = EmoteWheel.newTag(tabBar:FindFirstChild("Pass", true) :: GuiObject, 24)
	passNew.Visible = false
	showPassNew = function(visiting: boolean?)
		local data = ProfileClient.get()
		if not data then
			return
		end
		local reached = Pass.level(data.Pass.Xp)
		if visiting then
			passSeen = reached
		end
		local waiting = false
		for l = passSeen + 1, reached do
			local key = tostring(l)
			if not data.Pass.Claimed[key] or (data.Pass.Premium and not data.Pass.PremiumClaimed[key]) then
				waiting = true
				break
			end
		end
		passNew.Visible = waiting
	end
	ProfileClient.watch(function()
		showPassNew(current == "Pass")
	end)
	back.Activated:Connect(function()
		go(if current == "Leaderboard" then "Ranked" else "Play")
	end)

	local gear = Widgets.iconButton(top, Assets.MenuGear, 64, UDim2.new(1, -28, 0, 22), Vector2.new(1, 0))
	gear.Name = "Gear"
	gear.Activated:Connect(api.settings)
	local gems, showGems = Widgets.gems(top, UDim2.fromOffset(230, 64), UDim2.new(1, -106, 0, 22), Vector2.new(1, 0))
	gems.Name = "Gems"
	gems.Activated:Connect(function()
		go("Shop")
	end)
	-- Gems that come in (a pack bought, a reward claimed) burst from where they came from (`api.gemsFrom`, else the
	-- middle of the screen) and fly into the pill, which counts each in as it lands.
	local scale = gui:FindFirstChildOfClass("UIScale") :: UIScale
	local gemIcon = gems:FindFirstChild("Icon") :: ImageLabel
	local bump = Instance.new("UIScale")
	bump.Parent = gemIcon
	local had: number? = nil
	local flying = 0
	local function centre(object: GuiObject): Vector2
		return (object.AbsolutePosition + object.AbsoluteSize / 2) / scale.Scale
	end
	local function flyGems(amount: number)
		local source = if gemsFrom and os.clock() - gemsFrom.at < GEMS_FROM_FOR then gemsFrom.object else nil
		gemsFrom = nil
		local start = if source and source.Parent then centre(source) else gui.AbsoluteSize / 2 / scale.Scale
		local count = math.clamp(math.ceil(amount / 40), GEMS_FEW, GEMS_MANY)
		local each = amount // count
		flying += amount
		for i = 1, count do
			local share = if i == count then amount - each * (count - 1) else each
			local gem = Instance.new("ImageLabel")
			gem.BackgroundTransparency = 1
			gem.Image = Assets.HudGem
			gem.ScaleType = Enum.ScaleType.Fit
			gem.AnchorPoint = Vector2.new(0.5, 0.5)
			gem.Size = UDim2.fromOffset(46, 46)
			gem.Position = UDim2.fromOffset(start.X, start.Y)
			gem.ZIndex = 60
			gem.Parent = gui
			local angle = math.random() * math.pi * 2
			local out = start + Vector2.new(math.cos(angle), math.sin(angle) * 0.7) * math.random(60, 170)
			TweenService:Create(gem, TweenInfo.new(GEMS_BURST, Enum.EasingStyle.Quad), {
				Position = UDim2.fromOffset(out.X, out.Y),
				Rotation = math.random(-40, 40),
			}):Play()
			task.delay(GEMS_BURST + i * 0.05, function()
				local home = centre(gemIcon)
				local flight = TweenService:Create(
					gem,
					TweenInfo.new(GEMS_FLIGHT, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
					{ Position = UDim2.fromOffset(home.X, home.Y), Size = UDim2.fromOffset(30, 30), Rotation = 0 }
				)
				flight.Completed:Connect(function()
					gem:Destroy()
					flying -= share
					showGems(math.max(0, (had or 0) - flying))
					UiSound.play("Coin", nil, 0.92 + math.random() * 0.2)
					bump.Scale = 1.25
					TweenService:Create(bump, TweenInfo.new(0.18), { Scale = 1 }):Play()
				end)
				flight:Play()
			end)
		end
	end
	ProfileClient.watch(function(data)
		local now = data.Gems or 0
		if had and now > had then
			flyGems(now - had)
		end
		had = now
		showGems(math.max(0, now - flying))
	end)

	go("Play")
	require(script.Parent.Hints).start(gui)
	require(script.Parent.Promotion).start(api)

	-- A player without a hero yet starts on the welcome screen.
	ProfileClient.watch(function(data)
		if (data.Favourite or "") == "" and not becoming then
			task.spawn(api.welcome)
		end
	end)
end

return Menu
