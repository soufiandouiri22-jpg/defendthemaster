-- Players who go idle or leave during a match from the queue (Config.Leavers, as League of Legends' AFK detection,
-- Docs/League_Reference.md). From the buy phase on a player who gives no input (Net.Active from LeaverView, or his
-- hero walking) for Idle.Warn seconds is warned (Net.Leavers "Idle", with when he goes), and at Idle.Remove sent to the
-- lobby: a leave as any other, whose strike MatchEnd gives, and from where he can come back (QueueService's
-- Reconnect). Everyone hears who left and who came back ("Left", "Back"); meanwhile a bot plays on for him
-- (BotService). In Studio the Workspace attribute "TestIdle" turns this on in a match without the queue, removing the
-- idle player with a kick.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TeleportService = game:GetService("TeleportService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local Places = require(ReplicatedStorage.Shared.Places)
local MatchSetup = require(script.Parent.MatchSetup)
local Remote = require(script.Parent.Remote)
local TraceService = require(script.Parent.TraceService)

local SETTINGS = Config.Leavers

local LeaverService = {}

local lastActive: { [Player]: number } = {}
local warned: { [Player]: boolean } = {}
local removing: { [Player]: boolean } = {}
-- Who left the match since it began, to tell everyone he is back.
local gone: { [number]: boolean } = {}

local function watched(): boolean
	return MatchSetup.queued() or (RunService:IsStudio() and Workspace:GetAttribute("TestIdle") == true)
end

local function running(): boolean
	local phase = Workspace:GetAttribute("Phase")
	return phase ~= "Ended" and Workspace:GetAttribute("Winner") == nil
end

local function remove(player: Player)
	removing[player] = true
	TraceService.mark("leaver.idle", { seconds = math.round(os.clock() - (lastActive[player] or os.clock())) }, player)
	if Places.canTeleport() then
		local ok = pcall(TeleportService.TeleportAsync, TeleportService, Config.Places.Lobby :: number, { player })
		if ok then
			return
		end
	end
	player:Kick("Removed from the match for being AFK.")
end

function LeaverService.start()
	local event = Remote.event("Leavers", 1)
	local function active(player: Player)
		lastActive[player] = os.clock()
		if warned[player] then
			warned[player] = nil
			event:FireClient(player, "Idle", nil)
		end
	end
	Remote.event("Active", 2, active)

	Players.PlayerAdded:Connect(function(player)
		lastActive[player] = os.clock()
		if gone[player.UserId] and watched() and running() then
			gone[player.UserId] = nil
			event:FireAllClients("Back", player.DisplayName)
		elseif MatchSetup.queued() and running() and Workspace:GetAttribute("Phase") ~= "Waiting" then
			-- One the queue sent in to take a bot's place (Backfill), once the match let him in (MatchSetup).
			task.spawn(function()
				local since = os.clock()
				while player.Parent and not player:GetAttribute("Team") and os.clock() - since < 10 do
					task.wait(0.25)
				end
				if player.Parent and player:GetAttribute("Team") and running() then
					event:FireAllClients("Joined", player.DisplayName)
				end
			end)
		end
	end)
	for _, player in Players:GetPlayers() do
		lastActive[player] = os.clock()
	end
	Players.PlayerRemoving:Connect(function(player)
		lastActive[player], warned[player], removing[player] = nil, nil, nil
		if watched() and running() and player:GetAttribute("Team") then
			gone[player.UserId] = true
			event:FireAllClients("Left", player.DisplayName)
		end
	end)

	-- Idle counts from the buy phase on: waiting under the match's cards is nobody's fault.
	Workspace:GetAttributeChangedSignal("Phase"):Connect(function()
		if Workspace:GetAttribute("Phase") == "Buy" then
			for _, player in Players:GetPlayers() do
				lastActive[player] = os.clock()
			end
		end
	end)

	task.spawn(function()
		while true do
			task.wait(1)
			local phase = Workspace:GetAttribute("Phase")
			if not watched() or not running() or (phase ~= "Buy" and phase ~= "Fight") then
				continue
			end
			local now = os.clock()
			for _, player in Players:GetPlayers() do
				local character = player.Character
				local humanoid = character and character:FindFirstChildOfClass("Humanoid")
				if humanoid and humanoid.MoveDirection.Magnitude > 0.1 then
					active(player)
				end
				local idle = now - (lastActive[player] or now)
				if removing[player] then
					continue
				elseif idle >= SETTINGS.Idle.Remove then
					remove(player)
				elseif idle >= SETTINGS.Idle.Warn and not warned[player] then
					warned[player] = true
					event:FireClient(player, "Idle", Workspace:GetServerTimeNow() + SETTINGS.Idle.Remove - idle)
				end
			end
		end
	end)
end

return LeaverService
