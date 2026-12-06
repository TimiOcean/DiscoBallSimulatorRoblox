-- In-night HUD: Hype, multiplier, drop progress, $ bank, dirt, effect status, toasts, floating numbers.

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")
local RunService = game:GetService("RunService")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.Config)
local Palette = require(Shared.Palette)
local Rules = require(Shared.Rules)
local Format = require(Shared.Format)

local UIKit = require(script.Parent.UIKit)
local Store = require(script.Parent.Store)

local C = Palette.UI
local Hud = {}

local gui: ScreenGui
local hypeLabel: TextLabel
local multLabel: TextLabel
local dropLabel: TextLabel
local dropFill: Frame
local payoutLabel: TextLabel
local moneyLabel: TextLabel
local dirtLabel: TextLabel
local dirtFill: Frame
local toastList: Frame
local popupLayer: Frame
local effectCards: { [string]: { frame: Frame, status: TextLabel, fill: Frame } } = {}
local ballCore: BasePart?

local lastHypeText = ""

local function build()
	local player = Players.LocalPlayer
	gui = UIKit.new("ScreenGui", {
		Name = "DiscoHud",
		ResetOnSpawn = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		Parent = player:WaitForChild("PlayerGui"),
	})

	-- Top centre: Hype + multiplier + drop progress
	local top = UIKit.new("Frame", {
		Name = "Top",
		BackgroundTransparency = 1,
		Size = UDim2.new(0, 460, 0, 150),
		Position = UDim2.new(0.5, 0, 0, 8),
		AnchorPoint = Vector2.new(0.5, 0),
		Parent = gui,
	})
	hypeLabel = UIKit.text({ Name = "Hype", Text = "0 HYPE", Size = UDim2.new(1, 0, 0, 58), color = C.text, outlineThickness = 3, Parent = top })
	multLabel = UIKit.text({ Name = "Mult", Text = "x1", Size = UDim2.new(1, 0, 0, 24), Position = UDim2.new(0, 0, 0, 58), color = C.gold, Parent = top })
	local _, fill = UIKit.bar({ Name = "DropBar", Size = UDim2.new(1, 0, 0, 26), Position = UDim2.new(0, 0, 0, 88), fillColor = C.accent, Parent = top })
	dropFill = fill
	dropLabel = UIKit.text({ Text = "NEXT DROP", Size = UDim2.fromScale(1, 1), ZIndex = 2, Parent = fill.Parent })
	payoutLabel = UIKit.text({ Name = "Payout", Text = "", Size = UDim2.new(1, 0, 0, 22), Position = UDim2.new(0, 0, 0, 118), color = C.textDim, Parent = top })

	-- Top right: bank
	moneyLabel = UIKit.text({
		Name = "Money",
		Text = "$0",
		Size = UDim2.new(0, 200, 0, 44),
		Position = UDim2.new(1, -12, 0, 8),
		AnchorPoint = Vector2.new(1, 0),
		TextXAlignment = Enum.TextXAlignment.Right,
		color = C.good,
		Parent = gui,
	})

	-- Left: dirt meter
	local dirtBox = UIKit.panel({ Name = "Dirt", Size = UDim2.new(0, 210, 0, 64), Position = UDim2.new(0, 12, 0.35, 0), Parent = gui })
	dirtLabel = UIKit.text({ Text = "BALL 100% CLEAN", Size = UDim2.new(1, -12, 0, 26), Position = UDim2.new(0, 6, 0, 4), Parent = dirtBox })
	local _, dFill = UIKit.bar({ Size = UDim2.new(1, -12, 0, 18), Position = UDim2.new(0, 6, 0, 36), fillColor = C.accent2, Parent = dirtBox })
	dirtFill = dFill

	-- Bottom: effect cards
	local row = UIKit.new("Frame", {
		Name = "Effects",
		BackgroundTransparency = 1,
		Size = UDim2.new(0, 4 * 150 + 3 * 10, 0, 74),
		Position = UDim2.new(0.5, 0, 1, -90),
		AnchorPoint = Vector2.new(0.5, 0),
		Parent = gui,
	})
	UIKit.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder, Parent = row })
	for i, key in Config.EffectOrder do
		local card = UIKit.panel({ Name = key, Size = UDim2.new(0, 150, 1, 0), Parent = row })
		card.LayoutOrder = i
		local cardFill = UIKit.new("Frame", { Name = "Fill", BackgroundColor3 = C.accent, BackgroundTransparency = 0.5, BorderSizePixel = 0, Size = UDim2.fromScale(0, 1), Parent = card })
		UIKit.text({ Text = Config.Effects[key].displayName, Size = UDim2.new(1, -8, 0, 30), Position = UDim2.new(0, 4, 0, 4), ZIndex = 2, Parent = card })
		local status = UIKit.text({ Text = "LOCKED", Size = UDim2.new(1, -8, 0, 26), Position = UDim2.new(0, 4, 0, 40), color = C.textDim, ZIndex = 2, Parent = card })
		effectCards[key] = { frame = card, status = status, fill = cardFill }
	end

	-- Toasts (centre, below the top bar)
	toastList = UIKit.new("Frame", {
		Name = "Toasts",
		BackgroundTransparency = 1,
		Size = UDim2.new(0, 520, 0, 200),
		Position = UDim2.new(0.5, 0, 0, 170),
		AnchorPoint = Vector2.new(0.5, 0),
		Parent = gui,
	})
	UIKit.new("UIListLayout", { Padding = UDim.new(0, 4), HorizontalAlignment = Enum.HorizontalAlignment.Center, SortOrder = Enum.SortOrder.LayoutOrder, Parent = toastList })

	popupLayer = UIKit.new("Frame", { Name = "Popups", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Parent = gui })
end

local function statusFor(key: string, effect: any): (string, Color3, number)
	if effect.status == "locked" then
		return "LOCKED", C.textDim, 0
	elseif effect.status == "charged" then
		return "READY!", C.good, 1
	elseif effect.status == "active" then
		local remaining = math.max(0, effect.endsAt - Workspace:GetServerTimeNow())
		local duration = Rules.effectDuration(Store.state.perma, key)
		return ("%ds"):format(math.ceil(remaining)), C.gold, remaining / duration
	else
		return "REFILL", C.bad, 0
	end
end

local function multText(m: number): string
	if m >= 100 then
		return Format.compact(m)
	end
	local text = string.format("%.2f", m)
	text = string.gsub(text, "0+$", "")
	text = string.gsub(text, "%.$", "")
	return text
end

local function refresh()
	local s = Store.state
	if not s then
		return
	end
	local hypeText = Format.compact(s.hype) .. " HYPE"
	if hypeText ~= lastHypeText then
		hypeLabel.Text = hypeText
		lastHypeText = hypeText
	end
	multLabel.Text = ("x%s HYPE   ·   CRIT %s"):format(multText(s.mult), Format.percent(s.critChance))

	local prev = Rules.dropThreshold(s.drops)
	local nextT = Rules.dropThreshold(s.drops + 1)
	local progress = math.clamp((s.nightHype - prev) / (nextT - prev), 0, 1)
	dropFill.Size = UDim2.fromScale(progress, 1)
	dropLabel.Text = ("DROP %d:  %s / %s"):format(s.drops + 1, Format.compact(s.nightHype), Format.compact(nextT))
	if s.drops > 0 then
		payoutLabel.Text = ("LAST CALL PAYS %s  (%d DROPS)"):format(Format.money(s.payout), s.drops)
	else
		payoutLabel.Text = "REACH A DROP TO EARN $ AT LAST CALL"
	end
	moneyLabel.Text = Format.money(s.dollars)

	local clean = 1 - s.dirt
	dirtFill.Size = UDim2.fromScale(clean, 1)
	local word = if clean > 0.8 then "CLEAN" elseif clean > 0.4 then "DUSTY" else "DIRTY"
	dirtLabel.Text = ("BALL %d%% %s"):format(math.floor(clean * 100), word)
	dirtFill.BackgroundColor3 = if clean > 0.4 then C.accent2 else C.bad

	for key, card in effectCards do
		local effect = s.effects[key]
		if effect then
			local text, color, frac = statusFor(key, effect)
			card.status.Text = text
			card.status.TextColor3 = color
			card.fill.Size = UDim2.fromScale(frac, 1)
		end
	end
end

-- ─────────────────────────────────────────────────────────────── public

function Hud.toast(text: string, kind: string?)
	local color = if kind == "bad" then C.bad elseif kind == "good" then C.good else C.text
	local t = UIKit.text({ Text = text, Size = UDim2.new(1, 0, 0, 30), color = color, Parent = toastList })
	t.LayoutOrder = math.floor(os.clock() * 100)
	UIKit.punch(t, 0.2)
	task.delay(2.5, function()
		local tween = TweenService:Create(t, TweenInfo.new(0.4), { TextTransparency = 1 })
		tween:Play()
		tween.Completed:Wait()
		t:Destroy()
	end)
	local children = toastList:GetChildren()
	if #children > 6 then
		for _, c in children do
			if c:IsA("TextLabel") then
				c:Destroy()
				break
			end
		end
	end
end

function Hud.popup(amount: number, tier: string, source: string)
	if not ballCore then
		return
	end
	local camera = Workspace.CurrentCamera
	local origin = if source == "laser" then ballCore.Position + Vector3.new(8, -2, -10) else ballCore.Position
	local pos, onScreen = camera:WorldToViewportPoint(origin)
	if not onScreen then
		return
	end
	local text, color, size = "+" .. Format.compact(amount), C.text, 30
	if tier == "crit" then
		text, color, size = "CRIT! +" .. Format.compact(amount), C.crit, 42
	elseif tier == "supercrit" then
		text, color, size = "SUPERCRIT!! +" .. Format.compact(amount), C.superCrit, 54
	elseif tier == "clean" then
		text, color = amount .. "% CLEAN", C.accent2
	elseif source == "motor" then
		color = C.textDim
	end
	local jitter = Vector2.new(math.random(-80, 80), math.random(-40, 20))
	local label = UIKit.text({
		Text = text,
		scaled = false,
		TextSize = size,
		color = color,
		Size = UDim2.new(0, 400, 0, size),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(pos.X + jitter.X, pos.Y + jitter.Y),
		Parent = popupLayer,
	})
	if tier ~= "normal" then
		UIKit.punch(label, 0.5)
	end
	TweenService:Create(label, TweenInfo.new(1.1, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Position = label.Position - UDim2.fromOffset(0, 90),
		TextTransparency = 1,
	}):Play()
	task.delay(1.15, function()
		label:Destroy()
	end)
	if source == "spin" then
		UIKit.punch(hypeLabel, if tier == "normal" then 0.06 else 0.25)
	end
end

function Hud.drop(n: number, payout: number)
	local banner = UIKit.text({
		Text = ("DROP %d!"):format(n),
		Size = UDim2.new(0, 700, 0, 120),
		Position = UDim2.fromScale(0.5, 0.42),
		AnchorPoint = Vector2.new(0.5, 0.5),
		color = Palette.forLevel(n).brightAccent,
		outlineThickness = 4,
		Parent = gui,
	})
	local sub = UIKit.text({
		Text = ("+%s AT LAST CALL"):format(Format.money(payout)),
		Size = UDim2.new(0, 500, 0, 40),
		Position = UDim2.fromScale(0.5, 0.52),
		AnchorPoint = Vector2.new(0.5, 0.5),
		color = C.good,
		Parent = gui,
	})
	UIKit.punch(banner, 0.8)
	task.delay(2, function()
		for _, l in { banner, sub } do
			TweenService:Create(l, TweenInfo.new(0.6), { TextTransparency = 1 }):Play()
		end
		task.wait(0.7)
		banner:Destroy()
		sub:Destroy()
	end)
end

function Hud.setVisible(visible: boolean)
	if gui then
		gui.Enabled = visible
	end
end

function Hud.init(club: Model)
	build()
	local ball = club:WaitForChild("DiscoBall")
	ballCore = (ball :: Model).PrimaryPart or ball:FindFirstChild("Core") :: BasePart
	Store.changed:Connect(refresh)
	-- effect countdowns tick between snapshots
	RunService.Heartbeat:Connect(function()
		if Store.state then
			for key, card in effectCards do
				local effect = Store.state.effects[key]
				if effect and effect.status == "active" then
					local text, color, frac = statusFor(key, effect)
					card.status.Text = text
					card.status.TextColor3 = color
					card.fill.Size = UDim2.fromScale(frac, 1)
				end
			end
		end
	end)
end

return Hud
