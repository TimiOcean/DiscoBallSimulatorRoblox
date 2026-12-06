-- Bar menu: rent night upgrades with Hype. Opens from the Bar prompt, closes when you walk away.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.Config)
local Palette = require(Shared.Palette)
local Rules = require(Shared.Rules)
local Format = require(Shared.Format)

local UIKit = require(script.Parent.UIKit)
local Store = require(script.Parent.Store)

local C = Palette.UI
local RentalShop = {}

local remotes: Folder
local panel: Frame
local list: ScrollingFrame
local buyAll: TextButton
local barPart: BasePart?
local rows: { [string]: { frame: Frame, button: TextButton, cost: TextLabel } } = {}

local function build()
	local gui = UIKit.new("ScreenGui", {
		Name = "RentalShop",
		ResetOnSpawn = false,
		DisplayOrder = 5,
		Parent = Players.LocalPlayer:WaitForChild("PlayerGui"),
	})
	panel = UIKit.panel({
		Name = "Panel",
		Size = UDim2.new(0, 440, 0.7, 0),
		Position = UDim2.new(1, -16, 0.5, 0),
		AnchorPoint = Vector2.new(1, 0.5),
		Visible = false,
		strokeThickness = 4,
		Parent = gui,
	})
	UIKit.text({ Text = "DISCO BAR", Size = UDim2.new(1, -60, 0, 44), Position = UDim2.new(0, 12, 0, 8), TextXAlignment = Enum.TextXAlignment.Left, color = C.gold, Parent = panel })
	UIKit.text({ Text = "RENTALS RESET ON LAST CALL", Size = UDim2.new(1, -24, 0, 20), Position = UDim2.new(0, 12, 0, 52), TextXAlignment = Enum.TextXAlignment.Left, color = C.textDim, Parent = panel })
	UIKit.button({ Text = "X", Size = UDim2.new(0, 40, 0, 40), Position = UDim2.new(1, -10, 0, 10), AnchorPoint = Vector2.new(1, 0), color = C.bad, onClick = function()
		RentalShop.close()
	end, Parent = panel })

	buyAll = UIKit.button({ Text = "RENT ALL AFFORDABLE", Size = UDim2.new(1, -24, 0, 38), Position = UDim2.new(0, 12, 1, -48), color = C.accent2, onClick = function()
		(remotes:WaitForChild("BuyAllRentals") :: RemoteEvent):FireServer()
	end, Parent = panel })
	buyAll.Visible = false

	list = UIKit.new("ScrollingFrame", {
		Name = "List",
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Size = UDim2.new(1, -24, 1, -140),
		Position = UDim2.new(0, 12, 0, 82),
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollBarThickness = 8,
		ScrollBarImageColor3 = C.accent,
		Parent = panel,
	})
	UIKit.new("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder, Parent = list })

	for i, def in Config.Rentals do
		local row = UIKit.panel({ Name = def.id, Size = UDim2.new(1, -12, 0, 72), color = C.panelLight, strokeColor = Color3.new(0, 0, 0), Parent = list })
		row.LayoutOrder = i
		UIKit.text({ Text = def.name, Size = UDim2.new(1, -140, 0, 28), Position = UDim2.new(0, 8, 0, 4), TextXAlignment = Enum.TextXAlignment.Left, Parent = row })
		UIKit.text({ Text = def.desc, Size = UDim2.new(1, -140, 0, 34), Position = UDim2.new(0, 8, 0, 34), TextXAlignment = Enum.TextXAlignment.Left, color = C.textDim, outline = false, Parent = row })
		local cost = UIKit.text({ Text = Format.compact(def.cost), Size = UDim2.new(0, 120, 0, 24), Position = UDim2.new(1, -8, 0, 6), AnchorPoint = Vector2.new(1, 0), color = C.gold, Parent = row })
		local button = UIKit.button({ Text = "RENT", Size = UDim2.new(0, 120, 0, 34), Position = UDim2.new(1, -8, 1, -6), AnchorPoint = Vector2.new(1, 1), onClick = function()
			(remotes:WaitForChild("BuyRental") :: RemoteEvent):FireServer(def.id)
		end, Parent = row })
		rows[def.id] = { frame = row, button = button, cost = cost }
	end
end

local function refresh()
	local s = Store.state
	if not s or not panel.Visible then
		return
	end
	for _, def in Config.Rentals do
		local row = rows[def.id]
		local owned = s.rentals[def.id] == true
		row.frame.Visible = Rules.rentalUnlocked(s.rentals, def.id)
		if owned then
			row.button.Text = "RENTED"
			row.button.BackgroundColor3 = C.panel
			row.button.Active = false
			row.cost.TextTransparency = 0.6
		else
			local affordable = s.hype >= def.cost
			row.button.Text = "RENT"
			row.button.BackgroundColor3 = if affordable then C.accent else C.panel
			row.button.Active = true
			row.cost.TextTransparency = 0
			row.cost.TextColor3 = if affordable then C.gold else C.bad
		end
	end
	buyAll.Visible = Rules.permaLevel(s.perma, "shoppingCart") > 0
end

function RentalShop.open()
	panel.Visible = true
	UIKit.punch(panel, 0.05)
	refresh()
end

function RentalShop.close()
	panel.Visible = false
end

function RentalShop.toggle()
	if panel.Visible then
		RentalShop.close()
	else
		RentalShop.open()
	end
end

function RentalShop.init(club: Model, remoteFolder: Folder)
	remotes = remoteFolder
	build()
	Store.changed:Connect(refresh)

	local bar = club:WaitForChild("Stations"):WaitForChild("Bar")
	local prompt = bar:FindFirstChild("Interact", true) :: ProximityPrompt?
	if prompt then
		barPart = prompt.Parent :: BasePart
		prompt.Triggered:Connect(RentalShop.toggle)
	end

	-- Close when walking away from the bar
	RunService.Heartbeat:Connect(function()
		if not panel.Visible or not barPart then
			return
		end
		local character = Players.LocalPlayer.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root and (root.Position - barPart.Position).Magnitude > 16 then
			RentalShop.close()
		end
	end)
end

return RentalShop
