-- The mouse pointer: the game's gold gauntlet (Assets.Pointer), drawn by the loading screen (Loading.pointer, in
-- ReplicatedFirst so it is there before anything else; hidden on the black screen itself); this hands it the picture
-- from Assets, and over the chat's window (Chat) has Roblox's own mouse show it (Assets.PointerSystem), as Roblox
-- draws that window over every screen.
local ReplicatedFirst = game:GetService("ReplicatedFirst")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Assets = require(ReplicatedStorage.Shared.Assets)
local Loading = require(ReplicatedFirst:WaitForChild("Loading"))

local Pointer = {}

function Pointer.start(_playerGui: Instance)
	Loading.pointer(Assets.Pointer)
end

-- Whether the mouse is over something Roblox draws above every screen.
function Pointer.overRoblox(on: boolean)
	Loading.native(if on then Assets.PointerSystem else nil)
end

return Pointer
