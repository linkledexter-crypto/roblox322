--!strict
-- Procedurally builds the obby in Workspace.Obby. Each stage section
-- consists of a checkpoint pad followed by gameplay elements determined
-- by the stage `kind` field in Config.Stages, ending with the next
-- checkpoint (or the finish pad after the last stage).

local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Players = game:GetService("Players")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))

local ObbyService = {}
ObbyService.__index = ObbyService

ObbyService._checkpointService = nil
ObbyService._obbyFolder = nil :: Folder?
ObbyService._stageCount = 0

local PLATFORM_WIDTH = 12
local PLATFORM_THICKNESS = 1
local BASE_Y = 0

local STAGE_COLORS = {
	Color3.fromRGB(86, 173, 222),
	Color3.fromRGB(120, 200, 100),
	Color3.fromRGB(255, 180, 80),
	Color3.fromRGB(230, 120, 220),
	Color3.fromRGB(255, 110, 110),
	Color3.fromRGB(120, 220, 220),
	Color3.fromRGB(200, 200, 100),
	Color3.fromRGB(180, 130, 230),
}

local function newPart(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?): BasePart
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local function makeCheckpoint(parent: Instance, stageIndex: number, cf: CFrame): BasePart
	local part = newPart(
		parent,
		"Checkpoint_" .. stageIndex,
		Vector3.new(PLATFORM_WIDTH, PLATFORM_THICKNESS, PLATFORM_WIDTH),
		cf,
		Color3.fromRGB(255, 215, 0),
		Enum.Material.Neon
	)

	-- Visual flag
	local flag = Instance.new("Part")
	flag.Name = "Flag"
	flag.Anchored = true
	flag.CanCollide = false
	flag.Size = Vector3.new(0.4, 8, 0.4)
	flag.Color = Color3.fromRGB(70, 70, 70)
	flag.Material = Enum.Material.Metal
	flag.CFrame = cf * CFrame.new(0, 4, 0)
	flag.Parent = part

	local banner = Instance.new("Part")
	banner.Name = "Banner"
	banner.Anchored = true
	banner.CanCollide = false
	banner.Size = Vector3.new(3, 2, 0.1)
	banner.Color = Color3.fromRGB(255, 60, 60)
	banner.Material = Enum.Material.Neon
	banner.CFrame = cf * CFrame.new(1.5, 6.5, 0)
	banner.Parent = part

	local bb = Instance.new("BillboardGui")
	bb.Name = "Label"
	bb.Adornee = banner
	bb.Size = UDim2.fromOffset(150, 40)
	bb.StudsOffset = Vector3.new(0, 2, 0)
	bb.AlwaysOnTop = true
	bb.Parent = banner
	local tl = Instance.new("TextLabel")
	tl.BackgroundTransparency = 1
	tl.Size = UDim2.fromScale(1, 1)
	tl.Font = Enum.Font.GothamBold
	tl.TextScaled = true
	tl.TextColor3 = Color3.fromRGB(255, 255, 255)
	tl.TextStrokeTransparency = 0.4
	tl.Text = "Stage " .. stageIndex
	tl.Parent = bb

	return part
end

local function makeFinish(parent: Instance, stageIndex: number, cf: CFrame): BasePart
	local part = newPart(
		parent,
		"Finish",
		Vector3.new(PLATFORM_WIDTH * 1.5, PLATFORM_THICKNESS, PLATFORM_WIDTH * 1.5),
		cf,
		Color3.fromRGB(120, 255, 120),
		Enum.Material.Neon
	)
	local bb = Instance.new("BillboardGui")
	bb.Adornee = part
	bb.Size = UDim2.fromOffset(220, 60)
	bb.StudsOffset = Vector3.new(0, 6, 0)
	bb.AlwaysOnTop = true
	bb.Parent = part
	local tl = Instance.new("TextLabel")
	tl.BackgroundTransparency = 1
	tl.Size = UDim2.fromScale(1, 1)
	tl.Font = Enum.Font.GothamBlack
	tl.TextScaled = true
	tl.TextColor3 = Color3.fromRGB(255, 255, 255)
	tl.TextStrokeTransparency = 0.2
	tl.Text = "FINISH!"
	tl.Parent = bb
	return part
end

local function tagKillPart(part: BasePart)
	part:SetAttribute("KillPart", true)
	part.Touched:Connect(function(hit)
		local character = hit and hit.Parent
		if not character then return end
		local humanoid = character:FindFirstChildOfClass("Humanoid")
		if humanoid and humanoid.Health > 0 then
			humanoid.Health = 0
		end
	end)
end

-- =========================================================================
-- Stage builders. Each returns the +X length consumed.
-- baseCF = CFrame of the previous checkpoint top-center.
-- =========================================================================

local function buildBasic(folder: Folder, baseCF: CFrame, color: Color3): number
	local len = Config.StageLength
	local step = 12
	local x = step
	while x < len do
		local cf = baseCF * CFrame.new(x, 0, math.random(-3, 3))
		newPart(folder, "BasicPlatform", Vector3.new(6, PLATFORM_THICKNESS, 6), cf, color)
		x += step
	end
	return len
end

local function buildLasers(folder: Folder, baseCF: CFrame, color: Color3): number
	local len = Config.StageLength
	-- Continuous path with periodic deadly laser bars.
	local pathPart = newPart(
		folder,
		"LaserPath",
		Vector3.new(len, PLATFORM_THICKNESS, 6),
		baseCF * CFrame.new(len / 2, 0, 0),
		color
	)
	pathPart.Name = "LaserPath"

	for i = 1, 4 do
		local x = (len / 5) * i
		local laser = newPart(
			folder,
			"Laser",
			Vector3.new(0.6, 2, 8),
			baseCF * CFrame.new(x, 1.3, 0),
			Color3.fromRGB(255, 60, 60),
			Enum.Material.Neon
		)
		laser.Transparency = 0.2
		tagKillPart(laser)
	end
	return len
end

local function buildMoving(folder: Folder, baseCF: CFrame, color: Color3): number
	local len = Config.StageLength
	local platformCount = 4
	local spacing = len / (platformCount + 1)

	for i = 1, platformCount do
		local x = spacing * i
		local cf = baseCF * CFrame.new(x, 0, 0)
		local part = newPart(folder, "MovingPlatform", Vector3.new(6, PLATFORM_THICKNESS, 6), cf, color)

		local startZ = -8
		local endZ = 8
		part.CFrame = cf * CFrame.new(0, 0, startZ)

		task.spawn(function()
			local time = 3 + (i % 2)
			while part.Parent do
				local tween = TweenService:Create(
					part,
					TweenInfo.new(time, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut),
					{ CFrame = cf * CFrame.new(0, 0, endZ) }
				)
				tween:Play()
				tween.Completed:Wait()
				if not part.Parent then return end
				local tween2 = TweenService:Create(
					part,
					TweenInfo.new(time, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut),
					{ CFrame = cf * CFrame.new(0, 0, startZ) }
				)
				tween2:Play()
				tween2.Completed:Wait()
			end
		end)
	end
	return len
end

local function buildVanishing(folder: Folder, baseCF: CFrame, color: Color3): number
	local len = Config.StageLength
	local step = 8
	local x = step
	while x < len do
		local cf = baseCF * CFrame.new(x, 0, 0)
		local part = newPart(folder, "VanishingPlatform", Vector3.new(5, PLATFORM_THICKNESS, 5), cf, color)
		local originalColor = part.Color
		local debounce = false
		part.Touched:Connect(function(hit)
			if debounce then return end
			local character = hit and hit.Parent
			if not character or not character:FindFirstChildOfClass("Humanoid") then return end
			debounce = true
			-- flash warning
			task.spawn(function()
				for i = 1, 6 do
					if not part.Parent then return end
					part.Transparency = (i % 2 == 0) and 0.6 or 0
					task.wait(0.1)
				end
				if not part.Parent then return end
				part.CanCollide = false
				part.Transparency = 1
				task.wait(2)
				if not part.Parent then return end
				part.CanCollide = true
				part.Transparency = 0
				part.Color = originalColor
				debounce = false
			end)
		end)
		x += step
	end
	return len
end

local function buildSpinners(folder: Folder, baseCF: CFrame, color: Color3): number
	local len = Config.StageLength
	-- continuous path
	newPart(
		folder,
		"SpinnerPath",
		Vector3.new(len, PLATFORM_THICKNESS, 8),
		baseCF * CFrame.new(len / 2, 0, 0),
		color
	)
	local spinnerCount = 3
	local spacing = len / (spinnerCount + 1)
	for i = 1, spinnerCount do
		local x = spacing * i
		local pivot = newPart(
			folder,
			"SpinnerPivot",
			Vector3.new(0.5, 4, 0.5),
			baseCF * CFrame.new(x, 2, 0),
			Color3.fromRGB(100, 100, 100),
			Enum.Material.Metal
		)
		pivot.CanCollide = false

		local beam = Instance.new("Part")
		beam.Name = "SpinnerBeam"
		beam.Size = Vector3.new(12, 0.6, 0.6)
		beam.Anchored = true
		beam.Color = Color3.fromRGB(255, 80, 80)
		beam.Material = Enum.Material.Neon
		beam.TopSurface = Enum.SurfaceType.Smooth
		beam.BottomSurface = Enum.SurfaceType.Smooth
		beam.CFrame = pivot.CFrame
		beam.Parent = folder
		tagKillPart(beam)

		local speed = (i % 2 == 0) and -2 or 2
		task.spawn(function()
			local t = 0
			while beam.Parent do
				t += task.wait() * speed
				beam.CFrame = pivot.CFrame * CFrame.Angles(0, t, 0)
			end
		end)
	end
	return len
end

local function buildSpeedpads(folder: Folder, baseCF: CFrame, color: Color3): number
	local len = Config.StageLength
	newPart(folder, "SpeedRunPath", Vector3.new(len, PLATFORM_THICKNESS, 6), baseCF * CFrame.new(len / 2, 0, 0), color)
	for i = 1, 4 do
		local x = (len / 5) * i
		local pad = newPart(
			folder,
			"SpeedPad",
			Vector3.new(6, 0.4, 6),
			baseCF * CFrame.new(x, 0.4, 0),
			Color3.fromRGB(60, 220, 255),
			Enum.Material.Neon
		)
		pad:SetAttribute("SpeedPad", true)
		local debounce: { [Humanoid]: number } = {}
		pad.Touched:Connect(function(hit)
			local character = hit.Parent
			if not character then return end
			local humanoid = character:FindFirstChildOfClass("Humanoid")
			if not humanoid then return end
			local now = os.clock()
			if debounce[humanoid] and now - debounce[humanoid] < 4 then return end
			debounce[humanoid] = now
			local original = humanoid.WalkSpeed
			humanoid.WalkSpeed = original + 24
			task.delay(3, function()
				if humanoid and humanoid.Parent then
					humanoid.WalkSpeed = math.max(original, Config.Defaults.WalkSpeed)
				end
			end)
		end)
	end
	return len
end

local function buildJumppads(folder: Folder, baseCF: CFrame, color: Color3): number
	local len = Config.StageLength
	-- gaps between landing platforms; jump pads at start of each gap
	local sections = 4
	local sectionLen = len / sections
	for i = 0, sections do
		local x = i * sectionLen
		local platform = newPart(folder, "LandingPlatform", Vector3.new(6, PLATFORM_THICKNESS, 6), baseCF * CFrame.new(x, 0, 0), color)
		if i < sections then
			local pad = newPart(
				folder,
				"JumpPad",
				Vector3.new(4, 0.6, 4),
				baseCF * CFrame.new(x, 0.4, 0),
				Color3.fromRGB(255, 200, 60),
				Enum.Material.Neon
			)
			local debounce: { [Humanoid]: number } = {}
			pad.Touched:Connect(function(hit)
				local character = hit.Parent
				if not character then return end
				local humanoid = character:FindFirstChildOfClass("Humanoid")
				local hrp = character:FindFirstChild("HumanoidRootPart")
				if not humanoid or not hrp or not hrp:IsA("BasePart") then return end
				local now = os.clock()
				if debounce[humanoid] and now - debounce[humanoid] < 0.5 then return end
				debounce[humanoid] = now
				hrp.AssemblyLinearVelocity = Vector3.new(hrp.AssemblyLinearVelocity.X, 110, hrp.AssemblyLinearVelocity.Z)
			end)
		end
	end
	return len
end

local function buildKillFloor(folder: Folder, baseCF: CFrame, color: Color3): number
	local len = Config.StageLength
	-- Wide deadly floor with a narrow safe path zig-zagging across it.
	local floor = newPart(
		folder,
		"KillFloor",
		Vector3.new(len, PLATFORM_THICKNESS, 24),
		baseCF * CFrame.new(len / 2, -0.6, 0),
		Color3.fromRGB(220, 40, 40),
		Enum.Material.Neon
	)
	floor.Transparency = 0.15
	tagKillPart(floor)

	local segments = 6
	local segLen = len / segments
	for i = 1, segments do
		local x = (i - 0.5) * segLen
		local z = ((i % 2 == 0) and 6 or -6)
		newPart(folder, "SafeTile", Vector3.new(segLen + 1, PLATFORM_THICKNESS, 4), baseCF * CFrame.new(x, 0, z), color)
	end
	return len
end

local BUILDERS = {
	basic = buildBasic,
	lasers = buildLasers,
	moving = buildMoving,
	vanishing = buildVanishing,
	spinners = buildSpinners,
	speedpads = buildSpeedpads,
	jumppads = buildJumppads,
	killfloor = buildKillFloor,
}

function ObbyService:Build()
	-- Ensure a baseplate exists so the obby has somewhere to anchor to and
	-- players don't fall into the void between checkpoints.
	if not Workspace:FindFirstChild("Baseplate") then
		local plate = Instance.new("Part")
		plate.Name = "Baseplate"
		plate.Anchored = true
		plate.Size = Vector3.new(2048, 1, 2048)
		plate.Position = Vector3.new(Config.StageLength * #Config.Stages / 2, -10, 0)
		plate.Color = Color3.fromRGB(70, 82, 90)
		plate.Material = Enum.Material.Slate
		plate.TopSurface = Enum.SurfaceType.Smooth
		plate.BottomSurface = Enum.SurfaceType.Smooth
		plate.Parent = Workspace
	end

	-- Wipe any pre-existing children in Workspace.Obby
	local obbyFolder = Workspace:FindFirstChild("Obby")
	if not obbyFolder then
		obbyFolder = Instance.new("Folder")
		obbyFolder.Name = "Obby"
		obbyFolder.Parent = Workspace
	end
	for _, child in ipairs(obbyFolder:GetChildren()) do
		child:Destroy()
	end
	self._obbyFolder = obbyFolder

	local startX = 0
	local y = BASE_Y + Config.SpawnHeight
	local z = 0

	-- Initial spawn checkpoint (stage 1)
	local cf = CFrame.new(startX, y, z)
	local cp1 = makeCheckpoint(obbyFolder, 1, cf)
	self._checkpointService:RegisterCheckpoint(1, cp1)

	local cursorX = startX
	for i, stage in ipairs(Config.Stages) do
		local color = STAGE_COLORS[((i - 1) % #STAGE_COLORS) + 1]
		local builder = BUILDERS[stage.kind]
		if not builder then
			warn(("Unknown stage kind '%s' in Config.Stages[%d]"):format(tostring(stage.kind), i))
			builder = buildBasic
		end

		-- base CF at top-of-current-checkpoint
		local baseCF = CFrame.new(cursorX, y, z)
		local len = builder(obbyFolder, baseCF, color)

		-- next checkpoint position
		cursorX += len + 12
		local nextCF = CFrame.new(cursorX, y, z)

		if i == #Config.Stages then
			local fin = makeFinish(obbyFolder, i + 1, nextCF)
			self._checkpointService:RegisterCheckpoint(i + 1, fin)
		else
			local cp = makeCheckpoint(obbyFolder, i + 1, nextCF)
			self._checkpointService:RegisterCheckpoint(i + 1, cp)
		end
	end

	self._stageCount = #Config.Stages
end

function ObbyService:Init(checkpointService)
	self._checkpointService = checkpointService
	self:Build()
end

return ObbyService
