-- HollowUI standalone preferences integration.
-- Put this LocalScript beside the HollowUI ModuleScript in StarterPlayerScripts.
-- Client-side interface only. No gameplay automation or executor APIs.
local UI = require(script.Parent:WaitForChild("HollowUI"))
local defaults = {
    style = "Crimson",
    key = "RightShift",
    notifications = true,
    title = "HOLLOW HUB",
}
local settings = table.clone(defaults)
local current
local generation = 0
local styles = {"Crimson", "Obsidian", "Frost"}
local keys = {"RightShift", "LeftAlt", "Insert", "Home", "End"}
local function notify(title, message)
    if current and not current.dead and settings.notifications then
        current:notify(title, message, 3)
    end
end
local build
local function rebuild(message)
    generation += 1
    local token = generation
    task.defer(function()
        if generation ~= token then return end
        build()
        if message then notify("Hollow UI", message) end
    end)
end
build = function()
    if current and not current.dead then current:destroy() end
    local key = Enum.KeyCode[settings.key]
    local w = UI.create({
        style = settings.style,
        title = settings.title,
        key = key,
    })
    current = w
    local home = w:addTab("Inicio", "Hollow UI / Biblioteca independiente")
    local overview = home:addSection("Interfaz", "left")
    overview:addLabel("Estilo: " .. settings.style)
    overview:addLabel("Tecla: " .. settings.key)
    overview:addLabel("Preferencias activas durante esta sesión.")
    overview:addButton("Probar notificación", function()
        notify("Hollow UI", "La notificación está conectada.")
    end)
    local actions = home:addSection("Ventana", "right")
    actions:addButton("Ocultar interfaz", function() w:setVisible(false) end)
    actions:addLabel("Usa tu tecla configurada o el botón HOLLOW para restaurarla.")
    local appearance = w:addTab("Apariencia", "Estilo y personalización")
    local theme = appearance:addSection("Diseño", "left")
    theme:addSelect("style", "Estilo visual", styles, settings.style, function(value)
        if value == settings.style then return end
        settings.style = value
        rebuild("Estilo aplicado: " .. value)
    end)
    local identity = appearance:addSection("Identidad", "right")
    identity:addInput("title", "Título de la ventana", settings.title, function(value)
        local title = tostring(value):sub(1, 40):match("^%s*(.-)%s*$")
        if title == "" then title = defaults.title end
        if settings.title == title then return end
        settings.title = title
        rebuild("Título actualizado.")
    end)
    local config = w:addTab("Configuración", "Atajos y preferencias de interfaz")
    local shortcuts = config:addSection("Atajos", "left")
    shortcuts:addSelect("key", "Mostrar / ocultar", keys, settings.key, function(value)
        if w:setKey(Enum.KeyCode[value]) then
            settings.key = value
            notify("Atajo actualizado", value)
        end
    end)
    local prefs = config:addSection("Preferencias", "right")
    prefs:addToggle("notifications", "Notificaciones", settings.notifications, function(value)
        settings.notifications = value
        if value then notify("Hollow UI", "Notificaciones activadas.") end
    end)
    prefs:addButton("Restablecer preferencias", function()
        settings = table.clone(defaults)
        rebuild("Preferencias restauradas.")
    end)
    local info = w:addTab("Información", "Estado de la biblioteca")
    local status = info:addSection("Alcance", "left")
    status:addLabel("Interfaz local independiente.")
    status:addLabel("Sin conexión a Oxypeak ni a operaciones de combate.")
    local lifecycle = info:addSection("Ciclo de vida", "right")
    lifecycle:addButton("Cerrar interfaz", function()
        generation += 1
        w:destroy()
    end)
end
build()
