--!strict
--[[
	Types.luau
	Shared Luau type definitions used by server and client modules.
]]

export type PlayerData = {
	Stage: number,
	Coins: number,
	Wins: number,
	OwnedItems: { [string]: boolean },
}

export type ShopItem = {
	Id: string,
	Name: string,
	Description: string,
	Price: number,
	Duration: number?,
	Permanent: boolean?,
	Effect: { [string]: any },
}

export type DevProduct = {
	Id: string,
	ProductId: number,
	Name: string,
	Description: string,
	Robux: number,
	Action: string,
}

export type GamePass = {
	Id: string,
	PassId: number,
	Name: string,
	Description: string,
	Robux: number,
	Effect: { [string]: any },
}

export type PurchaseResult = {
	ok: boolean,
	message: string?,
	data: PlayerData?,
}

return {}
