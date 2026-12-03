--[[
	DataService: loads and saves each player's ranch with DataStoreService.

	In Studio, saving only works after you turn on
	Game Settings > Security > "Enable Studio Access to API Services"
	(the game must be published once first). Without it you can still play,
	but nothing is saved.
]]

local DataStoreService = game:GetService("DataStoreService")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)

local DataService = {}

-- profiles[player] = { data = table, canSave = boolean }
local profiles = {}

local store = nil
do
	local ok, result = pcall(function()
		return DataStoreService:GetDataStore(Config.DataStoreName)
	end)
	if ok then
		store = result
	else
		warn("[DataService] DataStores unavailable, progress will not save: " .. tostring(result))
	end
end

local function template()
	return {
		coins = 0,
		pending = 0, -- drizzle waiting in the tank
		lastOnline = 0,
		nextCloudId = 1,
		clouds = {}, -- ["c1"] = { id, type, level, mutation?, pen? }
		pensUnlocked = 1,
		penLevels = { 1, 1, 1, 1 },
		tutorialStep = 1, -- 1 catch, 2 collect, 3 tips, 0 done
		stormCharms = 0,
		shop = { id = 0, bought = {} },
		receipts = {},
		adViews = { day = 0, count = 0 },
		daily = { day = 0, streak = 0 }, -- last claimed UTC day number, current streak
		advent = { year = 0, opened = {} }, -- opened["d12"] = true
		codes = {}, -- codes["LAUNCH"] = true once redeemed
		stats = { caught = 0, hatched = 0, mutations = 0, merges = 0 },
	}
end

local function deepCopy(t)
	local copy = {}
	for k, v in t do
		copy[k] = if type(v) == "table" then deepCopy(v) else v
	end
	return copy
end

-- Fills in any fields added in newer versions of the game.
local function reconcile(data, defaults)
	for key, value in defaults do
		if data[key] == nil then
			data[key] = if type(value) == "table" then deepCopy(value) else value
		elseif type(value) == "table" and type(data[key]) == "table" then
			reconcile(data[key], value)
		end
	end
end

local function keyFor(player: Player): string
	return "player_" .. player.UserId
end

-- Returns the player's data, or nil if they left or loading failed.
function DataService.load(player: Player)
	local data = nil
	local canSave = store ~= nil

	if store then
		local attempts = if RunService:IsStudio() then 1 else 3
		local loaded = false
		for attempt = 1, attempts do
			local ok, result = pcall(function()
				return store:GetAsync(keyFor(player))
			end)
			if ok then
				data = result
				loaded = true
				break
			end
			warn(("[DataService] Load failed for %s (try %d): %s"):format(player.Name, attempt, tostring(result)))
			if attempt < attempts then
				task.wait(2 * attempt)
			end
		end

		if not loaded then
			if RunService:IsStudio() then
				-- Usually means Studio API access is off. Play without saving.
				canSave = false
			else
				-- Never let someone play on blank data: it would overwrite their save.
				player:Kick("We couldn't load your ranch. Please rejoin in a minute!")
				return nil
			end
		end
	end

	if type(data) ~= "table" then
		data = template()
	else
		reconcile(data, template())
	end

	if not player.Parent then
		return nil -- left while loading
	end

	profiles[player] = { data = data, canSave = canSave }
	return data
end

function DataService.get(player: Player)
	local profile = profiles[player]
	return profile and profile.data
end

function DataService.canSave(player: Player): boolean
	local profile = profiles[player]
	return profile ~= nil and profile.canSave
end

-- Returns { [player] = data } for everyone currently loaded.
function DataService.all()
	local list = {}
	for player, profile in profiles do
		list[player] = profile.data
	end
	return list
end

function DataService.save(player: Player): boolean
	local profile = profiles[player]
	if not profile or not profile.canSave or not store then
		return false
	end
	profile.data.lastOnline = os.time()
	for attempt = 1, 3 do
		local ok, err = pcall(function()
			store:UpdateAsync(keyFor(player), function()
				return profile.data
			end)
		end)
		if ok then
			return true
		end
		warn(("[DataService] Save failed for %s (try %d): %s"):format(player.Name, attempt, tostring(err)))
		task.wait(1)
	end
	return false
end

-- Saves and forgets a player who is leaving.
function DataService.release(player: Player)
	if profiles[player] then
		DataService.save(player)
		profiles[player] = nil
	end
end

-- Autosave everyone every few minutes.
task.spawn(function()
	while true do
		task.wait(Config.AutosaveSeconds)
		for player in profiles do
			task.spawn(DataService.save, player)
		end
	end
end)

-- Save everyone when the server shuts down.
game:BindToClose(function()
	local remaining = 0
	for player in profiles do
		remaining += 1
		task.spawn(function()
			DataService.save(player)
			remaining -= 1
		end)
	end
	local started = os.clock()
	while remaining > 0 and os.clock() - started < 25 do
		task.wait(0.1)
	end
end)

return DataService
