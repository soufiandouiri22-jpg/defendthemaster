-- A hero's attacks shown in a card beside a hero under the mouse (owner, 2026-12-01, after League of Legends' champion
-- previews): his video (Config.Heroes[hero].Preview: one recording of his attacks one after another, Studio's
-- TestReel) loops over the top with no sound, and under it his name, his role and his five abilities, the one
-- the video is showing lit in gold. Before his video is uploaded, his portrait, and the abilities lit one after
-- another. On touch a finger held on the hero opens it, and letting go closes it.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Assets = require(ReplicatedStorage.Shared.Assets)
local Config = require(ReplicatedStorage.Shared.Config)
local Touch = require(script.Parent.Touch)
local UiStyle = require(script.Parent.UiStyle)
local Widgets = require(script.Parent.Widgets)

local HeroPreview = {}

local C = UiStyle.Colors
local W = Widgets.Colors
local KEYS = { "M1", "M2", "E", "R", "Dash" }
-- On touch the buttons' names (TouchHud) stand for the mouse and the keys.
local LABELS = Touch.either({ Dash = "SHIFT" }, { M1 = "ATTACK", Dash = "DASH" })
-- Each key as the line under the video names it.
local KEY_NAMES = Touch.either(
	{ M1 = "LEFT CLICK", M2 = "RIGHT CLICK", Dash = "SHIFT" } :: { [string]: string },
	{ M1 = "ATTACK", Dash = "DASH" }
)
local MOUSE = Touch.either({ M1 = Assets.MouseLeft, M2 = Assets.MouseRight } :: { [string]: string }, {})
-- The card in reference pixels: its width, the margin round what is in it, the name over the video, the line under it
-- (two lines of text), the ability icons and the gap to what it stands beside.
local WIDTH = 600
local MARGIN = 12
local NAME_H = 46
local VIDEO_H = (WIDTH - 2 * MARGIN) * 9 / 16
local LINE_H = 56
local ICON = 66
local GAP = 16
local VIDEO_Y = MARGIN + NAME_H + 6
local LINE_Y = VIDEO_Y + VIDEO_H + 10
local ROW_Y = LINE_Y + LINE_H + 8
local HEIGHT = ROW_Y + ICON + 34 + MARGIN
-- How long the mouse rests on a hero before his card opens, always (owner, 2026-12-02: 1 s is fine); how long before
-- that it is made off the screen, its video playing, so that it comes in with his video's picture and not before it
-- (owner, 2026-12-02); how far the video must have played in it by then; the longest the card then waits for a video
-- that won't play; and each ability lit without a video. In seconds.
local DELAY = 1
local LEAD = 0.5
local PLAYED = 0.1
local VIDEO_WAIT = 3
local STEP = 3
-- Off the screen: where a card is made.
local AWAY = UDim2.fromOffset(-5000, -5000)

local open: { close: () -> () }? = nil

-- Each hero's video, made when the menu starts (HeroPreview.start) and paused at his stretch's start: loading it and
-- going to a second take it about 2 s. Kept as one pixel in the screen's corner under everything, not off it: a video
-- never drawn yet comes in a moment after its card the first time (owner, 2026-12-02). `shown` while a card holds it.
local videos: { [string]: { frame: VideoFrame, shown: boolean } } = {}
local shelf: ScreenGui? = nil

-- Takes `hero`'s video back to its pixel, to the start of his stretch, and pauses it once it plays there.
local function rewind(hero: string)
	local entry = videos[hero]
	local from = Config.Heroes[hero].Preview.From or 0
	entry.shown = false
	entry.frame.Size = UDim2.fromOffset(1, 1)
	entry.frame.Position = UDim2.new(1, -1, 1, -1)
	entry.frame.Parent = shelf
	task.spawn(function()
		local v = entry.frame
		while not v.IsLoaded do
			task.wait()
		end
		if entry.shown then
			return
		end
		v.TimePosition = from
		v:Play()
		local asked = os.clock()
		while v.TimePosition <= from + 0.02 and os.clock() - asked < 10 and not entry.shown do
			task.wait()
		end
		if not entry.shown then
			v:Pause()
		end
	end)
end

local function prepare(hero: string)
	local preview = Config.Heroes[hero].Preview
	if videos[hero] or not (preview and preview.Video) then
		return
	end
	if not shelf then
		local gui = Instance.new("ScreenGui")
		gui.Name = "HeroPreviewVideos"
		gui.ResetOnSpawn = false
		gui.DisplayOrder = -100
		gui.Parent = (Players.LocalPlayer :: Player):WaitForChild("PlayerGui")
		shelf = gui
	end
	local v = Instance.new("VideoFrame")
	v.Name = hero
	v.Size = UDim2.fromScale(1, 1)
	v.BackgroundTransparency = 1
	v.Video = preview.Video
	v.Looped = preview.Length == nil
	v.Volume = 0
	UiStyle.corner(v, 10)
	videos[hero] = { frame = v, shown = false }
	rewind(hero)
end

-- Which of KEYS the video shows at `t` seconds into it (`starts`: each key's first second in it).
local function showing(starts: { [string]: number }, t: number): string
	local current = KEYS[1]
	for _, key in KEYS do
		local start = starts[key]
		if start and t >= start and start >= (starts[current] or 0) then
			current = key
		end
	end
	return current
end

type Card = {
	-- Whether its video has played PLAYED seconds in it, so that its picture is his (always without a video).
	playing: () -> boolean,
	-- Puts it on the screen.
	reveal: () -> (),
	close: () -> (),
}

-- The card of `hero`, made off the screen; revealed beside `anchor`: right of it when there is room, else left, level
-- with its middle, inside the screen.
local function show(anchor: GuiObject, hero: string): Card
	local settings = Config.Heroes[hero]
	local preview = settings.Preview
	local holder = Widgets.popup(anchor, "HeroPreview")
	local screen = holder.Parent :: ScreenGui
	local scale = (screen:FindFirstChildOfClass("UIScale") :: UIScale).Scale
	local camera = workspace.CurrentCamera
	local room = (if camera then camera.ViewportSize else Vector2.new(1920, 1080)) / scale
	-- AbsolutePosition counts from under the top bar, the card's ScreenGui from the screen's top.
	local at = (anchor.AbsolutePosition + GuiService:GetGuiInset()) / scale
	local size = anchor.AbsoluteSize / scale
	local x = at.X + size.X + GAP
	if x + WIDTH > room.X - GAP then
		x = at.X - GAP - WIDTH
	end
	local y = math.clamp(at.Y + size.Y / 2 - HEIGHT / 2, GAP, room.Y - HEIGHT - GAP)

	local card = UiStyle.frame(holder, UDim2.fromOffset(WIDTH, HEIGHT), AWAY)
	card.Name = "Card"
	card.Active = false
	UiStyle.corner(card, 16)
	UiStyle.gradient(card, W.Brown, W.BrownDark)
	UiStyle.stroke(card, C.Gold, 4)

	local name = Widgets.label(card, string.upper(hero), 40, C.Cream, "Left", C.Edge)
	name.Size = UDim2.fromOffset(WIDTH / 2, NAME_H)
	name.Position = UDim2.fromOffset(MARGIN + 6, MARGIN)
	local role =
		Widgets.label(card, string.upper(settings.Role or ""), 26, Widgets.roleColour(settings.Role), "Right", C.Edge)
	role.Size = UDim2.fromOffset(WIDTH / 2 - MARGIN - 6, NAME_H)
	role.Position = UDim2.fromOffset(WIDTH / 2, MARGIN)

	local frame = UiStyle.frame(card, UDim2.fromOffset(WIDTH - 2 * MARGIN, VIDEO_H), UDim2.fromOffset(MARGIN, VIDEO_Y))
	frame.BackgroundColor3 = Color3.new(0, 0, 0)
	frame.ClipsDescendants = true
	UiStyle.corner(frame, 10)
	-- His stretch of a video shared with other heroes (Config's PREVIEWS_1), back to its start at its end. Played
	-- from where it is (prepare): after a jump TimePosition tells the new second at once, the picture about 2 s
	-- later, when the second starts going on.
	local entry = videos[hero]
	local video = entry and entry.frame
	local from = preview and preview.From or 0
	local length = preview and preview.Length
	local base = from
	if entry and video then
		entry.shown = true
		base = math.max(video.TimePosition, from)
		video.Size = UDim2.fromScale(1, 1)
		video.Position = UDim2.new()
		video.Parent = frame
		video:Play()
	else
		local picture = Widgets.portrait(frame, hero, UDim2.fromScale(1, 1), nil, true)
		picture.ScaleType = Enum.ScaleType.Crop
		UiStyle.corner(picture, 10)
		local soon = Widgets.label(frame, "PREVIEW COMING SOON", 26, C.Cream, nil, C.Edge)
		soon.Size = UDim2.new(1, 0, 0, 34)
		soon.Position = UDim2.new(0, 0, 1, -46)
	end
	local edge = UiStyle.frame(frame, UDim2.fromScale(1, 1))
	edge.BackgroundTransparency = 1
	UiStyle.corner(edge, 10)
	UiStyle.stroke(edge, C.Edge, 3)

	-- What the ability being shown does: its key in gold, then its line.
	local explain = Widgets.label(card, "", 22, C.Cream, nil, C.Edge)
	explain.Size = UDim2.fromOffset(WIDTH - 2 * MARGIN - 20, LINE_H)
	explain.Position = UDim2.fromOffset(MARGIN + 10, LINE_Y)
	explain.TextWrapped = true
	explain.RichText = true

	local row = UiStyle.frame(card, UDim2.new(1, 0, 0, ICON + 34), UDim2.fromOffset(0, ROW_Y))
	row.BackgroundTransparency = 1
	Widgets.list(row, "Horizontal", 22).HorizontalAlignment = Enum.HorizontalAlignment.Center
	local slots: { [string]: { box: Frame, stroke: UIStroke, grow: UIScale, icon: ImageLabel } } = {}
	for i, key in KEYS do
		local slot = UiStyle.frame(row, UDim2.fromOffset(ICON + 8, ICON + 34))
		slot.BackgroundTransparency = 1
		slot.LayoutOrder = i
		local box = UiStyle.frame(slot, UDim2.fromOffset(ICON, ICON), UDim2.fromOffset(4, 2))
		UiStyle.corner(box, 10)
		UiStyle.gradient(box, Color3.fromRGB(60, 44, 70), Color3.fromRGB(24, 18, 30))
		local stroke = UiStyle.stroke(box, C.Edge, 3)
		local grow = Instance.new("UIScale")
		grow.Parent = box
		local icon = Instance.new("ImageLabel")
		icon.BackgroundTransparency = 1
		icon.Size = UDim2.new(1, -8, 1, -8)
		icon.Position = UDim2.fromOffset(4, 4)
		icon.Image = settings.Icons and settings.Icons[key] or ""
		icon.Parent = box
		UiStyle.corner(icon, 8)
		if MOUSE[key] then
			local mouse = Instance.new("ImageLabel")
			mouse.BackgroundTransparency = 1
			mouse.Image = MOUSE[key]
			mouse.ScaleType = Enum.ScaleType.Fit
			mouse.Size = UDim2.new(1, 0, 0, 28)
			mouse.Position = UDim2.fromOffset(0, ICON + 6)
			mouse.Parent = slot
		else
			local keyText = Widgets.label(slot, LABELS[key] or key, 22, C.Cream, nil, C.Edge)
			keyText.Size = UDim2.new(1, 0, 0, 26)
			keyText.Position = UDim2.fromOffset(0, ICON + 6)
		end
		slots[key] = { box = box, stroke = stroke, grow = grow, icon = icon }
	end

	local lit: string? = nil
	local function light(key: string)
		if key == lit then
			return
		end
		lit = key
		for other, slot in slots do
			local on = other == key
			slot.stroke.Color = if on then C.Xp else C.Edge
			slot.stroke.Thickness = if on then 4 else 3
			Widgets.tween(slot.grow, 0.12, { Scale = if on then 1.12 else 1 })
			Widgets.tween(slot.icon, 0.12, { ImageTransparency = if on then 0 else 0.45 })
		end
		local text = preview and preview.Lines and preview.Lines[key]
		explain.Text = if text
			then `<font color="#{C.Xp:ToHex()}">{KEY_NAMES[key] or key}</font>  -  {string.upper(text)}`
			else ""
	end
	light(KEYS[1])
	local started = os.clock()
	local played = video == nil
	local beat = RunService.RenderStepped:Connect(function()
		if video and length then
			local t = video.TimePosition
			if t < from - 0.1 or t >= from + length or not video.Playing then
				video.TimePosition = from
				video:Play()
				base = from
			end
		end
		if video and not played and video.TimePosition >= base + PLAYED then
			played = true
		end
		if video and preview.Starts then
			light(showing(preview.Starts, video.TimePosition - from))
		else
			light(KEYS[math.floor((os.clock() - started) / STEP) % #KEYS + 1])
		end
	end)

	return {
		playing = function()
			return played
		end,
		reveal = function()
			card.Position = UDim2.fromOffset(x, y)
		end,
		close = function()
			beat:Disconnect()
			if entry then
				rewind(hero)
			end
			holder:Destroy()
		end,
	}
end

-- Makes every hero's video, so that each is ready by the time his card first opens.
function HeroPreview.start()
	for hero in Config.Heroes do
		prepare(hero)
	end
end

-- Opens the card of `hero` while the mouse rests on `button`, DELAY seconds after it came there and not before his
-- video plays in it (VIDEO_WAIT seconds later at most), closes it when the mouse leaves or the button goes. Nothing
-- for a hero without a Preview.
function HeroPreview.attach(button: GuiObject, hero: string)
	if not (Config.Heroes[hero] and Config.Heroes[hero].Preview) then
		return
	end
	prepare(hero)
	local token = 0
	local mine: { close: () -> () }? = nil
	local function shut()
		token += 1
		if mine then
			mine.close()
		end
	end
	local function rest()
		token += 1
		local this = token
		local entered = os.clock()
		task.delay(DELAY - LEAD, function()
			if this ~= token or mine or not button:IsDescendantOf(game) or not button.Visible then
				return
			end
			if open then
				open.close()
			end
			local card = show(button, hero)
			local entry = {}
			entry.close = function()
				if mine == entry then
					mine = nil
				end
				if open == entry then
					open = nil
				end
				card.close()
			end
			mine, open = entry, entry
			-- Revealed in RenderStepped, so in a frame that draws the video's picture as well.
			local pending: RBXScriptConnection
			pending = RunService.RenderStepped:Connect(function()
				if mine ~= entry then
					pending:Disconnect()
					return
				end
				local since = os.clock() - entered
				if since >= DELAY and (card.playing() or since >= DELAY + VIDEO_WAIT) then
					pending:Disconnect()
					card.reveal()
				end
			end)
		end)
	end
	if Touch.on() then
		-- A finger held on the hero is the mouse resting on him; a tap still picks him.
		button.InputBegan:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.Touch then
				rest()
			end
		end)
		button.InputEnded:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.Touch then
				shut()
			end
		end)
	else
		button.MouseEnter:Connect(rest)
		button.MouseLeave:Connect(shut)
	end
	button.Destroying:Connect(shut)
end

return HeroPreview
