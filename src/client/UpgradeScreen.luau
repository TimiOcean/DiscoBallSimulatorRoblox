-- Opens after Last Call: shows the night's payout and the permanent upgrade shop.
-- "Open the club" starts the next night.

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.Config)
local Palette = require(Shared.Palette)
local Rules = require(Shared.Rules)
local Format = require(Shared.Format)

local UIKit = require(script.Parent.UIKit)
local Store = require(script.Parent.Store)

local C = Palette.UI
local UpgradeScreen = {}

local remotes: Folder
local gui: ScreenGui
local root: Frame
local summaryLabel: TextLabel
local bankLabel: TextLabel
local cards: { [string]: { frame: Frame, level: TextLabel, desc: TextLabel, button: TextButton } } = {}
local onOpenChanged: ((boolean) -> ())? = nil
local ignoreReopenUntil = 0

local function describe(def: any, level: number): string
	local value = def.valuePerLevel * math.max(level, 1)
	local text = if def.format == "percent" then Format.percent(value) else Format.compact(value)
	return (string.gsub(def.desc, "{value}", text))
end

local function build()
	gui = UIKit.new("ScreenGui", {
		Name = "UpgradeScreen",
		ResetOnSpawn = false,
		DisplayOrder = 10,
		IgnoreGuiInset = true,
		Enabled = false,
		Parent = Players.LocalPlayer:WaitForChild("PlayerGui"),
	})
	root = UIKit.new("Frame", {
		Name = "Backdrop",
		BackgroundColor3 = C.background,
		BackgroundTransparency = 0.08,
		BorderSizePixel = 0,
		Size = UDim2.fromScale(1, 1),
		Parent = gui,
	})
	UIKit.text({ Text = "LAST CALL!", Size = UDim2.new(1, 0, 0, 70), Position = UDim2.new(0, 0, 0, 24), color = C.gold, outlineThickness = 4, Parent = root })
	summaryLabel = UIKit.text({ Text = "", Size = UDim2.new(1, 0, 0, 30), Position = UDim2.new(0, 0, 0, 96), color = C.textDim, Parent = root })
	bankLabel = UIKit.text({ Text = "$0", Size = UDim2.new(1, 0, 0, 44), Position = UDim2.new(0, 0, 0, 130), color = C.good, Parent = root })

	local grid = UIKit.new("ScrollingFrame", {
		Name = "Grid",
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Size = UDim2.new(0.9, 0, 1, -290),
		Position = UDim2.new(0.5, 0, 0, 186),
		AnchorPoint = Vector2.new(0.5, 0),
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollBarThickness = 8,
		ScrollBarImageColor3 = C.accent,
		Parent = root,
	})
	UIKit.new("UIGridLayout", {
		CellSize = UDim2.new(0, 260, 0, 150),
		CellPadding = UDim2.new(0, 14, 0, 14),
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = grid,
	})
	UIKit.new("UIPadding", { PaddingTop = UDim.new(0, 6), PaddingBottom = UDim.new(0, 6), Parent = grid })

	for i, def in Config.Perma do
		local card = UIKit.panel({ Name = def.id, color = C.panel, Parent = grid })
		card.LayoutOrder = i
		UIKit.text({ Text = def.name, Size = UDim2.new(1, -12, 0, 28), Position = UDim2.new(0, 6, 0, 6), color = C.text, Parent = card })
		local level = UIKit.text({ Text = "", Size = UDim2.new(1, -12, 0, 18), Position = UDim2.new(0, 6, 0, 36), color = C.accent, Parent = card })
		local desc = UIKit.text({ Text = "", Size = UDim2.new(1, -12, 0, 40), Position = UDim2.new(0, 6, 0, 58), color = C.textDim, outline = false, Parent = card })
		local button = UIKit.button({ Text = "", Size = UDim2.new(1, -16, 0, 34), Position = UDim2.new(0.5, 0, 1, -8), AnchorPoint = Vector2.new(0.5, 1), onClick = function()
			(remotes:WaitForChild("BuyPerma") :: RemoteEvent):FireServer(def.id)
		end, Parent = card })
		cards[def.id] = { frame = card, level = level, desc = desc, button = button }
	end

	UIKit.button({
		Text = "OPEN THE CLUB",
		Size = UDim2.new(0, 340, 0, 64),
		Position = UDim2.new(0.5, 0, 1, -24),
		AnchorPoint = Vector2.new(0.5, 1),
		color = C.accent,
		onClick = function()
			(remotes:WaitForChild("StartNight") :: RemoteEvent):FireServer()
			UpgradeScreen.close()
		end,
		Parent = root,
	})
end

local function refresh()
	local s = Store.state
	if not s or not gui.Enabled then
		return
	end
	bankLabel.Text = Format.money(s.dollars)
	for _, def in Config.Perma do
		local card = cards[def.id]
		local level = Rules.permaLevel(s.perma, def.id)
		local maxLevel = #def.costs
		local cost = Rules.permaNextCost(s.perma, def.id)
		local unlocked = Rules.permaUnlocked(s.perma, def.id)
		card.level.Text = ("LV %d / %d"):format(level, maxLevel)
		if not unlocked then
			card.desc.Text = "Requires " .. Rules.permaById[def.requires].name
			card.button.Text = "LOCKED"
			card.button.BackgroundColor3 = C.panelLight
		elseif not cost then
			card.desc.Text = describe(def, level)
			card.button.Text = "MAX"
			card.button.BackgroundColor3 = C.accent2
		else
			card.desc.Text = describe(def, level + 1)
			card.button.Text = Format.money(cost)
			card.button.BackgroundColor3 = if s.dollars >= cost then C.accent else C.panelLight
		end
	end
end

function UpgradeScreen.open(summary: any?)
	if summary then
		summaryLabel.Text = ("%d DROPS  ·  %s HYPE  ·  +%s EARNED"):format(summary.drops, Format.compact(summary.nightHype), Format.money(summary.payout))
	else
		summaryLabel.Text = "SPEND YOUR $ ON PERMANENT UPGRADES"
	end
	gui.Enabled = true
	root.BackgroundTransparency = 1
	TweenService:Create(root, TweenInfo.new(0.4), { BackgroundTransparency = 0.08 }):Play()
	refresh()
	if onOpenChanged then
		onOpenChanged(true)
	end
end

function UpgradeScreen.close()
	gui.Enabled = false
	ignoreReopenUntil = os.clock() + 2
	if onOpenChanged then
		onOpenChanged(false)
	end
end

function UpgradeScreen.isOpen(): boolean
	return gui ~= nil and gui.Enabled
end

function UpgradeScreen.init(remoteFolder: Folder, openChanged: (boolean) -> ())
	remotes = remoteFolder
	onOpenChanged = openChanged
	build()
	Store.changed:Connect(function(s)
		-- Re-open if the server says we're between nights (e.g. after a respawn)
		if s.inShop and not gui.Enabled and os.clock() > ignoreReopenUntil then
			UpgradeScreen.open(nil)
		end
		refresh()
	end)
	local openRemote = remotes:WaitForChild("OpenUpgrades") :: RemoteEvent
	openRemote.OnClientEvent:Connect(UpgradeScreen.open)
end

return UpgradeScreen
