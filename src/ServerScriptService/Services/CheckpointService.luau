--!strict
-- Tracks the player's last reached checkpoint. Respawns players at it.

local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Remotes = require(Shared:WaitForChild("Remotes"))

local CheckpointService = {}
CheckpointService.__index = CheckpointService

-- index in Config.Stages (1 = first stage / starting checkpoint)
CheckpointService._currentStage = {} :: { [Player]: number }
CheckpointService._checkpoints = {} :: { [number]: BasePart }  -- stage index -> part
CheckpointService._playerData = nil
CheckpointService._touchDebounce = {} :: { [Player]: { [number]: number } }

function CheckpointService:RegisterCheckpoint(stageIndex: number, part: BasePart)
	self._checkpoints[stageIndex] = part

	part.Touched:Connect(function(hit)
		local character = hit and hit.Parent
		if not character then return end
		local humanoid = character:FindFirstChildOfClass("Humanoid")
		if not humanoid or humanoid.Health <= 0 then return end
		local player = Players:GetPlayerFromCharacter(character)
		if not player then return end

		local debounce = self._touchDebounce[player]
		if not debounce then
			debounce = {}
			self._touchDebounce[player] = debounce
		end
		local now = os.clock()
		if debounce[stageIndex] and now - debounce[stageIndex] < 1 then
			return
		end
		debounce[stageIndex] = now

		local currentStage = self._currentStage[player] or 1
		if stageIndex > currentStage then
			self._currentStage[player] = stageIndex
			-- award coins for new stage
			self._playerData:AddCoins(player, Config.CoinsPerStage)
			self._playerData:SetStage(player, stageIndex)

			Remotes:GetEvent("StageReached"):FireClient(player, stageIndex)
			Remotes:GetEvent("NotifyClient"):FireClient(
				player,
				("Checkpoint %d reached! +%d coins"):format(stageIndex, Config.CoinsPerStage),
				"success"
			)

			-- finish bonus
			if stageIndex >= #Config.Stages + 1 then
				self._playerData:AddCoins(player, Config.CoinsForFinish)
				self._playerData:AddWin(player)
				Remotes:GetEvent("NotifyClient"):FireClient(
					player,
					("You finished the obby! +%d coins"):format(Config.CoinsForFinish),
					"success"
				)
			end
		end
	end)
end

function CheckpointService:GetSpawnCFrame(stageIndex: number): CFrame?
	local cp = self._checkpoints[stageIndex]
	if not cp then return nil end
	return cp.CFrame + Vector3.new(0, cp.Size.Y / 2 + 4, 0)
end

function CheckpointService:GetCurrentStage(player: Player): number
	return self._currentStage[player] or 1
end

function CheckpointService:SetStage(player: Player, stageIndex: number)
	self._currentStage[player] = math.max(1, stageIndex)
end

function CheckpointService:RespawnAtCheckpoint(player: Player)
	local stage = self._currentStage[player] or 1
	local character = player.Character
	if not character then return end
	local hrp = character:FindFirstChild("HumanoidRootPart")
	if not hrp or not hrp:IsA("BasePart") then return end
	local cf = self:GetSpawnCFrame(stage)
	if cf then
		hrp.CFrame = cf
	end
end

local function onCharacterAdded(self, player: Player, character: Model)
	-- Teleport once HumanoidRootPart exists.
	local hrp = character:WaitForChild("HumanoidRootPart", 5)
	if not hrp then return end
	task.wait(0.1)
	local stage = self._currentStage[player] or 1
	local cf = self:GetSpawnCFrame(stage)
	if cf and hrp:IsA("BasePart") then
		hrp.CFrame = cf
	end

	-- Hook into death -> next CharacterAdded will respawn at checkpoint.
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.Died:Connect(function()
			-- nothing to do here, respawn handled on CharacterAdded
		end)
	end
end

function CheckpointService:Init(playerDataService)
	self._playerData = playerDataService

	Players.PlayerAdded:Connect(function(player)
		-- Restore saved stage from data store once data is ready.
		task.spawn(function()
			-- Wait until data exists.
			while not playerDataService:Get(player) do
				task.wait(0.1)
			end
			local data = playerDataService:Get(player)
			if data then
				self._currentStage[player] = math.max(1, data.Stage)
			end
		end)

		player.CharacterAdded:Connect(function(character)
			onCharacterAdded(self, player, character)
		end)
		if player.Character then
			onCharacterAdded(self, player, player.Character)
		end
	end)

	Players.PlayerRemoving:Connect(function(player)
		self._currentStage[player] = nil
		self._touchDebounce[player] = nil
	end)

	-- Client-requested respawn (e.g. from "Respawn" button)
	Remotes:GetEvent("RequestRespawn"):Connect(function(player)
		local character = player.Character
		if character then
			local humanoid = character:FindFirstChildOfClass("Humanoid")
			if humanoid then
				humanoid.Health = 0
			end
		end
	end)
end

return CheckpointService
