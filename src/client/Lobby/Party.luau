-- The party (design 10, Net.Party, server PartyService). It lives in the hall, not in a panel (owner, 2026-12-07):
-- its members stand on podiums beside the player under tags with their name, level, the leader's crown and the ready
-- ticks, and its empty places stand there as ghost podiums with "+ INVITE" over them (Lobby.Showcase, Lobby.PlayPage).
-- An invite goes to a player in this lobby, picked from a list, or to a Roblox friend through Roblox's own invite
-- (SocialService, which brings him into the party when he comes in). An invite that comes in shows as a card to
-- accept or decline. The leader starts the queue once every member says he is ready (Party.setReady), and may remove
-- members from their tags; a member may leave under his card.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SocialService = game:GetService("SocialService")

local Assets = require(ReplicatedStorage.Shared.Assets)
local Config = require(ReplicatedStorage.Shared.Config)
local UiSound = require(script.Parent.Parent.UiSound)
local UiStyle = require(script.Parent.Parent.UiStyle)
local Widgets = require(script.Parent.Parent.Widgets)

local Party = {}

local C = UiStyle.Colors
local W = Widgets.Colors

export type Member = {
	userId: number,
	name: string,
	level: number?,
	shown: number?,
	division: number?,
	ready: boolean?,
}
export type State = { leader: number, members: { Member } }

-- How long an invite lasts (server PartyService's INVITE_TIME).
local INVITE_TIME = 30

local state: State = { leader = 0, members = {} }
local changed = Instance.new("BindableEvent")
local event: RemoteEvent
local menu: any = nil
-- When the invites the player sent run out, by whom he invited, so the list shows them SENT when opened again.
local sent: { [number]: number } = {}
-- The invite cards on screen, by who sent them.
local cards: { [number]: Frame } = {}

function Party.state(): State
	return state
end

function Party.isLeader(): boolean
	return state.leader == 0 or state.leader == Players.LocalPlayer.UserId
end

-- Whether the player, a member under another's lead, said he is ready.
function Party.ready(): boolean
	for _, member in state.members do
		if member.userId == Players.LocalPlayer.UserId then
			return member.ready == true
		end
	end
	return false
end

-- Whether every member but the leader is ready (a player alone always is).
function Party.allReady(): boolean
	if state.leader == 0 then
		return true
	end
	for _, member in state.members do
		if member.userId ~= state.leader and not member.ready then
			return false
		end
	end
	return true
end

function Party.setReady(on: boolean)
	event:FireServer("Ready", on)
end

-- Tells the party the player dances emote `id` on his podium, or with nil that he stopped.
function Party.emote(id: string?)
	if event and state.leader ~= 0 then
		event:FireServer("Emote", id or false)
	end
end

-- Runs `callback` with a member's id and the emote he dances, nil when he stopped.
local emoted = Instance.new("BindableEvent")
function Party.onEmote(callback: (userId: number, id: string?) -> ()): RBXScriptConnection
	return emoted.Event:Connect(callback)
end

-- A green round tick, `size` pixels.
local function icon(parent: GuiObject, image: string, size: number, position: UDim2, anchor: Vector2?): ImageLabel
	local label = Instance.new("ImageLabel")
	label.BackgroundTransparency = 1
	label.Image = image
	label.ScaleType = Enum.ScaleType.Fit
	label.Size = UDim2.fromOffset(size, size)
	label.Position = position
	label.AnchorPoint = anchor or Vector2.zero
	label.Parent = parent
	return label
end

-- A ready member's green tick, `size` pixels wide.
function Party.tick(parent: GuiObject, size: number, position: UDim2, anchor: Vector2?): ImageLabel
	return icon(parent, Assets.PartyTick, size, position, anchor)
end

-- The leader's gold crown, `size` pixels wide.
function Party.crown(parent: GuiObject, size: number, position: UDim2, anchor: Vector2?): ImageLabel
	return icon(parent, Assets.PartyCrown, size, position, anchor)
end

function Party.onChanged(callback: () -> ()): RBXScriptConnection
	return changed.Event:Connect(callback)
end

-- The list of players in this lobby to invite.
local function invitePicker(gui: ScreenGui, api: any)
	local holder = Widgets.popup(gui, "Invite")
	local veil = Widgets.veil(holder)
	local outer, _, body = Widgets.panel(
		holder,
		UDim2.fromOffset(560, 640),
		UDim2.fromScale(0.5, 0.5),
		Vector2.new(0.5, 0.5),
		"INVITE",
		32
	)
	local close =
		Widgets.button(outer, "X", "Gold", UDim2.fromOffset(54, 54), UDim2.new(1, 14, 0, -14), Vector2.new(1, 0), 30)
	Widgets.paint(close, "Cream")
	local friends = Widgets.button(
		body,
		"INVITE FRIENDS",
		"Blue",
		UDim2.fromOffset(460, 70),
		UDim2.new(0.5, 0, 0, 10),
		Vector2.new(0.5, 0),
		32
	)
	local scroll = Instance.new("ScrollingFrame")
	scroll.BackgroundTransparency = 1
	scroll.BorderSizePixel = 0
	scroll.Size = UDim2.new(1, -30, 1, -110)
	scroll.Position = UDim2.fromOffset(15, 96)
	scroll.ScrollBarThickness = 8
	scroll.ScrollBarImageColor3 = C.GoldDark
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scroll.CanvasSize = UDim2.new()
	scroll.Parent = body
	Widgets.list(scroll, "Vertical", 8)

	local function done()
		holder:Destroy()
	end
	close.Activated:Connect(done)
	veil.Activated:Connect(done)
	friends.Activated:Connect(function()
		local options = Instance.new("ExperienceInviteOptions")
		options.PromptMessage = "Join my party in Defend The Master!"
		-- The leader and his server: a friend who comes in elsewhere is sent there (server PartyService).
		options.LaunchData = Players.LocalPlayer.UserId .. ":" .. game.JobId
		local ok, can = pcall(SocialService.CanSendGameInviteAsync, SocialService, Players.LocalPlayer)
		if ok and can then
			pcall(SocialService.PromptGameInvite, SocialService, Players.LocalPlayer, options)
		else
			api.notice("Inviting friends is not possible here.", true)
		end
	end)

	local inParty = {}
	for _, m in state.members do
		inParty[m.userId] = true
	end
	local count = 0
	for _, other in Players:GetPlayers() do
		if other ~= Players.LocalPlayer and not inParty[other.UserId] then
			count += 1
			local row = UiStyle.frame(scroll, UDim2.new(1, -12, 0, 76))
			row.BackgroundColor3 = W.Stripe
			row.LayoutOrder = count
			UiStyle.corner(row, 10)
			Widgets.avatar(row, other.UserId, 60, UDim2.fromOffset(8, 8))
			local name = Widgets.label(row, other.DisplayName, 28, C.Ink, "Left")
			name.Size = UDim2.new(1, -250, 1, 0)
			name.Position = UDim2.fromOffset(80, 0)
			name.TextTruncate = Enum.TextTruncate.AtEnd
			local invite, inviteText = Widgets.button(
				row,
				"INVITE",
				"Gold",
				UDim2.fromOffset(140, 54),
				UDim2.new(1, -10, 0.5, 0),
				Vector2.new(1, 0.5),
				26
			)
			local function showSent()
				inviteText.Text = "SENT"
				Widgets.enable(invite, false, "Gold")
			end
			if (sent[other.UserId] or 0) > os.clock() then
				showSent()
			end
			invite.Activated:Connect(function()
				if (sent[other.UserId] or 0) > os.clock() then
					return
				end
				sent[other.UserId] = os.clock() + INVITE_TIME
				event:FireServer("Invite", other.UserId)
				showSent()
			end)
		end
	end
	if count == 0 then
		local none = Widgets.label(scroll, "Nobody else is in this lobby. Invite your friends!", 24, W.Muted)
		none.Size = UDim2.new(1, 0, 0, 80)
		none.TextWrapped = true
	end
end

-- The card of an invite that came in.
local function invitation(gui: ScreenGui, from: number, name: string)
	if cards[from] then
		return
	end
	local holder = Widgets.popup(gui, "Invitation")
	-- Tall enough that the buttons stand clear under the portrait.
	local card = UiStyle.frame(holder, UDim2.fromOffset(520, 214), UDim2.new(0.5, 0, 0, 130), Vector2.new(0.5, 0))
	card.BackgroundTransparency = 1
	cards[from] = card
	card.Destroying:Connect(function()
		cards[from] = nil
		holder:Destroy()
	end)
	local _, inner = UiStyle.panel(card, UDim2.fromScale(1, 1))
	Widgets.avatar(inner, from, 90, UDim2.fromOffset(16, 16))
	local text = Widgets.label(inner, name .. " invites you to his party", 28, C.Ink, "Left")
	text.Size = UDim2.new(1, -130, 0, 90)
	text.Position = UDim2.fromOffset(120, 12)
	text.TextWrapped = true
	local accept = Widgets.button(
		inner,
		"JOIN",
		"Green",
		UDim2.fromOffset(200, 58),
		UDim2.new(0.5, -10, 1, -14),
		Vector2.new(1, 1),
		30
	)
	local decline = Widgets.button(
		inner,
		"NO THANKS",
		"Cream",
		UDim2.fromOffset(200, 58),
		UDim2.new(0.5, 10, 1, -14),
		Vector2.new(0, 1),
		26
	)
	UiSound.play("Pick")
	accept.Activated:Connect(function()
		event:FireServer("Accept", from)
		card:Destroy()
	end)
	decline.Activated:Connect(function()
		event:FireServer("Decline", from)
		card:Destroy()
	end)
	task.delay(INVITE_TIME, function()
		if card.Parent then
			card:Destroy()
		end
	end)
end

-- Whether the player is in a party with others.
function Party.together(): boolean
	return state.leader ~= 0 and #state.members > 1
end

-- Whether the player may invite: he leads (or is alone) and a place is free.
function Party.canInvite(): boolean
	return Party.isLeader() and #state.members < Config.Queue.PartySize
end

-- Opens the list of players to invite.
function Party.invite()
	if menu and Party.canInvite() then
		invitePicker(menu.gui, menu)
	end
end

-- Takes member `userId` out of the party; the leader's alone, the server checks.
function Party.kick(userId: number)
	event:FireServer("Kick", userId)
end

function Party.leave()
	event:FireServer("Leave")
end

-- Listens to the party's server (PartyService): its state, invites that come in, its members' emotes and notices.
function Party.start(api: any)
	menu = api
	event = ReplicatedStorage:WaitForChild("Net"):WaitForChild("Party") :: RemoteEvent
	event.OnClientEvent:Connect(function(kind: string, payload: any, bad: boolean?)
		if kind == "State" then
			state = payload
			for _, member in state.members do
				if cards[member.userId] then
					cards[member.userId]:Destroy()
				end
			end
			changed:Fire()
		elseif kind == "Invited" then
			invitation(api.gui, payload.from, payload.name)
		elseif kind == "Emote" then
			emoted:Fire(payload.from, payload.id or nil)
		elseif kind == "Notice" then
			api.notice(payload, bad)
		end
	end)
	event:FireServer("Hello")
end

return Party
