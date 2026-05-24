--!nonstrict
--[[
	ObbyService.luau
	Procedurally builds the obby course inside Workspace.Obby. Each entry in
	Config.Stages becomes a stage: a checkpoint platform, a sequence of
	obstacle segments based on the stage's obstacle tags, then a path to the
	next stage. The final stage gets a Finish part instead of a checkpoint.

	All parts are parented under Workspace.Obby. Special parts are tagged with
	attributes so CheckpointService can wire them up:
		StageNumber  (number)  – set on checkpoints and the start spawn
		IsCheckpoint (bool)
		IsKill       (bool)    – any part touch = instant death
		IsFinish     (bool)    – completes a Win
]]

local Workspace = game:GetService("Workspace")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))

local ObbyService = {}

local CheckpointService -- injected on Start
local obbyFolder: Folder
local stageRoots: { [number]: Folder } = {}

------------------------------------------------------------
-- Helpers
------------------------------------------------------------

local function makePart(name: string, parent: Instance, props: { [string]: any }?): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.Material = Enum.Material.SmoothPlastic
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Size = Config.Obby.PlatformSize
	part.Color = Config.Obby.PathColor
	if props then
		for k, v in pairs(props) do
			(part :: any)[k] = v
		end
	end
	part.Parent = parent
	return part
end

local function tagKill(part: BasePart)
	part:SetAttribute("IsKill", true)
end

------------------------------------------------------------
-- Obstacle builders
-- Each builder receives (stageFolder, startCFrame, stageIndex) and returns
-- the CFrame at the *end* of the segment (where the next builder should
-- continue from).
------------------------------------------------------------

local Obstacles = {}

local STEP = 12 -- standard forward distance between platform centers

function Obstacles.Path(folder: Folder, fromCF: CFrame, _stage: number): CFrame
	local cf = fromCF
	for i = 1, 5 do
		cf = cf * CFrame.new(0, 0, -STEP)
		local p = makePart("Path", folder, { CFrame = cf })
		p.Color = Config.Obby.PathColor
	end
	return cf
end

function Obstacles.MovingPlatforms(folder: Folder, fromCF: CFrame, _stage: number): CFrame
	local cf = fromCF
	for i = 1, 3 do
		cf = cf * CFrame.new(0, 0, -STEP)
		local p = makePart("MovingPlatform", folder, {
			CFrame = cf,
			Color = Color3.fromRGB(160, 90, 200),
			Material = Enum.Material.Neon,
		})
		-- Side-to-side tween.
		local startCF = p.CFrame
		local endCF = startCF * CFrame.new(8, 0, 0)
		local goal = { CFrame = endCF }
		local info = TweenService:Create(p, TweenInfo.new(
			2,
			Enum.EasingStyle.Sine,
			Enum.EasingDirection.InOut,
			-1, true, 0
		), goal)
		info:Play()
	end
	return cf
end

function Obstacles.DisappearingPath(folder: Folder, fromCF: CFrame, _stage: number): CFrame
	local cf = fromCF
	for i = 1, 6 do
		cf = cf * CFrame.new(0, 0, -STEP * 0.75)
		local p = makePart("DisappearingTile", folder, {
			CFrame = cf,
			Size = Vector3.new(6, 1, 6),
			Color = Color3.fromRGB(240, 180, 60),
			Material = Enum.Material.Neon,
		})
		-- When stepped on, tile fades, becomes intangible, then comes back.
		local debounce = false
		p.Touched:Connect(function(other)
			if debounce then return end
			local hum = other.Parent and other.Parent:FindFirstChildOfClass("Humanoid")
			if not hum then return end
			debounce = true
			task.delay(0.5, function()
				p.Transparency = 1
				p.CanCollide = false
			end)
			task.delay(3, function()
				p.Transparency = 0
				p.CanCollide = true
				debounce = false
			end)
		end)
	end
	return cf
end

function Obstacles.SpeedPads(folder: Folder, fromCF: CFrame, _stage: number): CFrame
	local cf = fromCF
	for i = 1, 4 do
		cf = cf * CFrame.new(0, 0, -STEP)
		local p = makePart("Path", folder, { CFrame = cf })
		if i == 1 or i == 3 then
			p.Color = Config.Obby.SpeedPadColor
			p.Material = Enum.Material.Neon
			p.Name = "SpeedPad"
			local cooldown: { [Instance]: number } = {}
			p.Touched:Connect(function(other)
				local char = other and other.Parent
				if not char then return end
				local hum = char:FindFirstChildOfClass("Humanoid")
				if not hum then return end
				local now = os.clock()
				if cooldown[char] and now - cooldown[char] < 1 then return end
				cooldown[char] = now
				local oldSpeed = hum.WalkSpeed
				hum.WalkSpeed = oldSpeed * 2
				task.delay(2, function()
					if hum.Parent then
						hum.WalkSpeed = oldSpeed
					end
				end)
			end)
		end
	end
	return cf
end

function Obstacles.JumpPads(folder: Folder, fromCF: CFrame, _stage: number): CFrame
	local cf = fromCF
	-- Two big gaps with jump pads between them.
	for i = 1, 3 do
		cf = cf * CFrame.new(0, 0, -STEP * 1.4)
		local p = makePart("JumpPad", folder, {
			CFrame = cf,
			Color = Config.Obby.JumpPadColor,
			Material = Enum.Material.Neon,
			Size = Vector3.new(6, 1, 6),
		})
		local cooldown: { [Instance]: number } = {}
		p.Touched:Connect(function(other)
			local char = other and other.Parent
			if not char then return end
			local hum = char:FindFirstChildOfClass("Humanoid")
			local root = char:FindFirstChild("HumanoidRootPart")
			if not hum or not root then return end
			local now = os.clock()
			if cooldown[char] and now - cooldown[char] < 0.4 then return end
			cooldown[char] = now
			root.AssemblyLinearVelocity = Vector3.new(root.AssemblyLinearVelocity.X, 110, root.AssemblyLinearVelocity.Z)
		end)
	end
	-- And one final regular platform to land on safely.
	cf = cf * CFrame.new(0, 0, -STEP)
	makePart("Path", folder, { CFrame = cf })
	return cf
end

function Obstacles.Lasers(folder: Folder, fromCF: CFrame, _stage: number): CFrame
	local cf = fromCF
	for i = 1, 4 do
		cf = cf * CFrame.new(0, 0, -STEP)
		makePart("Path", folder, { CFrame = cf })

		-- Pulsing laser stripe above the path.
		local laser = makePart("Laser", folder, {
			CFrame = cf * CFrame.new(0, 3, 0),
			Size = Vector3.new(Config.Obby.PlatformSize.X, 0.4, 1),
			Color = Config.Obby.LaserColor,
			Material = Enum.Material.Neon,
			Transparency = 0.2,
			CanCollide = false,
		})
		tagKill(laser)

		-- Pulse on/off so the player can time their jump.
		task.spawn(function()
			local on = true
			local period = 1.4 + (i * 0.1)
			while laser.Parent do
				task.wait(period)
				on = not on
				if on then
					laser.Transparency = 0.2
					laser.CanTouch = true
				else
					laser.Transparency = 0.85
					laser.CanTouch = false
				end
			end
		end)

		CheckpointService.RegisterKillPart(laser)
	end
	return cf
end

function Obstacles.Spinners(folder: Folder, fromCF: CFrame, _stage: number): CFrame
	local cf = fromCF
	for i = 1, 2 do
		cf = cf * CFrame.new(0, 0, -STEP * 2)
		-- Floor under the spinner.
		makePart("Path", folder, { CFrame = cf, Size = Vector3.new(14, 1, 14) })

		-- The spinning arm.
		local arm = makePart("SpinnerArm", folder, {
			CFrame = cf * CFrame.new(0, 3, 0),
			Size = Vector3.new(20, 1.5, 1.5),
			Color = Color3.fromRGB(255, 90, 40),
			Material = Enum.Material.Neon,
			Anchored = false,
		})
		tagKill(arm)
		CheckpointService.RegisterKillPart(arm)

		-- Pin to the floor with a hinge constraint so it rotates.
		local pivot = Instance.new("Part")
		pivot.Size = Vector3.new(1, 1, 1)
		pivot.Anchored = true
		pivot.CanCollide = false
		pivot.Transparency = 1
		pivot.CFrame = arm.CFrame
		pivot.Parent = folder

		local a0 = Instance.new("Attachment", pivot)
		local a1 = Instance.new("Attachment", arm)
		local hinge = Instance.new("HingeConstraint")
		hinge.Attachment0 = a0
		hinge.Attachment1 = a1
		hinge.ActuatorType = Enum.ActuatorType.Motor
		hinge.MotorMaxTorque = math.huge
		hinge.MotorMaxAngularAcceleration = math.huge
		hinge.AngularVelocity = (i % 2 == 0) and 2 or -2
		hinge.Parent = arm
	end
	return cf
end

function Obstacles.KillTiles(folder: Folder, fromCF: CFrame, _stage: number): CFrame
	local cf = fromCF
	-- Alternating safe / kill tiles. Player must hop the safe ones.
	for i = 1, 8 do
		cf = cf * CFrame.new(0, 0, -STEP * 0.8)
		local isKill = (i % 2 == 0)
		local p = makePart(isKill and "KillTile" or "SafeTile", folder, {
			CFrame = cf,
			Size = Vector3.new(8, 1, 6),
			Color = isKill and Config.Obby.KillColor or Config.Obby.PathColor,
			Material = isKill and Enum.Material.Neon or Enum.Material.SmoothPlastic,
		})
		if isKill then
			tagKill(p)
			CheckpointService.RegisterKillPart(p)
		end
	end
	return cf
end

------------------------------------------------------------
-- Building
------------------------------------------------------------

local function buildCheckpoint(folder: Folder, cf: CFrame, stage: number, isFinish: boolean?): BasePart
	local part = makePart(
		isFinish and "Finish" or ("Checkpoint" .. stage),
		folder,
		{
			CFrame = cf,
			Size = Vector3.new(12, 1, 12),
			Color = isFinish and Config.Obby.FinishColor or Config.Obby.CheckpointColor,
			Material = Enum.Material.Neon,
		}
	)
	part:SetAttribute("StageNumber", stage)
	if isFinish then
		part:SetAttribute("IsFinish", true)
		CheckpointService.RegisterFinish(part)
	else
		part:SetAttribute("IsCheckpoint", true)
		CheckpointService.RegisterCheckpoint(part)
	end

	-- Floating label
	local sign = Instance.new("Part")
	sign.Anchored = true
	sign.CanCollide = false
	sign.Transparency = 1
	sign.Size = Vector3.new(4, 1, 1)
	sign.CFrame = part.CFrame * CFrame.new(0, 6, 0)
	sign.Parent = folder

	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromScale(8, 2)
	gui.AlwaysOnTop = true
	gui.LightInfluence = 0
	gui.Parent = sign

	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Text = isFinish and "FINISH" or ("Stage " .. stage)
	label.TextScaled = true
	label.Font = Enum.Font.GothamBold
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextStrokeTransparency = 0
	label.Parent = gui

	return part
end

local function buildBaseplate()
	local plate = Instance.new("Part")
	plate.Name = "Baseplate"
	plate.Anchored = true
	plate.Size = Config.Obby.BaseplateSize
	plate.Position = Vector3.new(0, -5, -200)
	plate.Color = Color3.fromRGB(60, 90, 60)
	plate.Material = Enum.Material.Grass
	plate.TopSurface = Enum.SurfaceType.Smooth
	plate.Parent = obbyFolder
end

local function buildSpawnLocation(cf: CFrame)
	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "ObbySpawn"
	spawn.Anchored = true
	spawn.Size = Vector3.new(12, 1, 12)
	spawn.CFrame = cf
	spawn.Color = Config.Obby.CheckpointColor
	spawn.Material = Enum.Material.Neon
	spawn.Neutral = true
	spawn.AllowTeamChangeOnTouch = false
	spawn:SetAttribute("StageNumber", 1)
	spawn:SetAttribute("IsCheckpoint", true)
	spawn.Parent = obbyFolder
	CheckpointService.RegisterCheckpoint(spawn)
end

function ObbyService.Build()
	-- Clear any previous Obby contents (e.g. on Rojo hot-reload).
	obbyFolder:ClearAllChildren()
	stageRoots = {}

	buildBaseplate()

	local cursor = CFrame.new(Config.Obby.Origin)
	-- Spawn / Stage 1 checkpoint
	buildSpawnLocation(cursor)

	for stageIndex, stageDef in ipairs(Config.Stages) do
		local stageFolder = Instance.new("Folder")
		stageFolder.Name = "Stage_" .. stageIndex .. "_" .. stageDef.name:gsub(" ", "_")
		stageFolder.Parent = obbyFolder
		stageRoots[stageIndex] = stageFolder

		-- Move forward a bit between stages.
		cursor = cursor * CFrame.new(0, 0, -STEP)

		for _, obstacleName in ipairs(stageDef.obstacles) do
			local builder = Obstacles[obstacleName]
			if builder then
				cursor = builder(stageFolder, cursor, stageIndex)
			else
				warn("[ObbyService] Unknown obstacle:", obstacleName)
			end
		end

		-- End-of-stage checkpoint (or finish on the last stage).
		cursor = cursor * CFrame.new(0, 0, -STEP)
		local isFinalStage = (stageIndex == #Config.Stages)
		buildCheckpoint(stageFolder, cursor, stageIndex + 1, isFinalStage)
	end
end

function ObbyService.Start(deps)
	CheckpointService = deps.CheckpointService
	obbyFolder = Workspace:FindFirstChild("Obby")
	if not obbyFolder then
		obbyFolder = Instance.new("Folder")
		obbyFolder.Name = "Obby"
		obbyFolder.Parent = Workspace
	end
	ObbyService.Build()
end

return ObbyService
