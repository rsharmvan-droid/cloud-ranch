--[[
	Cloud Ranch client: the on-screen interface.
	  Top:    coins, income, Collect button, storm timer, tutorial hint
	  Bottom: Clouds, Shop, Pens, Store, Home
	  Middle: the panel for whichever button you pressed
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local MarketplaceService = game:GetService("MarketplaceService")
local Workspace = game:GetService("Workspace")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Util = require(Shared:WaitForChild("Util"))
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local GameState = ReplicatedStorage:WaitForChild("GameState")

local Gui = require(script.Gui)
local Effects = require(script.Effects)
local Sounds = require(script.Sounds)
Gui.onPress = function()
	Sounds.play("click")
end
local C = Gui.Colors

local state = nil -- latest full state from the server
local currentPanel = nil -- "Clouds" | "Shop" | "Pens" | "Store" | "Gift"
local giftCloudId = nil

-- Screen ----------------------------------------------------------------------

local screen = Gui.new("ScreenGui", {
	Name = "CloudRanchUI",
	ResetOnSpawn = false,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	Parent = player:WaitForChild("PlayerGui"),
})

local function topStrip(y: number, height: number, name: string)
	return Gui.new("Frame", {
		Name = name,
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, y),
		Size = UDim2.new(0.94, 0, 0, height),
		BackgroundTransparency = 1,
		Parent = screen,
	}, {
		Gui.new("UISizeConstraint", { MaxSize = Vector2.new(560, height) }),
	})
end

-- Top bar: coins, income and Collect.
local topBar = topStrip(6, 52, "TopBar")
Gui.new("UIListLayout", {
	FillDirection = Enum.FillDirection.Horizontal,
	HorizontalAlignment = Enum.HorizontalAlignment.Center,
	Padding = UDim.new(0, 6),
	Parent = topBar,
})
local function pill(width: number, color: Color3)
	local frame = Gui.new("Frame", {
		Size = UDim2.new(width, -4, 1, 0),
		BackgroundColor3 = color,
		Parent = topBar,
	}, { Gui.corner(14), Gui.stroke(Color3.fromRGB(255, 255, 255), 2), Gui.padding(6) })
	Gui.shine(frame)
	return frame
end
local coinsLabel = Gui.label("0 coins", {
	Size = UDim2.fromScale(1, 1),
	TextColor3 = Color3.fromRGB(255, 255, 255),
	TextXAlignment = Enum.TextXAlignment.Center,
	Parent = pill(0.36, C.Gold),
})
local rateLabel = Gui.label("0/s", {
	Size = UDim2.fromScale(1, 1),
	TextColor3 = Color3.fromRGB(255, 255, 255),
	TextXAlignment = Enum.TextXAlignment.Center,
	Parent = pill(0.3, C.Blue),
})
local collectButton = Gui.button("Collect", C.Green, {
	Size = UDim2.new(0.34, -4, 1, 0),
	Parent = topBar,
})
Gui.stroke(Color3.fromRGB(255, 255, 255), 2).Parent = collectButton

-- Music on/off.
local musicButton = Gui.button("🎵", C.Blue, {
	AnchorPoint = Vector2.new(0, 0),
	Position = UDim2.new(0, 12, 0, 64),
	Size = UDim2.new(0, 44, 0, 44),
	Parent = screen,
})
Gui.stroke(Color3.fromRGB(255, 255, 255), 2).Parent = musicButton
musicButton.Activated:Connect(function()
	Sounds.setMusic(not Sounds.isMusicOn())
	musicButton.Text = if Sounds.isMusicOn() then "🎵" else "🔇"
	musicButton.BackgroundColor3 = if Sounds.isMusicOn() then C.Blue else C.Grey
end)

-- Storm timer.
local weatherBar = topStrip(64, 30, "WeatherBar")
local weatherLabel = Gui.label("", {
	Size = UDim2.fromScale(1, 1),
	BackgroundTransparency = 0.25,
	BackgroundColor3 = C.Dark,
	TextColor3 = Color3.fromRGB(255, 255, 255),
	TextXAlignment = Enum.TextXAlignment.Center,
	Parent = weatherBar,
})
Gui.corner(10).Parent = weatherLabel
Gui.padding(4).Parent = weatherLabel

-- Tutorial hint.
local tutorialBar = topStrip(100, 56, "TutorialBar")
local tutorialFrame = Gui.new("Frame", {
	Size = UDim2.fromScale(1, 1),
	BackgroundColor3 = C.Pink,
	Visible = false,
	Parent = tutorialBar,
}, { Gui.corner(12), Gui.stroke(Color3.fromRGB(255, 255, 255), 2), Gui.padding(6) })
local tutorialLabel = Gui.label("", {
	Size = UDim2.new(1, -90, 1, 0),
	TextColor3 = Color3.fromRGB(255, 255, 255),
	Parent = tutorialFrame,
})
local tutorialButton = Gui.button("Got it", C.Green, {
	AnchorPoint = Vector2.new(1, 0.5),
	Position = UDim2.new(1, 0, 0.5, 0),
	Size = UDim2.new(0, 84, 1, 0),
	Visible = false,
	Parent = tutorialFrame,
})

-- Bottom menu.
local menu = Gui.new("Frame", {
	Name = "Menu",
	AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.new(0.5, 0, 1, -10),
	Size = UDim2.new(0.96, 0, 0, 56),
	BackgroundTransparency = 1,
	Parent = screen,
}, {
	Gui.new("UISizeConstraint", { MaxSize = Vector2.new(620, 56) }),
	Gui.new("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		Padding = UDim.new(0, 6),
	}),
})
local menuButtons = {}
for _, entry in {
	{ "Clouds", C.Blue, "☁️ Clouds" },
	{ "Shop", C.Pink, "🥚 Shop" },
	{ "Pens", C.Green, "🏡 Pens" },
	{ "Store", C.Gold, "💎 Store" },
	{ "Home", C.Dark, "🧭 Home" },
} do
	local button = Gui.button(entry[3], entry[2], { Size = UDim2.new(0.2, -5, 1, 0), Parent = menu })
	Gui.stroke(Color3.fromRGB(255, 255, 255), 2).Parent = button
	menuButtons[entry[1]] = button
end

-- Phones and small screens: shrink the whole UI, and keep the bottom menu
-- clear of the thumbstick (left) and jump button (right) on touch devices.
local uiScale = Gui.new("UIScale", { Parent = screen })
local menuLimit = menu:FindFirstChildOfClass("UISizeConstraint") :: UISizeConstraint
local function fitToScreen()
	local camera = Workspace.CurrentCamera
	if not camera then
		return
	end
	local viewport = camera.ViewportSize
	local scale = math.clamp(math.min(viewport.X / 900, viewport.Y / 600), 0.6, 1)
	uiScale.Scale = scale
	local width = 620
	if UserInputService.TouchEnabled then
		width = math.clamp((viewport.X - 330) / scale, 300, 620)
	end
	menuLimit.MaxSize = Vector2.new(width, 56)
end
fitToScreen()
Workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(fitToScreen)

-- Panel (the window in the middle).
local panel = Gui.new("Frame", {
	Name = "Panel",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.new(0.5, 0, 0.5, 20),
	Size = UDim2.new(0.94, 0, 0.6, 0),
	BackgroundColor3 = C.Panel,
	Visible = false,
	Parent = screen,
}, {
	Gui.corner(16),
	Gui.stroke(C.Dark, 3),
	Gui.padding(10),
	Gui.new("UISizeConstraint", { MaxSize = Vector2.new(580, 520) }),
})
local panelTitle = Gui.label("", {
	Size = UDim2.new(1, -50, 0, 34),
	Parent = panel,
})
local panelSubtitle = Gui.label("", {
	Position = UDim2.new(0, 0, 0, 36),
	Size = UDim2.new(1, -50, 0, 22),
	TextColor3 = C.SubText,
	Parent = panel,
})
local closeButton = Gui.button("X", C.Red, {
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, 0, 0, 0),
	Size = UDim2.new(0, 40, 0, 40),
	Parent = panel,
})
local body = Gui.new("ScrollingFrame", {
	Position = UDim2.new(0, 0, 0, 64),
	Size = UDim2.new(1, 0, 1, -64),
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	CanvasSize = UDim2.new(0, 0, 0, 0),
	AutomaticCanvasSize = Enum.AutomaticSize.Y,
	ScrollBarThickness = 6,
	Parent = panel,
}, {
	Gui.new("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }),
})

-- Toasts (little messages that fade away).
local toastArea = Gui.new("Frame", {
	AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.new(0.5, 0, 1, -76),
	Size = UDim2.new(0.9, 0, 0, 220),
	BackgroundTransparency = 1,
	Parent = screen,
}, {
	Gui.new("UISizeConstraint", { MaxSize = Vector2.new(480, 220) }),
	Gui.new("UIListLayout", {
		VerticalAlignment = Enum.VerticalAlignment.Bottom,
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		Padding = UDim.new(0, 4),
		SortOrder = Enum.SortOrder.LayoutOrder,
	}),
})
local toastCount = 0

local function toast(text: string, kind: string?)
	Sounds.forMessage(text, kind)
	toastCount += 1
	local color = if kind == "good" then C.Green elseif kind == "bad" then C.Red else C.Dark
	local label = Gui.label(text, {
		Size = UDim2.new(1, 0, 0, 40),
		BackgroundColor3 = color,
		BackgroundTransparency = 0.1,
		TextColor3 = Color3.fromRGB(255, 255, 255),
		TextXAlignment = Enum.TextXAlignment.Center,
		LayoutOrder = toastCount,
		Parent = toastArea,
	})
	Gui.corner(10).Parent = label
	Gui.padding(6).Parent = label
	local children = toastArea:GetChildren()
	if #children > 6 then
		for _, child in children do
			if child:IsA("TextLabel") and child ~= label then
				child:Destroy()
				break
			end
		end
	end
	task.delay(4, function()
		if label.Parent then
			local tween = TweenService:Create(label, TweenInfo.new(0.5), { BackgroundTransparency = 1, TextTransparency = 1 })
			tween:Play()
			tween.Completed:Wait()
			label:Destroy()
		end
	end)
end

-- Talking to the server ---------------------------------------------------------

local function act(name: string, arg1: any?, arg2: any?): boolean
	local ok, success, message = pcall(function()
		return Remotes.Action:InvokeServer(name, arg1, arg2)
	end)
	if not ok then
		toast("Something went wrong. Try again!", "bad")
		return false
	end
	if message then
		toast(message, if success then "good" else "bad")
	end
	return success == true
end

local function promptPass(passName: string)
	local pass = Config.GamePasses[passName]
	if not pass or pass.id == 0 then
		toast("Coming soon! (Add the game pass ID in Shared/Config.)", "info")
		return
	end
	MarketplaceService:PromptGamePassPurchase(player, pass.id)
end

local function promptProduct(productName: string)
	local product = Config.DevProducts[productName]
	if not product or product.id == 0 then
		toast("Coming soon! (Add the product ID in Shared/Config.)", "info")
		return
	end
	MarketplaceService:PromptProductPurchase(player, product.id)
end

-- Panel rows --------------------------------------------------------------------

local function clearBody()
	for _, child in body:GetChildren() do
		if not child:IsA("UIListLayout") then
			child:Destroy()
		end
	end
end

-- A white row with a colour dot, a title, a line of detail and some buttons.
-- buttons = { { text, color, onClick, enabled? }, ... }
local rowCount = 0
local function addRow(dotColor: Color3?, title: string, detail: string, buttons)
	rowCount += 1
	local row = Gui.new("Frame", {
		Size = UDim2.new(1, -8, 0, 70),
		BackgroundColor3 = C.Row,
		LayoutOrder = rowCount,
		Parent = body,
	}, { Gui.corner(12), Gui.padding(8) })
	local textLeft = 0
	if dotColor then
		Gui.new("Frame", {
			Size = UDim2.new(0, 34, 0, 34),
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, 0, 0.5, 0),
			BackgroundColor3 = dotColor,
			Parent = row,
		}, { Gui.corner(17), Gui.stroke(C.Grey, 1) })
		textLeft = 42
	end
	local buttonCount = buttons and #buttons or 0
	local buttonsWidth = buttonCount * 74
	Gui.label(title, {
		Position = UDim2.new(0, textLeft, 0, 0),
		Size = UDim2.new(1, -(textLeft + buttonsWidth), 0.55, 0),
		Parent = row,
	})
	Gui.label(detail, {
		Position = UDim2.new(0, textLeft, 0.55, 0),
		Size = UDim2.new(1, -(textLeft + buttonsWidth), 0.45, 0),
		TextColor3 = C.SubText,
		Parent = row,
	})
	for i, spec in buttons or {} do
		local enabled = spec[4] ~= false
		local button = Gui.button(spec[1], if enabled then spec[2] else C.Grey, {
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -(buttonCount - i) * 74, 0.5, 0),
			Size = UDim2.new(0, 70, 0, 44),
			AutoButtonColor = enabled,
			Parent = row,
		})
		button.Activated:Connect(function()
			if enabled then
				spec[3]()
			end
		end)
	end
	return row
end

local function addNote(text: string)
	rowCount += 1
	Gui.label(text, {
		Size = UDim2.new(1, -8, 0, 40),
		TextColor3 = C.SubText,
		TextXAlignment = Enum.TextXAlignment.Center,
		LayoutOrder = rowCount,
		Parent = body,
	})
end

-- Panels --------------------------------------------------------------------------

local renderPanel -- defined below

local function hasTwin(cloud): boolean
	for _, other in state.clouds do
		if other.id ~= cloud.id and other.type == cloud.type and other.level == cloud.level then
			return true
		end
	end
	return false
end

local function renderClouds()
	panelTitle.Text = "Your Clouds"
	local penned = 0
	for _, cloud in state.clouds do
		if cloud.pen then
			penned += 1
		end
	end
	panelSubtitle.Text = ("%d in pens · storage %d/%d · Storm Charms: %d"):format(
		penned, state.storageCount, state.storageLimit, state.stormCharms)

	local list = table.clone(state.clouds)
	table.sort(list, function(a, b)
		if (a.pen ~= nil) ~= (b.pen ~= nil) then
			return a.pen ~= nil
		end
		local ia, ib = Util.cloudIncome(a), Util.cloudIncome(b)
		if ia ~= ib then
			return ia > ib
		end
		return a.id < b.id
	end)

	if #list == 0 then
		addNote("No clouds yet! Catch the baby clouds floating over your island.")
	end
	for _, cloud in list do
		local info = Config.CloudTypes[cloud.type]
		local rarity = info.rarity
		local where = if cloud.pen then "Pen " .. cloud.pen else "Storage"
		local detail = ("%s · %s/s · %s"):format(rarity, Util.formatNumber(Util.cloudIncome(cloud)), where)
		addRow(Config.Rarities[rarity].color, Util.cloudName(cloud), detail, {
			{ if cloud.pen then "Store" else "Pen", C.Blue, function()
				act("TogglePen", cloud.id)
			end },
			{ "Merge", C.Pink, function()
				act("Merge", cloud.id)
			end, hasTwin(cloud) and cloud.level < Config.MaxLevel },
			{ "Gift", C.Gold, function()
				giftCloudId = cloud.id
				currentPanel = "Gift"
				renderPanel()
			end, #Players:GetPlayers() > 1 },
			{ "Sell", C.Red, function()
				act("Sell", cloud.id)
			end },
		})
	end
	addNote("Merge two of the same cloud and level to level it up. Clouds in pens can mutate in storms!")
end

local function renderShop()
	panelTitle.Text = "Sky Shop"
	local shop = state.shop
	if #shop.offers == 0 then
		addNote("Nothing in stock. Check back after the restock!")
	end
	for _, offer in shop.offers do
		local egg = Config.Eggs[offer.egg]
		local title = ("%s · %s coins"):format(egg.displayName, Util.formatNumber(egg.price))
		local detail = ("%d/%d left · %s"):format(offer.left, offer.stock, Util.oddsText(egg.odds))
		local canBuy = offer.left > 0 and state.coins >= egg.price
		addRow(C.Gold, title, detail, {
			{ "Buy", C.Green, function()
				act("BuyEgg", offer.egg)
			end, canBuy },
		})
	end
	addNote("Rare eggs don't show up every restock. Odds are shown for every egg.")
end

local function renderPens()
	panelTitle.Text = "Pens"
	panelSubtitle.Text = "Clouds earn drizzle only while they're in a pen."
	for _, pen in state.pens do
		if pen.unlocked then
			local buttons = {}
			if pen.upgradeCost then
				table.insert(buttons, { "Upgrade", C.Green, function()
					act("UpgradePen", pen.index)
				end, state.coins >= pen.upgradeCost })
			end
			local detail = if pen.upgradeCost
				then ("Holds %d · upgrade to %d for %s coins"):format(pen.capacity, Config.PenCapacities[pen.level + 1], Util.formatNumber(pen.upgradeCost))
				else ("Holds %d · fully upgraded"):format(pen.capacity)
			addRow(C.Green, ("Pen %d  (%d/%d)"):format(pen.index, pen.count, pen.capacity), detail, buttons)
		elseif pen.passOnly then
			addRow(C.Grey, "Pen 4", "Comes with the Extra Pen game pass", {
				{ "Get", C.Gold, function()
					promptPass("ExtraPen")
				end },
			})
		else
			local isNext = pen.index == (function()
				for _, p in state.pens do
					if not p.unlocked and not p.passOnly then
						return p.index
					end
				end
				return -1
			end)()
			addRow(C.Grey, "Pen " .. pen.index .. " (locked)", "Unlock for " .. Util.formatNumber(pen.unlockCost) .. " coins", {
				{ "Unlock", C.Green, function()
					act("UnlockPen", pen.index)
				end, isNext and state.coins >= pen.unlockCost },
			})
		end
	end
end

local function renderStore()
	panelTitle.Text = "Store"
	panelSubtitle.Text = "Every cloud can be earned for free. These just speed things up!"
	for _, passName in Config.PassOrder do
		local pass = Config.GamePasses[passName]
		local owned = state.passes[passName]
		addRow(C.Gold, pass.displayName, pass.description, {
			{ if owned then "Owned" else "Buy", C.Green, function()
				promptPass(passName)
			end, not owned },
		})
	end
	-- Free Storm Charm for watching an ad.
	local adsLeft = math.max(0, (state.adLimit or 0) - (state.adViewsToday or 0))
	addRow(C.Blue, "Free Storm Charm", ("Watch a short ad · %d left today · you have %d"):format(adsLeft, state.stormCharms), {
		{ "Watch", C.Blue, function()
			act("WatchAd")
		end, adsLeft > 0 },
	})
	for _, productName in Config.ProductOrder do
		local product = Config.DevProducts[productName]
		local detail = product.description
		if product.kind == "coins" then
			detail = ("Get %s coins right now · %s"):format(
				Util.formatNumber(Util.coinPackAmount(product, state.rate or 0)), product.description)
		elseif product.kind == "charm" then
			detail = product.description .. " You have " .. state.stormCharms .. "."
		end
		addRow(if product.kind == "eggs" then C.Gold else C.Pink, product.displayName, detail, {
			{ "Buy", C.Green, function()
				promptProduct(productName)
			end },
		})
	end
end

local function renderGift()
	panelTitle.Text = "Gift a cloud"
	local cloud = nil
	for _, c in state.clouds do
		if c.id == giftCloudId then
			cloud = c
		end
	end
	if not cloud then
		currentPanel = "Clouds"
		renderPanel()
		return
	end
	panelSubtitle.Text = "Who gets your " .. Util.cloudName(cloud) .. "?"
	local anyone = false
	for _, other in Players:GetPlayers() do
		if other ~= player then
			anyone = true
			addRow(nil, other.DisplayName, "@" .. other.Name, {
				{ "Send", C.Gold, function()
					if act("Gift", cloud.id, other.UserId) then
						currentPanel = "Clouds"
						renderPanel()
					end
				end },
			})
		end
	end
	if not anyone then
		addNote("Nobody else is here yet. Invite a friend!")
	end
	addRow(nil, "Back", "Return to your clouds", {
		{ "Back", C.Blue, function()
			currentPanel = "Clouds"
			renderPanel()
		end },
	})
end

function renderPanel()
	if not currentPanel or not state then
		panel.Visible = false
		return
	end
	if not panel.Visible then
		Gui.popIn(panel)
	end
	panel.Visible = true
	panelSubtitle.Text = ""
	clearBody()
	rowCount = 0
	if currentPanel == "Clouds" then
		renderClouds()
	elseif currentPanel == "Shop" then
		renderShop()
	elseif currentPanel == "Pens" then
		renderPens()
	elseif currentPanel == "Store" then
		renderStore()
	elseif currentPanel == "Gift" then
		renderGift()
	end
end

local function openPanel(name: string?)
	if currentPanel == name then
		currentPanel = nil
	else
		currentPanel = name
	end
	renderPanel()
end

-- Top bar and tutorial ---------------------------------------------------------

local lastCoins = nil
local function updateStats(coins: number, pending: number, rate: number)
	-- Bounce on a real collect or purchase, not the slow Auto Collect trickle.
	if lastCoins and coins - lastCoins > math.max(rate * 2, 1) then
		Gui.bump(coinsLabel.Parent)
	end
	lastCoins = coins
	coinsLabel.Text = "💰 " .. Util.formatNumber(coins)
	rateLabel.Text = "+" .. Util.formatNumber(rate) .. "/s"
	if state and state.passes and state.passes.AutoCollect then
		collectButton.Text = "Auto"
	else
		collectButton.Text = "Collect " .. Util.formatNumber(math.floor(pending))
	end
end

local TUTORIAL_TEXT = {
	[1] = "Walk to the glowing baby cloud and press Catch!",
	[2] = "Your cloud is making drizzle! Tap Collect (or visit your Drizzle Tank).",
	[3] = "Storms can mutate penned clouds into rare forms. Merge twins to level up!",
}

local function updateTutorial()
	local step = state and state.tutorialStep or 0
	local text = TUTORIAL_TEXT[step]
	tutorialFrame.Visible = text ~= nil
	tutorialLabel.Text = text or ""
	tutorialButton.Visible = step == 3
	tutorialLabel.Size = if step == 3 then UDim2.new(1, -90, 1, 0) else UDim2.new(1, 0, 1, 0)
	Effects.setTutorial(step, state and state.plotIndex)
end

-- Wiring ------------------------------------------------------------------------

collectButton.Activated:Connect(function()
	act("Collect")
end)
tutorialButton.Activated:Connect(function()
	act("TutorialNext")
	if state then
		state.tutorialStep = 0
		updateTutorial()
	end
end)
closeButton.Activated:Connect(function()
	openPanel(nil)
end)
for name, button in menuButtons do
	button.Activated:Connect(function()
		if name == "Home" then
			act("GoHome")
		else
			openPanel(name)
		end
	end)
end

Remotes.State.OnClientEvent:Connect(function(newState)
	state = newState
	updateStats(state.coins, state.pending, state.rate)
	updateTutorial()
	if currentPanel then
		renderPanel()
	end
end)

-- Which prices in the open panel the player can afford right now.
-- When this changes, the panel is redrawn so Buy buttons light up.
local function affordKey(): string
	if not state then
		return ""
	end
	local parts = {}
	if currentPanel == "Shop" then
		for _, offer in state.shop.offers do
			table.insert(parts, if state.coins >= Config.Eggs[offer.egg].price then "1" else "0")
		end
	elseif currentPanel == "Pens" then
		for _, pen in state.pens do
			local cost = pen.upgradeCost or pen.unlockCost
			table.insert(parts, if cost and state.coins >= cost then "1" else "0")
		end
	end
	return table.concat(parts)
end

Remotes.Stats.OnClientEvent:Connect(function(stats)
	if state then
		local before = affordKey()
		state.coins = stats.coins
		state.pending = stats.pending
		state.rate = stats.rate
		if (currentPanel == "Shop" or currentPanel == "Pens") and affordKey() ~= before then
			renderPanel()
		end
	end
	updateStats(stats.coins, stats.pending, stats.rate)
end)

Remotes.Toast.OnClientEvent:Connect(toast)

Remotes.OpenPanel.OnClientEvent:Connect(function(name)
	currentPanel = name
	renderPanel()
end)

-- Weather ------------------------------------------------------------------------

local function onWeatherChanged()
	local name = GameState:GetAttribute("Weather") or ""
	Effects.setWeather(name)
	Sounds.setWeather(name)
	local info = Config.Weather.Types[name]
	if info then
		toast(("A %s is rolling in! Penned clouds may turn %s."):format(info.displayName, info.mutation), "good")
	end
end
GameState:GetAttributeChangedSignal("Weather"):Connect(onWeatherChanged)
onWeatherChanged()

-- Timers (storm countdown and shop restock) update a few times a second.
local timerElapsed = 0
RunService.Heartbeat:Connect(function(dt)
	timerElapsed += dt
	if timerElapsed < 0.25 then
		return
	end
	timerElapsed = 0
	local now = Workspace:GetServerTimeNow()
	local weather = GameState:GetAttribute("Weather") or ""
	local info = Config.Weather.Types[weather]
	if info then
		local left = (GameState:GetAttribute("WeatherEndsAt") or now) - now
		weatherLabel.Text = ("%s! %s left · penned clouds may turn %s"):format(info.displayName, Util.formatTime(left), info.mutation)
		weatherLabel.BackgroundColor3 = C.Pink
	else
		local nextAt = GameState:GetAttribute("NextWeatherAt")
		local event = GameState:GetAttribute("Event") or ""
		local text = if nextAt then "Next storm in " .. Util.formatTime(nextAt - now) else "Clear skies"
		if event ~= "" then
			text = event .. "! Stronger storms · " .. text
		end
		weatherLabel.Text = text
		weatherLabel.BackgroundColor3 = if event ~= "" then Color3.fromRGB(40, 150, 130) else C.Dark
	end
	if currentPanel == "Shop" and state then
		panelSubtitle.Text = "Restocks in " .. Util.formatTime(state.shop.endsAt - now)
	end
end)

Effects.init()
act("Sync")
