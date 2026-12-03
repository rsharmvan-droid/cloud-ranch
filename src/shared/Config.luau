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
	-- Limited clouds: never wild or in eggs. Only from events like the advent calendar.
	Frosty = { rarity = "Rare", income = 18, size = 1.1, color = Color3.fromRGB(205, 240, 255), limited = true },
	Jingle = { rarity = "Legendary", income = 110, size = 1.35, color = Color3.fromRGB(255, 130, 130), limited = true },
}
Config.LimitedOrder = { "Frosty", "Jingle" }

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
	Aurora = { multiplier = 8, color = Color3.fromRGB(90, 255, 200), material = Enum.Material.Neon },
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
		-- Only happens during the weekly event (weight 0 the rest of the week).
		AuroraStorm = { displayName = "Aurora Storm", mutation = "Aurora", chance = 0.05, weight = 0 },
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
	ExtraPen = { id = 2107114987, displayName = "Extra Pen", description = "Unlocks a 4th pen on your island." },
	DoubleDrizzle = { id = 2108752410, displayName = "2x Drizzle", description = "All your clouds earn double, forever." },
	AutoCollect = { id = 2104139057, displayName = "Auto Collect", description = "Drizzle goes straight into your coins." },
	BiggerNet = {
		id = 2108891438,
		displayName = "Bigger Net",
		description = "Wild clouds come twice as often, and rare ones are twice as likely.",
	},
}
Config.PassOrder = { "BiggerNet", "AutoCollect", "DoubleDrizzle", "ExtraPen" }
-- Little pictures shown next to each item in the Store.
Config.Icons = {
	ExtraPen = "🏡",
	DoubleDrizzle = "⚡",
	AutoCollect = "🧲",
	BiggerNet = "🥅",
	StormCharm = "🍀",
	CoinsSmall = "💰",
	CoinsMedium = "💰",
	CoinsLarge = "💎",
	StormEggBundle = "🥚",
	GoldenEgg = "🌟",
	AdStormCharm = "📺",
}

-- Bigger Net pass ----------------------------------------------------------------
Config.BiggerNet = {
	SpawnSpeed = 2, -- wild clouds spawn this many times as often
	ExtraWild = 2, -- more wild clouds can float over the island at once
	Luck = { Uncommon = 1.5, Rare = 2, Legendary = 2 }, -- wild rarity weight multipliers
}

-- kind = "charm"  : one Storm Charm
--        "coins"  : coins worth `seconds` of the player's current income, at least `minCoins`
--        "eggs"   : hatches `count` eggs of type `egg` (ignores shop stock)
--        "adCharm": the free Storm Charm a player gets for watching a rewarded video ad
Config.DevProducts = {
	StormCharm = {
		id = 3738352910,
		kind = "charm",
		displayName = "Storm Charm",
		description = "Doubles mutation odds for your clouds in the next storm.",
		suggestedPrice = 25,
	},
	CoinsSmall = {
		id = 3738353122,
		kind = "coins",
		seconds = 15 * 60,
		minCoins = 750,
		displayName = "Pouch of Drizzle",
		description = "15 minutes of your income, instantly.",
		suggestedPrice = 29,
	},
	CoinsMedium = {
		id = 3738353200,
		kind = "coins",
		seconds = 60 * 60,
		minCoins = 4000,
		displayName = "Bucket of Drizzle",
		description = "1 hour of your income, instantly.",
		suggestedPrice = 99,
	},
	CoinsLarge = {
		id = 3738353337,
		kind = "coins",
		seconds = 8 * 60 * 60,
		minCoins = 40000,
		displayName = "Cloudburst",
		description = "8 hours of your income, instantly.",
		suggestedPrice = 499,
	},
	StormEggBundle = {
		id = 3738354585,
		kind = "eggs",
		egg = "Storm",
		count = 3,
		displayName = "Storm Egg Bundle",
		description = "Hatch 3 Storm Eggs right now, no stock needed.",
		suggestedPrice = 149,
	},
	GoldenEgg = {
		id = 3738354667,
		kind = "eggs",
		egg = "Golden",
		count = 1,
		displayName = "Golden Egg",
		description = "Hatch a Golden Egg: 30% Legendary.",
		suggestedPrice = 199,
	},
	AdStormCharm = {
		id = 3738354790,
		kind = "adCharm",
		displayName = "Free Storm Charm",
		description = "Reward for watching a short ad. Make this product, but players never pay for it.",
		suggestedPrice = 5,
	},
}
Config.ProductOrder = { "CoinsSmall", "CoinsMedium", "CoinsLarge", "StormEggBundle", "GoldenEgg", "StormCharm" }

-- Rewarded video ads ----------------------------------------------------------
-- Players choose to watch an ad and get a free Storm Charm. Roblox pays you
-- per view. Ads only show in the live game to eligible players, never in Studio.
Config.Ads = {
	Enabled = true,
	DailyLimit = 3,
}

-- Weekly event ----------------------------------------------------------------
-- Every weekend (UTC), storms are stronger and the rare Aurora Storm can roll.
Config.WeeklyEvent = {
	Name = "Aurora Weekend",
	Days = { 7, 1 }, -- os.date wday: 1 = Sunday, 7 = Saturday
	ChanceMultiplier = 1.5, -- mutation odds during the event
	ExtraWeights = { AuroraStorm = 25 },
	ForceOn = false, -- set true to test the event any day
}

-- Daily reward ------------------------------------------------------------------
-- Log in on back-to-back days (UTC) to climb the streak. Missing a day starts
-- it over at day 1. After day 7 the cycle repeats.
-- Reward kinds: coins (seconds of income, at least minCoins), charm (count),
-- egg (hatches count eggs of type egg), cloud (type, optional mutation).
Config.DailyRewards = {
	{ kind = "coins", seconds = 5 * 60, minCoins = 250 },
	{ kind = "egg", egg = "Fluff", count = 2 },
	{ kind = "coins", seconds = 15 * 60, minCoins = 800 },
	{ kind = "charm", count = 1 },
	{ kind = "egg", egg = "Misty", count = 1 },
	{ kind = "coins", seconds = 45 * 60, minCoins = 3000 },
	{ kind = "egg", egg = "Storm", count = 1 },
}

-- Codes ---------------------------------------------------------------------------
-- Free codes players type in the Store. Each works once per player.
-- Add new ones with each update and post them in the game description.
Config.Codes = {
	LAUNCH = { kind = "coins", seconds = 15 * 60, minCoins = 1000 },
	SNOWDAY = { kind = "charm", count = 2 },
	FLUFFY = { kind = "egg", egg = "Misty", count = 1 },
}

-- Advent calendar -----------------------------------------------------------------
-- One gift a day from Dec 5 to Dec 25 (UTC). Only today's door can be opened.
-- The calendar button shows from ShowFromDay so players see it coming.
Config.Advent = {
	Year = 2026,
	Month = 12,
	ShowFromDay = 1,
	ShowUntilDay = 31,
	FirstDay = 5,
	LastDay = 25,
	StudioForceDay = nil, -- set to a day number (e.g. 12) to test in Studio
	Gifts = {
		[5] = { kind = "coins", seconds = 10 * 60, minCoins = 500 },
		[6] = { kind = "charm", count = 1 },
		[7] = { kind = "egg", egg = "Misty", count = 1 },
		[8] = { kind = "coins", seconds = 20 * 60, minCoins = 1000 },
		[9] = { kind = "charm", count = 2 },
		[10] = { kind = "egg", egg = "Misty", count = 2 },
		[11] = { kind = "coins", seconds = 30 * 60, minCoins = 2000 },
		[12] = { kind = "cloud", type = "Frosty" },
		[13] = { kind = "coins", seconds = 45 * 60, minCoins = 3000 },
		[14] = { kind = "egg", egg = "Storm", count = 1 },
		[15] = { kind = "charm", count = 3 },
		[16] = { kind = "coins", seconds = 60 * 60, minCoins = 5000 },
		[17] = { kind = "egg", egg = "Storm", count = 1 },
		[18] = { kind = "coins", seconds = 60 * 60, minCoins = 6000 },
		[19] = { kind = "cloud", type = "Frosty", mutation = "Snowy" },
		[20] = { kind = "egg", egg = "Storm", count = 2 },
		[21] = { kind = "coins", seconds = 2 * 60 * 60, minCoins = 10000 },
		[22] = { kind = "charm", count = 3 },
		[23] = { kind = "egg", egg = "Golden", count = 1 },
		[24] = { kind = "coins", seconds = 3 * 60 * 60, minCoins = 20000 },
		[25] = { kind = "cloud", type = "Jingle" },
	},
}

-- Testing -------------------------------------------------------------------
-- When true, you own every game pass while playing in Studio (never live).
Config.StudioGiveAllPasses = false

return Config
