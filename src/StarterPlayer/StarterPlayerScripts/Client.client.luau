--!strict
-- Client bootstrap. Starts the controllers.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local Shared = ReplicatedStorage:WaitForChild("Shared")
require(Shared:WaitForChild("Remotes")) -- ensure folder is found

local playerScripts = Players.LocalPlayer:WaitForChild("PlayerScripts")
local controllers = playerScripts:WaitForChild("Controllers")

local UIController       = require(controllers:WaitForChild("UIController"))
local ShopController     = require(controllers:WaitForChild("ShopController"))
local EffectsController  = require(controllers:WaitForChild("EffectsController"))

UIController:Init()
ShopController:Init(UIController)
EffectsController:Init(UIController)

print("[ObbyMVP] Client ready.")
