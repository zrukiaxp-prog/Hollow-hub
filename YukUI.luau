--[[
================================================================================
	Yuk UI — biblioteca gráfica independiente, archivo único.
	v1.2.2 · refactor de YukUI.luau (v1.2.1-unified)
	Sin Rojo, sin módulos externos, sin NeverLose. Solo API oficial de Roblox.

	Capas:
		Core  — inicialización, contenedor, ciclo de vida, diagnósticos
		UI    — ventanas, controles, notificaciones
		Prefs — preferencias y serialización

	Contenedor:
		container = <ScreenGui>   usa ese ScreenGui tal cual (no lo destruye)
		parent    = <Instance>    crea un ScreenGui dentro de ese Instance
		ninguno                   usa PlayerGui

	Auto-test:  YukUI.SelfTest()
	Demo:       YukUI.RunDemo()
================================================================================
]]

local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")

local YukUI = {}
YukUI.Version = "1.2.2"
YukUI.DEBUG = false
YukUI.AUTO_DEMO = false

local function report(stage, message)
	local line = ("[YukUI] %s: %s"):format(stage, message)
	if YukUI.DEBUG then print(line) else warn(line) end
end

-- ============================================================================
-- CAPA BASE — Signal
-- ============================================================================

local Signal = {}
Signal.__index = Signal

function Signal.new()
	return setmetatable({ _handlers = {} }, Signal)
end

function Signal:Connect(fn)
	local entry = { fn = fn }
	table.insert(self._handlers, entry)
	return {
		Disconnect = function()
			local index = table.find(self._handlers, entry)
			if index then table.remove(self._handlers, index) end
		end,
	}
end

function Signal:Fire(...)
	for index = #self._handlers, 1, -1 do
		local entry = self._handlers[index]
		if entry then
			local ok, err = pcall(entry.fn, ...)
			if not ok then warn("[YukUI] handler: " .. tostring(err)) end
		end
	end
end

function Signal:Clear()
	table.clear(self._handlers)
end

-- ============================================================================
-- CAPA BASE — Scope
-- ============================================================================

local Scope = {}
Scope.__index = Scope

function Scope.new()
	return setmetatable({ _items = {} }, Scope)
end

function Scope:Add(item)
	if item then table.insert(self._items, item) end
	return item
end

function Scope:Clear()
	for index = #self._items, 1, -1 do
		local item = self._items[index]
		self._items[index] = nil
		pcall(function() item:Disconnect() end)
	end
	table.clear(self._items)
end

function Scope:Count()
	return #self._items
end

-- ============================================================================
-- CAPA BASE — Util
-- ============================================================================

local Util = {}

local ACTIVE_TWEENS = setmetatable({}, { __mode = "k" })

function Util.create(class, props, parent)
	local instance = Instance.new(class)
	for key, value in props do instance[key] = value end
	if parent then instance.Parent = parent end
	return instance
end

function Util.corner(instance, radius)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, radius)
	corner.Parent = instance
	return corner
end

function Util.stroke(instance, color, transparency)
	local stroke = Instance.new("UIStroke")
	stroke.Color = color
	stroke.Thickness = 1
	stroke.Transparency = transparency or 0.6
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = instance
	return stroke
end

function Util.padding(instance, left, right, top, bottom)
	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0, left or 0)
	padding.PaddingRight = UDim.new(0, right or 0)
	padding.PaddingTop = UDim.new(0, top or 0)
	padding.PaddingBottom = UDim.new(0, bottom or 0)
	padding.Parent = instance
	return padding
end

-- Un tween vivo por instancia: cancelar el anterior evita acumulación.
function Util.tween(instance, info, props)
	local previous = ACTIVE_TWEENS[instance]
	if previous then pcall(function() previous:Cancel() end) end
	local tween = TweenService:Create(instance, info, props)
	ACTIVE_TWEENS[instance] = tween
	tween:Play()
	return tween
end

function Util.clamp(value, low, high)
	if high < low then return low end
	return math.max(low, math.min(high, value))
end

function Util.snap(value, min, max, step)
	local grid = step > 0 and step or 1
	local snapped = min + math.floor((value - min) / grid + 0.5) * grid
	return Util.clamp(snapped, min, max)
end

function Util.isTouch()
	return UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
end

function Util.pickParent(override)
	if override then return override end
	local player = Players.LocalPlayer
	if not player then return nil end
	return player:FindFirstChildOfClass("PlayerGui")
end

local function playerGui()
	local player = Players.LocalPlayer
	return player and player:FindFirstChildOfClass("PlayerGui")
end

local function objectsAt(position)
	local gui = playerGui()
	if not gui then return nil end
	local ok, objects = pcall(function()
		return gui:GetGuiObjectsAtPosition(position.X, position.Y)
	end)
	if not ok then return nil end
	return objects
end

function Util.guiAt(position, ancestor)
	local objects = objectsAt(position)
	if not objects then return false end
	for _, object in ipairs(objects) do
		if ancestor then
			if object == ancestor or object:IsDescendantOf(ancestor) then return true end
		else
			return true
		end
	end
	return false
end

function Util.buttonAt(position)
	local objects = objectsAt(position)
	if not objects then return false end
	for _, object in ipairs(objects) do
		if object:IsA("GuiButton") then return true end
	end
	return false
end

function Util.drag(scope, target, handle, onStart, onDrag)
	local activeInput
	local origin
	local startPosition

	scope:Add(handle.InputBegan:Connect(function(input)
		local kind = input.UserInputType
		if kind ~= Enum.UserInputType.MouseButton1
			and kind ~= Enum.UserInputType.Touch then
			return
		end
		if Util.buttonAt(input.Position) then return end
		activeInput = input
		origin = input.Position
		startPosition = target.Position
		if onStart then onStart() end
	end))

	scope:Add(UserInputService.InputChanged:Connect(function(input)
		if not activeInput then return end
		local kind = input.UserInputType
		if kind == Enum.UserInputType.MouseMovement then
		elseif kind == Enum.UserInputType.Touch and input == activeInput then
		else
			return
		end
		local delta = input.Position - origin
		local candidate = UDim2.new(
			startPosition.X.Scale, startPosition.X.Offset + delta.X,
			startPosition.Y.Scale, startPosition.Y.Offset + delta.Y
		)
		target.Position = onDrag and onDrag(candidate) or candidate
	end))

	scope:Add(UserInputService.InputEnded:Connect(function(input)
		if input == activeInput then activeInput = nil end
	end))
end

function Util.resize(scope, target, handle, getMin, getMax, onApply)
	local activeInput
	local origin
	local startSize

	scope:Add(handle.InputBegan:Connect(function(input)
		local kind = input.UserInputType
		if kind ~= Enum.UserInputType.MouseButton1
			and kind ~= Enum.UserInputType.Touch then
			return
		end
		activeInput = input
		origin = input.Position
		startSize = target.AbsoluteSize
	end))

	scope:Add(UserInputService.InputChanged:Connect(function(input)
		if not activeInput then return end
		local kind = input.UserInputType
		if kind == Enum.UserInputType.MouseMovement then
		elseif kind == Enum.UserInputType.Touch and input == activeInput then
		else
			return
		end
		local minSize = getMin()
		local maxSize = getMax()
		local delta = input.Position - origin
		local width = Util.clamp(startSize.X + delta.X, minSize.X, maxSize.X)
		local height = Util.clamp(startSize.Y + delta.Y, minSize.Y, maxSize.Y)
		target.Size = UDim2.new(0, width, 0, height)
		if onApply then onApply(width, height) end
	end))

	scope:Add(UserInputService.InputEnded:Connect(function(input)
		if input == activeInput then activeInput = nil end
	end))
end

-- ============================================================================
-- CAPA BASE — Theme
-- ============================================================================

local Theme = {}
Theme.__index = Theme

local function themeTokens(overrides)
	local base = {
		bg = Color3.fromRGB(8, 9, 12),
		surface = Color3.fromRGB(16, 19, 24),
		surfaceAlt = Color3.fromRGB(22, 26, 33),
		stroke = Color3.fromRGB(42, 50, 62),
		accent = Color3.fromRGB(140, 220, 255),
		accentSoft = Color3.fromRGB(44, 92, 122),
		text = Color3.fromRGB(236, 243, 250),
		textMuted = Color3.fromRGB(124, 138, 156),
		ok = Color3.fromRGB(116, 226, 166),
		warn = Color3.fromRGB(246, 200, 116),
		danger = Color3.fromRGB(255, 118, 130),
		radius = 8,
		windowRadius = 14,
		transparency = 0.06,
		font = Enum.Font.GothamMedium,
		fontBold = Enum.Font.GothamBold,
	}
	for key, value in overrides do base[key] = value end
	return base
end

local PALETTES = {
	dark = themeTokens({}),
	midnight = themeTokens({
		bg = Color3.fromRGB(4, 6, 14),
		surface = Color3.fromRGB(11, 14, 26),
		surfaceAlt = Color3.fromRGB(17, 22, 38),
		accent = Color3.fromRGB(126, 176, 255),
	}),
	light = themeTokens({
		bg = Color3.fromRGB(244, 246, 249),
		surface = Color3.fromRGB(255, 255, 255),
		surfaceAlt = Color3.fromRGB(233, 237, 243),
		stroke = Color3.fromRGB(205, 212, 222),
		accent = Color3.fromRGB(28, 120, 176),
		accentSoft = Color3.fromRGB(178, 213, 235),
		text = Color3.fromRGB(20, 24, 30),
		textMuted = Color3.fromRGB(108, 118, 132),
		transparency = 0.02,
	}),
}
PALETTES.white = PALETTES.light

local THEME_ALIASES = { white = "light", night = "dark" }

function Theme.new(name)
	local instance = setmetatable({
		Changed = Signal.new(),
		Name = "dark",
		Tokens = PALETTES.dark,
	}, Theme)
	instance:Apply(name or "dark")
	return instance
end

function Theme:Apply(name)
	local key = THEME_ALIASES[name or ""] or name or "dark"
	local palette = PALETTES[key]
	if not palette then
		report("tema", "paleta desconocida '" .. tostring(name) .. "', se usa dark")
		palette = PALETTES.dark
		key = "dark"
	end
	self.Name = key
	self.Tokens = palette
	self.Changed:Fire(palette)
end

function Theme:Get(key)
	return self.Tokens[key]
end

function Theme:Destroy()
	self.Changed:Clear()
end

-- ============================================================================
-- CAPA BASE — Icons
-- ============================================================================

local Icons = {}

local function iconBox(parent, size, position)
	local frame = Instance.new("Frame")
	frame.Size = size
	frame.Position = position
	frame.BackgroundColor3 = Color3.fromRGB(160, 160, 160)
	frame.BorderSizePixel = 0
	frame.Parent = parent
	return frame
end

local ICON_DRAWERS = {}

ICON_DRAWERS.dashboard = function(parent)
	iconBox(parent, UDim2.new(0, 5, 0, 5), UDim2.new(0, 1, 0, 1))
	iconBox(parent, UDim2.new(0, 5, 0, 5), UDim2.new(0, 8, 0, 1))
	iconBox(parent, UDim2.new(0, 5, 0, 5), UDim2.new(0, 1, 0, 8))
	iconBox(parent, UDim2.new(0, 5, 0, 5), UDim2.new(0, 8, 0, 8))
end

ICON_DRAWERS.combat = function(parent)
	iconBox(parent, UDim2.new(0, 3, 0, 11), UDim2.new(0, 3, 0, 1))
	iconBox(parent, UDim2.new(0, 3, 0, 7), UDim2.new(0, 8, 0, 3))
end

ICON_DRAWERS.visual = function(parent)
	local ring = iconBox(parent, UDim2.new(0, 12, 0, 12), UDim2.new(0, 1, 0, 1))
	ring.BackgroundTransparency = 1
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(160, 160, 160)
	stroke.Thickness = 1.5
	stroke.Parent = ring
	iconBox(parent, UDim2.new(0, 4, 0, 4), UDim2.new(0, 5, 0, 5))
end

ICON_DRAWERS.settings = function(parent)
	iconBox(parent, UDim2.new(0, 12, 0, 2), UDim2.new(0, 1, 0, 3))
	iconBox(parent, UDim2.new(0, 12, 0, 2), UDim2.new(0, 1, 0, 9))
end

ICON_DRAWERS.misc = function(parent)
	iconBox(parent, UDim2.new(0, 3, 0, 6), UDim2.new(0, 2, 0, 6))
	iconBox(parent, UDim2.new(0, 3, 0, 10), UDim2.new(0, 6, 0, 2))
	iconBox(parent, UDim2.new(0, 3, 0, 4), UDim2.new(0, 10, 0, 8))
end

function Icons.draw(parent, kind, color)
	local holder = Instance.new("Frame")
	holder.Size = UDim2.new(0, 14, 0, 14)
	holder.BackgroundTransparency = 1
	holder.Parent = parent
	local drawer = ICON_DRAWERS[kind]
	if drawer then
		drawer(holder)
		if color then Icons.tint(holder, color) end
	end
	return holder
end

function Icons.tint(holder, color)
	for _, child in ipairs(holder:GetDescendants()) do
		if child:IsA("Frame") then child.BackgroundColor3 = color
		elseif child:IsA("UIStroke") then child.Color = color end
	end
end

-- ============================================================================
-- CAPA PREFS — preferencias
-- ============================================================================

local BRIDGE_NAME = "YukUIPrefsBridge"
local SAVE_DELAY = 2

local Prefs = {}
Prefs.__index = Prefs

local function encodeValue(value)
	local kind = typeof(value)

	if kind == "EnumItem" then
		return { __t = "Enum", enum = tostring(value.EnumType), name = value.Name }
	elseif kind == "Color3" then
		return { __t = "Color3", r = value.R, g = value.G, b = value.B }
	elseif kind == "Vector2" then
		return { __t = "Vector2", x = value.X, y = value.Y }
	elseif kind == "Vector3" then
		return { __t = "Vector3", x = value.X, y = value.Y, z = value.Z }
	elseif kind == "UDim" then
		return { __t = "UDim", s = value.Scale, o = value.Offset }
	elseif kind == "UDim2" then
		return {
			__t = "UDim2",
			xs = value.X.Scale, xo = value.X.Offset,
			ys = value.Y.Scale, yo = value.Y.Offset,
		}
	elseif kind == "CFrame" then
		return { __t = "CFrame", c = { value:GetComponents() } }
	end

	if kind == "table" then
		local out = {}
		for key, inner in value do out[key] = encodeValue(inner) end
		return out
	end

	return value
end

local function decodeValue(value)
	if typeof(value) ~= "table" then return value end

	local tag = value.__t
	if tag == "Enum" then
		local ok, item = pcall(function()
			return Enum[tostring(value.enum)][tostring(value.name)]
		end)
		if ok then return item end
		return nil
	elseif tag == "Color3" then
		return Color3.new(tonumber(value.r) or 0, tonumber(value.g) or 0, tonumber(value.b) or 0)
	elseif tag == "Vector2" then
		return Vector2.new(tonumber(value.x) or 0, tonumber(value.y) or 0)
	elseif tag == "Vector3" then
		return Vector3.new(tonumber(value.x) or 0, tonumber(value.y) or 0, tonumber(value.z) or 0)
	elseif tag == "UDim" then
		return UDim.new(tonumber(value.s) or 0, tonumber(value.o) or 0)
	elseif tag == "UDim2" then
		return UDim2.new(
			tonumber(value.xs) or 0, tonumber(value.xo) or 0,
			tonumber(value.ys) or 0, tonumber(value.yo) or 0
		)
	elseif tag == "CFrame" and typeof(value.c) == "table" then
		local components = {}
		for index, component in ipairs(value.c) do components[index] = tonumber(component) or 0 end
		local ok, frame = pcall(function() return CFrame.new(table.unpack(components)) end)
		if ok then return frame end
		return nil
	end

	local out = {}
	for key, inner in value do out[key] = decodeValue(inner) end
	return out
end

function Prefs.new(options)
	local opts = options or {}
	local instance = setmetatable({
		values = {},
		defaults = {},
		bindings = {},
		handleConnections = {},
		scope = Scope.new(),
		Changed = Signal.new(),
		storeName = opts.storeName or "YukUIPrefs_v1",
		backend = "memoria",
		remote = nil,
		bridge = nil,
		saveQueued = false,
		saveThread = nil,
		lastSave = nil,
		destroyed = false,
	}, Prefs)

	if opts.enabled == false then return instance end

	if RunService:IsServer() then
		local ok, store = pcall(function()
			return DataStoreService:GetDataStore(instance.storeName)
		end)
		if ok then
			instance.remote = store
			instance.backend = "datastore"
		end
	else
		local bridge = ReplicatedStorage:FindFirstChild(BRIDGE_NAME)
		if bridge and bridge:IsA("RemoteFunction") then
			instance.bridge = bridge
			instance.backend = "bridge"
		end
	end

	return instance
end

function Prefs:Set(key, value, origin)
	if key == nil then return end
	local same = self.values[key] == value
	self.values[key] = value

	local map = self.bindings[key]
	if map then
		for handle in pairs(map) do
			if handle ~= origin then
				pcall(handle.Set, handle, value, true)
			end
		end
	end

	if not same then self.Changed:Fire(key, value) end
	self:_scheduleSave()
end

function Prefs:Get(key, default)
	local value = self.values[key]
	if value == nil then return default end
	return value
end

function Prefs:Has(key)
	return self.values[key] ~= nil
end

function Prefs:Bind(handle, key, default)
	if default ~= nil then
		self.defaults[key] = default
		if self.values[key] == nil then self.values[key] = default end
	end

	self.bindings[key] = self.bindings[key] or {}
	self.bindings[key][handle] = true

	if self.values[key] ~= nil then
		handle:Set(self.values[key], true)
	end

	local connection = handle.Changed:Connect(function(value)
		self:Set(key, value, handle)
	end)
	self.scope:Add(connection)

	self.handleConnections[handle] = self.handleConnections[handle] or {}
	table.insert(self.handleConnections[handle], { key = key, connection = connection })

	return handle
end

function Prefs:Unbind(handle)
	local entries = self.handleConnections[handle]
	if not entries then return end

	for _, entry in ipairs(entries) do
		pcall(entry.connection.Disconnect, entry.connection)
		local map = self.bindings[entry.key]
		if map then
			map[handle] = nil
			if next(map) == nil then
				self.bindings[entry.key] = nil
				self.defaults[entry.key] = nil
			end
		end
	end

	self.handleConnections[handle] = nil
end

function Prefs:Export()
	local ok, encoded = pcall(function()
		return HttpService:JSONEncode(encodeValue(self.values))
	end)
	return ok and encoded or "{}"
end

function Prefs:Import(encoded)
	local ok, decoded = pcall(function()
		return HttpService:JSONDecode(encoded)
	end)
	if not ok or typeof(decoded) ~= "table" then return false end

	local restored = decodeValue(decoded)
	if typeof(restored) ~= "table" then return false end
	for key, value in restored do self:Set(key, value) end
	return true
end

function Prefs:Clear()
	local keys = {}
	for key in pairs(self.values) do table.insert(keys, key) end

	for _, key in ipairs(keys) do
		local default = self.defaults[key]
		self.values[key] = default
		local map = self.bindings[key]
		if map and default ~= nil then
			for handle in pairs(map) do
				pcall(handle.Set, handle, default, true)
			end
		end
	end

	self.Changed:Fire("*", nil)
	self:_scheduleSave()
end

function Prefs:_scheduleSave()
	if self.saveQueued or self.destroyed then return end
	self.saveQueued = true
	self.saveThread = task.delay(SAVE_DELAY, function()
		self.saveQueued = false
		self.saveThread = nil
		self:Save()
	end)
end

function Prefs:Save()
	local payload = self:Export()
	local ok, message

	if self.remote then
		local success, err = pcall(function()
			self.remote:SetAsync("preferences", payload)
		end)
		ok = success
		message = success and "datastore" or tostring(err)
	elseif self.bridge then
		local success, result = pcall(function()
			return self.bridge:InvokeServer("save", payload)
		end)
		ok = success and result ~= false
		if success then
			message = result and "bridge" or "rechazado por el servidor"
		else
			message = tostring(result)
		end
	else
		ok = true
		message = "memoria"
	end

	self.lastSave = { ok = ok, message = message, at = os.clock() }
	return ok, message
end

function Prefs:GetLastSave()
	return self.lastSave
end

function Prefs:GetBackend()
	return self.backend
end

function Prefs:Load()
	local payload

	if self.remote then
		local ok, data = pcall(function()
			return self.remote:GetAsync("preferences")
		end)
		if ok and type(data) == "string" then payload = data end
	elseif self.bridge then
		local ok, data = pcall(function()
			return self.bridge:InvokeServer("load")
		end)
		if ok and type(data) == "string" then payload = data end
	end

	if type(payload) ~= "string" then return false end
	return self:Import(payload)
end

function Prefs:Destroy()
	self.destroyed = true
	if self.saveThread then
		pcall(task.cancel, self.saveThread)
		self.saveThread = nil
	end
	table.clear(self.bindings)
	table.clear(self.defaults)
	table.clear(self.handleConnections)
	self.scope:Clear()
	self.Changed:Clear()
end

-- ============================================================================
-- CAPA UI — Notifications
-- ============================================================================

local Notifications = {}
Notifications.__index = Notifications

local NOTIFY_KINDS = {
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
		destroyed = false,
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
	if self.destroyed or not self.container.Parent then return nil end

	local tokens = self.ctx.theme.Tokens
	local colorKey = NOTIFY_KINDS[kind] or "accent"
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
	if self.destroyed then return end
	self.destroyed = true
	self:Clear()
	self.scope:Clear()
	self.Pushed:Clear()
	if self.container.Parent then self.container:Destroy() end
end

-- ============================================================================
-- CAPA UI — Controls
-- ============================================================================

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

-- ============================================================================
-- CAPA UI — Section
-- ============================================================================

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

-- ============================================================================
-- CAPA UI — Tab
-- ============================================================================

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

-- ============================================================================
-- CAPA UI — Window
-- ============================================================================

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
local MINIMIZE_INFO = TweenInfo.new(0.16, Enum.EasingStyle.Quart, Enum.EasingDirection.Out)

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

-- Normaliza escala a píxeles antes de acotar.
function Window:_clampPosition(position)
	local camera = Workspace.CurrentCamera
	local viewport = camera and camera.ViewportSize or Vector2.new(BASE_WIDTH, BASE_HEIGHT)
	local size = self.root.AbsoluteSize
	local width = math.max(size.X, 1)
	local height = math.max(size.Y, 1)

	local rawX = position.X.Scale * viewport.X + position.X.Offset
	local rawY = position.Y.Scale * viewport.Y + position.Y.Offset
	local x = Util.clamp(rawX, 0, math.max(0, viewport.X - width))
	local y = Util.clamp(rawY, 0, math.max(0, viewport.Y - height))
	return UDim2.new(0, x, 0, y)
end

function Window:_applyViewport()
	local maxWidth, maxHeight = self:_maxSize()
	local minWidth, minHeight = self:_minSize()
	local width = Util.clamp(self.width, minWidth, maxWidth)
	local height = Util.clamp(self.height, minHeight, maxHeight)

	self.root.Size = UDim2.new(0, width, 0, self.minimized and HEADER or height)
	self.root.Position = self:_clampPosition(self.root.Position)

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

function Window:SetMinimized(state, instant)
	state = state == true
	if self.minimized == state and not instant then return end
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
	local target = UDim2.new(0, width, 0, state and HEADER or height)

	if instant or self.lib.instantAnimations then
		self.root.Size = target
	else
		Util.tween(self.root, MINIMIZE_INFO, { Size = target })
	end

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

-- ============================================================================
-- CAPA CORE — contenedor, inicialización, ciclo de vida, diagnósticos
-- ============================================================================

local Core = {}

function Core.resolveContainer(options)
	if options.container then
		local container = options.container
		if typeof(container) ~= "Instance" then
			error("[YukUI] init: 'container' no es una Instance", 0)
		end
		if not container:IsA("ScreenGui") and not container:IsA("LayerCollector") then
			error("[YukUI] init: 'container' debe ser un ScreenGui", 0)
		end
		if container.Parent == nil then
			error("[YukUI] init: 'container' no está parentado", 0)
		end
		return container, false, "inyectado"
	end

	local parent = options.parent
	if parent then
		if typeof(parent) ~= "Instance" then
			error("[YukUI] init: 'parent' no es una Instance", 0)
		end
		if not parent:IsA("GuiObject") and not parent:IsA("PlayerGui") then
			error("[YukUI] init: 'parent' debe ser un GuiObject o PlayerGui", 0)
		end
	end

	local gui = Instance.new("ScreenGui")
	gui.Name = options.name or "YukUI"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = options.displayOrder or 900
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

	if parent then
		gui.Parent = parent
		return gui, true, "parent personalizado"
	end

	local playerGui = Util.pickParent()
	if not playerGui then
		gui:Destroy()
		error("[YukUI] init: sin LocalPlayer ni PlayerGui", 0)
	end

	gui.Parent = playerGui
	return gui, true, "PlayerGui"
end

function Core.init(options)
	local opts = options or {}

	local lib = setmetatable({
		scope = Scope.new(),
		windows = {},
		instantAnimations = opts.animations == false,
		diagnostics = {},
		destroyed = false,
	}, nil)

	lib.theme = Theme.new(opts.theme or "dark")

	-- fase de preferencias
	lib.preferences = Prefs.new(opts.preferences)

	-- fase de interfaz
	lib.gui, lib.ownsGui, lib.containerSource = Core.resolveContainer(opts)

	lib.overlay = Instance.new("Frame")
	lib.overlay.Name = "Overlay"
	lib.overlay.Size = UDim2.fromScale(1, 1)
	lib.overlay.BackgroundTransparency = 1
	lib.overlay.Parent = lib.gui

	lib.notifier = Notifications.new(lib, lib.gui, opts.maxNotifications)

	if opts.keybind then
		local key = opts.keybind
		lib.scope:Add(UserInputService.InputBegan:Connect(function(input, processed)
			if processed then return end
			if input.KeyCode == key then lib:ToggleVisible() end
		end))
	end

	task.spawn(function()
		local ok, err = pcall(lib.preferences.Load, lib.preferences)
		if not ok then report("prefs", "carga fallida: " .. tostring(err)) end
	end)

	return lib
end

function Core.diagnose(lib)
	local camera = Workspace.CurrentCamera
	local viewport = camera and camera.ViewportSize or Vector2.zero
	local gui = lib.gui

	return {
		version = YukUI.Version,
		container = gui and gui:GetFullName() or "(sin contenedor)",
		containerSource = lib.containerSource,
		ownsContainer = lib.ownsGui,
		theme = lib.theme.Name,
		viewport = ("%dx%d"):format(viewport.X, viewport.Y),
		windows = #lib.windows,
		preferences = lib.preferences:GetBackend(),
		player = Players.LocalPlayer and Players.LocalPlayer.Name or "(sin LocalPlayer)",
		studio = RunService:IsStudio(),
	}
end

function Core.shutdown(lib)
	if lib.destroyed then return end
	lib.destroyed = true

	for index = #lib.windows, 1, -1 do
		local window = lib.windows[index]
		if window then pcall(window.Destroy, window) end
	end
	table.clear(lib.windows)

	pcall(lib.notifier.Destroy, lib.notifier)
	pcall(lib.preferences.Destroy, lib.preferences)
	pcall(lib.theme.Destroy, lib.theme)
	lib.scope:Clear()

	if lib.ownsGui and lib.gui and lib.gui.Parent then
		lib.gui:Destroy()
	end
end

-- ============================================================================
-- API pública
-- ============================================================================

local API = {}
API.__index = API

function YukUI.new(options)
	local ok, result = pcall(Core.init, options)
	if not ok then
		report("init", tostring(result))
		return nil, tostring(result)
	end

	local lib = result
	setmetatable(lib, API)

	lib.diagnostics = Core.diagnose(lib)
	if YukUI.DEBUG then
		print(("[YukUI] init ok · contenedor %s · tema %s · prefs %s"):format(
			lib.containerSource, lib.theme.Name, lib.preferences:GetBackend()
		))
	end

	return lib
end

function API:Theme(name)
	self.theme:Apply(name)
	return self.theme
end

function API:Context(owner)
	return {
		theme = self.theme,
		overlay = self.overlay,
		scope = owner and owner.scope or self.scope,
		lib = self,
	}
end

function API:AddWindow(title, subtitle)
	if self.destroyed then return nil end

	local window = Window.new(self, self.gui, title, subtitle)
	table.insert(self.windows, window)

	local connection
	connection = window.Closed:Connect(function(closed)
		local index = table.find(self.windows, closed)
		if index then table.remove(self.windows, index) end
		if connection then connection.Disconnect() end
	end)

	return window
end

function API:Preferences()
	return self.preferences
end

function API:Notification()
	return self.notifier
end

function API:GetWindows()
	return table.clone(self.windows)
end

function API:GetDiagnostics()
	return Core.diagnose(self)
end

function API:SetVisible(state)
	for index = #self.windows, 1, -1 do
		local window = self.windows[index]
		if window then window:SetVisible(state) end
	end
end

function API:ToggleVisible()
	local anyVisible = false
	for _, window in ipairs(self.windows) do
		if window.visible then
			anyVisible = true
			break
		end
	end
	self:SetVisible(not anyVisible)
end

function API:Destroy()
	Core.shutdown(self)
end

-- ============================================================================
-- DEMOSTRACIÓN AUTÓNOMA
-- ============================================================================

function YukUI.RunDemo()
	-- Demostración autónoma de componentes para una experiencia propia en Roblox Studio.
	local lib = YukUI.new({ theme = "dark", keybind = Enum.KeyCode.RightShift, preferences = { enabled = false } })
	local prefs = lib:Preferences()
	local notifier = lib:Notification()
	local window = lib:AddWindow("Yuk UI", "Demostración independiente")
	local tab = window:AddTab("Controles", "dashboard")
	local controls = tab:AddSection("Componentes", "left")
	controls:AddLabel("Los controles solamente cambian preferencias de esta demostración.")
	prefs:Bind(controls:AddToggle("Mostrar ayuda", true, function(value) print("Ayuda:", value) end), "help", true)
	prefs:Bind(controls:AddSlider("Volumen", 0, 100, 50, function(value) print("Volumen:", value) end), "volume", 50)
	prefs:Bind(controls:AddDropdown("Tema", {"dark", "midnight", "light"}, "dark", function(value) lib:Theme(value) end), "theme", "dark")
	controls:AddKeybind("Tecla de ejemplo", Enum.KeyCode.F, function(key) print("Tecla:", key.Name) end)
	local layout = tab:AddSection("Ventana", "right")
	layout:AddTextInput("Perfil", "Nombre", "Invitado", function(value) print(value) end)
	layout:AddButton("Minimizar", function() window:SetMinimized(true) end)
	layout:AddButton("Tamaño compacto", function() window:SetSize(360, 300) end)
	layout:AddButton("Mostrar aviso", function() notifier:Notify("success", "Yuk UI", "Demostración de aviso", 3) end)
	layout:AddButton("Restablecer", function() prefs:Clear() end)
	layout:AddButton("Ejecutar pruebas", function()
	    local ok, result = pcall(YukUI.SelfTest)
	    notifier:Notify(ok and "info" or "error", "Pruebas", ok and "Consulta Output" or tostring(result))
	end)
	layout:AddButton("Cerrar", function() lib:Destroy() end, "danger")
	notifier:Notify("success", "Yuk UI", "v" .. YukUI.Version .. " cargada")
	return lib
end

-- ============================================================================
-- AUTO-TEST
-- ============================================================================

function YukUI.SelfTest()
	local passed, failed = 0, 0

	local function check(name, condition)
		if condition then
			passed += 1
			print(("[PASS] %s"):format(name))
		else
			failed += 1
			warn(("[FAIL] %s"):format(name))
		end
	end

	local lib = YukUI.new({ theme = "dark", preferences = { enabled = false } })
	check("init devuelve instancia", lib ~= nil)
	if not lib then
		print("RESULTADO: 0 pasadas, 1 fallida (init)")
		return 0, 1
	end

	local window = lib:AddWindow("Yuk Mod", "pruebas")
	local tab = window:AddTab("test", "misc")
	local section = tab:AddSection("controls", "left")

	check("diagnóstico tiene contenedor", type(lib:GetDiagnostics().container) == "string")
	check("diagnóstico expone backend", lib:GetDiagnostics().preferences == "memoria")

	check("buttonAt devuelve booleano", type(Util.buttonAt(Vector2.new(2, 2))) == "boolean")
	check("guiAt devuelve booleano", type(Util.guiAt(Vector2.new(2, 2))) == "boolean")

	window:SetTitle("Nuevo", "sub")
	check("SetTitle título", window.titleLabel.Text == "Nuevo")
	check("SetTitle subtítulo", window.subtitleLabel.Text == "sub")
	window:SetTitle("Solo título")
	check("SetTitle conserva subtítulo", window.subtitleLabel.Text == "sub")

	window:SetMinimized(true, true)
	check("minimizado", window.minimized == true and window.sidebar.Visible == false)
	window:SetMinimized(false, true)
	check("restaurado", window.minimized == false and window.sidebar.Visible == true)
	window:ToggleMinimized()
	check("alternar minimizado", window.minimized == true)
	window:ToggleMinimized()
	check("alternar restaurado", window.minimized == false)

	local camera = Workspace.CurrentCamera
	local viewport = camera and camera.ViewportSize or Vector2.new(1280, 720)
	local maxWidth, maxHeight = window:_maxSize()
	local minWidth, minHeight = window:_minSize()
	check("mínimo no supera máximo", minWidth <= maxWidth and minHeight <= maxHeight)

	window:SetSize(9999, 9999)
	RunService.Heartbeat:Wait()
	check("tamaño no excede viewport X", window.root.AbsoluteSize.X <= viewport.X + 1)
	check("tamaño no excede viewport Y", window.root.AbsoluteSize.Y <= viewport.Y + 1)

	window:SetSize(10, 10)
	RunService.Heartbeat:Wait()
	check("tamaño respeta mínimo", window.root.AbsoluteSize.X >= minWidth - 1)
	check("posición dentro de pantalla", window.root.AbsolutePosition.X >= -1)

	local cameraScopeBefore = window.cameraScope:Count()
	window:_bindCamera()
	check("cámara re-suscrita sin duplicar", window.cameraScope:Count() == cameraScopeBefore)

	local toggleEvents = 0
	local toggle = section:AddToggle("t", false, function() toggleEvents += 1 end)
	toggle:Set(true)
	check("toggle get", toggle:Get() == true)
	check("toggle callback", toggleEvents == 1)
	toggle:Set(true)
	check("toggle sin duplicado", toggleEvents == 1)
	toggle:Set(false, true)
	check("toggle silencioso", toggleEvents == 1 and toggle:Get() == false)

	local slider = section:AddSlider("s", 1, 100, 50)
	slider:Set(500)
	check("slider clamp alto", slider:Get() == 100)
	slider:Set(-20)
	check("slider clamp bajo", slider:Get() == 1)
	slider:Set(37.6)
	check("slider entero exacto", slider:Get() == 38)
	slider:Set(37.4)
	check("slider redondeo bajo", slider:Get() == 37)
	local low, high, step = slider:GetRange()
	check("slider rango y paso", low == 1 and high == 100 and step == 1)

	local speed = section:AddSlider("speed", 100, 5000, 250, nil, { step = 10 })
	speed:Set(9999)
	check("speed clamp alto", speed:Get() == 5000)
	speed:Set(0)
	check("speed suelo", speed:Get() == 100)
	speed:Set(1234)
	check("speed rejilla", speed:Get() == 1230)

	local changes = 0
	local dropdown = section:AddDropdown("d", { "a", "b" }, "a", function() changes += 1 end)
	dropdown:Set("b")
	check("dropdown set", dropdown:Get() == "b" and changes == 1)
	dropdown:Set("zzz")
	check("dropdown ignora inválido", dropdown:Get() == "b")
	dropdown:Refresh({ "a", "b", "c" }, true)
	check("dropdown refresh conserva", dropdown:Get() == "b")
	dropdown:Refresh({ "x" }, false)
	check("dropdown refresh resetea", dropdown:Get() == "x")

	local scopeBefore = dropdown._scope:Count()
	dropdown:open()
	check("dropdown abierto sin conexiones nuevas", dropdown._scope:Count() == scopeBefore)
	dropdown:close()
	dropdown:open()
	dropdown:close()
	check("dropdown sin fugas", dropdown._scope:Count() == scopeBefore)

	local text = section:AddTextInput("f", "ph", "hola")
	check("textinput get", text:Get() == "hola")
	text:Set("mundo", true)
	check("textinput set", text:Get() == "mundo")

	local key = section:AddKeybind("k", Enum.KeyCode.E)
	check("keybind get", key:Get() == Enum.KeyCode.E)
	key:Set(Enum.KeyCode.Q, true)
	check("keybind set", key:Get() == Enum.KeyCode.Q)

	local label = section:AddLabel("etiqueta")
	label:Set("otra")
	check("label set", label:Get() == "otra")

	local hits = 0
	local connection = toggle.Changed:Connect(function() hits += 1 end)
	toggle:Set(true)
	check("signal dispara", hits == 1)
	connection:Disconnect()
	toggle:Set(false)
	check("signal desconectada", hits == 1)

	local prefs = lib:Preferences()
	prefs:Bind(toggle, "pref_toggle", false)
	toggle:Set(true)
	check("pref recibe del control", prefs:Get("pref_toggle") == true)
	prefs:Set("pref_toggle", false)
	check("pref escribe en el control", toggle:Get() == false)

	prefs:Clear()
	check("clear restablece el control", toggle:Get() == false)

	prefs:Unbind(toggle)
	check("unbind borra el mapa", prefs.bindings.pref_toggle == nil)
	check("unbind borra el defecto", prefs.defaults.pref_toggle == nil)
	prefs:Set("pref_toggle", true)
	check("unbind corta la propagación", toggle:Get() == false)

	prefs:Set("pref_key", Enum.KeyCode.Q)
	prefs:Set("pref_color", Color3.fromRGB(10, 20, 30))
	prefs:Set("pref_vec", Vector3.new(1, 2, 3))
	local encoded = prefs:Export()
	check("export produce texto", type(encoded) == "string" and #encoded > 2)
	prefs:Clear()
	check("import restaura", prefs:Import(encoded) == true)
	check("import restauró Enum", prefs:Get("pref_key") == Enum.KeyCode.Q)
	check("import restauró Color3", typeof(prefs:Get("pref_color")) == "Color3")
	local vector = prefs:Get("pref_vec")
	check("import restauró Vector3", typeof(vector) == "Vector3" and vector.Z == 3)

	local okSave, messageSave = prefs:Save()
	check("save confirma en memoria", okSave == true and messageSave == "memoria")

	local beforeAccent = window.titleLabel.TextColor3
	lib:Theme("light")
	check("tema aplicado", lib.theme.Name == "light")
	check("título repintado", window.titleLabel.TextColor3 ~= beforeAccent)
	check("toggle repintado", toggle._root.BackgroundColor3 == lib.theme.Tokens.surfaceAlt)
	lib:Theme("white")
	check("alias de tema", lib.theme.Name == "light")
	lib:Theme("desconocido")
	check("tema por defecto", lib.theme.Name == "dark")

	local notifier = lib:Notification()
	local record = notifier:Notify("info", "t", "c", 5)
	check("notificación creada", #notifier.live == 1)
	notifier:dismiss(record)
	check("notificación liberada", #notifier.live == 0 and record.scope:Count() == 0 and record.thread == nil)

	local before = #lib:GetWindows()
	window:Destroy()
	check("ventana fuera del registro", #lib:GetWindows() == before - 1)
	check("controles liberados", #section:GetControls() == 0)

	lib:Destroy()
	check("gui destruida", lib.gui.Parent == nil)
	lib:Destroy()
	check("destroy idempotente", lib.destroyed == true)

	check("init rechaza contenedor inválido", YukUI.new({ container = 5 }) == nil)

	print(("RESULTADO: %d pasadas, %d fallidas"):format(passed, failed))
	if failed == 0 then
		print("TODAS LAS PRUEBAS DE COMPONENTES PASARON")
	end

	return passed, failed
end

-- ============================================================================
-- ARRANQUE
-- ============================================================================

if YukUI.AUTO_DEMO then
	task.defer(function()
		local ok, err = pcall(YukUI.RunDemo)
		if not ok then warn("[YukUI] demo: " .. tostring(err)) end
	end)
end

return YukUI
