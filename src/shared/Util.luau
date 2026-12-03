--[[
	Util: small helpers shared by the server and the players' devices.
]]

local Config = require(script.Parent.Config)

local Util = {}

function Util.levelMultiplier(level: number): number
	return Config.LevelMultiplier ^ (level - 1)
end

function Util.mutationMultiplier(mutation: string?): number
	if mutation and Config.Mutations[mutation] then
		return Config.Mutations[mutation].multiplier
	end
	return 1
end

-- Coins per second for one cloud (before game pass boosts).
function Util.cloudIncome(cloud): number
	local info = Config.CloudTypes[cloud.type]
	if not info then
		return 0
	end
	return info.income * Util.levelMultiplier(cloud.level or 1) * Util.mutationMultiplier(cloud.mutation)
end

function Util.sellValue(cloud): number
	return math.max(5, math.floor(Util.cloudIncome(cloud) * Config.SellSeconds))
end

function Util.cloudName(cloud): string
	local name = cloud.type .. " Lv" .. tostring(cloud.level or 1)
	if cloud.mutation then
		name = cloud.mutation .. " " .. name
	end
	return name
end

local SUFFIXES = { "", "K", "M", "B", "T", "Qa" }

function Util.formatNumber(n: number): string
	if n < 1000 then
		if n ~= math.floor(n) and n < 100 then
			return string.format("%.1f", n)
		end
		return tostring(math.floor(n))
	end
	local i = 1
	while n >= 1000 and i < #SUFFIXES do
		n = n / 1000
		i += 1
	end
	return string.format("%.2f", n):gsub("%.?0+$", "") .. SUFFIXES[i]
end

function Util.formatTime(seconds: number): string
	seconds = math.max(0, math.floor(seconds))
	if seconds >= 3600 then
		return string.format("%d:%02d:%02d", math.floor(seconds / 3600), math.floor(seconds / 60) % 60, seconds % 60)
	end
	return string.format("%d:%02d", math.floor(seconds / 60), seconds % 60)
end

-- Picks a key from { key = weight }. Keys are sorted so a seeded Random
-- gives the same answer in every server.
function Util.pickWeighted(rng: Random, weights): string
	local keys = {}
	local total = 0
	for key, weight in weights do
		table.insert(keys, key)
		total += weight
	end
	table.sort(keys)
	local roll = rng:NextNumber() * total
	for _, key in keys do
		roll -= weights[key]
		if roll <= 0 then
			return key
		end
	end
	return keys[#keys]
end

-- Cloud types of a rarity that can be found wild or in eggs (not limited ones).
function Util.typesOfRarity(rarity: string)
	local list = {}
	for _, typeName in Config.CloudOrder do
		if Config.CloudTypes[typeName].rarity == rarity and not Config.CloudTypes[typeName].limited then
			table.insert(list, typeName)
		end
	end
	return list
end

-- Rolls a rarity from weights like { Common = 80, Rare = 20 }, then a cloud
-- type of that rarity.
function Util.rollCloudType(rng: Random, rarityWeights): string
	local rarity = Util.pickWeighted(rng, rarityWeights)
	local list = Util.typesOfRarity(rarity)
	return list[rng:NextInteger(1, #list)]
end

function Util.wildRarityWeights()
	local weights = {}
	for rarity, info in Config.Rarities do
		weights[rarity] = info.wildWeight
	end
	return weights
end

-- "Common 80% · Uncommon 19% · Rare 1%"
function Util.oddsText(odds): string
	local total = 0
	for _, weight in odds do
		total += weight
	end
	local parts = {}
	for _, rarity in Config.RarityOrder do
		local weight = odds[rarity]
		if weight and weight > 0 then
			local pct = weight / total * 100
			local pctText = pct >= 1 and string.format("%d%%", math.floor(pct + 0.5)) or string.format("%.1f%%", pct)
			table.insert(parts, rarity .. " " .. pctText)
		end
	end
	return table.concat(parts, " · ")
end

-- Coins a coin pack gives, based on the player's current income per second.
function Util.coinPackAmount(product, rate: number): number
	return math.max(product.minCoins or 0, math.floor(rate * (product.seconds or 0)))
end

-- Is the weekly event on right now? (Checked in UTC so every server agrees.)
function Util.weeklyEventActive(now: number): boolean
	if Config.WeeklyEvent.ForceOn then
		return true
	end
	local wday = os.date("!*t", math.floor(now)).wday
	return table.find(Config.WeeklyEvent.Days, wday) ~= nil
end

-- Day number used to reset daily limits.
function Util.dayNumber(now: number): number
	return math.floor(now / 86400)
end

-- Rewards (daily streak and advent calendar) --------------------------------------

-- What a reward is worth in coins for a player earning `rate` per second.
function Util.rewardCoins(reward, rate: number): number
	return math.max(reward.minCoins or 0, math.floor((rate or 0) * (reward.seconds or 0)))
end

function Util.rewardIcon(reward): string
	if reward.kind == "coins" then
		return "💰"
	elseif reward.kind == "charm" then
		return "🍀"
	elseif reward.kind == "egg" then
		return if reward.egg == "Golden" then "🌟" else "🥚"
	elseif reward.kind == "cloud" then
		return "☁️"
	end
	return "🎁"
end

-- "3,000 coins", "2 Storm Charms", "Storm Egg", "Snowy Frosty cloud"
function Util.rewardText(reward, rate: number): string
	if reward.kind == "coins" then
		return Util.formatNumber(Util.rewardCoins(reward, rate)) .. " coins"
	elseif reward.kind == "charm" then
		local n = reward.count or 1
		return if n == 1 then "1 Storm Charm" else n .. " Storm Charms"
	elseif reward.kind == "egg" then
		local n = reward.count or 1
		local name = Config.Eggs[reward.egg].displayName
		return if n == 1 then name else n .. " " .. name .. "s"
	elseif reward.kind == "cloud" then
		local name = reward.type
		if reward.mutation then
			name = reward.mutation .. " " .. name
		end
		local limited = Config.CloudTypes[reward.type] and Config.CloudTypes[reward.type].limited
		return name .. (if limited then " (limited cloud!)" else " cloud")
	end
	return "a gift"
end

-- Index into Config.DailyRewards for a streak of `streak` days (1 = first day).
function Util.dailyIndex(streak: number): number
	return ((math.max(streak, 1) - 1) % #Config.DailyRewards) + 1
end

-- Advent calendar: returns (visible, day) where day is today's date in December
-- (UTC), or nil outside the calendar window.
function Util.adventToday(now: number, isStudio: boolean?)
	local advent = Config.Advent
	if isStudio and advent.StudioForceDay then
		return true, advent.StudioForceDay
	end
	local t = os.date("!*t", math.floor(now))
	if t.year ~= advent.Year or t.month ~= advent.Month then
		return false, nil
	end
	local visible = t.day >= advent.ShowFromDay and t.day <= advent.ShowUntilDay
	return visible, t.day
end

-- Sky Shop -------------------------------------------------------------------
function Util.restockId(now: number): number
	return math.floor(now / Config.ShopRestockSeconds)
end

-- The same restockId always gives the same offers, in every server.
function Util.shopOffers(restockId: number)
	local rng = Random.new(restockId * 7919 + 17)
	local offers = {}
	for _, eggName in Config.EggOrder do
		local egg = Config.Eggs[eggName]
		local appears = rng:NextNumber() <= egg.appearChance
		local stock = rng:NextInteger(egg.stock[1], egg.stock[2])
		if appears then
			table.insert(offers, { egg = eggName, stock = stock })
		end
	end
	return offers
end

return Util
