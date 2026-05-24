--!strict
-- Authoritative per-player data: Stage, Coins, Wins, OwnedItems.
-- Backed by DataStoreService. In Studio (without API access), DataStore
-- calls fail silently and the in-memory cache is still used.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local DataStoreService = game:GetService("DataStoreService")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local Types = require(Shared:WaitForChild("Types"))

type PlayerData = Types.PlayerData

local PlayerDataService = {}
PlayerDataService.__index = PlayerDataService

local cache: { [Player]: PlayerData } = {}
local dataStore: DataStore? = nil

local function safeGetStore(): DataStore?
	local ok, store = pcall(function()
		return DataStoreService:GetDataStore(Config.DataStoreName)
	end)
	if ok then
		return store
	end
	return nil
end

local function defaultData(): PlayerData
	return {
		Stage = Config.Defaults.StartingStage,
		Coins = Config.Defaults.StartingCoins,
		Wins = Config.Defaults.StartingWins,
		OwnedItems = {},
	}
end

local function loadFromStore(userId: number): PlayerData
	if not dataStore then
		return defaultData()
	end
	local ok, result = pcall(function()
		return dataStore:GetAsync(tostring(userId))
	end)
	if ok and type(result) == "table" then
		-- merge missing keys
		local data = defaultData()
		for k, v in pairs(result) do
			(data :: any)[k] = v
		end
		if type(data.OwnedItems) ~= "table" then
			data.OwnedItems = {}
		end
		return data
	end
	return defaultData()
end

local function saveToStore(userId: number, data: PlayerData)
	if not dataStore then
		return
	end
	pcall(function()
		dataStore:SetAsync(tostring(userId), {
			Stage = data.Stage,
			Coins = data.Coins,
			Wins = data.Wins,
			OwnedItems = data.OwnedItems,
		})
	end)
end

local function setupLeaderstats(player: Player, data: PlayerData)
	local leaderstats = Instance.new("Folder")
	leaderstats.Name = "leaderstats"
	leaderstats.Parent = player

	local stage = Instance.new("IntValue")
	stage.Name = "Stage"
	stage.Value = data.Stage
	stage.Parent = leaderstats

	local coins = Instance.new("IntValue")
	coins.Name = "Coins"
	coins.Value = data.Coins
	coins.Parent = leaderstats

	local wins = Instance.new("IntValue")
	wins.Name = "Wins"
	wins.Value = data.Wins
	wins.Parent = leaderstats
end

local function syncLeaderstats(player: Player, data: PlayerData)
	local ls = player:FindFirstChild("leaderstats")
	if not ls then return end
	local s = ls:FindFirstChild("Stage")
	local c = ls:FindFirstChild("Coins")
	local w = ls:FindFirstChild("Wins")
	if s and s:IsA("IntValue") then s.Value = data.Stage end
	if c and c:IsA("IntValue") then c.Value = data.Coins end
	if w and w:IsA("IntValue") then w.Value = data.Wins end
end

function PlayerDataService:Get(player: Player): PlayerData?
	return cache[player]
end

function PlayerDataService:Replicate(player: Player)
	local data = cache[player]
	if not data then return end
	syncLeaderstats(player, data)
	Remotes:GetEvent("PlayerDataUpdated"):FireClient(player, {
		Stage = data.Stage,
		Coins = data.Coins,
		Wins = data.Wins,
		OwnedItems = data.OwnedItems,
	})
end

function PlayerDataService:AddCoins(player: Player, amount: number)
	local data = cache[player]
	if not data then return end
	data.Coins = math.max(0, data.Coins + amount)
	self:Replicate(player)
end

function PlayerDataService:TrySpendCoins(player: Player, amount: number): boolean
	local data = cache[player]
	if not data then return false end
	if data.Coins < amount then return false end
	data.Coins -= amount
	self:Replicate(player)
	return true
end

function PlayerDataService:SetStage(player: Player, stage: number)
	local data = cache[player]
	if not data then return end
	if stage > data.Stage then
		data.Stage = stage
		self:Replicate(player)
	end
end

function PlayerDataService:AddWin(player: Player)
	local data = cache[player]
	if not data then return end
	data.Wins += Config.WinsForFinish
	self:Replicate(player)
end

function PlayerDataService:GrantItem(player: Player, itemId: string)
	local data = cache[player]
	if not data then return end
	data.OwnedItems[itemId] = true
	self:Replicate(player)
end

function PlayerDataService:HasItem(player: Player, itemId: string): boolean
	local data = cache[player]
	if not data then return false end
	return data.OwnedItems[itemId] == true
end

local function onPlayerAdded(player: Player)
	local data = loadFromStore(player.UserId)
	cache[player] = data
	setupLeaderstats(player, data)
end

local function onPlayerRemoving(player: Player)
	local data = cache[player]
	if data then
		saveToStore(player.UserId, data)
	end
	cache[player] = nil
end

function PlayerDataService:Init()
	dataStore = safeGetStore()

	Players.PlayerAdded:Connect(onPlayerAdded)
	Players.PlayerRemoving:Connect(onPlayerRemoving)

	-- Handle players that joined before init (rare).
	for _, p in ipairs(Players:GetPlayers()) do
		if not cache[p] then
			onPlayerAdded(p)
		end
	end

	-- Autosave loop
	task.spawn(function()
		while true do
			task.wait(Config.AutoSaveInterval)
			for player, data in pairs(cache) do
				saveToStore(player.UserId, data)
			end
		end
	end)

	-- Save on shutdown
	game:BindToClose(function()
		for player, data in pairs(cache) do
			saveToStore(player.UserId, data)
		end
		if RunService:IsStudio() then
			task.wait(0.5)
		else
			task.wait(2)
		end
	end)

	-- Remote: client asks for its data
	Remotes:GetFunction("GetPlayerData").OnServerInvoke = function(player: Player)
		local data = cache[player]
		if not data then
			return defaultData()
		end
		return {
			Stage = data.Stage,
			Coins = data.Coins,
			Wins = data.Wins,
			OwnedItems = data.OwnedItems,
		}
	end
end

return PlayerDataService
