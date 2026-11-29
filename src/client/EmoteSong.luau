-- The song a dance plays while it lasts (Config.Emotes.Songs; owner, 2026-11-27), looped, in the "Music" SoundGroup
-- (Preferences), fading in and out with it: the player's own hero's flat, as loud wherever the camera is, and in the
-- lobby with the menu's music quiet till it ends (Music.quiet); another player's hero's from where he dances, heard
-- only near him (NEAR to FAR studs).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local Music = require(script.Parent.Music)
local Preferences = require(script.Parent.Preferences)

local EmoteSong = {}

local VOLUME = 0.3
-- Seconds it fades in and out over.
local FADE_IN, FADE_OUT = 0.25, 0.5
-- Another's song is heard at full strength within NEAR studs of him, fading out to nothing at FAR.
local NEAR, FAR = 12, 45

export type Song = { sound: Sound, loud: () -> () }

-- Starts emote `id`'s song: from `dancer` (another player's hero), or flat for the player's own without; nil when the
-- emote has no song.
function EmoteSong.play(id: string, dancer: BasePart?): Song?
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
	sound.Parent = dancer or SoundService
	sound:Play()
	TweenService:Create(sound, TweenInfo.new(FADE_IN), { Volume = VOLUME }):Play()
	local lobby = Workspace:GetAttribute("Role") == "Lobby"
	return { sound = sound, loud = if lobby and not dancer then Music.quiet() else function() end }
end

-- Fades `song` out and lets the music back in.
function EmoteSong.stop(song: Song?)
	if not song then
		return
	end
	song.loud()
	local sound = song.sound
	local fade = TweenService:Create(sound, TweenInfo.new(FADE_OUT), { Volume = 0 })
	fade.Completed:Connect(function()
		sound:Destroy()
	end)
	fade:Play()
end

return EmoteSong
