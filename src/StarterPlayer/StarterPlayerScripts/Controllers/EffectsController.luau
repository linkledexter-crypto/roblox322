--!strict
-- Visual / audio side of server-granted effects. Shows a small countdown
-- chip on the HUD while a timed effect is active.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared:WaitForChild("Remotes"))

local EffectsController = {}
EffectsController.__index = EffectsController

EffectsController._ui = nil
EffectsController._activeChips = {} :: { [string]: { label: TextLabel, expire: number } }
EffectsController._chipHolder = nil :: Frame?

local function makeChipHolder(parent: ScreenGui): Frame
	local frame = Instance.new("Frame")
	frame.Name = "EffectsChips"
	frame.BackgroundTransparency = 1
	frame.AnchorPoint = Vector2.new(0, 0)
	frame.Position = UDim2.fromOffset(16, 150)
	frame.Size = UDim2.fromOffset(220, 200)
	frame.Parent = parent

	local list = Instance.new("UIListLayout")
	list.Padding = UDim.new(0, 4)
	list.Parent = frame
	return frame
end

function EffectsController:_addChip(effectName: string, duration: number?)
	local existing = self._activeChips[effectName]
	if existing then
		if duration then
			existing.expire = os.clock() + duration
		end
		return
	end
	local label = Instance.new("TextLabel")
	label.BackgroundColor3 = Color3.fromRGB(40, 44, 56)
	label.BackgroundTransparency = 0.1
	label.BorderSizePixel = 0
	label.Font = Enum.Font.GothamBold
	label.TextColor3 = Color3.fromRGB(245, 245, 250)
	label.TextSize = 14
	label.Size = UDim2.new(1, 0, 0, 28)
	label.Text = effectName
	label.Parent = self._chipHolder
	do
		local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, 8); c.Parent = label
		local s = Instance.new("UIStroke"); s.Color = Color3.fromRGB(70, 80, 100); s.Parent = label
	end
	self._activeChips[effectName] = {
		label = label,
		expire = duration and (os.clock() + duration) or math.huge,
	}
end

function EffectsController:_removeChip(effectName: string)
	local chip = self._activeChips[effectName]
	if not chip then return end
	chip.label:Destroy()
	self._activeChips[effectName] = nil
end

function EffectsController:Init(uiController)
	self._ui = uiController
	local gui = Players.LocalPlayer:WaitForChild("PlayerGui"):WaitForChild("ObbyGui")
	self._chipHolder = makeChipHolder(gui)

	Remotes:GetEvent("EffectGranted").OnClientEvent:Connect(function(name, duration)
		self:_addChip(tostring(name), tonumber(duration) or nil)
	end)

	Remotes:GetEvent("EffectExpired").OnClientEvent:Connect(function(name)
		self:_removeChip(tostring(name))
	end)

	RunService.Heartbeat:Connect(function()
		local now = os.clock()
		for name, chip in pairs(self._activeChips) do
			if chip.expire == math.huge then
				chip.label.Text = name
			else
				local remaining = math.max(0, chip.expire - now)
				chip.label.Text = ("%s — %ds"):format(name, math.floor(remaining))
				if remaining <= 0 then
					self:_removeChip(name)
				end
			end
		end
	end)
end

return EffectsController
