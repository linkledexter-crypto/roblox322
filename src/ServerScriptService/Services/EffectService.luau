--!strict
-- Applies temporary or permanent character effects (WalkSpeed, JumpPower,
-- Trail) and revokes them when their timer expires. Centralised so
-- ShopService and DonationService share the same code path.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Remotes = require(Shared:WaitForChild("Remotes"))

local EffectService = {}
EffectService.__index = EffectService

EffectService._active = {} :: { [Player]: { [string]: number } } -- player -> effectName -> expireClock

local function getHumanoid(player: Player): Humanoid?
	local character = player.Character
	if not character then return nil end
	return character:FindFirstChildOfClass("Humanoid")
end

local function applyWalkSpeed(player: Player)
	local h = getHumanoid(player)
	if not h then return end
	local bonus = 0
	for _, eff in pairs({ "SpeedBoost", "MegaSpeed" }) do
		local expire = EffectService._active[player] and EffectService._active[player][eff]
		if expire and expire > os.clock() then
			local item = Config.ShopItems[eff]
			if item and item.walkSpeedBonus then
				bonus = math.max(bonus, item.walkSpeedBonus)
			end
		end
	end
	h.WalkSpeed = Config.Defaults.WalkSpeed + bonus
end

local function applyJumpPower(player: Player)
	local h = getHumanoid(player)
	if not h then return end
	local bonus = 0
	local expire = EffectService._active[player] and EffectService._active[player]["JumpBoost"]
	if expire and expire > os.clock() then
		local item = Config.ShopItems.JumpBoost
		if item and item.jumpPowerBonus then
			bonus = item.jumpPowerBonus
		end
	end
	h.UseJumpPower = true
	h.JumpPower = Config.Defaults.JumpPower + bonus
end

local function applyTrail(player: Player)
	local character = player.Character
	if not character then return end
	local hrp = character:FindFirstChild("HumanoidRootPart")
	if not hrp then return end
	if hrp:FindFirstChild("ObbyTrail") then return end

	local a0 = Instance.new("Attachment"); a0.Name = "TrailA0"; a0.Position = Vector3.new(0, 1, 0); a0.Parent = hrp
	local a1 = Instance.new("Attachment"); a1.Name = "TrailA1"; a1.Position = Vector3.new(0, -1, 0); a1.Parent = hrp
	local trail = Instance.new("Trail")
	trail.Name = "ObbyTrail"
	trail.Attachment0 = a0
	trail.Attachment1 = a1
	trail.Lifetime = 1
	trail.MinLength = 0.05
	trail.WidthScale = NumberSequence.new(1, 0)
	local seq = ColorSequence.new({
		ColorSequenceKeypoint.new(0.0, Color3.fromRGB(255, 60, 60)),
		ColorSequenceKeypoint.new(0.25, Color3.fromRGB(255, 200, 60)),
		ColorSequenceKeypoint.new(0.5, Color3.fromRGB(60, 220, 60)),
		ColorSequenceKeypoint.new(0.75, Color3.fromRGB(60, 120, 255)),
		ColorSequenceKeypoint.new(1.0, Color3.fromRGB(200, 60, 255)),
	})
	trail.Color = seq
	trail.Parent = hrp
end

function EffectService:ApplyAll(player: Player)
	applyWalkSpeed(player)
	applyJumpPower(player)
	-- Permanent shop items (data-driven)
	-- (trail is granted on character spawn if owned; see Init)
end

function EffectService:GrantTimed(player: Player, effectName: string, duration: number)
	if not self._active[player] then
		self._active[player] = {}
	end
	self._active[player][effectName] = os.clock() + duration
	self:ApplyAll(player)
	Remotes:GetEvent("EffectGranted"):FireClient(player, effectName, duration)

	task.delay(duration, function()
		local activeForPlayer = self._active[player]
		if not activeForPlayer then return end
		if (activeForPlayer[effectName] or 0) <= os.clock() then
			activeForPlayer[effectName] = nil
			Remotes:GetEvent("EffectExpired"):FireClient(player, effectName)
			self:ApplyAll(player)
		end
	end)
end

function EffectService:GrantPermanent(player: Player, kind: string)
	if kind == "Trail" then
		applyTrail(player)
	end
end

function EffectService:Init(playerDataService)
	Players.PlayerAdded:Connect(function(player)
		player.CharacterAdded:Connect(function(character)
			-- Re-apply on respawn
			task.wait(0.2)
			self:ApplyAll(player)
			-- Re-apply permanent trail if owned
			task.spawn(function()
				while not playerDataService:Get(player) do
					task.wait(0.1)
				end
				if playerDataService:HasItem(player, "Trail") then
					applyTrail(player)
				end
			end)
		end)
	end)

	Players.PlayerRemoving:Connect(function(player)
		self._active[player] = nil
	end)
end

return EffectService
