--!strict
-- Server-side handling of Robux purchases:
--   - Gamepasses (one-time, persistent): VIP, Speed Coil, Gravity Coil
--   - Developer Products (consumable): SkipStage, Donate5/25/100
--
-- Real product/gamepass IDs live in Config.luau. Until those are
-- replaced with real IDs (post-publish), MarketplaceService calls will
-- effectively no-op in Studio test mode, which is expected.

local MarketplaceService = game:GetService("MarketplaceService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Remotes = require(Shared:WaitForChild("Remotes"))

local DonationService = {}
DonationService.__index = DonationService

DonationService._playerData = nil
DonationService._checkpoint = nil
DonationService._effects = nil

-- Helpers ---------------------------------------------------------------

local function findGamepassByKey(key: string)
	local data = Config.Gamepasses[key]
	if not data then return nil end
	return data
end

local function findProductByKey(key: string)
	return Config.DeveloperProducts[key]
end

local function findGamepassById(id: number): (string?, any?)
	for key, gp in pairs(Config.Gamepasses) do
		if gp.id == id and id ~= 0 then
			return key, gp
		end
	end
	return nil, nil
end

local function findProductById(id: number): (string?, any?)
	for key, p in pairs(Config.DeveloperProducts) do
		if p.id == id and id ~= 0 then
			return key, p
		end
	end
	return nil, nil
end

-- Effect application ---------------------------------------------------

local function giveCoil(player: Player, kind: "SpeedCoil" | "GravityCoil")
	-- Create a simple tool stand-in (Roblox's classic coils are deprecated assets).
	local backpack = player:FindFirstChildOfClass("Backpack")
	if not backpack then return end
	-- Avoid duplicates
	if backpack:FindFirstChild(kind) or (player.Character and player.Character:FindFirstChild(kind)) then
		return
	end

	local tool = Instance.new("Tool")
	tool.Name = kind
	tool.RequiresHandle = true
	tool.CanBeDropped = false

	local handle = Instance.new("Part")
	handle.Name = "Handle"
	handle.Size = Vector3.new(1, 4, 1)
	handle.Shape = Enum.PartType.Cylinder
	handle.Color = kind == "SpeedCoil" and Color3.fromRGB(120, 200, 255) or Color3.fromRGB(200, 200, 200)
	handle.Material = Enum.Material.Neon
	handle.TopSurface = Enum.SurfaceType.Smooth
	handle.BottomSurface = Enum.SurfaceType.Smooth
	handle.Parent = tool

	tool.Equipped:Connect(function()
		local character = tool.Parent
		if not character or not character:IsA("Model") then return end
		local humanoid = character:FindFirstChildOfClass("Humanoid")
		if not humanoid then return end
		if kind == "SpeedCoil" then
			humanoid.WalkSpeed = Config.Defaults.WalkSpeed * 2
		else
			humanoid.UseJumpPower = true
			humanoid.JumpPower = Config.Defaults.JumpPower * 1.8
		end
	end)
	tool.Unequipped:Connect(function()
		local character = player.Character
		if not character then return end
		local humanoid = character:FindFirstChildOfClass("Humanoid")
		if not humanoid then return end
		if kind == "SpeedCoil" then
			humanoid.WalkSpeed = Config.Defaults.WalkSpeed
		else
			humanoid.JumpPower = Config.Defaults.JumpPower
		end
	end)

	tool.Parent = backpack
end

local function applyVIP(player: Player)
	-- Tag for chat / can be expanded.
	player:SetAttribute("VIP", true)
	-- One-time bonus on grant.
	DonationService._playerData:AddCoins(player, 500)
end

local function applyGamepass(player: Player, key: string)
	if key == "VIP" then
		applyVIP(player)
	elseif key == "SpeedCoil" then
		giveCoil(player, "SpeedCoil")
	elseif key == "GravityCoil" then
		giveCoil(player, "GravityCoil")
	end
end

-- Skip Stage logic ------------------------------------------------------

local function performSkipStage(player: Player)
	local current = DonationService._checkpoint:GetCurrentStage(player)
	local maxStage = #Config.Stages + 1  -- includes the finish pad
	local nextStage = math.min(current + 1, maxStage)
	if nextStage == current then
		Remotes:GetEvent("NotifyClient"):FireClient(player, "Already at the final stage", "info")
		return
	end
	DonationService._checkpoint:SetStage(player, nextStage)
	DonationService._playerData:SetStage(player, nextStage)
	DonationService._playerData:AddCoins(player, Config.CoinsPerStage)
	DonationService._checkpoint:RespawnAtCheckpoint(player)
	Remotes:GetEvent("NotifyClient"):FireClient(
		player,
		("Skipped to stage %d"):format(nextStage),
		"success"
	)
end

-- Product purchase handler ---------------------------------------------

local function handleProductPurchase(receiptInfo: { PlayerId: number, ProductId: number, PurchaseId: string })
	local player = Players:GetPlayerByUserId(receiptInfo.PlayerId)
	if not player then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	local key, product = findProductById(receiptInfo.ProductId)
	if not product then
		return Enum.ProductPurchaseDecision.PurchaseGranted
	end

	if product.action == "SkipStage" then
		performSkipStage(player)
	elseif product.action == "Donate" then
		Remotes:GetEvent("NotifyClient"):FireClient(
			player,
			("Thanks for the donation! (%d R$)"):format(product.priceRobux),
			"success"
		)
		-- Tiny in-game coin thank-you bonus.
		DonationService._playerData:AddCoins(player, product.priceRobux * 10)
	end

	return Enum.ProductPurchaseDecision.PurchaseGranted
end

-- Prompting -------------------------------------------------------------

function DonationService:PromptGamepass(player: Player, key: string)
	local data = findGamepassByKey(key)
	if not data then return end
	if data.id <= 0 then
		Remotes:GetEvent("NotifyClient"):FireClient(player, "Gamepass not configured (placeholder ID)", "error")
		return
	end
	MarketplaceService:PromptGamePassPurchase(player, data.id)
end

function DonationService:PromptProduct(player: Player, key: string)
	local data = findProductByKey(key)
	if not data then return end
	if data.id <= 0 then
		Remotes:GetEvent("NotifyClient"):FireClient(player, "Product not configured (placeholder ID)", "error")
		return
	end
	MarketplaceService:PromptProductPurchase(player, data.id)
end

-- Init ------------------------------------------------------------------

function DonationService:Init(playerDataService, checkpointService, effectService)
	self._playerData = playerDataService
	self._checkpoint = checkpointService
	self._effects = effectService

	MarketplaceService.ProcessReceipt = handleProductPurchase

	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, gamePassId, wasPurchased)
		if not wasPurchased then return end
		local key = select(1, findGamepassById(gamePassId))
		if key then
			applyGamepass(player, key)
			Remotes:GetEvent("NotifyClient"):FireClient(
				player,
				("Gamepass purchased: %s"):format(Config.Gamepasses[key].displayName),
				"success"
			)
		end
	end)

	Players.PlayerAdded:Connect(function(player)
		-- On join: re-grant gamepass perks (UserOwnsGamePass).
		task.spawn(function()
			for key, gp in pairs(Config.Gamepasses) do
				if gp.id and gp.id > 0 then
					local ok, owns = pcall(function()
						return MarketplaceService:UserOwnsGamePassAsync(player.UserId, gp.id)
					end)
					if ok and owns then
						applyGamepass(player, key)
					end
				end
			end
		end)
	end)

	Remotes:GetEvent("RequestGamepass").OnServerEvent:Connect(function(player, key)
		if typeof(key) ~= "string" then return end
		self:PromptGamepass(player, key)
	end)

	Remotes:GetEvent("RequestDonation").OnServerEvent:Connect(function(player, key)
		if typeof(key) ~= "string" then return end
		self:PromptProduct(player, key)
	end)

	-- "Skip Stage" button can also be a dev product OR a free button for testing.
	-- We trigger the product prompt; the actual stage skip happens on receipt.
	Remotes:GetEvent("RequestSkipStage").OnServerEvent:Connect(function(player)
		self:PromptProduct(player, "SkipStage")
	end)

	Remotes:GetFunction("GetDonationCatalog").OnServerInvoke = function(_player)
		local gp, prod = {}, {}
		for key, g in pairs(Config.Gamepasses) do
			table.insert(gp, {
				key = key, displayName = g.displayName,
				description = g.description, priceRobux = g.priceRobux,
				configured = g.id > 0,
			})
		end
		for key, p in pairs(Config.DeveloperProducts) do
			table.insert(prod, {
				key = key, displayName = p.displayName,
				description = p.description, priceRobux = p.priceRobux,
				action = p.action, configured = p.id > 0,
			})
		end
		table.sort(gp, function(a, b) return a.priceRobux < b.priceRobux end)
		table.sort(prod, function(a, b) return a.priceRobux < b.priceRobux end)
		return { gamepasses = gp, products = prod }
	end
end

return DonationService
