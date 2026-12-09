--[[ Cola de avisos. Cada aviso tiene scope propio, tarea cancelable y repintado de tema. ]]

local Signal = require(script.Parent.Signal)
local Scope = require(script.Parent.Scope)
local Util = require(script.Parent.Util)

local Notifications = {}
Notifications.__index = Notifications

local KINDS = {
	info = "accent",
	success = "ok",
	warn = "warn",
	error = "danger",
}

function Notifications.new(ctx, parent, limit)
	local instance = setmetatable({
		ctx = ctx,
		parent = parent,
		limit = limit or 5,
		live = {},
		scope = Scope.new(),
		Pushed = Signal.new(),
	}, Notifications)

	instance.container = Util.create("Frame", {
		Name = "Notifications",
		Size = UDim2.new(0, 268, 0, 320),
		Position = UDim2.new(1, -288, 0, 18),
		BackgroundTransparency = 1,
		Parent = parent,
	})

	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 6)
	layout.Parent = instance.container

	-- Un único repintado para todos los avisos vivos.
	instance.scope:Add(ctx.theme.Changed:Connect(function(tokens)
		for _, record in ipairs(instance.live) do
			if record.card then
				local color = tokens[record.colorKey]
				record.card.BackgroundColor3 = tokens.surface
				record.accent.BackgroundColor3 = color
				record.title.Font = tokens.fontBold
				record.title.TextColor3 = color
				record.content.Font = tokens.font
				record.content.TextColor3 = tokens.textMuted
				record.outline.Color = color
			end
		end
	end))

	return instance
end

function Notifications:Notify(kind, title, content, duration)
	local tokens = self.ctx.theme.Tokens
	local colorKey = KINDS[kind] or "accent"
	local color = tokens[colorKey]

	local card = Util.create("Frame", {
		Size = UDim2.new(1, 0, 0, 46),
		BackgroundColor3 = tokens.surface,
		BackgroundTransparency = 0.05,
		BorderSizePixel = 0,
		Parent = self.container,
	})
	Util.corner(card, 8)
	local outline = Util.stroke(card, color, 0.45)

	local accent = Util.create("Frame", {
		Size = UDim2.new(0, 2, 1, -14),
		Position = UDim2.new(0, 8, 0, 7),
		BackgroundColor3 = color,
		BorderSizePixel = 0,
		Parent = card,
	})

	local titleLabel = Util.create("TextLabel", {
		Size = UDim2.new(1, -30, 0, 14),
		Position = UDim2.new(0, 18, 0, 7),
		BackgroundTransparency = 1,
		Font = tokens.fontBold,
		TextSize = 10,
		TextColor3 = color,
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = tostring(title or ""),
		Parent = card,
	})

	local contentLabel = Util.create("TextLabel", {
		Size = UDim2.new(1, -30, 0, 20),
		Position = UDim2.new(0, 18, 0, 21),
		BackgroundTransparency = 1,
		Font = tokens.font,
		TextSize = 10,
		TextColor3 = tokens.textMuted,
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = tostring(content or ""),
		Parent = card,
	})

	local hit = Util.create("TextButton", {
		Size = UDim2.new(1, 0, 1, 0),
		BackgroundTransparency = 1,
		Text = "",
		Parent = card,
	})

	local record = {
		card = card,
		accent = accent,
		title = titleLabel,
		content = contentLabel,
		outline = outline,
		colorKey = colorKey,
		scope = Scope.new(),
		thread = nil,
	}
	record.scope:Add(hit.Activated:Connect(function() self:dismiss(record) end))

	table.insert(self.live, record)
	while #self.live > self.limit do
		local oldest = table.remove(self.live, 1)
		if oldest then self:dismiss(oldest) end
	end

	record.thread = task.delay(duration or 4, function()
		self:dismiss(record)
	end)

	self.Pushed:Fire(record)
	return record
end

function Notifications:dismiss(record)
	if not record or not record.card then return end

	local card = record.card
	record.card = nil

	if record.thread then
		pcall(task.cancel, record.thread)
		record.thread = nil
	end

	record.scope:Clear()

	local index = table.find(self.live, record)
	if index then table.remove(self.live, index) end
	if card.Parent then card:Destroy() end
end

function Notifications:Clear()
	for _, record in ipairs(table.clone(self.live)) do self:dismiss(record) end
	table.clear(self.live)
end

function Notifications:Destroy()
	self:Clear()
	self.scope:Clear()
	self.Pushed:Clear()
	if self.container.Parent then self.container:Destroy() end
end

return Notifications
