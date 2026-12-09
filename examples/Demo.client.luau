-- Demostración autónoma de componentes para una experiencia propia en Roblox Studio.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local YukUI = require(ReplicatedStorage:WaitForChild("YukUI"))
local lib = YukUI.new({ theme = "dark", keybind = Enum.KeyCode.RightShift, preferences = { enabled = false } })
local prefs = lib:Preferences()
local notifier = lib:Notification()
local window = lib:AddWindow("Yuk UI", "Demostración independiente")
local tab = window:AddTab("Controles", "dashboard")
local controls = tab:AddSection("Componentes", "left")
controls:AddLabel("Los controles solamente cambian preferencias de esta demostración.")
prefs:Bind(controls:AddToggle("Mostrar ayuda", true, function(value) print("Ayuda:", value) end), "help", true)
prefs:Bind(controls:AddSlider("Volumen", 0, 100, 50, function(value) print("Volumen:", value) end), "volume", 50)
prefs:Bind(controls:AddDropdown("Tema", {"dark", "midnight", "light"}, "dark", function(value) lib:Theme(value) end), "theme", "dark")
controls:AddKeybind("Tecla de ejemplo", Enum.KeyCode.F, function(key) print("Tecla:", key.Name) end)
local layout = tab:AddSection("Ventana", "right")
layout:AddTextInput("Perfil", "Nombre", "Invitado", function(value) print(value) end)
layout:AddButton("Minimizar", function() window:SetMinimized(true) end)
layout:AddButton("Tamaño compacto", function() window:SetSize(360, 300) end)
layout:AddButton("Mostrar aviso", function() notifier:Notify("success", "Yuk UI", "Demostración de aviso", 3) end)
layout:AddButton("Restablecer", function() prefs:Clear() end)
layout:AddButton("Ejecutar pruebas", function()
    local tests = ReplicatedStorage:FindFirstChild("YukTests")
    local module = tests and tests:FindFirstChild("SmokeTest")
    if not module then
        notifier:Notify("warn", "Pruebas", "Módulo de pruebas no instalado")
        return
    end
    local ok, result = pcall(function() return require(module).run() end)
    if ok then
        notifier:Notify("info", "Pruebas", "Consulta los resultados en Output")
    else
        notifier:Notify("error", "Pruebas", tostring(result))
    end
end)
layout:AddButton("Cerrar", function() lib:Destroy() end, "danger")
notifier:Notify("success", "Yuk UI", "v" .. YukUI.Version .. " cargada")
