--[[
	Ranch: the game rules. Catching, pens, income, merging, the Sky Shop,
	gifting, storms and the tutorial all live here.

	Players' devices never change data directly. They ask the server with
	Remotes.Action, and every request is checked here first.
]]

local Players = game:GetService("Players")
local AdService = game:GetService("AdService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local Util = require(ReplicatedStorage.Shared.Util)
local DataService = require(script.Parent.DataService)
local World = require(script.Parent.World)
local Monetization = require(script.Parent.Monetization)

local Ranch = {}

local remotes: any
local plotOf = {} -- plotOf[player] = island index
local lastAction = {} -- rate limiting
local lastWildSpawn = {} -- [plotIndex] = os.clock()
local rng = Random.new()

-- Helpers -------------------------------------------------------------------

local function toast(player: Player, text: string, kind: string?)
	remotes.Toast:FireClient(player, text, kind or "info")
end

local function isPenUnlocked(player: Player, data, penIndex: number): boolean
	if penIndex <= 3 then
		return penIndex <= data.pensUnlocked
	end
	return penIndex == 4 and Monetization.owns(player, "ExtraPen")
end

local function penCapacity(data, penIndex: number): number
	local level = data.penLevels[penIndex] or 1
	return Config.PenCapacities[level] or Config.PenCapacities[1]
end

local function penCount(data, penIndex: number): number
	local n = 0
	for _, cloud in data.clouds do
		if cloud.pen == penIndex then
			n += 1
		end
	end
	return n
end

local function storageCount(data): number
	local n = 0
	for _, cloud in data.clouds do
		if not cloud.pen then
			n += 1
		end
	end
	return n
end

local function findFreePen(player: Player, data): number?
	for penIndex = 1, 4 do
		if isPenUnlocked(player, data, penIndex) and penCount(data, penIndex) < penCapacity(data, penIndex) then
			return penIndex
		end
	end
	return nil
end

local function incomeRate(player: Player, data): number
	local rate = 0
	for _, cloud in data.clouds do
		if cloud.pen then
			rate += Util.cloudIncome(cloud)
		end
	end
	if Monetization.owns(player, "DoubleDrizzle") then
		rate *= 2
	end
	return rate
end

-- Adds a cloud, straight into a pen if there's room, else into storage.
-- force = true skips the storage limit (used for paid items, so a purchase is never lost).
local function addCloud(player: Player, data, typeName: string, level: number?, mutation: string?, force: boolean?)
	local pen = findFreePen(player, data)
	if not pen and not force and storageCount(data) >= Config.StorageLimit then
		return nil, "Your pens and storage are full! Merge or sell some clouds first."
	end
	local id = "c" .. data.nextCloudId
	data.nextCloudId += 1
	local cloud = { id = id, type = typeName, level = level or 1, mutation = mutation, pen = pen }
	data.clouds[id] = cloud
	return cloud
end

local function penInfoList(player: Player, data)
	local list = {}
	for penIndex = 1, 4 do
		local unlocked = isPenUnlocked(player, data, penIndex)
		local level = data.penLevels[penIndex] or 1
		local upgradeCost = Config.PenUpgradeCosts[level]
		table.insert(list, {
			index = penIndex,
			unlocked = unlocked,
			capacity = penCapacity(data, penIndex),
			count = penCount(data, penIndex),
			level = level,
			passOnly = penIndex == 4,
			unlockCost = Config.PenUnlockCosts[penIndex],
			upgradeCost = if upgradeCost then upgradeCost * penIndex else nil,
		})
	end
	return list
end

local function shopSnapshot(data)
	local restockId = Util.restockId(os.time())
	if data.shop.id ~= restockId then
		data.shop.id = restockId
		data.shop.bought = {}
	end
	local offers = {}
	for _, offer in Util.shopOffers(restockId) do
		table.insert(offers, {
			egg = offer.egg,
			stock = offer.stock,
			left = math.max(0, offer.stock - (data.shop.bought[offer.egg] or 0)),
		})
	end
	return {
		restockId = restockId,
		endsAt = (restockId + 1) * Config.ShopRestockSeconds,
		offers = offers,
	}
end

-- Daily reward and advent calendar --------------------------------------------

local function dailySnapshot(data)
	local today = Util.dayNumber(os.time())
	local canClaim = data.daily.day ~= today
	-- The streak the next claim would give (a missed day starts over at 1).
	local nextStreak = if data.daily.day == today - 1 then data.daily.streak + 1 elseif canClaim then 1 else data.daily.streak
	return {
		canClaim = canClaim,
		streak = if canClaim and data.daily.day ~= today - 1 then 0 else data.daily.streak,
		nextIndex = Util.dailyIndex(nextStreak),
		claimedIndex = if canClaim then nil else Util.dailyIndex(data.daily.streak),
		nextAt = (today + 1) * 86400,
	}
end

local function adventSnapshot(data)
	local visible, day = Util.adventToday(os.time(), RunService:IsStudio())
	if data.advent.year ~= Config.Advent.Year then
		data.advent.year = Config.Advent.Year
		data.advent.opened = {}
	end
	-- String keys ("d12") so the table survives the trip to the player's device.
	return { visible = visible, today = day, opened = table.clone(data.advent.opened) }
end

-- Gives a reward from Config.DailyRewards or Config.Advent.Gifts.
-- Returns a short description of what the player got.
local function grantReward(player: Player, data, reward): string
	if reward.kind == "coins" then
		local amount = Util.rewardCoins(reward, incomeRate(player, data))
		data.coins += amount
		return Util.formatNumber(amount) .. " coins"
	elseif reward.kind == "charm" then
		data.stormCharms += reward.count or 1
		return Util.rewardText(reward, 0)
	elseif reward.kind == "egg" then
		local egg = Config.Eggs[reward.egg]
		local names = {}
		for _ = 1, reward.count or 1 do
			local typeName = Util.rollCloudType(rng, egg.odds)
			addCloud(player, data, typeName, 1, nil, true)
			data.stats.hatched += 1
			table.insert(names, Config.CloudTypes[typeName].rarity .. " " .. typeName)
		end
		return Util.rewardText(reward, 0) .. ": " .. table.concat(names, ", ")
	elseif reward.kind == "cloud" then
		addCloud(player, data, reward.type, 1, reward.mutation, true)
		return Util.rewardText(reward, 0)
	end
	return "a gift"
end

-- Sends the player everything their screen needs, and redraws their island.
local function refresh(player: Player)
	local data = DataService.get(player)
	local plotIndex = plotOf[player]
	if not data or not plotIndex then
		return
	end

	local clouds = {}
	for _, cloud in data.clouds do
		table.insert(clouds, {
			id = cloud.id,
			type = cloud.type,
			level = cloud.level,
			mutation = cloud.mutation,
			pen = cloud.pen,
		})
	end
	local pens = penInfoList(player, data)
	local passes = {}
	for name in Config.GamePasses do
		passes[name] = Monetization.owns(player, name)
	end

	remotes.State:FireClient(player, {
		coins = data.coins,
		pending = data.pending,
		rate = incomeRate(player, data),
		clouds = clouds,
		pens = pens,
		storageCount = storageCount(data),
		storageLimit = Config.StorageLimit,
		tutorialStep = data.tutorialStep,
		stormCharms = data.stormCharms,
		adViewsToday = if data.adViews.day == Util.dayNumber(os.time()) then data.adViews.count else 0,
		adLimit = Config.Ads.DailyLimit,
		passes = passes,
		shop = shopSnapshot(data),
		daily = dailySnapshot(data),
		advent = adventSnapshot(data),
		plotIndex = plotIndex,
		canSave = DataService.canSave(player),
	})
	World.renderPens(plotIndex, pens, data.clouds)
end

local function collect(player: Player, data)
	if data.pending < 1 then
		return false, "Your Drizzle Tank is empty. Clouds in pens fill it over time."
	end
	local amount = math.floor(data.pending)
	data.coins += amount
	data.pending -= amount
	if data.tutorialStep == 2 then
		data.tutorialStep = 3
	end
	return true, "+" .. Util.formatNumber(amount) .. " coins!"
end

-- Catching wild clouds --------------------------------------------------------

local function onCatch(player: Player, model: Model)
	if not model.Parent or model:GetAttribute("Caught") then
		return
	end
	if model:GetAttribute("Plot") ~= plotOf[player] then
		toast(player, "That cloud belongs to another ranch!", "bad")
		return
	end
	local data = DataService.get(player)
	if not data then
		return
	end
	local typeName = model:GetAttribute("CloudType")
	local cloud, err = addCloud(player, data, typeName, 1, nil)
	if not cloud then
		toast(player, err, "bad")
		return
	end
	model:SetAttribute("Caught", true)
	model:Destroy()
	data.stats.caught += 1
	if data.tutorialStep == 1 then
		data.tutorialStep = 2
	end
	local rarity = Config.CloudTypes[typeName].rarity
	local where = if cloud.pen then ("It's in Pen %d."):format(cloud.pen) else "Your pens are full, so it went to storage."
	toast(player, ("Caught a %s %s! %s"):format(rarity, typeName, where), "good")
	refresh(player)
end

local function spawnWildFor(player: Player)
	local plotIndex = plotOf[player]
	if not plotIndex then
		return
	end
	local weights = Util.wildRarityWeights()
	if Monetization.owns(player, "BiggerNet") then
		for rarity, mult in Config.BiggerNet.Luck do
			if weights[rarity] then
				weights[rarity] *= mult
			end
		end
	end
	local typeName = Util.rollCloudType(rng, weights)
	World.spawnWild(plotIndex, typeName, onCatch)
	local rarity = Config.CloudTypes[typeName].rarity
	if rarity == "Rare" or rarity == "Legendary" then
		toast(player, ("A %s %s is drifting over your island!"):format(rarity, typeName), "good")
	end
end

-- Actions players can request ------------------------------------------------

local Actions = {}

function Actions.Collect(player, data)
	return collect(player, data)
end

-- Moves a cloud between a pen and storage.
function Actions.TogglePen(player, data, cloudId)
	local cloud = data.clouds[cloudId]
	if not cloud then
		return false, "Cloud not found."
	end
	if cloud.pen then
		if storageCount(data) >= Config.StorageLimit then
			return false, "Storage is full."
		end
		cloud.pen = nil
		return true, Util.cloudName(cloud) .. " moved to storage."
	end
	local pen = findFreePen(player, data)
	if not pen then
		return false, "All your pens are full. Unlock or upgrade a pen!"
	end
	cloud.pen = pen
	return true, Util.cloudName(cloud) .. " moved to Pen " .. pen .. "."
end

-- Merges a cloud with an identical one (same type and level).
function Actions.Merge(player, data, cloudId)
	local cloud = data.clouds[cloudId]
	if not cloud then
		return false, "Cloud not found."
	end
	if cloud.level >= Config.MaxLevel then
		return false, "This cloud is already max level!"
	end
	-- Prefer using up a twin from storage so pens stay full.
	local twin = nil
	for id, other in data.clouds do
		if id ~= cloudId and other.type == cloud.type and other.level == cloud.level then
			if not twin or (twin.pen and not other.pen) then
				twin = other
			end
		end
	end
	if not twin then
		return false, ("You need another %s Lv%d to merge."):format(cloud.type, cloud.level)
	end
	-- Keep the better mutation of the two.
	if Util.mutationMultiplier(twin.mutation) > Util.mutationMultiplier(cloud.mutation) then
		cloud.mutation = twin.mutation
	end
	if not cloud.pen and twin.pen then
		cloud.pen = twin.pen -- take over the twin's pen spot
	end
	data.clouds[twin.id] = nil
	cloud.level += 1
	data.stats.merges += 1
	return true, ("Merged! %s is now level %d."):format(cloud.type, cloud.level)
end

function Actions.Sell(player, data, cloudId)
	local cloud = data.clouds[cloudId]
	if not cloud then
		return false, "Cloud not found."
	end
	local value = Util.sellValue(cloud)
	data.clouds[cloudId] = nil
	data.coins += value
	return true, ("Sold %s for %s coins."):format(Util.cloudName(cloud), Util.formatNumber(value))
end

function Actions.BuyEgg(player, data, eggName)
	local egg = Config.Eggs[eggName]
	if not egg then
		return false, "That egg doesn't exist."
	end
	local snapshot = shopSnapshot(data)
	local offer = nil
	for _, o in snapshot.offers do
		if o.egg == eggName then
			offer = o
		end
	end
	if not offer then
		return false, "That egg isn't in stock right now."
	end
	if offer.left <= 0 then
		return false, "Sold out! The Sky Shop restocks soon."
	end
	if data.coins < egg.price then
		return false, "Not enough coins."
	end
	if not findFreePen(player, data) and storageCount(data) >= Config.StorageLimit then
		return false, "Your pens and storage are full!"
	end
	data.coins -= egg.price
	data.shop.bought[eggName] = (data.shop.bought[eggName] or 0) + 1
	local typeName = Util.rollCloudType(rng, egg.odds)
	local cloud = addCloud(player, data, typeName, 1, nil)
	data.stats.hatched += 1
	local rarity = Config.CloudTypes[typeName].rarity
	return true, ("The %s hatched a %s %s!"):format(egg.displayName, rarity, cloud and cloud.type or typeName)
end

function Actions.UnlockPen(player, data, penIndex)
	if type(penIndex) ~= "number" then
		return false, "Bad pen."
	end
	if penIndex ~= data.pensUnlocked + 1 or penIndex > 3 then
		return false, "Unlock the pens in order."
	end
	local cost = Config.PenUnlockCosts[penIndex]
	if data.coins < cost then
		return false, "Not enough coins."
	end
	data.coins -= cost
	data.pensUnlocked = penIndex
	return true, "Pen " .. penIndex .. " unlocked!"
end

function Actions.UpgradePen(player, data, penIndex)
	if type(penIndex) ~= "number" or not isPenUnlocked(player, data, penIndex) then
		return false, "Unlock this pen first."
	end
	local level = data.penLevels[penIndex] or 1
	local baseCost = Config.PenUpgradeCosts[level]
	if not baseCost then
		return false, "This pen is fully upgraded."
	end
	local cost = baseCost * penIndex
	if data.coins < cost then
		return false, "Not enough coins."
	end
	data.coins -= cost
	data.penLevels[penIndex] = level + 1
	return true, ("Pen %d now holds %d clouds!"):format(penIndex, penCapacity(data, penIndex))
end

function Actions.Gift(player, data, cloudId, targetUserId)
	local cloud = data.clouds[cloudId]
	if not cloud then
		return false, "Cloud not found."
	end
	if type(targetUserId) ~= "number" then
		return false, "Pick a player."
	end
	local target = Players:GetPlayerByUserId(targetUserId)
	if not target or target == player then
		return false, "That player isn't here."
	end
	local targetData = DataService.get(target)
	if not targetData then
		return false, "That player is still loading."
	end
	local gift, err = addCloud(target, targetData, cloud.type, cloud.level, cloud.mutation)
	if not gift then
		return false, target.DisplayName .. "'s ranch is full."
	end
	data.clouds[cloudId] = nil
	toast(target, ("%s gifted you a %s!"):format(player.DisplayName, Util.cloudName(cloud)), "good")
	refresh(target)
	task.spawn(DataService.save, player)
	task.spawn(DataService.save, target)
	return true, ("You gifted %s to %s!"):format(Util.cloudName(cloud), target.DisplayName)
end

function Actions.ClaimDaily(player, data)
	local today = Util.dayNumber(os.time())
	if data.daily.day == today then
		return false, "You already claimed today's reward. Come back tomorrow!"
	end
	if data.daily.day == today - 1 then
		data.daily.streak += 1
	else
		data.daily.streak = 1
	end
	data.daily.day = today
	local reward = Config.DailyRewards[Util.dailyIndex(data.daily.streak)]
	local got = grantReward(player, data, reward)
	task.spawn(DataService.save, player)
	return true, ("Day %d streak! You got %s."):format(data.daily.streak, got)
end

function Actions.OpenAdvent(player, data, day)
	local advent = Config.Advent
	local _, today = Util.adventToday(os.time(), RunService:IsStudio())
	if type(day) ~= "number" or not advent.Gifts[day] then
		return false, "That door doesn't exist."
	end
	if today == nil or today < advent.FirstDay then
		return false, ("The calendar opens on December %d!"):format(advent.FirstDay)
	end
	if day > today then
		return false, "No peeking! That door opens on December " .. day .. "."
	end
	if day < today then
		return false, "That day has passed. Open today's door!"
	end
	adventSnapshot(data) -- resets the calendar if it's a new year
	local key = "d" .. day
	if data.advent.opened[key] then
		return false, "You already opened today's gift. Come back tomorrow!"
	end
	data.advent.opened[key] = true
	local got = grantReward(player, data, advent.Gifts[day])
	task.spawn(DataService.save, player)
	return true, ("🎁 December %d: you got %s!"):format(day, got)
end

function Actions.RedeemCode(player, data, code)
	if type(code) ~= "string" or #code > 30 then
		return false, "Type a code first."
	end
	code = string.upper((string.gsub(code, "%s", "")))
	local reward = Config.Codes[code]
	if not reward then
		return false, "That code doesn't exist. Check the game description for codes!"
	end
	if data.codes[code] then
		return false, "You already used that code."
	end
	data.codes[code] = true
	local got = grantReward(player, data, reward)
	task.spawn(DataService.save, player)
	return true, ("Code %s redeemed! You got %s."):format(code, got)
end

function Actions.TutorialNext(player, data)
	if data.tutorialStep == 3 then
		data.tutorialStep = 0
	end
	return true, nil
end

-- The player's screen asks for a full update when it starts.
function Actions.Sync(player, data)
	return true, nil
end

-- Shows a rewarded video ad. If the player watches it, Roblox sends a receipt
-- for the AdStormCharm product, which grantProduct turns into a free charm.
function Actions.WatchAd(player, data)
	if not Config.Ads.Enabled or Config.DevProducts.AdStormCharm.id == 0 then
		return false, "Ads aren't set up yet. (Add the AdStormCharm product ID in Config.)"
	end
	local today = Util.dayNumber(os.time())
	if data.adViews.day == today and data.adViews.count >= Config.Ads.DailyLimit then
		return false, "You've used all your free charms today. Come back tomorrow!"
	end
	local ok, err = pcall(function()
		local available = AdService:GetAdAvailabilityNowAsync(Enum.AdFormat.RewardedVideo)
		if not available.IsAvailable then
			error("no ad available")
		end
		local reward = AdService:CreateAdRewardFromDevProductId(Config.DevProducts.AdStormCharm.id)
		AdService:ShowRewardedVideoAdAsync(player, reward)
	end)
	if not ok then
		warn("[Ranch] Rewarded ad failed: " .. tostring(err))
		return false, "No ad available right now. Try again later!"
	end
	return true, nil
end

function Actions.GoHome(player, data)
	local plotIndex = plotOf[player]
	local character = player.Character
	if plotIndex and character then
		character:PivotTo(World.spawnCFrame(plotIndex))
	end
	return true, nil
end

local NO_ARGS = { GoHome = true, Collect = true, TutorialNext = true, Sync = true, WatchAd = true, ClaimDaily = true }

local function onAction(player: Player, name, arg1, arg2)
	if type(name) ~= "string" or not Actions[name] then
		return false, "Unknown action."
	end
	-- Ignore spam: at most ~8 actions per second.
	local now = os.clock()
	if lastAction[player] and now - lastAction[player] < 0.12 then
		return false, nil
	end
	lastAction[player] = now

	local data = DataService.get(player)
	if not data then
		return false, if name == "Sync" then nil else "Still loading your ranch..."
	end
	if not NO_ARGS[name] and type(arg1) ~= "string" and type(arg1) ~= "number" then
		return false, "Bad request."
	end

	local ok, success, message = pcall(Actions[name], player, data, arg1, arg2)
	if not ok then
		warn("[Ranch] Action " .. name .. " failed: " .. tostring(success))
		return false, "Something went wrong."
	end
	if success then
		refresh(player)
	end
	return success, message
end

-- Storms ----------------------------------------------------------------------

function Ranch.onStormEnd(weatherName: string)
	local weather = Config.Weather.Types[weatherName]
	if not weather then
		return
	end
	local mutation = weather.mutation
	local newMultiplier = Util.mutationMultiplier(mutation)

	for player, data in DataService.all() do
		local chance = weather.chance
		if Util.weeklyEventActive(os.time()) then
			chance *= Config.WeeklyEvent.ChanceMultiplier
		end
		local hasPenned = false
		for _, cloud in data.clouds do
			if cloud.pen then
				hasPenned = true
				break
			end
		end
		local usedCharm = false
		if hasPenned and data.stormCharms > 0 then
			data.stormCharms -= 1
			chance *= Config.Weather.CharmMultiplier
			usedCharm = true
		end

		local mutated = {}
		for _, cloud in data.clouds do
			if cloud.pen and Util.mutationMultiplier(cloud.mutation) < newMultiplier and rng:NextNumber() < chance then
				cloud.mutation = mutation
				table.insert(mutated, cloud.type)
			end
		end
		data.stats.mutations += #mutated

		if #mutated > 0 then
			toast(player, ("The %s mutated %d cloud(s) into %s: %s!"):format(
				weather.displayName, #mutated, mutation, table.concat(mutated, ", ")), "good")
		elseif hasPenned then
			toast(player, "The " .. weather.displayName .. " passed. No mutations this time. Next storm soon!", "info")
		end
		if usedCharm then
			toast(player, "Your Storm Charm was used up.", "info")
		end
		refresh(player)
	end
end

-- Products ------------------------------------------------------------------

local function grantProduct(player: Player, data, productName: string): boolean
	local product = Config.DevProducts[productName]
	if not product then
		return false
	end

	if product.kind == "charm" then
		data.stormCharms += 1
		toast(player, "Storm Charm ready! It boosts your odds in the next storm.", "good")
	elseif product.kind == "adCharm" then
		local today = Util.dayNumber(os.time())
		if data.adViews.day ~= today then
			data.adViews.day = today
			data.adViews.count = 0
		end
		data.adViews.count += 1
		data.stormCharms += 1
		toast(player, "Thanks for watching! You got a free Storm Charm.", "good")
	elseif product.kind == "coins" then
		local amount = Util.coinPackAmount(product, incomeRate(player, data))
		data.coins += amount
		toast(player, ("+%s coins from %s!"):format(Util.formatNumber(amount), product.displayName), "good")
	elseif product.kind == "eggs" then
		local egg = Config.Eggs[product.egg]
		local names = {}
		for _ = 1, product.count do
			local typeName = Util.rollCloudType(rng, egg.odds)
			addCloud(player, data, typeName, 1, nil, true)
			data.stats.hatched += 1
			table.insert(names, Config.CloudTypes[typeName].rarity .. " " .. typeName)
		end
		toast(player, ("%s hatched: %s!"):format(product.displayName, table.concat(names, ", ")), "good")
	else
		return false
	end
	task.defer(refresh, player)
	return true
end

-- Joining and leaving ---------------------------------------------------------

local function sendHome(player: Player)
	local character = player.Character
	if not character then
		return
	end
	local root = character:WaitForChild("HumanoidRootPart", 10)
	local plotIndex = plotOf[player]
	if root and plotIndex then
		task.wait(0.1)
		character:PivotTo(World.spawnCFrame(plotIndex))
	end
end

local function setupLeaderstats(player: Player)
	local stats = Instance.new("Folder")
	stats.Name = "leaderstats"
	local coins = Instance.new("IntValue")
	coins.Name = "Coins"
	coins.Parent = stats
	stats.Parent = player
end

-- Fix up anything that no longer fits (e.g. a refunded Extra Pen pass).
local function sanitize(player: Player, data)
	for id, cloud in data.clouds do
		if not Config.CloudTypes[cloud.type] then
			data.clouds[id] = nil
		elseif cloud.pen and not isPenUnlocked(player, data, cloud.pen) then
			cloud.pen = nil
		end
	end
	for penIndex = 1, 4 do
		while penCount(data, penIndex) > penCapacity(data, penIndex) do
			for _, cloud in data.clouds do
				if cloud.pen == penIndex then
					cloud.pen = nil
					break
				end
			end
		end
	end
end

local function onPlayerAdded(player: Player)
	local plotIndex = World.claimPlot(player)
	if not plotIndex then
		player:Kick("This server is full. Please try another one!")
		return
	end
	plotOf[player] = plotIndex
	setupLeaderstats(player)
	player.CharacterAdded:Connect(function()
		sendHome(player)
	end)
	if player.Character then
		task.spawn(sendHome, player)
	end

	local data = DataService.load(player)
	if not data or not player.Parent then
		return
	end
	Monetization.loadPasses(player)
	sanitize(player, data)

	-- Offline earnings
	if data.lastOnline > 0 then
		local away = math.min(os.time() - data.lastOnline, Config.OfflineCapSeconds)
		if away >= 60 then
			local earned = incomeRate(player, data) * away
			if earned >= 1 then
				data.pending += earned
				toast(player, ("Welcome back! Your clouds made %s drizzle while you were away."):format(Util.formatNumber(earned)), "good")
			end
		end
	end
	data.lastOnline = os.time()

	if data.tutorialStep == 1 then
		World.spawnWild(plotIndex, "Puff", onCatch, World.tutorialCloudPosition(plotIndex), player.UserId)
		lastWildSpawn[plotIndex] = os.clock()
	end
	if data.tutorialStep == 0 and data.daily.day ~= Util.dayNumber(os.time()) then
		toast(player, "🎁 Your daily reward is ready! Tap the gift button.", "good")
	end
	if not DataService.canSave(player) then
		toast(player, "Saving is off. In Studio, turn on Game Settings > Security > Enable Studio Access to API Services.", "bad")
	end
	refresh(player)
end

local function onPlayerRemoving(player: Player)
	local plotIndex = plotOf[player]
	plotOf[player] = nil
	lastAction[player] = nil
	if plotIndex then
		World.releasePlot(plotIndex)
		lastWildSpawn[plotIndex] = nil
	end
	DataService.release(player)
	Monetization.forget(player)
end

-- Start ---------------------------------------------------------------------

function Ranch.init(remotesFolder: any, shopPrompt: ProximityPrompt)
	remotes = remotesFolder

	remotes.Action.OnServerInvoke = onAction

	shopPrompt.Triggered:Connect(function(player)
		remotes.OpenPanel:FireClient(player, "Shop")
	end)

	for i = 1, Config.Plots.Count do
		World.getPlot(i).tankPrompt.Triggered:Connect(function(player)
			if plotOf[player] ~= i then
				toast(player, "This isn't your Drizzle Tank!", "bad")
				return
			end
			local data = DataService.get(player)
			if data then
				local ok, message = collect(player, data)
				toast(player, message, if ok then "good" else "info")
				if ok then
					refresh(player)
				end
			end
		end)
	end

	Monetization.init({
		onPassChanged = function(player, passName)
			local data = DataService.get(player)
			if data then
				sanitize(player, data)
			end
			toast(player, "Thanks! " .. Config.GamePasses[passName].displayName .. " is active.", "good")
			refresh(player)
		end,
		grantProduct = grantProduct,
	})

	Players.PlayerAdded:Connect(onPlayerAdded)
	Players.PlayerRemoving:Connect(onPlayerRemoving)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayerAdded, player)
	end

	-- Income tick: once per second.
	task.spawn(function()
		while true do
			task.wait(1)
			for player, data in DataService.all() do
				local plotIndex = plotOf[player]
				if plotIndex then
					local rate = incomeRate(player, data)
					data.pending += rate
					if Monetization.owns(player, "AutoCollect") and data.pending >= 1 then
						local amount = math.floor(data.pending)
						data.coins += amount
						data.pending -= amount
						-- Auto Collect owners never tap Collect, so move the tutorial on for them.
						if data.tutorialStep == 2 then
							data.tutorialStep = 3
							task.defer(refresh, player)
						end
					end
					remotes.Stats:FireClient(player, { coins = data.coins, pending = data.pending, rate = rate })
					World.setTank(plotIndex, data.pending)
					local leaderstats = player:FindFirstChild("leaderstats")
					local coins = leaderstats and leaderstats:FindFirstChild("Coins")
					if coins then
						coins.Value = math.floor(data.coins)
					end
				end
			end
		end
	end)

	-- Wild clouds and shop restocks.
	task.spawn(function()
		local lastRestock = Util.restockId(os.time())
		while true do
			task.wait(1)
			local now = os.time()
			for player, plotIndex in plotOf do
				-- Drift away clouds nobody caught.
				for _, model in World.wildModels(plotIndex) do
					local expires = model:GetAttribute("ExpiresAt")
					if expires and now >= expires and not model:GetAttribute("TutorialFor") then
						model:Destroy()
					end
				end
				local last = lastWildSpawn[plotIndex] or 0
				local maxWild, every = Config.Wild.MaxPerIsland, Config.Wild.SpawnEverySeconds
				if Monetization.owns(player, "BiggerNet") then
					maxWild += Config.BiggerNet.ExtraWild
					every /= Config.BiggerNet.SpawnSpeed
				end
				if World.wildCount(plotIndex) < maxWild and os.clock() - last >= every then
					lastWildSpawn[plotIndex] = os.clock()
					if DataService.get(player) then
						spawnWildFor(player)
					end
				end
			end

			local restock = Util.restockId(now)
			if restock ~= lastRestock then
				lastRestock = restock
				for player in plotOf do
					toast(player, "The Sky Shop just restocked!", "info")
					refresh(player)
				end
			end
		end
	end)
end

return Ranch
