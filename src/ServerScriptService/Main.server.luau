--!strict
-- Server bootstrap. Order matters: Remotes -> data -> checkpoints -> obby
-- -> effects -> shop -> donations.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

-- Build Remotes folder early so clients can find it.
require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Remotes"))

local servicesFolder = ServerScriptService:WaitForChild("Services")

local PlayerDataService  = require(servicesFolder:WaitForChild("PlayerDataService"))
local CheckpointService  = require(servicesFolder:WaitForChild("CheckpointService"))
local ObbyService        = require(servicesFolder:WaitForChild("ObbyService"))
local EffectService      = require(servicesFolder:WaitForChild("EffectService"))
local ShopService        = require(servicesFolder:WaitForChild("ShopService"))
local DonationService    = require(servicesFolder:WaitForChild("DonationService"))

PlayerDataService:Init()
CheckpointService:Init(PlayerDataService)
ObbyService:Init(CheckpointService)
EffectService:Init(PlayerDataService)
ShopService:Init(PlayerDataService, EffectService)
DonationService:Init(PlayerDataService, CheckpointService, EffectService)

print("[ObbyMVP] Server ready.")
