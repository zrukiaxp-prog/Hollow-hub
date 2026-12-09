--[[
	Preferencias independientes, con enlace bidireccional real y serialización de tipos.
	Contexto servidor: DataStore directo. Contexto cliente con puente: RemoteFunction.
	Sin ninguno de los dos: memoria temporal, con resultado de guardado explícito.
]]

local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")

local Signal = require(script.Parent.Signal)
local Scope = require(script.Parent.Scope)

local BRIDGE_NAME = "YukUIPrefsBridge"
local SAVE_DELAY = 2

local Preferences = {}
Preferences.__index = Preferences

-- ---------- serialización de tipos ----------

local function encode(value)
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
		local components = { value:GetComponents() }
		return { __t = "CFrame", c = components }
	end

	if kind == "table" then
		local out = {}
		for key, inner in value do out[key] = encode(inner) end
		return out
	end

	return value
end

local function decode(value)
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
	for key, inner in value do out[key] = decode(inner) end
	return out
end

-- ---------- ciclo de vida ----------

function Preferences.new(options)
	local opts = options or {}
	local instance = setmetatable({
		values = {},
		defaults = {},
		bindings = {},
		handleConnections = {},
		scope = Scope.new(),
		Changed = Signal.new(),
		storeName = opts.storeName or "YukUIPrefs_v1",
		remote = nil,
		bridge = nil,
		saveQueued = false,
		saveThread = nil,
		lastSave = nil,
		destroyed = false,
	}, Preferences)

	if opts.enabled == false then return instance end

	if RunService:IsServer() then
		local ok, store = pcall(function()
			return DataStoreService:GetDataStore(instance.storeName)
		end)
		if ok then instance.remote = store end
	else
		local bridge = ReplicatedStorage:FindFirstChild(BRIDGE_NAME)
		if bridge and bridge:IsA("RemoteFunction") then instance.bridge = bridge end
	end

	return instance
end

function Preferences:Set(key, value, origin)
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

function Preferences:Get(key, default)
	local value = self.values[key]
	if value == nil then return default end
	return value
end

function Preferences:Has(key)
	return self.values[key] ~= nil
end

function Preferences:Bind(handle, key, default)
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

function Preferences:Unbind(handle)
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

function Preferences:Export()
	local ok, encoded = pcall(function()
		return HttpService:JSONEncode(encode(self.values))
	end)
	return ok and encoded or "{}"
end

function Preferences:Import(encoded)
	local ok, decoded = pcall(function()
		return HttpService:JSONDecode(encoded)
	end)
	if not ok or typeof(decoded) ~= "table" then return false end

	local restored = decode(decoded)
	if typeof(restored) ~= "table" then return false end
	for key, value in restored do self:Set(key, value) end
	return true
end

-- Restablece los valores por defecto en los controles enlazados y vacía el resto.
function Preferences:Clear()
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

	self:Changed:Fire("*", nil)
	self:_scheduleSave()
end

function Preferences:_scheduleSave()
	if self.saveQueued or self.destroyed then return end
	self.saveQueued = true
	self.saveThread = task.delay(SAVE_DELAY, function()
		self.saveQueued = false
		self.saveThread = nil
		self:Save()
	end)
end

-- Devuelve ok, mensaje. Nunca miente: sin backend el mensaje es "memoria".
function Preferences:Save()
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

function Preferences:GetLastSave()
	return self.lastSave
end

function Preferences:Load()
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

function Preferences:Destroy()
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

return Preferences
