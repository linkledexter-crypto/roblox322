--!nonstrict
--[[
	ShopService.luau
	Handles in-game coin purchases. The server is authoritative — clients
	send a request via Remotes.PurchaseShopItem (RemoteFunction) with a shop
	item id, and the server checks: (1) item exists, (2) player has enough
	coins, (3) for permanent items, that the player doesn't already own it.

	On success, coins are deducted, the item is granted / boost applied,
	and a fresh PlayerData snapshot is returned to the caller.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Remotes = require(Shared:WaitForChild("Remotes"))

local ShopService = {}

local PlayerDataService -- injected

local function notify(player: Player, message: string)
	Remotes.NotifyClient:FireClient(player, message)
end

local function handlePurchase(player: Player, itemId: string)
	if type(itemId) ~= "string" then
		return { ok = false, message = "Invalid item." }
	end
	local item = Config.Shop[itemId]
	if not item then
		return { ok = false, message = "Unknown item." }
	end
	if not PlayerDataService.Has(player) then
		return { ok = false, message = "Data not loaded yet, try again." }
	end

	-- Permanent items can only be bought once.
	if item.Permanent and PlayerDataService.OwnsItem(player, itemId) then
		return { ok = false, message = "Already owned." }
	end

	if not PlayerDataService.SpendCoins(player, item.Price) then
		notify(player, "Not enough coins.")
		return { ok = false, message = "Not enough coins." }
	end

	if item.Permanent then
		PlayerDataService.GrantItem(player, itemId)
		-- Permanent stat effects (e.g. Trail) are applied as a non-expiring boost.
		if item.Effect then
			PlayerDataService.ApplyBoost(player, "perm_" .. itemId, item.Effect, nil)
		end
	else
		PlayerDataService.ApplyBoost(player, itemId, item.Effect, item.Duration)
	end

	notify(player, "Purchased: " .. item.Name)
	return {
		ok = true,
		message = "Purchased " .. item.Name,
		data = PlayerDataService.Get(player),
	}
end

local function reapplyPermanents(player: Player)
	local d = PlayerDataService.Get(player)
	if not d then return end
	for itemId, owned in pairs(d.OwnedItems) do
		if owned then
			local item = Config.Shop[itemId]
			if item and item.Permanent and item.Effect then
				PlayerDataService.ApplyBoost(player, "perm_" .. itemId, item.Effect, nil)
			end
		end
	end
end

local function buildCatalog()
	local shop = {}
	for _, id in ipairs(Config.ShopOrder) do
		local item = Config.Shop[id]
		if item then
			table.insert(shop, item)
		end
	end
	local devProducts = {}
	for _, id in ipairs(Config.DevProductOrder) do
		local item = Config.DevProducts[id]
		if item then
			table.insert(devProducts, item)
		end
	end
	local gamePasses = {}
	for _, id in ipairs(Config.GamePassOrder) do
		local item = Config.GamePasses[id]
		if item then
			table.insert(gamePasses, item)
		end
	end
	return { Shop = shop, DevProducts = devProducts, GamePasses = gamePasses }
end

function ShopService.Start(deps)
	PlayerDataService = deps.PlayerDataService

	Remotes.PurchaseShopItem.OnServerInvoke = function(player, itemId)
		local ok, result = pcall(handlePurchase, player, itemId)
		if not ok then
			warn("[ShopService] purchase error:", result)
			return { ok = false, message = "Internal error." }
		end
		return result
	end

	local catalog = buildCatalog()
	Remotes.GetCatalog.OnServerInvoke = function(_player)
		return catalog
	end

	-- Reapply any permanent shop effects each spawn (so Speed/Trail survive death).
	Players.PlayerAdded:Connect(function(player)
		player.CharacterAdded:Connect(function()
			task.wait(0.2)
			reapplyPermanents(player)
		end)
	end)
	for _, p in ipairs(Players:GetPlayers()) do
		p.CharacterAdded:Connect(function()
			task.wait(0.2)
			reapplyPermanents(p)
		end)
		if p.Character then
			task.spawn(reapplyPermanents, p)
		end
	end
end

return ShopService
