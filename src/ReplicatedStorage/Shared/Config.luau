--!strict
-- Centralized configuration. Replace placeholder IDs with real Roblox
-- product/gamepass IDs before publishing.

local Config = {}

-- =========================================================================
-- Coins / progression
-- =========================================================================
Config.CoinsPerStage = 10        -- coins granted for reaching a new stage
Config.CoinsForFinish = 250      -- bonus coins for finishing the obby
Config.WinsForFinish = 1         -- wins added per full clear

-- =========================================================================
-- Stages
-- =========================================================================
-- Each stage = a single "level" between two checkpoints. The obby builder
-- generates platforms for each stage based on its `kind`.
--
-- Supported kinds:
--   "basic"     : simple jump platforms
--   "lasers"    : platforms with deadly lasers to jump over
--   "moving"    : horizontally moving platforms
--   "vanishing" : platforms that disappear shortly after being touched
--   "spinners"  : rotating beams to dodge
--   "speedpads" : speed pads that boost the player
--   "jumppads"  : jump pads that launch the player
--   "killfloor" : narrow path over kill floor
Config.Stages = {
	{ kind = "basic",      name = "Warmup" },
	{ kind = "lasers",     name = "Laser Hop" },
	{ kind = "moving",     name = "Moving Platforms" },
	{ kind = "vanishing",  name = "Vanishing Tiles" },
	{ kind = "spinners",   name = "Spinning Beams" },
	{ kind = "speedpads",  name = "Speed Run" },
	{ kind = "jumppads",   name = "Jump Madness" },
	{ kind = "killfloor",  name = "Final Stretch" },
}

-- Spacing between checkpoints in studs (along +X axis).
Config.StageLength = 80
Config.StageSpacing = 100  -- distance between successive checkpoints
Config.SpawnHeight = 4     -- platform Y offset from baseplate top

-- =========================================================================
-- Shop items (purchased with in-game coins)
-- =========================================================================
Config.ShopItems = {
	SpeedBoost = {
		id = "SpeedBoost",
		displayName = "Speed Boost",
		description = "+8 WalkSpeed for 60 seconds.",
		cost = 100,
		duration = 60,
		walkSpeedBonus = 8,
	},
	JumpBoost = {
		id = "JumpBoost",
		displayName = "Jump Boost",
		description = "+20 JumpPower for 60 seconds.",
		cost = 100,
		duration = 60,
		jumpPowerBonus = 20,
	},
	MegaSpeed = {
		id = "MegaSpeed",
		displayName = "Mega Speed",
		description = "+16 WalkSpeed for 30 seconds.",
		cost = 250,
		duration = 30,
		walkSpeedBonus = 16,
	},
	Trail = {
		id = "Trail",
		displayName = "Rainbow Trail",
		description = "Permanent rainbow trail.",
		cost = 500,
		permanent = true,
		grants = "Trail",
	},
}

-- =========================================================================
-- Robux donations / gamepasses / dev products (PLACEHOLDER IDs)
-- =========================================================================
-- TODO: After publishing the place to Roblox, replace each `id = 0` below
-- with the real asset id from the Roblox creator dashboard. Until then,
-- purchase prompts will silently fail in Studio test mode (expected).
Config.Gamepasses = {
	VIP = {
		id = 0, -- TODO: insert real Gamepass ID
		displayName = "VIP",
		description = "Daily coins bonus + VIP chat tag.",
		priceRobux = 199,
	},
	SpeedCoil = {
		id = 0, -- TODO: insert real Gamepass ID
		displayName = "Speed Coil",
		description = "Permanent Speed Coil tool in your backpack.",
		priceRobux = 99,
	},
	GravityCoil = {
		id = 0, -- TODO: insert real Gamepass ID
		displayName = "Gravity Coil",
		description = "Permanent Gravity Coil tool in your backpack.",
		priceRobux = 99,
	},
}

Config.DeveloperProducts = {
	SkipStage = {
		id = 0, -- TODO: insert real Developer Product ID
		displayName = "Skip Stage",
		description = "Instantly teleport to the next checkpoint.",
		priceRobux = 25,
		action = "SkipStage",
	},
	Donate5 = {
		id = 0, -- TODO: insert real Developer Product ID
		displayName = "Donate 5",
		description = "Support the developer.",
		priceRobux = 5,
		action = "Donate",
	},
	Donate25 = {
		id = 0, -- TODO: insert real Developer Product ID
		displayName = "Donate 25",
		description = "Support the developer.",
		priceRobux = 25,
		action = "Donate",
	},
	Donate100 = {
		id = 0, -- TODO: insert real Developer Product ID
		displayName = "Donate 100",
		description = "Big donation, big thanks!",
		priceRobux = 100,
		action = "Donate",
	},
}

-- =========================================================================
-- Defaults
-- =========================================================================
Config.Defaults = {
	WalkSpeed = 16,
	JumpPower = 50,
	StartingCoins = 0,
	StartingStage = 1,
	StartingWins = 0,
}

-- =========================================================================
-- DataStore
-- =========================================================================
Config.DataStoreName = "ObbyMVP_PlayerData_v1"
Config.AutoSaveInterval = 60 -- seconds

return Config
