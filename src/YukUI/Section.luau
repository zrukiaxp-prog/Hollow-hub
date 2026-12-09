--[[ Contenedor con título. Los controles que crea viven en su propio scope. ]]

local Util = require(script.Parent.Util)
local Controls = require(script.Parent.Controls)
local Scope = require(script.Parent.Scope)

local Section = {}
Section.__index = Section

function Section.new(ctx, parent, title)
	local instance = setmetatable({}, Section)
	instance.ctx = ctx
	instance.scope = Scope.new()
	instance._controls = {}

	local tokens = ctx.theme.Tokens
	local wrapper = Util.create("Frame", {
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		Parent = parent,
	})
	instance.frame = wrapper

	local rule = Util.create("Frame", {
		Size = UDim2.new(1, 0, 0, 1),
		BackgroundColor3 = tokens.stroke,
		BackgroundTransparency = 0.5,
		BorderSizePixel = 0,
		Parent = wrapper,
	})

	local heading = Util.create("TextLabel", {
		Size = UDim2.new(1, 0, 0, 16),
		Position = UDim2.new(0, 0, 0, 10),
		BackgroundTransparency = 1,
		Font = tokens.fontBold,
		TextSize = 9,
		TextColor3 = tokens.accent,
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = string.upper(tostring(title or "")),
		Parent = wrapper,
	})

	local body = Util.create("Frame", {
		Size = UDim2.new(1, 0, 0, 0),
		Position = UDim2.new(0, 0, 0, 30),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		Parent = wrapper,
	})
	instance.body = body

	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 6)
	layout.Parent = body

	instance.scope:Add(ctx.theme.Changed:Connect(function()
		local now = ctx.theme.Tokens
		rule.BackgroundColor3 = now.stroke
		rule.BackgroundTransparency = 0.5
		heading.Font = now.fontBold
		heading.TextColor3 = now.accent
		heading.TextSize = 9
	end))

	return instance
end

function Section:_mount(control)
	table.insert(self._controls, control)
	return control
end

function Section:AddToggle(text, default, callback, description)
	return self:_mount(Controls.Toggle(self.ctx, self.body, {
		text = text, default = default, callback = callback, description = description,
	}))
end

function Section:AddSlider(text, min, max, default, callback, extra)
	local spec = {}
	if extra then
		for key, value in extra do spec[key] = value end
	end
	spec.text, spec.min, spec.max, spec.default, spec.callback = text, min, max, default, callback
	return self:_mount(Controls.Slider(self.ctx, self.body, spec))
end

function Section:AddDropdown(text, options, default, callback)
	return self:_mount(Controls.Dropdown(self.ctx, self.body, {
		text = text, options = options, default = default, callback = callback,
	}))
end

function Section:AddButton(text, callback, style)
	return self:_mount(Controls.Button(self.ctx, self.body, { text = text, callback = callback, style = style }))
end

function Section:AddLabel(text)
	return self:_mount(Controls.Label(self.ctx, self.body, { text = text }))
end

function Section:AddTextInput(text, placeholder, default, callback, multiline)
	return self:_mount(Controls.TextInput(self.ctx, self.body, {
		text = text, placeholder = placeholder, default = default,
		callback = callback, multiline = multiline,
	}))
end

function Section:AddKeybind(text, default, callback)
	return self:_mount(Controls.Keybind(self.ctx, self.body, { text = text, default = default, callback = callback }))
end

function Section:AddDivider()
	local rule = Util.create("Frame", {
		Size = UDim2.new(1, 0, 0, 1),
		BackgroundColor3 = self.ctx.theme.Tokens.stroke,
		BackgroundTransparency = 0.6,
		BorderSizePixel = 0,
		Parent = self.body,
	})
	self.scope:Add(self.ctx.theme.Changed:Connect(function()
		local now = self.ctx.theme.Tokens
		rule.BackgroundColor3 = now.stroke
		rule.BackgroundTransparency = 0.6
	end))
	return rule
end

function Section:GetControls()
	return self._controls
end

function Section:Destroy()
	if self._destroyed then return end
	self._destroyed = true
	for _, control in ipairs(self._controls) do
		pcall(control.Destroy, control)
	end
	table.clear(self._controls)
	self.scope:Clear()
	if self.frame.Parent then self.frame:Destroy() end
end

return Section
