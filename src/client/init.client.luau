-- Client entry point of Defend The Master. The server says what this place is (the Workspace attribute "Role"): in the
-- lobby the menu runs (Lobby.Menu), in a match the arena's views and the HUD, with the draft before the fight and the
-- end screen after it, from where Play Again goes to the next match; in a new player's first matches the tips show
-- over them (Tips); on a phone or tablet the match is played with the touch controls (TouchHud) and the world is drawn
-- lighter in both (MobileGraphics). The chat is in both (Chat), and the film mode for the owner's accounts (Film). The loading screen (ReplicatedFirst.Loading) stays up until the place's world, pictures, music
-- and, in a match, the draft are there, and goes along on every teleport from here. The mouse is the game's gold gauntlet everywhere (Pointer).
local Players = game:GetService("Players")
local ReplicatedFirst = game:GetService("ReplicatedFirst")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local Workspace = game:GetService("Workspace")

local Loading = require(ReplicatedFirst:WaitForChild("Loading"))

local Chat = require(script.Chat)
local Film = require(script.Film)
local MobileGraphics = require(script.MobileGraphics)
local Music = require(script.Music)
local Pictures = require(script.Pictures)
local Pointer = require(script.Pointer)
local Preferences = require(script.Preferences)
local Presence = require(script.Presence)
local ProfileClient = require(script.ProfileClient)
local UpdateBanner = require(script.UpdateBanner)

task.spawn(ProfileClient.start)
task.spawn(Presence.start)
Preferences.start()
MobileGraphics.start()
Loading.forTeleport()
local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
Pointer.start(playerGui)
task.spawn(UpdateBanner.start)

-- What the loading screen waits for: the world, everything on the screen, and every picture a page or the HUD can show.
local function everything(): { Instance | string }
	local list: { Instance | string } = { Workspace, playerGui }
	local beast = ReplicatedStorage:FindFirstChild("Beast")
	if beast then
		table.insert(list, beast)
	end
	for _, id in Pictures.all() do
		table.insert(list, id)
	end
	-- The player's own head shot, on his profile card and in his party.
	table.insert(list, "rbxthumb://type=AvatarHeadShot&id=" .. Players.LocalPlayer.UserId .. "&w=150&h=150")
	return list
end

while not Workspace:GetAttribute("Role") do
	Workspace:GetAttributeChangedSignal("Role"):Wait()
end

if Workspace:GetAttribute("Role") == "Lobby" then
	local Menu = require(script.Lobby.Menu)
	local Showcase = require(script.Lobby.Showcase)
	local VersusView = require(script.VersusView)
	Music.start()
	Menu.start()
	task.spawn(Chat.start)
	task.spawn(VersusView.travel)
	task.spawn(Film.start, { transform = Showcase.transform, view = Showcase.view })
	task.spawn(function()
		local started = os.clock()
		while not Showcase.model() and os.clock() - started < 10 do
			task.wait(0.1)
		end
		Loading.preload(everything(), 12)
		Loading.ready()
	end)
	print("[DefendTheMaster] lobby client started")
	return
end

local AbilityBar = require(script.AbilityBar)
local BeastView = require(script.BeastView)
local BoostView = require(script.BoostView)
local BuyPhase = require(script.BuyPhase)
local ClothingWatch = require(script.ClothingWatch)
local Crowd = require(script.Crowd)
local DamageView = require(script.DamageView)
local Config = require(ReplicatedStorage.Shared.Config)
local Draft = require(script.Draft)
local EmoteControls = require(script.EmoteControls)
local FuryEffects = require(script.FuryEffects)
local HazardView = require(script.HazardView)
local HeroAnimator = require(script.HeroAnimator)
local HeroBars = require(script.HeroBars)
local HeroCamera = require(script.HeroCamera)
local HeroControls = require(script.HeroControls)
local HeroSounds = require(script.HeroSounds)
local HitFeedback = require(script.HitFeedback)
local Hud = require(script.Hud)
local ItemBar = require(script.ItemBar)
local JumpPadView = require(script.JumpPadView)
local KeyView = require(script.KeyView)
local KillFeed = require(script.KillFeed)
local KilledBy = require(script.KilledBy)
local LeaverView = require(script.LeaverView)
local LightningEffects = require(script.LightningEffects)
local MasterView = require(script.MasterView)
local MatchEndView = require(script.MatchEndView)
local MinionView = require(script.MinionView)
local PadView = require(script.PadView)
local PortalView = require(script.PortalView)
local RespawnTimer = require(script.RespawnTimer)
local RuneGateView = require(script.RuneGateView)
local Scoreboard = require(script.Scoreboard)
local Shop = require(script.Shop)
local Showroom = require(script.Showroom)
local Side = require(script.Side)
local StormView = require(script.StormView)
local Tips = require(script.Tips)
local TouchHud = require(script.TouchHud)
local Vanish = require(script.Vanish)
local VersusView = require(script.VersusView)
local WardenView = require(script.WardenView)

-- The views take their colours from the player's team (Side), so they wait for it.
Side.start()
Music.start()
HeroSounds.start()
MinionView.start()
task.spawn(MasterView.start)
task.spawn(WardenView.start)
BeastView.start()
StormView.start()
-- Studio's test ground has no stands to stand it in.
if not (RunService:IsStudio() and Workspace:GetAttribute("TestGround") == true) then
	task.spawn(Crowd.start)
end
HitFeedback.start()
LightningEffects.start()
HeroAnimator.start()
ClothingWatch.start(HeroAnimator.playing)
HeroCamera.start()
Hud.start()
HeroBars.start()
Vanish.start()
FuryEffects.start()
RespawnTimer.start()
Shop.start()
Scoreboard.start()
task.spawn(Chat.start)
task.spawn(BoostView.start)
task.spawn(KeyView.start)
DamageView.start()
task.spawn(KillFeed.start)
task.spawn(KilledBy.start)
task.spawn(BuyPhase.start)
task.spawn(PadView.start)
task.spawn(PortalView.start)
task.spawn(HazardView.start)
task.spawn(RuneGateView.start)
task.spawn(JumpPadView.start)
AbilityBar.start()
ItemBar.start()
HeroControls.start()
task.spawn(EmoteControls.start)
TouchHud.start()
Showroom.start()
task.spawn(Tips.start)
-- The loading screen stays until the draft is up, or without a draft until both teams' cards have been shown
-- (VersusView), except on Studio's test ground, which has neither.
local draftShown = Loading.hold()
if RunService:IsStudio() and Workspace:GetAttribute("TestGround") == true then
	draftShown()
end
if Config.Draft.Enabled then
	task.spawn(Draft.start, draftShown)
else
	task.spawn(VersusView.start, draftShown, Loading.waitReady)
end
task.spawn(MatchEndView.start)
task.spawn(LeaverView.start)
task.spawn(Film.start)
-- Play Again queues from the end screen: the next match's cards come over it and go along to that match.
task.spawn(VersusView.travel)
task.spawn(function()
	-- How far this client's loading screen is, for everyone's cards, until it has everything in.
	local report = ReplicatedStorage:WaitForChild("Net"):WaitForChild("LoadProgress", 10) :: RemoteEvent?
	while report do
		local share, done = Loading.progress()
		if done then
			break
		end
		report:FireServer(share)
		task.wait(0.3)
	end
end)
task.spawn(function()
	-- The server starts the draft once every player's client has everything in.
	Loading.waitReady()
	local net = ReplicatedStorage:WaitForChild("Net")
	local ready = net:WaitForChild("ClientReady", 10) :: RemoteEvent?
	if ready then
		ready:FireServer()
	end
end)
task.spawn(function()
	Loading.preload(everything(), 12)
	Loading.ready()
	-- Studio's test ground holds its minions back until the loading screen is gone (server TestGround).
	local testing = RunService:IsStudio() and Workspace:GetAttribute("TestGround") == true
	local net = ReplicatedStorage:WaitForChild("Net")
	local loaded = if testing then net:WaitForChild("TestGroundLoaded", 10) else nil
	if loaded then
		Loading.waitGone()
		loaded:FireServer()
	end
end)
if RunService:IsStudio() and Workspace:GetAttribute("TestGround") == true then
	-- The attack videos (server TestGround's "TestReel"): each take sets the hero back where it starts, here, as his
	-- own client moves him; so does a new hero, who comes on the pad.
	local function setBack()
		local at = Workspace:GetAttribute("TestReelAt")
		local character = Players.LocalPlayer.Character
		local root = character and character:WaitForChild("HumanoidRootPart", 5) :: BasePart?
		if typeof(at) == "Vector3" and character and root then
			character:PivotTo(CFrame.new(at))
			root.AssemblyLinearVelocity = Vector3.zero
		end
	end
	Workspace:GetAttributeChangedSignal("TestReelTake"):Connect(setBack)
	Players.LocalPlayer.CharacterAdded:Connect(function()
		task.wait(0.5)
		setBack()
	end)
	-- Nothing but the hero, his effects and the minions in the picture: no screens, tips, pads or prompts. Only a
	-- sniper's scope stays, as his R is looking through it (owner, 2026-12-02).
	RunService.RenderStepped:Connect(function()
		if Workspace:GetAttribute("TestReel") == nil then
			return
		end
		pcall(StarterGui.SetCoreGuiEnabled, StarterGui, Enum.CoreGuiType.All, false)
		for _, gui in Players.LocalPlayer.PlayerGui:GetChildren() do
			if gui:IsA("ScreenGui") and gui.Name ~= "Scope" then
				gui.Enabled = false
			end
		end
		-- The client's own are taken out, not emptied: their owners keep filling them (BoostView's glow), and a
		-- destroyed part can't go back. The server's Armories the shop waits for, so that one is emptied.
		for _, name in { "BoostEffects", "TipsPath", "PadEffects", "HazardEffects" } do
			local folder = Workspace:FindFirstChild(name)
			if folder then
				folder.Parent = nil
			end
		end
		local armories = Workspace:FindFirstChild("Armories")
		if armories then
			armories:ClearAllChildren()
		end
	end)
	local function quiet(d: Instance)
		if d:IsA("ProximityPrompt") and Workspace:GetAttribute("TestReel") ~= nil then
			d.Enabled = false
		end
	end
	Workspace.DescendantAdded:Connect(quiet)
	for _, d in Workspace:GetDescendants() do
		quiet(d)
	end
end
print("[DefendTheMaster] client started")
