-- The match's controls by touch (Touch.on), after League of Legends: Wild Rift's, in the HUD's own look, on top of the
-- same gameplay as with a mouse and keys (HeroControls, HeroCamera); where each button stands is TouchLayout's.
-- * The left thumb walks: the joystick comes where it lands in the lower left (or stays put, the settings' JOYSTICK)
--   and moves the hero as WASD does, relative to the camera.
-- * A finger dragged anywhere else turns the camera, as the mouse does, at the settings' TOUCH CAMERA SPEED.
-- * The right thumb fights: the big attack button swings the combo and keeps swinging while held (through a scope it
--   fires); M2, E and the ultimate R round it are tapped to cast at once (TouchAim's aim help picks the foe), or held
--   to aim with their indicator and let go to cast, the finger turning the camera as it drags; let go on the cancel
--   ring above them, the ability is not cast. Dragging the attack button turns the camera too. Dash, jump and the
--   potion are tapped. Every button shows its cooldown and its rank's pips, and a gold "+" over an ability while a
--   point may go there raises it (AbilityBar.upgrade, as the keys 1, 2, 3).
-- * The top right has the scoreboard, the emote wheel and the chat; a tap on the coins (Hud's dock, left of the bag)
--   opens the armory where it may be opened, and the quick buy right of the bag buys his build's next item
--   (Shop.nextItem).
-- All of it is gone while a menu has the camera (the armory, the emote wheel, the versus and end screens) and before
-- the match starts; the fight's buttons while his hero is dead.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local AbilityBar = require(script.Parent.AbilityBar)
local Assets = require(ReplicatedStorage.Shared.Assets)
local Chat = require(script.Parent.Chat)
local Config = require(ReplicatedStorage.Shared.Config)
local EmoteControls = require(script.Parent.EmoteControls)
local HeroCamera = require(script.Parent.HeroCamera)
local HeroControls = require(script.Parent.HeroControls)
local Hud = require(script.Parent.Hud)
local ItemBar = require(script.Parent.ItemBar)
local Items = require(ReplicatedStorage.Shared.Items)
local Leveling = require(ReplicatedStorage.Shared.Leveling)
local Preferences = require(script.Parent.Preferences)
local Scoreboard = require(script.Parent.Scoreboard)
local Shop = require(script.Parent.Shop)
local Touch = require(script.Parent.Touch)
local TouchAim = require(script.Parent.TouchAim)
local TouchLayout = require(script.Parent.TouchLayout)
local UiSound = require(script.Parent.UiSound)
local UiStyle = require(script.Parent.UiStyle)

local TouchHud = {}

local C = UiStyle.Colors
local player = Players.LocalPlayer

-- The buttons of the right thumb and the attack key each presses.
local BUTTONS = { "Attack", "M2", "E", "R", "Dash", "Jump", "Potion" }
local KEY_OF = { Attack = "M1", M2 = "M2", E = "E", R = "R", Dash = "Dash" }
-- A finger let go sooner than TAP_TIME seconds after it came, and moved less than TAP_MOVE points, tapped.
local TAP_TIME, TAP_MOVE = 0.2, 14
-- The joystick takes a finger that lands left of this share of the screen and under this share of it (over it the
-- top left's minimap and coins are); its knob's size against its base, and the share of its reach that does nothing.
local STICK_RIGHT, STICK_TOP = 0.42, 0.45
local KNOB, DEAD = 0.42, 0.12
-- The cancel ring while an ability is aimed, from the bottom right as the buttons are.
local CANCEL = { left = false, x = 300, y = 720, size = 140 }
-- The small buttons in the top right: from the right and from the top, their size and the gap between them.
local TOP_X, TOP_Y, TOP_SIZE, TOP_GAP = 70, 230, 100, 18
-- The "+" over an ability, and its rank's pips under it.
local PLUS, PIP, PIP_STEP = 88, 14, 18
local READY = Color3.fromRGB(255, 226, 120)
local CANCEL_RED = Color3.fromRGB(214, 58, 44)
-- The match's phases with no fight to control.
local IDLE = { Waiting = true, Draft = true, Ready = true, Ended = true }

type Button = {
	id: string,
	ring: Frame,
	face: Frame,
	stroke: UIStroke,
	icon: ImageLabel?,
	shade: Frame?,
	seconds: TextLabel?,
	pips: { Frame },
	plus: TextButton?,
	count: TextLabel?,
}

type Finger = {
	role: string,
	id: string?,
	start: Vector2,
	last: Vector2,
	began: number,
	aimed: boolean,
}

local function hero(): any
	local character = player.Character
	return character and Config.Heroes[character:GetAttribute("Hero") or ""]
end

local function alive(): boolean
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	return humanoid ~= nil and humanoid.Health > 0
end

-- Whether `at` (as input positions are) lies on `gui`'s circle, `slack` times its size.
local function onDisc(gui: GuiObject, at: Vector2, slack: number): boolean
	local middle = gui.AbsolutePosition + gui.AbsoluteSize / 2
	return gui.Visible and (at - middle).Magnitude <= gui.AbsoluteSize.X / 2 * slack
end

local function button(parent: Instance, id: string, spot: TouchLayout.Spot): Button
	local ring, face = TouchLayout.disc(parent, id, spot.size)
	ring.Position = TouchLayout.position(spot)
	local b: Button = {
		id = id,
		ring = ring,
		face = face,
		stroke = ring:FindFirstChildOfClass("UIStroke") :: UIStroke,
		pips = {},
	}
	if id == "Jump" then
		local arrow = TouchLayout.icon(face, Assets.TutorialEdgeArrow)
		arrow.Size = UDim2.fromScale(0.6, 0.6)
	elseif id == "Potion" then
		b.icon = TouchLayout.icon(face, Config.Items.HealthPotion.Icon)
		local badge = UiStyle.frame(ring, UDim2.fromOffset(44, 40), UDim2.new(1, -4, 1, -4), Vector2.one)
		badge.BackgroundColor3 = Color3.fromRGB(44, 30, 20)
		badge.ZIndex = 5
		UiStyle.corner(badge, 10)
		UiStyle.stroke(badge, C.Gold, 2)
		local count = UiStyle.text(badge, "0", 28, C.Cream)
		count.Size = UDim2.fromScale(1, 1)
		count.ZIndex = 6
		b.count = count
	else
		b.icon = TouchLayout.icon(face, "")
		-- The cooldown: a dark disc over the face that shrinks to its middle as it runs out.
		local shade = UiStyle.frame(face, UDim2.fromScale(0, 0), UDim2.fromScale(0.5, 0.5), Vector2.new(0.5, 0.5))
		shade.Name = "Cooldown"
		shade.BackgroundColor3 = Color3.new(0, 0, 0)
		shade.BackgroundTransparency = 0.35
		shade.ZIndex = 3
		UiStyle.corner(shade, UDim.new(0.5, 0))
		b.shade = shade
		local seconds = TouchLayout.word(face, "", math.floor(spot.size * 0.3))
		b.seconds = seconds
	end
	local key = KEY_OF[id]
	if key and table.find(Config.Progress.Upgrades, key) then
		local most = Config.Progress.MaxRank
		for i = 1, most do
			local along = (i - (most + 1) / 2) * PIP_STEP
			local pip =
				UiStyle.frame(ring, UDim2.fromOffset(PIP, PIP), UDim2.new(0.5, along, 1, 10), Vector2.new(0.5, 0))
			UiStyle.corner(pip, UDim.new(0.5, 0))
			UiStyle.stroke(pip, C.Edge, 1.5)
			table.insert(b.pips, pip)
		end
		local plus = Instance.new("TextButton")
		plus.Name = "Raise"
		plus.Text = ""
		plus.AutoButtonColor = false
		plus.AnchorPoint = Vector2.new(0.5, 1)
		plus.Position = UDim2.new(0.5, 0, 0, -8)
		plus.Size = UDim2.fromOffset(PLUS, PLUS)
		plus.BackgroundColor3 = Color3.new(1, 1, 1)
		plus.Visible = false
		plus.ZIndex = 7
		plus.Parent = ring
		UiStyle.corner(plus, UDim.new(0.5, 0))
		UiStyle.gradient(plus, Color3.fromRGB(255, 226, 120), Color3.fromRGB(226, 150, 30))
		UiStyle.stroke(plus, Color3.fromRGB(255, 244, 200), 3)
		local mark = UiStyle.text(plus, "+", 72, C.Cream, C.Edge)
		mark.Size = UDim2.fromScale(1, 1)
		mark.Position = UDim2.fromOffset(0, -3)
		mark.ZIndex = 8
		plus.Activated:Connect(function()
			AbilityBar.upgrade(key)
		end)
		b.plus = plus
	end
	return b
end

-- A small round button in the top right, `index` from the top.
local function topButton(parent: Instance, name: string, index: number): (ImageButton, Frame)
	local b = Instance.new("ImageButton")
	b.Name = name
	b.AutoButtonColor = false
	b.BackgroundColor3 = Color3.new(1, 1, 1)
	b.AnchorPoint = Vector2.new(0.5, 0.5)
	b.Size = UDim2.fromOffset(TOP_SIZE, TOP_SIZE)
	b.Position = UDim2.new(1, -TOP_X, 0, TOP_Y + (index - 1) * (TOP_SIZE + TOP_GAP))
	b.Parent = parent
	UiStyle.corner(b, UDim.new(0.5, 0))
	UiStyle.gradient(b, Color3.fromRGB(96, 66, 40), Color3.fromRGB(44, 28, 16))
	UiStyle.stroke(b, C.Gold, 3)
	local inside = UiStyle.frame(b, UDim2.fromScale(0.62, 0.62), UDim2.fromScale(0.5, 0.5), Vector2.new(0.5, 0.5))
	inside.BackgroundTransparency = 1
	b.Activated:Connect(function()
		UiSound.play("Pick", 0.6)
	end)
	return b, inside
end

local function picture(parent: Instance, image: string): ImageLabel
	local icon = Instance.new("ImageLabel")
	icon.BackgroundTransparency = 1
	icon.Image = image
	icon.ScaleType = Enum.ScaleType.Fit
	icon.Size = UDim2.fromScale(1, 1)
	icon.Parent = parent
	return icon
end

-- The chat's sign: a speech bubble with three dots, its body and tail together in the middle of `parent`.
local function bubble(parent: Frame)
	local body = UiStyle.frame(parent, UDim2.fromScale(1, 0.64), UDim2.fromScale(0, 0.1))
	body.BackgroundColor3 = C.Cream
	UiStyle.corner(body, UDim.new(0.4, 0))
	local tail = UiStyle.frame(parent, UDim2.fromScale(0.24, 0.24), UDim2.fromScale(0.32, 0.72), Vector2.new(0.5, 0.5))
	tail.BackgroundColor3 = C.Cream
	tail.Rotation = 45
	for i = 1, 3 do
		local dot = UiStyle.frame(body, UDim2.fromScale(0.14, 0.2), UDim2.fromScale(0.25 * i, 0.5), Vector2.one / 2)
		dot.BackgroundColor3 = C.Edge
		UiStyle.corner(dot, UDim.new(0.5, 0))
	end
end

-- The coins' tap that opens the armory, and the quick buy right of the bag: the next item's icon and price, lit while
-- it can be bought.
local function quickBuy(): (() -> ())?
	local coins = Hud.coins()
	if not coins then
		return nil
	end
	local open = Instance.new("TextButton")
	open.Name = "OpenShop"
	open.Text = ""
	open.BackgroundTransparency = 1
	open.Size = UDim2.fromScale(1, 1)
	open.ZIndex = 5
	open.Parent = coins
	open.Activated:Connect(function()
		if player:GetAttribute("AtShop") == true then
			Shop.toggle()
		else
			UiSound.play("Denied")
		end
	end)
	-- Right of the bag, as the coins are left of it (Hud.dock): the item, its price and BUY.
	local at, anchor = Hud.dock("Buy")
	local card = Instance.new("TextButton")
	card.Name = "QuickBuy"
	card.Text = ""
	card.AutoButtonColor = false
	card.BackgroundColor3 = Color3.new(1, 1, 1)
	card.Size = UDim2.fromOffset(Hud.DOCK.card, Hud.DOCK.height)
	card.Position = at
	card.AnchorPoint = anchor
	card.Parent = coins.Parent
	UiStyle.shrink(card, Hud.DOCK.scale)
	UiStyle.corner(card, 18)
	local fill = UiStyle.gradient(card, Color3.fromRGB(252, 240, 210), Color3.fromRGB(226, 200, 150))
	local edge = UiStyle.stroke(card, C.GoldDark, 3)
	local icon = Instance.new("ImageLabel")
	icon.BackgroundTransparency = 1
	icon.ScaleType = Enum.ScaleType.Fit
	icon.Size = UDim2.fromOffset(64, 64)
	icon.AnchorPoint = Vector2.new(0, 0.5)
	icon.Position = UDim2.new(0, 8, 0.5, 0)
	icon.Parent = card
	local price = UiStyle.text(card, "", 30, C.Ink)
	price.Size = UDim2.new(1, -80, 0, 40)
	price.Position = UDim2.fromOffset(76, 10)
	local caption = UiStyle.text(card, "BUY", 22, C.GoldDark)
	caption.Size = UDim2.new(1, -80, 0, 26)
	caption.Position = UDim2.fromOffset(76, 52)
	local shown: string? = nil
	card.Activated:Connect(function()
		if shown then
			Shop.quickBuy(shown)
		end
	end)
	return function()
		local id = Shop.nextItem()
		shown = id
		card.Visible = id ~= nil
		if not id then
			return
		end
		local cost = Items.price(player, id)
		local can = Items.check(player, id) and player:GetAttribute("AtShop") == true
		icon.Image = Config.Items[id].Icon
		price.Text = UiStyle.thousands(cost)
		fill.Color = if can
			then ColorSequence.new(Color3.fromRGB(255, 226, 120), Color3.fromRGB(226, 150, 30))
			else ColorSequence.new(Color3.fromRGB(252, 240, 210), Color3.fromRGB(226, 200, 150))
		edge.Color = if can then Color3.fromRGB(255, 244, 200) else C.GoldDark
		caption.TextColor3 = if can then C.Ink else C.GoldDark
		icon.ImageTransparency = if can then 0 else 0.35
	end
end

function TouchHud.start()
	if not Touch.on() then
		return
	end
	local playerGui = player:WaitForChild("PlayerGui")
	local gui = Instance.new("ScreenGui")
	gui.Name = "TouchHud"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.Parent = playerGui
	-- Over the HUD and the scope (the ultimate's button fires through it), under the tips, the armory and every screen
	-- over the match.
	gui.DisplayOrder = 7
	Touch.scaled(gui)
	TouchAim.start(gui)
	local fight = Instance.new("Frame")
	fight.Name = "Fight"
	fight.BackgroundTransparency = 1
	fight.Size = UDim2.fromScale(1, 1)
	fight.Parent = gui
	local tops = Instance.new("Frame")
	tops.Name = "Top"
	tops.BackgroundTransparency = 1
	tops.Size = UDim2.fromScale(1, 1)
	tops.Parent = gui

	-- The joystick: its base and knob, faint where it waits.
	local base = UiStyle.frame(fight, UDim2.new(), nil, Vector2.new(0.5, 0.5))
	base.Name = "Joystick"
	base.BackgroundColor3 = Color3.fromRGB(44, 28, 16)
	base.BackgroundTransparency = 0.45
	UiStyle.corner(base, UDim.new(0.5, 0))
	local baseEdge = UiStyle.stroke(base, C.Gold, 4)
	local knob = UiStyle.frame(base, UDim2.fromScale(KNOB, KNOB), UDim2.fromScale(0.5, 0.5), Vector2.new(0.5, 0.5))
	knob.Name = "Knob"
	UiStyle.corner(knob, UDim.new(0.5, 0))
	UiStyle.gradient(knob, C.Gold, C.GoldDark)
	UiStyle.stroke(knob, C.Edge, 3)

	local buttons: { [string]: Button } = {}
	for _, id in BUTTONS do
		buttons[id] = button(fight, id, TouchLayout.spot(id))
	end
	local cancel, cancelFace = TouchLayout.disc(fight, "Cancel", CANCEL.size)
	cancel.Position = TouchLayout.position(CANCEL :: any)
	cancel.Visible = false
	local cancelFill = cancelFace:FindFirstChildOfClass("UIGradient") :: UIGradient
	TouchLayout.word(cancelFace, "X", 64)
	local cancelLabel = UiStyle.text(cancel, "CANCEL", 26, C.Cream, C.Edge)
	cancelLabel.Size = UDim2.new(1, 40, 0, 30)
	cancelLabel.Position = UDim2.new(0, -20, 1, 6)

	-- Where the joystick waits and how big it is, the buttons where the layout has them now.
	local stickSpot = TouchLayout.spot("Joystick")
	local function place()
		stickSpot = TouchLayout.spot("Joystick")
		base.Size = UDim2.fromOffset(stickSpot.size, stickSpot.size)
		base.Position = TouchLayout.position(stickSpot)
		for id, b in buttons do
			local spot = TouchLayout.spot(id)
			b.ring.Position = TouchLayout.position(spot)
			b.ring.Size = UDim2.fromOffset(spot.size, spot.size)
		end
	end
	place()
	Preferences.onChanged(place)

	local scoreButton, scoreInside = topButton(tops, "Scoreboard", 1)
	picture(scoreInside, Assets.MenuTrophy)
	scoreButton.Activated:Connect(Scoreboard.toggle)
	local emoteButton, emoteInside = topButton(tops, "Emote", 2)
	picture(emoteInside, Assets.MenuEmote)
	emoteButton.Activated:Connect(EmoteControls.tap)
	local chatButton, chatInside = topButton(tops, "Chat", 3)
	bubble(chatInside)
	Chat.button(chatButton)
	local chatDot = UiStyle.frame(chatButton, UDim2.fromOffset(26, 26), UDim2.new(1, -4, 0, 4), Vector2.new(1, 0))
	chatDot.BackgroundColor3 = Color3.fromRGB(255, 96, 72)
	chatDot.ZIndex = 3
	UiStyle.corner(chatDot, UDim.new(0.5, 0))
	UiStyle.stroke(chatDot, C.Edge, 2)

	local updateQuick: (() -> ())? = nil
	task.spawn(function()
		while not Hud.coins() do
			task.wait(0.2)
		end
		updateQuick = quickBuy()
	end)

	-- The fingers on the screen, by their input, and the joystick's pull now (each axis -1 to 1, down positive).
	local fingers: { [InputObject]: Finger } = {}
	local stick = Vector2.zero
	local stickFinger: InputObject? = nil
	local moving = false

	local function scale(): number
		return (gui:FindFirstChildOfClass("UIScale") :: UIScale).Scale
	end
	local function overCancel(at: Vector2): boolean
		return cancel.Visible and onDisc(cancel, at, 1.15)
	end
	local function look(delta: Vector2)
		local turned = TouchAim.drag(delta)
		HeroCamera.turn(turned.X, turned.Y)
	end

	local function began(input: InputObject, processed: boolean)
		if processed or input.UserInputType ~= Enum.UserInputType.Touch or HeroCamera.held() then
			return
		end
		local at = Vector2.new(input.Position.X, input.Position.Y)
		local finger: Finger = { role = "Look", start = at, last = at, began = os.clock(), aimed = false }
		fingers[input] = finger
		if not fight.Visible then
			return
		end
		for _, id in BUTTONS do
			local b = buttons[id]
			if onDisc(b.ring, at, 1.08) then
				finger.role, finger.id = "Button", id
				if id == "Jump" then
					local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
					if humanoid then
						humanoid.Jump = true
					end
				elseif id == "Potion" then
					ItemBar.drink()
				elseif id == "Attack" then
					TouchAim.holding()
					HeroControls.press("M1")
				elseif id == "Dash" then
					HeroControls.press("Dash")
				elseif id == "R" and HeroControls.sniping() then
					-- Through the scope, the ultimate's own button fires it as well.
					HeroControls.press("M1")
					finger.role = "Done"
				else
					local kit = hero() and hero().Kit[id]
					if kit and kit.Kind == "Snipe" then
						HeroControls.press(id)
						finger.role = "Done"
					end
				end
				return
			end
		end
		local camera = Workspace.CurrentCamera
		local view = if camera then camera.ViewportSize else Vector2.new(1920, 1080)
		if not stickFinger and at.X < view.X * STICK_RIGHT and at.Y > view.Y * STICK_TOP then
			finger.role = "Move"
			stickFinger = input
			if Preferences.get("Joystick") ~= "Fixed" then
				-- Where the thumb landed, kept whole on the screen.
				local half = stickSpot.size / 2
				local corner = gui.AbsolutePosition
				local x = math.max(half, (at.X - corner.X) / scale())
				local y = math.max(half, gui.AbsoluteSize.Y / scale() - (at.Y - corner.Y) / scale())
				base.Position = UDim2.new(0, x, 1, -y)
			end
		end
	end

	local function moved(input: InputObject)
		local finger = fingers[input]
		if not finger then
			return
		end
		local at = Vector2.new(input.Position.X, input.Position.Y)
		local delta = at - finger.last
		finger.last = at
		if finger.role == "Move" then
			local middle = base.AbsolutePosition + base.AbsoluteSize / 2
			local reach = base.AbsoluteSize.X / 2
			local pull = (at - middle) / math.max(1, reach)
			stick = if pull.Magnitude > 1 then pull.Unit else pull
		elseif finger.role == "Look" or finger.role == "Button" then
			if finger.id == "Dash" or finger.id == "Jump" or finger.id == "Potion" then
				return
			end
			look(delta)
			local key = finger.id and KEY_OF[finger.id]
			if key and key ~= "M1" and not finger.aimed and (at - finger.start).Magnitude > TAP_MOVE then
				finger.aimed = true
				HeroControls.press(key)
			end
		end
	end

	local function ended(input: InputObject)
		local finger = fingers[input]
		if not finger then
			return
		end
		fingers[input] = nil
		if input == stickFinger then
			stickFinger = nil
			stick = Vector2.zero
			place()
		end
		local key = finger.id and KEY_OF[finger.id]
		if finger.role ~= "Button" or not key then
			return
		end
		if key == "M1" then
			HeroControls.release("M1")
		elseif key ~= "Dash" then
			local at = Vector2.new(input.Position.X, input.Position.Y)
			if finger.aimed then
				HeroControls.release(key, overCancel(at))
			else
				-- A tap: cast at once, at the foe the aim help picks.
				TouchAim.tap(key)
				HeroControls.press(key)
				HeroControls.release(key)
			end
		end
	end

	UserInputService.TouchStarted:Connect(began)
	UserInputService.TouchMoved:Connect(moved)
	UserInputService.TouchEnded:Connect(ended)

	-- The joystick walks the hero after Roblox's own controls have had their say, and stops him once let go.
	RunService:BindToRenderStep("TouchMove", Enum.RenderPriority.Input.Value + 1, function()
		local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		if not humanoid then
			return
		end
		local pull = if stick.Magnitude > DEAD
			then stick * ((stick.Magnitude - DEAD) / (1 - DEAD)) / stick.Magnitude
			else Vector2.zero
		if pull.Magnitude > 0 or moving then
			humanoid:Move(Vector3.new(pull.X, 0, pull.Y), true)
		end
		moving = pull.Magnitude > 0
	end)

	RunService.RenderStepped:Connect(function()
		local phase = Workspace:GetAttribute("Phase")
		local live = not IDLE[phase or ""] and not HeroCamera.held() and not Shop.isOpen()
		local fighting = live and alive()
		gui.Enabled = live
		fight.Visible = fighting
		if not fighting then
			-- Whatever a thumb held is let go without a cast.
			for input, finger in fingers do
				local key = finger.id and KEY_OF[finger.id]
				if key == "M1" then
					HeroControls.release("M1")
				elseif key and finger.aimed then
					HeroControls.release(key, true)
				end
				if finger.role ~= "Look" then
					fingers[input] = nil
				end
			end
			stickFinger, stick = nil, Vector2.zero
		end
		local now = os.clock()
		-- An ability held past a tap starts its aim.
		local aimedHeld = false
		local heldAt: Vector2? = nil
		for _, finger in fingers do
			local key = finger.id and KEY_OF[finger.id]
			if finger.role == "Button" and key and key ~= "M1" and key ~= "Dash" then
				if not finger.aimed and now - finger.began >= TAP_TIME then
					finger.aimed = true
					HeroControls.press(key)
				end
				if finger.aimed then
					aimedHeld = true
					heldAt = finger.last
				end
			elseif finger.role == "Button" and key == "M1" then
				TouchAim.holding()
			end
		end
		cancel.Visible = aimedHeld and HeroControls.aiming() ~= nil
		local over = heldAt ~= nil and overCancel(heldAt)
		cancelFill.Color = if over
			then ColorSequence.new(CANCEL_RED, Color3.fromRGB(120, 20, 14))
			else ColorSequence.new(Color3.fromRGB(96, 66, 40), Color3.fromRGB(44, 28, 16))

		-- The joystick: faint where it waits, the knob where the thumb pulls it.
		local held = stickFinger ~= nil
		base.BackgroundTransparency = if held then 0.35 else 0.7
		baseEdge.Transparency = if held then 0 else 0.5
		knob.Position = UDim2.fromScale(0.5 + stick.X / 2, 0.5 + stick.Y / 2)

		local settings = hero()
		local icons = settings and settings.Icons or {}
		local aiming = HeroControls.aiming()
		for id, b in buttons do
			local key = KEY_OF[id]
			if key and b.icon then
				b.icon.Image = icons[key] or ""
				local learned = key == "M1" or key == "Dash" or Leveling.learned(player, key)
				b.icon.ImageColor3 = if learned then Color3.new(1, 1, 1) else Color3.fromRGB(90, 84, 78)
				b.icon.ImageTransparency = if learned then 0 else 0.35
			end
			if key and b.shade and b.seconds then
				local left, total = AbilityBar.cooling(key)
				local share = if left > 0 and total > 0 then math.sqrt(left / total) else 0
				b.shade.Size = UDim2.fromScale(share, share)
				b.seconds.Text = if left <= 0
					then ""
					elseif left >= 1 then tostring(math.ceil(left))
					else string.format("%.1f", left)
			end
			local lit = key ~= nil and key == aiming
			b.stroke.Color = if lit then READY else C.Edge
			b.stroke.Thickness = if lit then 6 else 3
			if key and #b.pips > 0 then
				local rank = Leveling.rank(player, key)
				for i, pip in b.pips do
					pip.BackgroundColor3 = if i <= rank
						then Color3.fromRGB(255, 196, 48)
						else Color3.fromRGB(120, 96, 70)
				end
			end
			if b.plus and key then
				b.plus.Visible = Leveling.canRaise(player, key)
				if b.plus.Visible then
					local pulse = (math.sin(now * 2 * math.pi * 1.2) + 1) / 2
					local stroke = b.plus:FindFirstChildOfClass("UIStroke") :: UIStroke
					stroke.Thickness = 2 + 2 * pulse
				end
			end
			if b.count and b.icon then
				local potions = Items.count(player, "HealthPotion")
				b.count.Text = tostring(potions)
				b.icon.ImageTransparency = if potions > 0 then 0 else 0.6
			end
		end
		chatDot.Visible = Chat.unread()
		if updateQuick then
			updateQuick()
		end
	end)
end

return TouchHud
