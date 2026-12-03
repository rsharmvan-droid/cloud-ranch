--[[
	World: builds the floating islands, pens and cloud creatures out of
	simple parts, so the game runs in an empty place with no map.

	Once the game works, you can make it prettier in Studio: everything here
	is built when the server starts, so either tweak the numbers below or
	replace pieces with your own models later.
]]

local Workspace = game:GetService("Workspace")
local Lighting = game:GetService("Lighting")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Util = require(ReplicatedStorage.Shared.Util)

local World = {}

local GRASS = Color3.fromRGB(120, 205, 110)
local ROCK = Color3.fromRGB(150, 135, 170)
local FENCE = Color3.fromRGB(255, 245, 230)
local BRIDGE = Color3.fromRGB(245, 248, 255)

-- Island layout, in studs from the island centre. -Z points at the hub.
local PEN_OFFSETS = {
	Vector3.new(-17, 0, 6),
	Vector3.new(0, 0, 20),
	Vector3.new(17, 0, 6),
	Vector3.new(-17, 0, -16), -- pen 4 (Extra Pen game pass)
}
local PEN_SIZE = 16
-- 8 cloud spots inside a pen (a 3x3 grid without the middle).
local SLOT_OFFSETS = {
	Vector3.new(-5, 0, -5), Vector3.new(0, 0, -5), Vector3.new(5, 0, -5),
	Vector3.new(-5, 0, 0), Vector3.new(5, 0, 0),
	Vector3.new(-5, 0, 5), Vector3.new(0, 0, 5), Vector3.new(5, 0, 5),
}
local TANK_OFFSET = Vector3.new(17, 0, -16)
local SPAWN_OFFSET = Vector3.new(0, 0, -8)
local SIGN_OFFSET = Vector3.new(0, 0, -29)

local islandsFolder: Folder
local plots = {} -- plots[i] = { index, cframe, owner, folder, cloudsFolder, wildFolder, pens, tankLabel, signLabel }

-- Helpers -------------------------------------------------------------------

-- 3D models from the Creator Store live in ServerStorage.Assets (saved in the
-- place, not in this code). If a model is missing, the simple shapes are used.
local function assetModel(name: string): Model?
	local folder = ServerStorage:FindFirstChild("Assets")
	local source = folder and folder:FindFirstChild(name)
	if not source or not source:IsA("Model") then
		return nil
	end
	local model = source:Clone()
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
		end
	end
	return model
end

-- Places a model so its bottom centre sits at `cf`, scaled to `size` along the
-- given axis ("Y" for height, "X" for width).
local function placeAsset(name: string, parent: Instance, cf: CFrame, size: number, axis: string?, collide: boolean?): Model?
	local model = assetModel(name)
	if not model then
		return nil
	end
	local _, box = model:GetBoundingBox()
	local current = if axis == "X" then math.max(box.X, box.Z) else box.Y
	if current > 0 then
		model:ScaleTo(model:GetScale() * size / current)
	end
	local boxCf, newBox = model:GetBoundingBox()
	local pivotToBottom = model:GetPivot():ToObjectSpace(boxCf * CFrame.new(0, -newBox.Y / 2, 0))
	model:PivotTo(cf * pivotToBottom:Inverse())
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.CanCollide = collide == true
			d.CanQuery = collide == true
			d.CanTouch = false
		end
	end
	model.Parent = parent
	return model
end

local function newPart(parent: Instance, props)
	local part = Instance.new("Part")
	part.Anchored = true
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Material = Enum.Material.SmoothPlastic
	for key, value in props do
		part[key] = value
	end
	part.Parent = parent
	return part
end

-- A cylinder standing upright (Roblox cylinders lie on their side by default).
local function uprightCylinder(parent, cframe: CFrame, height: number, diameter: number, props)
	props.Shape = Enum.PartType.Cylinder
	props.Size = Vector3.new(height, diameter, diameter)
	props.CFrame = cframe * CFrame.Angles(0, 0, math.rad(90))
	return newPart(parent, props)
end

local function billboard(adornee: BasePart, text: string, color: Color3, offsetY: number, width: number?, maxDistance: number?)
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromScale(width or 10, 2)
	gui.StudsOffset = Vector3.new(0, offsetY, 0)
	gui.MaxDistance = maxDistance or 150
	gui.LightInfluence = 0
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.TextScaled = true
	label.Font = Enum.Font.FredokaOne
	label.TextColor3 = color
	label.TextStrokeTransparency = 0.3
	label.Text = text
	label.Parent = gui
	gui.Adornee = adornee
	gui.Parent = adornee
	return label
end

local function prompt(parent: BasePart, actionText: string, objectText: string, holdDuration: number?)
	local p = Instance.new("ProximityPrompt")
	p.ActionText = actionText
	p.ObjectText = objectText
	p.HoldDuration = holdDuration or 0
	p.MaxActivationDistance = 14
	p.RequiresLineOfSight = false
	p.Parent = parent
	return p
end

-- Cloud creatures -----------------------------------------------------------

-- Builds a cloud creature: a fluffy ball with eyes and blushing cheeks.
function World.buildCloud(typeName: string, level: number, mutation: string?): Model
	local info = Config.CloudTypes[typeName]
	local rarity = Config.Rarities[info.rarity]
	local s = info.size * (1 + 0.15 * (level - 1))

	local color = info.color
	local material = Enum.Material.SmoothPlastic
	local mutationInfo = mutation and Config.Mutations[mutation]
	if mutationInfo then
		color = color:Lerp(mutationInfo.color, 0.6)
		material = mutationInfo.material
	end

	local model = Instance.new("Model")
	model.Name = typeName
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic

	local function ball(offset: Vector3, diameter: number, partColor: Color3, partMaterial)
		return newPart(model, {
			Shape = Enum.PartType.Ball,
			Size = Vector3.one * diameter,
			CFrame = CFrame.new(offset),
			Color = partColor,
			Material = partMaterial,
			CanCollide = false,
			CanQuery = true,
			CastShadow = false,
		})
	end

	local body = ball(Vector3.zero, 3 * s, color, material)
	body.Name = "Body"
	model.PrimaryPart = body

	local fluff = {
		ball(Vector3.new(-1.35, -0.3, 0.2) * s, 2.1 * s, color, material),
		ball(Vector3.new(1.35, -0.3, 0.2) * s, 2.1 * s, color, material),
		ball(Vector3.new(0, 0.95, 0.45) * s, 2 * s, color, material),
		ball(Vector3.new(0, -0.65, 0.8) * s, 2 * s, color, material),
	}

	-- Face (the front is -Z, the way the model "looks").
	local black = Color3.fromRGB(30, 30, 40)
	local pink = Color3.fromRGB(255, 160, 185)
	ball(Vector3.new(-0.45, 0.25, -1.35) * s, 0.38 * s, black, Enum.Material.SmoothPlastic)
	ball(Vector3.new(0.45, 0.25, -1.35) * s, 0.38 * s, black, Enum.Material.SmoothPlastic)
	ball(Vector3.new(-0.85, -0.18, -1.2) * s, 0.42 * s, pink, Enum.Material.SmoothPlastic)
	ball(Vector3.new(0.85, -0.18, -1.2) * s, 0.42 * s, pink, Enum.Material.SmoothPlastic)
	-- Little white shines make the eyes look alive.
	local white = Color3.fromRGB(255, 255, 255)
	ball(Vector3.new(-0.38, 0.33, -1.5) * s, 0.13 * s, white, Enum.Material.Neon)
	ball(Vector3.new(0.52, 0.33, -1.5) * s, 0.13 * s, white, Enum.Material.Neon)
	-- A small smile made of three dots.
	for i, x in { -0.16, 0, 0.16 } do
		local y = if i == 2 then -0.2 else -0.13
		ball(Vector3.new(x, y, -1.42) * s, 0.12 * s, black, Enum.Material.SmoothPlastic)
	end

	if mutation == "Rainbow" then
		CollectionService:AddTag(body, "RainbowPart")
		for _, part in fluff do
			CollectionService:AddTag(part, "RainbowPart")
		end
	end
	if not mutationInfo and (info.rarity == "Rare" or info.rarity == "Legendary") then
		-- Rare clouds shimmer softly so they stand out in a pen.
		local shimmer = Instance.new("ParticleEmitter")
		shimmer.Rate = if info.rarity == "Legendary" then 5 else 2
		shimmer.Lifetime = NumberRange.new(1.2, 2)
		shimmer.Speed = NumberRange.new(0.5, 1.2)
		shimmer.SpreadAngle = Vector2.new(180, 180)
		shimmer.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0),
			NumberSequenceKeypoint.new(0.3, 0.3 * s),
			NumberSequenceKeypoint.new(1, 0),
		})
		shimmer.Color = ColorSequence.new(rarity.color)
		shimmer.LightEmission = 1
		shimmer.Parent = body
	end
	if mutationInfo then
		local sparkle = Instance.new("ParticleEmitter")
		sparkle.Rate = 6
		sparkle.Lifetime = NumberRange.new(1, 1.6)
		sparkle.Speed = NumberRange.new(1, 2)
		sparkle.SpreadAngle = Vector2.new(180, 180)
		sparkle.Size = NumberSequence.new(0.35 * s, 0)
		sparkle.Color = ColorSequence.new(mutationInfo.color)
		sparkle.LightEmission = 1
		sparkle.Parent = body
	end

	local title = Util.cloudName({ type = typeName, level = level, mutation = mutation })
	-- Short range, so far-away clouds don't scatter labels across the screen.
	billboard(body, title, rarity.color, 2.6 * s, 5, 22).Parent.Name = "NameTag"

	CollectionService:AddTag(model, "CloudVisual")
	return model
end

-- Scenery -------------------------------------------------------------------

local LEAF_COLORS = {
	Color3.fromRGB(255, 190, 215), -- cherry pink
	Color3.fromRGB(170, 235, 200), -- mint
	Color3.fromRGB(255, 225, 160), -- butter yellow
	Color3.fromRGB(200, 190, 255), -- lilac
}
local FLOWER_COLORS = {
	Color3.fromRGB(255, 120, 160),
	Color3.fromRGB(255, 215, 90),
	Color3.fromRGB(130, 190, 255),
	Color3.fromRGB(255, 255, 255),
	Color3.fromRGB(205, 145, 255),
}

local function decorPart(parent, props)
	props.CanCollide = false
	props.CanQuery = false
	props.CanTouch = false
	return newPart(parent, props)
end

-- A round, candy-coloured tree.
local function buildTree(parent, cf: CFrame, rng: Random)
	local treeName = if rng:NextNumber() < 0.6 then "TreeRound" else "TreeCartoon"
	if placeAsset(treeName, parent, cf * CFrame.Angles(0, rng:NextNumber() * math.pi * 2, 0), rng:NextNumber(7, 10), "Y", true) then
		return
	end
	local height = rng:NextNumber(5, 8)
	local leaf = LEAF_COLORS[rng:NextInteger(1, #LEAF_COLORS)]
	uprightCylinder(parent, cf * CFrame.new(0, height / 2, 0), height, 1.2, {
		Color = Color3.fromRGB(175, 130, 105),
		Material = Enum.Material.Wood,
		CanCollide = true,
	})
	local top = cf * CFrame.new(0, height, 0)
	for _, puff in {
		{ Vector3.new(0, 1, 0), 5 },
		{ Vector3.new(1.8, 0, 0.6), 3.6 },
		{ Vector3.new(-1.6, 0.2, -0.8), 3.4 },
		{ Vector3.new(0.2, 0.1, 1.9), 3.2 },
	} do
		decorPart(parent, {
			Shape = Enum.PartType.Ball,
			Size = Vector3.one * puff[2] * rng:NextNumber(0.9, 1.1),
			CFrame = top * CFrame.new(puff[1]),
			Color = leaf,
			Material = Enum.Material.SmoothPlastic,
		})
	end
end

-- A tiny flower: stem plus a bright head.
local function buildFlower(parent, cf: CFrame, rng: Random)
	decorPart(parent, {
		Size = Vector3.new(0.15, 0.9, 0.15),
		CFrame = cf * CFrame.new(0, 0.45, 0),
		Color = Color3.fromRGB(90, 175, 90),
	})
	decorPart(parent, {
		Shape = Enum.PartType.Ball,
		Size = Vector3.one * rng:NextNumber(0.5, 0.75),
		CFrame = cf * CFrame.new(0, 1, 0),
		Color = FLOWER_COLORS[rng:NextInteger(1, #FLOWER_COLORS)],
		Material = Enum.Material.SmoothPlastic,
	})
end

-- Soft white cloud puffs hugging the bottom of an island.
local function buildUnderClouds(parent, cf: CFrame, radius: number, rng: Random)
	local count = math.floor(radius / 3)
	for i = 1, count do
		local a = (i / count) * math.pi * 2 + rng:NextNumber(-0.2, 0.2)
		local dist = radius * rng:NextNumber(0.75, 1.0)
		local size = rng:NextNumber(radius * 0.3, radius * 0.45)
		decorPart(parent, {
			Name = "UnderCloud",
			Shape = Enum.PartType.Ball,
			Size = Vector3.one * size,
			CFrame = cf * CFrame.new(math.cos(a) * dist, -radius * 0.35 - rng:NextNumber(0, 4), math.sin(a) * dist),
			Color = Color3.fromRGB(250, 252, 255),
			Material = Enum.Material.SmoothPlastic,
			Transparency = 0.05,
			CastShadow = false,
		})
	end
end

-- True if a spot on the island (x, z from its centre) is free for decoration.
local function isOpenSpot(x: number, z: number): boolean
	for _, offset in PEN_OFFSETS do
		if math.abs(x - offset.X) < PEN_SIZE / 2 + 3 and math.abs(z - offset.Z) < PEN_SIZE / 2 + 3 then
			return false
		end
	end
	if (Vector2.new(x, z) - Vector2.new(TANK_OFFSET.X, TANK_OFFSET.Z)).Magnitude < 7 then
		return false
	end
	-- Keep the path from the bridge to the spawn point clear.
	if math.abs(x) < 9 and z < 0 then
		return false
	end
	return true
end

local function decorateIsland(parent, cf: CFrame, islandR: number, seed: number)
	local rng = Random.new(seed)
	local decor = Instance.new("Folder")
	decor.Name = "Decor"
	decor.Parent = parent
	-- Trees around the rim.
	for i = 0, 17 do
		local a = i / 18 * math.pi * 2 + rng:NextNumber(-0.08, 0.08)
		local dist = islandR - rng:NextNumber(3, 5)
		local x, z = math.cos(a) * dist, math.sin(a) * dist
		if isOpenSpot(x, z) and rng:NextNumber() < 0.6 then
			buildTree(decor, cf * CFrame.new(x, 0, z), rng)
		end
	end
	-- A few bushes in the open grass.
	local bushes = 0
	for _ = 1, 60 do
		if bushes >= 6 then
			break
		end
		local a = rng:NextNumber() * math.pi * 2
		local dist = rng:NextNumber(8, islandR - 4)
		local x, z = math.cos(a) * dist, math.sin(a) * dist
		if isOpenSpot(x, z) then
			local name = if rng:NextNumber() < 0.5 then "Bush" else "BushBig"
			if placeAsset(name, decor, cf * CFrame.new(x, 0, z) * CFrame.Angles(0, rng:NextNumber() * 6.28, 0), rng:NextNumber(3, 4.5), "X") then
				bushes += 1
			else
				break
			end
		end
	end
	-- Flowers scattered in the gaps.
	local placed = 0
	for _ = 1, 200 do
		if placed >= 40 then
			break
		end
		local a = rng:NextNumber() * math.pi * 2
		local dist = math.sqrt(rng:NextNumber()) * (islandR - 2)
		local x, z = math.cos(a) * dist, math.sin(a) * dist
		if isOpenSpot(x, z) then
			buildFlower(decor, cf * CFrame.new(x, 0, z), rng)
			placed += 1
		end
	end
	buildUnderClouds(decor, cf, islandR, rng)
end

-- Lighting --------------------------------------------------------------------

local function lightingEffect(className: string, name: string, props)
	local effect = Lighting:FindFirstChild(name) or Instance.new(className)
	effect.Name = name
	for key, value in props do
		effect[key] = value
	end
	effect.Parent = Lighting
	return effect
end

-- A bright, soft, pastel look: warm sun, gentle bloom, a little extra colour.
local function setupLighting()
	Lighting.ClockTime = 14.5
	Lighting.Brightness = 2.4
	Lighting.Ambient = Color3.fromRGB(125, 130, 160)
	Lighting.OutdoorAmbient = Color3.fromRGB(170, 175, 205)
	Lighting.EnvironmentDiffuseScale = 1
	Lighting.EnvironmentSpecularScale = 0.5
	Lighting.GlobalShadows = true
	Lighting.ShadowSoftness = 0.5

	local atmosphere = Lighting:FindFirstChildOfClass("Atmosphere") or Instance.new("Atmosphere")
	atmosphere.Density = 0.28
	atmosphere.Offset = 0.15
	atmosphere.Color = Color3.fromRGB(215, 230, 255)
	atmosphere.Decay = Color3.fromRGB(165, 195, 255)
	atmosphere.Glare = 0.3
	atmosphere.Haze = 1.2
	atmosphere.Parent = Lighting

	lightingEffect("BloomEffect", "SoftBloom", { Intensity = 0.6, Size = 28, Threshold = 1.6 })
	lightingEffect("ColorCorrectionEffect", "PastelGrade", {
		Saturation = 0.15,
		Contrast = 0.08,
		Brightness = 0.02,
		TintColor = Color3.fromRGB(255, 250, 245),
	})
	lightingEffect("SunRaysEffect", "SunRays", { Intensity = 0.06, Spread = 0.7 })

	-- Real 3D clouds drifting across the sky.
	local terrain = Workspace.Terrain
	local skyClouds = terrain:FindFirstChildOfClass("Clouds") or Instance.new("Clouds")
	skyClouds.Cover = 0.55
	skyClouds.Density = 0.6
	skyClouds.Color = Color3.fromRGB(255, 255, 255)
	skyClouds.Parent = terrain
end

-- Island building -------------------------------------------------------------

local function buildHub()
	local hub = Instance.new("Folder")
	hub.Name = "Hub"
	hub.Parent = islandsFolder
	local h = Config.Plots.Height
	local centre = CFrame.new(0, h - 3, 0)

	uprightCylinder(hub, centre, 6, Config.Plots.HubRadius * 2, { Name = "HubGround", Color = GRASS, Material = Enum.Material.Grass })
	newPart(hub, {
		Name = "HubRock",
		Shape = Enum.PartType.Ball,
		Size = Vector3.one * Config.Plots.HubRadius * 1.6,
		CFrame = CFrame.new(0, h - Config.Plots.HubRadius * 0.8 - 1, 0),
		Color = ROCK,
		Material = Enum.Material.Rock,
	})

	buildUnderClouds(hub, CFrame.new(0, h, 0), Config.Plots.HubRadius, Random.new(99))
	-- Trees, bushes and lamps around the hub's edge.
	local hubRng = Random.new(7)
	-- Two spots between each pair of bridges.
	local count = Config.Plots.Count
	for b = 0, count - 1 do
		for k = 1, 2 do
			local a = (b + k / 3) / count * math.pi * 2
			local dist = Config.Plots.HubRadius - 4
			local spot = CFrame.new(math.cos(a) * dist, h, math.sin(a) * dist)
			-- Keep the shop (towards -Z) and the spawn pad clear.
			if math.sin(a) > -0.8 then
				if k == 1 and b % 2 == 0 then
					placeAsset("Lamp", hub, spot, 9, "Y", true)
				elseif k == 1 then
					buildTree(hub, spot, hubRng)
				elseif not placeAsset("Bush", hub, spot, 4, "X") then
					buildTree(hub, spot, hubRng)
				end
			end
		end
	end

	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "HubSpawn"
	spawn.Anchored = true
	spawn.Neutral = true
	spawn.Size = Vector3.new(8, 1, 8)
	spawn.CFrame = CFrame.new(0, h + 0.5, 12)
	spawn.Color = Color3.fromRGB(255, 255, 255)
	spawn.Transparency = 1 -- invisible pad: players just appear on the grass
	spawn.Material = Enum.Material.SmoothPlastic
	spawn.Duration = 0 -- no force field
	spawn.Parent = hub

	-- Sky Shop kiosk
	local counter = newPart(hub, {
		Name = "SkyShop",
		Size = Vector3.new(10, 4, 4),
		CFrame = CFrame.new(0, h + 2, -10),
		Color = Color3.fromRGB(120, 175, 255),
	})
	newPart(hub, {
		Name = "SkyShopRoof",
		Size = Vector3.new(12, 1, 6),
		CFrame = CFrame.new(0, h + 9, -10),
		Color = Color3.fromRGB(255, 200, 230),
	})
	for _, x in { -5.5, 5.5 } do
		newPart(hub, { Size = Vector3.new(0.6, 5, 0.6), CFrame = CFrame.new(x, h + 6, -10), Color = FENCE })
	end
	-- Swap the block kiosk for a market stall model, if it's in the place.
	local stall = placeAsset("ShopStall", hub, CFrame.new(0, h, -10) * CFrame.Angles(0, math.pi, 0), 13, "X", true)
	if stall then
		counter.Transparency = 1
		counter.CanCollide = false
		for _, part in hub:GetChildren() do
			if part:IsA("BasePart") and (part.Name == "SkyShopRoof" or (part.Size.X < 1 and part.Size.Y == 5)) then
				part:Destroy()
			end
		end
	end
	billboard(counter, "SKY SHOP", Color3.fromRGB(255, 255, 255), 7, 12)
	local shopPrompt = prompt(counter, "Open", "Sky Shop")
	shopPrompt.Name = "ShopPrompt"
	CollectionService:AddTag(counter, "SkyShopCounter")
	return shopPrompt
end

local function buildIsland(index: number)
	local angle = (index - 1) / Config.Plots.Count * math.pi * 2
	local h = Config.Plots.Height
	local r = Config.Plots.Radius
	local position = Vector3.new(math.cos(angle) * r, h, math.sin(angle) * r)
	-- Island's -Z (its LookVector) faces the hub.
	local cf = CFrame.lookAt(position, Vector3.new(0, h, 0))
	local islandR = Config.Plots.IslandRadius

	local folder = Instance.new("Folder")
	folder.Name = "Island" .. index
	folder.Parent = islandsFolder

	uprightCylinder(folder, cf * CFrame.new(0, -3, 0), 6, islandR * 2, { Name = "Ground", Color = GRASS, Material = Enum.Material.Grass })
	-- A sculpted floating-island rock underneath, if the model is in the place.
	local rock = assetModel("IslandRock")
	if rock then
		rock:Destroy()
		local depth = islandR * 1.6
		local placed = placeAsset("IslandRock", folder, cf * CFrame.new(0, -depth - 0.5, 0), islandR * 2.15, "X")
		if placed then
			-- Keep the rock's top just under our grass so the pens sit on flat ground.
			local boxCf, box = placed:GetBoundingBox()
			local topY = boxCf.Position.Y + box.Y / 2
			placed:PivotTo(placed:GetPivot() + Vector3.new(0, (cf.Position.Y - 1) - topY, 0))
			placed.Name = "Rock"
		end
	else
		newPart(folder, {
			Name = "Rock",
			Shape = Enum.PartType.Ball,
			Size = Vector3.one * islandR * 1.7,
			CFrame = cf * CFrame.new(0, -islandR * 0.85 - 1, 0),
			Color = ROCK,
			Material = Enum.Material.Rock,
		})
	end

	decorateIsland(folder, cf, islandR, index)

	-- Bridge to the hub
	local bridgeStart = Config.Plots.HubRadius - 2
	local bridgeEnd = r - islandR + 2
	local bridgeLength = bridgeEnd - bridgeStart
	local dir = Vector3.new(position.X, 0, position.Z).Unit
	local mid = dir * (bridgeStart + bridgeLength / 2) + Vector3.new(0, h - 0.5, 0)
	newPart(folder, {
		Name = "Bridge",
		Size = Vector3.new(8, 1, bridgeLength),
		CFrame = CFrame.lookAt(mid, Vector3.new(0, h - 0.5, 0)),
		Color = Color3.fromRGB(200, 150, 105),
		Material = Enum.Material.WoodPlanks,
	})

	-- Sign with the owner's name
	local signPost = newPart(folder, {
		Name = "Sign",
		Size = Vector3.new(0.8, 6, 0.8),
		CFrame = cf * CFrame.new(SIGN_OFFSET + Vector3.new(5, 3, 0)),
		Color = FENCE,
	})
	local signLabel = billboard(signPost, "Free ranch", Color3.fromRGB(255, 255, 255), 5, 16)

	-- Pens
	local pens = {}
	for penIndex, offset in PEN_OFFSETS do
		local penCf = cf * CFrame.new(offset)
		local floor = newPart(folder, {
			Name = "Pen" .. penIndex,
			Size = Vector3.new(PEN_SIZE, 0.4, PEN_SIZE),
			CFrame = penCf * CFrame.new(0, 0.2, 0),
			Color = Color3.fromRGB(235, 212, 160),
			Material = Enum.Material.Sand,
		})
		local half = PEN_SIZE / 2
		local rails = {}
		-- Wooden fence models along each side, if the Fence model is in the place.
		local fenceSource = assetModel("Fence")
		if fenceSource then
			local _, box = fenceSource:GetBoundingBox()
			local alongZ = box.Z > box.X
			local naturalLength = math.max(box.X, box.Z) * (2.6 / box.Y)
			local segments = math.max(1, math.floor(PEN_SIZE / naturalLength + 0.5))
			local segLength = PEN_SIZE / segments
			fenceSource:Destroy()
			for side = 0, 3 do
				local sideCf = penCf * CFrame.Angles(0, side * math.pi / 2, 0) * CFrame.new(0, 0.4, -half)
				for i = 1, segments do
					local x = -half + segLength * (i - 0.5)
					local cfSeg = sideCf * CFrame.new(x, 0, 0) * (if alongZ then CFrame.Angles(0, math.pi / 2, 0) else CFrame.identity)
					local seg = placeAsset("Fence", folder, cfSeg, segLength, "X")
					if seg then
						for _, d in seg:GetDescendants() do
							if d:IsA("BasePart") then
								table.insert(rails, d)
							end
						end
					end
				end
			end
		end
		for _, railCf in if fenceSource then {} else {
			CFrame.new(0, 1.5, -half), CFrame.new(0, 1.5, half),
			CFrame.new(-half, 1.5, 0) * CFrame.Angles(0, math.rad(90), 0),
			CFrame.new(half, 1.5, 0) * CFrame.Angles(0, math.rad(90), 0),
		} do
			table.insert(rails, newPart(folder, {
				Size = Vector3.new(PEN_SIZE, 0.5, 0.5),
				CFrame = penCf * railCf,
				Color = FENCE,
				CanCollide = false,
			}))
		end
		for _, corner in if fenceSource then {} else { Vector3.new(-half, 0, -half), Vector3.new(half, 0, -half), Vector3.new(-half, 0, half), Vector3.new(half, 0, half) } do
			table.insert(rails, newPart(folder, {
				Size = Vector3.new(0.8, 2.6, 0.8),
				CFrame = penCf * CFrame.new(corner + Vector3.new(0, 1.3, 0)),
				Color = FENCE,
				CanCollide = false,
			}))
		end
		local label = billboard(floor, "", Color3.fromRGB(255, 255, 255), 9, 12)
		pens[penIndex] = { floor = floor, rails = rails, label = label, cframe = penCf }
	end

	-- Drizzle tank (collect coins here)
	local tankCf = cf * CFrame.new(TANK_OFFSET)
	local tank = uprightCylinder(folder, tankCf * CFrame.new(0, 3.5, 0), 7, 6, {
		Name = "DrizzleTank",
		Color = Color3.fromRGB(110, 185, 255),
		Material = Enum.Material.Glass,
		Transparency = 0.25,
	})
	uprightCylinder(folder, tankCf * CFrame.new(0, 7.3, 0), 0.6, 6.6, { Color = FENCE })
	local well = placeAsset("Well", folder, tankCf * CFrame.Angles(0, math.pi, 0), 8, "X", true)
	if well then
		tank.Transparency = 1
		tank.CanCollide = false
		for _, part in folder:GetChildren() do
			if part:IsA("BasePart") and part.Name == "Part" and (part.Position - (tankCf * CFrame.new(0, 7.3, 0)).Position).Magnitude < 0.5 then
				part:Destroy()
			end
		end
	end
	tank:SetAttribute("Plot", index)
	CollectionService:AddTag(tank, "DrizzleTank")
	local tankLabel = billboard(tank, "", Color3.fromRGB(255, 255, 255), 6, 10)
	local tankPrompt = prompt(tank, "Collect", "Drizzle Tank")

	local cloudsFolder = Instance.new("Folder")
	cloudsFolder.Name = "PenClouds"
	cloudsFolder.Parent = folder
	local wildFolder = Instance.new("Folder")
	wildFolder.Name = "WildClouds"
	wildFolder.Parent = folder

	plots[index] = {
		index = index,
		cframe = cf,
		owner = nil,
		folder = folder,
		cloudsFolder = cloudsFolder,
		wildFolder = wildFolder,
		pens = pens,
		tankLabel = tankLabel,
		tankPrompt = tankPrompt,
		signLabel = signLabel,
	}
end

-- Public API ----------------------------------------------------------------

function World.init()
	if Config.RemoveBaseplate then
		local baseplate = Workspace:FindFirstChild("Baseplate")
		if baseplate then
			baseplate:Destroy()
		end
	end

	setupLighting()

	islandsFolder = Instance.new("Folder")
	islandsFolder.Name = "Islands"
	islandsFolder.Parent = Workspace

	local shopPrompt = buildHub()
	for i = 1, Config.Plots.Count do
		buildIsland(i)
		World.renderPens(i, nil)
	end
	return shopPrompt
end

function World.getPlot(index: number)
	return plots[index]
end

function World.claimPlot(player: Player): number?
	for i = 1, Config.Plots.Count do
		local plot = plots[i]
		if not plot.owner then
			plot.owner = player
			plot.signLabel.Text = player.DisplayName .. "'s Ranch"
			return i
		end
	end
	return nil
end

function World.releasePlot(index: number)
	local plot = plots[index]
	if not plot then
		return
	end
	plot.owner = nil
	plot.signLabel.Text = "Free ranch"
	plot.tankLabel.Text = ""
	plot.cloudsFolder:ClearAllChildren()
	plot.wildFolder:ClearAllChildren()
	World.renderPens(index, nil)
end

function World.spawnCFrame(index: number): CFrame
	local cf = plots[index].cframe
	-- Stand near the bridge, facing the pens.
	return cf * CFrame.new(SPAWN_OFFSET + Vector3.new(0, 4, 0)) * CFrame.Angles(0, math.pi, 0)
end

function World.setTank(index: number, pending: number)
	plots[index].tankLabel.Text = "Drizzle: " .. Util.formatNumber(pending)
end

--[[
	Redraws the pens and the clouds inside them.
	penInfo is nil for an empty plot, or a list of
	{ unlocked, capacity, count, unlockCost?, passOnly? } for pens 1-4.
]]
function World.renderPens(index: number, penInfo, clouds)
	local plot = plots[index]
	for penIndex, pen in plot.pens do
		local info = penInfo and penInfo[penIndex]
		local unlocked = info ~= nil and info.unlocked
		pen.floor.Transparency = if unlocked then 0 else 0.6
		for _, rail in pen.rails do
			rail.Transparency = if unlocked then 0 else 0.7
		end
		if not info then
			pen.label.Text = ""
		elseif unlocked then
			pen.label.Text = ("Pen %d  (%d/%d)"):format(penIndex, info.count, info.capacity)
		elseif info.passOnly then
			pen.label.Text = "Pen 4  (Extra Pen pass)"
		else
			pen.label.Text = ("Pen %d  (locked: %s coins)"):format(penIndex, Util.formatNumber(info.unlockCost or 0))
		end
	end

	plot.cloudsFolder:ClearAllChildren()
	if not clouds then
		return
	end

	-- Group penned clouds by pen, in a stable order.
	local byPen = {}
	for _, cloud in clouds do
		if cloud.pen then
			byPen[cloud.pen] = byPen[cloud.pen] or {}
			table.insert(byPen[cloud.pen], cloud)
		end
	end
	local lookAt = (plot.cframe * CFrame.new(SPAWN_OFFSET)).Position
	for penIndex, list in byPen do
		local pen = plot.pens[penIndex]
		if pen then
			table.sort(list, function(a, b)
				return (tonumber(string.sub(a.id, 2)) or 0) < (tonumber(string.sub(b.id, 2)) or 0)
			end)
			for slot, cloud in list do
				local offset = SLOT_OFFSETS[slot]
				if offset and Config.CloudTypes[cloud.type] then
					local pos = (pen.cframe * CFrame.new(offset + Vector3.new(0, 4, 0))).Position
					local model = World.buildCloud(cloud.type, cloud.level, cloud.mutation)
					model:PivotTo(CFrame.lookAt(pos, Vector3.new(lookAt.X, pos.Y, lookAt.Z)))
					model.Parent = plot.cloudsFolder
				end
			end
		end
	end
end

-- Wild clouds -----------------------------------------------------------------

function World.wildCount(index: number): number
	return #plots[index].wildFolder:GetChildren()
end

function World.wildModels(index: number)
	return plots[index].wildFolder:GetChildren()
end

-- Spawns a catchable baby cloud over the island.
-- position is optional; onCatch(player, model) runs when someone uses the prompt.
function World.spawnWild(index: number, typeName: string, onCatch, position: Vector3?, tutorialUserId: number?)
	local plot = plots[index]
	if not position then
		local rng = Random.new()
		local a = rng:NextNumber() * math.pi * 2
		local dist = rng:NextNumber(6, Config.Plots.IslandRadius - 8)
		position = (plot.cframe * CFrame.new(math.cos(a) * dist, rng:NextNumber(4, 6), math.sin(a) * dist)).Position
	end

	local model = World.buildCloud(typeName, 1, nil)
	model:ScaleTo(0.7) -- babies are small
	-- Wild babies don't need a name tag: the Catch prompt already names them.
	local tag = model:FindFirstChild("NameTag", true)
	if tag then
		tag:Destroy()
	end
	if tutorialUserId then
		-- A big bouncing sign so brand-new players know exactly what to do.
		local sign = billboard(model.PrimaryPart, "👇 Catch me!", Color3.fromRGB(255, 230, 90), 4, 9, 200)
		sign.Parent.AlwaysOnTop = true
		task.spawn(function()
			local t = 0
			while sign.Parent and sign.Parent.Parent do
				t += task.wait()
				sign.Parent.StudsOffset = Vector3.new(0, 4 + math.sin(t * 4) * 0.5, 0)
			end
		end)
	end
	local spawnPos = (plot.cframe * CFrame.new(SPAWN_OFFSET)).Position
	model:PivotTo(CFrame.lookAt(position, Vector3.new(spawnPos.X, position.Y, spawnPos.Z)))
	model:SetAttribute("Plot", index)
	model:SetAttribute("CloudType", typeName)
	model:SetAttribute("ExpiresAt", os.time() + Config.Wild.LifetimeSeconds)
	if tutorialUserId then
		model:SetAttribute("TutorialFor", tutorialUserId)
	end
	CollectionService:AddTag(model, "WildCloud")

	local rarity = Config.CloudTypes[typeName].rarity
	local catchPrompt = prompt(model.PrimaryPart, "Catch", "Baby " .. typeName .. " (" .. rarity .. ")")
	catchPrompt.Triggered:Connect(function(player)
		onCatch(player, model)
	end)

	model.Parent = plot.wildFolder
	return model
end

function World.tutorialCloudPosition(index: number): Vector3
	return (plots[index].cframe * CFrame.new(SPAWN_OFFSET + Vector3.new(0, 4, 10))).Position
end

return World
