--[[ Página con dos columnas de secciones. ]]

local Util = require(script.Parent.Util)
local Section = require(script.Parent.Section)
local Scope = require(script.Parent.Scope)

local Tab = {}
Tab.__index = Tab

function Tab.new(ctx, parent, name)
	local instance = setmetatable({
		ctx = ctx,
		name = name,
		scope = Scope.new(),
		sections = {},
	}, Tab)

	local page = Util.create("Frame", {
		Size = UDim2.new(1, 0, 1, 0),
		BackgroundTransparency = 1,
		Visible = false,
		Parent = parent,
	})
	instance.frame = page

	local function column(position, side)
		local frame = Util.create("ScrollingFrame", {
			Size = UDim2.new(0.5, -5, 1, 0),
			Position = position,
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			CanvasSize = UDim2.new(),
			AutomaticCanvasSize = Enum.AutomaticSize.Y,
			ScrollBarThickness = 3,
			ScrollBarImageColor3 = ctx.theme.Tokens.accentSoft,
		}, page)
		local layout = Instance.new("UIListLayout")
		layout.Padding = UDim.new(0, 12)
		layout.Parent = frame
		Util.padding(frame, side == "left" and 0 or 5, side == "left" and 5 or 0, 0, 12)
		instance.scope:Add(ctx.theme.Changed:Connect(function()
			frame.ScrollBarImageColor3 = ctx.theme.Tokens.accentSoft
		end))
		return frame
	end

	instance.left = column(UDim2.new(0, 0, 0, 0), "left")
	instance.right = column(UDim2.new(0.5, 5, 0, 0), "right")

	return instance
end

function Tab:AddSection(title, side)
	local target = (side == "right") and self.right or self.left
	local section = Section.new(self.ctx, target, title)
	table.insert(self.sections, section)
	return section
end

function Tab:Show(state)
	self.frame.Visible = state
end

function Tab:Destroy()
	if self._destroyed then return end
	self._destroyed = true
	for _, section in ipairs(self.sections) do
		pcall(section.Destroy, section)
	end
	table.clear(self.sections)
	self.scope:Clear()
	if self.frame.Parent then self.frame:Destroy() end
end

return Tab
