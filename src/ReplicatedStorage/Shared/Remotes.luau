--!strict
--[[
	Remotes.luau
	Single source of truth for all RemoteEvents / RemoteFunctions used
	by the obby. On the server, requiring this module materializes the
	`Remotes` folder under ReplicatedStorage. On the client, it waits for
	that folder to exist and returns handles for the same instances.

	Usage:
		local Remotes = require(ReplicatedStorage.Shared.Remotes)
		Remotes.DataUpdated:FireClient(player, data)
		Remotes.PurchaseShopItem.OnServerInvoke = function(player, id) ... end
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local FOLDER_NAME = "Remotes"

local EVENTS = {
	"DataUpdated",          -- server -> client: sends fresh PlayerData
	"CheckpointReached",    -- server -> client: announces new stage reached
	"StageCompleted",       -- server -> client: stage finished (for FX/UI)
	"FinishReached",        -- server -> client: full course completed
	"NotifyClient",         -- server -> client: generic toast/notification
	"PromptDevProduct",     -- client -> server: ask server to prompt purchase
	"PromptGamePass",       -- client -> server: ask server to prompt gamepass
	"BoostStarted",         -- server -> client: a temp boost just started
	"BoostEnded",           -- server -> client: a temp boost just ended
}

local FUNCTIONS = {
	"GetData",              -- client -> server: fetch current PlayerData
	"PurchaseShopItem",     -- client -> server: buy a coin-shop item
	"GetCatalog",           -- client -> server: fetch shop + donate catalogs
}

local function ensureFolder(): Folder
	local folder = ReplicatedStorage:FindFirstChild(FOLDER_NAME)
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = FOLDER_NAME
		folder.Parent = ReplicatedStorage
	end
	return folder
end

local function ensureRemote(folder: Folder, name: string, className: string): Instance
	local existing = folder:FindFirstChild(name)
	if existing and existing.ClassName == className then
		return existing
	end
	if existing then existing:Destroy() end
	local inst = Instance.new(className)
	inst.Name = name
	inst.Parent = folder
	return inst
end

local Remotes: { [string]: any } = {}

if RunService:IsServer() then
	local folder = ensureFolder()
	for _, name in ipairs(EVENTS) do
		Remotes[name] = ensureRemote(folder, name, "RemoteEvent")
	end
	for _, name in ipairs(FUNCTIONS) do
		Remotes[name] = ensureRemote(folder, name, "RemoteFunction")
	end
else
	local folder = ReplicatedStorage:WaitForChild(FOLDER_NAME)
	for _, name in ipairs(EVENTS) do
		Remotes[name] = folder:WaitForChild(name)
	end
	for _, name in ipairs(FUNCTIONS) do
		Remotes[name] = folder:WaitForChild(name)
	end
end

return Remotes
