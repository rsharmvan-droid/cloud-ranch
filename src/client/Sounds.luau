--[[
	Sounds: background music and little sound effects.

	Every sound comes from Roblox's Creator Store and is licensed for use in
	Roblox games (music courtesy of APM Music, effects by Pro Sound Effects).
	To swap one, find a sound in the Creator Store (Audio), copy the number in
	its link and replace the ID below.
]]

local SoundService = game:GetService("SoundService")
local ContentProvider = game:GetService("ContentProvider")

local Sounds = {}

local MUSIC = {
	{ id = 9040567614, volume = 0.22 }, -- Joyful Piano Story
	{ id = 1835965894, volume = 0.2 }, -- Happy Carrousel (Alt 1)
}

-- name = { id, volume, pitch range }
local EFFECTS = {
	click = { id = 9112872239, volume = 0.25, pitch = { 1.4, 1.6 } }, -- soft bubble pop
	catch = { id = 9112872239, volume = 0.6, pitch = { 1.0, 1.15 } }, -- bubble pop
	coins = { id = 9113849492, volume = 0.5, pitch = { 0.95, 1.1 } }, -- coin jingle
	hatch = { id = 9116394545, volume = 0.55, pitch = { 1.0, 1.1 } }, -- magic chime
	levelUp = { id = 9125644775, volume = 0.55, pitch = { 1.0, 1.1 } }, -- twirling sparkle
	mutate = { id = 9116395089, volume = 0.65, pitch = { 0.95, 1.05 } }, -- big chime cluster
	error = { id = 9112872239, volume = 0.35, pitch = { 0.6, 0.7 } }, -- low pop
	thunder = { id = 9120018411, volume = 0.45, pitch = { 1, 1 } }, -- distant rumble
}

local soundGroup = Instance.new("SoundGroup")
soundGroup.Name = "CloudRanchSounds"
soundGroup.Parent = SoundService

local musicGroup = Instance.new("SoundGroup")
musicGroup.Name = "CloudRanchMusic"
musicGroup.Parent = SoundService

local effectSounds = {}
for name, info in EFFECTS do
	local sound = Instance.new("Sound")
	sound.Name = name
	sound.SoundId = "rbxassetid://" .. info.id
	sound.Volume = info.volume
	sound.SoundGroup = soundGroup
	sound.Parent = soundGroup
	effectSounds[name] = sound
end

local rng = Random.new()

function Sounds.play(name: string)
	local template = effectSounds[name]
	local info = EFFECTS[name]
	if not template then
		return
	end
	-- Play a copy so the same sound can overlap itself.
	local sound = template:Clone()
	sound.PlaybackSpeed = rng:NextNumber(info.pitch[1], info.pitch[2])
	sound.Parent = soundGroup
	sound:Play()
	sound.Ended:Once(function()
		sound:Destroy()
	end)
	task.delay(10, function()
		if sound.Parent then
			sound:Destroy()
		end
	end)
end

local thunderSound: Sound? = nil

-- Called when the weather changes.
function Sounds.setWeather(name: string)
	if thunderSound then
		thunderSound:Stop()
		thunderSound:Destroy()
		thunderSound = nil
	end
	if name == "Thunderstorm" then
		thunderSound = effectSounds.thunder:Clone()
		thunderSound.Looped = true
		thunderSound.Parent = soundGroup
		thunderSound:Play()
	elseif name ~= "" then
		Sounds.play("levelUp")
	end
end

-- Picks a sound for a message shown to the player.
function Sounds.forMessage(text: string, kind: string?)
	if kind == "bad" then
		Sounds.play("error")
	elseif string.find(text, "rolling in") then
		return -- the storm already has its own sound
	elseif string.find(text, "^Caught") then
		Sounds.play("catch")
		task.delay(0.15, Sounds.play, "hatch")
	elseif string.find(text, "mutated") or string.find(text, "streak!") or string.find(text, "December %d+: you got") then
		Sounds.play("mutate")
	elseif string.find(text, "^Merged") then
		Sounds.play("levelUp")
	elseif string.find(text, "hatched") then
		Sounds.play("hatch")
	elseif string.find(text, "coins") then
		Sounds.play("coins")
	elseif kind == "good" then
		Sounds.play("hatch")
	end
end

-- Music: plays the tracks in turn, forever.
local musicOn = true
local currentTrack: Sound? = nil

function Sounds.setMusic(on: boolean)
	musicOn = on
	musicGroup.Volume = if on then 1 else 0
end

function Sounds.isMusicOn(): boolean
	return musicOn
end

task.spawn(function()
	local tracks = {}
	for i, info in MUSIC do
		local sound = Instance.new("Sound")
		sound.Name = "Music" .. i
		sound.SoundId = "rbxassetid://" .. info.id
		sound.Volume = info.volume
		sound.SoundGroup = musicGroup
		sound.Parent = musicGroup
		tracks[i] = sound
	end
	pcall(function()
		ContentProvider:PreloadAsync(tracks)
	end)
	local index = 1
	while true do
		currentTrack = tracks[index]
		currentTrack:Play()
		if currentTrack.TimeLength > 0 then
			currentTrack.Ended:Wait()
		else
			task.wait(120)
			currentTrack:Stop()
		end
		task.wait(2)
		index = index % #tracks + 1
	end
end)

return Sounds
