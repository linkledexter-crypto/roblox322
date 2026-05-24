--!strict
-- Shared type definitions for both client and server.

export type PlayerData = {
	Stage: number,
	Coins: number,
	Wins: number,
	OwnedItems: { [string]: boolean }, -- shop items that are permanent (e.g. Trail)
}

export type ShopItem = {
	id: string,
	displayName: string,
	description: string,
	cost: number,
	duration: number?,
	walkSpeedBonus: number?,
	jumpPowerBonus: number?,
	permanent: boolean?,
	grants: string?,
}

export type Gamepass = {
	id: number,
	displayName: string,
	description: string,
	priceRobux: number,
}

export type DeveloperProduct = {
	id: number,
	displayName: string,
	description: string,
	priceRobux: number,
	action: string,
}

export type NotificationKind = "info" | "error" | "success"

return {}
