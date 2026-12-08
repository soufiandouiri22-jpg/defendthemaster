-- The emotes in a match (Config.Emotes): holding G opens the wheel of the player's emotes (EmoteWheel) with the mouse
-- free to point at one, and letting go asks the server to dance it (Net.Emote, EmoteService), which every client then
-- plays (HeroAnimator). Only while his hero is alive and no menu has the mouse (the shop, the end of the match).
-- By touch its button opens the wheel to tap an emote on (EmoteControls.tap), and a tap beside it closes it.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Profile = require(ReplicatedStorage.Shared.Profile)
local EmoteWheel = require(script.Parent.EmoteWheel)
local HeroCamera = require(script.Parent.HeroCamera)
local ProfileClient = require(script.Parent.ProfileClient)

local EmoteControls = {}

local KEY = Enum.KeyCode.G
-- The wheel's size against the menu's, small enough to keep the fight round it in sight.
local SIZE = 0.65

local tapper: () -> () = function() end

-- Opens the wheel to tap an emote on, or closes it (by touch).
function EmoteControls.tap()
	tapper()
end

function EmoteControls.start()
	local event = ReplicatedStorage:WaitForChild("Net"):WaitForChild("Emote") :: RemoteEvent
	local wheel = EmoteWheel.new(SIZE)
	-- Whether the wheel open now was opened by a tap (EmoteControls.tap) rather than held on G.
	local tapped = false
	local function alive(): boolean
		local character = Players.LocalPlayer.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		return humanoid ~= nil and humanoid.Health > 0
	end
	local function finish(): string?
		if not wheel.isOpen() then
			return nil
		end
		local id = wheel.release()
		HeroCamera.setEnabled(true)
		return id
	end
	UserInputService.InputBegan:Connect(function(input, processed)
		if processed or input.KeyCode ~= KEY or wheel.isOpen() or tapped then
			return
		end
		local data = ProfileClient.get()
		if not data or not alive() or not HeroCamera.isEnabled() then
			return
		end
		HeroCamera.setEnabled(false)
		wheel.hold(Profile.wheel(data))
	end)
	UserInputService.InputEnded:Connect(function(input)
		if input.KeyCode ~= KEY then
			return
		end
		local id = finish()
		if id and alive() then
			event:FireServer(id)
		end
	end)
	-- By touch the wheel stays open for a tap on an emote, its middle (STOP) or beside it, each of which closes it.
	tapper = function()
		if wheel.isOpen() then
			if tapped then
				wheel.close()
			end
			return
		end
		local data = ProfileClient.get()
		if not data or not alive() or HeroCamera.held() then
			return
		end
		tapped = true
		HeroCamera.setEnabled(false)
		wheel.open(Profile.wheel(data), function(id)
			if id and alive() then
				event:FireServer(id)
			end
		end)
	end
	-- Dying with the wheel open closes it; the camera comes back once a tapped wheel is closed.
	task.spawn(function()
		while true do
			task.wait(0.1)
			if wheel.isOpen() and not alive() then
				if tapped then
					wheel.close()
				else
					finish()
				end
			end
			if tapped and not wheel.isOpen() then
				tapped = false
				HeroCamera.setEnabled(true)
			end
		end
	end)
end

return EmoteControls
