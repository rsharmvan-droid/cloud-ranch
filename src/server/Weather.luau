--[[
	Weather: every few minutes a storm rolls over the whole server.
	When it passes, each penned cloud may mutate (see Config.Weather).

	The current weather is shared with players through attributes on
	ReplicatedStorage.GameState:
	  Weather        "" or a key of Config.Weather.Types
	  WeatherEndsAt  server time when the current storm ends
	  NextWeatherAt  server time when the next storm starts
]]

local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Util = require(ReplicatedStorage.Shared.Util)

local Weather = {}

function Weather.init(gameState: Instance, onStormEnd: (string) -> ())
	local interval = if RunService:IsStudio()
		then Config.Weather.StudioIntervalSeconds
		else Config.Weather.IntervalSeconds
	local duration = Config.Weather.DurationSeconds
	local rng = Random.new()

	local weights = {}
	for name, info in Config.Weather.Types do
		weights[name] = info.weight
	end

	gameState:SetAttribute("Weather", "")
	gameState:SetAttribute("WeatherEndsAt", 0)

	task.spawn(function()
		while true do
			gameState:SetAttribute("Weather", "")
			gameState:SetAttribute("NextWeatherAt", workspace:GetServerTimeNow() + interval)
			task.wait(interval)

			local name = Util.pickWeighted(rng, weights)
			gameState:SetAttribute("WeatherEndsAt", workspace:GetServerTimeNow() + duration)
			gameState:SetAttribute("Weather", name)
			task.wait(duration)

			local ok, err = pcall(onStormEnd, name)
			if not ok then
				warn("[Weather] Storm end failed: " .. tostring(err))
			end
		end
	end)
end

return Weather
