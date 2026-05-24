--!strict
-- Populates the Shop and Donate modals from the server-side catalogs
-- and wires the purchase buttons to RemoteEvents.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared:WaitForChild("Remotes"))

local ShopController = {}
ShopController.__index = ShopController

ShopController._ui = nil
ShopController._shopOverlay = nil
ShopController._donateOverlay = nil

local function makeItemRow(parent: Instance, title: string, description: string, priceText: string, buttonText: string, buttonColor: Color3): TextButton
	local row = Instance.new("Frame")
	row.BackgroundColor3 = Color3.fromRGB(40, 44, 56)
	row.BorderSizePixel = 0
	row.Size = UDim2.new(1, 0, 0, 80)
	row.Parent = parent
	row.ZIndex = 12
	do
		local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, 8); c.Parent = row
		local s = Instance.new("UIStroke"); s.Color = Color3.fromRGB(70, 80, 100); s.Parent = row
		local pad = Instance.new("UIPadding")
		pad.PaddingTop = UDim.new(0, 8); pad.PaddingBottom = UDim.new(0, 8)
		pad.PaddingLeft = UDim.new(0, 12); pad.PaddingRight = UDim.new(0, 12)
		pad.Parent = row
	end

	local nameLabel = Instance.new("TextLabel")
	nameLabel.BackgroundTransparency = 1
	nameLabel.Font = Enum.Font.GothamBold
	nameLabel.TextColor3 = Color3.fromRGB(245, 245, 250)
	nameLabel.TextSize = 18
	nameLabel.TextXAlignment = Enum.TextXAlignment.Left
	nameLabel.Text = title
	nameLabel.Size = UDim2.new(0.6, 0, 0, 22)
	nameLabel.ZIndex = 13
	nameLabel.Parent = row

	local descLabel = Instance.new("TextLabel")
	descLabel.BackgroundTransparency = 1
	descLabel.Font = Enum.Font.Gotham
	descLabel.TextColor3 = Color3.fromRGB(180, 185, 200)
	descLabel.TextSize = 14
	descLabel.TextXAlignment = Enum.TextXAlignment.Left
	descLabel.TextWrapped = true
	descLabel.Text = description
	descLabel.Size = UDim2.new(0.6, 0, 0, 40)
	descLabel.Position = UDim2.fromOffset(0, 22)
	descLabel.ZIndex = 13
	descLabel.Parent = row

	local priceLabel = Instance.new("TextLabel")
	priceLabel.BackgroundTransparency = 1
	priceLabel.Font = Enum.Font.GothamBold
	priceLabel.TextColor3 = Color3.fromRGB(255, 215, 80)
	priceLabel.TextSize = 16
	priceLabel.TextXAlignment = Enum.TextXAlignment.Right
	priceLabel.Text = priceText
	priceLabel.Size = UDim2.new(0.4, -88, 0, 30)
	priceLabel.Position = UDim2.new(0.6, 0, 0, 4)
	priceLabel.ZIndex = 13
	priceLabel.Parent = row

	local btn = Instance.new("TextButton")
	btn.AutoButtonColor = true
	btn.BackgroundColor3 = buttonColor
	btn.BorderSizePixel = 0
	btn.Font = Enum.Font.GothamBold
	btn.TextColor3 = Color3.fromRGB(255, 255, 255)
	btn.TextSize = 14
	btn.Text = buttonText
	btn.Size = UDim2.fromOffset(80, 36)
	btn.AnchorPoint = Vector2.new(1, 0.5)
	btn.Position = UDim2.new(1, 0, 0.5, 0)
	btn.ZIndex = 13
	btn.Parent = row
	do
		local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, 8); c.Parent = btn
	end

	return btn
end

function ShopController:_openShop()
	if not self._shopOverlay then
		local overlay, content = self._ui:CreateModal("Shop")
		self._shopOverlay = overlay
		self._shopContent = content

		task.spawn(function()
			local ok, items = pcall(function()
				return Remotes:GetFunction("GetShopCatalog"):InvokeServer()
			end)
			if not ok or type(items) ~= "table" then return end
			for _, item in ipairs(items) do
				local desc = item.description or ""
				if item.duration then
					desc = desc .. (" (Duration: %ds)"):format(item.duration)
				end
				local btn = makeItemRow(
					content,
					item.displayName,
					desc,
					("%d coins"):format(item.cost),
					"Buy",
					Color3.fromRGB(60, 180, 120)
				)
				btn.MouseButton1Click:Connect(function()
					Remotes:GetEvent("RequestShopPurchase"):FireServer(item.id)
				end)
			end
		end)
	end
	self._shopOverlay.Visible = true
end

function ShopController:_openDonate()
	if not self._donateOverlay then
		local overlay, content = self._ui:CreateModal("Donate")
		self._donateOverlay = overlay

		task.spawn(function()
			local ok, catalog = pcall(function()
				return Remotes:GetFunction("GetDonationCatalog"):InvokeServer()
			end)
			if not ok or type(catalog) ~= "table" then return end

			-- Section header
			local function sectionHeader(text: string)
				local h = Instance.new("TextLabel")
				h.BackgroundTransparency = 1
				h.Font = Enum.Font.GothamBold
				h.TextColor3 = Color3.fromRGB(255, 215, 80)
				h.TextSize = 18
				h.TextXAlignment = Enum.TextXAlignment.Left
				h.Text = text
				h.Size = UDim2.new(1, 0, 0, 28)
				h.ZIndex = 13
				h.Parent = content
			end

			sectionHeader("Gamepasses")
			for _, gp in ipairs(catalog.gamepasses or {}) do
				local labelTail = gp.configured and "" or " (placeholder)"
				local btn = makeItemRow(
					content,
					gp.displayName,
					gp.description .. labelTail,
					("%d R$"):format(gp.priceRobux),
					"Buy",
					Color3.fromRGB(255, 140, 80)
				)
				btn.MouseButton1Click:Connect(function()
					Remotes:GetEvent("RequestGamepass"):FireServer(gp.key)
				end)
			end

			sectionHeader("Developer Products")
			for _, p in ipairs(catalog.products or {}) do
				local labelTail = p.configured and "" or " (placeholder)"
				local btn = makeItemRow(
					content,
					p.displayName,
					p.description .. labelTail,
					("%d R$"):format(p.priceRobux),
					"Buy",
					Color3.fromRGB(120, 160, 255)
				)
				btn.MouseButton1Click:Connect(function()
					Remotes:GetEvent("RequestDonation"):FireServer(p.key)
				end)
			end
		end)
	end
	self._donateOverlay.Visible = true
end

function ShopController:Init(uiController)
	self._ui = uiController
	uiController.ShopButton.MouseButton1Click:Connect(function()
		self:_openShop()
	end)
	uiController.DonateButton.MouseButton1Click:Connect(function()
		self:_openDonate()
	end)
end

return ShopController
