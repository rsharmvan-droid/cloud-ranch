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

	local function currentWeights()
		local weights = {}
		local eventOn = Util.weeklyEventActive(os.time())
		for name, info in Config.Weather.Types do
			local weight = info.weight
			if eventOn and Config.WeeklyEvent.ExtraWeights[name] then
				weight += Config.WeeklyEvent.ExtraWeights[name]
			end
			if weight > 0 then
				weights[name] = weight
			end
		end
		return weights
	end

	-- Keep the event banner up to date for everyone.
	task.spawn(function()
		while true do
			local eventOn = Util.weeklyEventActive(os.time())
			gameState:SetAttribute("Event", if eventOn then Config.WeeklyEvent.Name else "")
			task.wait(30)
		end
	end)

	gameState:SetAttribute("Weather", "")
	gameState:SetAttribute("WeatherEndsAt", 0)

	task.spawn(function()
		while true do
			gameState:SetAttribute("Weather", "")
			gameState:SetAttribute("NextWeatherAt", workspace:GetServerTimeNow() + interval)
			task.wait(interval)

			local name = Util.pickWeighted(rng, currentWeights())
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
