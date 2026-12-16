-- The match's side of leavers (server LeaverService, Config.Leavers): every input of the player tells the server he
-- is there (Net.Active, at most every PING seconds); given none for a while he is warned in the middle of the screen,
-- with how long he has before he is sent out of the match, till he does something. Who left the match and who came
-- back shows for a moment under the score board, as League of Legends announces it.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local UiSound = require(script.Parent.UiSound)
local UiStyle = require(script.Parent.UiStyle)
local Widgets = require(script.Parent.Widgets)

local LeaverView = {}

local C = UiStyle.Colors
local PING = 5
local NOTE_TIME = 5

function LeaverView.start()
	local net = ReplicatedStorage:WaitForChild("Net")
	local active = net:WaitForChild("Active", 30) :: RemoteEvent?
	local leavers = net:WaitForChild("Leavers", 30) :: RemoteEvent?
	if not active or not leavers then
		return
	end
	local gui = UiStyle.screen("Leavers", Players.LocalPlayer:WaitForChild("PlayerGui"), 40)

	local warning = Widgets.dark(gui, UDim2.fromOffset(640, 120), UDim2.fromScale(0.5, 0.3), Vector2.new(0.5, 0.5))
	warning.Visible = false
	local title = Widgets.label(warning, "AFK WARNING", 40, C.Gold, nil, C.Edge)
	title.Size = UDim2.new(1, 0, 0, 48)
	title.Position = UDim2.fromOffset(0, 14)
	local line = Widgets.label(warning, "", 24, C.Cream, nil, C.Edge)
	line.Size = UDim2.new(1, -24, 0, 30)
	line.Position = UDim2.fromOffset(12, 70)
	local removeAt = 0
	Widgets.every(line, 0.25, function()
		if warning.Visible then
			local left = math.max(0, removeAt - Workspace:GetServerTimeNow())
			line.Text = "YOU WILL BE REMOVED FROM THE MATCH IN " .. UiStyle.clock(left)
		end
	end)

	local notes = UiStyle.frame(gui, UDim2.fromOffset(700, 200), UDim2.new(0.5, 0, 0, 170), Vector2.new(0.5, 0))
	notes.BackgroundTransparency = 1
	Widgets.list(notes, "Vertical", 8).HorizontalAlignment = Enum.HorizontalAlignment.Center
	local function note(text: string, colour: Color3)
		local bar = Widgets.dark(notes, UDim2.fromOffset(620, 44))
		local label = Widgets.label(bar, text, 24, colour, nil, C.Edge)
		label.Size = UDim2.new(1, -20, 1, 0)
		label.Position = UDim2.fromOffset(10, 0)
		label.TextScaled = true
		task.delay(NOTE_TIME, function()
			Widgets.tween(bar, 0.4, { BackgroundTransparency = 1 })
			Widgets.tween(label, 0.4, { TextTransparency = 1, TextStrokeTransparency = 1 })
			task.wait(0.4)
			bar:Destroy()
		end)
	end

	leavers.OnClientEvent:Connect(function(kind: string, value: any)
		if kind == "Idle" then
			warning.Visible = typeof(value) == "number"
			if warning.Visible then
				removeAt = value
				UiSound.play("Error", 0.8)
			end
		elseif kind == "Left" and typeof(value) == "string" then
			note(string.upper(value) .. " LEFT THE MATCH", C.Cream)
		elseif kind == "Back" and typeof(value) == "string" then
			note(string.upper(value) .. " RECONNECTED", C.Gold)
		elseif kind == "Joined" and typeof(value) == "string" then
			note(string.upper(value) .. " JOINED THE MATCH", C.Gold)
		end
	end)

	local sent = -math.huge
	local function ping()
		if os.clock() - sent >= (if warning.Visible then 0.5 else PING) then
			sent = os.clock()
			active:FireServer()
		end
	end
	UserInputService.InputBegan:Connect(ping)
	UserInputService.InputChanged:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.Gamepad1 then
			ping()
		end
	end)
end

return LeaverView
