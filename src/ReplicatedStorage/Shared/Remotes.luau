--!strict
-- Central registry of RemoteEvents / RemoteFunctions.
-- Server requires this first (it builds the instances).
-- Clients require it after; they wait for the folder to replicate.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local FOLDER_NAME = "Remotes"

local RemoteEvents = {
	-- Server -> Client
	"PlayerDataUpdated",   -- ({ Stage, Coins, Wins })
	"NotifyClient",        -- (message: string, kind: "info"|"error"|"success")
	"EffectGranted",       -- (effectName: string, duration: number?)
	"EffectExpired",       -- (effectName: string)
	"StageReached",        -- (stageIndex: number)

	-- Client -> Server
	"RequestShopPurchase",   -- (itemId: string)
	"RequestDonation",       -- (productKey: string)  -- maps to dev product
	"RequestGamepass",       -- (gamepassKey: string) -- maps to gamepass
	"RequestSkipStage",      -- ()  -- triggered after dev product purchase
	"RequestRespawn",        -- ()
}

local RemoteFunctions = {
	"GetPlayerData",         -- () -> PlayerDataDict
	"GetShopCatalog",        -- () -> { ShopItem }
	"GetDonationCatalog",    -- () -> { gamepasses = {...}, products = {...} }
}

local Remotes = {}

local function getOrCreateFolder(): Folder
	local folder = ReplicatedStorage:FindFirstChild(FOLDER_NAME)
	if folder then
		return folder :: Folder
	end
	if RunService:IsServer() then
		folder = Instance.new("Folder")
		folder.Name = FOLDER_NAME
		folder.Parent = ReplicatedStorage
		return folder
	else
		return ReplicatedStorage:WaitForChild(FOLDER_NAME) :: Folder
	end
end

local function getOrCreate(folder: Folder, className: string, name: string): Instance
	local existing = folder:FindFirstChild(name)
	if existing then
		return existing
	end
	if RunService:IsServer() then
		local inst = Instance.new(className)
		inst.Name = name
		inst.Parent = folder
		return inst
	else
		return folder:WaitForChild(name)
	end
end

local folder = getOrCreateFolder()

Remotes.Events = {} :: { [string]: RemoteEvent }
Remotes.Functions = {} :: { [string]: RemoteFunction }

for _, name in ipairs(RemoteEvents) do
	Remotes.Events[name] = getOrCreate(folder, "RemoteEvent", name) :: RemoteEvent
end

for _, name in ipairs(RemoteFunctions) do
	Remotes.Functions[name] = getOrCreate(folder, "RemoteFunction", name) :: RemoteFunction
end

function Remotes:GetEvent(name: string): RemoteEvent
	local ev = Remotes.Events[name]
	assert(ev, ("Unknown RemoteEvent '%s'"):format(name))
	return ev
end

function Remotes:GetFunction(name: string): RemoteFunction
	local fn = Remotes.Functions[name]
	assert(fn, ("Unknown RemoteFunction '%s'"):format(name))
	return fn
end

return Remotes
