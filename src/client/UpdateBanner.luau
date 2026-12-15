-- An announced update (server UpdateService, Config.Update): while the Workspace attribute "UpdateAt" holds its time,
-- a banner at the top of the screen counts down to it, in the lobby and in a match alike, and says no new match
-- starts until then. The owner who announced it gets a short line under it (Net.Update "Note").

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local UiSound = require(script.Parent.UiSound)
local UiStyle = require(script.Parent.UiStyle)
local Widgets = require(script.Parent.Widgets)

local UpdateBanner = {}

local C = UiStyle.Colors
local NOTE_TIME = 6

function UpdateBanner.start()
	local gui = UiStyle.screen("UpdateBanner", Players.LocalPlayer:WaitForChild("PlayerGui"), 60)

	-- Under the lobby's tabs and its notices (Lobby.Menu, down to 164) and the match's top bar (Hud, 170 high).
	local banner = Widgets.dark(gui, UDim2.fromOffset(760, 92), UDim2.new(0.5, 0, 0, 180), Vector2.new(0.5, 0))
	banner.Visible = false
	local title = Widgets.label(banner, "", 36, C.Gold, nil, C.Edge)
	title.Size = UDim2.new(1, -24, 0, 42)
	title.Position = UDim2.fromOffset(12, 8)
	local line = Widgets.label(banner, "", 22, C.Cream, nil, C.Edge)
	line.Size = UDim2.new(1, -24, 0, 28)
	line.Position = UDim2.fromOffset(12, 54)

	local function show()
		local at = Workspace:GetAttribute("UpdateAt")
		local on = type(at) == "number"
		if on and not banner.Visible then
			UiSound.play("Tab", 0.8)
		end
		banner.Visible = on
		if not on then
			return
		end
		local left = at - Workspace:GetServerTimeNow()
		if left > 0 then
			title.Text = "UPDATE IN " .. UiStyle.clock(left)
			line.Text = "The servers restart for a new version. No new matches until then."
		else
			title.Text = "UPDATE STARTING"
			line.Text = "The servers restart any moment now."
		end
	end
	Workspace:GetAttributeChangedSignal("UpdateAt"):Connect(show)
	Widgets.every(banner, 0.25, show)

	local remote = ReplicatedStorage:WaitForChild("Net"):WaitForChild("Update", 30)
	if not remote or not remote:IsA("RemoteEvent") then
		return
	end
	remote.OnClientEvent:Connect(function(kind: string, value: any)
		if kind ~= "Note" or type(value) ~= "string" then
			return
		end
		local note = Widgets.dark(gui, UDim2.fromOffset(760, 44), UDim2.new(0.5, 0, 0, 282), Vector2.new(0.5, 0))
		local label = Widgets.label(note, value, 22, C.Cream, nil, C.Edge)
		label.Size = UDim2.new(1, -20, 1, 0)
		label.Position = UDim2.fromOffset(10, 0)
		label.TextScaled = true
		task.delay(NOTE_TIME, function()
			Widgets.tween(note, 0.4, { BackgroundTransparency = 1 })
			Widgets.tween(label, 0.4, { TextTransparency = 1, TextStrokeTransparency = 1 })
			task.wait(0.4)
			note:Destroy()
		end)
	end)
end

return UpdateBanner
