--[[
	Yuk UI — biblioteca gráfica independiente.
	Documentación: docs/YukUI.md
]]

local UserInputService = game:GetService("UserInputService")

local Theme = require(script.Theme)
local Notifications = require(script.Notifications)
local Preferences = require(script.Preferences)
local Window = require(script.Window)
local Scope = require(script.Scope)
local Util = require(script.Util)

local YukUI = {}
YukUI.Version = "1.2.1"
YukUI.__index = YukUI

local API = {}
API.__index = API

function YukUI.new(options)
	local opts = options or {}
	local instance = setmetatable({
		scope = Scope.new(),
		windows = {},
	}, API)

	instance.theme = Theme.new(opts.theme or "dark")
	instance.preferences = Preferences.new(opts.preferences)

	instance.gui = Instance.new("ScreenGui")
	instance.gui.Name = opts.name or "YukUI"
	instance.gui.ResetOnSpawn = false
	instance.gui.IgnoreGuiInset = true
	instance.gui.DisplayOrder = opts.displayOrder or 900
	instance.gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	instance.gui.Parent = Util.pickParent(opts.parent)

	instance.overlay = Instance.new("Frame")
	instance.overlay.Name = "Overlay"
	instance.overlay.Size = UDim2.fromScale(1, 1)
	instance.overlay.BackgroundTransparency = 1
	instance.overlay.Parent = instance.gui

	instance.notifier = Notifications.new(instance, instance.gui, opts.maxNotifications)

	if opts.keybind then
		local key = opts.keybind
		instance.scope:Add(UserInputService.InputBegan:Connect(function(input, processed)
			if processed then return end
			if input.KeyCode == key then instance:ToggleVisible() end
		end))
	end

	task.spawn(function()
		instance.preferences:Load()
	end)

	return instance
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
	for index = #self.windows, 1, -1 do
		local window = self.windows[index]
		if window then pcall(window.Destroy, window) end
	end
	table.clear(self.windows)
	self.notifier:Destroy()
	self.preferences:Destroy()
	self.theme:Destroy()
	self.scope:Clear()
	if self.gui then self.gui:Destroy() end
end

return YukUI
