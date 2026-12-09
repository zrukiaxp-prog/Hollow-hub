--[[
	Fábricas de controles. Cada handle posee su propio scope desde la creación:
	todas sus conexiones (incluido el repintado de tema) viven ahí y mueren en Destroy.
	El repintado cubre todas las propiedades dependientes del tema.
]]

local UserInputService = game:GetService("UserInputService")

local Util = require(script.Parent.Util)
local Signal = require(script.Parent.Signal)
local Scope = require(script.Parent.Scope)

local Controls = {}

local openDropdown
local focusedSlider

local function newHandle(ctx, root, repaint)
	local scope = Scope.new()
	local handle = { Changed = Signal.new(), _root = root, _scope = scope }

	function handle:Get() return nil end
	function handle:Set() end
	function handle:Value(value) self:Set(value) end
	function handle:OnChanged(fn) return self.Changed:Connect(fn) end
	function handle:Destroy()
		if self._destroyed then return end
		self._destroyed = true
		if openDropdown == self and self.close then self:close() end
		if focusedSlider == self then focusedSlider = nil end
		self.Changed:Clear()
		scope:Clear()
		if root.Parent then root:Destroy() end
	end

	if repaint then
		scope:Add(ctx.theme.Changed:Connect(repaint))
	end

	return handle, scope
end

local function baseRow(ctx, parent, height)
	local tokens = ctx.theme.Tokens
	local row = Util.create("Frame", {
		Size = UDim2.new(1, 0, 0, height),
		BackgroundColor3 = tokens.surfaceAlt,
		BackgroundTransparency = 0.35,
		BorderSizePixel = 0,
		Parent = parent,
	})
	local corner = Util.corner(row, tokens.radius)
	return row, corner
end

-- ---------- Label ----------
function Controls.Label(ctx, parent, spec)
	local tokens = ctx.theme.Tokens
	local label = Util.create("TextLabel", {
		Size = UDim2.new(1, 0, 0, 18),
		BackgroundTransparency = 1,
		Font = tokens.font,
		TextSize = 11,
		TextColor3 = tokens.textMuted,
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = tostring(spec.text or ""),
		Parent = parent,
	})

	local handle = newHandle(ctx, label, function()
		local now = ctx.theme.Tokens
		label.Font = now.font
		label.TextColor3 = now.textMuted
		label.TextSize = 11
	end)

	function handle:Set(text, silent)
		label.Text = tostring(text or "")
		if not silent then self.Changed:Fire(label.Text) end
	end
	function handle:Get() return label.Text end

	return handle
end

-- ---------- Toggle ----------
function Controls.Toggle(ctx, parent, spec)
	local tokens = ctx.theme.Tokens
	local row, rowCorner = baseRow(ctx, parent, spec.description and 42 or 34)

	local label = Util.create("TextLabel", {
		Size = UDim2.new(1, -66, 0, 16),
		Position = UDim2.new(0, 12, 0, 6),
		BackgroundTransparency = 1,
		Font = tokens.font,
		TextSize = 12,
		TextColor3 = tokens.text,
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = tostring(spec.text or ""),
		Parent = row,
	})

	local description
	if spec.description then
		description = Util.create("TextLabel", {
			Size = UDim2.new(1, -66, 0, 13),
			Position = UDim2.new(0, 12, 0, 23),
			BackgroundTransparency = 1,
			Font = tokens.font,
			TextSize = 9,
			TextColor3 = tokens.textMuted,
			TextXAlignment = Enum.TextXAlignment.Left,
			Text = tostring(spec.description),
			Parent = row,
		})
	end

	local track = Util.create("Frame", {
		Size = UDim2.new(0, 36, 0, 19),
		Position = UDim2.new(1, -48, 0.5, -9),
		BackgroundColor3 = tokens.surface,
		BorderSizePixel = 0,
		Parent = row,
	})
	local trackCorner = Util.corner(track, 10)
	local outline = Util.stroke(track, tokens.stroke, 0.5)

	local knob = Util.create("Frame", {
		Size = UDim2.new(0, 13, 0, 13),
		BackgroundColor3 = tokens.textMuted,
		BorderSizePixel = 0,
		Parent = track,
	})
	local knobCorner = Util.corner(knob, 7)

	local hit = Util.create("TextButton", {
		Size = UDim2.new(1, 0, 1, 0),
		BackgroundTransparency = 1,
		Text = "",
		Parent = row,
	})

	local state = spec.default == true

	local function paint()
		local now = ctx.theme.Tokens
		row.BackgroundColor3 = now.surfaceAlt
		row.BackgroundTransparency = 0.35
		rowCorner.CornerRadius = UDim.new(0, now.radius)
		label.Font = now.font
		label.TextColor3 = now.text
		if description then
			description.Font = now.font
			description.TextColor3 = now.textMuted
		end
		track.BackgroundColor3 = state and now.accentSoft or now.surface
		trackCorner.CornerRadius = UDim.new(0, 10)
		knob.BackgroundColor3 = state and now.accent or now.textMuted
		knobCorner.CornerRadius = UDim.new(0, 7)
		knob.Position = state and UDim2.new(1, -16, 0.5, -6) or UDim2.new(0, 3, 0.5, -6)
		outline.Color = state and now.accent or now.stroke
	end

	local handle, scope = newHandle(ctx, row, paint)

	function handle:Get() return state end
	function handle:Set(value, silent)
		value = value and true or false
		if value == state then return end
		state = value
		paint()
		if not silent then
			self.Changed:Fire(state)
			if spec.callback then task.spawn(spec.callback, state) end
		end
	end

	scope:Add(hit.Activated:Connect(function() handle:Set(not state) end))
	paint()
	return handle
end

-- ---------- Slider ----------
function Controls.Slider(ctx, parent, spec)
	local min = tonumber(spec.min) or 0
	local max = tonumber(spec.max) or 100
	if max < min then min, max = max, min end

	local integer = (spec.decimals or 0) == 0
	local step = tonumber(spec.step) or 1
	if step <= 0 then step = 1 end
	if integer then step = math.max(1, math.floor(step + 0.5)) end
	local decimals = integer and 0 or (spec.decimals or 2)
	local suffix = tostring(spec.suffix or "")

	local tokens = ctx.theme.Tokens
	local row, rowCorner = baseRow(ctx, parent, 48)

	local label = Util.create("TextLabel", {
		Size = UDim2.new(1, -92, 0, 15),
		Position = UDim2.new(0, 12, 0, 6),
		BackgroundTransparency = 1,
		Font = tokens.font,
		TextSize = 12,
		TextColor3 = tokens.text,
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = tostring(spec.text or ""),
		Parent = row,
	})

	local readout = Util.create("TextBox", {
		Size = UDim2.new(0, 70, 0, 16),
		Position = UDim2.new(1, -82, 0, 5),
		BackgroundColor3 = tokens.surface,
		BackgroundTransparency = 0.4,
		BorderSizePixel = 0,
		ClearTextOnFocus = false,
		Font = tokens.fontBold,
		TextSize = 10,
		TextColor3 = tokens.accent,
		TextEditable = false,
		TextXAlignment = Enum.TextXAlignment.Right,
		Parent = row,
	})
	local readoutCorner = Util.corner(readout, 4)
	local readoutStroke = Util.stroke(readout, tokens.stroke, 0.65)

	local track = Util.create("Frame", {
		Size = UDim2.new(1, -24, 0, 4),
		Position = UDim2.new(0, 12, 0, 32),
		BackgroundColor3 = tokens.surface,
		BorderSizePixel = 0,
		Parent = row,
	})
	local trackCorner = Util.corner(track, 2)

	local fill = Util.create("Frame", {
		Size = UDim2.new(0, 0, 1, 0),
		BackgroundColor3 = tokens.accent,
		BorderSizePixel = 0,
		Parent = track,
	})
	local fillCorner = Util.corner(fill, 2)

	local hit = Util.create("TextButton", {
		Size = UDim2.new(1, 0, 0, 20),
		Position = UDim2.new(0, 0, 0, 24),
		BackgroundTransparency = 1,
		Text = "",
		Parent = row,
	})

	local state = Util.snap(tonumber(spec.default) or min, min, max, step)

	local function format(value)
		if integer then
			return tostring(math.floor(value + 0.5)) .. suffix
		end
		return string.format("%." .. decimals .. "f", value) .. suffix
	end

	local editing = false

	local function paint()
		local now = ctx.theme.Tokens
		local alpha = (max > min) and (state - min) / (max - min) or 0
		fill.Size = UDim2.new(Util.clamp(alpha, 0, 1), 0, 1, 0)
		if not editing then readout.Text = format(state) end
		row.BackgroundColor3 = now.surfaceAlt
		row.BackgroundTransparency = 0.35
		rowCorner.CornerRadius = UDim.new(0, now.radius)
		label.Font = now.font
		label.TextColor3 = now.text
		readout.TextColor3 = now.accent
		readout.BackgroundColor3 = now.surface
		readout.BackgroundTransparency = 0.4
		readout.Font = now.fontBold
		readoutCorner.CornerRadius = UDim.new(0, 4)
		readoutStroke.Color = editing and now.accent or now.stroke
		readoutStroke.Transparency = editing and 0.2 or 0.65
		fill.BackgroundColor3 = now.accent
		fillCorner.CornerRadius = UDim.new(0, 2)
		track.BackgroundColor3 = now.surface
		trackCorner.CornerRadius = UDim.new(0, 2)
	end

	local handle, scope = newHandle(ctx, row, paint)

	function handle:Get() return state end
	function handle:Set(value, silent)
		local next_ = Util.snap(tonumber(value) or state, min, max, step)
		if integer then next_ = math.floor(next_ + 0.5) end
		if next_ == state then return end
		state = next_
		paint()
		if not silent then
			self.Changed:Fire(state)
			if spec.callback then task.spawn(spec.callback, state) end
		end
	end
	function handle:GetRange() return min, max, step end

	scope:Add(readout.Focused:Connect(function()
		editing = true
		readout.TextEditable = true
		readout.Text = tostring(state)
		readout:CaptureFocus()
		paint()
	end))
	scope:Add(readout.FocusLost:Connect(function()
		editing = false
		readout.TextEditable = false
		local digits = string.gsub(readout.Text, "[^%-%d%.]", "")
		local parsed = tonumber(digits)
		if parsed then handle:Set(parsed) end
		paint()
	end))
	scope:Add(readout.InputBegan:Connect(function(input)
		local kind = input.UserInputType
		if kind ~= Enum.UserInputType.MouseButton1
			and kind ~= Enum.UserInputType.Touch then return end
		if not editing then readout:CaptureFocus() end
	end))

	local dragging = false
	local function fromX(x)
		local width = math.max(track.AbsoluteSize.X, 1)
		local alpha = Util.clamp((x - track.AbsolutePosition.X) / width, 0, 1)
		handle:Set(min + alpha * (max - min))
	end

	scope:Add(hit.InputBegan:Connect(function(input)
		local kind = input.UserInputType
		if kind ~= Enum.UserInputType.MouseButton1
			and kind ~= Enum.UserInputType.Touch then return end
		dragging = true
		focusedSlider = handle
		fromX(input.Position.X)
	end))
	scope:Add(UserInputService.InputChanged:Connect(function(input)
		if not dragging then return end
		local kind = input.UserInputType
		if kind == Enum.UserInputType.MouseMovement
			or kind == Enum.UserInputType.Touch then
			fromX(input.Position.X)
		end
	end))
	scope:Add(UserInputService.InputEnded:Connect(function(input)
		local kind = input.UserInputType
		if kind == Enum.UserInputType.MouseButton1
			or kind == Enum.UserInputType.Touch then
			dragging = false
		end
	end))
	scope:Add(UserInputService.InputBegan:Connect(function(input, processed)
		if processed or focusedSlider ~= handle or editing then return end
		if input.KeyCode == Enum.KeyCode.Left then
			handle:Set(state - step)
		elseif input.KeyCode == Enum.KeyCode.Right then
			handle:Set(state + step)
		end
	end))

	paint()
	return handle
end

-- ---------- Dropdown ----------
function Controls.Dropdown(ctx, parent, spec)
	local tokens = ctx.theme.Tokens
	local row, rowCorner = baseRow(ctx, parent, 38)

	local options = table.clone(spec.options or {})
	local state = table.find(options, spec.default) and spec.default or options[1]

	local button = Util.create("TextButton", {
		Size = UDim2.new(1, -24, 0, 26),
		Position = UDim2.new(0, 12, 0.5, -13),
		BackgroundColor3 = tokens.surface,
		BorderSizePixel = 0,
		AutoButtonColor = false,
		Font = tokens.font,
		TextSize = 11,
		TextColor3 = tokens.text,
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = "  " .. tostring(state or "seleccionar..."),
		Parent = row,
	})
	local buttonCorner = Util.corner(button, 6)
	local outline = Util.stroke(button, tokens.stroke, 0.5)

	local chevron = Util.create("TextLabel", {
		Size = UDim2.new(0, 16, 0, 16),
		Position = UDim2.new(1, -22, 0.5, -8),
		BackgroundTransparency = 1,
		Font = tokens.fontBold,
		TextSize = 10,
		TextColor3 = tokens.textMuted,
		Text = "v",
		Parent = button,
	})

	local handle, scope = newHandle(ctx, row)
	local list
	local listScope
	local items
	local index = 1
	local open = false

	local function paint()
		local now = ctx.theme.Tokens
		row.BackgroundColor3 = now.surfaceAlt
		row.BackgroundTransparency = 0.35
		rowCorner.CornerRadius = UDim.new(0, now.radius)
		button.BackgroundColor3 = now.surface
		buttonCorner.CornerRadius = UDim.new(0, 6)
		button.TextColor3 = now.text
		button.Font = now.font
		outline.Color = open and now.accent or now.stroke
		chevron.TextColor3 = now.textMuted
		chevron.Font = now.fontBold
	end

	local function syncText()
		button.Text = "  " .. tostring(state or "seleccionar...")
	end

	local function scrollToHighlight()
		if not list or not items or not items[index] then return end
		local target = items[index]
		local top = target.AbsolutePosition.Y - list.AbsolutePosition.Y
		local height = list.AbsoluteSize.Y
		if top < 0 or top > height - 26 then
			list.CanvasPosition = Vector2.new(0, math.max(0, list.CanvasPosition.Y + top - height * 0.5))
		end
	end

	function handle:Get() return state end
	function handle:Set(value, silent)
		if not table.find(options, value) then return end
		if value == state then return end
		state = value
		syncText()
		paint()
		if not silent then
			self.Changed:Fire(state)
			if spec.callback then task.spawn(spec.callback, state) end
		end
	end

	function handle:Refresh(newOptions, keepValue)
		options = table.clone(newOptions or {})
		if not keepValue or not table.find(options, state) then
			state = options[1]
			syncText()
		end
		if open then
			handle:close()
			handle:open()
		end
	end

	function handle:open()
		if open or #options == 0 then return end
		if openDropdown and openDropdown ~= handle then openDropdown:close() end
		openDropdown = handle
		open = true
		paint()

		listScope = Scope.new()
		items = {}
		local position = button.AbsolutePosition
		local size = button.AbsoluteSize

		list = Util.create("ScrollingFrame", {
			Size = UDim2.new(0, size.X, 0, math.min(#options * 26 + 8, 168)),
			Position = UDim2.new(0, position.X, 0, position.Y + size.Y + 4),
			BackgroundColor3 = ctx.theme.Tokens.surface,
			BorderSizePixel = 0,
			CanvasSize = UDim2.new(),
			AutomaticCanvasSize = Enum.AutomaticSize.Y,
			ScrollBarThickness = 2,
			ZIndex = 40,
			Parent = ctx.overlay,
		})
		Util.corner(list, 6)
		Util.stroke(list, ctx.theme.Tokens.accent, 0.6)
		Util.padding(list, 4, 4, 4, 4)

		local layout = Instance.new("UIListLayout")
		layout.Padding = UDim.new(0, 2)
		layout.Parent = list

		for _, option in ipairs(options) do
			local item = Util.create("TextButton", {
				Size = UDim2.new(1, 0, 0, 24),
				BackgroundColor3 = ctx.theme.Tokens.surfaceAlt,
				BackgroundTransparency = 0.4,
				BorderSizePixel = 0,
				AutoButtonColor = false,
				Font = ctx.theme.Tokens.font,
				TextSize = 11,
				TextColor3 = ctx.theme.Tokens.text,
				TextXAlignment = Enum.TextXAlignment.Left,
				Text = "  " .. tostring(option),
				Parent = list,
			})
			Util.corner(item, 5)
			table.insert(items, item)
			listScope:Add(item.Activated:Connect(function()
				handle:Set(option)
				handle:close()
			end))
		end

		index = math.max(table.find(options, state) or 1, 1)
	end

	function handle:close()
		if not open then return end
		open = false
		if openDropdown == handle then openDropdown = nil end
		if listScope then
			listScope:Clear()
			listScope = nil
		end
		if list then
			list:Destroy()
			list = nil
		end
		items = nil
		paint()
	end

	-- Teclado: no cierra. Registrada antes que el cierre exterior.
	scope:Add(UserInputService.InputBegan:Connect(function(input, processed)
		if not open or processed then return end
		local code = input.KeyCode
		if code == Enum.KeyCode.Escape then
			handle:close()
		elseif code == Enum.KeyCode.Up then
			index = math.max(index - 1, 1)
			scrollToHighlight()
		elseif code == Enum.KeyCode.Down then
			index = math.min(index + 1, #options)
			scrollToHighlight()
		elseif code == Enum.KeyCode.Return or code == Enum.KeyCode.KeypadEnter then
			handle:Set(options[index])
			handle:close()
		end
	end))

	-- Cierre exterior: solo puntero, nunca teclado.
	scope:Add(UserInputService.InputBegan:Connect(function(input)
		if not open then return end
		local kind = input.UserInputType
		if kind ~= Enum.UserInputType.MouseButton1
			and kind ~= Enum.UserInputType.Touch then
			return
		end
		local position = input.Position
		if list and Util.guiAt(position, list) then return end
		if Util.guiAt(position, button) then return end
		handle:close()
	end))

	scope:Add(button.Activated:Connect(function()
		if open then handle:close() else handle:open() end
	end))

	paint()
	return handle
end

-- ---------- Button ----------
function Controls.Button(ctx, parent, spec)
	local tokens = ctx.theme.Tokens
	local danger = spec.style == "danger"

	local button = Util.create("TextButton", {
		Size = UDim2.new(1, 0, 0, 30),
		BackgroundColor3 = tokens.surfaceAlt,
		BackgroundTransparency = 0.2,
		BorderSizePixel = 0,
		AutoButtonColor = false,
		Font = tokens.font,
		TextSize = 11,
		TextColor3 = danger and tokens.danger or tokens.text,
		Text = tostring(spec.text or ""),
		Parent = parent,
	})
	local corner = Util.corner(button, 6)
	local outline = Util.stroke(button, danger and tokens.danger or tokens.stroke, 0.55)

	local handle, scope = newHandle(ctx, button, function()
		local now = ctx.theme.Tokens
		button.BackgroundColor3 = now.surfaceAlt
		corner.CornerRadius = UDim.new(0, now.radius)
		button.Font = now.font
		button.TextColor3 = danger and now.danger or now.text
		outline.Color = danger and now.danger or now.stroke
	end)

	scope:Add(button.MouseEnter:Connect(function()
		button.BackgroundTransparency = 0.05
		outline.Transparency = 0.2
	end))
	scope:Add(button.MouseLeave:Connect(function()
		button.BackgroundTransparency = 0.2
		outline.Transparency = 0.55
	end))
	scope:Add(button.Activated:Connect(function()
		if spec.callback then task.spawn(spec.callback) end
	end))

	return handle
end

-- ---------- TextInput ----------
function Controls.TextInput(ctx, parent, spec)
	local tokens = ctx.theme.Tokens
	local multiline = spec.multiline == true

	local wrapper = Util.create("Frame", {
		Size = UDim2.new(1, 0, 0, multiline and 108 or 46),
		BackgroundColor3 = tokens.surfaceAlt,
		BackgroundTransparency = 0.35,
		BorderSizePixel = 0,
		Parent = parent,
	})
	local wrapperCorner = Util.corner(wrapper, tokens.radius)

	local caption = Util.create("TextLabel", {
		Size = UDim2.new(1, -20, 0, 14),
		Position = UDim2.new(0, 10, 0, 5),
		BackgroundTransparency = 1,
		Font = tokens.font,
		TextSize = 10,
		TextColor3 = tokens.textMuted,
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = tostring(spec.text or ""),
		Parent = wrapper,
	})

	local box = Util.create("TextBox", {
		Size = UDim2.new(1, -20, 0, multiline and 78 or 22),
		Position = UDim2.new(0, 10, 0, multiline and 20 or 18),
		BackgroundColor3 = tokens.surface,
		BorderSizePixel = 0,
		ClearTextOnFocus = false,
		Font = tokens.font,
		MultiLine = multiline,
		TextSize = multiline and 11 or 12,
		TextColor3 = tokens.text,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = multiline and Enum.TextYAlignment.Top or Enum.TextYAlignment.Center,
		TextWrapped = multiline,
		PlaceholderText = tostring(spec.placeholder or ""),
		PlaceholderColor3 = tokens.textMuted,
		Text = tostring(spec.default or ""),
		Parent = wrapper,
	})
	local boxCorner = Util.corner(box, 5)
	Util.padding(box, 6, 6, multiline and 4 or 0, multiline and 4 or 0)
	local outline = Util.stroke(box, tokens.stroke, 0.6)

	local handle, scope = newHandle(ctx, wrapper, function()
		local now = ctx.theme.Tokens
		wrapper.BackgroundColor3 = now.surfaceAlt
		wrapper.BackgroundTransparency = 0.35
		wrapperCorner.CornerRadius = UDim.new(0, now.radius)
		caption.Font = now.font
		caption.TextColor3 = now.textMuted
		box.BackgroundColor3 = now.surface
		boxCorner.CornerRadius = UDim.new(0, 5)
		box.Font = now.font
		box.TextColor3 = now.text
		box.PlaceholderColor3 = now.textMuted
		outline.Color = now.stroke
	end)

	function handle:Get() return box.Text end
	function handle:Set(value, silent)
		box.Text = tostring(value or "")
		if not silent then
			self.Changed:Fire(box.Text)
			if spec.callback then task.spawn(spec.callback, box.Text) end
		end
	end

	scope:Add(box.Focused:Connect(function()
		outline.Color = ctx.theme.Tokens.accent
		outline.Transparency = 0.2
	end))
	scope:Add(box.FocusLost:Connect(function()
		outline.Color = ctx.theme.Tokens.stroke
		outline.Transparency = 0.6
		handle.Changed:Fire(box.Text)
		if spec.callback then task.spawn(spec.callback, box.Text) end
	end))

	return handle
end

-- ---------- Keybind ----------
function Controls.Keybind(ctx, parent, spec)
	local tokens = ctx.theme.Tokens
	local row, rowCorner = baseRow(ctx, parent, 38)

	local label = Util.create("TextLabel", {
		Size = UDim2.new(1, -104, 0, 16),
		Position = UDim2.new(0, 12, 0.5, -8),
		BackgroundTransparency = 1,
		Font = tokens.font,
		TextSize = 11,
		TextColor3 = tokens.text,
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = tostring(spec.text or ""),
		Parent = row,
	})

	local button = Util.create("TextButton", {
		Size = UDim2.new(0, 86, 0, 24),
		Position = UDim2.new(1, -96, 0.5, -12),
		BackgroundColor3 = tokens.surface,
		BorderSizePixel = 0,
		AutoButtonColor = false,
		Font = tokens.fontBold,
		TextSize = 10,
		TextColor3 = tokens.textMuted,
		Text = "—",
		Parent = row,
	})
	local buttonCorner = Util.corner(button, 5)
	local outline = Util.stroke(button, tokens.stroke, 0.55)

	local state = spec.default
	local capturing = false

	local function paint()
		local now = ctx.theme.Tokens
		row.BackgroundColor3 = now.surfaceAlt
		row.BackgroundTransparency = 0.35
		rowCorner.CornerRadius = UDim.new(0, now.radius)
		button.Text = capturing and "pulsa una tecla" or (state and state.Name or "—")
		button.BackgroundColor3 = now.surface
		buttonCorner.CornerRadius = UDim.new(0, 5)
		button.TextColor3 = capturing and now.accent or now.textMuted
		button.Font = now.fontBold
		outline.Color = capturing and now.accent or now.stroke
		label.Font = now.font
		label.TextColor3 = now.text
	end

	local handle, scope = newHandle(ctx, row, paint)

	function handle:Get() return state end
	function handle:Set(value, silent)
		state = value
		paint()
		if not silent then
			self.Changed:Fire(state)
			if spec.callback then task.spawn(spec.callback, state) end
		end
	end

	scope:Add(button.Activated:Connect(function()
		capturing = not capturing
		paint()
	end))
	scope:Add(UserInputService.InputBegan:Connect(function(input, processed)
		if processed or not capturing then return end
		if input.KeyCode == Enum.KeyCode.Unknown then return end
		capturing = false
		handle:Set(input.KeyCode)
	end))

	paint()
	return handle
end

return Controls
