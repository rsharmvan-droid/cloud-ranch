--[[
	Cloud Ranch server entry point.
	Creates the remotes, builds the world and starts the game systems.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")

-- Phones and tablets play sideways (landscape) only.
StarterGui.ScreenOrientation = Enum.ScreenOrientation.LandscapeSensor

-- Camera: a steady, comfortable distance. Invisicam fades trees and fences
-- that block the view instead of snapping the camera in and out.
local Players = game:GetService("Players")
local StarterPlayer = game:GetService("StarterPlayer")
local CAMERA_MIN, CAMERA_MAX = 14, 45
StarterPlayer.CameraMinZoomDistance = CAMERA_MIN
StarterPlayer.CameraMaxZoomDistance = CAMERA_MAX
StarterPlayer.DevCameraOcclusionMode = Enum.DevCameraOcclusionMode.Invisicam
local function setCamera(player: Player)
	player.CameraMinZoomDistance = CAMERA_MIN
	player.CameraMaxZoomDistance = CAMERA_MAX
	player.DevCameraOcclusionMode = Enum.DevCameraOcclusionMode.Invisicam
end
Players.PlayerAdded:Connect(setCamera)
for _, player in Players:GetPlayers() do
	setCamera(player)
end

-- Remotes: how players' devices talk to the server.
local remotes = Instance.new("Folder")
remotes.Name = "Remotes"
for _, name in { "State", "Stats", "Toast", "OpenPanel" } do
	local event = Instance.new("RemoteEvent")
	event.Name = name
	event.Parent = remotes
end
local action = Instance.new("RemoteFunction")
action.Name = "Action"
action.Parent = remotes
remotes.Parent = ReplicatedStorage

-- Shared game state (weather) that every player can read.
local gameState = Instance.new("Folder")
gameState.Name = "GameState"
gameState.Parent = ReplicatedStorage

local World = require(script.World)
local Weather = require(script.Weather)
local Ranch = require(script.Ranch)

local shopPrompt = World.init()
Ranch.init(remotes, shopPrompt)
Weather.init(gameState, Ranch.onStormEnd)

print("[Cloud Ranch] Server started")
