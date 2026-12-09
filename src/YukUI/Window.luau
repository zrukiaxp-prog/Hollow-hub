--[[
	Ventana arrastrable, minimizable, restaurable y redimensionable.
	Se adapta a viewports menores que el tamaño mínimo y renueva la cámara.
]]

local Workspace = game:GetService("Workspace")

local Util = require(script.Parent.Util)
local Icons = require(script.Parent.Icons)
local Tab = require(script.Parent.Tab)
local Scope = require(script.Parent.Scope)
local Signal = require(script.Parent.Signal)

local Window = {}
Window.__index = Window

local HEADER = 44
local BASE_WIDTH = 620
local BASE_HEIGHT = 430
local MIN_WIDTH = 340
local MIN_HEIGHT = 260
local HARD_MIN_WIDTH = 200
local HARD_MIN_HEIGHT = 140
local COMPACT_WIDTH = 430
local MARGIN = 12

function Window.new(lib, gui, title, subtitle)
	local instance = setmetatable({
		lib = lib,
		gui = gui,
		scope = Scope.new(),
		cameraScope = Scope.new(),
		tabs = {},
		nav = {},
		minimized = false,
		visible = true,
		width = BASE_WIDTH,
		height = BASE_HEIGHT,
		Closed = Signal.new(),
	}, Window)

	local tokens = lib.theme.Tokens

	local root = Util.create("Frame", {
		Name = "Window",
		Size = UDim2.new(0, BASE_WIDTH, 0, BASE_HEIGHT),
		Position = UDim2.new(0.5, -BASE_WIDTH / 2, 0.5, -BASE_HEIGHT / 2),
		BackgroundColor3 = tokens.bg,
		BackgroundTransparency = tokens.transparency,
		BorderSizePixel = 0,
		ClipsDescendants = true,
		Parent = gui,
	})
	instance.root = root
	local rootCorner = Util.corner(root, tokens.windowRadius)
	local border = Util.stroke(root, tokens.accent, 0.78)

	local header = Util.create("Frame", {
		Size = UDim2.new(1, 0, 0, HEADER),
		BackgroundColor3 = tokens.surface,
		BackgroundTransparency = 0.35,
		BorderSizePixel = 0,
		Parent = root,
	})
	local headerCorner = Util.corner(header, tokens.windowRadius)
	instance.header = header

	local mark = Util.create("Frame", {
		Size = UDim2.new(0, 8, 0, 8),
		Position = UDim2.new(0, 16, 0, 18),
		BackgroundColor3 = tokens.accent,
		BorderSizePixel = 0,
		Parent = header,
	})
	local markCorner = Util.corner(mark, 4)

	local titleLabel = Util.create("TextLabel", {
		Size = UDim2.new(0, 250, 0, 16),
		Position = UDim2.new(0, 30, 0, 8),
		BackgroundTransparency = 1,
		Font = tokens.fontBold,
		TextSize = 12,
		TextColor3 = tokens.text,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Text = tostring(title or "Yuk Mod"),
		Parent = header,
	})
	instance.titleLabel = titleLabel

	local subtitleLabel = Util.create("TextLabel", {
		Size = UDim2.new(0, 250, 0, 12),
		Position = UDim2.new(0, 30, 0, 24),
		BackgroundTransparency = 1,
		Font = tokens.font,
		TextSize = 9,
		TextColor3 = tokens.textMuted,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Text = tostring(subtitle or ""),
		Parent = header,
	})
	instance.subtitleLabel = subtitleLabel

	local function headerButton(glyph, offset, callback)
		local button = Util.create("TextButton", {
			Size = UDim2.new(0, 26, 0, 26),
			Position = UDim2.new(1, offset, 0, 9),
			BackgroundColor3 = tokens.surfaceAlt,
			BackgroundTransparency = 0.35,
			BorderSizePixel = 0,
			AutoButtonColor = false,
			Font = tokens.fontBold,
			TextSize = 13,
			TextColor3 = tokens.textMuted,
			Text = glyph,
			Parent = header,
		})
		local corner = Util.corner(button, 6)
		instance.scope:Add(lib.theme.Changed:Connect(function(now)
			button.BackgroundColor3 = now.surfaceAlt
			button.Font = now.fontBold
			button.TextColor3 = now.textMuted
			corner.CornerRadius = UDim.new(0, 6)
		end))
		instance.scope:Add(button.Activated:Connect(callback))
		return button
	end

	instance.minimizeButton = headerButton("–", -66, function() instance:ToggleMinimized() end)
	headerButton("×", -34, function() instance:Destroy() end)

	Util.drag(instance.scope, root, header, nil, function(candidate)
		return instance:_clampPosition(candidate)
	end)

	instance.scope:Add(header.InputBegan:Connect(function(input)
		if not instance.minimized then return end
		if Util.buttonAt(input.Position) then return end
		instance:SetMinimized(false)
	end))

	local sidebar = Util.create("Frame", {
		Size = UDim2.new(0, 138, 1, -HEADER),
		Position = UDim2.new(0, 0, 0, HEADER),
		BackgroundColor3 = tokens.surface,
		BackgroundTransparency = 0.55,
		BorderSizePixel = 0,
		Parent = root,
	})
	instance.sidebar = sidebar

	local content = Util.create("Frame", {
		Size = UDim2.new(1, -154, 1, -HEADER - 14),
		Position = UDim2.new(0, 146, 0, HEADER + 6),
		BackgroundTransparency = 1,
		Parent = root,
	})
	instance.content = content

	local navLayout = Instance.new("UIListLayout")
	navLayout.Padding = UDim.new(0, 4)
	navLayout.Parent = sidebar
	Util.padding(sidebar, 8, 8, 8, 8)

	local footer = Util.create("TextLabel", {
		Size = UDim2.new(1, -16, 0, 12),
		Position = UDim2.new(0, 8, 1, -18),
		BackgroundTransparency = 1,
		Font = tokens.font,
		TextSize = 9,
		TextColor3 = tokens.textMuted,
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = "Yuk UI v" .. tostring(lib.Version),
		Parent = sidebar,
	})

	local grip = Util.create("Frame", {
		Size = UDim2.new(0, 16, 0, 16),
		Position = UDim2.new(1, -16, 1, -16),
		BackgroundColor3 = tokens.accent,
		BackgroundTransparency = 0.55,
		BorderSizePixel = 0,
		ZIndex = 3,
		Parent = root,
	})
	local gripCorner = Util.corner(grip, 4)
	instance.grip = grip

	Util.resize(
		instance.scope,
		root,
		grip,
		function()
			local minWidth, minHeight = instance:_minSize()
			return Vector2.new(minWidth, minHeight)
		end,
		function()
			local maxWidth, maxHeight = instance:_maxSize()
			return Vector2.new(maxWidth, maxHeight)
		end,
		function(width, height)
			instance.width, instance.height = width, height
		end
	)

	instance.scope:Add(lib.theme.Changed:Connect(function(now)
		root.BackgroundColor3 = now.bg
		root.BackgroundTransparency = now.transparency
		rootCorner.CornerRadius = UDim.new(0, now.windowRadius)
		border.Color = now.accent
		header.BackgroundColor3 = now.surface
		header.BackgroundTransparency = 0.35
		headerCorner.CornerRadius = UDim.new(0, now.windowRadius)
		titleLabel.Font = now.fontBold
		titleLabel.TextColor3 = now.text
		subtitleLabel.Font = now.font
		subtitleLabel.TextColor3 = now.textMuted
		sidebar.BackgroundColor3 = now.surface
		sidebar.BackgroundTransparency = 0.55
		footer.Font = now.font
		footer.TextColor3 = now.textMuted
		mark.BackgroundColor3 = now.accent
		markCorner.CornerRadius = UDim.new(0, 4)
		grip.BackgroundColor3 = now.accent
		gripCorner.CornerRadius = UDim.new(0, 4)
		for _, entry in pairs(instance.nav) do
			Icons.tint(entry.icon, now.textMuted)
			entry.label.Font = now.font
		end
	end))

	instance.scope:Add(Workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
		instance:_bindCamera()
	end))

	instance:_bindCamera()
	return instance
end

function Window:_maxSize()
	local camera = Workspace.CurrentCamera
	local viewport = camera and camera.ViewportSize or Vector2.new(BASE_WIDTH, BASE_HEIGHT)
	return math.max(viewport.X - MARGIN * 2, HARD_MIN_WIDTH),
		math.max(viewport.Y - MARGIN * 2, HARD_MIN_HEIGHT)
end

function Window:_minSize()
	local maxWidth, maxHeight = self:_maxSize()
	return math.min(MIN_WIDTH, maxWidth), math.min(MIN_HEIGHT, maxHeight)
end

function Window:_bindCamera()
	self.cameraScope:Clear()
	local camera = Workspace.CurrentCamera
	if camera then
		self.cameraScope:Add(camera:GetPropertyChangedSignal("ViewportSize"):Connect(function()
			self:_applyViewport()
		end))
	end
	self:_applyViewport()
end

function Window:_clampPosition(position)
	local camera = Workspace.CurrentCamera
	local viewport = camera and camera.ViewportSize or Vector2.new(BASE_WIDTH, BASE_HEIGHT)
	local size = self.root.AbsoluteSize
	local width = math.max(size.X, 1)
	local height = math.max(size.Y, 1)

	local x = Util.clamp(position.X.Offset, 0, math.max(0, viewport.X - width))
	local y = Util.clamp(position.Y.Offset, 0, math.max(0, viewport.Y - height))
	return UDim2.new(0, x, 0, y)
end

function Window:_applyViewport()
	local maxWidth, maxHeight = self:_maxSize()
	local minWidth, minHeight = self:_minSize()
	local width = Util.clamp(self.width, minWidth, maxWidth)
	local height = Util.clamp(self.height, minHeight, maxHeight)

	self.root.Size = UDim2.new(0, width, 0, self.minimized and HEADER or height)
	self.root.Position = self:_clampPosition(self.root.Position)

	-- Modo compacto real cuando no cabe el diseño normal.
	local compact = width < COMPACT_WIDTH
	self.subtitleLabel.Visible = not compact
	self.sidebar.Size = UDim2.new(0, compact and 104 or 138, 1, -HEADER)
	self.content.Position = UDim2.new(0, compact and 112 or 146, 0, HEADER + 6)
	self.content.Size = UDim2.new(1, -(compact and 120 or 154), 1, -HEADER - 14)
end

function Window:AddTab(name, icon)
	local tab = Tab.new(self.lib:Context(self), self.content, name)

	local holder = Util.create("TextButton", {
		Size = UDim2.new(1, 0, 0, 30),
		BackgroundColor3 = self.lib.theme.Tokens.surfaceAlt,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		AutoButtonColor = false,
		Text = "",
		Parent = self.sidebar,
	})
	local holderCorner = Util.corner(holder, 6)

	local iconHolder = Icons.draw(holder, icon or "misc", self.lib.theme.Tokens.textMuted)
	iconHolder.Position = UDim2.new(0, 10, 0.5, -7)

	local label = Util.create("TextLabel", {
		Size = UDim2.new(1, -34, 1, 0),
		Position = UDim2.new(0, 32, 0, 0),
		BackgroundTransparency = 1,
		Font = self.lib.theme.Tokens.font,
		TextSize = 11,
		TextColor3 = self.lib.theme.Tokens.textMuted,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Text = tostring(name),
		Parent = holder,
	})

	local indicator = Util.create("Frame", {
		Size = UDim2.new(0, 2, 0, 16),
		Position = UDim2.new(0, 0, 0.5, -8),
		BackgroundColor3 = self.lib.theme.Tokens.accent,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Parent = holder,
	})

	self.scope:Add(holder.Activated:Connect(function() self:SelectTab(tab) end))
	self.scope:Add(self.lib.theme.Changed:Connect(function(now)
		holder.BackgroundColor3 = now.surfaceAlt
		holderCorner.CornerRadius = UDim.new(0, 6)
		indicator.BackgroundColor3 = now.accent
	end))

	table.insert(self.tabs, tab)
	self.nav[tab] = { holder = holder, icon = iconHolder, label = label, indicator = indicator }

	if #self.tabs == 1 then self:SelectTab(tab) end
	return tab
end

function Window:SelectTab(target)
	self.current = target
	local tokens = self.lib.theme.Tokens
	for tab, entry in pairs(self.nav) do
		local active = tab == target
		entry.holder.BackgroundTransparency = active and 0.55 or 1
		entry.label.TextColor3 = active and tokens.text or tokens.textMuted
		entry.indicator.BackgroundTransparency = active and 0 or 1
		Icons.tint(entry.icon, active and tokens.accent or tokens.textMuted)
		tab:Show(active)
	end
end

function Window:SetTitle(title, subtitle)
	if title ~= nil then self.titleLabel.Text = tostring(title) end
	if subtitle ~= nil then self.subtitleLabel.Text = tostring(subtitle) end
end

function Window:SetMinimized(state)
	state = state == true
	self.minimized = state
	self.sidebar.Visible = not state
	self.content.Visible = not state
	self.grip.Visible = not state
	self.minimizeButton.Text = state and "+" or "–"
	self.minimizeButton.TextSize = state and 15 or 13
	local maxWidth, maxHeight = self:_maxSize()
	local minWidth, minHeight = self:_minSize()
	local width = Util.clamp(self.width, minWidth, maxWidth)
	local height = Util.clamp(self.height, minHeight, maxHeight)
	self.root.Size = UDim2.new(0, width, 0, state and HEADER or height)
	self.root.Position = self:_clampPosition(self.root.Position)
end

function Window:ToggleMinimized()
	self:SetMinimized(not self.minimized)
end

function Window:SetSize(width, height)
	local maxWidth, maxHeight = self:_maxSize()
	local minWidth, minHeight = self:_minSize()
	self.width = Util.clamp(width, minWidth, maxWidth)
	self.height = Util.clamp(height, minHeight, maxHeight)
	self.root.Size = UDim2.new(0, self.width, 0, self.minimized and HEADER or self.height)
	self.root.Position = self:_clampPosition(self.root.Position)
	self:_applyViewport()
end

function Window:SetVisible(state)
	self.visible = state == true
	self.root.Visible = self.visible
end

function Window:Destroy()
	if self._destroyed then return end
	self._destroyed = true
	for _, tab in ipairs(self.tabs) do
		pcall(tab.Destroy, tab)
	end
	table.clear(self.tabs)
	table.clear(self.nav)
	self.Closed:Fire(self)
	self.Closed:Clear()
	self.cameraScope:Clear()
	self.scope:Clear()
	if self.root.Parent then self.root:Destroy() end
end

return Window
