--!nonstrict
--[[
	DonationService.luau
	Handles Roblox monetization: Developer Products (one-time Robux purchases)
	and Game Passes (persistent ownership). Listens to client prompts on
	Remotes.PromptDevProduct / Remotes.PromptGamePass and wires
	MarketplaceService.ProcessReceipt to actually grant rewards.

	NOTE: all real product / gamepass IDs live in Config.luau. Until those
	placeholders (0) are replaced with real IDs from the Creator Dashboard,
	purchase prompts will fail in Studio with "Item not found" — this is
	expected and is not a code bug. The flow is fully wired.
]]

local Players = game:GetService("Players")
local MarketplaceService = game:GetService("MarketplaceService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Remotes = require(Shared:WaitForChild("Remotes"))

local DonationService = {}

local PlayerDataService -- injected
local CheckpointService -- injected

-- Reverse lookups: productId/passId -> definition.
local productById: { [number]: any } = {}
local passById: { [number]: any } = {}

local function notify(player: Player, msg: string)
	Remotes.NotifyClient:FireClient(player, msg)
end

local function buildLookups()
	for _, prod in pairs(Config.DevProducts) do
		if prod.ProductId and prod.ProductId > 0 then
			productById[prod.ProductId] = prod
		end
	end
	for _, pass in pairs(Config.GamePasses) do
		if pass.PassId and pass.PassId > 0 then
			passById[pass.PassId] = pass
		end
	end
end

local function performDevProductAction(player: Player, prod)
	if prod.Action == "SkipStage" then
		local ok = CheckpointService.SkipStage(player)
		if not ok then
			notify(player, "No further stage to skip.")
		else
			notify(player, "Stage skipped!")
		end
	elseif prod.Action == "Donate" then
		notify(player, "Thank you for the " .. prod.Robux .. " R$ donation!")
	end
end

local function applyGamePassEffects(player: Player, pass)
	if pass.Effect then
		PlayerDataService.ApplyBoost(player, "pass_" .. pass.Id, pass.Effect, nil)
	end
end

local function checkGamePassesForPlayer(player: Player)
	for _, pass in pairs(Config.GamePasses) do
		if pass.PassId and pass.PassId > 0 then
			local ok, owns = pcall(function()
				return MarketplaceService:UserOwnsGamePassAsync(player.UserId, pass.PassId)
			end)
			if ok and owns then
				applyGamePassEffects(player, pass)
			end
		end
	end
end

local function processReceipt(info)
	local player = Players:GetPlayerByUserId(info.PlayerId)
	if not player then
		-- Player left; ask Roblox to retry later.
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	local prod = productById[info.ProductId]
	if not prod then
		warn("[DonationService] Unknown ProductId in receipt:", info.ProductId)
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end

	local ok, err = pcall(function()
		performDevProductAction(player, prod)
	end)
	if not ok then
		warn("[DonationService] processReceipt action failed:", err)
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end

	return Enum.ProductPurchaseDecision.PurchaseGranted
end

function DonationService.Start(deps)
	PlayerDataService = deps.PlayerDataService
	CheckpointService = deps.CheckpointService

	buildLookups()
	MarketplaceService.ProcessReceipt = processReceipt

	-- Client-driven prompts (the client never sends the *result* — Roblox
	-- delivers that to us via PromptProductPurchaseFinished / ProcessReceipt).
	Remotes.PromptDevProduct.OnServerEvent:Connect(function(player, productKey)
		local prod = Config.DevProducts[productKey]
		if not prod then return end
		if not prod.ProductId or prod.ProductId == 0 then
			notify(player, "This product isn't published yet. (Replace placeholder ID in Config.luau.)")
			return
		end
		MarketplaceService:PromptProductPurchase(player, prod.ProductId)
	end)

	Remotes.PromptGamePass.OnServerEvent:Connect(function(player, passKey)
		local pass = Config.GamePasses[passKey]
		if not pass then return end
		if not pass.PassId or pass.PassId == 0 then
			notify(player, "This pass isn't published yet. (Replace placeholder ID in Config.luau.)")
			return
		end
		MarketplaceService:PromptGamePassPurchase(player, pass.PassId)
	end)

	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, passId, wasPurchased)
		if not wasPurchased then return end
		local pass = passById[passId]
		if pass then
			applyGamePassEffects(player, pass)
			notify(player, "Activated: " .. pass.Name)
		end
	end)

	-- Apply already-owned gamepass effects on join and respawn.
	Players.PlayerAdded:Connect(function(player)
		task.spawn(checkGamePassesForPlayer, player)
		player.CharacterAdded:Connect(function()
			task.wait(0.3)
			checkGamePassesForPlayer(player)
		end)
	end)
	for _, p in ipairs(Players:GetPlayers()) do
		task.spawn(checkGamePassesForPlayer, p)
	end
end

return DonationService
