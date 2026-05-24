--!strict
-- Builds the in-game HUD at runtime under StarterGui.ObbyGui:
--   - Top-left stats panel (Stage / Coins / Wins)
--   - Right-side action buttons (Shop, Donate, Skip, Respawn)
--   - Toast-style notifications
-- Also surfaces helpers used by ShopController to open the shop/donate modals.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared:WaitForChild("Remotes"))

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local UIController = {}
UIController.__index = UIController

UIController._gui = nil :: ScreenGui?
UIController._statsLabels = {} :: { [string]: TextLabel }
UIController._notificationsHolder = nil :: Frame?
UIController._modalsHolder = nil :: Frame?
UIController._buttonsHolder = nil :: Frame?

-- =========================================================================
-- Build helpers
-- =========================================================================

local THEME = {
	bg = Color3.fromRGB(28, 30, 38),
	bgAlt = Color3.fromRGB(40, 44, 56),
	border = Color3.fromRGB(70, 80, 100),
	text = Color3.fromRGB(245, 245, 250),
	subtle = Color3.fromRGB(180, 185, 200),
	accent = Color3.fromRGB(120, 200, 255),
	good = Color3.fromRGB(120, 220, 120),
	bad = Color3.fromRGB(255, 100, 100),
	gold = Color3.fromRGB(255, 215, 80),
}

local function corner(parent: Instance, radius: number?)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius or 8)
	c.Parent = parent
	return c
end

local function stroke(parent: Instance, color: Color3?, thickness: number?)
	local s = Instance.new("UIStroke")
	s.Color = color or THEME.border
	s.Thickness = thickness or 1
	s.Parent = parent
	return s
end

local function listLayout(parent: Instance, padding: number, fillDirection: Enum.FillDirection?, horizontal: Enum.HorizontalAlignment?, vertical: Enum.VerticalAlignment?)
	local l = Instance.new("UIListLayout")
	l.Padding = UDim.new(0, padding)
	l.FillDirection = fillDirection or Enum.FillDirection.Vertical
	l.HorizontalAlignment = horizontal or Enum.HorizontalAlignment.Left
	l.VerticalAlignment = vertical or Enum.VerticalAlignment.Top
	l.SortOrder = Enum.SortOrder.LayoutOrder
	l.Parent = parent
	return l
end

local function padding(parent: Instance, p: number)
	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0, p)
	pad.PaddingBottom = UDim.new(0, p)
	pad.PaddingLeft = UDim.new(0, p)
	pad.PaddingRight = UDim.new(0, p)
	pad.Parent = parent
	return pad
end

local function makeButton(text: string, color: Color3?): TextButton
	local b = Instance.new("TextButton")
	b.AutoButtonColor = true
	b.BackgroundColor3 = color or THEME.bgAlt
	b.BorderSizePixel = 0
	b.Font = Enum.Font.GothamBold
	b.TextColor3 = THEME.text
	b.TextSize = 16
	b.Size = UDim2.new(1, 0, 0, 40)
	b.Text = text
	corner(b, 8)
	stroke(b)
	return b
end

-- =========================================================================
-- Stats panel
-- =========================================================================

function UIController:_buildStatsPanel(parent: ScreenGui)
	local frame = Instance.new("Frame")
	frame.Name = "Stats"
	frame.BackgroundColor3 = THEME.bg
	frame.BackgroundTransparency = 0.1
	frame.BorderSizePixel = 0
	frame.AnchorPoint = Vector2.new(0, 0)
	frame.Position = UDim2.new(0, 16, 0, 16)
	frame.Size = UDim2.new(0, 220, 0, 120)
	frame.Parent = parent
	corner(frame, 12)
	stroke(frame)
	padding(frame, 12)

	listLayout(frame, 4)

	local function row(name: string, label: string)
		local container = Instance.new("Frame")
		container.BackgroundTransparency = 1
		container.Size = UDim2.new(1, 0, 0, 28)
		container.Parent = frame

		local key = Instance.new("TextLabel")
		key.BackgroundTransparency = 1
		key.Font = Enum.Font.GothamMedium
		key.TextColor3 = THEME.subtle
		key.TextSize = 16
		key.TextXAlignment = Enum.TextXAlignment.Left
		key.Text = label
		key.Size = UDim2.new(0.5, 0, 1, 0)
		key.Parent = container

		local value = Instance.new("TextLabel")
		value.Name = name .. "Value"
		value.BackgroundTransparency = 1
		value.Font = Enum.Font.GothamBold
		value.TextColor3 = THEME.text
		value.TextSize = 18
		value.TextXAlignment = Enum.TextXAlignment.Right
		value.Text = "0"
		value.Size = UDim2.new(0.5, 0, 1, 0)
		value.Position = UDim2.new(0.5, 0, 0, 0)
		value.Parent = container

		self._statsLabels[name] = value
	end

	row("Stage", "Stage")
	row("Coins", "Coins")
	row("Wins", "Wins")
end

-- =========================================================================
-- Side buttons
-- =========================================================================

function UIController:_buildButtons(parent: ScreenGui)
	local frame = Instance.new("Frame")
	frame.Name = "Buttons"
	frame.BackgroundTransparency = 1
	frame.AnchorPoint = Vector2.new(1, 0.5)
	frame.Position = UDim2.new(1, -16, 0.5, 0)
	frame.Size = UDim2.new(0, 160, 0, 240)
	frame.Parent = parent
	listLayout(frame, 8, Enum.FillDirection.Vertical)
	self._buttonsHolder = frame

	local shopBtn = makeButton("Shop", THEME.accent)
	shopBtn.LayoutOrder = 1
	shopBtn.Parent = frame

	local donateBtn = makeButton("Donate", THEME.gold)
	donateBtn.TextColor3 = Color3.fromRGB(50, 40, 0)
	donateBtn.LayoutOrder = 2
	donateBtn.Parent = frame

	local skipBtn = makeButton("Skip Stage", Color3.fromRGB(220, 130, 250))
	skipBtn.LayoutOrder = 3
	skipBtn.Parent = frame

	local respawnBtn = makeButton("Respawn", THEME.bad)
	respawnBtn.LayoutOrder = 4
	respawnBtn.Parent = frame

	self.ShopButton = shopBtn
	self.DonateButton = donateBtn
	self.SkipButton = skipBtn
	self.RespawnButton = respawnBtn

	respawnBtn.MouseButton1Click:Connect(function()
		Remotes:GetEvent("RequestRespawn"):FireServer()
	end)
	skipBtn.MouseButton1Click:Connect(function()
		Remotes:GetEvent("RequestSkipStage"):FireServer()
	end)
end

-- =========================================================================
-- Notifications
-- =========================================================================

function UIController:_buildNotifications(parent: ScreenGui)
	local frame = Instance.new("Frame")
	frame.Name = "Notifications"
	frame.BackgroundTransparency = 1
	frame.AnchorPoint = Vector2.new(0.5, 1)
	frame.Position = UDim2.new(0.5, 0, 1, -16)
	frame.Size = UDim2.new(0, 420, 0, 200)
	frame.Parent = parent
	listLayout(frame, 6, Enum.FillDirection.Vertical, Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Bottom)
	self._notificationsHolder = frame
end

function UIController:Notify(message: string, kind: string?)
	local holder = self._notificationsHolder
	if not holder then return end
	local color = THEME.bgAlt
	if kind == "success" then color = THEME.good
	elseif kind == "error" then color = THEME.bad
	end

	local toast = Instance.new("TextLabel")
	toast.BackgroundColor3 = color
	toast.BackgroundTransparency = 0.1
	toast.BorderSizePixel = 0
	toast.Font = Enum.Font.GothamBold
	toast.TextColor3 = Color3.fromRGB(20, 22, 28)
	toast.TextSize = 16
	toast.Size = UDim2.new(1, 0, 0, 36)
	toast.Text = message
	toast.Parent = holder
	corner(toast, 8)

	task.delay(3.5, function()
		local fade = TweenService:Create(toast, TweenInfo.new(0.4), {
			BackgroundTransparency = 1,
			TextTransparency = 1,
		})
		fade:Play()
		fade.Completed:Wait()
		toast:Destroy()
	end)
end

-- =========================================================================
-- Modal helpers (used by ShopController)
-- =========================================================================

function UIController:_buildModals(parent: ScreenGui)
	local frame = Instance.new("Frame")
	frame.Name = "Modals"
	frame.BackgroundTransparency = 1
	frame.Size = UDim2.fromScale(1, 1)
	frame.Parent = parent
	self._modalsHolder = frame
end

function UIController:CreateModal(title: string): (Frame, Frame)
	-- Returns (overlay, contentFrame). Caller fills contentFrame.
	local overlay = Instance.new("Frame")
	overlay.Name = title .. "Overlay"
	overlay.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
	overlay.BackgroundTransparency = 0.4
	overlay.BorderSizePixel = 0
	overlay.Size = UDim2.fromScale(1, 1)
	overlay.Visible = false
	overlay.ZIndex = 10
	overlay.Parent = self._modalsHolder

	local panel = Instance.new("Frame")
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.fromScale(0.5, 0.5)
	panel.Size = UDim2.fromOffset(520, 460)
	panel.BackgroundColor3 = THEME.bg
	panel.BorderSizePixel = 0
	panel.ZIndex = 11
	panel.Parent = overlay
	corner(panel, 12)
	stroke(panel)

	local header = Instance.new("Frame")
	header.BackgroundColor3 = THEME.bgAlt
	header.BorderSizePixel = 0
	header.Size = UDim2.new(1, 0, 0, 48)
	header.ZIndex = 12
	header.Parent = panel
	corner(header, 12)

	local titleLabel = Instance.new("TextLabel")
	titleLabel.BackgroundTransparency = 1
	titleLabel.Font = Enum.Font.GothamBold
	titleLabel.TextColor3 = THEME.text
	titleLabel.TextSize = 22
	titleLabel.Text = title
	titleLabel.Size = UDim2.new(1, -56, 1, 0)
	titleLabel.Position = UDim2.fromOffset(16, 0)
	titleLabel.TextXAlignment = Enum.TextXAlignment.Left
	titleLabel.ZIndex = 13
	titleLabel.Parent = header

	local close = Instance.new("TextButton")
	close.AutoButtonColor = true
	close.BackgroundColor3 = THEME.bad
	close.BorderSizePixel = 0
	close.Font = Enum.Font.GothamBold
	close.TextColor3 = THEME.text
	close.TextSize = 18
	close.Text = "X"
	close.Size = UDim2.fromOffset(32, 32)
	close.AnchorPoint = Vector2.new(1, 0.5)
	close.Position = UDim2.new(1, -8, 0.5, 0)
	close.ZIndex = 13
	close.Parent = header
	corner(close, 8)
	close.MouseButton1Click:Connect(function()
		overlay.Visible = false
	end)

	local content = Instance.new("ScrollingFrame")
	content.BackgroundTransparency = 1
	content.BorderSizePixel = 0
	content.Size = UDim2.new(1, 0, 1, -48)
	content.Position = UDim2.fromOffset(0, 48)
	content.CanvasSize = UDim2.fromScale(0, 0)
	content.AutomaticCanvasSize = Enum.AutomaticSize.Y
	content.ScrollBarThickness = 6
	content.ZIndex = 11
	content.Parent = panel
	padding(content, 12)
	listLayout(content, 8)

	return overlay, content
end

-- =========================================================================
-- Update from server
-- =========================================================================

function UIController:UpdateStats(data: { Stage: number, Coins: number, Wins: number })
	if self._statsLabels.Stage then
		self._statsLabels.Stage.Text = tostring(data.Stage)
	end
	if self._statsLabels.Coins then
		self._statsLabels.Coins.Text = tostring(data.Coins)
	end
	if self._statsLabels.Wins then
		self._statsLabels.Wins.Text = tostring(data.Wins)
	end
end

-- =========================================================================
-- Init
-- =========================================================================

function UIController:Init()
	local gui = playerGui:WaitForChild("ObbyGui") :: ScreenGui
	-- ObbyGui was created by Rojo with init.meta.json. Ensure correct flags.
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	-- Wipe any stale children
	for _, child in ipairs(gui:GetChildren()) do
		child:Destroy()
	end
	self._gui = gui

	self:_buildStatsPanel(gui)
	self:_buildButtons(gui)
	self:_buildNotifications(gui)
	self:_buildModals(gui)

	-- Initial fetch
	task.spawn(function()
		local ok, data = pcall(function()
			return Remotes:GetFunction("GetPlayerData"):InvokeServer()
		end)
		if ok and type(data) == "table" then
			self:UpdateStats(data)
		end
	end)

	Remotes:GetEvent("PlayerDataUpdated").OnClientEvent:Connect(function(data)
		if type(data) == "table" then
			self:UpdateStats(data)
		end
	end)

	Remotes:GetEvent("NotifyClient").OnClientEvent:Connect(function(message, kind)
		self:Notify(tostring(message), kind)
	end)

	Remotes:GetEvent("StageReached").OnClientEvent:Connect(function(stageIndex)
		self:Notify(("Reached stage %s!"):format(tostring(stageIndex)), "success")
	end)
end

return UIController
