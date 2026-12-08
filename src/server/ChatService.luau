-- The chat's channels (client Chat), as League of Legends has them: in a match each team's own ("TeamBlue",
-- "TeamRed") and "All" for both teams, in the lobby each party's own ("Party" and its leader's id, only for a party of
-- more than one) and "All" for the whole lobby. Roblox's platform-integrated chat (TextChatService.PlatformIntegratedChat, every game's from May 2027)
-- delivers and shows the messages and keeps their text from code, so the server only says who is in which channel
-- (the player's attribute "ChatChannel" names his own) and who hears whom. A player with ALL CHAT off (Profile's
-- Settings.AllChat) is not in "All"; while the draft runs (Phase Draft or Ready) nobody can write in it, as League's
-- champion select has only the team's chat. A player's mutes (Net.Chat's "Mute" from the scoreboard, /mute and
-- /unmute) keep the muted's messages from him in every channel while both are in this server. /team, /all and /party
-- switch his tab. Roblox's own /team, /whisper, /mute and /unmute are off: a whisper would reach the other team.

local Players = game:GetService("Players")
local TextChatService = game:GetService("TextChatService")
local Workspace = game:GetService("Workspace")

local ProfileService = require(script.Parent.ProfileService)
local Remote = require(script.Parent.Remote)

local ChatService = {}

type Party = {
	partyOf: (player: Player) -> (number, { Player }),
	onChanged: (callback: (leader: number) -> ()) -> (),
}

local CLOSED = { Draft = true, Ready = true }
local DEFAULT_COMMANDS = { "RBXTeamCommand", "RBXWhisperCommand", "RBXMuteCommand", "RBXUnmuteCommand" }

local folder: Instance
local event: RemoteEvent
-- muted[listener][speaker], by their ids.
local muted: { [number]: { [number]: boolean } } = {}
-- Each player's own channel (his team's or his party's), by his id.
local own: { [number]: TextChannel } = {}
-- The channels a player is being added to, so a second change while Roblox adds him does not add him twice.
local joining: { [string]: boolean } = {}

local function deliver(message: TextChatMessage, target: TextSource): boolean
	local from = message.TextSource
	local mutes = muted[target.UserId]
	return not (from and mutes and mutes[from.UserId])
end

local function channel(name: string): TextChannel
	local existing = folder:FindFirstChild(name)
	if existing and existing:IsA("TextChannel") then
		return existing
	end
	local made = Instance.new("TextChannel")
	made.Name = name
	made.ShouldDeliverCallback = deliver
	made.Parent = folder
	return made
end

local function sourceIn(ch: TextChannel, player: Player): TextSource?
	for _, child in ch:GetChildren() do
		if child:IsA("TextSource") and child.UserId == player.UserId then
			return child
		end
	end
	return nil
end

local function join(ch: TextChannel, player: Player): TextSource?
	local found = sourceIn(ch, player)
	local key = ch.Name .. ":" .. player.UserId
	if found or joining[key] then
		return found
	end
	joining[key] = true
	local ok, source = pcall(ch.AddUserAsync, ch, player.UserId)
	joining[key] = nil
	return if ok then source else nil
end

local function leave(ch: TextChannel, player: Player)
	local source = sourceIn(ch, player)
	if source then
		source:Destroy()
	end
end

local function allOpen(): boolean
	return not CLOSED[Workspace:GetAttribute("Phase")]
end

-- Puts `player` in "All" or takes him out, as his ALL CHAT setting says.
local function syncAll(player: Player)
	local all = channel("All")
	local data = ProfileService.get(player)
	if data and data.Settings.AllChat == false then
		leave(all, player)
		return
	end
	local source = join(all, player)
	if source and player.Parent then
		source.CanSend = allOpen()
	end
end

-- Moves `player` to the channel `name` as his own, out of the one he had (which goes once nobody is left in it).
local function setOwn(player: Player, name: string?)
	local current = own[player.UserId]
	if current and current.Name == name then
		return
	end
	if current then
		leave(current, player)
		if #current:GetChildren() == 0 then
			current:Destroy()
		end
	end
	own[player.UserId] = nil
	player:SetAttribute("ChatChannel", name)
	if name then
		local ch = channel(name)
		own[player.UserId] = ch
		join(ch, player)
	end
end

local function teamChannel(player: Player)
	local team = player:GetAttribute("Team")
	setOwn(player, if type(team) == "string" then "Team" .. team else nil)
end

-- The player in this server whose name or display name begins with `text`, but `asker`.
local function named(asker: Player, text: string): Player?
	local wanted = string.lower(text)
	if wanted == "" then
		return nil
	end
	for _, other in Players:GetPlayers() do
		if other ~= asker then
			for _, name in { other.Name, other.DisplayName } do
				if string.sub(string.lower(name), 1, #wanted) == wanted then
					return other
				end
			end
		end
	end
	return nil
end

local function tellMutes(player: Player)
	local list = {}
	for id in muted[player.UserId] or {} do
		table.insert(list, id)
	end
	event:FireClient(player, "Muted", list)
end

local function setMute(player: Player, target: number, on: boolean)
	if target == player.UserId then
		return
	end
	local mutes = muted[player.UserId] or {}
	muted[player.UserId] = mutes
	mutes[target] = if on then true else nil
	tellMutes(player)
end

local function command(name: string, primary: string, secondary: string, run: (player: Player, text: string) -> ())
	local made = Instance.new("TextChatCommand")
	made.Name = name
	made.PrimaryAlias = primary
	made.SecondaryAlias = secondary
	made.Triggered:Connect(function(source: TextSource, text: string)
		local player = Players:GetPlayerByUserId(source.UserId)
		if player then
			run(player, text)
		end
	end)
	made.Parent = TextChatService
end

local function muteCommand(on: boolean): (player: Player, text: string) -> ()
	return function(player, text)
		local target = named(player, string.match(text, "^%S+%s+(.-)%s*$") or "")
		if not target then
			event:FireClient(player, "Notice", "No player by that name here.")
			return
		end
		setMute(player, target.UserId, on)
		event:FireClient(player, "Notice", (if on then "Muted " else "Unmuted ") .. target.DisplayName .. ".")
	end
end

-- Runs the chat; `party` is the lobby's PartyService, nil in a match.
function ChatService.start(party: Party?)
	-- Roblox makes its own TextChannels folder only after the server's scripts start.
	folder = TextChatService
	event = Remote.event("Chat", 5, function(player, kind, target, on)
		if kind == "Mute" and type(target) == "number" and type(on) == "boolean" then
			setMute(player, target, on)
		end
	end)
	task.spawn(function()
		local defaults = TextChatService:WaitForChild("TextChatCommands", 10)
		for _, name in DEFAULT_COMMANDS do
			local found = defaults and defaults:FindFirstChild(name)
			if found and found:IsA("TextChatCommand") then
				found.Enabled = false
			end
		end
	end)
	command("DtmTeam", if party then "/party" else "/team", if party then "/p" else "/t", function(player)
		if own[player.UserId] then
			event:FireClient(player, "Tab", "Own")
		else
			event:FireClient(player, "Notice", "You are not in a party.")
		end
	end)
	command("DtmAll", "/all", "/a", function(player)
		event:FireClient(player, "Tab", "All")
	end)
	command("DtmMute", "/mute", "", muteCommand(true))
	command("DtmUnmute", "/unmute", "", muteCommand(false))

	-- A party's channel, only while he is in one with somebody: alone it would hold only him (owner, 2026-12-07).
	local function partyChannel(player: Player)
		local leader, members = (party :: Party).partyOf(player)
		setOwn(player, if #members > 1 then "Party" .. leader else nil)
	end

	local function added(player: Player)
		task.spawn(syncAll, player)
		if party then
			task.spawn(partyChannel, player)
		else
			player:GetAttributeChangedSignal("Team"):Connect(function()
				teamChannel(player)
			end)
			task.spawn(teamChannel, player)
		end
	end
	Players.PlayerAdded:Connect(added)
	for _, player in Players:GetPlayers() do
		added(player)
	end
	Players.PlayerRemoving:Connect(function(player)
		setOwn(player, nil)
		muted[player.UserId] = nil
	end)
	ProfileService.onChanged(function(player)
		task.spawn(syncAll, player)
	end)
	if party then
		party.onChanged(function()
			for _, player in Players:GetPlayers() do
				task.spawn(partyChannel, player)
			end
		end)
	end
	Workspace:GetAttributeChangedSignal("Phase"):Connect(function()
		for _, child in channel("All"):GetChildren() do
			if child:IsA("TextSource") then
				child.CanSend = allOpen()
			end
		end
	end)
end

return ChatService
