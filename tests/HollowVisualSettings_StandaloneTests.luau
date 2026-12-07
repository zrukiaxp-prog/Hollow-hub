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

local function runTests()
    local root = Instance.new("Folder")
    local event = Instance.new("BindableEvent")
    local camera
    local visual
    local passed, failed = 0, 0

    local function create(class, parent, properties)
        local item = Instance.new(class)
        for key, value in pairs(properties or {}) do item[key] = value end
        item.Parent = parent
        return item
    end

    local function settle()
        task.wait()
        task.wait()
    end

    local function check(name, condition)
        if condition then
            passed = passed + 1
            print("[HOLLOW TEST] PASS: " .. name)
        else
            failed = failed + 1
            warn("[HOLLOW TEST] FAIL: " .. name)
        end
    end

    print("[HOLLOW TEST] V1.4 - INICIO")
    local ok, err = xpcall(function()
        local lighting = create("Folder", root)
        local cameraA = create("Camera", root)
        local cameraB = create("Camera", root)
        camera = cameraA
        visual = newVisualSettings(lighting, function() return camera end, event.Event)
        local bloom = create("BloomEffect", lighting, {Enabled = true})
        local rays = create("SunRaysEffect", lighting, {Enabled = false})
        local atmosphere = create("Atmosphere", lighting, {Density = 0.37, Haze = 1.5})
        local density, haze = atmosphere.Density, atmosphere.Haze
        local blur = create("BlurEffect", lighting, {Enabled = true})
        local camBloom = create("BloomEffect", cameraA, {Enabled = true})
        local camRays = create("SunRaysEffect", cameraB, {Enabled = true})
        visual:SetEnabled(true)
        settle()
        check("Activacion", visual:IsEnabled())
        check("Bloom desactivado", not bloom.Enabled)
        check("SunRays permanece desactivado", not rays.Enabled)
        check("Atmosphere intacta", atmosphere.Density == density and atmosphere.Haze == haze)
        check("Blur intacto", blur.Enabled)
        check("Efecto de camara desactivado", not camBloom.Enabled)
        visual:SetEnabled(true)
        local added = create("BloomEffect", lighting, {Enabled = true})
        settle()
        check("Deteccion de nuevos efectos", not added.Enabled)
        camera = cameraB
        event:Fire()
        settle()
        check("Restauracion de camara anterior", camBloom.Enabled)
        check("Deteccion de nueva camara", not camRays.Enabled)
        visual:SetEnabled(false)
        settle()
        check("Desactivacion", not visual:IsEnabled())
        check("Restauracion de Bloom", bloom.Enabled)
        check("Restauracion del estado false", not rays.Enabled)
        check("Restauracion de efectos nuevos", added.Enabled)
        check("Restauracion de segunda camara", camRays.Enabled)
        local after = create("BloomEffect", lighting, {Enabled = true})
        settle()
        check("Sin modificaciones al estar apagado", after.Enabled)
        for i = 1, 5 do
            visual:SetEnabled(true)
            visual:SetEnabled(false)
        end
        check("Cinco ciclos consecutivos", bloom.Enabled and not rays.Enabled and after.Enabled)
        visual:SetEnabled(true)
        visual:Destroy()
        check("Limpieza y restauracion final", not visual:IsEnabled() and bloom.Enabled and camRays.Enabled)
    end, function(message) return tostring(message) end)

    if visual then visual:Destroy() end
    event:Destroy()
    root:Destroy()
    if not ok then warn("[HOLLOW TEST] ERROR: " .. tostring(err)) end
    print(string.format("Correctas: %d/17 | Fallidas: %d", passed, failed))
    if ok and passed == 17 and failed == 0 then
        print("[HOLLOW TEST] ALL PASSED: 17/17")
    else
        warn("[HOLLOW TEST] VALIDACION INCOMPLETA")
    end
end

runTests()
