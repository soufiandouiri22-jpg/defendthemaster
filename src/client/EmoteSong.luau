-- The song a dance plays while it lasts (Config.Emotes.Songs; owner, 2026-11-27), looped, in the "Music" SoundGroup
-- (Preferences), fading in and out with it: the player's own hero's flat, as loud wherever the camera is, and in the
-- lobby with the menu's music quiet till it ends (Music.quiet); another player's hero's from where he dances, heard
-- only near him (NEAR to FAR studs). In the lobby a party member's dance on his podium plays flat too, but `muffled`:
-- softer and dull, as through a wall, as in Fortnite's lobby (owner, 2026-11-29), and the player's own of the same
-- emote takes it over at full strength (EmoteSong.muffle).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local Music = require(script.Parent.Music)
local Preferences = require(script.Parent.Preferences)

local EmoteSong = {}

local VOLUME = 0.3
-- A party member's song, this much of the player's own, its highs this many decibels down.
local MUFFLED, MUFFLE_HIGH, MUFFLE_MID = 0.45, -14, -4
-- Seconds it fades in and out over.
local FADE_IN, FADE_OUT = 0.25, 0.5
-- Another's song is heard at full strength within NEAR studs of him, fading out to nothing at FAR.
local NEAR, FAR = 12, 45

export type Song = { sound: Sound, loud: () -> (), dull: EqualizerSoundEffect? }

-- Every song playing, at how loud it plays; all are silent while a match's cards are up (EmoteSong.silence).
local live: { [Sound]: number } = {}
local silenced = false

local function fadeTo(sound: Sound, seconds: number)
	TweenService:Create(sound, TweenInfo.new(seconds), { Volume = if silenced then 0 else live[sound] or 0 }):Play()
end

-- Starts emote `id`'s song: from `dancer` (another player's hero), or flat for the player's own without, `muffled` for
-- a party member's on his podium; nil when the emote has no song.
function EmoteSong.play(id: string, dancer: BasePart?, muffled: boolean?): Song?
	local songId = Config.Emotes.Songs[id]
	if not songId then
		return nil
	end
	local sound = Instance.new("Sound")
	sound.Name = "EmoteSong"
	sound.SoundId = songId
	sound.Looped = true
	sound.Volume = 0
	sound.SoundGroup = Preferences.group("Music")
	if dancer then
		sound.RollOffMode = Enum.RollOffMode.InverseTapered
		sound.RollOffMinDistance = NEAR
		sound.RollOffMaxDistance = FAR
	end
	local dull = Instance.new("EqualizerSoundEffect")
	dull.LowGain = 0
	dull.MidGain = MUFFLE_MID
	dull.HighGain = MUFFLE_HIGH
	dull.Enabled = muffled == true
	dull.Parent = sound
	sound.Parent = dancer or SoundService
	sound:Play()
	live[sound] = VOLUME * (if muffled then MUFFLED else 1)
	sound.Destroying:Connect(function()
		live[sound] = nil
	end)
	fadeTo(sound, FADE_IN)
	local lobby = Workspace:GetAttribute("Role") == "Lobby"
	return { sound = sound, loud = if lobby and not dancer then Music.quiet() else function() end, dull = dull }
end

-- Makes `song` a party member's, muffled, or the player's own at full strength.
function EmoteSong.muffle(song: Song, muffled: boolean)
	if song.dull then
		song.dull.Enabled = muffled
	end
	if live[song.sound] then
		live[song.sound] = VOLUME * (if muffled then MUFFLED else 1)
		fadeTo(song.sound, FADE_IN)
	end
end

-- Silences every song, those playing and those still to start, over `seconds`, or lets them back in: a match's cards
-- are quiet (VersusView.travel; owner, 2026-11-30).
function EmoteSong.silence(on: boolean, seconds: number)
	silenced = on
	for sound in live do
		fadeTo(sound, seconds)
	end
end

-- Fades `song` out and lets the music back in.
function EmoteSong.stop(song: Song?)
	if not song then
		return
	end
	song.loud()
	local sound = song.sound
	live[sound] = nil
	local fade = TweenService:Create(sound, TweenInfo.new(FADE_OUT), { Volume = 0 })
	fade.Completed:Connect(function()
		sound:Destroy()
	end)
	fade:Play()
end

return EmoteSong
