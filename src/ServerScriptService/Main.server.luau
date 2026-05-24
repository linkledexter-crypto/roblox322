--!nonstrict
--[[
	Main.server.luau
	Server entry point. Loads each service module from ./Services and starts
	them in the correct order with explicit dependencies (no globals).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

-- Materialize Remotes folder before any client tries to read it.
require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Remotes"))

local Services = ServerScriptService:WaitForChild("Services")

local PlayerDataService = require(Services:WaitForChild("PlayerDataService"))
local CheckpointService = require(Services:WaitForChild("CheckpointService"))
local ObbyService       = require(Services:WaitForChild("ObbyService"))
local ShopService       = require(Services:WaitForChild("ShopService"))
local DonationService   = require(Services:WaitForChild("DonationService"))

-- Order matters: data first (others need it), then world, then services that
-- depend on the world (ObbyService registers checkpoints with CheckpointService).
PlayerDataService.Start()
CheckpointService.Start({ PlayerDataService = PlayerDataService })
ObbyService.Start({ CheckpointService = CheckpointService })
ShopService.Start({ PlayerDataService = PlayerDataService })
DonationService.Start({
	PlayerDataService = PlayerDataService,
	CheckpointService = CheckpointService,
})

print("[Obby] Server services started.")
