-- The menu's first page (design 10), round the hero on the podium, each corner its own (owner, 2026-12-07): the
-- player's card at the top left (his head, name, account level with its XP, and his rank with its LP; on a phone under
-- Roblox's own buttons) with LEAVE PARTY under it while he is in one (the pass has no card here: its tab says NEW when a reward waits, Lobby.Menu),
-- the chat in the bottom left (Chat), the EMOTE button in the bottom middle, and in the bottom right the mode
-- (Quick Play or Ranked, which opens as Ranks.unlocked says) over the PLAY button, which puts the party in the queue
-- (Net.Queue, server QueueService) and while it searches shows the time and cancels; for a new player alone in Quick
-- Play the mode reads TRAINING, his first match being one against easy bots (Profile.training). Until the player has chosen his
-- hero it reads CHOOSE HERO and opens the welcome screen (Lobby.Welcome); while two of the party play the same hero it
-- reads SAME HERO and cannot be pressed, the line above it saying which. A member under another's lead presses it to
-- say he is ready (green then, and again to take it back); the leader's waits till all are. The party itself stands
-- in the hall beside the player, its empty places with a "+" while he may invite (Lobby.Party, Lobby.Showcase).

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Account = require(ReplicatedStorage.Shared.Account)
local Assets = require(ReplicatedStorage.Shared.Assets)
local Config = require(ReplicatedStorage.Shared.Config)
local Lineup = require(ReplicatedStorage.Shared.Lineup)
local Profile = require(ReplicatedStorage.Shared.Profile)
local Ranks = require(ReplicatedStorage.Shared.Ranks)
local EmoteWheel = require(script.Parent.Parent.EmoteWheel)
local ProfileClient = require(script.Parent.Parent.ProfileClient)
local UiSound = require(script.Parent.Parent.UiSound)
local UiStyle = require(script.Parent.Parent.UiStyle)
local Widgets = require(script.Parent.Parent.Widgets)
local Party = require(script.Parent.Party)
local Showcase = require(script.Parent.Showcase)

local PlayPage = {}

local C = UiStyle.Colors
local W = Widgets.Colors
local MODE_NAMES = { QuickPlay = "QUICK PLAY", Ranked = "RANKED" }
-- The player's card: its left, its top under the tab bar, its size as drawn, and the share it is drawn at. Where the
-- screen is drawn small (a phone) that top would reach under Roblox's own buttons in the top left, which no game can
-- hide: the card then stands this many of the screen's pixels under them.
local CARD_LEFT, CARDS_TOP = 40, Widgets.MenuBarBottom + 24
local CARD_WIDTH, CARD_HEIGHT = 460, 150
local CARD_SCALE = 1.1
local TOPBAR_GAP = 10

-- Low and wide (owner, 2026-12-07): his head on the left; right of it his name, his level with its XP on one line,
-- and his rank's emblem with the rank and its LP.
local function profileCard(page: Frame): Frame
	local player = Players.LocalPlayer
	local card, inner =
		UiStyle.panel(page, UDim2.fromOffset(CARD_WIDTH, CARD_HEIGHT), UDim2.fromOffset(CARD_LEFT, CARDS_TOP))
	UiStyle.shrink(card, CARD_SCALE)
	Widgets.avatar(inner, player.UserId, 116, UDim2.fromOffset(12, 12))
	local name = Widgets.label(inner, player.DisplayName, 34, C.Ink, "Left")
	name.Size = UDim2.fromOffset(296, 40)
	name.Position = UDim2.fromOffset(142, 6)
	name.TextTruncate = Enum.TextTruncate.AtEnd
	local level = Widgets.label(inner, "LEVEL 1", 22, W.Muted, "Left")
	level.Size = UDim2.fromOffset(96, 24)
	level.Position = UDim2.fromOffset(142, 46)
	local xp = UiStyle.bar(inner, UDim2.fromOffset(196, 16), UDim2.fromOffset(240, 50), C.Xp, C.XpDark)
	local badge = Widgets.badge(inner, 1, 52, UDim2.fromOffset(138, 78))
	local rank = Widgets.label(inner, "RECRUIT IV", 24, C.Ink, "Left")
	rank.Size = UDim2.fromOffset(240, 26)
	rank.Position = UDim2.fromOffset(196, 80)
	local lp = Widgets.label(inner, "0 LP", 24, C.Ink, "Left")
	lp.Size = UDim2.fromOffset(240, 26)
	lp.Position = UDim2.fromOffset(196, 104)

	ProfileClient.watch(function(data)
		local lvl, into, need = Account.level(data.Xp)
		level.Text = "LEVEL " .. lvl
		xp:set(if need > 0 then into / need else 1)
		if not Ranks.placed(data.Rank) then
			badge:SetAttribute("Tier", 1)
			rank.Text = "UNRANKED"
			lp.Text = "PLACEMENTS " .. data.Rank.Placements .. "/" .. Config.Ranked.Placements
			lp.TextSize = 20
			return
		end
		lp.TextSize = 24
		local shown = player:GetAttribute("RankShown") or data.Rank.Tier
		badge:SetAttribute("Tier", shown)
		rank.Text = string.upper(Ranks.label(shown, if Ranks.divided(shown) then data.Rank.Division else nil))
		lp.Text = data.Rank.Lp .. " LP"
	end)
	return card
end

-- Under the player's card while he is in a party: leaving it.
local function leaveButton(page: Frame): GuiObject
	local leave = Widgets.button(
		page,
		"LEAVE PARTY",
		"Cream",
		UDim2.fromOffset(210, 54),
		UDim2.fromOffset(CARD_LEFT, CARDS_TOP + CARD_HEIGHT * CARD_SCALE + 14),
		nil,
		24
	)
	leave.Name = "LeaveParty"
	leave.Activated:Connect(Party.leave)
	local function refresh()
		leave.Visible = Party.together()
	end
	Party.onChanged(refresh)
	refresh()
	return leave
end

-- The card and LEAVE PARTY under it, down out from under Roblox's buttons where they would reach under them.
local function clearTopbar(page: Frame, card: Frame, leave: GuiObject)
	local gui = page:FindFirstAncestorOfClass("ScreenGui")
	if not gui then
		return
	end
	local function place()
		local scale = card.AbsoluteSize.X / (CARD_WIDTH * CARD_SCALE)
		if scale <= 0 then
			return
		end
		local top = gui.AbsolutePosition.Y + GuiService:GetGuiInset().Y
		local under = (GuiService.TopbarInset.Max.Y + TOPBAR_GAP - top) / scale
		local y = math.max(CARDS_TOP, math.ceil(under))
		card.Position = UDim2.fromOffset(CARD_LEFT, y)
		leave.Position = UDim2.fromOffset(CARD_LEFT, y + CARD_HEIGHT * CARD_SCALE + 14)
	end
	GuiService:GetPropertyChangedSignal("TopbarInset"):Connect(place)
	gui:GetPropertyChangedSignal("AbsolutePosition"):Connect(place)
	card:GetPropertyChangedSignal("AbsoluteSize"):Connect(place)
	place()
end

local function playArea(page: Frame, api: any)
	local mode = "QuickPlay"
	local area = UiStyle.frame(page, UDim2.fromOffset(470, 260), UDim2.new(1, -40, 1, -48), Vector2.new(1, 1))
	area.Name = "PlayArea"
	area.BackgroundTransparency = 1

	local selector = Widgets.dark(area, UDim2.fromOffset(390, 70), UDim2.fromScale(0.5, 0), Vector2.new(0.5, 0), 12)
	local modeText = Widgets.label(selector, MODE_NAMES[mode], 32, C.Cream)
	local status = Widgets.label(area, "", 26, C.Cream, nil, C.Edge)
	status.Size = UDim2.fromOffset(470, 30)
	status.Position = UDim2.fromOffset(0, -38)
	status.TextScaled = true
	local fit = Instance.new("UITextSizeConstraint")
	fit.MaxTextSize = 26
	fit.Parent = status
	local arrows = {}
	for _, side in { -1, 1 } do
		local arrow = Instance.new("TextButton")
		arrow.Text = if side < 0 then "<" else ">"
		arrow.Font = UiStyle.Font
		arrow.TextSize = 40
		arrow.TextColor3 = C.Cream
		arrow.BackgroundTransparency = 1
		arrow.Size = UDim2.fromOffset(56, 70)
		arrow.Position = if side < 0 then UDim2.fromOffset(4, 0) else UDim2.new(1, -60, 0, 0)
		arrow.Parent = selector
		Widgets.feel(arrow)
		table.insert(arrows, arrow)
	end

	local play, playText = Widgets.button(
		area,
		"PLAY",
		"Gold",
		UDim2.fromOffset(460, 150),
		UDim2.fromScale(0.5, 1),
		Vector2.new(0.5, 1),
		78
	)
	play.Name = "PlayButton"
	Widgets.shimmer(play)

	local queue = ReplicatedStorage:WaitForChild("Net"):WaitForChild("Queue") :: RemoteEvent
	local state = { state = "Idle", mode = mode, since = 0 }

	-- Whether Ranked is open to the player, and else why not.
	local function rankedOpen(): (boolean, string?)
		local data = ProfileClient.get()
		if not data then
			return false, "Your data is still loading."
		end
		return Ranks.unlocked(data)
	end

	-- Whether the player still has to choose his hero (his favourite is empty): PLAY then opens the welcome screen.
	local function heroless(): boolean
		local data = ProfileClient.get()
		return data ~= nil and (data.Favourite or "") == ""
	end

	-- Whether PLAY in `chosen` makes the player's training match (Profile.training, QueueService).
	local function training(chosen: string): boolean
		local data = ProfileClient.get()
		return data ~= nil and Profile.training(data, chosen, if Party.together() then 2 else 1)
	end

	-- The hero two of the party play, which keeps it out of the queue (Lineup.clash).
	local function clash(): string?
		local heroes = {}
		for _, member in Party.state().members do
			local other = Players:GetPlayerByUserId(member.userId)
			local hero = other and other:GetAttribute("Showcase")
			if hero then
				table.insert(heroes, hero)
			end
		end
		return Lineup.clash(heroes)
	end

	-- "Delayed": a leaver's delay before the party's search (Shared.Leavers), cancelled as a search; "Reconnect": his
	-- match still runs without him, and he can go back to it (QueueService).
	local function refresh()
		local searching = state.state == "Searching"
			or state.state == "Delayed"
			or state.state == "Found"
			or state.state == "Teleporting"
		local leader = Party.isLeader()
		local shown = if searching and state.mode then state.mode else mode
		modeText.Text = if training(shown) then "TRAINING" else MODE_NAMES[shown]
		for _, arrow in arrows do
			arrow.Visible = not searching and leader and state.state ~= "Reconnect"
		end
		if state.state == "Reconnect" then
			playText.Text = "RECONNECT"
			Widgets.enable(play, true, "Green")
			Widgets.paint(play, "Green")
		elseif not searching and heroless() then
			playText.Text = "CHOOSE HERO"
			Widgets.enable(play, true, "Gold")
		elseif not searching and clash() then
			playText.Text = "SAME HERO"
			Widgets.enable(play, false, "Gold")
		elseif state.state == "Searching" or state.state == "Delayed" then
			playText.Text = "CANCEL"
			Widgets.enable(play, leader, "Blue")
		elseif state.state == "Found" or state.state == "Teleporting" then
			playText.Text = "MATCH FOUND"
			Widgets.enable(play, false, "Green")
			Widgets.paint(play, "Green")
		elseif not leader then
			playText.Text = "READY"
			Widgets.enable(play, true, if Party.ready() then "Green" else "Gold")
		elseif not Party.allReady() then
			playText.Text = "WAITING"
			Widgets.enable(play, false, "Gold")
		else
			playText.Text = "PLAY"
			Widgets.enable(play, true, "Gold")
		end
		playText.TextSize = if playText.Text == "PLAY" then 78 else 54
	end

	for i, arrow in arrows do
		arrow.Activated:Connect(function()
			local modes = Config.Queue.Modes
			local index = table.find(modes, mode) or 1
			local nextMode = modes[(index - 1 + (if i == 1 then -1 else 1)) % #modes + 1]
			if nextMode == "Ranked" then
				local open, why = rankedOpen()
				if not open then
					api.notice(why :: string, true)
					return
				end
			end
			mode = nextMode
			UiSound.play("Tab", 0.6)
			refresh()
		end)
	end

	local pressed = 0
	play.Activated:Connect(function()
		-- A double click would start and stop the search at once.
		if not play.Active or os.clock() - pressed < 0.6 then
			return
		end
		pressed = os.clock()
		if state.state == "Reconnect" then
			queue:FireServer("Reconnect")
			state = { state = "Teleporting" }
			refresh()
		elseif state.state == "Searching" or state.state == "Delayed" then
			queue:FireServer("Cancel")
		elseif heroless() then
			api.welcome()
		elseif not Party.isLeader() then
			Party.setReady(not Party.ready())
			UiSound.play("Pick", 0.6)
		else
			queue:FireServer("Join", mode)
		end
	end)

	queue.OnClientEvent:Connect(function(kind: string, payload: any, bad: boolean?)
		if kind == "State" then
			state = payload
			refresh()
		elseif kind == "Notice" then
			api.notice(payload, bad ~= false)
		elseif kind == "Penalty" and type(payload) == "table" then
			Widgets.alert(api.gui, payload.Title, payload.Text)
			if bad then
				UiSound.play("Denied", 0.7)
			end
		end
	end)
	queue:FireServer("Hello")
	Party.onChanged(refresh)
	local function watchHero(other: Player)
		other:GetAttributeChangedSignal("Showcase"):Connect(refresh)
	end
	Players.PlayerAdded:Connect(watchHero)
	for _, other in Players:GetPlayers() do
		watchHero(other)
	end
	ProfileClient.watch(function()
		if mode == "Ranked" and not (rankedOpen()) then
			mode = "QuickPlay"
		end
		refresh()
	end)

	Widgets.every(status, 0.25, function()
		if state.state == "Searching" then
			local waited = Workspace:GetServerTimeNow() - (state.since or 0)
			status.Text = if training(state.mode or mode)
				then "SETTING UP YOUR TRAINING MATCH..."
				else "SEARCHING  " .. UiStyle.clock(waited)
		elseif state.state == "Delayed" then
			local left = math.max(0, (state.untilAt or 0) - Workspace:GetServerTimeNow())
			status.Text = "QUEUE DELAY  " .. UiStyle.clock(left)
		elseif state.state == "Reconnect" then
			status.Text = "YOUR MATCH IS STILL ON"
		elseif state.state == "Found" or state.state == "Teleporting" then
			status.Text = "JOINING THE MATCH..."
		else
			local hero = clash()
			status.Text = if hero
				then string.upper(hero) .. " TWICE: PICK DIFFERENT HEROES"
				elseif training(mode) then "FIRST MATCH: YOU AND 3 BOTS VS 4 EASY BOTS"
				elseif not Party.isLeader() and Party.ready() then "WAITING FOR THE LEADER"
				elseif not Party.isLeader() then "PRESS READY WHEN YOU ARE"
				elseif not Party.allReady() then "WAITING TILL EVERYONE IS READY"
				else ""
		end
	end)
	refresh()
end

-- The EMOTE button under the podium: it opens the wheel of the player's emotes (EmoteWheel), whose pick his hero
-- dances on the podium (Showcase.dance) until another is picked or the wheel's middle stops it, and whose EDIT changes
-- what fills it (MenuService's EmoteSlot). It carries a NEW tag while he has an emote he has not seen; closing the
-- wheel marks them seen. Hidden while his own avatar stands there.
local function emoteButton(page: Frame)
	local button = Widgets.button(
		page,
		"EMOTE",
		"Dark",
		UDim2.fromOffset(230, 70),
		UDim2.new(0.5, 0, 1, -48),
		Vector2.new(0.5, 1),
		28
	)
	button.Name = "Emote"
	local label = button:FindFirstChild("Label") :: TextLabel
	label.Size = UDim2.new(1, -60, 1, 0)
	label.Position = UDim2.fromOffset(60, 0)
	local notes = Instance.new("ImageLabel")
	notes.BackgroundTransparency = 1
	notes.Image = Assets.MenuEmote
	notes.ScaleType = Enum.ScaleType.Fit
	notes.Size = UDim2.fromOffset(52, 52)
	notes.Position = UDim2.new(0, 16, 0.5, 0)
	notes.AnchorPoint = Vector2.new(0, 0.5)
	notes.ZIndex = 2
	notes.Parent = button
	local fresh = EmoteWheel.newTag(button, 30)
	local function anyNew(data: Profile.Data): boolean
		for _, id in Profile.emotes(data) do
			if Profile.newEmote(data, id) then
				return true
			end
		end
		return false
	end
	local editor: EmoteWheel.Editor = {
		owned = function()
			local data = ProfileClient.get()
			return if data then Profile.emotes(data) else {}
		end,
		isNew = function(id)
			local data = ProfileClient.get()
			return data ~= nil and Profile.newEmote(data, id)
		end,
		place = function(slot, id)
			local answer = ProfileClient.ask("EmoteSlot", slot, id)
			return if answer.ok then answer.wheel else nil
		end,
		closed = function()
			local data = ProfileClient.get()
			if data and anyNew(data) then
				ProfileClient.ask("EmotesSeen")
			end
		end,
	}
	local wheel = EmoteWheel.new()
	button.Activated:Connect(function()
		local data = ProfileClient.get()
		if not data then
			return
		end
		wheel.open(Profile.wheel(data), function(id)
			Showcase.dance(id)
		end, editor)
	end)
	Widgets.every(button, 0.25, function()
		local hero = Showcase.current()
		local data = ProfileClient.get()
		button.Visible = hero ~= "" and hero ~= Showcase.Avatar
		fresh.Visible = data ~= nil and anyNew(data)
	end)
end

function PlayPage.build(page: Frame, api: any)
	Party.start(api)
	clearTopbar(page, profileCard(page), leaveButton(page))
	playArea(page, api)
	emoteButton(page)
	-- The party's empty places show in the hall only on this page, the menu up (not on the welcome screen or in a
	-- transformation), and only while the player may invite.
	local pages = page.Parent :: GuiObject
	Widgets.every(page, 0.1, function()
		Showcase.invites(page.Visible and pages.Visible and Party.canInvite())
	end)
	return nil
end

return PlayPage
