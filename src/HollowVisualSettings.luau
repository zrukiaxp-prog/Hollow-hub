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
