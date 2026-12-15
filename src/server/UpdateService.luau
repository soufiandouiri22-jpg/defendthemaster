-- An update announced to every running server (Config.Update): the time it comes is the Workspace attribute
-- "UpdateAt" (server time) while it is announced, which every client shows as a countdown (UpdateBanner) and the
-- queue reads to stay closed (QueueService). It comes from `/update <minutes>` or `/update cancel` in the chat of
-- an owner's account, published to the other servers through MessagingService, or from outside the game through
-- Open Cloud on the same topic, as JSON: {"at": <unix seconds>} or {"cancel": true}. A server that starts after
-- the announcement does not hear of it.

local HttpService = game:GetService("HttpService")
local MessagingService = game:GetService("MessagingService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextChatService = game:GetService("TextChatService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local Remote = require(script.Parent.Remote)
local TraceService = require(script.Parent.TraceService)

local UpdateService = {}

local SETTINGS = Config.Update
local SUBSCRIBE_TRIES = 5

local event: RemoteEvent
local listeners: { (pending: boolean) -> () } = {}

-- Whether an update is announced here and its server has not yet outlived it by Grace.
function UpdateService.pending(): boolean
	local at = Workspace:GetAttribute("UpdateAt")
	return type(at) == "number" and Workspace:GetServerTimeNow() <= at + SETTINGS.Grace
end

-- Calls `callback` whenever an update is announced here (true) or taken back (false).
function UpdateService.onChanged(callback: (pending: boolean) -> ())
	table.insert(listeners, callback)
end

local function apply(at: number?)
	if at and Workspace:GetServerTimeNow() > at + SETTINGS.Grace then
		at = nil
	end
	if Workspace:GetAttribute("UpdateAt") == at then
		return
	end
	Workspace:SetAttribute("UpdateAt", at)
	TraceService.mark("update.notice", { at = at })
	for _, callback in listeners do
		task.spawn(callback, at ~= nil)
	end
	if at then
		task.delay(at + SETTINGS.Grace - Workspace:GetServerTimeNow() + 1, function()
			if Workspace:GetAttribute("UpdateAt") == at then
				apply(nil)
			end
		end)
	end
end

local function received(text: any)
	if type(text) ~= "string" then
		return
	end
	local ok, data = pcall(HttpService.JSONDecode, HttpService, text)
	if not ok or type(data) ~= "table" then
		return
	end
	if data.cancel == true then
		apply(nil)
	elseif type(data.at) == "number" then
		apply(data.at)
	end
end

-- Applies `payload` here at once and publishes it to every other server; false when they could not be told.
local function announce(payload: { [string]: any }): boolean
	local text = HttpService:JSONEncode(payload)
	received(text)
	local ok, err = pcall(MessagingService.PublishAsync, MessagingService, SETTINGS.Topic, text)
	if not ok then
		warn("[UpdateService] could not tell the other servers:", err)
	end
	return ok
end

local function command(player: Player, text: string)
	local word = string.lower(string.match(text, "^%S+%s+(%S+)") or "")
	local told
	if word == "cancel" then
		told = announce({ cancel = true })
		event:FireClient(player, "Note", "Update notice taken back.")
	else
		local minutes = tonumber(word)
		if not minutes or minutes < 1 or minutes > SETTINGS.MostMinutes then
			event:FireClient(
				player,
				"Note",
				"Use /update <minutes> (1 to " .. SETTINGS.MostMinutes .. ") or /update cancel."
			)
			return
		end
		told = announce({ at = math.floor(Workspace:GetServerTimeNow() + minutes * 60) })
		event:FireClient(player, "Note", "Update announced in " .. minutes .. " min. Restart the servers then.")
	end
	if not told then
		event:FireClient(player, "Note", "Only this server heard it: the other servers could not be told.")
	end
end

function UpdateService.start()
	event = Remote.event("Update", 1)
	task.spawn(function()
		for attempt = 1, SUBSCRIBE_TRIES do
			local ok, err = pcall(MessagingService.SubscribeAsync, MessagingService, SETTINGS.Topic, function(message)
				received(message.Data)
			end)
			if ok then
				return
			end
			warn("[UpdateService] could not hear the other servers:", err)
			task.wait(attempt * 5)
		end
	end)
	local made = Instance.new("TextChatCommand")
	made.Name = "DtmUpdate"
	made.PrimaryAlias = "/update"
	made.AutocompleteVisible = false
	made.Triggered:Connect(function(source: TextSource, text: string)
		local player = Players:GetPlayerByUserId(source.UserId)
		if player and table.find(SETTINGS.Owners, player.UserId) then
			command(player, text)
		end
	end)
	made.Parent = TextChatService
end

return UpdateService
