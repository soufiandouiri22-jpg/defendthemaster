-- The music: one track looped under the game's sounds, in the "Music" SoundGroup (Preferences), so the settings turn
-- it up or down; in the lobby the menu's own track (Assets.MenuMusic, faded in the first time), which the menu music
-- setting turns off, in a match the match's (Assets.Music) until the match ends: then it fades out and stays out, so
-- the VICTORY or DEFEAT sting and the results have their quiet moment (MatchEndView). It plays on Studio's test ground
-- too (owner, 2026-12-03: to hear the storm's crossfade from it). The track downloads under the loading screen, which
-- waits for it (Loading.need), and starts the moment the screen goes (Loading.waitGone), or once a screen over it has
-- gone too (Music.hold: the match's cards, VersusView, which fade out after the loading screen went; owner,
-- 2026-11-03).
-- While the player's own dance plays its song in the lobby, the track is quiet (Music.quiet; owner, 2026-11-27).
-- While the beast's storm rages (StormView, Music.storm) the track crossfades to the storm's own (Assets.StormMusic,
-- its winds quiet under it and its paranormal swell over it all along), all the way out, as games change their music
-- for a boss (two tracks at once clash), and back after it.

local ContentProvider = game:GetService("ContentProvider")
local Debris = game:GetService("Debris")
local ReplicatedFirst = game:GetService("ReplicatedFirst")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Assets = require(ReplicatedStorage.Shared.Assets)
local Loading = require(ReplicatedFirst:WaitForChild("Loading"))
local Trace = require(ReplicatedFirst:WaitForChild("Trace"))
local Preferences = require(script.Parent.Preferences)

local Music = {}

-- As loud as it always was: 0.18 in a group then left at a SoundGroup's own half volume.
local VOLUME = 0.09
-- Seconds the track fades in over, in the lobby and in a match (as the arena comes in sight, before the buy phase's
-- title, BuyPhase).
local FADE_IN, MATCH_FADE_IN = 1.5, 1.2
-- The longest a hold keeps the music back after the loading screen went, should what holds it never let go.
local HELD = 10

-- Seconds the track fades out and back in over while something quiets it (Music.quiet).
local QUIET_FADE = 0.4
-- The storm's track: its volume, and the seconds its passes through the loop (Assets.StormMusicLoop) overlap; the
-- volume of its winds under it (Assets.StormWinds), quiet in the background.
local STORM_VOLUME, STORM_OVERLAP, WINDS_VOLUME = 0.6, 6, 0.15
-- The paranormal layer over it all along (Assets.StormSwell; owner, 2026-12-03): the swell, one 7 seconds long, again
-- and again from LAYER_FROM seconds in, a new one every LAYER_EVERY seconds rising as the last dies away, each a little
-- higher or lower (LAYER_PITCH) so it never sounds looped; how loud (the swell is some 10 dB louder than the music).
local LAYER_VOLUME, LAYER_FROM, LAYER_EVERY, LAYER_PITCH =
	0.3, 0.5, NumberRange.new(4.2, 5.2), NumberRange.new(0.92, 1.05)

local track: Sound? = nil
local holds = 0
local quiets = 0
-- Whether the music has been stopped for good (Music.stop).
local stopped = false
-- The storm's crossfade: where it is (0 the track, 1 the storm's), where it goes, and how many seconds the whole way
-- takes; the storm's two voices, taking turns through its loop, the one playing the pass now first.
local storm, stormWant, stormFade = 0, 0, 1
local voices: { Sound } = {}
local winds: Sound? = nil
local nextLayer = 0
local rng = Random.new()
local stepping: RBXScriptConnection? = nil

-- The music's own group for the track (the lobby's or the match's) and for the storm's, inside the "Music" group
-- (Preferences), which the crossfade turns up and down.
local function subgroup(name: string): SoundGroup
	local music = Preferences.group("Music")
	local existing = music:FindFirstChild(name)
	if existing and existing:IsA("SoundGroup") then
		return existing
	end
	local group = Instance.new("SoundGroup")
	group.Name = name
	group.Volume = if name == "Storm" then 0 else 1
	group.Parent = music
	return group
end

local function level(): number
	return if quiets > 0 then 0 else VOLUME
end

-- Keeps the music from starting until what it returns is called (at most HELD seconds after the loading screen).
function Music.hold(): () -> ()
	holds += 1
	local released = false
	return function()
		if not released then
			released = true
			holds -= 1
		end
	end
end

function Music.start()
	local lobby = Workspace:GetAttribute("Role") == "Lobby"
	local group = subgroup("Track")
	local sound = Instance.new("Sound")
	sound.Name = if lobby then "MenuMusic" else "MatchMusic"
	sound.SoundId = if lobby then Assets.MenuMusic else Assets.Music
	sound.Looped = true
	sound.Volume = 0
	sound.SoundGroup = group
	sound.Parent = group
	track = sound
	Loading.need(sound)
	task.spawn(pcall, ContentProvider.PreloadAsync, ContentProvider, { sound })
	task.spawn(function()
		Loading.waitGone()
		local since = os.clock()
		while holds > 0 and os.clock() - since < HELD do
			task.wait(0.05)
		end
		if track ~= sound then
			return
		end
		Trace.mark("music.start", { name = sound.Name, held = math.floor((os.clock() - since) * 100) / 100 })
		sound:Play()
		TweenService:Create(sound, TweenInfo.new(if lobby then FADE_IN else MATCH_FADE_IN), { Volume = level() }):Play()
	end)
end

-- Fades the music out until what it returns is called, then back in (a dance's song in the lobby, EmoteSong).
function Music.quiet(): () -> ()
	quiets += 1
	local function fade()
		local sound = track
		if sound and sound.IsPlaying then
			TweenService:Create(sound, TweenInfo.new(QUIET_FADE), { Volume = level() }):Play()
		end
	end
	fade()
	local released = false
	return function()
		if not released then
			released = true
			quiets -= 1
			fade()
		end
	end
end

local function voice(): Sound
	local sound = Instance.new("Sound")
	sound.Name = "StormMusic"
	sound.SoundId = Assets.StormMusic
	sound.Volume = 0
	local group = subgroup("Storm")
	sound.SoundGroup = group
	sound.Parent = group
	return sound
end

-- How loud a voice of the storm's track is at `at` seconds into it: up over the overlap after the loop's start (but
-- the first pass, which starts at full), down over it before the loop's end.
local function voiceLevel(at: number, first: boolean): number
	local from, to = Assets.StormMusicLoop[1], Assets.StormMusicLoop[2]
	local up = if first then 1 else math.clamp((at - from) / STORM_OVERLAP, 0, 1)
	local down = math.clamp((to - at) / STORM_OVERLAP, 0, 1)
	return math.sin(math.min(up, down) * math.pi / 2) * STORM_VOLUME
end

local function stepStorm(dt: number)
	local rate = dt / math.max(stormFade, 0.05)
	storm = if stormWant > storm then math.min(stormWant, storm + rate) else math.max(stormWant, storm - rate)
	-- Equal power, so the music never dips in the middle of the crossfade.
	local x = storm * storm * (3 - 2 * storm)
	subgroup("Track").Volume = math.cos(x * math.pi / 2)
	subgroup("Storm").Volume = math.sin(x * math.pi / 2)
	if storm <= 0 and stormWant <= 0 then
		for _, sound in voices do
			sound:Destroy()
		end
		table.clear(voices)
		if winds then
			winds:Destroy()
			winds = nil
		end
		if stepping then
			stepping:Disconnect()
			stepping = nil
		end
		return
	end
	local from, to = Assets.StormMusicLoop[1], Assets.StormMusicLoop[2]
	if not winds then
		local group = subgroup("Storm")
		local sound = Instance.new("Sound")
		sound.Name = "StormWinds"
		sound.SoundId = Assets.StormWinds
		sound.Volume = WINDS_VOLUME
		sound.Looped = true
		sound.SoundGroup = group
		sound.Parent = group
		sound:Play()
		winds = sound
	end
	if os.clock() >= nextLayer then
		nextLayer = os.clock() + rng:NextNumber(LAYER_EVERY.Min, LAYER_EVERY.Max)
		local group = subgroup("Storm")
		local layer = Instance.new("Sound")
		layer.Name = "StormSwell"
		layer.SoundId = Assets.StormSwell
		layer.Volume = LAYER_VOLUME
		layer.PlaybackSpeed = rng:NextNumber(LAYER_PITCH.Min, LAYER_PITCH.Max)
		layer.TimePosition = LAYER_FROM
		layer.SoundGroup = group
		layer.Parent = group
		layer:Play()
		Debris:AddItem(layer, 12)
	end
	if #voices == 0 then
		local first = voice()
		first:SetAttribute("First", true)
		first.TimePosition = from
		first:Play()
		table.insert(voices, first)
	end
	local lead = voices[1]
	if lead.TimePosition >= to - STORM_OVERLAP and not voices[2] then
		local following = voice()
		following.TimePosition = from
		following:Play()
		table.insert(voices, following)
	end
	if lead.TimePosition >= to or not lead.IsPlaying and lead.TimePosition > from then
		lead:Destroy()
		table.remove(voices, 1)
	end
	for _, sound in voices do
		sound.Volume = voiceLevel(sound.TimePosition, sound:GetAttribute("First") == true)
	end
end

-- Crossfades from the track to the storm's over `seconds` while `on`, and back (the beast's storm, StormView).
function Music.storm(on: boolean, seconds: number)
	if Assets.StormMusic == "" then
		return
	end
	stormWant = if on and not stopped then 1 else 0
	stormFade = seconds
	if not stepping and (stormWant > 0 or storm > 0) then
		stepping = RunService.Heartbeat:Connect(stepStorm)
	end
end

-- Fades the music out over `seconds` and leaves it off.
function Music.stop(seconds: number)
	stopped = true
	Music.storm(false, seconds)
	local sound = track
	if not sound then
		return
	end
	track = nil
	local fade = TweenService:Create(sound, TweenInfo.new(seconds), { Volume = 0 })
	fade.Completed:Connect(function()
		sound:Destroy()
	end)
	fade:Play()
end

return Music
