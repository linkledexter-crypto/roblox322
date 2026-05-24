--!nonstrict
--[[
	ShopController.luau
	Builds and manages the Shop and Donate modal frames. The catalog (coin
	shop items, dev products, game passes) is fetched from the server via
	Remotes.GetCatalog so the client UI stays in lockstep with Config.luau
	without having to require it locally.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared:WaitForChild("Remotes"))

local ShopController = {}

local player = Players.LocalPlayer
local gui: ScreenGui
local shopFrame: Frame
local donateFrame: Frame
local catalog

local function corner(p, r) local c = Instance.new("UICorner") c.CornerRadius = UDim.new(0, r) c.Parent = p return c end
local function stroke(p, col, t) local s = Instance.new("UIStroke") s.Color = col s.Thickness = t or 1 s.Parent = p return s end

local function makeModal(title: string): (Frame, ScrollingFrame)
	local frame = Instance.new("Frame")
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Position = UDim2.fromScale(0.5, 0.5)
	frame.Size = UDim2.new(0, 560, 0, 480)
	frame.BackgroundColor3 = Color3.fromRGB(28, 32, 48)
	frame.BorderSizePixel = 0
	frame.Visible = false
	frame.Parent = gui
	corner(frame, 14)
	stroke(frame, Color3.fromRGB(100, 140, 255), 2)

	local header = Instance.new("TextLabel")
	header.Size = UDim2.new(1, -60, 0, 50)
	header.Position = UDim2.new(0, 20, 0, 8)
	header.BackgroundTransparency = 1
	header.Font = Enum.Font.GothamBlack
	header.TextScaled = true
	header.TextColor3 = Color3.new(1, 1, 1)
	header.TextXAlignment = Enum.TextXAlignment.Left
	header.Text = title
	header.Parent = frame

	local close = Instance.new("TextButton")
	close.Size = UDim2.new(0, 40, 0, 40)
	close.Position = UDim2.new(1, -50, 0, 10)
	close.BackgroundColor3 = Color3.fromRGB(180, 60, 60)
	close.BorderSizePixel = 0
	close.Font = Enum.Font.GothamBold
	close.Text = "X"
	close.TextColor3 = Color3.new(1, 1, 1)
	close.TextScaled = true
	close.Parent = frame
	corner(close, 10)
	close.MouseButton1Click:Connect(function()
		frame.Visible = false
	end)

	local scroll = Instance.new("ScrollingFrame")
	scroll.Size = UDim2.new(1, -20, 1, -70)
	scroll.Position = UDim2.new(0, 10, 0, 60)
	scroll.BackgroundTransparency = 1
	scroll.BorderSizePixel = 0
	scroll.CanvasSize = UDim2.new()
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scroll.ScrollBarThickness = 6
	scroll.Parent = frame

	local list = Instance.new("UIListLayout")
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Padding = UDim.new(0, 8)
	list.Parent = scroll

	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0, 4)
	pad.PaddingBottom = UDim.new(0, 4)
	pad.PaddingLeft = UDim.new(0, 6)
	pad.PaddingRight = UDim.new(0, 6)
	pad.Parent = scroll

	return frame, scroll
end

local function makeRow(parent: Instance, name: string, desc: string, priceText: string, btnText: string, btnColor: Color3): TextButton
	local row = Instance.new("Frame")
	row.Size = UDim2.new(1, 0, 0, 86)
	row.BackgroundColor3 = Color3.fromRGB(40, 46, 64)
	row.BorderSizePixel = 0
	row.Parent = parent
	corner(row, 10)

	local nameLbl = Instance.new("TextLabel")
	nameLbl.Size = UDim2.new(0.6, 0, 0.45, 0)
	nameLbl.Position = UDim2.new(0, 12, 0, 6)
	nameLbl.BackgroundTransparency = 1
	nameLbl.Font = Enum.Font.GothamBold
	nameLbl.TextScaled = true
	nameLbl.TextColor3 = Color3.new(1, 1, 1)
	nameLbl.TextXAlignment = Enum.TextXAlignment.Left
	nameLbl.Text = name
	nameLbl.Parent = row

	local descLbl = Instance.new("TextLabel")
	descLbl.Size = UDim2.new(0.6, 0, 0.45, 0)
	descLbl.Position = UDim2.new(0, 12, 0.5, 0)
	descLbl.BackgroundTransparency = 1
	descLbl.Font = Enum.Font.Gotham
	descLbl.TextScaled = true
	descLbl.TextColor3 = Color3.fromRGB(180, 200, 230)
	descLbl.TextXAlignment = Enum.TextXAlignment.Left
	descLbl.Text = desc
	descLbl.Parent = row

	local priceLbl = Instance.new("TextLabel")
	priceLbl.Size = UDim2.new(0.35, -8, 0.35, 0)
	priceLbl.Position = UDim2.new(0.62, 0, 0.06, 0)
	priceLbl.BackgroundTransparency = 1
	priceLbl.Font = Enum.Font.GothamBold
	priceLbl.TextScaled = true
	priceLbl.TextColor3 = Color3.fromRGB(255, 220, 100)
	priceLbl.TextXAlignment = Enum.TextXAlignment.Right
	priceLbl.Text = priceText
	priceLbl.Parent = row

	local btn = Instance.new("TextButton")
	btn.Size = UDim2.new(0.35, -8, 0.45, 0)
	btn.Position = UDim2.new(0.62, 0, 0.5, -4)
	btn.BackgroundColor3 = btnColor
	btn.BorderSizePixel = 0
	btn.Font = Enum.Font.GothamBold
	btn.TextScaled = true
	btn.TextColor3 = Color3.new(1, 1, 1)
	btn.Text = btnText
	btn.Parent = row
	corner(btn, 8)

	return btn
end

local function populateShop(scroll: ScrollingFrame)
	for _, child in ipairs(scroll:GetChildren()) do
		if child:IsA("Frame") then child:Destroy() end
	end
	for _, item in ipairs(catalog.Shop) do
		local priceTxt = item.Price .. " coins"
		local btn = makeRow(scroll, item.Name, item.Description, priceTxt, "Buy", Color3.fromRGB(60, 160, 80))
		btn.MouseButton1Click:Connect(function()
			btn.Active = false
			btn.Text = "..."
			local ok, result = pcall(function()
				return Remotes.PurchaseShopItem:InvokeServer(item.Id)
			end)
			btn.Active = true
			btn.Text = "Buy"
			if not ok then return end
			if result and not result.ok and result.message then
				-- The server already fires NotifyClient on insufficient funds,
				-- but in case of other errors, surface them.
			end
		end)
	end
end

local function populateDonate(scroll: ScrollingFrame)
	for _, child in ipairs(scroll:GetChildren()) do
		if child:IsA("Frame") then child:Destroy() end
	end

	for _, prod in ipairs(catalog.DevProducts) do
		local priceTxt = prod.Robux .. " R$"
		local btn = makeRow(scroll, prod.Name, prod.Description, priceTxt, "Buy", Color3.fromRGB(220, 140, 40))
		btn.MouseButton1Click:Connect(function()
			Remotes.PromptDevProduct:FireServer(prod.Id)
		end)
	end

	-- Spacer
	local spacer = Instance.new("Frame")
	spacer.Size = UDim2.new(1, 0, 0, 6)
	spacer.BackgroundTransparency = 1
	spacer.Parent = scroll

	for _, pass in ipairs(catalog.GamePasses) do
		local priceTxt = pass.Robux .. " R$"
		local btn = makeRow(scroll, pass.Name .. " (Pass)", pass.Description, priceTxt, "Buy", Color3.fromRGB(120, 90, 220))
		btn.MouseButton1Click:Connect(function()
			Remotes.PromptGamePass:FireServer(pass.Id)
		end)
	end
end

local function closeAll()
	if shopFrame then shopFrame.Visible = false end
	if donateFrame then donateFrame.Visible = false end
end

function ShopController.BindLauncher(refs)
	gui = refs.gui

	local shopScroll, donateScroll
	shopFrame, shopScroll = makeModal("Shop")
	donateFrame, donateScroll = makeModal("Donate / Robux")

	task.spawn(function()
		local ok, c = pcall(function()
			return Remotes.GetCatalog:InvokeServer()
		end)
		if ok and c then
			catalog = c
			populateShop(shopScroll)
			populateDonate(donateScroll)
		end
	end)

	refs.shop.MouseButton1Click:Connect(function()
		closeAll()
		shopFrame.Visible = true
	end)
	refs.donate.MouseButton1Click:Connect(function()
		closeAll()
		donateFrame.Visible = true
	end)
	refs.skip.MouseButton1Click:Connect(function()
		Remotes.PromptDevProduct:FireServer("SkipStage")
	end)
end

function ShopController.Start(_deps)
	-- Nothing further; UIController calls BindLauncher with button refs.
end

return ShopController
