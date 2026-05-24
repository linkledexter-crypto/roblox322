--!nonstrict
--[[
	PlayerDataService.luau
	Owns the per-player state: Stage, Coins, Wins, OwnedItems and active
	temporary boosts. Synchronizes a `leaderstats` Folder for the default
	Roblox leaderboard, replicates the full PlayerData to the owning client
	via Remotes.DataUpdated, and persists across sessions with DataStoreService.

	The server is the only writer. Clients never set values directly — they
	go through ShopService / DonationService / ObbyService, all of which
	call into this module.
]]

local Players = game:GetService("Players")
local DataStoreService = game:GetService("DataStoreService")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Remotes = require(Shared:WaitForChild("Remotes"))

local PlayerDataService = {}

local store: DataStore? = nil
do
	local ok, ds = pcall(function()
		return DataStoreService:GetDataStore(Config.DataStore.Name)
	end)
	if ok then
		store = ds
	else
		warn("[PlayerDataService] DataStore unavailable (Studio without API access?). Running in-memory only.")
	end
end

-- player -> PlayerData
local data: { [Player]: any } = {}
-- player -> active boost descriptors { [shopItemId] = { Effect = {...}, expiresAt = number? } }
local boosts: { [Player]: { [string]: any } } = {}

local function defaultData()
	return {
		Stage = 1,
		Coins = 0,
		Wins = 0,
		OwnedItems = {},
	}
end

local function clampCoins(v: number): number
	if v < 0 then return 0 end
	if v > Config.MaxCoins then return Config.MaxCoins end
	return math.floor(v)
end

local function ensureLeaderstats(player: Player)
	local folder = player:FindFirstChild("leaderstats")
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = "leaderstats"
		folder.Parent = player
	end

	local function ensureInt(name)
		local v = folder:FindFirstChild(name)
		if not v then
			v = Instance.new("IntValue")
			v.Name = name
			v.Parent = folder
		end
		return v
	end

	ensureInt("Stage")
	ensureInt("Coins")
	ensureInt("Wins")
end

local function syncLeaderstats(player: Player)
	local d = data[player]
	if not d then return end
	local folder = player:FindFirstChild("leaderstats")
	if not folder then return end
	folder.Stage.Value = d.Stage
	folder.Coins.Value = d.Coins
	folder.Wins.Value = d.Wins
end

local function pushToClient(player: Player)
	local d = data[player]
	if not d then return end
	Remotes.DataUpdated:FireClient(player, d)
end

------------------------------------------------------------
-- Public API
------------------------------------------------------------

function PlayerDataService.Get(player: Player)
	return data[player]
end

function PlayerDataService.Has(player: Player): boolean
	return data[player] ~= nil
end

function PlayerDataService.Replicate(player: Player)
	syncLeaderstats(player)
	pushToClient(player)
end

function PlayerDataService.SetStage(player: Player, stage: number)
	local d = data[player]
	if not d then return end
	stage = math.max(1, math.floor(stage))
	if stage > d.Stage then
		d.Stage = stage
		PlayerDataService.Replicate(player)
	end
end

function PlayerDataService.AddCoins(player: Player, amount: number): number
	local d = data[player]
	if not d then return 0 end
	if amount > 0 then
		local mult = PlayerDataService.GetCoinMultiplier(player)
		amount = math.floor(amount * mult)
	end
	d.Coins = clampCoins(d.Coins + amount)
	PlayerDataService.Replicate(player)
	return amount
end

function PlayerDataService.SpendCoins(player: Player, amount: number): boolean
	local d = data[player]
	if not d then return false end
	amount = math.floor(amount)
	if amount <= 0 then return false end
	if d.Coins < amount then return false end
	d.Coins = clampCoins(d.Coins - amount)
	PlayerDataService.Replicate(player)
	return true
end

function PlayerDataService.AddWin(player: Player)
	local d = data[player]
	if not d then return end
	d.Wins += 1
	d.Stage = 1
	PlayerDataService.Replicate(player)
end

function PlayerDataService.GrantItem(player: Player, itemId: string)
	local d = data[player]
	if not d then return end
	d.OwnedItems[itemId] = true
	PlayerDataService.Replicate(player)
end

function PlayerDataService.OwnsItem(player: Player, itemId: string): boolean
	local d = data[player]
	if not d then return false end
	return d.OwnedItems[itemId] == true
end

------------------------------------------------------------
-- Boosts (temporary + permanent stat multipliers)
------------------------------------------------------------

local function recomputeCharacter(player: Player)
	local char = player.Character
	if not char then return end
	local hum = char:FindFirstChildOfClass("Humanoid")
	if not hum then return end

	local walk = Config.DefaultWalkSpeed
	local jump = Config.DefaultJumpPower

	for _, b in pairs(boosts[player] or {}) do
		local eff = b.Effect
		if eff.WalkSpeedMultiplier then walk = walk * eff.WalkSpeedMultiplier end
		if eff.JumpPowerMultiplier then jump = jump * eff.JumpPowerMultiplier end
	end

	hum.WalkSpeed = walk
	hum.JumpPower = jump
end

function PlayerDataService.ApplyBoost(player: Player, id: string, effect: { [string]: any }, duration: number?)
	boosts[player] = boosts[player] or {}
	boosts[player][id] = {
		Effect = effect,
		expiresAt = duration and (os.clock() + duration) or nil,
	}
	recomputeCharacter(player)
	Remotes.BoostStarted:FireClient(player, id, effect, duration)

	if duration then
		task.delay(duration, function()
			local b = boosts[player] and boosts[player][id]
			if b and b.expiresAt and os.clock() >= b.expiresAt - 0.05 then
				boosts[player][id] = nil
				recomputeCharacter(player)
				if player.Parent then
					Remotes.BoostEnded:FireClient(player, id)
				end
			end
		end)
	end
end

function PlayerDataService.GetCoinMultiplier(player: Player): number
	local mult = 1
	-- Bonus when replaying after at least one Win.
	local d = data[player]
	if d and d.Wins > 0 then
		mult = mult * Config.Rewards.WinCoinMultiplier
	end
	for _, b in pairs(boosts[player] or {}) do
		if b.Effect.CoinMultiplier then
			mult = mult * b.Effect.CoinMultiplier
		end
	end
	return mult
end

function PlayerDataService.RefreshCharacter(player: Player)
	recomputeCharacter(player)
end

------------------------------------------------------------
-- Persistence
------------------------------------------------------------

local function loadFromStore(userId: number)
	if not store then return defaultData() end
	local ok, result = pcall(function()
		return store:GetAsync(tostring(userId))
	end)
	if not ok or result == nil then
		return defaultData()
	end
	-- Forward-compatible merge against defaults.
	local fresh = defaultData()
	for k, v in pairs(fresh) do
		if result[k] == nil then result[k] = v end
	end
	if type(result.OwnedItems) ~= "table" then
		result.OwnedItems = {}
	end
	return result
end

local function saveToStore(userId: number, d)
	if not store then return end
	local payload = {
		Stage = d.Stage,
		Coins = d.Coins,
		Wins = d.Wins,
		OwnedItems = d.OwnedItems,
	}
	local ok, err = pcall(function()
		store:SetAsync(tostring(userId), payload)
	end)
	if not ok then
		warn("[PlayerDataService] save failed for", userId, err)
	end
end

local function onPlayerAdded(player: Player)
	ensureLeaderstats(player)
	local d = loadFromStore(player.UserId)
	data[player] = d
	boosts[player] = {}
	syncLeaderstats(player)
	-- Defer the client push until they're ready to receive it.
	task.defer(function()
		if player.Parent then
			pushToClient(player)
		end
	end)
end

local function onPlayerRemoving(player: Player)
	local d = data[player]
	if d and Config.DataStore.SaveOnLeave then
		saveToStore(player.UserId, d)
	end
	data[player] = nil
	boosts[player] = nil
end

function PlayerDataService.Start()
	Players.PlayerAdded:Connect(onPlayerAdded)
	Players.PlayerRemoving:Connect(onPlayerRemoving)
	for _, p in ipairs(Players:GetPlayers()) do
		task.spawn(onPlayerAdded, p)
	end

	-- Periodic auto-save in case of server crash.
	task.spawn(function()
		while true do
			task.wait(Config.AutoSaveInterval)
			for player, d in pairs(data) do
				saveToStore(player.UserId, d)
			end
		end
	end)

	-- Best-effort flush on server shutdown.
	game:BindToClose(function()
		for player, d in pairs(data) do
			saveToStore(player.UserId, d)
		end
		if RunService:IsStudio() then
			task.wait(1)
		else
			task.wait(3)
		end
	end)

	-- Provide a RemoteFunction so the client can pull data on demand
	-- (e.g. on UI open before the first DataUpdated arrives).
	Remotes.GetData.OnServerInvoke = function(player)
		return data[player]
	end
end

return PlayerDataService
