--!nonstrict
--[[
	UIController.luau
	Builds the in-game HUD inside the ObbyGui ScreenGui that ships with the
	place: stage / coin / win counters at the top, a notification toast,
	and the Shop / Donate / Skip Stage buttons that open the corresponding
	sub-frames managed by ShopController.

	Everything is constructed in code so the project has no .rbxmx blobs.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared:WaitForChild("Remotes"))

local UIController = {}

local player = Players.LocalPlayer
local gui: ScreenGui
local stageLabel: TextLabel
local coinLabel: TextLabel
local winLabel: TextLabel
local toastLabel: TextLabel
local toastFrame: Frame

local listeners = {}

local function corner(parent: Instance, radius: number?)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius or 8)
	c.Parent = parent
	return c
end

local function stroke(parent: Instance, color: Color3, thickness: number?)
	local s = Instance.new("UIStroke")
	s.Color = color
	s.Thickness = thickness or 1
	s.Parent = parent
	return s
end

local function makeLabel(parent: Instance, text: string, props: { [string]: any }?): TextLabel
	local lbl = Instance.new("TextLabel")
	lbl.BackgroundTransparency = 1
	lbl.Font = Enum.Font.GothamBold
	lbl.Text = text
	lbl.TextColor3 = Color3.new(1, 1, 1)
	lbl.TextScaled = true
	lbl.TextStrokeTransparency = 0.5
	lbl.Parent = parent
	if props then
		for k, v in pairs(props) do
			(lbl :: any)[k] = v
		end
	end
	return lbl
end

local function makeButton(parent: Instance, text: string, color: Color3): TextButton
	local btn = Instance.new("TextButton")
	btn.AutoButtonColor = true
	btn.BackgroundColor3 = color
	btn.BorderSizePixel = 0
	btn.Font = Enum.Font.GothamBold
	btn.Text = text
	btn.TextColor3 = Color3.new(1, 1, 1)
	btn.TextScaled = true
	btn.Parent = parent
	corner(btn, 10)
	stroke(btn, Color3.new(0, 0, 0), 1.5)
	return btn
end

local function buildHUD()
	gui = player:WaitForChild("PlayerGui"):WaitForChild("ObbyGui")

	-- Top stats bar
	local bar = Instance.new("Frame")
	bar.Name = "StatsBar"
	bar.AnchorPoint = Vector2.new(0.5, 0)
	bar.Position = UDim2.new(0.5, 0, 0, 12)
	bar.Size = UDim2.new(0, 540, 0, 60)
	bar.BackgroundColor3 = Color3.fromRGB(20, 24, 36)
	bar.BackgroundTransparency = 0.15
	bar.BorderSizePixel = 0
	bar.Parent = gui
	corner(bar, 12)
	stroke(bar, Color3.fromRGB(100, 140, 255), 1.5)

	local list = Instance.new("UIListLayout")
	list.FillDirection = Enum.FillDirection.Horizontal
	list.HorizontalAlignment = Enum.HorizontalAlignment.Center
	list.VerticalAlignment = Enum.VerticalAlignment.Center
	list.Padding = UDim.new(0, 20)
	list.Parent = bar

	local function statSlot(title: string, defaultText: string): TextLabel
		local frame = Instance.new("Frame")
		frame.Size = UDim2.new(0, 160, 1, -10)
		frame.BackgroundTransparency = 1
		frame.Parent = bar

		makeLabel(frame, title, {
			Size = UDim2.new(1, 0, 0.35, 0),
			Position = UDim2.new(0, 0, 0, 0),
			TextColor3 = Color3.fromRGB(170, 190, 230),
		})
		local value = makeLabel(frame, defaultText, {
			Size = UDim2.new(1, 0, 0.65, 0),
			Position = UDim2.new(0, 0, 0.35, 0),
		})
		return value
	end

	stageLabel = statSlot("STAGE", "1")
	coinLabel = statSlot("COINS", "0")
	winLabel = statSlot("WINS", "0")

	-- Side button column
	local sideCol = Instance.new("Frame")
	sideCol.AnchorPoint = Vector2.new(0, 0.5)
	sideCol.Position = UDim2.new(0, 16, 0.5, 0)
	sideCol.Size = UDim2.new(0, 140, 0, 280)
	sideCol.BackgroundTransparency = 1
	sideCol.Parent = gui

	local sideList = Instance.new("UIListLayout")
	sideList.SortOrder = Enum.SortOrder.LayoutOrder
	sideList.Padding = UDim.new(0, 10)
	sideList.Parent = sideCol

	local shopBtn = makeButton(sideCol, "Shop", Color3.fromRGB(60, 160, 80))
	shopBtn.Size = UDim2.new(1, 0, 0, 60)
	shopBtn.LayoutOrder = 1

	local donateBtn = makeButton(sideCol, "Donate", Color3.fromRGB(220, 140, 40))
	donateBtn.Size = UDim2.new(1, 0, 0, 60)
	donateBtn.LayoutOrder = 2

	local skipBtn = makeButton(sideCol, "Skip Stage", Color3.fromRGB(180, 70, 200))
	skipBtn.Size = UDim2.new(1, 0, 0, 60)
	skipBtn.LayoutOrder = 3

	-- Toast (transient notifications)
	toastFrame = Instance.new("Frame")
	toastFrame.AnchorPoint = Vector2.new(0.5, 1)
	toastFrame.Position = UDim2.new(0.5, 0, 1, -30)
	toastFrame.Size = UDim2.new(0, 420, 0, 50)
	toastFrame.BackgroundColor3 = Color3.fromRGB(20, 24, 36)
	toastFrame.BackgroundTransparency = 0.1
	toastFrame.BorderSizePixel = 0
	toastFrame.Visible = false
	toastFrame.Parent = gui
	corner(toastFrame, 10)
	stroke(toastFrame, Color3.fromRGB(255, 220, 0), 1.5)

	toastLabel = makeLabel(toastFrame, "", {
		Size = UDim2.new(1, -20, 1, -10),
		Position = UDim2.new(0, 10, 0, 5),
	})

	return {
		gui = gui,
		shopBtn = shopBtn,
		donateBtn = donateBtn,
		skipBtn = skipBtn,
	}
end

local function setData(d)
	if not d then return end
	stageLabel.Text = tostring(d.Stage)
	coinLabel.Text = tostring(d.Coins)
	winLabel.Text = tostring(d.Wins)
end

function UIController.ShowToast(text: string)
	toastLabel.Text = text
	toastFrame.Visible = true
	toastFrame.BackgroundTransparency = 0.1
	-- Fade out after a delay.
	local thisToken = tostring(math.random())
	toastFrame:SetAttribute("Token", thisToken)
	task.delay(2.5, function()
		if toastFrame:GetAttribute("Token") ~= thisToken then return end
		local tween = TweenService:Create(toastFrame, TweenInfo.new(0.4), { BackgroundTransparency = 1 })
		tween:Play()
		tween.Completed:Connect(function()
			if toastFrame:GetAttribute("Token") == thisToken then
				toastFrame.Visible = false
			end
		end)
	end)
end

function UIController.Start(deps)
	local refs = buildHUD()

	-- Pull initial data via RemoteFunction in case DataUpdated already fired.
	task.spawn(function()
		local d = Remotes.GetData:InvokeServer()
		setData(d)
	end)

	table.insert(listeners, Remotes.DataUpdated.OnClientEvent:Connect(setData))

	table.insert(listeners, Remotes.CheckpointReached.OnClientEvent:Connect(function(stage, coins)
		UIController.ShowToast(("Stage %d reached!  +%d coins"):format(stage, coins or 0))
	end))

	table.insert(listeners, Remotes.FinishReached.OnClientEvent:Connect(function(coins)
		UIController.ShowToast(("FINISH! +%d coins  •  +1 Win!"):format(coins or 0))
	end))

	table.insert(listeners, Remotes.NotifyClient.OnClientEvent:Connect(function(msg)
		UIController.ShowToast(tostring(msg))
	end))

	-- Hand button refs to the shop controller.
	deps.ShopController.BindLauncher({
		shop = refs.shopBtn,
		donate = refs.donateBtn,
		skip = refs.skipBtn,
		gui = refs.gui,
	})
end

return UIController
