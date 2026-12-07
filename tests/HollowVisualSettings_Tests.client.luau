local ReplicatedStorage = game:GetService("ReplicatedStorage")
local newVisualSettings = require(ReplicatedStorage:WaitForChild("HollowVisualSettings")).new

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
