--!nonstrict
--[[
	Client.client.luau
	Client entry point. Requires each controller from ./Controllers and starts
	them in dependency order.
]]

local Controllers = script.Parent:WaitForChild("Controllers")

local UIController     = require(Controllers:WaitForChild("UIController"))
local ShopController   = require(Controllers:WaitForChild("ShopController"))
local EffectsController = require(Controllers:WaitForChild("EffectsController"))

ShopController.Start({})
UIController.Start({ ShopController = ShopController })
EffectsController.Start({})

print("[Obby] Client controllers started.")
