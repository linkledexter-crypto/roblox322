--!strict
-- Validates and processes in-game coin purchases.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Remotes = require(Shared:WaitForChild("Remotes"))

local ShopService = {}
ShopService.__index = ShopService

ShopService._playerData = nil
ShopService._effects = nil
ShopService._purchaseDebounce = {} :: { [Player]: number }

function ShopService:Buy(player: Player, itemId: string): (boolean, string)
	local item = Config.ShopItems[itemId]
	if not item then
		return false, "Unknown item"
	end

	local now = os.clock()
	if self._purchaseDebounce[player] and now - self._purchaseDebounce[player] < 0.5 then
		return false, "Too fast"
	end
	self._purchaseDebounce[player] = now

	-- Permanent items: do not let owner buy twice.
	if item.permanent and self._playerData:HasItem(player, item.id) then
		return false, "Already owned"
	end

	if not self._playerData:TrySpendCoins(player, item.cost) then
		return false, "Not enough coins"
	end

	if item.permanent then
		self._playerData:GrantItem(player, item.id)
		if item.grants then
			self._effects:GrantPermanent(player, item.grants)
		end
	elseif item.duration then
		self._effects:GrantTimed(player, item.id, item.duration)
	end

	return true, "OK"
end

function ShopService:Init(playerDataService, effectService)
	self._playerData = playerDataService
	self._effects = effectService

	Remotes:GetEvent("RequestShopPurchase").OnServerEvent:Connect(function(player, itemId)
		if typeof(itemId) ~= "string" then return end
		local ok, reason = self:Buy(player, itemId)
		local item = Config.ShopItems[itemId]
		local message
		if ok and item then
			message = ("Purchased %s"):format(item.displayName)
		else
			message = ("Purchase failed: %s"):format(reason)
		end
		Remotes:GetEvent("NotifyClient"):FireClient(player, message, ok and "success" or "error")
	end)

	Remotes:GetFunction("GetShopCatalog").OnServerInvoke = function(_player)
		local list = {}
		for _, item in pairs(Config.ShopItems) do
			table.insert(list, item)
		end
		table.sort(list, function(a, b) return a.cost < b.cost end)
		return list
	end

	Players.PlayerRemoving:Connect(function(player)
		self._purchaseDebounce[player] = nil
	end)
end

return ShopService
