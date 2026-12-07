--[[
HollowUI 3.1 test bench. Put in StarterPlayerScripts as a LocalScript (disable HollowHub while testing),
with ReplicatedStorage.HollowUI present. Results print to Output. Nothing here was run by the author.
Manual checks that cannot be automated are listed at the end of the output.
]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Stats = game:GetService("Stats")
local UI = require(ReplicatedStorage:WaitForChild("HollowUI"))
local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")

local results = {}
local function check(name, cond, detail)
    table.insert(results, { name = name, pass = cond == true, detail = detail })
end
local function guiCount()
    local n = 0
    for _, c in ipairs(playerGui:GetChildren()) do
        if c.Name == "HollowUI" then n += 1 end
    end
    return n
end
local function findLabel(root, value)
    for _, d in ipairs(root:GetDescendants()) do
        if d:IsA("TextLabel") and d.Text == value then return d end
    end
end

for _, style in ipairs(UI.styles) do
    local p = style .. ": "
    local errors, fired = {}, {}
    local w = UI.create({ style = style, title = "TEST", onError = function(e) table.insert(errors, e) end })
    check(p .. "window created", w ~= nil and guiCount() == 1)
    local t1, t2 = w:addTab("Alpha"), w:addTab("Beta")
    local left, right = t1:addSection("Left", "left"), t1:addSection("Right", "right")
    local b2 = t2:addSection("B", "left")

    local tg = left:addToggle("tg", "Toggle", false, function(v) fired.tg = v end, { tooltip = "tip" })
    tg:set(true, true)
    check(p .. "toggle set/emit/values", tg:get() == true and fired.tg == true and w.values.tg == true)
    tg:set(false, false)
    check(p .. "toggle set without emit", fired.tg == true and w.values.tg == false)

    local sl = left:addSlider("sl", "Slider", 0, 10, 5, function(v) fired.sl = v end)
    sl:set(20, true)
    check(p .. "slider clamps high", sl:get() == 10 and fired.sl == 10)
    sl:set(3.4, false)
    check(p .. "slider rounds to step 1", sl:get() == 3)
    local sl2 = left:addSlider("sl2", "Step", 0, 1, 0.5, nil, { step = 0.25 })
    sl2:set(0.6, false)
    check(p .. "slider custom step", sl2:get() == 0.5)

    local inp = left:addInput("inp", "Input", "x", function(v) fired.inp = v end)
    inp:set("hello", true)
    check(p .. "input set/get", inp:get() == "hello" and fired.inp == "hello")
    local ta = left:addTextArea("ta", "Area", "a\nb")
    check(p .. "textarea multiline", ta:get() == "a\nb")

    local sel = right:addSelect("sel", "Select", { "a", "b", "c" }, "a", function(v) fired.sel = v end)
    sel:set("b", true)
    check(p .. "select set/emit", sel:get() == "b" and fired.sel == "b")
    check(p .. "select rejects unknown", sel:set("zzz", true) == false and sel:get() == "b")
    local changed = sel:refresh({ "x", "y" }, "y")
    check(p .. "select refresh keeps preferred", sel:get() == "y" and changed == true and w.values.sel == "y")
    sel:refresh({ "p" })
    check(p .. "select refresh falls back to first", sel:get() == "p")

    local kb = right:addKeybind("kb", "Key", Enum.KeyCode.F, function(k) fired.kb = k end)
    check(p .. "keybind initial", kb:get() == Enum.KeyCode.F and w.values.kb == "F")
    kb:set("G", true)
    check(p .. "keybind set by name", kb:get() == Enum.KeyCode.G and fired.kb == Enum.KeyCode.G)
    check(p .. "keybind rejects invalid", kb:set("NotAKey", false) == false and kb:get() == Enum.KeyCode.G)
    kb:set(nil, true)
    check(p .. "keybind clear", kb:get() == nil and w.values.kb == "")

    local cp = right:addColorPicker("cp", "Color", "ff0000", function(c) fired.cp = c end)
    check(p .. "colour initial", cp:get():ToHex() == "ff0000")
    cp:set("00ff00", true)
    check(p .. "colour set hex", cp:get():ToHex() == "00ff00" and w.values.cp == "00ff00" and fired.cp ~= nil)
    check(p .. "colour rejects invalid", cp:set("zzz", false) == false)

    local lb = right:addLabel("hi")
    lb:set("changed")
    check(p .. "label set/get", lb:get() == "changed")
    local btnPressed = false
    local btn = right:addButton("Press", function() btnPressed = true end)
    check(p .. "button created", btn ~= nil and btn:IsA("TextButton"))

    local dupOk = pcall(function() left:addToggle("tg", "Dup", false) end)
    check(p .. "duplicate id rejected", dupOk == false)

    check(p .. "setValue/getValue", w:setValue("tg", true, false) == true and w:getValue("tg") == true and w:setValue("nope", 1) == false)
    local seen
    t2:onSelected(function(n) seen = n end)
    check(p .. "selectTab + listener", w:selectTab("Beta") == true and w.currentTab == "Beta" and seen == "Beta")
    check(p .. "selectTab unknown", w:selectTab("Missing") == false)

    w:notify("t", "m", 1)
    for i = 1, 6 do w:notify("n" .. i, "stack", 1) end
    local gui = playerGui:FindFirstChild("HollowUI")
    local toasts = gui and gui:FindFirstChild("Toasts")
    local cards = 0
    if toasts then
        for _, c in ipairs(toasts:GetChildren()) do
            if c:IsA("Frame") then cards += 1 end
        end
    end
    check(p .. "notification stack capped at 4", cards <= 4 and cards > 0, "cards=" .. cards)

    -- search filter (needs one frame for property-changed signals)
    w:selectTab("Alpha")
    local box
    for _, d in ipairs(gui:GetDescendants()) do
        if d:IsA("TextBox") and d.PlaceholderText == "Buscar ajustes..." then box = d end
    end
    if box then
        box.Text = "toggle"
        task.wait(0.15)
        local lt, ls = findLabel(gui, "Toggle"), findLabel(gui, "Slider")
        check(p .. "search hides non-matching rows", lt and ls and lt.Parent.Visible == true and ls.Parent.Visible == false)
        box.Text = ""
        task.wait(0.15)
        check(p .. "search clear restores rows", ls and ls.Parent.Visible == true)
    else
        check(p .. "search box found", false)
    end

    w:setVisible(false)
    check(p .. "hide", w:isVisible() == false)
    w:setVisible(true)
    check(p .. "show", w:isVisible() == true)
    check(p .. "setKey valid/invalid", w:setKey("F4") == true and w:setKey("Bogus") == false)

    local before = #w.connections
    local destroyed = false
    -- replace via destroy and verify cleanup
    w:destroy()
    check(p .. "destroy clears connections", before > 0 and #w.connections == 0 and w.dead == true)
    check(p .. "destroy removes ScreenGui", guiCount() == 0)
    check(p .. "no callback errors", #errors == 0, table.concat(errors, " | "))
    check(p .. "destroy is idempotent", pcall(function() w:destroy() end))
end

-- Theme/lifecycle stress: create/destroy 25 windows, GUI count must return to 0
local mem0 = Stats:GetTotalMemoryUsageMb()
for i = 1, 25 do
    local w = UI.create({ style = UI.styles[(i % #UI.styles) + 1] })
    local t = w:addTab("T")
    local s = t:addSection("S", "left")
    s:addToggle("a", "A", false)
    s:addSelect("b", "B", { "1", "2" }, "1")
    w:destroy()
end
check("25 create/destroy cycles leave no ScreenGui", guiCount() == 0)
local mem1 = Stats:GetTotalMemoryUsageMb()

-- Report
local passed = 0
for _, r in ipairs(results) do
    if r.pass then passed += 1 else warn("FAIL  " .. r.name .. (r.detail and (" | " .. r.detail) or "")) end
end
print(string.format("HollowUI %s tests: %d/%d passed", UI.version, passed, #results))
print(string.format("Memory before/after stress (informational, not a pass/fail): %.1f MB / %.1f MB", mem0, mem1))
print([[
MANUAL checks required (not automatable here):
 1. Drag the header and resize with the corner handle on PC and on a touch device; window must stay on screen.
 2. Rotate a phone/emulator between portrait and landscape; window must refit.
 3. Keybind capture: click, press a key; Esc cancels; Backspace clears; the UI toggle key must not fire while capturing.
 4. Colour picker: drag all three bars with mouse and touch; hex field accepts rrggbb.
 5. Tooltips on hover (PC only).
 6. Visual review of Crimson (side nav), Obsidian (top nav), Frost, Void and Rukia (side nav) for clipping and contrast.
 7. Verify the window does not drift downward while dragging (3.0 risk addressed with IgnoreGuiInset = true).
]])
