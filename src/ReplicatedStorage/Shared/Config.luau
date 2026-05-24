--!strict
--[[
	Config.luau
	Central configuration for the obby. Tunable values, stage layout,
	shop items, and Roblox monetization IDs all live here.

	IMPORTANT: All Roblox product / gamepass IDs below are PLACEHOLDERS (0).
	After publishing the place, create Dev Products / Game Passes on the
	Roblox Creator Dashboard and paste their numeric IDs into the marked
	fields. The server already routes purchase prompts and receipts through
	these IDs, so swapping them in is enough to enable real Robux purchases.
]]

local Config = {}

------------------------------------------------------------
-- General gameplay tuning
------------------------------------------------------------
Config.RespawnDelay = 0.5         -- seconds before forcing respawn after death
Config.DefaultWalkSpeed = 16
Config.DefaultJumpPower = 50
Config.AutoSaveInterval = 60      -- seconds between background data saves
Config.MaxCoins = 1_000_000_000
Config.Debug = false

------------------------------------------------------------
-- Obby layout (consumed by ObbyService when building stages)
------------------------------------------------------------
Config.Obby = {
	Origin = Vector3.new(0, 10, 0),
	StageSpacing = 60,            -- Z distance between stage start anchors
	PlatformSize = Vector3.new(10, 1, 10),
	PathColor = Color3.fromRGB(50, 110, 200),
	CheckpointColor = Color3.fromRGB(80, 220, 110),
	KillColor = Color3.fromRGB(220, 60, 60),
	LaserColor = Color3.fromRGB(255, 70, 70),
	SpeedPadColor = Color3.fromRGB(255, 220, 0),
	JumpPadColor = Color3.fromRGB(0, 200, 255),
	FinishColor = Color3.fromRGB(255, 220, 0),
	BaseplateSize = Vector3.new(2048, 2, 2048),
	VoidY = -100,                 -- below this Y the player dies
}

-- Each stage is a difficulty bucket. ObbyService uses these flags to
-- procedurally compose obstacles for the stage. Easy to extend.
Config.Stages = {
	{ name = "Warm Up", obstacles = { "Path" } },
	{ name = "Moving Platforms", obstacles = { "MovingPlatforms" } },
	{ name = "Disappearing Tiles", obstacles = { "DisappearingPath" } },
	{ name = "Speed Run", obstacles = { "SpeedPads", "Path" } },
	{ name = "Jump Pads", obstacles = { "JumpPads" } },
	{ name = "Laser Field", obstacles = { "Lasers" } },
	{ name = "Spinners", obstacles = { "Spinners" } },
	{ name = "Killparts", obstacles = { "KillTiles" } },
	{ name = "Combo", obstacles = { "MovingPlatforms", "Lasers" } },
	{ name = "Final Push", obstacles = { "DisappearingPath", "Spinners", "Lasers" } },
}

------------------------------------------------------------
-- Rewards
------------------------------------------------------------
Config.Rewards = {
	CoinsPerStage = 25,
	FinishBonusCoins = 250,
	WinCoinMultiplier = 2,        -- replays after a Win give more coins
}

------------------------------------------------------------
-- Shop (coin economy — handled entirely server-side)
-- Boosts that are temporary use Duration (seconds).
------------------------------------------------------------
Config.Shop = {
	SpeedBoost = {
		Id = "SpeedBoost",
		Name = "Speed Boost",
		Description = "+50% walk speed for 60s",
		Price = 100,
		Duration = 60,
		Effect = { WalkSpeedMultiplier = 1.5 },
	},
	JumpBoost = {
		Id = "JumpBoost",
		Name = "Jump Boost",
		Description = "+50% jump power for 60s",
		Price = 100,
		Duration = 60,
		Effect = { JumpPowerMultiplier = 1.5 },
	},
	DoubleCoins = {
		Id = "DoubleCoins",
		Name = "Double Coins",
		Description = "2x coin rewards for 5 minutes",
		Price = 250,
		Duration = 300,
		Effect = { CoinMultiplier = 2 },
	},
	Trail = {
		Id = "Trail",
		Name = "Rainbow Trail",
		Description = "Permanent trail effect",
		Price = 500,
		Permanent = true,
		Effect = { Trail = true },
	},
}

-- Display order for the shop UI.
Config.ShopOrder = { "SpeedBoost", "JumpBoost", "DoubleCoins", "Trail" }

------------------------------------------------------------
-- Donations (Roblox Developer Products — one-time Robux purchases)
-- TODO: replace each `ProductId = 0` with the real numeric Dev Product ID
-- from your Roblox Creator Dashboard.
------------------------------------------------------------
Config.DevProducts = {
	SkipStage = {
		Id = "SkipStage",
		ProductId = 0, -- TODO: replace with real Dev Product ID
		Name = "Skip Stage",
		Description = "Instantly skip the current stage.",
		Robux = 25,
		Action = "SkipStage",
	},
	Donate5 = {
		Id = "Donate5",
		ProductId = 0, -- TODO: replace with real Dev Product ID (5 R$)
		Name = "Donate 5 Robux",
		Description = "Support the developer.",
		Robux = 5,
		Action = "Donate",
	},
	Donate25 = {
		Id = "Donate25",
		ProductId = 0, -- TODO: replace with real Dev Product ID (25 R$)
		Name = "Donate 25 Robux",
		Description = "Support the developer.",
		Robux = 25,
		Action = "Donate",
	},
	Donate100 = {
		Id = "Donate100",
		ProductId = 0, -- TODO: replace with real Dev Product ID (100 R$)
		Name = "Donate 100 Robux",
		Description = "Be a hero. Thank you!",
		Robux = 100,
		Action = "Donate",
	},
}

Config.DevProductOrder = { "SkipStage", "Donate5", "Donate25", "Donate100" }

------------------------------------------------------------
-- Game Passes (Roblox Game Passes — persistent ownership)
-- TODO: replace each `PassId = 0` with the real numeric Game Pass ID.
------------------------------------------------------------
Config.GamePasses = {
	SpeedCoil = {
		Id = "SpeedCoil",
		PassId = 0, -- TODO: replace with real Game Pass ID
		Name = "Speed Coil",
		Description = "Permanently +30% walk speed.",
		Robux = 99,
		Effect = { WalkSpeedMultiplier = 1.3 },
	},
	GravityCoil = {
		Id = "GravityCoil",
		PassId = 0, -- TODO: replace with real Game Pass ID
		Name = "Gravity Coil",
		Description = "Permanently +50% jump power.",
		Robux = 99,
		Effect = { JumpPowerMultiplier = 1.5 },
	},
	VIP = {
		Id = "VIP",
		PassId = 0, -- TODO: replace with real Game Pass ID
		Name = "VIP",
		Description = "Daily coins, VIP chat tag, 2x coin rewards.",
		Robux = 249,
		Effect = { CoinMultiplier = 2, VIPTag = true },
	},
}

Config.GamePassOrder = { "SpeedCoil", "GravityCoil", "VIP" }

------------------------------------------------------------
-- DataStore
------------------------------------------------------------
Config.DataStore = {
	-- Bump this to invalidate all saved data after a breaking schema change.
	Name = "ObbyPlayerData_v1",
	SaveOnLeave = true,
}

return Config
