local UI = (function()
-- HollowUI.luau
-- Standalone UI ModuleScript for authorized Roblox experiences:
-- Theme, AddWindow, AddTab, AddSection, AddToggle, AddSlider, AddDropdown,
-- AddKeybind, AddButton, AddLabel y Notification.

local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Players = game:GetService("Players")

local THEMES = {
	Crimson = {
		Window = Color3.fromRGB(12, 8, 10), Sidebar = Color3.fromRGB(18, 10, 13),
		Panel = Color3.fromRGB(28, 18, 22), Input = Color3.fromRGB(22, 15, 18),
		Accent = Color3.fromRGB(220, 20, 45), AccentSoft = Color3.fromRGB(95, 16, 30),
		Text = Color3.fromRGB(255, 240, 243), SubText = Color3.fromRGB(175, 150, 158),
		Stroke = Color3.fromRGB(110, 30, 44),
	},
	Obsidian = {
		Window = Color3.fromRGB(8, 8, 10), Sidebar = Color3.fromRGB(13, 13, 17),
		Panel = Color3.fromRGB(22, 22, 28), Input = Color3.fromRGB(17, 17, 22),
		Accent = Color3.fromRGB(170, 35, 55), AccentSoft = Color3.fromRGB(62, 18, 28),
		Text = Color3.fromRGB(240, 240, 245), SubText = Color3.fromRGB(155, 155, 170),
		Stroke = Color3.fromRGB(70, 70, 85),
	},
	Frost = {
		Window = Color3.fromRGB(9, 13, 18), Sidebar = Color3.fromRGB(13, 20, 28),
		Panel = Color3.fromRGB(22, 34, 45), Input = Color3.fromRGB(17, 27, 37),
		Accent = Color3.fromRGB(70, 180, 235), AccentSoft = Color3.fromRGB(25, 75, 105),
		Text = Color3.fromRGB(238, 249, 255), SubText = Color3.fromRGB(155, 188, 210),
		Stroke = Color3.fromRGB(55, 105, 135),
	},
	Void = {
		Window = Color3.fromRGB(5, 5, 9), Sidebar = Color3.fromRGB(8, 7, 14),
		Panel = Color3.fromRGB(16, 14, 25), Input = Color3.fromRGB(11, 10, 19),
		Accent = Color3.fromRGB(135, 70, 255), AccentSoft = Color3.fromRGB(55, 30, 100),
		Text = Color3.fromRGB(243, 240, 255), SubText = Color3.fromRGB(165, 155, 195),
		Stroke = Color3.fromRGB(75, 55, 125),
	},
	Rukia = {
		Window = Color3.fromRGB(14, 7, 11), Sidebar = Color3.fromRGB(24, 10, 18),
		Panel = Color3.fromRGB(38, 18, 29), Input = Color3.fromRGB(27, 13, 21),
		Accent = Color3.fromRGB(255, 45, 95), AccentSoft = Color3.fromRGB(125, 25, 55),
		Text = Color3.fromRGB(255, 245, 248), SubText = Color3.fromRGB(210, 170, 185),
		Stroke = Color3.fromRGB(145, 45, 80),
	},
}

local THEME_ORDER = { "Crimson", "Obsidian", "Frost", "Void", "Rukia" }
local themeByLower = {}
for _, themeName in ipairs(THEME_ORDER) do
	themeByLower[string.lower(themeName)] = themeName
end
-- Alternative theme names accepted by Theme().
local LEGACY_THEMES = {
	white = "Crimson", light = "Crimson", branco = "Crimson",
	original = "Crimson", dark = "Obsidian", nightly = "Void",
}

local SPRITES = {
	ads = { 205, 565 }, list = { 485, 205 }, folder = { 805, 45 },
	earth = { 604, 324 }, locked = { 524, 644 }, home = { 964, 205 },
}

local HollowUI = {
	Version = "1.0.6",
	_Version = "1.0.6",
	ThemeNames = THEME_ORDER,
	Themes = THEMES,
	CurrentTheme = "Crimson",
	ToggleKey = Enum.KeyCode.RightControl,
	RukiaImage = "",
	_captureInfo = nil,
	_destroyed = false,
	_connections = {},
	controls = {},
	sections = {},
	tabs = {},
	_themeRegistry = {},
	_rukiaImages = {},
}

local gui = nil
local main = nil
local sidebar = nil
local bodyFrame = nil
local notifyHolder = nil
local windowObj = nil
local currentTab = nil
local minimized = false
local savedSize = nil
local searchText = ""
local notifyCount = 0
local restoreButton = nil
local cleanupTasks = {}

local function addConnection(signal, callback)
	if not signal or not signal.Connect then
		return nil
	end
	local connection = signal:Connect(callback)
	HollowUI._connections[#HollowUI._connections + 1] = connection
	return connection
end

local function guardedCallback(name, callback)
	if type(callback) ~= "function" then return nil end
	local busy = false
	return function(...)
		if busy or HollowUI._destroyed then return end
		busy = true
		local ok, err = pcall(callback, ...)
		busy = false
		if not ok then warn("[HollowUI] " .. tostring(name) .. ": " .. tostring(err)) end
	end
end

local function setVisible(value)
	if main then main.Visible = value == true end
	if restoreButton then restoreButton.Visible = value ~= true end
end

local function make(className, props, parent)
	local object = Instance.new(className)
	local finalParent = parent
	if props then
		for key, value in pairs(props) do
			if key ~= "Parent" then
				object[key] = value
			end
		end
		if not finalParent then
			finalParent = props.Parent
		end
	end
	if finalParent then
		object.Parent = finalParent
	end
	return object
end

local function tween(object, duration, goal)
	local created = TweenService:Create(
		object,
		TweenInfo.new(duration, Enum.EasingStyle.Quint, Enum.EasingDirection.Out),
		goal
	)
	created:Play()
	task.delay(duration + 0.05, function()
		pcall(function()
			created:Destroy()
		end)
	end)
	return created
end

local function applyThemeEntry(entry)
	local object = entry.Object
	if object and object.Parent then
		local color = THEMES[HollowUI.CurrentTheme][entry.Role]
		if color then
			pcall(function()
				object[entry.Property] = color
			end)
		end
	end
end

local function pruneThemeRegistry()
	for i = #HollowUI._themeRegistry, 1, -1 do
		local entry = HollowUI._themeRegistry[i]
		if not entry.Object or not entry.Object.Parent then
			table.remove(HollowUI._themeRegistry, i)
		end
	end
end

local function mark(object, role, property)
	if not object then
		return nil
	end
	local entry = { Object = object, Role = role, Property = property }
	HollowUI._themeRegistry[#HollowUI._themeRegistry + 1] = entry
	applyThemeEntry(entry)
	return entry
end

local function applyTheme()
	pruneThemeRegistry()
	for _, entry in ipairs(HollowUI._themeRegistry) do
		applyThemeEntry(entry)
	end
end

local function setIcon(image, icon)
	if type(icon) ~= "string" or icon == "" then
		image.Visible = false
		return
	end
	image.Visible = true
	if string.find(icon, "^rbxassetid://") then
		image.Image = icon
		image.ImageRectOffset = Vector2.zero
		image.ImageRectSize = Vector2.zero
		return
	end
	local key = string.lower(icon)
	local rect = SPRITES[key]
	if rect then
		image.Image = "rbxassetid://3926305904"
		image.ImageRectOffset = Vector2.new(rect[1], rect[2])
		image.ImageRectSize = Vector2.new(35, 35)
	elseif key == "mouse" then
		image.Image = "rbxassetid://3515393063"
		image.ImageRectOffset = Vector2.zero
		image.ImageRectSize = Vector2.zero
	elseif key == "user" then
		image.Image = "rbxassetid://10494577250"
		image.ImageRectOffset = Vector2.zero
		image.ImageRectSize = Vector2.zero
	else
		image.Image = icon
		image.ImageRectOffset = Vector2.zero
		image.ImageRectSize = Vector2.zero
	end
end

HollowUI.Theme = function(a, b)
	local name = a
	if type(a) == "table" then
		name = b
	end
	if type(name) ~= "string" then
		return false
	end
	local key = string.lower(name)
	local canonical = themeByLower[key] or LEGACY_THEMES[key]
	if not canonical then
		warn("[Hollow Hub] Unknown theme: " .. tostring(name))
		return false
	end
	HollowUI.CurrentTheme = canonical
	applyTheme()
	return true
end
HollowUI.SetTheme = HollowUI.Theme

HollowUI.SetRukiaImage = function(a, b)
	local id = a
	if type(a) == "table" then
		id = b
	end
	HollowUI.RukiaImage = type(id) == "string" and id or ""
	for _, image in ipairs(HollowUI._rukiaImages) do
		if image.Parent then
			image.Image = HollowUI.RukiaImage
			image.Visible = HollowUI.RukiaImage ~= ""
		end
	end
	return HollowUI.RukiaImage
end

HollowUI.SetToggleKey = function(a, b)
	local key = a
	if type(a) == "table" then
		key = b
	end
	if typeof(key) == "EnumItem" then
		HollowUI.ToggleKey = key
		return true
	end
	return false
end

local function notifyImpl(kind, title, content, duration)
	if not notifyHolder or not notifyHolder.Parent then
		return
	end
	pruneThemeRegistry()
	duration = tonumber(duration) or 3
	if duration <= 0 then
		duration = 3
	end
	notifyCount = notifyCount + 1

	local frame = make("Frame", {
		Name = "Notification",
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		LayoutOrder = notifyCount,
		ZIndex = 20,
		Parent = notifyHolder,
	})
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 7)
	corner.Parent = frame
	mark(frame, "Panel", "BackgroundColor3")

	local strip = make("Frame", {
		Name = "Strip",
		Size = UDim2.new(0, 4, 1, 0),
		BorderSizePixel = 0,
		ZIndex = 21,
		Parent = frame,
	})
	local kindKey = string.lower(tostring(kind or "info"))
	if kindKey == "error" then
		strip.BackgroundColor3 = Color3.fromRGB(255, 60, 60)
	elseif kindKey == "success" then
		strip.BackgroundColor3 = Color3.fromRGB(80, 205, 125)
	elseif kindKey == "warning" or kindKey == "warn" then
		strip.BackgroundColor3 = Color3.fromRGB(255, 185, 60)
	else
		mark(strip, "Accent", "BackgroundColor3")
	end
	local stripCorner = Instance.new("UICorner")
	stripCorner.CornerRadius = UDim.new(0, 2)
	stripCorner.Parent = strip

	local padding = make("UIPadding", { Parent = frame })
	padding.PaddingTop = UDim.new(0, 8)
	padding.PaddingBottom = UDim.new(0, 8)
	padding.PaddingLeft = UDim.new(0, 12)
	padding.PaddingRight = UDim.new(0, 10)
	local layout = Instance.new("UIListLayout")
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, 2)
	layout.Parent = frame

	local titleLabel = make("TextLabel", {
		Name = "Title",
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		FontFace = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.SemiBold),
		Text = tostring(title or "Hollow Hub"),
		TextSize = 13,
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTransparency = 1,
		ZIndex = 21,
		Parent = frame,
	})
	mark(titleLabel, "Text", "TextColor3")
	local contentLabel = make("TextLabel", {
		Name = "Content",
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		FontFace = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.Regular),
		Text = tostring(content or ""),
		TextSize = 12,
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTransparency = 1,
		ZIndex = 21,
		Parent = frame,
	})
	mark(contentLabel, "SubText", "TextColor3")

	tween(frame, 0.25, { BackgroundTransparency = 0 })
	tween(titleLabel, 0.25, { TextTransparency = 0 })
	tween(contentLabel, 0.25, { TextTransparency = 0 })
	task.delay(duration, function()
		if frame.Parent then
			frame:Destroy()
		end
	end)
end


HollowUI.Notify = function(a, b, c, d)
	if type(a) == "table" then
		notifyImpl("info", b, c, d)
	else
		notifyImpl("info", a, b, c)
	end
end

function HollowUI.Notification()
	local notificationObject = {}
	function notificationObject:Notify(kind, title, content, duration)
		local actualKind = kind
		local actualTitle = title
		local actualContent = content
		local actualDuration = duration
		if type(kind) == "string" and title ~= nil and (content == nil or type(content) == "number") and duration == nil then
			actualKind = "info"
			actualTitle = kind
			actualContent = title
			actualDuration = content
		end
		notifyImpl(actualKind, actualTitle, actualContent, actualDuration)
	end
	return notificationObject
end

HollowUI.Destroy = function()
	if HollowUI._destroyed then
		return
	end
	HollowUI._destroyed = true
	local captureInfo = HollowUI._captureInfo
	if captureInfo and captureInfo.cancel then captureInfo.cancel() end
	HollowUI._captureInfo = nil
	for _, cleanup in ipairs(cleanupTasks) do cleanup() end
	table.clear(cleanupTasks)
	for _, connection in ipairs(HollowUI._connections) do
		pcall(function()
			connection:Disconnect()
		end)
	end
	table.clear(HollowUI._connections)
	table.clear(HollowUI.controls)
	table.clear(HollowUI.sections)
	table.clear(HollowUI.tabs)
	table.clear(HollowUI._themeRegistry)
	table.clear(HollowUI._rukiaImages)
	if gui then
		gui:Destroy()
	end
	gui = nil
	restoreButton = nil
	main = nil
	sidebar = nil
	bodyFrame = nil
	notifyHolder = nil
	windowObj = nil
	currentTab = nil
	minimized = false
	savedSize = nil
	searchText = ""
	notifyCount = 0
end

local function getViewportSize()
	local camera = workspace.CurrentCamera
	if camera then
		return camera.ViewportSize
	end
	return Vector2.new(800, 600)
end

local function activateTab(tabEntry)
	if not tabEntry then
		return
	end
	currentTab = tabEntry
	for _, entry in ipairs(HollowUI.tabs) do
		local active = entry == tabEntry
		if entry.Frame then
			entry.Frame.Visible = active
		end
		if entry.ButtonEntry then
			entry.ButtonEntry.Role = active and "Accent" or "Panel"
			applyThemeEntry(entry.ButtonEntry)
		end
	end
end

local function applySearch(text)
	searchText = string.lower(tostring(text or ""))
	local firstTab = nil
	for _, control in ipairs(HollowUI.controls) do
		local matches = control.Enabled and (searchText == ""
			or string.find(string.lower(control.Name), searchText, 1, true) ~= nil)
		if control.Holder then
			control.Holder.Visible = matches
		end
		if matches and searchText ~= "" and not firstTab then
			firstTab = control.Tab
		end
	end
	for i = #HollowUI.sections, 1, -1 do
		local sectionEntry = HollowUI.sections[i]
		local visible = #sectionEntry.Controls == 0 and #sectionEntry.Children == 0
		if not visible then
			for _, control in ipairs(sectionEntry.Controls) do
				if control.Holder and control.Holder.Visible then
					visible = true
					break
				end
			end
		end
		if not visible then
			for _, child in ipairs(sectionEntry.Children) do
				if child.Frame.Visible then visible = true; break end
			end
		end
		if sectionEntry.Frame then
			sectionEntry.Frame.Visible = visible
		end
	end
	if firstTab and firstTab ~= currentTab then
		activateTab(firstTab)
	end
end

local function setControlStatus(holder, value)
	for _, control in ipairs(HollowUI.controls) do
		if control.Holder == holder then control.Enabled = value == true; break end
	end
	applySearch(searchText)
end

local function registerControl(sectionEntry, tabEntry, name, holder)
	local visible = searchText == ""
		or string.find(string.lower(tostring(name)), searchText, 1, true) ~= nil
	holder.Visible = visible
	local control = { Name = tostring(name), Holder = holder, Tab = tabEntry, Section = sectionEntry, Enabled = true }
	HollowUI.controls[#HollowUI.controls + 1] = control
	sectionEntry.Controls[#sectionEntry.Controls + 1] = control
	return control
end

function HollowUI:AddWindow(title, subtitle, customSize)
	if windowObj then
		return windowObj
	end
	if typeof(subtitle) == "UDim2" and customSize == nil then
		customSize, subtitle = subtitle, ""
	end

	HollowUI._destroyed = false
	local localPlayer = assert(Players.LocalPlayer, "HollowUI must be used on the client")

	local viewport = getViewportSize()
	local compact = viewport.X < 620
	local sidebarWidth = compact and 86 or 150
	local targetSize = nil
	if typeof(customSize) == "UDim2" then
		targetSize = customSize
	else
		targetSize = UDim2.new(
			0,
			math.min(compact and 680 or 720, math.max(300, viewport.X - 20)),
			0,
			math.min(460, math.max(280, viewport.Y - 20))
		)
	end
	local startSize = targetSize
	if targetSize.X.Offset > 40 and targetSize.Y.Offset > 40 then
		startSize = UDim2.new(
			targetSize.X.Scale, targetSize.X.Offset * 0.92,
			targetSize.Y.Scale, targetSize.Y.Offset * 0.92
		)
	end

	gui = make("ScreenGui", {
		Name = "HollowHub",
		ResetOnSpawn = false,
		IgnoreGuiInset = true,
		DisplayOrder = 999,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		Parent = localPlayer:WaitForChild("PlayerGui"),
	})

	main = make("Frame", {
		Name = "Main",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0.5, 0),
		Size = startSize,
		BorderSizePixel = 0,
		ClipsDescendants = true,
		Parent = gui,
	})
	mark(main, "Window", "BackgroundColor3")
	local mainCorner = Instance.new("UICorner")
	mainCorner.CornerRadius = UDim.new(0, 10)
	mainCorner.Parent = main
	local mainStroke = make("UIStroke", { Thickness = 1.5, Parent = main })
	mark(mainStroke, "Accent", "Color")
	if startSize ~= targetSize then
		tween(main, 0.35, { Size = targetSize })
	end

	local header = make("Frame", {
		Name = "Header",
		Size = UDim2.new(1, 0, 0, 44),
		BorderSizePixel = 0,
		Parent = main,
	})
	mark(header, "Panel", "BackgroundColor3")
	local headerCorner = Instance.new("UICorner")
	headerCorner.CornerRadius = UDim.new(0, 10)
	headerCorner.Parent = header
	local headerCover = make("Frame", {
		Name = "HeaderCover",
		Position = UDim2.new(0, 0, 1, -10),
		Size = UDim2.new(1, 0, 0, 10),
		BorderSizePixel = 0,
		Parent = header,
	})
	mark(headerCover, "Panel", "BackgroundColor3")

	local titleLabel = make("TextLabel", {
		Name = "Title",
		Position = UDim2.new(0, 12, 0, 4),
		Size = UDim2.new(1, -110, 0, 19),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		FontFace = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.SemiBold),
		Text = tostring(title or "Hollow Hub"),
		TextSize = 16,
		TextXAlignment = Enum.TextXAlignment.Left,
		Parent = header,
	})
	mark(titleLabel, "Text", "TextColor3")
	local subtitleLabel = make("TextLabel", {
		Name = "Subtitle",
		Position = UDim2.new(0, 12, 0, 23),
		Size = UDim2.new(1, -110, 0, 15),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		FontFace = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.Regular),
		Text = tostring(subtitle or ""),
		TextSize = 11,
		TextXAlignment = Enum.TextXAlignment.Left,
		Parent = header,
	})
	mark(subtitleLabel, "SubText", "TextColor3")

	local minimizeButton = make("TextButton", {
		Name = "Minimize",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -48, 0.5, 0),
		Size = UDim2.new(0, 32, 0, 26),
		AutoButtonColor = false,
		BorderSizePixel = 0,
		FontFace = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.SemiBold),
		Text = "-",
		TextSize = 16,
		ZIndex = 5,
		Parent = header,
	})
	mark(minimizeButton, "AccentSoft", "BackgroundColor3")
	mark(minimizeButton, "Text", "TextColor3")
	local minimizeCorner = Instance.new("UICorner")
	minimizeCorner.CornerRadius = UDim.new(0, 6)
	minimizeCorner.Parent = minimizeButton

	local hideButton = make("TextButton", {
		Name = "Hide",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -10, 0.5, 0),
		Size = UDim2.new(0, 32, 0, 26),
		AutoButtonColor = false,
		BorderSizePixel = 0,
		FontFace = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.SemiBold),
		Text = "x",
		TextSize = 14,
		ZIndex = 5,
		Parent = header,
	})
	mark(hideButton, "AccentSoft", "BackgroundColor3")
	mark(hideButton, "Text", "TextColor3")
	local hideCorner = Instance.new("UICorner")
	hideCorner.CornerRadius = UDim.new(0, 6)
	hideCorner.Parent = hideButton

	sidebar = make("Frame", {
		Name = "Sidebar",
		Position = UDim2.new(0, 0, 0, 44),
		Size = UDim2.new(0, sidebarWidth, 1, -44),
		BorderSizePixel = 0,
		Parent = main,
	})
	mark(sidebar, "Sidebar", "BackgroundColor3")

	local tabList = make("ScrollingFrame", {
		CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollBarThickness = 2, ScrollingDirection = Enum.ScrollingDirection.Y,
		Name = "Tabs",
		Size = UDim2.new(1, 0, 1, -138),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Parent = sidebar,
	})
	local tabLayout = Instance.new("UIListLayout")
	tabLayout.SortOrder = Enum.SortOrder.LayoutOrder
	tabLayout.Padding = UDim.new(0, 6)
	tabLayout.Parent = tabList
	local tabPadding = make("UIPadding", { Parent = tabList })
	tabPadding.PaddingTop = UDim.new(0, 8)
	tabPadding.PaddingBottom = UDim.new(0, 8)
	tabPadding.PaddingLeft = UDim.new(0, 8)
	tabPadding.PaddingRight = UDim.new(0, 8)

	local rukiaFrame = make("Frame", {
		Name = "RukiaImageFrame",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -8),
		Size = UDim2.new(1, -16, 0, 122),
		BorderSizePixel = 0,
		ClipsDescendants = true,
		Parent = sidebar,
	})
	mark(rukiaFrame, "Panel", "BackgroundColor3")
	local rukiaCorner = Instance.new("UICorner")
	rukiaCorner.CornerRadius = UDim.new(0, 8)
	rukiaCorner.Parent = rukiaFrame
	local rukiaStroke = make("UIStroke", { Thickness = 1, Parent = rukiaFrame })
	mark(rukiaStroke, "Stroke", "Color")
	local rukiaImage = make("ImageLabel", {
		Name = "RukiaImage",
		Size = UDim2.new(1, 0, 1, 0),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Image = HollowUI.RukiaImage,
		ScaleType = Enum.ScaleType.Crop,
		Visible = HollowUI.RukiaImage ~= "",
		Parent = rukiaFrame,
	})
	HollowUI._rukiaImages[#HollowUI._rukiaImages + 1] = rukiaImage
	local rukiaLabel = make("TextLabel", {
		Name = "RukiaLabel",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 8, 1, -6),
		Size = UDim2.new(1, -16, 0, 18),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		FontFace = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.SemiBold),
		Text = compact and "" or "RUKIA KUCHIKI",
		TextSize = 11,
		TextXAlignment = Enum.TextXAlignment.Left,
		Parent = rukiaFrame,
	})
	mark(rukiaLabel, "Text", "TextColor3")

	bodyFrame = make("Frame", {
		Name = "Body",
		Position = UDim2.new(0, sidebarWidth, 0, 44),
		Size = UDim2.new(1, -sidebarWidth, 1, -44),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Parent = main,
	})

	local searchBox = make("TextBox", {
		Name = "Search",
		Position = UDim2.new(0, 8, 0, 8),
		Size = UDim2.new(1, -16, 0, 32),
		BorderSizePixel = 0,
		ClearTextOnFocus = false,
		FontFace = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.Regular),
		PlaceholderText = "Search features...",
		Text = "",
		TextSize = 13,
		TextXAlignment = Enum.TextXAlignment.Left,
		ZIndex = 4,
		Parent = bodyFrame,
	})
	mark(searchBox, "Input", "BackgroundColor3")
	mark(searchBox, "Text", "TextColor3")
	mark(searchBox, "SubText", "PlaceholderColor3")
	local searchPadding = make("UIPadding", { Parent = searchBox })
	searchPadding.PaddingLeft = UDim.new(0, 10)
	searchPadding.PaddingRight = UDim.new(0, 10)
	local searchCorner = Instance.new("UICorner")
	searchCorner.CornerRadius = UDim.new(0, 7)
	searchCorner.Parent = searchBox
	local searchStroke = make("UIStroke", { Thickness = 1, Parent = searchBox })
	mark(searchStroke, "Stroke", "Color")

	notifyHolder = make("Frame", {
		Name = "Notifications",
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -12, 1, -12),
		Size = UDim2.new(0, 300, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ZIndex = 20,
		Parent = gui,
	})
	local notifyLayout = Instance.new("UIListLayout")
	notifyLayout.SortOrder = Enum.SortOrder.LayoutOrder
	notifyLayout.HorizontalAlignment = Enum.HorizontalAlignment.Right
	notifyLayout.VerticalAlignment = Enum.VerticalAlignment.Bottom
	notifyLayout.Padding = UDim.new(0, 6)
	notifyLayout.Parent = notifyHolder

	local resizeGrip = make("Frame", {
		Name = "ResizeGrip",
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, 0, 1, 0),
		Size = UDim2.new(0, 22, 0, 22),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ZIndex = 8,
		Parent = main,
	})
	local gripLabel = make("TextLabel", {
		Name = "GripText",
		Size = UDim2.new(1, 0, 1, 0),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		FontFace = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.SemiBold),
		Text = "◢",
		TextSize = 13,
		ZIndex = 9,
		Parent = resizeGrip,
	})
	mark(gripLabel, "SubText", "TextColor3")

	addConnection(searchBox:GetPropertyChangedSignal("Text"), function()
		applySearch(searchBox.Text)
	end)

	restoreButton = make("TextButton", {
		Name = "RestoreHollowUI", Size = UDim2.fromOffset(100, 40),
		Position = UDim2.fromOffset(12, 64), Text = "HOLLOW",
		TextSize = 14, Font = Enum.Font.SourceSansBold, Visible = false,
		BorderSizePixel = 0, Parent = gui,
	})
	mark(restoreButton, "AccentSoft", "BackgroundColor3")
	mark(restoreButton, "Text", "TextColor3")
	make("UICorner", { CornerRadius = UDim.new(0, 8), Parent = restoreButton })
	addConnection(restoreButton.Activated, function() setVisible(true) end)
	addConnection(hideButton.Activated, function() setVisible(false) end)

	addConnection(minimizeButton.Activated, function()
		if not main then
			return
		end
		if minimized then
			minimized = false
			sidebar.Visible = true
			bodyFrame.Visible = true
			if savedSize then
				tween(main, 0.25, { Size = savedSize })
			end
		else
			minimized = true
			savedSize = main.Size
			sidebar.Visible = false
			bodyFrame.Visible = false
			tween(main, 0.25, {
				Size = UDim2.new(savedSize.X.Scale, savedSize.X.Offset, 0, 44),
			})
		end
	end)

	addConnection(UserInputService.InputBegan, function(input, processed)
		if processed or HollowUI._destroyed or HollowUI._captureInfo then
			return
		end
		if input.KeyCode == HollowUI.ToggleKey
			and not UserInputService:GetFocusedTextBox()
			and main then
			setVisible(not main.Visible)
		end
	end)

	local draggingWindow = false
	local dragStart = nil
	local windowStart = nil
	addConnection(header.InputBegan, function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch then
			draggingWindow = true
			dragStart = input.Position
			windowStart = main and main.Position or nil
		end
	end)
	addConnection(UserInputService.InputChanged, function(input)
		if draggingWindow and main and dragStart and windowStart then
			if input.UserInputType == Enum.UserInputType.MouseMovement
				or input.UserInputType == Enum.UserInputType.Touch then
				local delta = input.Position - dragStart
				main.Position = UDim2.new(
					windowStart.X.Scale, windowStart.X.Offset + delta.X,
					windowStart.Y.Scale, windowStart.Y.Offset + delta.Y
				)
			end
		end
	end)
	addConnection(UserInputService.InputEnded, function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch then
			draggingWindow = false
		end
	end)

	local resizingWindow = false
	local resizeStart = nil
	local resizeSize = nil
	addConnection(resizeGrip.InputBegan, function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch then
			resizingWindow = true
			resizeStart = input.Position
			resizeSize = main and main.Size or nil
		end
	end)
	addConnection(UserInputService.InputChanged, function(input)
		if resizingWindow and main and resizeStart and resizeSize then
			if input.UserInputType == Enum.UserInputType.MouseMovement
				or input.UserInputType == Enum.UserInputType.Touch then
				local delta = input.Position - resizeStart
				local view = getViewportSize()
				local maxWidth = math.max(280, view.X - 16)
				local maxHeight = math.max(260, view.Y - 16)
				local width = math.clamp(
					resizeSize.X.Offset + delta.X,
					math.min(440, maxWidth), maxWidth
				)
				local height = math.clamp(
					resizeSize.Y.Offset + delta.Y,
					math.min(300, maxHeight), maxHeight
				)
				main.Size = UDim2.new(0, width, 0, height)
			end
		end
	end)
	addConnection(UserInputService.InputEnded, function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch then
			resizingWindow = false
		end
	end)

	windowObj = { Name = title }
	local tabLabelCount = 0

	function windowObj:AddTabLabel(text)
		tabLabelCount = tabLabelCount + 1
		local label = make("TextLabel", {
			Name = "TabLabel",
			Size = UDim2.new(1, 0, 0, 22),
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			FontFace = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.SemiBold),
			Text = tostring(text or ""),
			TextSize = 12,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextTransparency = 0.3,
			LayoutOrder = 1000 + tabLabelCount,
			Parent = tabList,
		})
		mark(label, "SubText", "TextColor3")
		local labelObject = {}
		function labelObject:Text(newText)
			label.Text = tostring(newText or "")
		end
		function labelObject:Delete()
			label:Destroy()
		end
		return labelObject
	end

	function windowObj:AddTab(name, icon)
		local tab = { Name = name }
		local tabEntry = { Name = name, Tab = tab }

		local button = make("TextButton", {
			Name = tostring(name),
			Size = UDim2.new(1, 0, 0, 34),
			AutoButtonColor = false,
			BorderSizePixel = 0,
			FontFace = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.SemiBold),
			Text = tostring(name),
			TextTruncate = Enum.TextTruncate.AtEnd,
			TextSize = 13,
			TextXAlignment = Enum.TextXAlignment.Left,
			LayoutOrder = #HollowUI.tabs + 1,
			Parent = tabList,
		})
		tabEntry.ButtonEntry = mark(button, "Panel", "BackgroundColor3")
		mark(button, "Text", "TextColor3")
		local buttonCorner = Instance.new("UICorner")
		buttonCorner.CornerRadius = UDim.new(0, 7)
		buttonCorner.Parent = button

		local iconImage = nil
		if type(icon) == "string" and icon ~= "" then
			iconImage = make("ImageLabel", {
				Name = "Icon",
				AnchorPoint = Vector2.new(0, 0.5),
				Position = UDim2.new(0, 8, 0.5, 0),
				Size = UDim2.new(0, 16, 0, 16),
				BackgroundTransparency = 1,
				BorderSizePixel = 0,
				ScaleType = Enum.ScaleType.Fit,
				Parent = button,
			})
			setIcon(iconImage, icon)
		end
		local buttonPadding = make("UIPadding", { Parent = button })
		buttonPadding.PaddingLeft = UDim.new(0, iconImage and 30 or 10)
		buttonPadding.PaddingRight = UDim.new(0, 8)

		addConnection(button.Activated, function()
			activateTab(tabEntry)
		end)

		local tabFrame = make("ScrollingFrame", {
			Name = tostring(name) .. "Content",
			Position = UDim2.new(0, 8, 0, 48),
			Size = UDim2.new(1, -16, 1, -56),
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			CanvasSize = UDim2.new(0, 0, 0, 0),
			AutomaticCanvasSize = Enum.AutomaticSize.Y,
			ScrollBarThickness = 3,
			Visible = false,
			Parent = bodyFrame,
		})
		mark(tabFrame, "Accent", "ScrollBarImageColor3")
		tabEntry.Frame = tabFrame

		local holder = make("Frame", {
			Name = "Holder",
			Size = UDim2.new(1, 0, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			Parent = tabFrame,
		})
		local holderLayout = Instance.new("UIListLayout")
		holderLayout.FillDirection = compact
			and Enum.FillDirection.Vertical
			or Enum.FillDirection.Horizontal
		holderLayout.SortOrder = Enum.SortOrder.LayoutOrder
		holderLayout.Padding = UDim.new(0, 8)
		holderLayout.Parent = holder

		local columns = {}
		for _, sideName in ipairs({ "left", "right" }) do
			local column = make("Frame", {
				Name = sideName,
				Size = UDim2.new(compact and 1 or 0.5, compact and 0 or -4, 0, 0),
				AutomaticSize = Enum.AutomaticSize.Y,
				BackgroundTransparency = 1,
				BorderSizePixel = 0,
				Parent = holder,
			})
			local columnLayout = Instance.new("UIListLayout")
			columnLayout.SortOrder = Enum.SortOrder.LayoutOrder
			columnLayout.Padding = UDim.new(0, 8)
			columnLayout.Parent = column
			columns[sideName] = column
		end

		HollowUI.tabs[#HollowUI.tabs + 1] = tabEntry
		if not currentTab then
			activateTab(tabEntry)
		end

		local function createSection(sectionName, side, parentEntry, parentContainer)
			local parentColumn = parentContainer or columns[string.lower(tostring(side or "left"))] or columns.left
			local order = #HollowUI.sections + 1
			if parentEntry then
				parentEntry.Count = parentEntry.Count + 1
				order = parentEntry.Count
			end
			local Section = make("Frame", {
				Name = "Section",
				Size = UDim2.new(1, 0, 0, 0),
				AutomaticSize = Enum.AutomaticSize.Y,
				BorderSizePixel = 0,
				LayoutOrder = order,
				Parent = parentColumn,
			})
			mark(Section, "Panel", "BackgroundColor3")
			local sectionCorner = Instance.new("UICorner")
			sectionCorner.CornerRadius = UDim.new(0, 8)
			sectionCorner.Parent = Section
			local sectionStroke = make("UIStroke", { Thickness = 1, Parent = Section })
			mark(sectionStroke, "Stroke", "Color")
			local sectionLayout = Instance.new("UIListLayout")
			sectionLayout.SortOrder = Enum.SortOrder.LayoutOrder
			sectionLayout.Padding = UDim.new(0, 6)
			sectionLayout.Parent = Section
			local sectionPadding = make("UIPadding", { Parent = Section })
			sectionPadding.PaddingTop = UDim.new(0, 8)
			sectionPadding.PaddingBottom = UDim.new(0, 8)
			sectionPadding.PaddingLeft = UDim.new(0, 8)
			sectionPadding.PaddingRight = UDim.new(0, 8)

			local sectionTitle = make("TextLabel", {
				Name = "SectionTitle",
				Size = UDim2.new(1, 0, 0, 20),
				BackgroundTransparency = 1,
				BorderSizePixel = 0,
				FontFace = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.SemiBold),
				Text = string.upper(tostring(sectionName or "")),
				TextSize = 13,
				TextXAlignment = Enum.TextXAlignment.Left,
				LayoutOrder = 1,
				Parent = Section,
			})
			mark(sectionTitle, "Text", "TextColor3")

			local inner = make("Frame", {
				Name = "Controls",
				Size = UDim2.new(1, 0, 0, 0),
				AutomaticSize = Enum.AutomaticSize.Y,
				BackgroundTransparency = 1,
				BorderSizePixel = 0,
				LayoutOrder = 2,
				Parent = Section,
			})
			local innerLayout = Instance.new("UIListLayout")
			innerLayout.SortOrder = Enum.SortOrder.LayoutOrder
			innerLayout.Padding = UDim.new(0, 5)
			innerLayout.Parent = inner

			local sectionEntry = { Frame = Section, Controls = {}, Children = {}, Count = 0 }
			if parentEntry then table.insert(parentEntry.Children, sectionEntry) end
			HollowUI.sections[#HollowUI.sections + 1] = sectionEntry

			local function newHolder(controlName)
				sectionEntry.Count = sectionEntry.Count + 1
				local controlHolder = make("Frame", {
					Name = "Control",
					Size = UDim2.new(1, 0, 0, 0),
					AutomaticSize = Enum.AutomaticSize.Y,
					BackgroundTransparency = 1,
					BorderSizePixel = 0,
					LayoutOrder = sectionEntry.Count,
					Parent = inner,
				})
				local controlLayout = Instance.new("UIListLayout")
				controlLayout.SortOrder = Enum.SortOrder.LayoutOrder
				controlLayout.Padding = UDim.new(0, 4)
				controlLayout.Parent = controlHolder
				registerControl(sectionEntry, tabEntry, controlName, controlHolder)
				return controlHolder
			end

			local section = { Name = sectionName }

			function section:AddSection(name)
				return createSection(name, nil, sectionEntry, inner)
			end
			function section:GetContainer()
				return inner
			end

			function section:AddLabel(text)
				if not Section then
					return nil
				end
				local controlHolder = newHolder(text)
				local label = make("TextLabel", {
					Name = "Label",
					Size = UDim2.new(1, 0, 0, 0),
					AutomaticSize = Enum.AutomaticSize.Y,
					BackgroundTransparency = 1,
					BorderSizePixel = 0,
					FontFace = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.SemiBold),
					Text = tostring(text or ""),
					TextSize = 12,
					TextWrapped = true,
					TextXAlignment = Enum.TextXAlignment.Left,
					TextTransparency = 0.3,
					Parent = controlHolder,
				})
				mark(label, "Text", "TextColor3")
				local labelObject = {}
				function labelObject:Text(newText)
					label.Text = tostring(newText or "")
				end
				function labelObject:Status(value)
					setControlStatus(controlHolder, value)
				end
				return labelObject
			end

			function section:AddButton(text, callback)
				callback = guardedCallback(text, callback)
				if not Section then
					return nil
				end
				local controlHolder = newHolder(text)
				local button = make("TextButton", {
					Name = "Button",
					Size = UDim2.new(1, 0, 0, 30),
					AutoButtonColor = false,
					BorderSizePixel = 0,
					FontFace = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.SemiBold),
					Text = tostring(text or ""),
					TextSize = 13,
					Parent = controlHolder,
				})
				mark(button, "AccentSoft", "BackgroundColor3")
				mark(button, "Text", "TextColor3")
				local buttonCorner = Instance.new("UICorner")
				buttonCorner.CornerRadius = UDim.new(0, 6)
				buttonCorner.Parent = button
				addConnection(button.Activated, function()
					if type(callback) == "function" then
						callback()
					end
				end)
				addConnection(button.MouseEnter, function()
					tween(button, 0.15, {
						BackgroundColor3 = THEMES[HollowUI.CurrentTheme].Accent,
					})
				end)
				addConnection(button.MouseLeave, function()
					tween(button, 0.15, {
						BackgroundColor3 = THEMES[HollowUI.CurrentTheme].AccentSoft,
					})
				end)
				local buttonObject = {}
				function buttonObject:Fire(...)
					if type(callback) == "function" then
						callback(...)
					end
				end
				function buttonObject:Text(newText)
					button.Text = tostring(newText or "")
				end
				function buttonObject:Status(value) setControlStatus(controlHolder, value) end
				return buttonObject
			end

			function section:AddToggle(name, defaultValue, callback)
				callback = guardedCallback(name, callback)
				if not Section then
					return nil
				end
				local controlHolder = newHolder(name)
				local row = make("Frame", {
					Name = "Row",
					Size = UDim2.new(1, 0, 0, 28),
					BackgroundTransparency = 1,
					BorderSizePixel = 0,
					Parent = controlHolder,
				})
				local label = make("TextLabel", {
					Name = "Label",
					Size = UDim2.new(1, -52, 1, 0),
					BackgroundTransparency = 1,
					BorderSizePixel = 0,
					FontFace = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.SemiBold),
					Text = tostring(name or ""),
					TextSize = 13,
					TextXAlignment = Enum.TextXAlignment.Left,
					Parent = row,
				})
				mark(label, "Text", "TextColor3")

				local state = defaultValue == true
				local switch = make("Frame", {
					Name = "Switch",
					AnchorPoint = Vector2.new(1, 0.5),
					Position = UDim2.new(1, -4, 0.5, 0),
					Size = UDim2.new(0, 40, 0, 20),
					BorderSizePixel = 0,
					Parent = row,
				})
				local switchEntry = mark(
					switch, state and "Accent" or "Input", "BackgroundColor3"
				)
				local switchCorner = Instance.new("UICorner")
				switchCorner.CornerRadius = UDim.new(0, 10)
				switchCorner.Parent = switch
				local switchStroke = make("UIStroke", { Thickness = 1, Parent = switch })
				mark(switchStroke, "Stroke", "Color")
				local knob = make("Frame", {
					Name = "Knob",
					AnchorPoint = Vector2.new(0, 0.5),
					Position = UDim2.new(0, state and 23 or 3, 0.5, 0),
					Size = UDim2.new(0, 14, 0, 14),
					BackgroundColor3 = Color3.fromRGB(255, 255, 255),
					BorderSizePixel = 0,
					Parent = switch,
				})
				local knobCorner = Instance.new("UICorner")
				knobCorner.CornerRadius = UDim.new(0, 7)
				knobCorner.Parent = knob

				local clicker = make("TextButton", {
					Name = "Clicker",
					Size = UDim2.new(1, 0, 1, 0),
					BackgroundTransparency = 1,
					AutoButtonColor = false,
					BorderSizePixel = 0,
					Text = "",
					ZIndex = 3,
					Parent = row,
				})

				local toggleObject = {}
				function toggleObject:Value(value, fire)
					state = value == true
					switchEntry.Role = state and "Accent" or "Input"
					applyThemeEntry(switchEntry)
					tween(knob, 0.16, {
						Position = UDim2.new(0, state and 23 or 3, 0.5, 0),
					})
					tween(label, 0.1, {
						TextTransparency = state and 0 or 0.3,
					})
					if fire ~= false and type(callback) == "function" then
						callback(state)
					end
				end
				function toggleObject:Get()
					return state
				end
				function toggleObject:Text(newText)
					label.Text = tostring(newText or "")
				end
				function toggleObject:Status(value)
					setControlStatus(controlHolder, value)
				end
				addConnection(clicker.Activated, function()
					toggleObject:Value(not state, true)
				end)
				tween(label, 0, { TextTransparency = state and 0 or 0.3 })
				if type(callback) == "function" then
					callback(state)
				end
				return toggleObject
			end

			-- Optional binding for a local visual-settings controller.
			function section:AddVisualSettings(visual)
				assert(type(visual) == "table" and type(visual.SetEnabled) == "function"
					and type(visual.IsEnabled) == "function" and type(visual.Destroy) == "function",
					"AddVisualSettings requires a visual settings controller")
				local toggle
				toggle = self:AddToggle("Anti-Lag", visual:IsEnabled(), function(enabled)
					local ok, err = pcall(function()
						visual:SetEnabled(enabled)
					end)
					if not ok then
						warn("[HollowUI] Anti-Lag: " .. tostring(err))
					end
					if toggle then
						toggle:Value(visual:IsEnabled(), false)
					end
				end)
				cleanupTasks[#cleanupTasks + 1] = function()
					local ok, err = pcall(function() visual:Destroy() end)
					if not ok then warn("[HollowUI] Anti-Lag cleanup: " .. tostring(err)) end
				end
				return toggle
			end

			function section:AddSlider(name, minimum, maximum, defaultValue, callback, step)
				callback = guardedCallback(name, callback)
				if not Section then
					return nil
				end
				local controlHolder = newHolder(name)
				local minValue = tonumber(minimum) or 1
				local maxValue = tonumber(maximum) or 100
				if maxValue < minValue then
					minValue, maxValue = maxValue, minValue
				end
				local range = maxValue - minValue
				if range <= 0 then
					range = 1
					maxValue = minValue + 1
				end
				local sliderStep = tonumber(step)
				if not sliderStep or sliderStep <= 0 then
					sliderStep = range >= 10 and 1 or 0.01
				end

				local topRow = make("Frame", {
					Name = "TopRow",
					Size = UDim2.new(1, 0, 0, 18),
					BackgroundTransparency = 1,
					BorderSizePixel = 0,
					Parent = controlHolder,
				})
				local label = make("TextLabel", {
					Name = "Label",
					Size = UDim2.new(1, -48, 1, 0),
					BackgroundTransparency = 1,
					BorderSizePixel = 0,
					FontFace = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.SemiBold),
					Text = tostring(name or ""),
					TextSize = 13,
					TextXAlignment = Enum.TextXAlignment.Left,
					TextTransparency = 0.3,
					Parent = topRow,
				})
				mark(label, "Text", "TextColor3")
				local valueLabel = make("TextLabel", {
					Name = "Value",
					AnchorPoint = Vector2.new(1, 0),
					Position = UDim2.new(1, 0, 0, 0),
					Size = UDim2.new(0, 44, 1, 0),
					BackgroundTransparency = 1,
					BorderSizePixel = 0,
					FontFace = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.SemiBold),
					Text = "",
					TextSize = 12,
					TextXAlignment = Enum.TextXAlignment.Right,
					Parent = topRow,
				})
				mark(valueLabel, "SubText", "TextColor3")

				local bar = make("Frame", {
					Name = "Bar",
					Size = UDim2.new(1, 0, 0, 8),
					BorderSizePixel = 0,
					Parent = controlHolder,
				})
				mark(bar, "Input", "BackgroundColor3")
				local barCorner = Instance.new("UICorner")
				barCorner.CornerRadius = UDim.new(0, 4)
				barCorner.Parent = bar
				local barStroke = make("UIStroke", { Thickness = 1, Parent = bar })
				mark(barStroke, "Stroke", "Color")
				local fill = make("Frame", {
					Name = "Fill",
					Size = UDim2.new(0, 0, 1, 0),
					BorderSizePixel = 0,
					ZIndex = 2,
					Parent = bar,
				})
				mark(fill, "Accent", "BackgroundColor3")
				local fillCorner = Instance.new("UICorner")
				fillCorner.CornerRadius = UDim.new(0, 4)
				fillCorner.Parent = fill
				local hit = make("TextButton", {
					Name = "Hit",
					Size = UDim2.new(1, 0, 1, 0),
					BackgroundTransparency = 1,
					AutoButtonColor = false,
					BorderSizePixel = 0,
					Text = "",
					ZIndex = 3,
					Parent = bar,
				})

				local current = math.clamp(
					tonumber(defaultValue) or minValue, minValue, maxValue
				)
				local function formatValue(value)
					if sliderStep >= 1 then
						return tostring(math.floor(value + 0.5))
					end
					return string.format("%.2f", value)
				end
				local function setValue(value, fire, force)
					local raw = math.clamp(
						tonumber(value) or current, minValue, maxValue
					)
					local stepped = minValue
						+ math.floor((raw - minValue) / sliderStep + 0.5) * sliderStep
					stepped = math.clamp(stepped, minValue, maxValue)
					local changed = stepped ~= current
					current = stepped
					fill.Size = UDim2.new((current - minValue) / range, 0, 1, 0)
					valueLabel.Text = formatValue(current)
					if fire and (changed or force) and type(callback) == "function" then
						callback(current)
					end
				end
				setValue(current, false, false)

				local dragChanged = nil
				local dragEnded = nil
				local function stopDrag()
					if dragChanged then
						dragChanged:Disconnect()
						dragChanged = nil
					end
					if dragEnded then
						dragEnded:Disconnect()
						dragEnded = nil
					end
				end
				cleanupTasks[#cleanupTasks + 1] = stopDrag
				local function updateFromInput(input)
					local relative = (input.Position.X - bar.AbsolutePosition.X)
						/ math.max(bar.AbsoluteSize.X, 1)
					relative = math.clamp(relative, 0, 1)
					setValue(minValue + relative * range, true, false)
				end
				addConnection(hit.InputBegan, function(input)
					if input.UserInputType == Enum.UserInputType.MouseButton1
						or input.UserInputType == Enum.UserInputType.Touch then
						stopDrag()
						updateFromInput(input)
						dragChanged = UserInputService.InputChanged:Connect(function(changedInput)
							if changedInput == input or (input.UserInputType == Enum.UserInputType.MouseButton1
								and changedInput.UserInputType == Enum.UserInputType.MouseMovement) then
								updateFromInput(changedInput)
							end
						end)
						dragEnded = UserInputService.InputEnded:Connect(function(endedInput)
							if endedInput == input then
								stopDrag()
							end
						end)
					end
				end)

				local sliderObject = {}
				function sliderObject:Value(value, fire)
					setValue(value, fire ~= false, true)
				end
				function sliderObject:Get()
					return current
				end
				function sliderObject:Text(newText)
					label.Text = tostring(newText or "")
				end
				function sliderObject:Status(value) setControlStatus(controlHolder, value) end
				return sliderObject
			end

			function section:AddDropdown(name, options, defaultValue, callback)
				callback = guardedCallback(name, callback)
				if not Section then
					return nil
				end
				local controlHolder = newHolder(name)
				local currentOptions = type(options) == "table" and table.clone(options) or {}
				local currentValue = table.find(currentOptions, defaultValue) and defaultValue or currentOptions[1]

				local headerButton = make("TextButton", {
					Name = "Header",
					Size = UDim2.new(1, 0, 0, 30),
					AutoButtonColor = false,
					BorderSizePixel = 0,
					Text = "",
					Parent = controlHolder,
				})
				mark(headerButton, "Panel", "BackgroundColor3")
				local headerCorner = Instance.new("UICorner")
				headerCorner.CornerRadius = UDim.new(0, 6)
				headerCorner.Parent = headerButton
				local headerStroke = make("UIStroke", { Thickness = 1, Parent = headerButton })
				mark(headerStroke, "Stroke", "Color")
				local nameLabel = make("TextLabel", {
					Name = "Name",
					Position = UDim2.new(0, 8, 0, 0),
					Size = UDim2.new(0.55, -8, 1, 0),
					BackgroundTransparency = 1,
					BorderSizePixel = 0,
					FontFace = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.SemiBold),
					Text = tostring(name or ""),
					TextSize = 13,
					TextXAlignment = Enum.TextXAlignment.Left,
					Parent = headerButton,
				})
				mark(nameLabel, "Text", "TextColor3")
				local valueLabel = make("TextLabel", {
					Name = "Value",
					AnchorPoint = Vector2.new(1, 0),
					Position = UDim2.new(1, -8, 0, 0),
					Size = UDim2.new(0.45, -8, 1, 0),
					BackgroundTransparency = 1,
					BorderSizePixel = 0,
					FontFace = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.SemiBold),
					Text = tostring(currentValue or ""),
					TextSize = 12,
					TextXAlignment = Enum.TextXAlignment.Right,
					Parent = headerButton,
				})
				mark(valueLabel, "SubText", "TextColor3")

				local list = make("Frame", {
					Name = "Options",
					Size = UDim2.new(1, 0, 0, 0),
					AutomaticSize = Enum.AutomaticSize.Y,
					BorderSizePixel = 0,
					Visible = false,
					Parent = controlHolder,
				})
				mark(list, "Input", "BackgroundColor3")
				local listCorner = Instance.new("UICorner")
				listCorner.CornerRadius = UDim.new(0, 6)
				listCorner.Parent = list
				local listLayout = Instance.new("UIListLayout")
				listLayout.SortOrder = Enum.SortOrder.LayoutOrder
				listLayout.Padding = UDim.new(0, 3)
				listLayout.Parent = list
				local listPadding = make("UIPadding", { Parent = list })
				listPadding.PaddingTop = UDim.new(0, 4)
				listPadding.PaddingBottom = UDim.new(0, 4)
				listPadding.PaddingLeft = UDim.new(0, 4)
				listPadding.PaddingRight = UDim.new(0, 4)

				local optionConnections = {}
				local function setDropdownValue(value, fire)
					if value ~= nil and not table.find(currentOptions, value) then return false end
					currentValue = value
					valueLabel.Text = tostring(value or "")
					if fire and type(callback) == "function" then
						callback(value)
					end
					return true
				end
				local function buildOptions()
					if HollowUI._destroyed or not list.Parent then return end
					for _, connection in ipairs(optionConnections) do
						pcall(function()
							connection:Disconnect()
						end)
					end
					table.clear(optionConnections)
					for _, child in ipairs(list:GetChildren()) do
						if child:IsA("GuiButton") then
							child:Destroy()
						end
					end
					pruneThemeRegistry()
					for index, option in ipairs(currentOptions) do
						local optionButton = make("TextButton", {
							Name = tostring(option),
							Size = UDim2.new(1, 0, 0, 24),
							AutoButtonColor = false,
							BorderSizePixel = 0,
							FontFace = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.Regular),
							Text = tostring(option),
							TextSize = 12,
							TextXAlignment = Enum.TextXAlignment.Left,
							LayoutOrder = index,
							Parent = list,
						})
						local optionEntry = mark(optionButton, "Panel", "BackgroundColor3")
						if option == currentValue then
							optionEntry.Role = "Accent"
							applyThemeEntry(optionEntry)
						end
						mark(optionButton, "Text", "TextColor3")
						local optionCorner = Instance.new("UICorner")
						optionCorner.CornerRadius = UDim.new(0, 4)
						optionCorner.Parent = optionButton
						local optionPadding = make("UIPadding", { Parent = optionButton })
						optionPadding.PaddingLeft = UDim.new(0, 8)
						local selectedOption = option
						local connection = optionButton.Activated:Connect(function()
							list.Visible = false
							setDropdownValue(selectedOption, true)
							buildOptions()
						end)
						optionConnections[#optionConnections + 1] = connection
					end
				end
				buildOptions()

				addConnection(headerButton.Activated, function()
					list.Visible = not list.Visible
				end)

				local dropdownObject = {}
				function dropdownObject:Get()
					return currentValue
				end
				function dropdownObject:Value(value, fire)
					setDropdownValue(value, fire ~= false)
					buildOptions()
				end
				function dropdownObject:Refresh(newOptions, newValue, fire)
					if type(newOptions) == "table" then
						currentOptions = table.clone(newOptions)
					end
					local selected = newValue ~= nil and newValue or currentValue
					if not table.find(currentOptions, selected) then selected = currentOptions[1] end
					setDropdownValue(selected, fire == true)
					buildOptions()
				end
				function dropdownObject:Status(value) setControlStatus(controlHolder, value) end
				return dropdownObject
			end

			function section:AddKeybind(name, defaultKey, callback)
				callback = guardedCallback(name, callback)
				if not Section then
					return nil
				end
				local controlHolder = newHolder(name)
				local row = make("Frame", {
					Name = "Row",
					Size = UDim2.new(1, 0, 0, 28),
					BackgroundTransparency = 1,
					BorderSizePixel = 0,
					Parent = controlHolder,
				})
				local label = make("TextLabel", {
					Name = "Label",
					Size = UDim2.new(1, -102, 1, 0),
					BackgroundTransparency = 1,
					BorderSizePixel = 0,
					FontFace = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.SemiBold),
					Text = tostring(name or ""),
					TextSize = 13,
					TextXAlignment = Enum.TextXAlignment.Left,
					TextTransparency = 0.3,
					Parent = row,
				})
				mark(label, "Text", "TextColor3")

				local currentKey = defaultKey
				local capturing = false
				local button = make("TextButton", {
					Name = "KeyButton",
					AnchorPoint = Vector2.new(1, 0.5),
					Position = UDim2.new(1, -4, 0.5, 0),
					Size = UDim2.new(0, 94, 0, 24),
					AutoButtonColor = false,
					BorderSizePixel = 0,
					FontFace = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.SemiBold),
					Text = "",
					TextSize = 12,
					Parent = row,
				})
				mark(button, "Input", "BackgroundColor3")
				mark(button, "Text", "TextColor3")
				local buttonCorner = Instance.new("UICorner")
				buttonCorner.CornerRadius = UDim.new(0, 6)
				buttonCorner.Parent = button
				local buttonStroke = make("UIStroke", { Thickness = 1, Parent = button })
				mark(buttonStroke, "Stroke", "Color")

				local function renderKeybind()
					button.Text = typeof(currentKey) == "EnumItem"
						and currentKey.Name
						or tostring(currentKey or "None")
				end
				renderKeybind()

				local keybindObject = {}
				function keybindObject:Get()
					return currentKey
				end
				function keybindObject:Text(newText)
					label.Text = tostring(newText or "")
				end
				function keybindObject:Value(key, fire)
					if typeof(key) == "EnumItem" then
						currentKey = key
						renderKeybind()
						if fire ~= false and type(callback) == "function" then
							callback(key)
						end
					end
				end

				addConnection(UserInputService.InputBegan, function(input, processed)
					if processed or capturing or HollowUI._captureInfo then
						return
					end
					if currentKey ~= nil
						and input.KeyCode == currentKey
						and not UserInputService:GetFocusedTextBox()
						and type(callback) == "function" then
						callback(currentKey)
					end
				end)

				addConnection(button.Activated, function()
					if capturing then
						return
					end
					if HollowUI._captureInfo and HollowUI._captureInfo.cancel then
						HollowUI._captureInfo.cancel()
					end
					capturing = true
					button.Text = "..."
					local info = { connection = nil }
					function info.cancel()
						if info.connection then
							info.connection:Disconnect()
							info.connection = nil
						end
						if HollowUI._captureInfo == info then
							HollowUI._captureInfo = nil
						end
						capturing = false
						renderKeybind()
					end
					local connection = UserInputService.InputBegan:Connect(function(input)
						if input.KeyCode == Enum.KeyCode.Escape then info.cancel(); return end
						if input.KeyCode == Enum.KeyCode.Unknown then
							return
						end
						local key = input.KeyCode
						info.cancel()
						currentKey = key
						renderKeybind()
						if type(callback) == "function" then
							callback(key)
						end
					end)
					info.connection = connection
					HollowUI._captureInfo = info
				end)
				function keybindObject:Status(value) setControlStatus(controlHolder, value) end
				return keybindObject
			end

			function section:AddInput(name, placeholder, defaultValue, callback, multiline)
				callback = guardedCallback(name, callback)
				if not Section then
					return nil
				end
				local controlHolder = newHolder(name)
				local label = make("TextLabel", {
					Name = "Label",
					Size = UDim2.new(1, 0, 0, 17),
					BackgroundTransparency = 1,
					BorderSizePixel = 0,
					FontFace = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.SemiBold),
					Text = tostring(name or ""),
					TextSize = 12,
					TextXAlignment = Enum.TextXAlignment.Left,
					TextTransparency = 0.3,
					Parent = controlHolder,
				})
				mark(label, "SubText", "TextColor3")
				local isMultiline = multiline == true
				local textBox = make("TextBox", {
					Name = "TextBox",
					Size = UDim2.new(1, 0, 0, isMultiline and 76 or 30),
					BorderSizePixel = 0,
					ClearTextOnFocus = false,
					Font = Enum.Font.Code,
					MultiLine = isMultiline,
					PlaceholderText = tostring(placeholder or ""),
					Text = tostring(defaultValue or ""),
					TextSize = isMultiline and 12 or 13,
					TextWrapped = isMultiline,
					TextXAlignment = Enum.TextXAlignment.Left,
					TextYAlignment = isMultiline
						and Enum.TextYAlignment.Top
						or Enum.TextYAlignment.Center,
					Parent = controlHolder,
				})
				mark(textBox, "Input", "BackgroundColor3")
				mark(textBox, "Text", "TextColor3")
				mark(textBox, "SubText", "PlaceholderColor3")
				local textPadding = make("UIPadding", { Parent = textBox })
				textPadding.PaddingLeft = UDim.new(0, 8)
				textPadding.PaddingRight = UDim.new(0, 8)
				textPadding.PaddingTop = UDim.new(0, isMultiline and 6 or 0)
				textPadding.PaddingBottom = UDim.new(0, isMultiline and 6 or 0)
				local textCorner = Instance.new("UICorner")
				textCorner.CornerRadius = UDim.new(0, 6)
				textCorner.Parent = textBox
				local textStroke = make("UIStroke", { Thickness = 1, Parent = textBox })
				mark(textStroke, "Stroke", "Color")

				addConnection(textBox.Focused, function()
					tween(textStroke, 0.15, {
						Color = THEMES[HollowUI.CurrentTheme].Accent,
					})
				end)
				addConnection(textBox.FocusLost, function()
					tween(textStroke, 0.1, {
						Color = THEMES[HollowUI.CurrentTheme].Stroke,
					})
					if type(callback) == "function" then
						callback(textBox.Text)
					end
				end)

				local inputObject = {}
				function inputObject:Get()
					return textBox.Text
				end
				function inputObject:Set(value, fire)
					textBox.Text = tostring(value or "")
					if fire == true and type(callback) == "function" then
						callback(textBox.Text)
					end
				end
				inputObject.Value = inputObject.Set
				function inputObject:Status(value) setControlStatus(controlHolder, value) end
				return inputObject
			end
			section.AddTextInput = section.AddInput

			return section
		end

		function tab:AddSection(name, side)
			return createSection(name, side)
		end
		return tab
	end

	function windowObj:SetVisible(value) setVisible(value) end
	function windowObj:IsVisible() return main ~= nil and main.Visible end

	function windowObj:Destroy()
		HollowUI.Destroy()
	end

	return windowObj
end

return HollowUI

end)()
local Visual = (function()
local function newVisualSettings(root, getCamera, cameraChanged)
    local visual = {}
    local active = false
    local saved = {}
    local connections = {}
    local cameraConnections = {}
    local currentCamera = nil

    local function disconnectAll(list)
        for i = #list, 1, -1 do
            list[i]:Disconnect()
            list[i] = nil
        end
    end

    local function restore(effect)
        local record = saved[effect]
        if record == nil then return end
        saved[effect] = nil
        local ok, err = pcall(function()
            effect.Enabled = record.enabled
        end)
        if not ok then warn("[HOLLOW VISUAL] " .. tostring(err)) end
    end

    local function restoreOwner(owner)
        local pending = {}
        for effect, record in pairs(saved) do
            if owner == nil or record.owner == owner then
                pending[#pending + 1] = effect
            end
        end
        for _, effect in ipairs(pending) do restore(effect) end
    end

    local function apply(effect, owner)
        if not active or not effect:IsDescendantOf(owner) then return end
        local class = effect.ClassName
        if class ~= "BloomEffect" and class ~= "SunRaysEffect" then return end
        local record = saved[effect]
        if record and record.owner ~= owner then restore(effect) end
        if saved[effect] == nil then
            saved[effect] = {enabled = effect.Enabled, owner = owner}
        end
        effect.Enabled = false
    end

    local function watch(owner, list, isCurrent)
        list[#list + 1] = owner.DescendantAdded:Connect(function(effect)
            if isCurrent() then apply(effect, owner) end
        end)
        list[#list + 1] = owner.DescendantRemoving:Connect(function(effect)
            local record = saved[effect]
            if record and record.owner == owner then restore(effect) end
        end)
        for _, effect in ipairs(owner:GetDescendants()) do apply(effect, owner) end
    end

    local function updateCamera()
        if not active then return end
        local nextCamera = getCamera()
        if nextCamera == currentCamera then return end
        disconnectAll(cameraConnections)
        if currentCamera then restoreOwner(currentCamera) end
        currentCamera = nextCamera
        if nextCamera then
            watch(nextCamera, cameraConnections, function()
                return active and currentCamera == nextCamera
            end)
        end
    end

    function visual:SetEnabled(enabled)
        enabled = enabled == true
        if active == enabled then return end
        active = enabled
        if enabled then
            watch(root, connections, function() return active end)
            connections[#connections + 1] = cameraChanged:Connect(updateCamera)
            updateCamera()
        else
            disconnectAll(connections)
            disconnectAll(cameraConnections)
            currentCamera = nil
            restoreOwner(nil)
        end
    end

    function visual:IsEnabled() return active end
    function visual:Destroy() self:SetEnabled(false) end
    return visual
end

local Lighting = game:GetService("Lighting")
local Workspace = game:GetService("Workspace")
local visual = newVisualSettings(Lighting, function() return Workspace.CurrentCamera end, Workspace:GetPropertyChangedSignal("CurrentCamera"))
visual.new = newVisualSettings
return visual

end)()
local root = Instance.new("Folder")
local changed = Instance.new("BindableEvent")
local controller = Visual.new(root, function() return nil end, changed.Event)
local bloom = Instance.new("BloomEffect")
bloom.Enabled = true
bloom.Parent = root
local atmosphere = Instance.new("Atmosphere")
atmosphere.Density = 0.37
atmosphere.Parent = root
local density = atmosphere.Density
local passed, failed = 0, 0
local function check(name, condition)
	if condition then
		passed = passed + 1
		print("[HOLLOW UI TEST] PASS: " .. name)
	else
		failed = failed + 1
		warn("[HOLLOW UI TEST] FAIL: " .. name)
	end
end
local window
local ok, err = xpcall(function()
	UI:Theme("Crimson")
	window = UI:AddWindow("Hollow Hub", "Prueba Anti-Lag V1.4")
	local section = window:AddTab("Rendimiento"):AddSection("Graficos", "left")
	local toggle = section:AddVisualSettings(controller)
	check("Estado inicial OFF", not toggle:Get() and not controller:IsEnabled() and bloom.Enabled)
	toggle:Value(true)
	check("Interruptor activa modulo", toggle:Get() and controller:IsEnabled())
	check("Bloom desactivado", not bloom.Enabled)
	check("Atmosphere intacta", atmosphere.Density == density)
	toggle:Value(false)
	check("Interruptor desactiva modulo", not toggle:Get() and not controller:IsEnabled())
	check("Bloom restaurado", bloom.Enabled)
	for i = 1, 5 do
		toggle:Value(true)
		toggle:Value(false)
	end
	check("Cinco ciclos", bloom.Enabled and not controller:IsEnabled())
	toggle:Value(true)
	window:Destroy()
	window = nil
	check("Cerrar UI restaura efectos", bloom.Enabled and not controller:IsEnabled())
end, debug.traceback)
if window then window:Destroy() end
controller:Destroy()
changed:Destroy()
root:Destroy()
if not ok then warn("[HOLLOW UI TEST] ERROR: " .. tostring(err)) end
print(("Correctas: %d/8 | Fallidas: %d"):format(passed, failed))
if ok and passed == 8 and failed == 0 then
	print("[HOLLOW UI TEST] ALL PASSED: 8/8")
else
	warn("[HOLLOW UI TEST] VALIDACION INCOMPLETA")
end
