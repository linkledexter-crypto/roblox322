--!nonstrict
--[[
	CheckpointService.luau
	Wires checkpoint parts to player progress. Responsibilities:
	  - On checkpoint touch, advance the player's Stage and grant coin rewards.
	  - On player spawn/respawn, teleport them to their current checkpoint.
	  - Kill the player when they touch a "Kill" tagged part or fall in the void.
	  - On the final stage's finish part, increment Wins and grant a bonus.

	ObbyService is responsible for creating the parts and tagging them via
	attributes ("StageNumber", "IsCheckpoint", "IsKill", "IsFinish"). This
	module only listens.
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Remotes = require(Shared:WaitForChild("Remotes"))

local CheckpointService = {}

local PlayerDataService -- injected by Main on Start

-- checkpoint parts indexed by stage number for fast respawn lookup
local checkpointsByStage: { [number]: BasePart } = {}
-- per-player rate limit on stage triggers (so a Touched spam can't double-grant)
local lastStageGrant: { [Player]: number } = {}

local function getCharacterPlayer(part: BasePart): Player?
	local model = part:FindFirstAncestorOfClass("Model")
	if not model then return nil end
	return Players:GetPlayerFromCharacter(model)
end

local function teleportToCheckpoint(player: Player, stage: number)
	local cp = checkpointsByStage[stage]
	if not cp then
		-- Fall back to stage 1 if requested checkpoint doesn't exist yet.
		cp = checkpointsByStage[1]
	end
	if not cp then return end
	local char = player.Character
	if not char then return end
	local root = char:FindFirstChild("HumanoidRootPart")
	if not root then return end
	root.CFrame = cp.CFrame + Vector3.new(0, 4, 0)
end

local function killPlayer(player: Player, reason: string?)
	local char = player.Character
	if not char then return end
	local hum = char:FindFirstChildOfClass("Humanoid")
	if hum and hum.Health > 0 then
		hum.Health = 0
	end
end

------------------------------------------------------------
-- Touched handlers
------------------------------------------------------------

local function onCheckpointTouched(checkpoint: BasePart, other: BasePart)
	local player = getCharacterPlayer(other)
	if not player then return end
	local stage = checkpoint:GetAttribute("StageNumber")
	if type(stage) ~= "number" then return end

	local now = os.clock()
	local last = lastStageGrant[player]
	if last and (now - last) < 0.25 then return end
	lastStageGrant[player] = now

	local d = PlayerDataService.Get(player)
	if not d then return end
	if stage <= d.Stage then return end -- already past this checkpoint

	PlayerDataService.SetStage(player, stage)
	local granted = PlayerDataService.AddCoins(player, Config.Rewards.CoinsPerStage)
	Remotes.CheckpointReached:FireClient(player, stage, granted)
	Remotes.StageCompleted:FireClient(player, stage - 1)
end

local function onKillTouched(_part: BasePart, other: BasePart)
	local player = getCharacterPlayer(other)
	if player then
		killPlayer(player, "KillPart")
	end
end

local function onFinishTouched(_part: BasePart, other: BasePart)
	local player = getCharacterPlayer(other)
	if not player then return end
	local now = os.clock()
	local last = lastStageGrant[player]
	if last and (now - last) < 1 then return end
	lastStageGrant[player] = now

	local granted = PlayerDataService.AddCoins(player, Config.Rewards.FinishBonusCoins)
	PlayerDataService.AddWin(player)
	Remotes.FinishReached:FireClient(player, granted)

	task.delay(0.5, function()
		if player.Parent then
			teleportToCheckpoint(player, 1)
		end
	end)
end

------------------------------------------------------------
-- Registration helpers (called from ObbyService)
------------------------------------------------------------

function CheckpointService.RegisterCheckpoint(part: BasePart)
	local stage = part:GetAttribute("StageNumber")
	if type(stage) ~= "number" then return end
	checkpointsByStage[stage] = part
	part.Touched:Connect(function(other)
		onCheckpointTouched(part, other)
	end)
end

function CheckpointService.RegisterKillPart(part: BasePart)
	part.Touched:Connect(function(other)
		onKillTouched(part, other)
	end)
end

function CheckpointService.RegisterFinish(part: BasePart)
	part.Touched:Connect(function(other)
		onFinishTouched(part, other)
	end)
end

------------------------------------------------------------
-- Public spawn helpers
------------------------------------------------------------

function CheckpointService.GetCheckpoint(stage: number): BasePart?
	return checkpointsByStage[stage]
end

function CheckpointService.SpawnAtCheckpoint(player: Player)
	local d = PlayerDataService.Get(player)
	local stage = d and d.Stage or 1
	teleportToCheckpoint(player, stage)
	PlayerDataService.RefreshCharacter(player)
end

local function onCharacterAdded(player: Player, char: Model)
	-- Wait briefly for the character to fully load before teleporting.
	task.defer(function()
		if not player.Parent then return end
		CheckpointService.SpawnAtCheckpoint(player)
	end)

	-- Watch for void falls.
	local hum = char:WaitForChild("Humanoid", 5)
	local root = char:WaitForChild("HumanoidRootPart", 5)
	if not hum or not root then return end

	local conn
	conn = RunService.Heartbeat:Connect(function()
		if not root.Parent or hum.Health <= 0 then
			if conn then conn:Disconnect() end
			return
		end
		if root.Position.Y < Config.Obby.VoidY then
			hum.Health = 0
		end
	end)
end

local function onPlayerAdded(player: Player)
	player.CharacterAdded:Connect(function(c) onCharacterAdded(player, c) end)
	if player.Character then
		onCharacterAdded(player, player.Character)
	end
end

local function onPlayerRemoving(player: Player)
	lastStageGrant[player] = nil
end

function CheckpointService.SkipStage(player: Player): boolean
	local d = PlayerDataService.Get(player)
	if not d then return false end
	local nextStage = d.Stage + 1
	if not checkpointsByStage[nextStage] then return false end
	PlayerDataService.SetStage(player, nextStage)
	teleportToCheckpoint(player, nextStage)
	Remotes.CheckpointReached:FireClient(player, nextStage, 0)
	return true
end

function CheckpointService.Start(deps)
	PlayerDataService = deps.PlayerDataService
	Players.PlayerAdded:Connect(onPlayerAdded)
	Players.PlayerRemoving:Connect(onPlayerRemoving)
	for _, p in ipairs(Players:GetPlayers()) do
		task.spawn(onPlayerAdded, p)
	end
end

return CheckpointService
