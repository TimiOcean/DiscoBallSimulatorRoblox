-- Small helpers for the pixel-disco UI look: hard edges, thick dark outlines, Arcade font.

local TweenService = game:GetService("TweenService")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.Config)
local Palette = require(Shared.Palette)

local UIKit = {}
local C = Palette.UI

function UIKit.new(className: string, props: { [string]: any }, children: { Instance }?): any
	local inst = Instance.new(className)
	local parent = props.Parent
	for k, v in props do
		if k ~= "Parent" then
			(inst :: any)[k] = v
		end
	end
	if children then
		for _, child in children do
			child.Parent = inst
		end
	end
	inst.Parent = parent
	return inst
end

function UIKit.stroke(parent: Instance, color: Color3?, thickness: number?): UIStroke
	return UIKit.new("UIStroke", {
		Color = color or Color3.new(0, 0, 0),
		Thickness = thickness or 3,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		LineJoinMode = Enum.LineJoinMode.Miter,
		Parent = parent,
	})
end

function UIKit.panel(props: { [string]: any }): Frame
	local f = UIKit.new("Frame", {
		BackgroundColor3 = props.color or C.panel,
		BorderSizePixel = 0,
		Size = props.Size,
		Position = props.Position,
		AnchorPoint = props.AnchorPoint,
		Name = props.Name,
		Visible = if props.Visible == nil then true else props.Visible,
		ZIndex = props.ZIndex,
		Parent = props.Parent,
	})
	UIKit.stroke(f, props.strokeColor or C.accent, props.strokeThickness or 3)
	return f
end

function UIKit.text(props: { [string]: any }): TextLabel
	local t = UIKit.new("TextLabel", {
		BackgroundTransparency = 1,
		Font = Config.Font,
		TextColor3 = props.color or C.text,
		TextScaled = props.scaled ~= false,
		TextSize = props.TextSize or 24,
		Text = props.Text or "",
		Size = props.Size or UDim2.fromScale(1, 1),
		Position = props.Position,
		AnchorPoint = props.AnchorPoint,
		TextXAlignment = props.TextXAlignment or Enum.TextXAlignment.Center,
		TextYAlignment = props.TextYAlignment or Enum.TextYAlignment.Center,
		TextWrapped = true,
		Name = props.Name,
		ZIndex = props.ZIndex,
		LayoutOrder = props.LayoutOrder,
		Parent = props.Parent,
	})
	if props.outline ~= false then
		UIKit.new("UIStroke", { Color = Color3.new(0, 0, 0), Thickness = props.outlineThickness or 2, Parent = t })
	end
	return t
end

function UIKit.punch(gui: GuiObject, amount: number?)
	local scale = gui:FindFirstChild("PunchScale") :: UIScale?
	if not scale then
		scale = UIKit.new("UIScale", { Name = "PunchScale", Parent = gui })
	end
	local s = scale :: UIScale
	s.Scale = 1 + (amount or 0.15)
	TweenService:Create(s, TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
end

function UIKit.button(props: { [string]: any }): TextButton
	local b = UIKit.new("TextButton", {
		BackgroundColor3 = props.color or C.accent,
		BorderSizePixel = 0,
		AutoButtonColor = false,
		Font = Config.Font,
		TextScaled = true,
		TextColor3 = props.textColor or C.text,
		Text = props.Text or "",
		Size = props.Size,
		Position = props.Position,
		AnchorPoint = props.AnchorPoint,
		Name = props.Name,
		LayoutOrder = props.LayoutOrder,
		ZIndex = props.ZIndex,
		Parent = props.Parent,
	})
	UIKit.stroke(b, Color3.new(0, 0, 0), 3)
	UIKit.new("UIPadding", {
		PaddingLeft = UDim.new(0, 6),
		PaddingRight = UDim.new(0, 6),
		PaddingTop = UDim.new(0, 4),
		PaddingBottom = UDim.new(0, 4),
		Parent = b,
	})
	local base = b.BackgroundColor3
	b.MouseEnter:Connect(function()
		b.BackgroundColor3 = base:Lerp(Color3.new(1, 1, 1), 0.2)
	end)
	b.MouseLeave:Connect(function()
		b.BackgroundColor3 = base
	end)
	b:GetPropertyChangedSignal("BackgroundColor3"):Connect(function()
		-- keep hover base in sync when code recolours the button
		if b.BackgroundColor3 ~= base:Lerp(Color3.new(1, 1, 1), 0.2) then
			base = b.BackgroundColor3
		end
	end)
	if props.onClick then
		b.Activated:Connect(function()
			UIKit.punch(b, 0.1)
			props.onClick()
		end)
	end
	return b
end

function UIKit.bar(props: { [string]: any }): (Frame, Frame)
	local back = UIKit.panel({
		Size = props.Size,
		Position = props.Position,
		AnchorPoint = props.AnchorPoint,
		color = C.background,
		strokeColor = props.strokeColor or Color3.new(0, 0, 0),
		Name = props.Name,
		Parent = props.Parent,
	})
	local fill = UIKit.new("Frame", {
		Name = "Fill",
		BackgroundColor3 = props.fillColor or C.accent,
		BorderSizePixel = 0,
		Size = UDim2.fromScale(0, 1),
		Parent = back,
	})
	return back, fill
end

return UIKit
