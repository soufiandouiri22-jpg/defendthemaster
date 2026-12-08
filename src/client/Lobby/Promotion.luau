-- A new tier or the placements' end, crowned in the lobby as League's client does once the game is over (owner,
-- 2026-12-06): the match keeps it in the profile (server MatchEnd, data.Promotion), and the first time the player is
-- in the menu after it, the loading screen gone, the menu steps aside and over a dark veil the emblem in the middle
-- has its ceremony (RankEmblem.ceremony); as its gem lights up PROMOTED or PLACED comes under it in the heading's gold
-- lettering with the rank. A click from then on, or HOLD seconds after the ceremony, takes it away and marks it seen
-- (MenuService's PromotionSeen). The menu's music fades out while it shows and back once it and its orchestra are
-- over (Music.quiet), as in League: the orchestra is music of its own, and two at once clash (owner, 2026-12-06). The
-- end of the match only says PROMOTED or PLACED in its rewards (MatchEndView).

local Players = game:GetService("Players")
local ReplicatedFirst = game:GetService("ReplicatedFirst")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Loading = require(ReplicatedFirst:WaitForChild("Loading"))
local Profile = require(ReplicatedStorage.Shared.Profile)
local Ranks = require(ReplicatedStorage.Shared.Ranks)
local Music = require(script.Parent.Parent.Music)
local ProfileClient = require(script.Parent.Parent.ProfileClient)
local RankEmblem = require(script.Parent.Parent.RankEmblem)
local UiSound = require(script.Parent.Parent.UiSound)
local UiStyle = require(script.Parent.Parent.UiStyle)
local Widgets = require(script.Parent.Parent.Widgets)

local Promotion = {}

local C = UiStyle.Colors
-- Seconds the menu stands before the ceremony comes over it, and the ceremony stays after it without a click.
local WAIT, HOLD = 0.8, 5
-- The screen orders its pieces by ZIndex over the whole of it (Global), so the veil is under the emblem's layers
-- (RankEmblem, from its own ZIndex up) and the lettering over them.
local Z = 1

-- Shows `data`'s promotion over the screen `gui`; runs `done` once it is gone.
local function show(gui: ScreenGui, data: Profile.Data, done: () -> ())
	local promotion = data.Promotion :: { Tier: number, Placed: boolean }
	local tier = math.max(promotion.Tier, Players.LocalPlayer:GetAttribute("RankShown") or 0)
	local group = Instance.new("CanvasGroup")
	group.Name = "Promotion"
	group.Size = UDim2.fromScale(1, 1)
	group.BackgroundTransparency = 1
	group.GroupTransparency = 1
	group.ZIndex = Z
	group.Parent = gui
	Widgets.tween(group, 0.3, { GroupTransparency = 0 })
	local veil = UiStyle.frame(group, UDim2.fromScale(1, 1))
	veil.BackgroundColor3 = Color3.new(0, 0, 0)
	veil.BackgroundTransparency = 0.3
	veil.ZIndex = Z

	local emblem = Widgets.badge(group, tier, 440, UDim2.new(0.5, 0, 0.5, -90), Vector2.new(0.5, 0.5))
	emblem.ZIndex = Z + 1
	local length, lightUp = RankEmblem.ceremony(emblem, true)
	local loud = Music.quiet()
	local heard = os.clock() + lightUp + UiSound.length("PromoBlast")

	local words = UiStyle.frame(group, UDim2.fromOffset(900, 190), UDim2.new(0.5, 0, 0.5, 130), Vector2.new(0.5, 0))
	words.BackgroundTransparency = 1
	words.Visible = false
	local head =
		UiStyle.text(words, if promotion.Placed then "PLACED!" else "PROMOTED!", 96, Color3.new(1, 1, 1), C.Edge)
	head.Size = UDim2.new(1, 0, 0, 110)
	head.ZIndex = Z + 10
	local edge = head:FindFirstChildOfClass("UIStroke") :: UIStroke
	edge.Thickness = 8
	local fill = Instance.new("UIGradient")
	fill.Rotation = 90
	fill.Color = ColorSequence.new(Color3.fromRGB(255, 242, 170), Color3.fromRGB(240, 166, 36))
	fill.Parent = head
	local name = Widgets.label(
		words,
		string.upper(Ranks.label(tier, data.Rank.Division)),
		48,
		(Widgets.tierColours(tier)),
		nil,
		C.Edge
	)
	name.Size = UDim2.new(1, 0, 0, 56)
	name.Position = UDim2.fromOffset(0, 112)
	name.ZIndex = Z + 10
	local grow = Instance.new("UIScale")
	grow.Parent = words
	local onward = Widgets.label(group, "CLICK TO CONTINUE", 26, C.Cream, nil, C.Edge)
	onward.Size = UDim2.new(1, 0, 0, 32)
	onward.Position = UDim2.new(0, 0, 1, -70)
	onward.ZIndex = Z + 10
	onward.Visible = false

	-- From the start it holds every click, so none reaches the menu under it; from the lettering on a click takes it
	-- away at once with a click's sound as it fades (owner, 2026-12-06: a click only taken at the end felt missed;
	-- no swell with it, the sound is enough).
	local catch = Instance.new("TextButton")
	catch.BackgroundTransparency = 1
	catch.Text = ""
	catch.AutoButtonColor = false
	catch.Size = UDim2.fromScale(1, 1)
	catch.ZIndex = Z + 11
	catch.Parent = group
	local ready, closed = false, false
	local function close(clicked: boolean)
		if closed then
			return
		end
		closed = true
		if clicked then
			UiSound.play("PromoDone")
		end
		task.delay(math.max(0, heard - os.clock()), loud)
		Widgets.tween(group, 0.25, { GroupTransparency = 1 })
		task.delay(0.3, function()
			group:Destroy()
			done()
		end)
	end
	catch.Activated:Connect(function()
		if ready then
			close(true)
		end
	end)
	task.delay(lightUp, function()
		ready = true
		words.Visible = true
		grow.Scale = 0.6
		Widgets.tween(grow, 0.4, { Scale = 1 })
	end)
	task.delay(lightUp + 0.5, function()
		onward.Visible = not closed
	end)
	task.delay(length + HOLD, function()
		close(false)
	end)
end

-- Starts watching for a promotion to crown over the lobby's menu (Lobby.Menu's `api`).
function Promotion.start(api: any)
	local menu: ScreenGui = api.gui
	local gui = UiStyle.screen("Promotion", menu.Parent :: Instance, menu.DisplayOrder + 4)
	gui.ScreenInsets = Enum.ScreenInsets.None
	local showing = false
	local function check(data: Profile.Data)
		if showing or not data.Promotion then
			return
		end
		showing = true
		task.spawn(function()
			-- Once the menu itself is there to step aside: not under the loading screen, nor the welcome screen or a
			-- transformation, which hide it.
			local top = menu:WaitForChild("Top") :: GuiObject
			local since: number? = nil
			while not since or os.clock() - since < WAIT do
				if Loading.isGone() and top.Visible then
					since = since or os.clock()
				else
					since = nil
				end
				task.wait()
			end
			api.chrome(false)
			show(gui, data, function()
				api.chrome(true)
				local answer = api.ask("PromotionSeen")
				if not answer.ok then
					showing = false
				end
			end)
		end)
	end
	ProfileClient.watch(check)
end

return Promotion
