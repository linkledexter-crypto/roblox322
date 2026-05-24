--!nonstrict
--[[
	EffectsController.luau
	Pure client-side polish: attach a colorful trail to the player's character
	while a "Trail" item is active, and play a small camera-shake / sound burst
	whenever a checkpoint, finish, or boost event fires.

	The server is authoritative on *whether* an effect is allowed (BoostStarted
	is only fired after a successful purchase), so this module only reacts.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared:WaitForChild("Remotes"))

local EffectsController = {}

local player = Players.LocalPlayer
local activeBoosts: { [string]: boolean } = {}

local function ensureTrailOnCharacter(char: Model)
	-- Only run if we have the Trail boost active.
	if not (activeBoosts.Trail or activeBoosts.perm_Trail) then return end

	local root = char:FindFirstChild("HumanoidRootPart")
	if not root then return end

	if root:FindFirstChild("ObbyTrail") then return end

	local a0 = Instance.new("Attachment")
	a0.Name = "TrailA0"
	a0.Position = Vector3.new(0, 1.5, 0)
	a0.Parent = root

	local a1 = Instance.new("Attachment")
	a1.Name = "TrailA1"
	a1.Position = Vector3.new(0, -1.5, 0)
	a1.Parent = root

	local trail = Instance.new("Trail")
	trail.Name = "ObbyTrail"
	trail.Attachment0 = a0
	trail.Attachment1 = a1
	trail.Lifetime = 0.6
	trail.LightEmission = 0.6
	trail.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0.0, Color3.fromRGB(255, 80, 80)),
		ColorSequenceKeypoint.new(0.25, Color3.fromRGB(255, 200, 80)),
		ColorSequenceKeypoint.new(0.5, Color3.fromRGB(80, 220, 120)),
		ColorSequenceKeypoint.new(0.75, Color3.fromRGB(80, 160, 255)),
		ColorSequenceKeypoint.new(1.0, Color3.fromRGB(200, 80, 255)),
	})
	trail.Parent = root
end

local function removeTrail(char: Model)
	local root = char:FindFirstChild("HumanoidRootPart")
	if not root then return end
	local trail = root:FindFirstChild("ObbyTrail")
	if trail then trail:Destroy() end
end

local function applyCurrentEffectsToCharacter(char: Model)
	ensureTrailOnCharacter(char)
end

local function onCharacterAdded(char: Model)
	task.wait(0.1)
	applyCurrentEffectsToCharacter(char)
end

function EffectsController.Start(_deps)
	if player.Character then
		task.spawn(onCharacterAdded, player.Character)
	end
	player.CharacterAdded:Connect(onCharacterAdded)

	Remotes.BoostStarted.OnClientEvent:Connect(function(id, effect, _duration)
		activeBoosts[id] = true
		if effect and effect.Trail and player.Character then
			ensureTrailOnCharacter(player.Character)
		end
	end)

	Remotes.BoostEnded.OnClientEvent:Connect(function(id)
		activeBoosts[id] = nil
		if player.Character and not (activeBoosts.Trail or activeBoosts.perm_Trail) then
			removeTrail(player.Character)
		end
	end)

	-- Re-apply effects from owned items reported via DataUpdated.
	Remotes.DataUpdated.OnClientEvent:Connect(function(d)
		if d and d.OwnedItems and d.OwnedItems.Trail then
			activeBoosts.perm_Trail = true
			if player.Character then
				ensureTrailOnCharacter(player.Character)
			end
		end
	end)
end

return EffectsController
