-- How long every player plays, in the lobby and in a match alike (owner, 2026-12-15: testers are paid by the hour):
-- his client tells the server whenever he gives input (Net.Present, from client Presence), and every TICK seconds
-- he is here counts as active if his last input was at most GRACE seconds before. Every MARK seconds, and as he
-- leaves, the log gets what came since ("play.time": active and present seconds), which Tools/playtime.py adds up
-- per player.

local Players = game:GetService("Players")

local Remote = require(script.Parent.Remote)
local TraceService = require(script.Parent.TraceService)

local PlayTime = {}

local TICK, GRACE, MARK = 5, 60, 60

type State = { input: number, active: number, present: number }

local states: { [Player]: State } = {}

local function mark(player: Player, state: State)
	if state.present > 0 then
		TraceService.mark("play.time", { active = state.active, present = state.present }, player)
		state.active, state.present = 0, 0
	end
end

local function joined(player: Player)
	-- Who comes in has just been playing, or just chose to: a teleport from the lobby leaves no input behind.
	states[player] = { input = os.clock(), active = 0, present = 0 }
end

function PlayTime.start()
	Remote.event("Present", 1, function(player)
		local state = states[player]
		if state then
			state.input = os.clock()
		end
	end)
	Players.PlayerAdded:Connect(joined)
	for _, player in Players:GetPlayers() do
		joined(player)
	end
	Players.PlayerRemoving:Connect(function(player)
		local state = states[player]
		states[player] = nil
		if state then
			mark(player, state)
		end
	end)

	task.spawn(function()
		local since = 0
		while true do
			task.wait(TICK)
			since += TICK
			local now = os.clock()
			for player, state in states do
				state.present += TICK
				if now - state.input <= GRACE then
					state.active += TICK
				end
				if since >= MARK then
					mark(player, state)
				end
			end
			if since >= MARK then
				since = 0
			end
		end
	end)
end

return PlayTime
