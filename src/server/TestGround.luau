-- Studio's test ground for trying heroes and the Master: with the Workspace attribute "TestGround" ticked in Studio,
-- Play opens on both Masters' throne rooms on open sand (ColosseumBuilder.buildTestGround) instead of the colosseum,
-- the fight starts at once before the Red Master's, and no bots or minion waves come; only MINIONS red minions in front
-- of the player's hero once he has loaded, each back RESPAWN seconds after it dies (TestGround.minions). A live server
-- never reads it.
-- The Workspace attribute "TestHero" (a hero's name) is the hero the player tries there; without it the default. Every
-- ability is learned there from the start (ProgressService.join). With "TestMinions" unticked no minions come (a
-- showroom of motions, Tools/Showroom), and none come back until it is ticked again.

local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Remote = require(script.Parent.Remote)

local TestGround = {}

-- How many minions stand there, how far in front of the hero, how far apart, and how soon a dead one comes back.
local MINIONS, AHEAD, APART, RESPAWN = 2, 22, 5, 3

function TestGround.on(): boolean
	return RunService:IsStudio() and Workspace:GetAttribute("TestGround") == true
end

-- The hero to try on the test ground, if one is named.
function TestGround.hero(): string?
	local hero = Workspace:GetAttribute("TestHero")
	return if TestGround.on() and type(hero) == "string" and hero ~= "" then hero else nil
end

-- The teams whose Master sits on a throne there.
TestGround.MASTERS = { "Blue", "Red" }

-- The attack videos (owner, 2026-12-01: the heroes page shows each hero's attacks): with the Workspace attribute
-- "TestReel" set to "<count>@<studs>", that many Melee minions stand still (TestMinionsStill) in a row across round
-- REEL_MINIONS on the middle line, REEL_APART studs apart, facing the hero, who stands that far in front of them,
-- facing them and the Red Master's throne behind them; the beast, the armories and the hazards are gone. Set again,
-- those before die and new ones come, at full health, and he is set back there. The minions stay at one spot in every
-- take, well away from the throne, and so does the camera, round REEL_VIEW studs in front of them; only the hero
-- stands nearer or farther (owner, 2026-12-01). Everything aims REEL_AIM studs in front of them, so a leap or a dash
-- comes down before them. "TestReelAt", "TestReelView", "TestReelAim", "TestReelRow" and "TestReelYaw" tell his client
-- where he stands, the camera's centre, the aim, the row's middle and the way he looks (HeroCamera, and the client's
-- start, which sets him there
-- at each "TestReelTake"). "<count>@<studs>+<near>" sets one more right before him, <near> studs on (owner, 2026-12-02:
-- Mortael's E strikes round him before he leaps at the row), REEL_ASIDE studs to the side so it does not hide his
-- landing from the camera behind him.
local REEL_MINIONS, REEL_APART, REEL_VIEW, REEL_AIM, REEL_ASIDE = Vector3.new(0, 0, -30), 5, 11, 3, 3.5

local function reel(
	hero: BasePart,
	spawnAt: (team: string, kind: string, at: Vector3, face: Vector3?) -> BasePart?,
	kill: (root: BasePart) -> ()
)
	local row = Vector3.new(REEL_MINIONS.X, hero.Position.Y, REEL_MINIONS.Z)
	local look = -Vector3.zAxis
	local right = look:Cross(Vector3.yAxis)
	local standing: { BasePart } = {}
	local function set()
		for _, root in standing do
			if root.Parent then
				kill(root)
			end
		end
		standing = {}
		local count, studs, near =
			string.match(tostring(Workspace:GetAttribute("TestReel") or ""), "^(%d+)@([%d%.]+)%+?([%d%.]*)$")
		if not count then
			return
		end
		Workspace:SetAttribute("TestMinionsStill", true)
		Workspace:SetAttribute("TestBeast", false)
		-- Nothing but the sand and the thrones in the picture (owner, 2026-12-01): no armories, spikes, grates or pads.
		local map = Workspace:FindFirstChild("Map")
		local armories = Workspace:FindFirstChild("Armories")
		if armories then
			armories:ClearAllChildren()
		end
		for _, name in { "TestArmory", "Features" } do
			local clutter = map and map:FindFirstChild(name)
			if clutter then
				clutter:ClearAllChildren()
			end
		end
		Workspace:SetAttribute("TestReelAt", row - look * (tonumber(studs) :: number))
		Workspace:SetAttribute("TestReelView", row - look * REEL_VIEW)
		Workspace:SetAttribute("TestReelAim", row - look * REEL_AIM)
		Workspace:SetAttribute("TestReelRow", row)
		Workspace:SetAttribute("TestReelYaw", math.deg(math.atan2(-look.X, -look.Z)))
		-- His own client moves his hero, so it sets him back there for each take ("TestReelTake").
		Workspace:SetAttribute("TestReelTake", (Workspace:GetAttribute("TestReelTake") or 0) + 1)
		local n = tonumber(count) :: number
		for i = 1, n do
			local spot = row + right * (i - (n + 1) / 2) * REEL_APART
			local root = spawnAt("Red", "Melee", spot, -look)
			if root then
				table.insert(standing, root)
			end
		end
		if near ~= "" then
			local on = (tonumber(studs) :: number) - (tonumber(near) :: number)
			local root = spawnAt("Red", "Melee", row - look * on + right * REEL_ASIDE, -look)
			if root then
				table.insert(standing, root)
			end
		end
	end
	Workspace:GetAttributeChangedSignal("TestReel"):Connect(set)
	set()
end

-- Puts the minions in a row in front of where the first player's hero stands once his loading screen is gone (he
-- says so through Net.TestGroundLoaded), each through `spawnAt` (MinionService.spawnAt) and again RESPAWN seconds
-- after it dies; and the attack videos' (`reel`), whose minions `kill` takes away.
function TestGround.minions(
	spawnAt: (team: string, kind: string, at: Vector3, face: Vector3?) -> BasePart?,
	kill: (root: BasePart) -> ()
)
	local loaded: Player? = nil
	Remote.event("TestGroundLoaded", 1, function(player: Player)
		loaded = loaded or player
	end)
	task.spawn(function()
		local root: BasePart? = nil
		while not root do
			local player = loaded
			root = player and player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
			task.wait(0.5)
		end
		local hero = root :: BasePart
		reel(hero, spawnAt, kill)
		if Workspace:GetAttribute("TestMinions") == false then
			return
		end
		local look = (hero.CFrame.LookVector * Vector3.new(1, 0, 1)).Unit
		local right = look:Cross(Vector3.yAxis)
		for i = 1, MINIONS do
			local spot = hero.Position + look * AHEAD + right * (i - (MINIONS + 1) / 2) * APART
			local function keep()
				local minion = if Workspace:GetAttribute("TestMinions") == false
					then nil
					else spawnAt("Red", "Spitter", spot)
				if not minion then
					task.delay(RESPAWN, keep)
					return
				end
				minion:GetAttributeChangedSignal("Dead"):Once(function()
					task.delay(RESPAWN, keep)
				end)
			end
			keep()
		end
	end)
end

return TestGround
