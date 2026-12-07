-- HollowUI.luau
-- Hollow Hub | standalone Roblox UI ModuleScript.
-- Generic controls and callbacks for authorized experiences; no game-specific actions.

local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Players = game:GetService("Players")

local THEMES = {
	Crimson = {
		Window = Color3.fromRGB(12, 8, 10),
		Sidebar = Color3.fromRGB(18, 10, 13),
		Panel = Color3.fromRGB(28, 18, 22),
		Input = Color3.fromRGB(22, 15, 18),
		Accent = Color3.fromRGB(220, 20, 45),
		AccentSoft = Color3.fromRGB(95, 16, 30),
		Text = Color3.fromRGB(255, 240, 243),
		SubText = Color3.fromRGB(175, 150, 158),
		Stroke = Color3.fromRGB(110, 30, 44),
	},
	Obsidian = {
		Window = Color3.fromRGB(8, 8, 10),
		Sidebar = Color3.fromRGB(13, 13, 17),
		Panel = Color3.fromRGB(22, 22, 28),
		Input = Color3.fromRGB(17, 17, 22),
		Accent = Color3.fromRGB(170, 35, 55),
		AccentSoft = Color3.fromRGB(62, 18, 28),
		Text = Color3.fromRGB(240, 240, 245),
		SubText = Color3.fromRGB(155, 155, 170),
		Stroke = Color3.fromRGB(70, 70, 85),
	},
	Frost = {
		Window = Color3.fromRGB(9, 13, 18),
		Sidebar = Color3.fromRGB(13, 20, 28),
		Panel = Color3.fromRGB(22, 34, 45),
		Input = Color3.fromRGB(17, 27, 37),
		Accent = Color3.fromRGB(70, 180, 235),
		AccentSoft = Color3.fromRGB(25, 75, 105),
		Text = Color3.fromRGB(238, 249, 255),
		SubText = Color3.fromRGB(155, 188, 210),
		Stroke = Color3.fromRGB(55, 105, 135),
	},
	Void = {
		Window = Color3.fromRGB(5, 5, 9),
		Sidebar = Color3.fromRGB(8, 7, 14),
		Panel = Color3.fromRGB(16, 14, 25),
		Input = Color3.fromRGB(11, 10, 19),
		Accent = Color3.fromRGB(135, 70, 255),
		AccentSoft = Color3.fromRGB(55, 30, 100),
		Text = Color3.fromRGB(243, 240, 255),
		SubText = Color3.fromRGB(165, 155, 195),
		Stroke = Color3.fromRGB(75, 55, 125),
	},
	Rukia = {
		Window = Color3.fromRGB(14, 7, 11),
		Sidebar = Color3.fromRGB(24, 10, 18),
		Panel = Color3.fromRGB(38, 18, 29),
		Input = Color3.fromRGB(27, 13, 21),
		Accent = Color3.fromRGB(255, 45, 95),
		AccentSoft = Color3.fromRGB(125, 25, 55),
		Text = Color3.fromRGB(255, 245, 248),
		SubText = Color3.fromRGB(210, 170, 185),
		Stroke = Color3.fromRGB(145, 45, 80),
	},
}

local THEME_ORDER = { "Crimson", "Obsidian", "Frost", "Void", "Rukia" }
local themeByLower = {}
for _, name in ipairs(THEME_ORDER) do
	themeByLower[string.lower(name)] = name
end

local HollowUI = {
	Version = "1.0.2",
	ThemeNames = THEME_ORDER,
	Themes = THEMES,
	CurrentTheme = "Crimson",
	ToggleKey = Enum.KeyCode.RightControl,
	-- Set with HollowUI:SetRukiaImage("rbxassetid://...").
	RukiaImage = "",
	_capture = nil,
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
local window = nil
local currentTab = nil
local minimized = false
local savedWindowSize = nil
local searchText = ""
local restoreButton = nil
local captureCancel = nil

local function addConnection(signal, callback)
	if not signal or not signal.Connect then
		return nil
	end
	local connection = signal:Connect(callback)
	for i = #HollowUI._connections, 1, -1 do
		if not HollowUI._connections[i].Connected then table.remove(HollowUI._connections, i) end
	end
	HollowUI._connections[#HollowUI._connections + 1] = connection
	return connection
end

local function make(className, props, parent)
	local object = Instance.new(className)
	for key, value in pairs(props or {}) do
		if key ~= "Parent" then
			object[key] = value
		end
	end
	local destination = parent or (props and props.Parent)
	if destination then
		object.Parent = destination
	end
	return object
end

local function tween(object, duration, goal)
	local created = TweenService:Create(
		object,
		TweenInfo.new(duration, Enum.EasingStyle.Quint, Enum.EasingDirection.Out, 0),
		goal
	)
	created:Play()
	created.Completed:Connect(function()
		created:Destroy()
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

function HollowUI.SetTheme(a, b)
	local name = a
	if type(a) == "table" then
		name = b
	end
	if type(name) ~= "string" then
		return false
	end
	local canonical = themeByLower[string.lower(name)]
	if not canonical then
		warn("[Hollow Hub] Unknown theme: " .. tostring(name))
		return false
	end
	HollowUI.CurrentTheme = canonical
	applyTheme()
	return true
end

function HollowUI.Theme(a, b)
	return HollowUI.SetTheme(a, b)
end

function HollowUI.SetRukiaImage(a, b)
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

function HollowUI.SetToggleKey(a, b)
	local key = a
	if type(a) == "table" then
		key = b
	end
	if typeof(key) == "EnumItem" and key.EnumType == Enum.KeyCode and key ~= Enum.KeyCode.Unknown then
		HollowUI.ToggleKey = key
		return true
	end
	return false
end

local function notifyImpl(title, content, duration)
	if not notifyHolder or not notifyHolder.Parent then
		return
	end
	pruneThemeRegistry()
	duration = tonumber(duration) or 3
	if duration <= 0 then
		duration = 3
	end

	local frame = make("Frame", {
		Name = "Notification",
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Parent = notifyHolder,
	})
	local layout = Instance.new("UIListLayout")
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, 2)
	layout.Parent = frame
	make("UIPadding", {
		PaddingTop = UDim.new(0, 8),
		PaddingBottom = UDim.new(0, 8),
		PaddingLeft = UDim.new(0, 10),
		PaddingRight = UDim.new(0, 10),
		Parent = frame,
	})
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 7)
	corner.Parent = frame
	local stroke = make("UIStroke", { Thickness = 1, Parent = frame })
	mark(stroke, "Stroke", "Color")
	mark(frame, "Panel", "BackgroundColor3")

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

function HollowUI.Notify(a, b, c, d)
	if type(a) == "table" and (a == HollowUI or a.Version == HollowUI.Version) then
		notifyImpl(b, c, d)
	else
		notifyImpl(a, b, c)
	end
end

function HollowUI.Notification()
	return {
		Notify = function(_, _, title, content, duration)
			notifyImpl(title, content, duration)
		end,
	}
end

function HollowUI.Destroy()
	if HollowUI._destroyed then
		return
	end
	HollowUI._destroyed = true
	if HollowUI._capture then
		pcall(function()
			HollowUI._capture:Disconnect()
		end)
		HollowUI._capture = nil
	end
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
	main = nil
	sidebar = nil
	bodyFrame = nil
	notifyHolder = nil
	window = nil
	currentTab = nil
	searchText = ""
	restoreButton = nil
	captureCancel = nil
	minimized = false
	savedWindowSize = nil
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
		local matches = searchText == ""
			or string.find(string.lower(control.Name), searchText, 1, true) ~= nil
		if control.Holder then
			control.Holder.Visible = matches
		end
		if matches and searchText ~= "" and not firstTab then
			firstTab = control.Tab
		end
	end
	for _, sectionEntry in ipairs(HollowUI.sections) do
		local visible = #sectionEntry.Controls == 0
		if not visible then
			for _, control in ipairs(sectionEntry.Controls) do
				if control.Holder and control.Holder.Visible then
					visible = true
					break
				end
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

local function registerControl(sectionEntry, tabEntry, name, holder)
	local visible = searchText == ""
		or string.find(string.lower(tostring(name)), searchText, 1, true) ~= nil
	holder.Visible = visible
	local control = { Name = tostring(name), Holder = holder, Tab = tabEntry, Section = sectionEntry }
	HollowUI.controls[#HollowUI.controls + 1] = control
	sectionEntry.Controls[#sectionEntry.Controls + 1] = control
	return control
end

function HollowUI:AddWindow(title, subtitle)
	if window then
		return window
	end

	HollowUI._destroyed = false
	local localPlayer = Players.LocalPlayer
	while not localPlayer do
		Players.PlayerAdded:Wait()
		localPlayer = Players.LocalPlayer
	end

	local viewport = getViewportSize()
	local compact = viewport.X < 620
	local sidebarWidth = compact and 56 or 150
	local windowWidth = math.min(700, math.max(1, viewport.X - 24))
	local windowHeight = math.min(450, math.max(1, viewport.Y - 24))

	gui = make("ScreenGui", {
		Name = "HollowHub",
		ResetOnSpawn = false,
		IgnoreGuiInset = true,
		DisplayOrder = 999,
		Parent = localPlayer:WaitForChild("PlayerGui"),
	})

	main = make("Frame", {
		Name = "Main",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0.5, 0),
		Size = UDim2.fromOffset(windowWidth, windowHeight),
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
	-- Keep initial geometry stable for immediate drag/resize.

	local header = make("Frame", {
		Name = "Header",
		Active = true,
		Size = UDim2.new(1, 0, 0, 44),
		BorderSizePixel = 0,
		Parent = main,
	})
	mark(header, "Panel", "BackgroundColor3")
	local headerCorner = Instance.new("UICorner")
	headerCorner.CornerRadius = UDim.new(0, 10)
	headerCorner.Parent = header
	local headerBottom = make("Frame", {
		Name = "HeaderBottomCover",
		Position = UDim2.new(0, 0, 1, -10),
		Size = UDim2.new(1, 0, 0, 10),
		BorderSizePixel = 0,
		Parent = header,
	})
	mark(headerBottom, "Panel", "BackgroundColor3")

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
		Text = "–",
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
		Text = "×",
		TextSize = 16,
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

	local tabList = make("Frame", {
		Name = "Tabs",
		Position = UDim2.new(0, 0, 0, 0),
		Size = UDim2.new(1, 0, 1, -138),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Parent = sidebar,
	})
	local tabLayout = Instance.new("UIListLayout")
	tabLayout.SortOrder = Enum.SortOrder.LayoutOrder
	tabLayout.Padding = UDim.new(0, 6)
	tabLayout.Parent = tabList
	make("UIPadding", {
		PaddingTop = UDim.new(0, 8),
		PaddingBottom = UDim.new(0, 8),
		PaddingLeft = UDim.new(0, 8),
		PaddingRight = UDim.new(0, 8),
		Parent = tabList,
	})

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
		TextSize = compact and 10 or 11,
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
		PlaceholderColor3 = THEMES[HollowUI.CurrentTheme].SubText,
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
	make("UIPadding", {
		PaddingLeft = UDim.new(0, 10),
		PaddingRight = UDim.new(0, 10),
		Parent = searchBox,
	})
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
	notifyLayout.Padding = UDim.new(0, 6)
	notifyLayout.Parent = notifyHolder

	local resizeGrip = make("Frame", {
		Name = "ResizeGrip",
		Active = true,
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, 0, 1, 0),
		Size = UDim2.new(0, 22, 0, 22),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ZIndex = 8,
		Parent = main,
	})
	local gripText = make("TextLabel", {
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
	mark(gripText, "SubText", "TextColor3")

	addConnection(searchBox:GetPropertyChangedSignal("Text"), function()
		applySearch(searchBox.Text)
	end)

	restoreButton = make("TextButton", {
		Name = "RestoreMenu", Text = "Hollow Hub", FontFace = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.SemiBold),
		TextSize = 13, Size = UDim2.fromOffset(112, 36), Position = UDim2.fromOffset(12, 70),
		BorderSizePixel = 0, Visible = false, Parent = gui,
	})
	mark(restoreButton, "AccentSoft", "BackgroundColor3")
	mark(restoreButton, "Text", "TextColor3")
	make("UICorner", { CornerRadius = UDim.new(0, 8), Parent = restoreButton })
	local function setMenuVisible(visible)
		if main then main.Visible = visible end
		if restoreButton then restoreButton.Visible = not visible end
	end
	addConnection(hideButton.Activated, function() setMenuVisible(false) end)
	addConnection(restoreButton.Activated, function() setMenuVisible(true) end)

	addConnection(minimizeButton.Activated, function()
		if not main then
			return
		end
		if minimized then
			minimized = false
			sidebar.Visible = true
			bodyFrame.Visible = true
			if savedWindowSize then
				tween(main, 0.25, { Size = savedWindowSize })
			end
		else
			minimized = true
			savedWindowSize = main.Size
			sidebar.Visible = false
			bodyFrame.Visible = false
			tween(main, 0.25, { Size = UDim2.new(savedWindowSize.X.Scale, savedWindowSize.X.Offset, 0, 44) })
		end
	end)

	addConnection(UserInputService.InputBegan, function(input, processed)
		if processed or HollowUI._destroyed or HollowUI._capture then
			return
		end
		if input.KeyCode == HollowUI.ToggleKey and not UserInputService:GetFocusedTextBox() then
			if main then
				setMenuVisible(not main.Visible)
			end
		end
	end)

	local dragging = false
	local dragStart = nil
	local frameStart = nil
	local dragInput = nil
	addConnection(header.InputBegan, function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = true
			dragInput = input
			dragStart = input.Position
			frameStart = main and main.Position or nil
		end
	end)
	addConnection(UserInputService.InputChanged, function(input)
		if dragging and main and dragStart and frameStart then
			if (dragInput.UserInputType == Enum.UserInputType.MouseButton1 and input.UserInputType == Enum.UserInputType.MouseMovement) or input == dragInput then
				local delta = input.Position - dragStart
				local view = getViewportSize()
				local half = main.AbsoluteSize / 2
				local x = frameStart.X.Scale * view.X + frameStart.X.Offset + delta.X
				local y = frameStart.Y.Scale * view.Y + frameStart.Y.Offset + delta.Y
				main.Position = UDim2.fromOffset(math.clamp(x, math.min(half.X, view.X/2), math.max(view.X-half.X, view.X/2)), math.clamp(y, math.min(half.Y, view.Y/2), math.max(view.Y-half.Y, view.Y/2)))
			end
		end
	end)
	addConnection(UserInputService.InputEnded, function(input)
		if input == dragInput or (dragInput and dragInput.UserInputType == Enum.UserInputType.MouseButton1 and input.UserInputType == Enum.UserInputType.MouseButton1) then
			dragging = false
			dragInput = nil
		end
	end)

	local resizing = false
	local resizeStart = nil
	local resizeSize = nil
	addConnection(resizeGrip.InputBegan, function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			resizing = true
			resizeStart = input.Position
			resizeSize = main and main.Size or nil
		end
	end)
	addConnection(UserInputService.InputChanged, function(input)
		if resizing and not minimized and main and resizeStart and resizeSize then
			if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
				local delta = input.Position - resizeStart
				local view = getViewportSize()
				local maxW, maxH = math.max(1, view.X - 16), math.max(1, view.Y - 16)
				local width = math.clamp(resizeSize.X.Offset + delta.X, math.min(340, maxW), maxW)
				local height = math.clamp(resizeSize.Y.Offset + delta.Y, math.min(260, maxH), maxH)
				main.Size = UDim2.new(0, width, 0, height)
			end
		end
	end)
	addConnection(UserInputService.InputEnded, function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			resizing = false
		end
	end)

	window = { Name = title }

	function window:AddTab(name, icon)
		local tab = { Name = name }
		local tabEntry = { Name = name, Tab = tab }

		local button = make("TextButton", {
			Name = tostring(name),
			Size = UDim2.new(1, 0, 0, 34),
			AutoButtonColor = false,
			BorderSizePixel = 0,
			FontFace = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.SemiBold),
			Text = (compact and type(icon) == "string" and icon ~= "") and "" or tostring(name),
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
		make("UIPadding", {
			PaddingLeft = UDim.new(0, type(icon) == "string" and icon ~= "" and 30 or 10),
			PaddingRight = UDim.new(0, 8),
			Parent = button,
		})
		if type(icon) == "string" and icon ~= "" then
			make("ImageLabel", {
				Name = "Icon",
				AnchorPoint = Vector2.new(0, 0.5),
				Position = UDim2.new(0, 8, 0.5, 0),
				Size = UDim2.new(0, 16, 0, 16),
				BackgroundTransparency = 1,
				BorderSizePixel = 0,
				Image = icon,
				ScaleType = Enum.ScaleType.Fit,
				Parent = button,
			})
		end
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
		holderLayout.FillDirection = compact and Enum.FillDirection.Vertical or Enum.FillDirection.Horizontal
		holderLayout.SortOrder = Enum.SortOrder.LayoutOrder
		holderLayout.Padding = UDim.new(0, 8)
		holderLayout.Parent = holder

		local columns = {}
		for _, sideName in ipairs({ "left", "right" }) do
			local column = make("Frame", {
				Name = sideName,
				Size = compact and UDim2.new(1, 0, 0, 0) or UDim2.new(0.5, -4, 0, 0),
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

		function tab:AddSection(sectionName, side)
			local parentColumn = columns[string.lower(tostring(side or "left"))] or columns.left
			local sectionFrame = make("Frame", {
				Name = "Section",
				Size = UDim2.new(1, 0, 0, 0),
				AutomaticSize = Enum.AutomaticSize.Y,
				BorderSizePixel = 0,
				LayoutOrder = #HollowUI.sections + 1,
				Parent = parentColumn,
			})
			mark(sectionFrame, "Panel", "BackgroundColor3")
			local sectionCorner = Instance.new("UICorner")
			sectionCorner.CornerRadius = UDim.new(0, 8)
			sectionCorner.Parent = sectionFrame
			local sectionStroke = make("UIStroke", { Thickness = 1, Parent = sectionFrame })
			mark(sectionStroke, "Stroke", "Color")
			local sectionLayout = Instance.new("UIListLayout")
			sectionLayout.SortOrder = Enum.SortOrder.LayoutOrder
			sectionLayout.Padding = UDim.new(0, 6)
			sectionLayout.Parent = sectionFrame
			make("UIPadding", {
				PaddingTop = UDim.new(0, 8),
				PaddingBottom = UDim.new(0, 8),
				PaddingLeft = UDim.new(0, 8),
				PaddingRight = UDim.new(0, 8),
				Parent = sectionFrame,
			})

			local titleText = make("TextLabel", {
				Name = "SectionTitle",
				Size = UDim2.new(1, 0, 0, 20),
				BackgroundTransparency = 1,
				BorderSizePixel = 0,
				FontFace = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.SemiBold),
				Text = string.upper(tostring(sectionName or "")),
				TextSize = 13,
				TextXAlignment = Enum.TextXAlignment.Left,
				LayoutOrder = 1,
				Parent = sectionFrame,
			})
			mark(titleText, "Text", "TextColor3")

			local inner = make("Frame", {
				Name = "Controls",
				Size = UDim2.new(1, 0, 0, 0),
				AutomaticSize = Enum.AutomaticSize.Y,
				BackgroundTransparency = 1,
				BorderSizePixel = 0,
				LayoutOrder = 2,
				Parent = sectionFrame,
			})
			local innerLayout = Instance.new("UIListLayout")
			innerLayout.SortOrder = Enum.SortOrder.LayoutOrder
			innerLayout.Padding = UDim.new(0, 5)
			innerLayout.Parent = inner

			local sectionEntry = { Frame = sectionFrame, Controls = {}, Count = 0 }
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
				local holderControlLayout = Instance.new("UIListLayout")
				holderControlLayout.SortOrder = Enum.SortOrder.LayoutOrder
				holderControlLayout.Padding = UDim.new(0, 4)
				holderControlLayout.Parent = controlHolder
				registerControl(sectionEntry, tabEntry, controlName, controlHolder)
				return controlHolder
			end

			local section = { Name = sectionName }

			function section:AddLabel(text)
				local controlHolder = newHolder(text)
				local label = make("TextLabel", {
					Name = "Label",
					Size = UDim2.new(1, 0, 0, 0),
					AutomaticSize = Enum.AutomaticSize.Y,
					BackgroundTransparency = 1,
					BorderSizePixel = 0,
					FontFace = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.Regular),
					Text = tostring(text or ""),
					TextSize = 12,
					TextWrapped = true,
					TextXAlignment = Enum.TextXAlignment.Left,
					Parent = controlHolder,
				})
				mark(label, "SubText", "TextColor3")
				local labelObject = {}
				labelObject.Set = function(_, newText)
					label.Text = tostring(newText or "")
				end
				labelObject.Get = function()
					return label.Text
				end
				return labelObject
			end

			function section:AddButton(text, callback)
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
				local corner = Instance.new("UICorner")
				corner.CornerRadius = UDim.new(0, 6)
				corner.Parent = button
				addConnection(button.Activated, function()
					if type(callback) == "function" then
						callback()
					end
				end)
				addConnection(button.MouseEnter, function()
					tween(button, 0.15, { BackgroundColor3 = THEMES[HollowUI.CurrentTheme].Accent })
				end)
				addConnection(button.MouseLeave, function()
					tween(button, 0.15, { BackgroundColor3 = THEMES[HollowUI.CurrentTheme].AccentSoft })
				end)
				local buttonObject = {}
				buttonObject.SetText = function(_, newText)
					button.Text = tostring(newText or "")
				end
				return buttonObject
			end

			function section:AddToggle(name, defaultValue, callback)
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
					FontFace = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.Regular),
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
				local switchEntry = mark(switch, state and "Accent" or "Input", "BackgroundColor3")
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

				local toggleObject = { _hollowToggle = true }
				local function render()
					switchEntry.Role = state and "Accent" or "Input"
					applyThemeEntry(switchEntry)
					tween(knob, 0.16, { Position = UDim2.new(0, state and 23 or 3, 0.5, 0) })
				end
				local function setValue(value, fire)
					state = value == true
					render()
					if fire and type(callback) == "function" then
						callback(state)
					end
				end
				toggleObject.Get = function()
					return state
				end
				toggleObject.Value = function(a, b, c)
					if a == toggleObject then
						setValue(b, c == true)
					else
						setValue(a, b == true)
					end
				end
				addConnection(clicker.Activated, function()
					setValue(not state, true)
				end)
				return toggleObject
			end

			function section:AddSlider(name, minimum, maximum, defaultValue, callback, step)
				local controlHolder = newHolder(name)
				local minValue = tonumber(minimum) or 0
				local maxValue = tonumber(maximum) or 1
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
					FontFace = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.Regular),
					Text = tostring(name or ""),
					TextSize = 13,
					TextXAlignment = Enum.TextXAlignment.Left,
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
					Size = UDim2.new(1, 0, 0, 14),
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

				local current = math.clamp(tonumber(defaultValue) or minValue, minValue, maxValue)
				local function formatValue(value)
					if sliderStep >= 1 then
						return tostring(math.floor(value + 0.5))
					end
					return string.format("%.2f", value)
				end
				local sliderObject = {}
				local function setValue(value, fire)
					local raw = math.clamp(tonumber(value) or current, minValue, maxValue)
					local stepped = minValue + math.floor((raw - minValue) / sliderStep + 0.5) * sliderStep
					stepped = math.clamp(stepped, minValue, maxValue)
					local changed = stepped ~= current
					current = stepped
					fill.Size = UDim2.new((current - minValue) / range, 0, 1, 0)
					valueLabel.Text = formatValue(current)
					if fire and changed and type(callback) == "function" then
						callback(current)
					end
				end
				setValue(current, false)

				local draggingSlider = false
				local function updateFromInput(input)
					local relative = (input.Position.X - bar.AbsolutePosition.X)
						/ math.max(bar.AbsoluteSize.X, 1)
					relative = math.clamp(relative, 0, 1)
					setValue(minValue + relative * range, true)
				end
				addConnection(hit.InputBegan, function(input)
					if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
						draggingSlider = true
						updateFromInput(input)
					end
				end)
				addConnection(UserInputService.InputChanged, function(input)
					if draggingSlider and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
						updateFromInput(input)
					end
				end)
				addConnection(UserInputService.InputEnded, function(input)
					if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
						draggingSlider = false
					end
				end)

				sliderObject.Get = function()
					return current
				end
				sliderObject.Value = function(a, b, c)
					if a == sliderObject then
						setValue(b, c == true)
					else
						setValue(a, b == true)
					end
				end
				return sliderObject
			end

			function section:AddDropdown(name, options, defaultValue, callback)
				local controlHolder = newHolder(name)
				local currentOptions = options or {}
				local currentValue = defaultValue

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
					FontFace = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.Regular),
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
				make("UIPadding", {
					PaddingTop = UDim.new(0, 4),
					PaddingBottom = UDim.new(0, 4),
					PaddingLeft = UDim.new(0, 4),
					PaddingRight = UDim.new(0, 4),
					Parent = list,
				})

				local dropdownObject = {}
				local function setValue(value, fire)
					currentValue = value
					valueLabel.Text = tostring(value or "")
					if fire and type(callback) == "function" then
						callback(value)
					end
				end
				local optionConnections = {}
				local function buildOptions()
					for _, connection in ipairs(optionConnections) do connection:Disconnect() end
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
						make("UIPadding", {
							PaddingLeft = UDim.new(0, 8),
							Parent = optionButton,
						})
						local selectedOption = option
						optionConnections[#optionConnections + 1] = addConnection(optionButton.Activated, function()
							list.Visible = false
							setValue(selectedOption, true)
							buildOptions()
						end)
					end
				end
				buildOptions()

				addConnection(headerButton.Activated, function()
					list.Visible = not list.Visible
				end)
				dropdownObject.Get = function()
					return currentValue
				end
				dropdownObject.Value = function(a, b, c)
					if a == dropdownObject then
						setValue(b, c == true)
						buildOptions()
					else
						setValue(a, b == true)
						buildOptions()
					end
				end
				dropdownObject.Refresh = function(a, b, c)
					if a == dropdownObject then
						currentOptions = b or {}
						if c ~= nil then
							currentValue = c
							valueLabel.Text = tostring(c or "")
						end
					else
						currentOptions = a or {}
						if b ~= nil then
							currentValue = b
							valueLabel.Text = tostring(b or "")
						end
					end
					buildOptions()
				end
				return dropdownObject
			end

			function section:AddKeybind(name, defaultKey, callback)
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
					FontFace = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.Regular),
					Text = tostring(name or ""),
					TextSize = 13,
					TextXAlignment = Enum.TextXAlignment.Left,
					Parent = row,
				})
				mark(label, "Text", "TextColor3")

				local currentKey = defaultKey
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
				local corner = Instance.new("UICorner")
				corner.CornerRadius = UDim.new(0, 6)
				corner.Parent = button
				local stroke = make("UIStroke", { Thickness = 1, Parent = button })
				mark(stroke, "Stroke", "Color")

				local function render()
					button.Text = typeof(currentKey) == "EnumItem" and currentKey.Name or tostring(currentKey or "None")
				end
				render()

				local keybindObject = {}
				keybindObject.Get = function()
					return currentKey
				end
				keybindObject.Value = function(a, b)
					local key = a
					if a == keybindObject then
						key = b
					end
					if typeof(key) == "EnumItem" and key.EnumType == Enum.KeyCode and key ~= Enum.KeyCode.Unknown then
						currentKey = key
						render()
					end
				end

				addConnection(button.Activated, function()
					if captureCancel then captureCancel() end
					button.Text = "..."
					local connection = nil
					local function cancelCapture()
						if connection then connection:Disconnect() end
						HollowUI._capture = nil
						captureCancel = nil
						render()
					end
					captureCancel = cancelCapture
					connection = UserInputService.InputBegan:Connect(function(input)
						if input.KeyCode == Enum.KeyCode.Unknown then return end
						local key = input.KeyCode
						cancelCapture()
						if key == Enum.KeyCode.Escape then return end
						currentKey = key
						render()
						if type(callback) == "function" then
							callback(key)
						end
					end)
					HollowUI._capture = connection
				end)
				return keybindObject
			end

			function section:AddInput(name, placeholder, defaultValue, callback, multiline)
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
					PlaceholderColor3 = THEMES[HollowUI.CurrentTheme].SubText,
					PlaceholderText = tostring(placeholder or ""),
					Text = tostring(defaultValue or ""),
					TextSize = isMultiline and 12 or 13,
					TextWrapped = isMultiline,
					TextXAlignment = Enum.TextXAlignment.Left,
					TextYAlignment = isMultiline and Enum.TextYAlignment.Top or Enum.TextYAlignment.Center,
					Parent = controlHolder,
				})
				mark(textBox, "Input", "BackgroundColor3")
				mark(textBox, "Text", "TextColor3")
				mark(textBox, "SubText", "PlaceholderColor3")
				make("UIPadding", {
					PaddingLeft = UDim.new(0, 8),
					PaddingRight = UDim.new(0, 8),
					PaddingTop = UDim.new(0, isMultiline and 6 or 0),
					PaddingBottom = UDim.new(0, isMultiline and 6 or 0),
					Parent = textBox,
				})
				local corner = Instance.new("UICorner")
				corner.CornerRadius = UDim.new(0, 6)
				corner.Parent = textBox
				local stroke = make("UIStroke", { Thickness = 1, Parent = textBox })
				mark(stroke, "Stroke", "Color")

				addConnection(textBox.Focused, function()
					tween(stroke, 0.15, { Color = THEMES[HollowUI.CurrentTheme].Accent })
				end)
				addConnection(textBox.FocusLost, function()
					tween(stroke, 0.1, { Color = THEMES[HollowUI.CurrentTheme].Stroke })
					if type(callback) == "function" then
						callback(textBox.Text)
					end
				end)

				local inputObject = {}
				inputObject.Get = function()
					return textBox.Text
				end
				inputObject.Set = function(a, b, c)
					local value = a
					local fire = b
					if a == inputObject then
						value = b
						fire = c
					end
					textBox.Text = tostring(value or "")
					if fire == true and type(callback) == "function" then
						callback(textBox.Text)
					end
				end
				return inputObject
			end

			return section
		end

		return tab
	end

	function window:Destroy()
		HollowUI.Destroy()
	end

	return window
end


return HollowUI
