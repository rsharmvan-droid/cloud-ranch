--[[
	Effects: visuals that only run on the player's device.
	  - clouds gently bob and sway
	  - Rainbow clouds cycle colours
	  - storms change the sky and drop snow, rain or sparkles
	  - a glowing beam points the way during the tutorial
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Lighting = game:GetService("Lighting")
local TweenService = game:GetService("TweenService")
local CollectionService = game:GetService("CollectionService")
local Workspace = game:GetService("Workspace")

local player = Players.LocalPlayer

local Effects = {}

-- Bobbing clouds ------------------------------------------------------------

local bobbing = {} -- [model] = { base = CFrame, phase = number }

local function track(model: Instance)
	if model:IsA("Model") then
		bobbing[model] = { base = model:GetPivot(), phase = math.random() * math.pi * 2 }
	end
end

-- Weather visuals -------------------------------------------------------------

local colorCorrection = Instance.new("ColorCorrectionEffect")
colorCorrection.Name = "StormColor"
colorCorrection.Parent = Lighting

local emitterPart = Instance.new("Part")
emitterPart.Name = "WeatherEmitter"
emitterPart.Anchored = true
emitterPart.CanCollide = false
emitterPart.CanQuery = false
emitterPart.CanTouch = false
emitterPart.Transparency = 1
emitterPart.Size = Vector3.new(90, 1, 90)
emitterPart.Parent = Workspace

local emitter = Instance.new("ParticleEmitter")
emitter.Enabled = false
emitter.EmissionDirection = Enum.NormalId.Bottom
emitter.LightEmission = 0.4
emitter.Parent = emitterPart

local currentWeather = ""

local function tweenColor(props)
	TweenService:Create(colorCorrection, TweenInfo.new(2), props):Play()
end

function Effects.setWeather(name: string)
	currentWeather = name
	if name == "Snowstorm" then
		emitter.Color = ColorSequence.new(Color3.fromRGB(255, 255, 255))
		emitter.Size = NumberSequence.new(0.35)
		emitter.Speed = NumberRange.new(8, 12)
		emitter.Lifetime = NumberRange.new(4, 5)
		emitter.Rate = 250
		emitter.SpreadAngle = Vector2.new(20, 20)
		emitter.Enabled = true
		tweenColor({ TintColor = Color3.fromRGB(215, 235, 255), Brightness = 0.05, Saturation = -0.2 })
	elseif name == "Thunderstorm" then
		emitter.Color = ColorSequence.new(Color3.fromRGB(170, 200, 255))
		emitter.Size = NumberSequence.new(0.15)
		emitter.Speed = NumberRange.new(60, 70)
		emitter.Lifetime = NumberRange.new(0.7, 0.9)
		emitter.Rate = 500
		emitter.SpreadAngle = Vector2.new(5, 5)
		emitter.Enabled = true
		tweenColor({ TintColor = Color3.fromRGB(170, 175, 200), Brightness = -0.1, Saturation = -0.3 })
	elseif name == "RainbowStorm" then
		emitter.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 90, 90)),
			ColorSequenceKeypoint.new(0.25, Color3.fromRGB(255, 220, 80)),
			ColorSequenceKeypoint.new(0.5, Color3.fromRGB(90, 255, 140)),
			ColorSequenceKeypoint.new(0.75, Color3.fromRGB(90, 160, 255)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(220, 110, 255)),
		})
		emitter.Size = NumberSequence.new(0.5)
		emitter.Speed = NumberRange.new(5, 9)
		emitter.Lifetime = NumberRange.new(4, 6)
		emitter.Rate = 120
		emitter.SpreadAngle = Vector2.new(40, 40)
		emitter.Enabled = true
		tweenColor({ TintColor = Color3.fromRGB(255, 235, 255), Brightness = 0.05, Saturation = 0.4 })
	elseif name == "AuroraStorm" then
		emitter.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(90, 255, 200)),
			ColorSequenceKeypoint.new(0.5, Color3.fromRGB(120, 160, 255)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(210, 120, 255)),
		})
		emitter.Size = NumberSequence.new(0.6)
		emitter.Speed = NumberRange.new(3, 6)
		emitter.Lifetime = NumberRange.new(5, 7)
		emitter.Rate = 150
		emitter.SpreadAngle = Vector2.new(60, 60)
		emitter.Enabled = true
		tweenColor({ TintColor = Color3.fromRGB(200, 255, 235), Brightness = 0.05, Saturation = 0.3 })
	else
		emitter.Enabled = false
		tweenColor({ TintColor = Color3.fromRGB(255, 255, 255), Brightness = 0, Saturation = 0 })
	end
end

-- Lightning flashes during thunderstorms.
task.spawn(function()
	while true do
		task.wait(math.random(30, 70) / 10)
		if currentWeather == "Thunderstorm" then
			local before = colorCorrection.Brightness
			colorCorrection.Brightness = 0.6
			task.wait(0.08)
			colorCorrection.Brightness = before
		end
	end
end)

-- Tutorial beam -------------------------------------------------------------

local tutorialStep = 0
local plotIndex = nil
local beam: Beam? = nil
local targetAttachment: Attachment? = nil

local function clearBeam()
	if beam then
		beam:Destroy()
		beam = nil
	end
	if targetAttachment then
		targetAttachment:Destroy()
		targetAttachment = nil
	end
end

local function findTutorialTarget(): BasePart?
	if tutorialStep == 1 then
		for _, model in CollectionService:GetTagged("WildCloud") do
			if model:GetAttribute("TutorialFor") == player.UserId and model:IsA("Model") then
				return model.PrimaryPart
			end
		end
	elseif tutorialStep == 2 then
		for _, tank in CollectionService:GetTagged("DrizzleTank") do
			if tank:GetAttribute("Plot") == plotIndex and tank:IsA("BasePart") then
				return tank
			end
		end
	end
	return nil
end

local function updateBeam()
	local target = findTutorialTarget()
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not target or not root then
		clearBeam()
		return
	end
	if beam and targetAttachment and targetAttachment.Parent == target and beam.Parent == root then
		return
	end
	clearBeam()
	local rootAttachment = root:FindFirstChild("TutorialAttachment") or Instance.new("Attachment")
	rootAttachment.Name = "TutorialAttachment"
	rootAttachment.Parent = root
	targetAttachment = Instance.new("Attachment")
	targetAttachment.Parent = target
	local newBeam = Instance.new("Beam")
	newBeam.Attachment0 = rootAttachment
	newBeam.Attachment1 = targetAttachment
	newBeam.Width0 = 0.6
	newBeam.Width1 = 0.6
	newBeam.FaceCamera = true
	newBeam.LightEmission = 1
	newBeam.Color = ColorSequence.new(Color3.fromRGB(255, 230, 90))
	newBeam.Transparency = NumberSequence.new(0.2)
	newBeam.Parent = root
	beam = newBeam
end

-- A burst of sparkles and confetti around the player, for rewards.
function Effects.celebrate()
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root then
		return
	end
	local burst = Instance.new("ParticleEmitter")
	burst.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	burst.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 220, 90)),
		ColorSequenceKeypoint.new(0.5, Color3.fromRGB(255, 130, 190)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(120, 200, 255)),
	})
	burst.LightEmission = 1
	burst.Size = NumberSequence.new(0.8, 0)
	burst.Lifetime = NumberRange.new(0.8, 1.4)
	burst.Speed = NumberRange.new(12, 22)
	burst.SpreadAngle = Vector2.new(180, 180)
	burst.Acceleration = Vector3.new(0, -20, 0)
	burst.Enabled = false
	burst.Parent = root
	burst:Emit(60)
	task.delay(2, function()
		burst:Destroy()
	end)
end

function Effects.setTutorial(step: number, myPlotIndex: number?)
	tutorialStep = step
	plotIndex = myPlotIndex
end

-- Start ---------------------------------------------------------------------

function Effects.init()
	for _, model in CollectionService:GetTagged("CloudVisual") do
		track(model)
	end
	CollectionService:GetInstanceAddedSignal("CloudVisual"):Connect(track)
	CollectionService:GetInstanceRemovedSignal("CloudVisual"):Connect(function(model)
		bobbing[model] = nil
	end)

	local beamTimer = 0
	RunService.RenderStepped:Connect(function(dt)
		local t = os.clock()

		for model, info in bobbing do
			if model.Parent then
				local y = math.sin(t * 2 + info.phase) * 0.5
				local sway = math.sin(t * 0.8 + info.phase) * 0.15
				model:PivotTo(info.base * CFrame.new(0, y, 0) * CFrame.Angles(0, sway, 0))
			else
				bobbing[model] = nil
			end
		end

		for i, part in CollectionService:GetTagged("RainbowPart") do
			if part:IsA("BasePart") then
				part.Color = Color3.fromHSV((t * 0.25 + i * 0.07) % 1, 0.45, 1)
			end
		end

		local camera = Workspace.CurrentCamera
		if camera then
			emitterPart.CFrame = CFrame.new(camera.CFrame.Position + Vector3.new(0, 30, 0))
		end

		beamTimer += dt
		if beamTimer > 0.25 then
			beamTimer = 0
			updateBeam()
		end
	end)
end

return Effects
