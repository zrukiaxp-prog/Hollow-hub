-- Hollow UI 3.2 | Independent UI for authorized Roblox experiences.
-- No external code downloads, executor APIs or game automation.
--
-- 3.1 keeps the 3.0 public API (create / addTab / addSection / addToggle / addButton /
-- addInput / addSelect / addSlider / addLabel / notify / setVisible / destroy / getSettings / setKey)
-- and adds: addKeybind, addColorPicker, addTextArea, select:refresh, label:set, tooltips,
-- notification stack, tab events, setValue/getValue, accent override, background image.
-- See README.md for the full reference and the list of behaviour changes.
--
-- STATUS: written without access to a Roblox runtime. Run HollowUI_Tests.client.luau in Studio.

local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")

local UI = { version = "3.2", styles = { "Crimson", "Obsidian", "Frost", "Void", "Rukia" } }

local function rgb(r, g, b) return Color3.fromRGB(r, g, b) end

local palettes = {
    Crimson = { bg = rgb(12, 8, 10), panel = rgb(18, 10, 13), card = rgb(28, 18, 22), line = rgb(110, 30, 44), accent = rgb(220, 20, 45), muted = rgb(175, 150, 158), radius = 12, nav = 220 },
    Obsidian = { bg = rgb(8, 8, 10), panel = rgb(13, 13, 17), card = rgb(22, 22, 28), line = rgb(70, 70, 85), accent = rgb(170, 35, 55), muted = rgb(155, 155, 170), radius = 5, nav = 0 },
    Frost = { bg = rgb(9, 13, 18), panel = rgb(13, 20, 28), card = rgb(22, 34, 45), line = rgb(55, 105, 135), accent = rgb(70, 180, 235), muted = rgb(155, 188, 210), radius = 16, nav = 184 },
    Void = { bg = rgb(5, 5, 9), panel = rgb(8, 7, 14), card = rgb(16, 14, 25), line = rgb(75, 55, 125), accent = rgb(135, 70, 255), muted = rgb(165, 155, 195), radius = 12, nav = 200 },
    Rukia = { bg = rgb(14, 7, 11), panel = rgb(24, 10, 18), card = rgb(38, 18, 29), line = rgb(145, 45, 80), accent = rgb(255, 45, 95), muted = rgb(210, 170, 185), radius = 12, nav = 200 },
}
local white = rgb(238, 239, 246)

local function new(class, parent, props)
    local o = Instance.new(class)
    for k, v in pairs(props or {}) do o[k] = v end
    o.Parent = parent
    return o
end

local function toKeyCode(v)
    if typeof(v) == "EnumItem" and v.EnumType == Enum.KeyCode then return v end
    if type(v) ~= "string" or v == "" then return nil end
    local ok, item = pcall(function() return Enum.KeyCode[v] end)
    if ok and typeof(item) == "EnumItem" then return item end
    return nil
end

--[[
opts: style, title, key (Enum.KeyCode), accent (Color3 | "rrggbb"), backgroundImage ("rbxassetid://..."),
      backgroundTransparency, onError(function(msg)), onDestroy(function())
]]
function UI.create(opts)
    opts = opts or {}
    local style = palettes[opts.style] and opts.style or "Crimson"
    local C = table.clone(palettes[style])
    if opts.accent ~= nil then
        local c = opts.accent
        if type(c) == "string" then
            local ok, res = pcall(Color3.fromHex, c)
            c = ok and res or nil
        end
        if typeof(c) == "Color3" then C.accent = c end
    end
    local horizontal = style == "Obsidian"
    local w = {
        connections = {}, tabs = {}, values = {}, controls = {}, dead = false,
        capturing = false, lastCaptured = nil, currentTab = nil, style = style,
        key = toKeyCode(opts.key) or Enum.KeyCode.RightShift,
    }

    local function on(signal, fn)
        local c = signal:Connect(fn)
        table.insert(w.connections, c)
        return c
    end
    local function off(c)
        c:Disconnect()
        local i = table.find(w.connections, c)
        if i then table.remove(w.connections, i) end
    end
    local function round(o, r) new("UICorner", o, { CornerRadius = UDim.new(0, r or C.radius) }) end
    local function stroke(o) new("UIStroke", o, { Color = C.line, Thickness = 1, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }) end
    local function frame(parent, props)
        local p = { BackgroundColor3 = C.card, BorderSizePixel = 0 }
        for k, v in pairs(props or {}) do p[k] = v end
        return new("Frame", parent, p)
    end
    local function text(parent, value, size, props)
        local p = { Text = tostring(value), TextSize = size or 14, TextColor3 = white, BackgroundTransparency = 1, FontFace = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.Regular), TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd }
        for k, v in pairs(props or {}) do p[k] = v end
        return new("TextLabel", parent, p)
    end
    local function button(parent, value, props)
        local p = { Text = tostring(value), TextColor3 = white, TextSize = 13, FontFace = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.Medium), BackgroundColor3 = C.card, BorderSizePixel = 0 }
        for k, v in pairs(props or {}) do p[k] = v end
        local o = new("TextButton", parent, p)
        round(o, 7)
        return o
    end
    local function list(parent, gap)
        return new("UIListLayout", parent, { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, gap or 8) })
    end
    local function pad(parent, n)
        new("UIPadding", parent, { PaddingLeft = UDim.new(0, n), PaddingRight = UDim.new(0, n), PaddingTop = UDim.new(0, n), PaddingBottom = UDim.new(0, n) })
    end
    local function invoke(fn, ...)
        if type(fn) == "function" then
            local ok, err = pcall(fn, ...)
            if not ok then
                warn("HollowUI:", err)
                if type(opts.onError) == "function" then pcall(opts.onError, tostring(err)) end
            end
        end
    end

    local player = assert(Players.LocalPlayer, "Use a LocalScript")
    -- IgnoreGuiInset = true keeps AbsolutePosition and Position in the same coordinate space
    -- (3.0 mixed them in fit(); see README "Behaviour changes").
    local gui = new("ScreenGui", player:WaitForChild("PlayerGui"), { Name = "HollowUI", ResetOnSpawn = false, DisplayOrder = 20, IgnoreGuiInset = true, ZIndexBehavior = Enum.ZIndexBehavior.Sibling })
    local root = frame(gui, { BackgroundColor3 = C.bg, Size = UDim2.fromOffset(900, 590), Position = UDim2.fromScale(.5, .5), AnchorPoint = Vector2.new(.5, .5), ClipsDescendants = true })
    round(root, 16)
    stroke(root)
    if type(opts.backgroundImage) == "string" and opts.backgroundImage ~= "" then
        new("ImageLabel", root, { Name = "Background", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Image = opts.backgroundImage, ImageTransparency = opts.backgroundTransparency or .8, ScaleType = Enum.ScaleType.Crop, ZIndex = 0 })
    end
    local head = frame(root, { BackgroundColor3 = C.panel, Size = UDim2.new(1, 0, 0, 64), Active = true })
    frame(head, { BackgroundColor3 = C.accent, Size = UDim2.fromOffset(4, 64) })
    local hasPortrait = type(opts.backgroundImage) == "string" and opts.backgroundImage ~= ""
    local titleInset = hasPortrait and 166 or 110
    if hasPortrait then
        local portrait = new("ImageLabel", head, { Name = "Portrait", BackgroundTransparency = 1, Size = UDim2.fromOffset(42, 42), Position = UDim2.new(1, -132, 0, 11), Image = opts.backgroundImage, ScaleType = Enum.ScaleType.Crop })
        round(portrait, 7)
        stroke(portrait)
    end
    text(head, opts.title or "HOLLOW HUB", 20, { FontFace = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.Bold), Position = UDim2.fromOffset(18, 8), Size = UDim2.new(1, -titleInset, 0, 26) })
    text(head, string.upper(style) .. "  /  UI " .. UI.version, 10, { TextColor3 = C.muted, Position = UDim2.fromOffset(18, 36), Size = UDim2.new(1, -titleInset, 0, 18) })
    local hide = button(head, "–", { Size = UDim2.fromOffset(32, 32), Position = UDim2.new(1, -80, 0, 14) })
    local close = button(head, "×", { Size = UDim2.fromOffset(32, 32), Position = UDim2.new(1, -40, 0, 14) })
    local nav = new("ScrollingFrame", root, { BackgroundColor3 = C.panel, BorderSizePixel = 0, Position = UDim2.fromOffset(0, 64), Size = horizontal and UDim2.new(1, 0, 0, 50) or UDim2.new(0, C.nav, 1, -64), CanvasSize = UDim2.new(), AutomaticCanvasSize = horizontal and Enum.AutomaticSize.X or Enum.AutomaticSize.Y, ScrollingDirection = horizontal and Enum.ScrollingDirection.X or Enum.ScrollingDirection.Y, ScrollBarThickness = 3 })
    pad(nav, 8)
    local nl = list(nav, 6)
    if horizontal then nl.FillDirection = Enum.FillDirection.Horizontal end
    local body = frame(root, { BackgroundTransparency = 1, Position = UDim2.fromOffset(C.nav, horizontal and 114 or 64), Size = UDim2.new(1, -C.nav, 1, -(horizontal and 114 or 64)) })
    local search = new("TextBox", body, { Text = "", PlaceholderText = "Buscar ajustes...", ClearTextOnFocus = false, TextColor3 = white, PlaceholderColor3 = C.muted, TextSize = 13, FontFace = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.Regular), BackgroundColor3 = C.panel, BorderSizePixel = 0, Position = UDim2.fromOffset(16, 12), Size = UDim2.new(1, -32, 0, 34) })
    round(search, 7)
    stroke(search)
    local resize = button(root, "↘", { Size = UDim2.fromOffset(22, 22), Position = UDim2.new(1, -25, 1, -25), ZIndex = 8, Active = true })
    local restore = button(gui, "HOLLOW", { Size = UDim2.fromOffset(92, 34), Position = UDim2.fromOffset(10, 46), Visible = false })

    function w:setVisible(v)
        if self.dead then return end
        root.Visible = v == true
        restore.Visible = not root.Visible
    end
    function w:isVisible() return not self.dead and root.Visible end
    function w:destroy()
        if self.dead then return end
        self.dead = true
        for _, c in ipairs(self.connections) do c:Disconnect() end
        table.clear(self.connections)
        table.clear(self.controls)
        gui:Destroy()
        invoke(opts.onDestroy)
    end
    function w:getSettings() return table.clone(self.values) end
    function w:setKey(key)
        local kc = toKeyCode(key)
        if kc then self.key = kc return true end
        return false
    end
    function w:getControl(id) return self.controls[id] end
    function w:getValue(id) return self.values[id] end
    -- Sets a control by id. emit=true also runs the control's callback.
    function w:setValue(id, value, emit)
        local c = self.controls[id]
        if not c or not c.set then return false end
        local r = c:set(value, emit == true)
        if r == nil then return true end
        return r
    end
    function w:selectTab(name)
        for _, t in ipairs(self.tabs) do
            if t.name == tostring(name) then t.select() return true end
        end
        return false
    end

    -- Drag / resize --------------------------------------------------------
    local drag
    local function fit()
        local v = gui.AbsoluteSize
        if v.X < 1 or v.Y < 1 then return end
        local size = root.AbsoluteSize
        local a = math.max(1, v.X - 12)
        local b = math.max(1, v.Y - 12)
        local width = math.clamp(size.X, math.min(420, a), a)
        local height = math.clamp(size.Y, math.min(320, b), b)
        local p = root.AbsolutePosition + size / 2
        root.Size = UDim2.fromOffset(width, height)
        root.Position = UDim2.fromOffset(math.clamp(p.X, width / 2, v.X - width / 2), math.clamp(p.Y, height / 2, v.Y - height / 2))
        if not horizontal then
            local n = math.min(C.nav, math.max(85, math.floor(width * .25)))
            nav.Size = UDim2.new(0, n, 1, -64)
            body.Position = UDim2.fromOffset(n, 64)
            body.Size = UDim2.new(1, -n, 1, -64)
        end
    end
    local function begin(i, mode)
        if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
            drag = { input = i, mode = mode, start = Vector2.new(i.Position.X, i.Position.Y), pos = root.AbsolutePosition + root.AbsoluteSize / 2, size = root.AbsoluteSize }
        end
    end
    on(head.InputBegan, function(i) begin(i, "move") end)
    on(resize.InputBegan, function(i) begin(i, "resize") end)
    on(UIS.InputChanged, function(i)
        if not drag or (i ~= drag.input and i.UserInputType ~= Enum.UserInputType.MouseMovement) then return end
        local d = Vector2.new(i.Position.X, i.Position.Y) - drag.start
        if drag.mode == "move" then
            local p = drag.pos + d
            root.Position = UDim2.fromOffset(p.X, p.Y)
        else
            local s = drag.size + d
            root.Size = UDim2.fromOffset(math.max(1, s.X), math.max(1, s.Y))
        end
        fit()
    end)
    on(UIS.InputEnded, function(i) if drag and i == drag.input then drag = nil end end)
    on(UIS.WindowFocusReleased, function() drag = nil end)
    on(gui:GetPropertyChangedSignal("AbsoluteSize"), fit)
    task.defer(function() if not w.dead then fit() end end)
    on(hide.Activated, function() w:setVisible(false) end)
    on(close.Activated, function() w:destroy() end)
    on(restore.Activated, function() w:setVisible(true) end)
    on(UIS.InputBegan, function(i, processed)
        if processed or w.capturing or UIS:GetFocusedTextBox() then return end
        if i == w.lastCaptured then return end
        if i.KeyCode == w.key then w:setVisible(not root.Visible) end
    end)

    -- Notifications (stack of up to 4) ------------------------------------
    local toasts = new("Frame", gui, { Name = "Toasts", BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -12, 1, -12), Size = UDim2.fromOffset(280, 360) })
    local tl = list(toasts, 6)
    tl.VerticalAlignment = Enum.VerticalAlignment.Bottom
    tl.HorizontalAlignment = Enum.HorizontalAlignment.Right
    local serial = 0
    function w:notify(title, message, seconds)
        if self.dead then return end
        serial += 1
        local card = frame(toasts, { Size = UDim2.fromOffset(280, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = serial })
        round(card)
        stroke(card)
        pad(card, 8)
        text(card, tostring(title) .. "\n" .. tostring(message), 13, { Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, TextWrapped = true, TextTruncate = Enum.TextTruncate.None })
        local cards = {}
        for _, c in ipairs(toasts:GetChildren()) do
            if c:IsA("Frame") then table.insert(cards, c) end
        end
        table.sort(cards, function(a, b) return a.LayoutOrder < b.LayoutOrder end)
        while #cards > 4 do table.remove(cards, 1):Destroy() end
        task.delay(math.clamp(tonumber(seconds) or 3, 1, 15), function()
            if card.Parent then card:Destroy() end
        end)
    end

    -- Tooltip (hover; not available on touch-only devices) -------------------
    local tip = text(gui, "", 12, { BackgroundColor3 = C.panel, BackgroundTransparency = 0, Size = UDim2.fromOffset(240, 0), AutomaticSize = Enum.AutomaticSize.Y, TextWrapped = true, TextTruncate = Enum.TextTruncate.None, Visible = false, ZIndex = 50 })
    round(tip, 6)
    stroke(tip)
    pad(tip, 6)
    local function attachTip(r, message)
        if type(message) ~= "string" or message == "" then return end
        on(r.MouseEnter, function()
            tip.Text = message
            local p = r.AbsolutePosition - gui.AbsolutePosition
            tip.Position = UDim2.fromOffset(math.max(4, p.X), p.Y + r.AbsoluteSize.Y + 4)
            tip.Visible = true
        end)
        on(r.MouseLeave, function() tip.Visible = false end)
    end

    -- Search ---------------------------------------------------------------
    local function filter()
        local q = search.Text:lower()
        for _, t in ipairs(w.tabs) do
            for _, s in ipairs(t.sections) do
                local match = false
                for _, r in ipairs(s.rows) do
                    local show = q == "" or (t.name .. " " .. s.name .. " " .. r.name):lower():find(q, 1, true) ~= nil
                    r.object.Visible = show
                    match = match or show
                end
                s.object.Visible = match or q == ""
            end
        end
    end
    on(search:GetPropertyChangedSignal("Text"), filter)

    -- Shared horizontal bar (used by the colour picker) -------------------
    local function makeBar(parent, y, onFraction)
        local track = button(parent, "", { Position = UDim2.fromOffset(0, y), Size = UDim2.new(1, 0, 0, 14), BackgroundColor3 = C.bg, Active = true })
        local fill = frame(track, { Size = UDim2.fromScale(0, 1), BackgroundColor3 = C.accent })
        round(fill, 6)
        local held
        local function update(i)
            if track.AbsoluteSize.X > 0 then
                onFraction(math.clamp((i.Position.X - track.AbsolutePosition.X) / track.AbsoluteSize.X, 0, 1))
            end
        end
        on(track.InputBegan, function(i)
            if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
                held = i
                update(i)
            end
        end)
        on(UIS.InputChanged, function(i)
            if held and (i == held or i.UserInputType == Enum.UserInputType.MouseMovement) then update(i) end
        end)
        on(UIS.InputEnded, function(i) if i == held then held = nil end end)
        on(UIS.WindowFocusReleased, function() held = nil end)
        return function(f) fill.Size = UDim2.fromScale(f, 1) end
    end

    -- Tabs -----------------------------------------------------------------
    function w:addTab(name, description)
        local t = { name = tostring(name), sections = {}, listeners = {} }
        local navButton = button(nav, name, { Size = horizontal and UDim2.fromOffset(110, 32) or UDim2.new(1, 0, 0, 40), LayoutOrder = #w.tabs + 1, TextTruncate = Enum.TextTruncate.AtEnd })
        local page = new("ScrollingFrame", body, { BackgroundTransparency = 1, BorderSizePixel = 0, Position = UDim2.fromOffset(0, 54), Size = UDim2.new(1, 0, 1, -58), CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollBarThickness = 3, Visible = false })
        pad(page, 16)
        list(page, 12)
        t.page = page
        t.nav = navButton
        local hero = frame(page, { Size = UDim2.new(1, 0, 0, 86), BackgroundColor3 = C.panel, LayoutOrder = -1 })
        round(hero)
        stroke(hero)
        text(hero, name, 24, { FontFace = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.Bold), Position = UDim2.fromOffset(16, 10), Size = UDim2.new(1, -32, 0, 30) })
        text(hero, description or "Configuración y preferencias", 12, { TextColor3 = C.muted, Position = UDim2.fromOffset(16, 48), Size = UDim2.new(1, -32, 0, 24) })
        local columns = frame(page, { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y })
        list(columns, 10).FillDirection = Enum.FillDirection.Horizontal
        local left = frame(columns, { BackgroundTransparency = 1, Size = UDim2.new(.5, -5, 0, 0), AutomaticSize = Enum.AutomaticSize.Y })
        list(left, 10)
        local right = frame(columns, { BackgroundTransparency = 1, Size = UDim2.new(.5, -5, 0, 0), AutomaticSize = Enum.AutomaticSize.Y })
        list(right, 10)

        local function selectTab()
            for _, other in ipairs(w.tabs) do
                other.page.Visible = other == t
                other.nav.BackgroundColor3 = other == t and C.accent or C.card
                other.nav.TextColor3 = other == t and C.bg or white
            end
            w.currentTab = t.name
            for _, fn in ipairs(t.listeners) do invoke(fn, t.name) end
        end
        t.select = selectTab
        function t:onSelected(fn) table.insert(self.listeners, fn) end
        table.insert(w.tabs, t)
        on(navButton.Activated, selectTab)
        if #w.tabs == 1 then selectTab() end

        function t:addSection(sectionName, side)
            local s = { name = tostring(sectionName), rows = {} }
            local card = frame(side == "right" and right or left, { Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y })
            round(card)
            stroke(card)
            pad(card, 10)
            list(card, 8)
            text(card, sectionName, 14, { TextColor3 = C.accent, FontFace = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.Bold), Size = UDim2.new(1, 0, 0, 25), LayoutOrder = -1 })
            s.object = card
            table.insert(t.sections, s)

            local function row(rowName, height)
                local r = frame(card, { Size = UDim2.new(1, 0, 0, height or 40), BackgroundTransparency = 1, LayoutOrder = #s.rows + 1 })
                table.insert(s.rows, { object = r, name = tostring(rowName) })
                return r
            end
            local function store(id, value, fn, emit)
                w.values[id] = value
                if emit then invoke(fn, value) end
            end
            local function claim(id)
                assert(type(id) == "string" and id ~= "", "Control id must be a non-empty string")
                assert(w.controls[id] == nil, "Duplicate control id: " .. id)
            end
            local function register(id, control, r, o)
                w.controls[id] = control
                if o and o.tooltip then attachTip(r, o.tooltip) end
                return control
            end

            function s:addLabel(value, height)
                local r = row(value, height or 36)
                local label = text(r, value, 12, { TextColor3 = C.muted, Size = UDim2.fromScale(1, 1), TextWrapped = true, TextTruncate = Enum.TextTruncate.None })
                local control = {}
                function control:set(v) label.Text = tostring(v) end
                function control:get() return label.Text end
                return control
            end

            function s:addToggle(id, name, initial, fn, o)
                claim(id)
                local r = row(name, 42)
                text(r, name, 13, { Size = UDim2.new(1, -62, 1, 0) })
                local b = button(r, "", { Size = UDim2.fromOffset(55, 26), Position = UDim2.new(1, -55, .5, -13) })
                local control = {}
                local value
                function control:set(v, emit)
                    value = v == true
                    b.Text = value and "ON" or "OFF"
                    b.BackgroundColor3 = value and C.accent or C.bg
                    b.TextColor3 = value and C.bg or white
                    store(id, value, fn, emit)
                end
                function control:get() return value end
                control:set(initial, false)
                on(b.Activated, function() control:set(not value, true) end)
                return register(id, control, r, o)
            end

            function s:addButton(name, fn, o)
                local r = row(name, 36)
                local b = button(r, name, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.panel })
                on(b.Activated, function() invoke(fn) end)
                if o and o.tooltip then attachTip(r, o.tooltip) end
                return b
            end

            function s:addInput(id, name, initial, fn, o)
                claim(id)
                local multi = o ~= nil and o.multiline == true
                local r = row(name, multi and 150 or 66)
                text(r, name, 12, { Size = UDim2.new(1, 0, 0, 20) })
                local b = new("TextBox", r, { Text = tostring(initial or ""), TextColor3 = white, TextSize = 13, FontFace = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.Regular), ClearTextOnFocus = false, BackgroundColor3 = C.bg, BorderSizePixel = 0, Position = UDim2.fromOffset(0, 25), Size = UDim2.new(1, 0, 0, multi and 118 or 32), MultiLine = multi, TextWrapped = multi, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = multi and Enum.TextYAlignment.Top or Enum.TextYAlignment.Center, PlaceholderText = (o and o.placeholder) or "", PlaceholderColor3 = C.muted })
                round(b, 6)
                stroke(b)
                pad(b, 6)
                local control = {}
                function control:set(v, emit)
                    b.Text = tostring(v or "")
                    store(id, b.Text, fn, emit)
                end
                function control:get() return b.Text end
                control:set(initial, false)
                on(b.FocusLost, function() store(id, b.Text, fn, true) end)
                return register(id, control, r, o)
            end

            function s:addTextArea(id, name, initial, fn, o)
                local merged = { multiline = true }
                for k, v in pairs(o or {}) do merged[k] = v end
                return s:addInput(id, name, initial, fn, merged)
            end

            function s:addSelect(id, name, choices, initial, fn, o)
                claim(id)
                assert(type(choices) == "table" and #choices > 0, "Expected choices")
                local r = row(name, 64)
                text(r, name, 12, { Size = UDim2.new(1, 0, 0, 20) })
                local b = button(r, "", { Position = UDim2.fromOffset(0, 24), Size = UDim2.new(1, 0, 0, 32), BackgroundColor3 = C.bg })
                local menu = frame(r, { Position = UDim2.fromOffset(0, 60), Size = UDim2.new(1, 0, 0, 0), Visible = false, BackgroundTransparency = 1 })
                list(menu, 3)
                local items = {}
                local value
                local expanded = false
                local control = {}
                local function expand(v)
                    expanded = v
                    menu.Visible = v
                    menu.Size = UDim2.new(1, 0, 0, #choices * 30)
                    r.Size = UDim2.new(1, 0, 0, v and 66 + #choices * 30 or 64)
                    b.Text = tostring(value) .. (v and "  ▴" or "  ▾")
                end
                local function build()
                    for _, it in ipairs(items) do
                        off(it.conn)
                        it.button:Destroy()
                    end
                    table.clear(items)
                    for _, choice in ipairs(choices) do
                        local option = choice
                        local item = button(menu, tostring(option), { Size = UDim2.new(1, 0, 0, 27), BackgroundColor3 = C.panel })
                        table.insert(items, { button = item, conn = on(item.Activated, function() control:set(option, true) end) })
                    end
                end
                function control:set(v, emit)
                    if not table.find(choices, v) then return false end
                    value = v
                    expand(false)
                    store(id, value, fn, emit)
                    return true
                end
                function control:get() return value end
                -- Replaces the choices. Keeps `preferred` (or the current value) if still present, else the first choice.
                -- Does not run the callback; returns true when the selected value changed.
                function control:refresh(newChoices, preferred)
                    assert(type(newChoices) == "table" and #newChoices > 0, "Expected choices")
                    choices = newChoices
                    build()
                    local nextValue = table.find(choices, preferred) and preferred or (table.find(choices, value) and value or choices[1])
                    local changed = nextValue ~= value
                    value = nextValue
                    expand(false)
                    store(id, value, fn, false)
                    return changed
                end
                value = table.find(choices, initial) and initial or choices[1]
                build()
                expand(false)
                store(id, value, fn, false)
                on(b.Activated, function() expand(not expanded) end)
                return register(id, control, r, o)
            end

            function s:addSlider(id, name, lo, hi, initial, fn, o)
                claim(id)
                assert(type(lo) == "number" and type(hi) == "number" and hi > lo, "Invalid slider")
                local step = (o and tonumber(o.step)) or 1
                assert(step > 0, "Invalid slider step")
                local r = row(name, 58)
                text(r, name, 12, { Size = UDim2.new(1, -46, 0, 20) })
                local number = text(r, "", 12, { Position = UDim2.new(1, -44, 0, 0), Size = UDim2.fromOffset(44, 20), TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = C.muted })
                local track = button(r, "", { Position = UDim2.fromOffset(0, 30), Size = UDim2.new(1, 0, 0, 14), BackgroundColor3 = C.bg, Active = true })
                local fill = frame(track, { Size = UDim2.fromScale(0, 1), BackgroundColor3 = C.accent })
                round(fill, 6)
                local control = {}
                local value
                local held
                function control:set(v, emit)
                    local x = math.clamp(lo + math.floor(((tonumber(v) or lo) - lo) / step + .5) * step, lo, hi)
                    x = tonumber(string.format("%.6g", x))
                    local changed = x ~= value
                    value = x
                    number.Text = tostring(x)
                    fill.Size = UDim2.fromScale((x - lo) / (hi - lo), 1)
                    store(id, x, fn, emit and changed)
                end
                function control:get() return value end
                local function update(i)
                    if track.AbsoluteSize.X > 0 then
                        control:set(lo + (hi - lo) * math.clamp((i.Position.X - track.AbsolutePosition.X) / track.AbsoluteSize.X, 0, 1), true)
                    end
                end
                on(track.InputBegan, function(i)
                    if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
                        held = i
                        update(i)
                    end
                end)
                on(UIS.InputChanged, function(i)
                    if held and (i == held or i.UserInputType == Enum.UserInputType.MouseMovement) then update(i) end
                end)
                on(UIS.InputEnded, function(i) if i == held then held = nil end end)
                on(UIS.WindowFocusReleased, function() held = nil end)
                control:set(initial, false)
                return register(id, control, r, o)
            end

            -- Key capture. Click, press a key (Esc cancels, Backspace clears). Value is stored as the KeyCode name.
            -- The callback receives an Enum.KeyCode or nil. Touch devices cannot capture keys (use on-screen buttons).
            function s:addKeybind(id, name, initial, fn, o)
                claim(id)
                local r = row(name, 42)
                text(r, name, 13, { Size = UDim2.new(1, -112, 1, 0) })
                local b = button(r, "", { Size = UDim2.fromOffset(104, 26), Position = UDim2.new(1, -104, .5, -13), BackgroundColor3 = C.bg })
                local value
                local listening = false
                local control = {}
                local function show() b.Text = listening and "..." or (value and value.Name or "None") end
                function control:set(v, emit)
                    local kc = toKeyCode(v)
                    if v ~= nil and v ~= "" and not kc then return false end
                    value = kc
                    listening = false
                    w.capturing = false
                    show()
                    w.values[id] = kc and kc.Name or ""
                    if emit then invoke(fn, kc) end
                    return true
                end
                function control:get() return value end
                control:set(initial, false)
                on(b.Activated, function()
                    listening = true
                    w.capturing = true
                    show()
                end)
                on(UIS.InputBegan, function(i)
                    if not listening then return end
                    if i.UserInputType ~= Enum.UserInputType.Keyboard and i.UserInputType ~= Enum.UserInputType.Gamepad1 then return end
                    w.lastCaptured = i
                    if i.KeyCode == Enum.KeyCode.Escape then
                        listening = false
                        w.capturing = false
                        show()
                    elseif i.KeyCode == Enum.KeyCode.Backspace then
                        control:set(nil, true)
                    elseif i.KeyCode ~= Enum.KeyCode.Unknown then
                        control:set(i.KeyCode, true)
                    end
                end)
                on(UIS.WindowFocusReleased, function()
                    if listening then
                        listening = false
                        w.capturing = false
                        show()
                    end
                end)
                return register(id, control, r, o)
            end

            -- HSV colour picker with hex field. Stored value: hex string without '#'. Callback receives a Color3.
            function s:addColorPicker(id, name, initial, fn, o)
                claim(id)
                local r = row(name, 124)
                text(r, name, 13, { Size = UDim2.new(1, -52, 0, 22) })
                local swatch = frame(r, { Size = UDim2.fromOffset(40, 20), Position = UDim2.new(1, -40, 0, 1) })
                round(swatch, 5)
                stroke(swatch)
                local hex = new("TextBox", r, { Text = "", TextColor3 = white, TextSize = 12, Font = Enum.Font.Code, ClearTextOnFocus = false, BackgroundColor3 = C.bg, BorderSizePixel = 0, Position = UDim2.fromOffset(0, 96), Size = UDim2.new(1, 0, 0, 26), PlaceholderText = "rrggbb", PlaceholderColor3 = C.muted })
                round(hex, 6)
                stroke(hex)
                local hue, sat, val = 0, 0, 1
                local color = Color3.new(1, 1, 1)
                local control = {}
                local setH, setS, setV
                local function commit(emit, exact)
                    color = exact or Color3.fromHSV(hue, sat, val)
                    swatch.BackgroundColor3 = color
                    hex.Text = color:ToHex()
                    setH(hue)
                    setS(sat)
                    setV(val)
                    w.values[id] = color:ToHex()
                    if emit then invoke(fn, color) end
                end
                setH = makeBar(r, 28, function(f) hue = f commit(true) end)
                setS = makeBar(r, 50, function(f) sat = f commit(true) end)
                setV = makeBar(r, 72, function(f) val = f commit(true) end)
                function control:set(v, emit)
                    local c = v
                    if type(v) == "string" then
                        local ok, res = pcall(Color3.fromHex, v)
                        c = ok and res or nil
                    end
                    if typeof(c) ~= "Color3" then return false end
                    hue, sat, val = c:ToHSV()
                    commit(emit, c)
                    return true
                end
                function control:get() return color end
                on(hex.FocusLost, function()
                    if not control:set(hex.Text, true) then hex.Text = color:ToHex() end
                end)
                control:set(initial or Color3.new(1, 1, 1), false)
                return register(id, control, r, o)
            end

            return s
        end
        return t
    end
    return w
end

return UI
