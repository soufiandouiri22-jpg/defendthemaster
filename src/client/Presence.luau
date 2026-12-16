-- Tells the server the player is playing (server PlayTime): every input of his, a key, a click, a touch or the
-- gamepad, at most every PING seconds, in the lobby and in a match alike.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Presence = {}

local PING = 5

function Presence.start()
	local present = ReplicatedStorage:WaitForChild("Net"):WaitForChild("Present", 30) :: RemoteEvent?
	if not present then
		return
	end
	local sent = -math.huge
	local function ping()
		if os.clock() - sent >= PING then
			sent = os.clock()
			present:FireServer()
		end
	end
	UserInputService.InputBegan:Connect(ping)
	UserInputService.InputChanged:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.Gamepad1 then
			ping()
		end
	end)
end

return Presence
