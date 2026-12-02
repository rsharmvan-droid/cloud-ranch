--[[
	Config: every number that shapes Cloud Ranch lives here.
	Change values here to rebalance the game. Both the server and the
	players' devices read this file, so prices and odds always match.
]]

local Config = {}

-- Saving --------------------------------------------------------------------
-- Changing this name starts everyone over with fresh data.
Config.DataStoreName = "CloudRanch_v1"
Config.AutosaveSeconds = 120

-- World ---------------------------------------------------------------------
Config.Plots = {
	Count = 8, -- islands per server (also the max players per server)
	Radius = 150, -- distance from the central hub to each island
	Height = 100, -- how high the islands float
	IslandRadius = 36,
	HubRadius = 30,
}
-- Removes the grey "Baseplate" part from Roblox's default template so the
-- islands really float. Set to false if you build your own map.
Config.RemoveBaseplate = true

-- Rarities and clouds -------------------------------------------------------
Config.RarityOrder = { "Common", "Uncommon", "Rare", "Legendary" }

Config.Rarities = {
	Common = { color = Color3.fromRGB(215, 220, 230), wildWeight = 70 },
	Uncommon = { color = Color3.fromRGB(95, 210, 125), wildWeight = 25 },
	Rare = { color = Color3.fromRGB(85, 160, 255), wildWeight = 4.5 },
	Legendary = { color = Color3.fromRGB(255, 195, 60), wildWeight = 0.5 },
}

-- income = drizzle coins per second at level 1 with no mutation
Config.CloudOrder = { "Puff", "Wisp", "Drizzle", "Breeze", "Fog", "Thunderhead", "Sunbeam", "Nimbus" }
Config.CloudTypes = {
	Puff = { rarity = "Common", income = 1, size = 1.0, color = Color3.fromRGB(255, 255, 255) },
	Wisp = { rarity = "Common", income = 1.5, size = 0.9, color = Color3.fromRGB(225, 235, 255) },
	Drizzle = { rarity = "Uncommon", income = 4, size = 1.05, color = Color3.fromRGB(165, 200, 235) },
	Breeze = { rarity = "Uncommon", income = 5, size = 1.0, color = Color3.fromRGB(185, 250, 225) },
	Fog = { rarity = "Rare", income = 14, size = 1.15, color = Color3.fromRGB(170, 170, 185) },
	Thunderhead = { rarity = "Rare", income = 20, size = 1.2, color = Color3.fromRGB(115, 115, 150) },
	Sunbeam = { rarity = "Legendary", income = 60, size = 1.3, color = Color3.fromRGB(255, 225, 140) },
	Nimbus = { rarity = "Legendary", income = 90, size = 1.35, color = Color3.fromRGB(255, 185, 230) },
}

-- Merging two identical clouds (same type and level) makes one cloud a level
-- higher. Each level multiplies income, so merging always beats keeping two.
Config.MaxLevel = 5
Config.LevelMultiplier = 2.5
-- Selling gives this many seconds' worth of the cloud's income.
Config.SellSeconds = 20

-- Weather and mutations -----------------------------------------------------
Config.Mutations = {
	Snowy = { multiplier = 2, color = Color3.fromRGB(170, 225, 255), material = Enum.Material.Glass },
	Charged = { multiplier = 3, color = Color3.fromRGB(255, 235, 80), material = Enum.Material.Neon },
	Rainbow = { multiplier = 5, color = Color3.fromRGB(255, 140, 220), material = Enum.Material.Neon },
}

Config.Weather = {
	IntervalSeconds = 8 * 60, -- time between storms in the live game
	StudioIntervalSeconds = 90, -- shorter while you test in Studio
	DurationSeconds = 45,
	CharmMultiplier = 2, -- a Storm Charm doubles the mutation chance for one storm
	Types = {
		-- chance = odds that EACH penned cloud mutates when the storm passes
		Snowstorm = { displayName = "Snowstorm", mutation = "Snowy", chance = 0.12, weight = 40 },
		Thunderstorm = { displayName = "Thunderstorm", mutation = "Charged", chance = 0.10, weight = 40 },
		RainbowStorm = { displayName = "Rainbow Storm", mutation = "Rainbow", chance = 0.06, weight = 20 },
	},
}

-- Pens ----------------------------------------------------------------------
-- Pens 1-3 are bought with coins. Pen 4 comes with the Extra Pen game pass.
Config.PenUnlockCosts = { 0, 500, 5000 }
Config.PenCapacities = { 4, 6, 8 } -- capacity at upgrade level 1, 2, 3
Config.PenUpgradeCosts = { 1000, 8000 } -- times the pen's number
Config.StorageLimit = 30 -- clouds not in a pen

-- Offline earnings ----------------------------------------------------------
Config.OfflineCapSeconds = 8 * 3600

-- Wild clouds ---------------------------------------------------------------
Config.Wild = {
	MaxPerIsland = 3,
	SpawnEverySeconds = 12,
	LifetimeSeconds = 90, -- uncaught clouds drift away after this
}

-- Sky Shop ------------------------------------------------------------------
-- The shop restocks for every server at the same moment. Each restock rolls
-- which eggs appear and how many each player can buy.
Config.ShopRestockSeconds = 5 * 60
Config.EggOrder = { "Fluff", "Misty", "Storm", "Golden" }
Config.Eggs = {
	Fluff = {
		displayName = "Fluff Egg",
		price = 100,
		odds = { Common = 80, Uncommon = 19, Rare = 1 },
		stock = { 3, 5 },
		appearChance = 1,
	},
	Misty = {
		displayName = "Misty Egg",
		price = 1500,
		odds = { Common = 30, Uncommon = 55, Rare = 14, Legendary = 1 },
		stock = { 1, 3 },
		appearChance = 1,
	},
	Storm = {
		displayName = "Storm Egg",
		price = 15000,
		odds = { Uncommon = 40, Rare = 52, Legendary = 8 },
		stock = { 1, 2 },
		appearChance = 0.6,
	},
	Golden = {
		displayName = "Golden Egg",
		price = 75000,
		odds = { Rare = 70, Legendary = 30 },
		stock = { 1, 1 },
		appearChance = 0.25,
	},
}

-- Monetization --------------------------------------------------------------
-- Create these on the Creator Dashboard, then paste the IDs here.
-- While an ID is 0, the item shows as "coming soon" and can't be bought.
Config.GamePasses = {
	ExtraPen = { id = 0, displayName = "Extra Pen", description = "Unlocks a 4th pen on your island." },
	DoubleDrizzle = { id = 0, displayName = "2x Drizzle", description = "All your clouds earn double, forever." },
	AutoCollect = { id = 0, displayName = "Auto Collect", description = "Drizzle goes straight into your coins." },
}
Config.PassOrder = { "ExtraPen", "DoubleDrizzle", "AutoCollect" }

Config.DevProducts = {
	StormCharm = {
		id = 0,
		displayName = "Storm Charm",
		description = "Doubles mutation odds for your clouds in the next storm.",
	},
}

-- Testing -------------------------------------------------------------------
-- When true, you own every game pass while playing in Studio (never live).
Config.StudioGiveAllPasses = false

return Config
