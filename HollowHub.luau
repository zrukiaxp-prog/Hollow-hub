--!nonstrict
-- Hollow Hub | Local visual and performance dashboard
-- Intended for a LocalScript in an experience you own or develop.
-- No external loaders, private remotes, or executor-only APIs.

local function boot()
    local Players = game:GetService("Players")
    local UIS = game:GetService("UserInputService")
    local RunService = game:GetService("RunService")
    local Lighting = game:GetService("Lighting")
    local player = Players.LocalPlayer
    if not player then return end
    local playerGui = player:WaitForChild("PlayerGui", 10)
    if not playerGui then return end
    if playerGui:FindFirstChild("HollowHubVisual") then
        warn("[Hollow Hub] A session is already open.")
        return
    end

    local palette = {
        bg = Color3.fromRGB(9, 9, 12),
        panel = Color3.fromRGB(21, 17, 23),
        border = Color3.fromRGB(93, 29, 43),
        red = Color3.fromRGB(238, 49, 77),
        text = Color3.fromRGB(245, 239, 243),
        muted = Color3.fromRGB(163, 151, 161),
    }
    local state = { lowGraphics = false, stats = true, alive = true }
    local connections = {}
    local saved = {}
    local effectClasses = {
        BloomEffect = true, BlurEffect = true,
        DepthOfFieldEffect = true, SunRaysEffect = true,
    }

    local function disconnect(key)
        local c = connections[key]
        if c then c:Disconnect(); connections[key] = nil end
    end
    local function bind(key, signal, callback)
        disconnect(key)
        local c = signal:Connect(callback)
        connections[key] = c
        return c
    end
    local function create(class, properties, parent)
        local object = Instance.new(class)
        for k, v in pairs(properties) do object[k] = v end
        object.Parent = parent
        return object
    end
    local function round(object, radius)
        create("UICorner", {CornerRadius = UDim.new(0, radius)}, object)
    end
    local function stroke(object)
        create("UIStroke", {Color = palette.border, Thickness = 1}, object)
    end
    local function label(parent, text, size, pos, color, fontSize)
        return create("TextLabel", {
            BackgroundTransparency = 1, Size = size, Position = pos,
            Text = text, TextColor3 = color or palette.text,
            Font = Enum.Font.Gotham, TextSize = fontSize or 13,
            TextXAlignment = Enum.TextXAlignment.Left,
            TextTruncate = Enum.TextTruncate.AtEnd,
        }, parent)
    end
    local function button(parent, text, size, pos)
        local b = create("TextButton", {
            BackgroundColor3 = palette.panel, BorderSizePixel = 0,
            Size = size, Position = pos, Text = text,
            Font = Enum.Font.GothamBold, TextSize = 12,
            TextColor3 = palette.text, AutoButtonColor = true,
        }, parent)
        round(b, 8); stroke(b)
        return b
    end

    local function saveAndSet(object, property, value)
        local ok, original = pcall(function() return object[property] end)
        if not ok then return false end
        local record = saved[object]
        if not record then record = {}; saved[object] = record end
        if record[property] == nil then record[property] = {value = original} end
        return pcall(function() object[property] = value end)
    end
    local function restoreGraphics()
        for object, record in pairs(saved) do
            for property, entry in pairs(record) do
                pcall(function() object[property] = entry.value end)
            end
        end
        table.clear(saved)
    end
    local function processEffect(object)
        if effectClasses[object.ClassName] then
            saveAndSet(object, "Enabled", false)
        end
    end
    local function setLowGraphics(enabled)
        enabled = enabled == true
        if state.lowGraphics == enabled then return end
        state.lowGraphics = enabled
        if enabled then
            saveAndSet(Lighting, "GlobalShadows", false)
            for _, object in ipairs(Lighting:GetDescendants()) do
                processEffect(object)
            end
            bind("lightingAdded", Lighting.DescendantAdded, function(object)
                if state.lowGraphics then processEffect(object) end
            end)
            bind("lightingRemoving", Lighting.DescendantRemoving, function(object)
                local record = saved[object]
                if record then
                    for property, entry in pairs(record) do
                        pcall(function() object[property] = entry.value end)
                    end
                    saved[object] = nil
                end
            end)
        else
            disconnect("lightingAdded")
            disconnect("lightingRemoving")
            restoreGraphics()
        end
    end

    local gui = create("ScreenGui", {
        Name = "HollowHubVisual", ResetOnSpawn = false,
        IgnoreGuiInset = false, DisplayOrder = 20,
        ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
    }, playerGui)
    local window = create("Frame", {
        BackgroundColor3 = palette.bg, BorderSizePixel = 0,
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.fromScale(0.5, 0.5),
        Size = UDim2.fromOffset(370, 300),
    }, gui)
    round(window, 14); stroke(window)
    local scale = create("UIScale", {Scale = 1}, window)
    local function resize()
        local camera = workspace.CurrentCamera
        if not camera then return end
        local v = camera.ViewportSize
        scale.Scale = math.min(1, math.max(0.35, math.min((v.X - 20)/370, (v.Y - 70)/300)))
    end
    local function watchCamera()
        disconnect("viewport")
        local camera = workspace.CurrentCamera
        if camera then bind("viewport", camera:GetPropertyChangedSignal("ViewportSize"), resize) end
        resize()
    end
    bind("camera", workspace:GetPropertyChangedSignal("CurrentCamera"), watchCamera)
    watchCamera()

    local header = create("Frame", {
        BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 62), Active = true,
    }, window)
    local title = label(header, "HOLLOW HUB", UDim2.fromOffset(230, 25), UDim2.fromOffset(18, 10), palette.red, 21)
    title.Font = Enum.Font.GothamBold
    label(header, "LOCAL VISUAL CONTROL  /  1.0", UDim2.fromOffset(260, 17), UDim2.fromOffset(18, 37), palette.muted, 10)
    local hide = button(header, "−", UDim2.fromOffset(30, 30), UDim2.fromOffset(294, 13))
    local close = button(header, "×", UDim2.fromOffset(30, 30), UDim2.fromOffset(330, 13))
    local open = button(gui, "HOLLOW", UDim2.fromOffset(88, 34), UDim2.fromOffset(12, 12))
    open.Visible = false

    local body = create("Frame", {
        BackgroundColor3 = palette.panel, BorderSizePixel = 0,
        Position = UDim2.fromOffset(14, 65), Size = UDim2.fromOffset(342, 186),
    }, window)
    round(body, 10)
    label(body, "PERFORMANCE", UDim2.fromOffset(200, 20), UDim2.fromOffset(12, 10), palette.muted, 11)
    local stats = label(body, "FPS: --   |   Frame: -- ms", UDim2.fromOffset(315, 26), UDim2.fromOffset(12, 34), palette.text, 17)
    local graphicsButton = button(body, "Low graphics: OFF", UDim2.fromOffset(318, 36), UDim2.fromOffset(12, 72))
    local statsButton = button(body, "FPS monitor: ON", UDim2.fromOffset(318, 36), UDim2.fromOffset(12, 118))
    local footer = label(window, "Right Shift: hide/show  •  Local session", UDim2.fromOffset(340, 30), UDim2.fromOffset(16, 258), palette.muted, 11)

    local function updateButtons()
        graphicsButton.Text = "Low graphics: " .. (state.lowGraphics and "ON" or "OFF")
        graphicsButton.TextColor3 = state.lowGraphics and palette.red or palette.text
        statsButton.Text = "FPS monitor: " .. (state.stats and "ON" or "OFF")
        statsButton.TextColor3 = state.stats and palette.red or palette.text
        if not state.stats then stats.Text = "FPS monitor disabled" end
    end
    local function setStats(enabled)
        state.stats = enabled == true
        disconnect("fps")
        if state.stats then
            local frames, elapsed = 0, 0
            stats.Text = "FPS: --   |   Frame: -- ms"
            bind("fps", RunService.RenderStepped, function(dt)
                frames += 1
                elapsed += dt
                if elapsed >= 0.5 then
                    stats.Text = string.format("FPS: %.0f   |   Frame: %.1f ms", frames/elapsed, elapsed*1000/frames)
                    frames, elapsed = 0, 0
                end
            end)
        end
        updateButtons()
    end
    local function setVisible(visible)
        window.Visible = visible
        open.Visible = not visible
    end
    local function cleanup()
        if not state.alive then return end
        state.alive = false
        for _, connection in pairs(connections) do connection:Disconnect() end
        table.clear(connections)
        restoreGraphics()
    end
    bind("destroying", gui.Destroying, cleanup)
    bind("close", close.Activated, function() cleanup(); gui:Destroy() end)
    bind("hide", hide.Activated, function() setVisible(false) end)
    bind("open", open.Activated, function() setVisible(true) end)
    bind("graphics", graphicsButton.Activated, function() setLowGraphics(not state.lowGraphics); updateButtons() end)
    bind("statsButton", statsButton.Activated, function() setStats(not state.stats) end)
    bind("hotkey", UIS.InputBegan, function(input, processed)
        if not processed and not UIS:GetFocusedTextBox() and input.KeyCode == Enum.KeyCode.RightShift then
            setVisible(not window.Visible)
        end
    end)

    local dragInput, dragStart, startPosition
    bind("dragStart", header.InputBegan, function(input)
        if dragInput then return end
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragInput, dragStart, startPosition = input, input.Position, window.Position
        end
    end)
    bind("dragMove", UIS.InputChanged, function(input)
        if not dragInput then return end
        if input ~= dragInput and not (dragInput.UserInputType == Enum.UserInputType.MouseButton1 and input.UserInputType == Enum.UserInputType.MouseMovement) then return end
        local delta = input.Position - dragStart
        window.Position = UDim2.new(startPosition.X.Scale, startPosition.X.Offset + delta.X, startPosition.Y.Scale, startPosition.Y.Offset + delta.Y)
    end)
    bind("dragEnd", UIS.InputEnded, function(input)
        if input == dragInput then dragInput, dragStart, startPosition = nil, nil, nil end
    end)
    bind("focusLost", UIS.WindowFocusReleased, function()
        dragInput, dragStart, startPosition = nil, nil, nil
    end)
    setStats(true)
    print("[Hollow Hub] Local visual dashboard ready.")
end

boot()
