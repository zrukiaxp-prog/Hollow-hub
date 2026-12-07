-- LocalScript for an authorized Roblox test place; HollowUI in ReplicatedStorage.
local UI = require(game:GetService("ReplicatedStorage"):WaitForChild("HollowUI"))
assert(UI.Version == "1.0.7")
local window = UI:AddWindow("HollowUI regression", "1.0.7")
local section = window:AddTab("Tests"):AddSection("Controls", "left")
local function run()
    local calls = 0
    local t = section:AddToggle("Initial callback", false, function(value)
        calls += 1
        if value then return false, "intentional test rejection" end
    end, { fireInitial = false })
    assert(calls == 0, "unexpected initial callback")
    assert(t:Value(true) == false and t:Get() == false, "rejection must roll back")
    assert(calls == 1)
    assert(t:Value(true, false) == true and t:Get() == true)
    assert(calls == 1, "silent synchronization must not invoke callback")
    local t2 = section:AddToggle("Exception", false, function(value)
        if value then error("intentional test exception") end
    end)
    assert(t2:Value(true) == false and t2:Get() == false)
    assert(#UI.GetCallbackErrors() >= 2, "missing callback diagnostics")
    local active, destroyed, reported = false, false, nil
    local visual = {}
    function visual:SetEnabled(v) active = v == true end
    function visual:IsEnabled() return active end
    function visual:Destroy() active = false; destroyed = true end
    local v = section:AddVisualSettings(visual, {
        initialValue = true,
        onChanged = function(value) reported = value end,
    })
    assert(active and v:Get() and reported == true)
    v:Value(false)
    assert(not active and not v:Get() and reported == false)
    visual:SetEnabled(true)
    v:Sync()
    assert(v:Get() == true)
    local assignments, activations = 0, 0
    local k = section:AddKeybind("Test shortcut", Enum.KeyCode.F6, function()
        activations += 1
    end, { onChanged = function() assignments += 1 end })
    k:Value(Enum.KeyCode.F7)
    assert(assignments == 1 and activations == 0)
    UI.Destroy()
    assert(destroyed, "visual cleanup missing")
end
local ok, err = pcall(run)
UI.Destroy()
assert(ok, tostring(err))
print("[HollowUI 1.0.7] regression assertions passed")
