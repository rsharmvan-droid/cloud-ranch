--[[
	Gui: tiny helpers for building the on-screen interface in code.
]]

local Gui = {}

Gui.Colors = {
	Panel = Color3.fromRGB(245, 248, 255),
	Row = Color3.fromRGB(255, 255, 255),
	Dark = Color3.fromRGB(45, 55, 95),
	Text = Color3.fromRGB(40, 45, 70),
	SubText = Color3.fromRGB(110, 115, 140),
	Blue = Color3.fromRGB(85, 155, 255),
	Green = Color3.fromRGB(70, 195, 110),
	Pink = Color3.fromRGB(255, 125, 175),
	Gold = Color3.fromRGB(255, 190, 60),
	Red = Color3.fromRGB(235, 85, 85),
	Grey = Color3.fromRGB(170, 175, 190),
}

Gui.Font = Enum.Font.FredokaOne

-- Gui.new("Frame", { Size = ..., Parent = ... }, { children })
function Gui.new(className: string, props, children)
	local inst = Instance.new(className)
	local parent = nil
	for key, value in props or {} do
		if key == "Parent" then
			parent = value
		else
			inst[key] = value
		end
	end
	for _, child in children or {} do
		child.Parent = inst
	end
	if parent then
		inst.Parent = parent
	end
	return inst
end

function Gui.corner(radius: number?)
	return Gui.new("UICorner", { CornerRadius = UDim.new(0, radius or 12) })
end

function Gui.stroke(color: Color3?, thickness: number?)
	return Gui.new("UIStroke", {
		Color = color or Color3.fromRGB(255, 255, 255),
		Thickness = thickness or 2,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
	})
end

function Gui.padding(px: number)
	return Gui.new("UIPadding", {
		PaddingLeft = UDim.new(0, px),
		PaddingRight = UDim.new(0, px),
		PaddingTop = UDim.new(0, px),
		PaddingBottom = UDim.new(0, px),
	})
end

function Gui.label(text: string, props)
	local label = Gui.new("TextLabel", {
		BackgroundTransparency = 1,
		Font = Gui.Font,
		Text = text,
		TextColor3 = Gui.Colors.Text,
		TextScaled = true,
		TextXAlignment = Enum.TextXAlignment.Left,
	})
	for key, value in props or {} do
		label[key] = value
	end
	Gui.new("UITextSizeConstraint", { MaxTextSize = 30, Parent = label })
	return label
end

function Gui.button(text: string, color: Color3, props)
	local button = Gui.new("TextButton", {
		BackgroundColor3 = color,
		Font = Gui.Font,
		Text = text,
		TextColor3 = Color3.fromRGB(255, 255, 255),
		TextScaled = true,
		AutoButtonColor = true,
	}, {
		Gui.corner(10),
		Gui.new("UITextSizeConstraint", { MaxTextSize = 24 }),
		Gui.new("UIPadding", { PaddingLeft = UDim.new(0, 6), PaddingRight = UDim.new(0, 6), PaddingTop = UDim.new(0, 4), PaddingBottom = UDim.new(0, 4) }),
	})
	for key, value in props or {} do
		button[key] = value
	end
	return button
end

return Gui
