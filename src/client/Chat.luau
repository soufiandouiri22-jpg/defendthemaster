-- The chat in the bottom left (owner, 2026-12-07), as League of Legends has it, in Roblox's platform-integrated chat
-- (server ChatService): no frame and no background behind the messages, as League's, and everything of ours drawn as
-- Roblox draws its own typing line (owner, 2026-12-07: "het moet echt hetzelfde zijn als die tekst balk"): a dark
-- rounded bar, Builder Sans Medium, white and grey. Over Roblox's own window of the chosen channel
-- (TextChannelWindow, the only thing that can show and send messages there) stands a bar with a tab for each of the
-- player's channels, Team and All in a match (Party and All in the lobby, Party only while he is in one), the chosen
-- one lit; a tab with unread
-- messages has a red dot, and ChatService's notices (/mute's answers, which Roblox's window does not show) stand in
-- a bar beside them for a few seconds. Enter opens it on his own channel, Shift+Enter on All: the mouse goes free
-- (HeroCamera.free) for the click on the window's line that starts the typing, as Roblox lets no key or script focus
-- that line. Sending a message, Enter again or a click outside it closes it, Enter with nothing sent folding it away
-- at once; Esc stays Roblox's menu. Otherwise closed, it stays until nothing was said for QUIET seconds and then goes, the tabs and the window always together (owner,
-- 2026-12-07: never Roblox's line alone); where its line stood a smaller bar then says "Press Enter to chat", so the
-- key is never a secret, and a new message brings the chat back.
-- In a match it stands over the bottom left's panel and the pills over it (Hud), gliding up and down as they come
-- and go; in the lobby in the bottom left under the profile card, its line level with the PLAY button's foot in the
-- bottom right (Lobby.PlayPage). Roblox's window draws nothing under some 200 pixels high, so the chat is drawn in pixels, growing with a
-- larger screen but never shrinking with a smaller one. The settings' CHAT hides it all, ALL CHAT leaves out its All
-- tab; the welcome screen and the versus screen hold it hidden (Chat.hold). His mutes (the scoreboard's, /mute) the server keeps;
-- Chat.isMuted shows them.
-- By touch, as Wild Rift's, the window shows only while it is open, so it never lies over the thumbs' controls: in a
-- match its button in the top right opens and closes it (Chat.button, with a red dot for unread messages) and it
-- stands in the top right over the attacks, left of that button's column; in the lobby a tap on "Tap to chat" opens it. Roblox brings up the keyboard for its line.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TextChatService = game:GetService("TextChatService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local HeroCamera = require(script.Parent.HeroCamera)
local Pointer = require(script.Parent.Pointer)
local Preferences = require(script.Parent.Preferences)
local Touch = require(script.Parent.Touch)
local UiSound = require(script.Parent.UiSound)
local UiStyle = require(script.Parent.UiStyle)

local Chat = {}

local player = Players.LocalPlayer

-- Roblox's typing line (ChatInputBarConfiguration's defaults), which all of ours copies.
local BAR = Color3.fromRGB(25, 27, 29)
local BAR_SHADE = 0.2
local FONT = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.Medium)
local TEXT_SIZE = 18
local WHITE = Color3.new(1, 1, 1)
local GREY = Color3.fromRGB(178, 178, 178)
-- The lit tab: white over the bar, as Roblox lights its own buttons.
local LIT = 0.85

local WINDOW_WIDTH, WINDOW_HEIGHT = 300, 210
-- Where Roblox's typing line stands in its window: in from the left, up from the bottom, and how high.
local LINE_X, LINE_BOTTOM, LINE_HEIGHT = 8, 8, 35
local ROW_HEIGHT, ROW_GAP = 32, 6
local WIDTH = WINDOW_WIDTH
local HEIGHT = ROW_HEIGHT + ROW_GAP + WINDOW_HEIGHT
-- In the design's pixels: how far over the HUD's blocks it stands, and in the lobby how far in from the left (as the
-- profile card) and how far up from the bottom its line's foot stands (as the PLAY button's; Lobby.PlayPage).
local GAP = 12
local LOBBY_X, LOBBY_FOOT = 40, 48
local QUIET = 10
-- How long after Enter his message may take to come back from Roblox before the chat folds away as nothing was sent.
local SENT_WAIT = 0.4
local NOTICE = 5
local FADE = 0.25
-- How fast it follows the pills, per second.
local GLIDE = 12
local DOT = Color3.fromRGB(255, 96, 72)

type Tab = {
	button: TextButton,
	dot: Frame,
	window: TextChannelWindow,
}

local held = 0
local muted: { [number]: boolean } = {}
local event: RemoteEvent? = nil
-- The buttons that open and close it (by touch), which a tap on is not a tap beside it.
local buttons: { GuiButton } = {}
local toggler: () -> () = function() end
local anyUnread = false
-- By touch: a message came while the chat was closed.
local unseen = false

-- Makes `button` open the chat, and close it when it is open (TouchHud's chat button).
function Chat.button(button: GuiButton)
	table.insert(buttons, button)
	button.Activated:Connect(function()
		toggler()
	end)
end

-- Whether a message came that he has not seen: in a tab he has not looked at since, or by touch while it was closed.
function Chat.unread(): boolean
	return anyUnread or unseen
end

-- Hides the chat until the returned function is called (the versus screen).
function Chat.hold(): () -> ()
	held += 1
	local done = false
	return function()
		if not done then
			done = true
			held -= 1
		end
	end
end

-- Whether the player muted `userId` in the chat.
function Chat.isMuted(userId: number): boolean
	return muted[userId] == true
end

-- Mutes `userId` in the chat or lets him be heard again (ChatService keeps it).
function Chat.setMuted(userId: number, on: boolean)
	muted[userId] = if on then true else nil
	if event then
		event:FireServer("Mute", userId, on)
	end
end

local function allChat(): boolean
	return Preferences.get("AllChat") ~= false
end

-- A bar as Roblox's typing line, as wide as what is in it: `height` high, its things in a row.
local function bar(parent: Instance, name: string, height: number, class: "Frame" | "CanvasGroup"?): GuiObject
	local frame = Instance.new(class or "Frame") :: GuiObject
	frame.Name = name
	frame.BackgroundColor3 = BAR
	frame.BackgroundTransparency = BAR_SHADE
	frame.BorderSizePixel = 0
	frame.AutomaticSize = Enum.AutomaticSize.X
	frame.Size = UDim2.fromOffset(0, height)
	frame.Parent = parent
	UiStyle.corner(frame, UDim.new(0.5, 0))
	local list = Instance.new("UIListLayout")
	list.FillDirection = Enum.FillDirection.Horizontal
	list.VerticalAlignment = Enum.VerticalAlignment.Center
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Padding = UDim.new(0, 4)
	list.Parent = frame
	return frame
end

local function pad(parent: Instance, x: number, y: number)
	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0, x)
	padding.PaddingRight = UDim.new(0, x)
	padding.PaddingTop = UDim.new(0, y)
	padding.PaddingBottom = UDim.new(0, y)
	padding.Parent = parent
end

-- Words in the typing line's lettering, as wide as they are.
local function words(parent: Instance, text: string, colour: Color3, order: number, size: number?): TextLabel
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.AutomaticSize = Enum.AutomaticSize.X
	label.Size = UDim2.fromScale(0, 1)
	label.FontFace = FONT
	label.TextSize = size or TEXT_SIZE
	label.TextColor3 = colour
	label.Text = text
	label.LayoutOrder = order
	label.Parent = parent
	return label
end

-- Fades `group` in or out, hiding it once gone; with `snap` it goes at once.
local function fader(group: CanvasGroup, snap: boolean?): (on: boolean) -> ()
	local shown = false
	local tween: Tween? = nil
	return function(on: boolean)
		if on == shown then
			return
		end
		shown = on
		if tween then
			tween:Cancel()
		end
		if snap and not on then
			group.GroupTransparency = 1
			group.Visible = false
			return
		end
		group.Visible = true
		local fade = TweenService:Create(group, TweenInfo.new(FADE), { GroupTransparency = if on then 0 else 1 })
		fade.Completed:Connect(function()
			if not shown then
				group.Visible = false
			end
		end)
		fade:Play()
		tween = fade
	end
end

-- `at` as input positions are, from under the topbar, as AbsolutePosition is in every ScreenGui.
local function inside(gui: GuiObject, at: Vector3): boolean
	local from, size = gui.AbsolutePosition, gui.AbsoluteSize
	return at.X >= from.X and at.X <= from.X + size.X and at.Y >= from.Y and at.Y <= from.Y + size.Y
end

function Chat.start()
	local lobby = Workspace:GetAttribute("Role") == "Lobby"
	for _, class in { "ChatWindowConfiguration", "ChatInputBarConfiguration" } do
		local part = TextChatService:FindFirstChildOfClass(class)
		if part then
			(part :: any).Enabled = false
		end
	end
	-- Nothing stands behind the messages, so they get a dark edge to read over the world.
	local look = TextChatService:FindFirstChildOfClass("ChatWindowConfiguration")
	if look then
		TextChatService.OnChatWindowAdded = function()
			local properties = look:DeriveNewMessageProperties()
			properties.TextStrokeColor3 = Color3.new(0, 0, 0)
			properties.TextStrokeTransparency = 0.3
			return properties
		end
	end
	local playerGui = player:WaitForChild("PlayerGui")
	local screen = Instance.new("ScreenGui")
	screen.Name = "Chat"
	screen.ResetOnSpawn = false
	screen.IgnoreGuiInset = true
	screen.Parent = playerGui
	-- Over the menu but under its pages' popups in the lobby; over the shop and the end screen in a match.
	screen.DisplayOrder = if lobby then 12 else 32
	local grow = Instance.new("UIScale")
	grow.Parent = screen

	local holder = UiStyle.frame(screen, UDim2.fromOffset(WIDTH, HEIGHT), nil, Vector2.new(0, 1))
	holder.Name = "Holder"
	holder.BackgroundTransparency = 1

	-- The tabs' row, which comes and goes with the window.
	local group = Instance.new("CanvasGroup")
	group.Name = "Row"
	group.BackgroundTransparency = 1
	group.Size = UDim2.fromOffset(WIDTH, ROW_HEIGHT)
	group.GroupTransparency = 1
	group.Visible = false
	group.Parent = holder
	local row = Instance.new("UIListLayout")
	row.FillDirection = Enum.FillDirection.Horizontal
	row.VerticalAlignment = Enum.VerticalAlignment.Center
	row.SortOrder = Enum.SortOrder.LayoutOrder
	row.Padding = UDim.new(0, 6)
	row.Parent = group
	local rowPad = Instance.new("UIPadding")
	rowPad.PaddingLeft = UDim.new(0, LINE_X)
	rowPad.Parent = group
	local tabBar = bar(group, "Tabs", ROW_HEIGHT)
	tabBar.LayoutOrder = 1
	pad(tabBar, 3, 3)
	local notice = bar(group, "Notice", ROW_HEIGHT)
	notice.LayoutOrder = 2
	notice.Visible = false
	pad(notice, 14, 0)
	local noticeText = words(notice, "", WHITE, 1, TEXT_SIZE - 2)

	-- Where Roblox's line stands while the chat is gone: the key that brings it.
	local hint = bar(holder, "Hint", LINE_HEIGHT, "CanvasGroup") :: CanvasGroup
	hint.AnchorPoint = Vector2.new(0, 1)
	hint.Position = UDim2.fromOffset(LINE_X, HEIGHT - LINE_BOTTOM)
	hint.GroupTransparency = 1
	hint.Visible = false
	pad(hint, 14, 0)
	local touch = Touch.on()
	words(hint, if touch then "Tap to chat" else "Press Enter to chat", GREY, 1)

	local tabs: { [string]: Tab } = {}
	local unread: { [string]: boolean } = {}
	local active = "Own"
	local opened = false
	local release: (() -> ())? = nil
	local lastActivity = -math.huge
	local noticeUntil = -math.huge

	local function paint()
		anyUnread = false
		for key, tab in tabs do
			local on = key == active
			tab.button.TextColor3 = if on then WHITE else GREY
			tab.button.BackgroundTransparency = if on then LIT else 1
			tab.dot.Visible = unread[key] == true and not on
			anyUnread = anyUnread or tab.dot.Visible
		end
	end

	-- Whether he can write in the tab `key`: All unless ALL CHAT is off, his own always in a match and in the lobby only
	-- while he is in a party (ChatService makes none for him alone).
	local function usable(key: string): boolean
		if key == "All" then
			return allChat()
		end
		return not lobby or tabs.Own.window.Target ~= nil
	end

	-- Lights `key`, or the other tab if he cannot write in it.
	local function choose(key: string)
		if not usable(key) then
			key = if key == "Own" then "All" else "Own"
			if not usable(key) then
				return
			end
		end
		active = key
		unread[key] = nil
		paint()
	end

	local function makeTab(key: string, text: string, index: number)
		local button = Instance.new("TextButton")
		button.Name = key
		button.AutoButtonColor = false
		button.BackgroundColor3 = WHITE
		button.BackgroundTransparency = 1
		button.BorderSizePixel = 0
		button.AutomaticSize = Enum.AutomaticSize.X
		button.Size = UDim2.fromScale(0, 1)
		button.FontFace = FONT
		button.TextSize = TEXT_SIZE - 2
		button.TextColor3 = GREY
		button.Text = text
		button.LayoutOrder = index
		button.Parent = tabBar
		UiStyle.corner(button, UDim.new(0.5, 0))
		pad(button, 12, 0)
		local dot = UiStyle.frame(button, UDim2.fromOffset(7, 7), UDim2.new(1, 2, 0, 3), Vector2.new(1, 0))
		dot.BackgroundColor3 = DOT
		dot.Visible = false
		UiStyle.corner(dot, UDim.new(0.5, 0))
		local window = Instance.new("TextChannelWindow")
		window.Name = key .. "Window"
		window.Size = UDim2.fromOffset(WINDOW_WIDTH, WINDOW_HEIGHT)
		window.Position = UDim2.fromOffset(0, ROW_HEIGHT + ROW_GAP)
		-- Unseen behind the messages, but Roblox paints its typing line in it.
		window.BackgroundColor3 = BAR
		window.BackgroundTransparency = 1
		window.ZIndex = 5
		window.Visible = false
		window.Parent = holder
		tabs[key] = { button = button, dot = dot, window = window }
		button.Activated:Connect(function()
			if active ~= key then
				UiSound.play("Tab", 0.6)
				choose(key)
			end
		end)
	end
	makeTab("Own", if lobby then "Party" else "Team", 1)
	makeTab("All", "All", 2)
	paint()

	-- ChatService's channels stand in TextChatService itself.
	local channels = TextChatService
	local function resolve()
		local name = player:GetAttribute("ChatChannel")
		local found = {
			Own = if type(name) == "string" then channels:FindFirstChild(name) else nil,
			All = channels:FindFirstChild("All"),
		}
		for key, tab in tabs do
			local ch = found[key]
			local target = if ch and ch:IsA("TextChannel") then ch else nil
			if tab.window.Target ~= target then
				tab.window.Target = target
			end
		end
	end
	player:GetAttributeChangedSignal("ChatChannel"):Connect(resolve)
	channels.ChildAdded:Connect(resolve)
	channels.ChildRemoved:Connect(resolve)
	resolve()

	-- The tabs go with Roblox's window, which goes at once (owner, 2026-12-08).
	local fadeRow = fader(group, true)
	local fadeHint = fader(hint)

	local function open(key: string)
		if Preferences.get("Chat") == false or held > 0 then
			return
		end
		choose(key)
		if not usable(active) then
			return
		end
		lastActivity = os.clock()
		unseen = false
		if opened then
			return
		end
		opened = true
		release = HeroCamera.free()
	end

	local function close()
		if not opened then
			return
		end
		opened = false
		if release then
			release()
			release = nil
		end
		lastActivity = os.clock()
	end
	toggler = function()
		if opened then
			close()
		else
			open(active)
		end
	end

	-- When he last sent a message himself.
	local sentAt = -math.huge

	UserInputService.InputBegan:Connect(function(input, processed)
		local key = input.KeyCode
		if key == Enum.KeyCode.Return or key == Enum.KeyCode.KeypadEnter then
			-- Open, Enter closes it, Roblox's typing line holding it or not: with nothing sent it folds away at once
			-- (owner, 2026-12-08), with a message it stays to show it.
			if opened then
				local pressed = os.clock()
				close()
				task.delay(SENT_WAIT, function()
					if not opened and sentAt < pressed then
						lastActivity = -math.huge
					end
				end)
			elseif processed then
				return
			else
				local shift = UserInputService:IsKeyDown(Enum.KeyCode.LeftShift)
					or UserInputService:IsKeyDown(Enum.KeyCode.RightShift)
				open(if shift and allChat() then "All" else "Own")
			end
		elseif
			input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.MouseButton2
			or input.UserInputType == Enum.UserInputType.Touch
		then
			-- Where the mouse is free (the lobby), a click on the chat or its hint opens it as Enter does; so does a
			-- tap. A tap on its own button is that button's.
			for _, button in buttons do
				if button.Visible and inside(button, input.Position) then
					return
				end
			end
			local onChat = tabs[active].window.Visible and inside(holder, input.Position)
			local onHint = hint.Visible and inside(hint, input.Position)
			if onChat or onHint then
				if not opened then
					open(active)
				end
			elseif opened then
				close()
			end
		end
	end)

	TextChatService.MessageReceived:Connect(function(message: TextChatMessage)
		local key: string? = nil
		for k, tab in tabs do
			if message.TextChannel ~= nil and tab.window.Target == message.TextChannel then
				key = k
			end
		end
		if not key then
			return
		end
		lastActivity = os.clock()
		if key ~= active then
			unread[key] = true
			paint()
		end
		local source = message.TextSource
		if source and source.UserId == player.UserId then
			sentAt = os.clock()
			if opened then
				task.defer(close)
			end
		elseif touch and not opened then
			unseen = true
		end
	end)

	task.spawn(function()
		local remote = ReplicatedStorage:WaitForChild("Net"):WaitForChild("Chat", 30)
		if not remote or not remote:IsA("RemoteEvent") then
			return
		end
		event = remote
		remote.OnClientEvent:Connect(function(kind: string, value: any)
			if kind == "Tab" and (value == "Own" or value == "All") then
				choose(value)
				lastActivity = os.clock()
			elseif kind == "Muted" and type(value) == "table" then
				table.clear(muted)
				for _, id in value do
					if type(id) == "number" then
						muted[id] = true
					end
				end
			elseif kind == "Notice" and type(value) == "string" then
				noticeText.Text = value
				noticeUntil = os.clock() + NOTICE
				lastActivity = os.clock()
			end
		end)
	end)

	local glide: Vector2? = nil
	RunService.RenderStepped:Connect(function(dt: number)
		local camera = Workspace.CurrentCamera
		local on = Preferences.get("Chat") ~= false and held == 0
		if not on and opened then
			close()
		end
		-- Studio's attack videos have nothing on the screen (client init).
		if Workspace:GetAttribute("TestReel") ~= nil or not camera then
			return
		end
		screen.Enabled = on
		if not usable(active) then
			choose(active)
		end
		for key, tab in tabs do
			tab.button.Visible = usable(key)
		end
		notice.Visible = os.clock() < noticeUntil
		local writable = usable(active)
		local showing = opened or (not touch and os.clock() - lastActivity < QUIET)
		fadeRow(showing)
		-- In a match by touch the chat's button stands in for the hint.
		fadeHint(not showing and writable and (lobby or not touch))
		for key, tab in tabs do
			tab.window.Visible = showing and key == active and writable
		end

		local fit = UiStyle.fit()
		local scale = math.max(1, fit)
		grow.Scale = scale
		local view = camera.ViewportSize
		-- AbsolutePosition counts from under the topbar, the viewport from the screen's top.
		local inset = GuiService:GetGuiInset().Y
		local x, bottom
		local hud = playerGui:FindFirstChild("Hud")
		local touchHud = if touch then playerGui:FindFirstChild("TouchHud") else nil
		local tops = touchHud and touchHud:FindFirstChild("Top")
		local beside = tops and tops:FindFirstChild("Emote")
		if lobby then
			x = LOBBY_X * fit
			bottom = LOBBY_FOOT * fit - LINE_BOTTOM * scale
		elseif beside and beside:IsA("GuiObject") then
			-- By touch in the top right over the attacks, left of TouchHud's round buttons, its top level with the second's.
			x = beside.AbsolutePosition.X - GAP * fit - WIDTH * scale + LINE_X * scale
			bottom = view.Y - (beside.AbsolutePosition.Y + inset) - HEIGHT * scale
		else
			local panel = hud and hud:FindFirstChild("PlayerPanel")
			local top = if panel and panel:IsA("GuiObject")
				then panel.AbsolutePosition.Y + inset
				else view.Y - 160 * fit
			x = if panel and panel:IsA("GuiObject") then panel.AbsolutePosition.X else 24 * fit
			for _, name in { "BoostTimer", "KeyTimer" } do
				local pill = hud and hud:FindFirstChild(name)
				if pill and pill:IsA("GuiObject") and pill.Visible then
					top = math.min(top, pill.AbsolutePosition.Y + inset)
				end
			end
			bottom = view.Y - top + GAP * fit
		end
		-- Its bars' left edge, not the window's, stands on `x`: in line with the panel and the pills under it.
		local goal = Vector2.new(x - LINE_X * scale, bottom)
		glide = if glide then glide:Lerp(goal, math.min(1, dt * GLIDE)) else goal
		local at = glide :: Vector2
		holder.Position = UDim2.new(0, at.X / scale, 1, -at.Y / scale)
		-- Roblox draws its window over every screen, the gauntlet's too.
		local window = tabs[active].window
		local mouse = UserInputService:GetMouseLocation()
		Pointer.overRoblox(on and window.Visible and inside(window, Vector3.new(mouse.X, mouse.Y - inset, 0)))
	end)
end

return Chat
