--[[
Hollow Hub 4.0.1 | LocalScript for authorized Roblox experiences.
Place in StarterPlayer > StarterPlayerScripts. Requires ReplicatedStorage.HollowUI (ModuleScript).
Optional: ServerScriptService.HollowHubServer (persistence through DataStore).

SCOPE: UI, configuration/profiles, diagnostics, reversible local graphics options and touch buttons.
There is NO game automation here (no parry/spam/curve/triggerbot, no remote calls, no spoofing).
Modules that would need a developer-provided API are listed as PENDING in the Combat / Visuals /
Cosmetics / FFlags tabs and in README.md. Nothing in this file was executed in Roblox by the author:
run HollowUI_Tests.client.luau and the Dashboard "Autodiagnóstico" button first.
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UIS = game:GetService("UserInputService")
local Stats = game:GetService("Stats")
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Lighting = game:GetService("Lighting")
local Workspace = game:GetService("Workspace")
local TeleportService = game:GetService("TeleportService")

local HUB_VERSION = "4.0.1"
local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
if playerGui:GetAttribute("HollowHubRunning") then return end

local UIModule = ReplicatedStorage:WaitForChild("HollowUI", 10)
assert(UIModule, "HollowHub: ReplicatedStorage.HollowUI (ModuleScript) not found")
local UI = require(UIModule)
playerGui:SetAttribute("HollowHubRunning", true)

----------------------------------------------------------------------------------------------------
-- Diagnostics Manager
----------------------------------------------------------------------------------------------------
local Diagnostics = { errors = {}, startedAt = os.clock(), lastOp = "(ninguna)", fps = 0 }

local function stamp() return string.format("[%ds]", math.floor(os.clock() - Diagnostics.startedAt)) end
function Diagnostics.error(msg)
    table.insert(Diagnostics.errors, stamp() .. " " .. tostring(msg))
    if #Diagnostics.errors > 50 then table.remove(Diagnostics.errors, 1) end
    warn("HollowHub:", msg)
end
-- Only call confirm() after the operation was actually verified.
function Diagnostics.confirm(msg) Diagnostics.lastOp = stamp() .. " " .. tostring(msg) end

----------------------------------------------------------------------------------------------------
-- Connection / Resource Manager
----------------------------------------------------------------------------------------------------
local Maid = {}
Maid.__index = Maid
function Maid.new() return setmetatable({ items = {} }, Maid) end
function Maid:give(item)
    table.insert(self.items, item)
    return item
end
function Maid:clean()
    local items = self.items
    self.items = {}
    for i = #items, 1, -1 do
        local it = items[i]
        local t = typeof(it)
        if t == "RBXScriptConnection" then
            it:Disconnect()
        elseif t == "Instance" then
            it:Destroy()
        elseif t == "function" then
            local ok, err = pcall(it)
            if not ok then Diagnostics.error("cleanup: " .. tostring(err)) end
        elseif t == "thread" then
            pcall(task.cancel, it)
        end
    end
end
function Maid:connectionCount()
    local n = 0
    for _, it in ipairs(self.items) do
        if typeof(it) == "RBXScriptConnection" and it.Connected then n += 1 end
    end
    return n
end

local appMaid = Maid.new()

----------------------------------------------------------------------------------------------------
-- Config Manager (schema validation, profiles, import/export, recovery, versioning)
----------------------------------------------------------------------------------------------------
local Config = { SCHEMA_VERSION = 1, corruptBackup = nil }
local STYLES = UI.styles

local function deepCopy(v)
    if type(v) ~= "table" then return v end
    local out = {}
    for k, x in pairs(v) do out[k] = deepCopy(x) end
    return out
end
local function toKeyCode(name)
    if type(name) ~= "string" or name == "" then return nil end
    local ok, item = pcall(function() return Enum.KeyCode[name] end)
    if ok and typeof(item) == "EnumItem" then return item end
    return nil
end
local function isBool(v) return type(v) == "boolean" end
local function optionalKey(v) return v == "" or toKeyCode(v) ~= nil end

local schema = {
    style = { default = "Crimson", check = function(v) return table.find(STYLES, v) ~= nil end },
    accent = { default = "", check = function(v) return type(v) == "string" and (v == "" or v:match("^%x%x%x%x%x%x$") ~= nil) end },
    backgroundImage = { default = "", check = function(v) return type(v) == "string" and (v == "" or v:match("^rbxassetid://%d+$") ~= nil) end },
    uiKey = { default = "RightShift", check = function(v) return toKeyCode(v) ~= nil end },
    autosave = { default = true, check = isBool },
    antiLag = { default = false, check = isBool },
    hotkeyAntiLag = { default = "", check = optionalKey },
    hotkeyNoRender = { default = "", check = optionalKey },
    hotkeyMode = { default = "Toggle", check = function(v) return v == "Toggle" or v == "Hold" end },
    touchButtons = { default = "Auto", check = function(v) return v == "Auto" or v == "On" or v == "Off" end },
    touchPositions = {
        default = {},
        check = function(v)
            if type(v) ~= "table" then return false end
            for k, p in pairs(v) do
                if type(k) ~= "string" or type(p) ~= "table" or type(p.x) ~= "number" or type(p.y) ~= "number" then return false end
                if p.x < 0 or p.x > 1 or p.y < 0 or p.y > 1 then return false end
            end
            return true
        end,
    },
}

function Config.defaults()
    local t = {}
    for k, e in pairs(schema) do t[k] = deepCopy(e.default) end
    return t
end

-- Returns a clean table with every schema key, plus a list of issues found.
function Config.sanitize(raw)
    local clean, issues = {}, {}
    raw = type(raw) == "table" and raw or {}
    for k, e in pairs(schema) do
        local v = raw[k]
        if v ~= nil and e.check(v) then
            clean[k] = deepCopy(v)
        else
            if v ~= nil then table.insert(issues, "invalid value for '" .. k .. "' replaced by default") end
            clean[k] = deepCopy(e.default)
        end
    end
    for k in pairs(raw) do
        if schema[k] == nil then table.insert(issues, "unknown key '" .. tostring(k) .. "' dropped") end
    end
    return clean, issues
end

local function validProfileName(n) return type(n) == "string" and #n >= 1 and #n <= 24 and n:match("^[%w _%-]+$") ~= nil end
Config.validProfileName = validProfileName

local function freshModel()
    return { version = Config.SCHEMA_VERSION, active = "default", profiles = { default = Config.defaults() } }
end

function Config.decode(str)
    if type(str) ~= "string" or str == "" then return nil, "empty" end
    if #str > 20000 then return nil, "too large" end
    local ok, data = pcall(HttpService.JSONDecode, HttpService, str)
    if not ok or type(data) ~= "table" or type(data.profiles) ~= "table" then return nil, "malformed" end
    if type(data.version) ~= "number" or data.version > Config.SCHEMA_VERSION then return nil, "unsupported version" end
    local model = { version = Config.SCHEMA_VERSION, profiles = {}, active = "default" }
    local count = 0
    for name, values in pairs(data.profiles) do
        if validProfileName(name) and count < 20 then
            local clean, issues = Config.sanitize(values)
            for _, msg in ipairs(issues) do Diagnostics.error("config[" .. name .. "]: " .. msg) end
            model.profiles[name] = clean
            count += 1
        end
    end
    if count == 0 then return nil, "no valid profiles" end
    model.active = (type(data.active) == "string" and model.profiles[data.active]) and data.active or next(model.profiles)
    return model
end

function Config.encode(model)
    return HttpService:JSONEncode({ version = model.version, active = model.active, profiles = model.profiles })
end

function Config.load(storage)
    local ok, str = pcall(storage.read)
    if not ok then
        Diagnostics.error("storage read failed: " .. tostring(str))
        return freshModel()
    end
    if str == nil or str == "" then return freshModel() end
    local model, reason = Config.decode(str)
    if not model then
        Config.corruptBackup = str
        Diagnostics.error("config unreadable (" .. tostring(reason) .. "); defaults loaded, raw data kept in memory")
        return freshModel()
    end
    return model
end

-- Profile export / import (plain JSON text, no clipboard or file APIs)
function Config.exportProfile(name, values)
    return HttpService:JSONEncode({ format = "HollowHubProfile", version = Config.SCHEMA_VERSION, name = name, values = values })
end
function Config.importProfile(str)
    if type(str) ~= "string" or str == "" then return nil, "texto vacío" end
    if #str > 20000 then return nil, "texto demasiado largo" end
    local ok, data = pcall(HttpService.JSONDecode, HttpService, str)
    if not ok or type(data) ~= "table" or data.format ~= "HollowHubProfile" or type(data.values) ~= "table" then return nil, "formato no reconocido" end
    if type(data.version) ~= "number" or data.version > Config.SCHEMA_VERSION then return nil, "versión no soportada" end
    local clean, issues = Config.sanitize(data.values)
    return clean, nil, (validProfileName(data.name) and data.name or "importado"), issues
end

----------------------------------------------------------------------------------------------------
-- Storage backends: server DataStore (if HollowHubServer is installed) or in-memory (not persistent)
----------------------------------------------------------------------------------------------------
local function createStorage()
    local remote = ReplicatedStorage:WaitForChild("HollowHubConfig", 3)
    if remote and remote:IsA("RemoteFunction") then
        return {
            kind = "server (DataStore)",
            persistent = true,
            read = function()
                local res, err = remote:InvokeServer("get")
                if err then error(err) end
                return res
            end,
            write = function(str)
                local ok, err = remote:InvokeServer("set", str)
                if not ok then error(err or "write rejected") end
                return true
            end,
        }
    end
    local memory
    return {
        kind = "memoria (NO persistente: falta HollowHubServer)",
        persistent = false,
        read = function() return memory end,
        write = function(str) memory = str return true end,
    }
end

local storage = createStorage()
local model = Config.load(storage)
local State = deepCopy(model.profiles[model.active])
State.noRender = false -- session-only on purpose (never persisted, never restored at startup)

local Hub = { win = nil, rebuilding = false, alive = true }
local dirtyToken = 0

function Config.currentValues()
    local v = {}
    for k in pairs(schema) do v[k] = deepCopy(State[k]) end
    return v
end

function Config.saveNow()
    model.profiles[model.active] = Config.currentValues()
    local str = Config.encode(model)
    task.spawn(function()
        local ok, err = pcall(storage.write, str)
        if ok then
            if storage.persistent then Diagnostics.confirm("config guardada (" .. storage.kind .. ")") end
        else
            Diagnostics.error("save failed: " .. tostring(err))
        end
    end)
end

function Config.touch()
    if not State.autosave then return end
    dirtyToken += 1
    local token = dirtyToken
    task.delay(2, function()
        if token == dirtyToken and Hub.alive then Config.saveNow() end
    end)
end

----------------------------------------------------------------------------------------------------
-- Module registry (single source of truth for the inventory shown in the UI)
-- status: "ok" = implemented here, awaiting validation in Roblox; "pending" = needs an authorized API;
--         "declined" = not implemented on purpose.
----------------------------------------------------------------------------------------------------
local PENDING_API = "NO CONECTADO: requiere una API autorizada del desarrollador de la experiencia."
local Inventory = {
    { tab = "Combat", group = "Parry", name = "Auto Parry / Accuracy", status = "pending", note = PENDING_API },
    { tab = "Combat", group = "Spam", name = "Auto Spam / Manual Spam (Hold, Toggle)", status = "pending", note = PENDING_API },
    { tab = "Combat", group = "Curve", name = "Curve Controller (8 modos), hotkeys y avisos", status = "pending", note = PENDING_API },
    { tab = "Combat", group = "Targeting", name = "Random Target / Triggerbot / botones táctiles", status = "pending", note = PENDING_API },
    { tab = "Visuals", group = "Visual", name = "Ability ESP", status = "pending", note = "NO CONECTADO: necesita datos de habilidades expuestos por el juego." },
    { tab = "Visuals", group = "Visual", name = "Ball Stats (actual / máximo / estimado)", status = "pending", note = "NO CONECTADO: necesita una fuente de datos autorizada de la bola." },
    { tab = "Visuals", group = "Visual", name = "Ball Trail", status = "pending", note = "NO CONECTADO: necesita la instancia de la bola desde una API autorizada." },
    { tab = "Cosmetics", group = "Cosmetics", name = "Skin Changer / Sword y Explosion Selection", status = "pending", note = "NO CONECTADO: requiere el inventario del jugador desde una API autorizada." },
    { tab = "Cosmetics", group = "Cosmetics", name = "Favoritos / eliminados / último equipado", status = "pending", note = "Depende del selector de cosméticos; sin datos reales no hay lista que gestionar." },
    { tab = "Misc", group = "Rendimiento", name = "Anti-Lag", status = "ok", note = "Implementado (local, reversible). Pendiente de validar en Roblox." },
    { tab = "Misc", group = "Rendimiento", name = "No Render", status = "ok", note = "Implementado (RunService:Set3dRenderingEnabled, reversible). Pendiente de validar." },
    { tab = "Misc", group = "Sesión", name = "Rejoin", status = "ok", note = "Implementado (TeleportService, mismo servidor). Pendiente de validar." },
    { tab = "Misc", group = "No implementado", name = "Unlock All", status = "declined", note = "Desbloquear contenido sin autorización no se implementa." },
    { tab = "Misc", group = "No implementado", name = "Device Spoof", status = "declined", note = "Falsificar la identidad del dispositivo no se implementa." },
    { tab = "FFlags", group = "FFlags", name = "FFlags Manager (JSON, perfiles, auto-load)", status = "pending", note = "No disponible desde un LocalScript: setfflag es una API de ejecutor." },
    { tab = "Settings", group = "Config", name = "Configuración persistente y perfiles", status = "ok", note = "Implementado. Persistencia real solo con HollowHubServer instalado." },
}
local function inventoryCounts()
    local c = { ok = 0, pending = 0, declined = 0 }
    for _, it in ipairs(Inventory) do c[it.status] += 1 end
    return c
end

----------------------------------------------------------------------------------------------------
-- Modules: Anti-Lag (reversible) and No Render (reversible)
----------------------------------------------------------------------------------------------------
local EFFECT_CLASSES = { ParticleEmitter = true, Trail = true, Beam = true, Smoke = true, Fire = true, Sparkles = true }

local AntiLag = { enabled = false, saved = setmetatable({}, { __mode = "k" }), maid = nil, shadows = nil, token = 0 }

local function disableEffect(inst)
    if AntiLag.saved[inst] == nil then AntiLag.saved[inst] = inst.Enabled end
    inst.Enabled = false
end

function AntiLag.enable()
    if AntiLag.enabled then return end
    AntiLag.enabled = true
    AntiLag.token += 1
    local token = AntiLag.token
    AntiLag.maid = Maid.new()
    AntiLag.shadows = Lighting.GlobalShadows
    Lighting.GlobalShadows = false
    AntiLag.maid:give(Workspace.DescendantAdded:Connect(function(inst)
        if EFFECT_CLASSES[inst.ClassName] then disableEffect(inst) end
    end))
    task.spawn(function()
        local changed, scanned = 0, 0
        for _, inst in ipairs(Workspace:GetDescendants()) do
            if token ~= AntiLag.token then return end
            if EFFECT_CLASSES[inst.ClassName] then
                disableEffect(inst)
                changed += 1
            end
            scanned += 1
            if scanned % 1000 == 0 then task.wait() end
        end
        if token == AntiLag.token and Lighting.GlobalShadows == false then
            Diagnostics.confirm(string.format("Anti-Lag activo: %d efectos desactivados, sombras globales off", changed))
        end
    end)
end

function AntiLag.disable()
    if not AntiLag.enabled then return end
    AntiLag.enabled = false
    AntiLag.token += 1
    if AntiLag.maid then AntiLag.maid:clean() AntiLag.maid = nil end
    local restored = 0
    for inst, original in pairs(AntiLag.saved) do
        if inst.Parent then
            inst.Enabled = original
            restored += 1
        end
    end
    table.clear(AntiLag.saved)
    if AntiLag.shadows ~= nil then Lighting.GlobalShadows = AntiLag.shadows end
    Diagnostics.confirm(string.format("Anti-Lag revertido: %d efectos restaurados", restored))
end

local NoRender = { enabled = false }
function NoRender.set(enabled)
    local ok, err = pcall(RunService.Set3dRenderingEnabled, RunService, not enabled)
    if not ok then
        Diagnostics.error("No Render failed: " .. tostring(err))
        return false
    end
    NoRender.enabled = enabled
    -- There is no API to read the rendering state back, so this only confirms the call succeeded.
    Diagnostics.confirm("Set3dRenderingEnabled(" .. tostring(not enabled) .. ") sin error (no hay lectura de estado)")
    return true
end

local function applyAntiLag(v)
    State.antiLag = v
    if v then AntiLag.enable() else AntiLag.disable() end
end
local function applyNoRender(v)
    if NoRender.set(v) then State.noRender = v else State.noRender = NoRender.enabled end
end

-- Single entry point used by UI, hotkeys and touch buttons so all of them stay in sync.
local function setModule(id, value, syncUI)
    if id == "antiLag" then applyAntiLag(value) elseif id == "noRender" then applyNoRender(value) end
    if (syncUI or State[id] ~= value) and Hub.win and not Hub.win.dead then Hub.win:setValue(id, State[id], false) end
    Config.touch()
end

----------------------------------------------------------------------------------------------------
-- Input Manager + Device Compatibility Manager
----------------------------------------------------------------------------------------------------
local Input = {}
function Input.describe()
    local parts = {}
    if UIS.KeyboardEnabled then table.insert(parts, "teclado") end
    if UIS.MouseEnabled then table.insert(parts, "ratón") end
    if UIS.TouchEnabled then table.insert(parts, "táctil") end
    if UIS.GamepadEnabled then table.insert(parts, "mando") end
    return #parts > 0 and table.concat(parts, ", ") or "ninguno detectado"
end
-- Roblox does not expose the OS to LocalScripts: Android vs iOS cannot be told apart, only input methods.

local HOTKEY_IDS = { "uiKey", "hotkeyAntiLag", "hotkeyNoRender" }
function Input.conflict(id, name)
    if name == "" then return nil end
    for _, other in ipairs(HOTKEY_IDS) do
        if other ~= id and State[other] == name then return other end
    end
    return nil
end

local hotkeyTargets = { hotkeyAntiLag = "antiLag", hotkeyNoRender = "noRender" }
appMaid:give(UIS.InputBegan:Connect(function(input, processed)
    if processed or UIS:GetFocusedTextBox() or (Hub.win and Hub.win.capturing) then return end
    local name = input.KeyCode.Name
    if name == "Unknown" then return end
    for hotkeyId, moduleId in pairs(hotkeyTargets) do
        if State[hotkeyId] == name then
            if State.hotkeyMode == "Hold" then
                setModule(moduleId, true, true)
            else
                setModule(moduleId, not State[moduleId], true)
            end
        end
    end
end))
appMaid:give(UIS.InputEnded:Connect(function(input)
    if State.hotkeyMode ~= "Hold" then return end
    local name = input.KeyCode.Name
    for hotkeyId, moduleId in pairs(hotkeyTargets) do
        if State[hotkeyId] == name and State[moduleId] then setModule(moduleId, false, true) end
    end
end))

----------------------------------------------------------------------------------------------------
-- Touch buttons (movable, positions saved as screen fractions)
----------------------------------------------------------------------------------------------------
local Touch = { maid = nil }
local TOUCH_DEFS = { { id = "antiLag", label = "Anti-Lag" }, { id = "noRender", label = "No Render" } }
local BTN_W, BTN_H = 96, 48

local function touchWanted()
    if State.touchButtons == "On" then return true end
    if State.touchButtons == "Off" then return false end
    return UIS.TouchEnabled and not UIS.KeyboardEnabled
end

function Touch.destroy()
    if Touch.maid then Touch.maid:clean() Touch.maid = nil end
end

function Touch.refresh()
    Touch.destroy()
    if not touchWanted() or not Hub.alive then return end
    local maid = Maid.new()
    Touch.maid = maid
    local gui = maid:give(Instance.new("ScreenGui"))
    gui.Name = "HollowHubTouch"
    gui.ResetOnSpawn = false
    gui.IgnoreGuiInset = true
    gui.DisplayOrder = 19
    gui.Parent = playerGui
    for index, def in ipairs(TOUCH_DEFS) do
        local pos = State.touchPositions[def.id] or { x = 0.86, y = 0.25 + 0.12 * (index - 1) }
        local b = Instance.new("TextButton")
        b.Size = UDim2.fromOffset(BTN_W, BTN_H)
        b.Position = UDim2.fromScale(pos.x, pos.y)
        b.BackgroundColor3 = Color3.fromRGB(30, 30, 38)
        b.BackgroundTransparency = 0.15
        b.TextColor3 = Color3.fromRGB(238, 239, 246)
        b.Font = Enum.Font.GothamMedium
        b.TextSize = 14
        b.Text = def.label
        b.Parent = gui
        Instance.new("UICorner", b).CornerRadius = UDim.new(0, 10)
        local function paint() b.TextColor3 = State[def.id] and Color3.fromRGB(120, 255, 170) or Color3.fromRGB(238, 239, 246) end
        paint()
        local held, start, origin
        local moved = false
        maid:give(b.InputBegan:Connect(function(i)
            if i.UserInputType == Enum.UserInputType.Touch or i.UserInputType == Enum.UserInputType.MouseButton1 then
                held = i
                moved = false
                start = Vector2.new(i.Position.X, i.Position.Y)
                origin = b.AbsolutePosition
            end
        end))
        maid:give(UIS.InputChanged:Connect(function(i)
            if not held or (i ~= held and i.UserInputType ~= Enum.UserInputType.MouseMovement) then return end
            local d = Vector2.new(i.Position.X, i.Position.Y) - start
            if d.Magnitude > 8 then moved = true end
            if moved then
                local view = gui.AbsoluteSize
                local p = origin + d
                b.Position = UDim2.fromScale(math.clamp(p.X / view.X, 0, math.max(0, 1 - BTN_W / view.X)), math.clamp(p.Y / view.Y, 0, math.max(0, 1 - BTN_H / view.Y)))
            end
        end))
        maid:give(UIS.InputEnded:Connect(function(i)
            if held and i == held then
                held = nil
                if moved then
                    State.touchPositions[def.id] = { x = b.Position.X.Scale, y = b.Position.Y.Scale }
                    Config.touch()
                end
            end
        end))
        maid:give(b.Activated:Connect(function()
            if moved then moved = false return end
            setModule(def.id, not State[def.id], true)
            paint()
        end))
    end
end

----------------------------------------------------------------------------------------------------
-- Lifecycle Manager
----------------------------------------------------------------------------------------------------
local Lifecycle = {}
function Lifecycle.shutdown()
    if not Hub.alive then return end
    Hub.alive = false
    if State.autosave then Config.saveNow() end
    AntiLag.disable()
    if NoRender.enabled then NoRender.set(false) end
    Touch.destroy()
    appMaid:clean()
    if Hub.win and not Hub.win.dead then Hub.win:destroy() end
    playerGui:SetAttribute("HollowHubRunning", nil)
end

----------------------------------------------------------------------------------------------------
-- Self-check (pure logic; results are real because they execute when the button is pressed)
----------------------------------------------------------------------------------------------------
local function selfCheck()
    local results = {}
    local function check(name, cond) table.insert(results, { name = name, pass = cond == true }) end

    local defaults = Config.defaults()
    local clean, issues = Config.sanitize(defaults)
    check("defaults validan sin incidencias", #issues == 0 and clean.style == "Crimson")
    local dirty, dirtyIssues = Config.sanitize({ style = "Nope", uiKey = "NotAKey", antiLag = "yes", junk = 1 })
    check("valores inválidos se sustituyen", dirty.style == "Crimson" and dirty.uiKey == "RightShift" and dirty.antiLag == false and #dirtyIssues >= 4)
    local m = { version = 1, active = "default", profiles = { default = Config.defaults(), alt = Config.defaults() } }
    m.profiles.alt.style = "Frost"
    local decoded = Config.decode(Config.encode(m))
    check("encode/decode conserva perfiles", decoded ~= nil and decoded.profiles.alt ~= nil and decoded.profiles.alt.style == "Frost")
    check("JSON corrupto se rechaza", Config.decode("{not json") == nil)
    check("versión futura se rechaza", Config.decode('{"version":99,"profiles":{"default":{}}}') == nil)
    local exported = Config.exportProfile("test", Config.defaults())
    local imported = Config.importProfile(exported)
    check("export/import de perfil", imported ~= nil and imported.style == "Crimson")
    check("import rechaza formato ajeno", Config.importProfile('{"format":"other"}') == nil)
    check("nombres de perfil válidos", validProfileName("Mi perfil-1") and not validProfileName("") and not validProfileName("a/b"))
    local saved = State.hotkeyAntiLag
    State.hotkeyAntiLag = "F"
    check("detecta conflicto de teclas", Input.conflict("hotkeyNoRender", "F") == "hotkeyAntiLag" and Input.conflict("hotkeyNoRender", "G") == nil)
    State.hotkeyAntiLag = saved

    local passed = 0
    for _, r in ipairs(results) do
        if r.pass then passed += 1 else Diagnostics.error("selfcheck FAIL: " .. r.name) end
    end
    return passed, #results, results
end

----------------------------------------------------------------------------------------------------
-- UI Manager + Theme Manager
----------------------------------------------------------------------------------------------------
local buildUI, rebuildUI

local function profileNames()
    local names = {}
    for n in pairs(model.profiles) do table.insert(names, n) end
    table.sort(names)
    return names
end

local function applyValues(values)
    local rebuild = values.style ~= State.style or values.accent ~= State.accent or values.backgroundImage ~= State.backgroundImage
    for k in pairs(schema) do State[k] = deepCopy(values[k]) end
    applyAntiLag(State.antiLag)
    Touch.refresh()
    if rebuild then
        rebuildUI()
    elseif Hub.win and not Hub.win.dead then
        for _, id in ipairs({ "antiLag", "hotkeyAntiLag", "hotkeyNoRender", "hotkeyMode", "touchButtons", "uiKey", "autosave", "style", "backgroundImage" }) do
            Hub.win:setValue(id, State[id], false)
        end
        Hub.win:setKey(State.uiKey)
        if State.accent ~= "" then Hub.win:setValue("accent", State.accent, false) end
    end
end

local function inventoryTab(win, tabName, description)
    local tab = win:addTab(tabName, description)
    local sections = {}
    local n = 0
    for _, item in ipairs(Inventory) do
        if item.tab == tabName then
            if not sections[item.group] then
                n += 1
                sections[item.group] = tab:addSection(item.group, (n % 2 == 1) and "left" or "right")
            end
            local mark = item.status == "ok" and "✔ " or (item.status == "declined" and "✖ " or "○ ")
            sections[item.group]:addLabel(mark .. item.name .. " — " .. item.note, 64)
        end
    end
    return tab, sections
end

function buildUI()
    local win = UI.create({
        style = State.style,
        title = "HOLLOW HUB",
        key = toKeyCode(State.uiKey),
        accent = State.accent ~= "" and State.accent or nil,
        backgroundImage = State.backgroundImage ~= "" and State.backgroundImage or nil,
        onError = Diagnostics.error,
        onDestroy = function()
            if not Hub.rebuilding then Lifecycle.shutdown() end
        end,
    })
    Hub.win = win
    local refs = {}

    -- Dashboard ---------------------------------------------------------------------------------
    local dash = win:addTab("Dashboard", "Estado general de Hollow Hub")
    local info = dash:addSection("Estado", "left")
    info:addLabel("Hollow Hub " .. HUB_VERSION .. "  ·  HollowUI " .. UI.version, 24)
    info:addLabel("Entradas: " .. Input.describe(), 24)
    refs.profile = info:addLabel("Perfil activo: " .. model.active, 24)
    info:addLabel("Almacenamiento: " .. storage.kind, 40)
    local counts = inventoryCounts()
    local mods = dash:addSection("Módulos", "right")
    mods:addLabel(string.format("Implementados (por validar en Roblox): %d  ·  Pendientes de API autorizada: %d  ·  No implementados: %d", counts.ok, counts.pending, counts.declined), 52)
    mods:addButton("Ejecutar autodiagnóstico", function()
        local passed, total = selfCheck()
        win:notify("Autodiagnóstico", string.format("%d/%d comprobaciones superadas", passed, total), 4)
        if passed == total then Diagnostics.confirm(string.format("autodiagnóstico %d/%d", passed, total)) end
    end, { tooltip = "Comprueba validación de config, perfiles, import/export y conflictos de teclas." })

    -- Inventory-driven tabs (honest status, no decorative controls) -------------------------------
    inventoryTab(win, "Combat", "Sin integración autorizada: no hay controles que aparenten funcionar")
    inventoryTab(win, "Visuals", "Dependen de datos que debe exponer el juego")
    inventoryTab(win, "Cosmetics", "Dependen del inventario del juego")

    -- Misc ----------------------------------------------------------------------------------------
    local misc = win:addTab("Misc", "Opciones locales reversibles")
    local perf = misc:addSection("Rendimiento", "left")
    perf:addToggle("antiLag", "Anti-Lag", State.antiLag, function(v) setModule("antiLag", v, false) end, { tooltip = "Desactiva partículas, trails y beams locales y las sombras globales. Se revierte al apagar." })
    perf:addToggle("noRender", "No Render", State.noRender, function(v) setModule("noRender", v, false) end, { tooltip = "Desactiva el renderizado 3D (ahorra batería). La interfaz sigue visible. No se guarda entre sesiones." })
    local session = misc:addSection("Sesión", "right")
    session:addButton("Rejoin (mismo servidor)", function()
        win:notify("Rejoin", "Reconectando...", 2)
        local ok, err = pcall(TeleportService.TeleportToPlaceInstance, TeleportService, game.PlaceId, game.JobId, player)
        if not ok then
            Diagnostics.error("rejoin failed: " .. tostring(err))
            win:notify("Rejoin", "No se pudo reconectar: " .. tostring(err), 5)
        end
    end, { tooltip = "Usa TeleportService hacia la misma instancia. Puede fallar en servidores reservados." })
    local declined = misc:addSection("No implementado", "right")
    for _, item in ipairs(Inventory) do
        if item.tab == "Misc" and item.group == "No implementado" then declined:addLabel("✖ " .. item.name .. " — " .. item.note, 52) end
    end

    -- Hotkeys -------------------------------------------------------------------------------------
    local hk = win:addTab("Hotkeys", "Teclas y botones táctiles")
    local keys = hk:addSection("Teclas", "left")
    local function keybind(id, label, tip)
        keys:addKeybind(id, label, State[id] ~= "" and State[id] or nil, function(kc)
            local name = kc and kc.Name or ""
            local clash = Input.conflict(id, name)
            if clash or (id == "uiKey" and name == "") then
                win:setValue(id, State[id], false)
                win:notify("Hotkeys", clash and ("Conflicto con " .. clash) or "La tecla de la interfaz no puede quedar vacía", 3)
                return
            end
            State[id] = name
            if id == "uiKey" then win:setKey(kc) end
            Config.touch()
        end, { tooltip = tip })
    end
    keybind("uiKey", "Mostrar / ocultar interfaz", "Esc cancela la captura, Backspace borra la tecla (excepto en la interfaz).")
    keybind("hotkeyAntiLag", "Anti-Lag", "Tecla opcional para activar o desactivar Anti-Lag.")
    keybind("hotkeyNoRender", "No Render", "Tecla opcional para activar o desactivar No Render.")
    keys:addSelect("hotkeyMode", "Modo de las teclas", { "Toggle", "Hold" }, State.hotkeyMode, function(v)
        State.hotkeyMode = v
        Config.touch()
    end, { tooltip = "Toggle alterna; Hold activa mientras la tecla está pulsada." })
    local touch = hk:addSection("Táctil", "right")
    touch:addSelect("touchButtons", "Botones táctiles", { "Auto", "On", "Off" }, State.touchButtons, function(v)
        State.touchButtons = v
        Touch.refresh()
        Config.touch()
    end, { tooltip = "Auto: se muestran si hay pantalla táctil y no hay teclado." })
    touch:addLabel("Arrastra los botones para moverlos; la posición se guarda en el perfil.", 36)
    touch:addButton("Restablecer posiciones", function()
        State.touchPositions = {}
        Touch.refresh()
        Config.touch()
    end)

    -- FFlags --------------------------------------------------------------------------------------
    inventoryTab(win, "FFlags", "No disponible desde un LocalScript")

    -- Settings ------------------------------------------------------------------------------------
    local set = win:addTab("Settings", "Apariencia, perfiles y datos")
    local look = set:addSection("Apariencia", "left")
    look:addSelect("style", "Diseño", STYLES, State.style, function(v)
        if v == State.style then return end
        State.style = v
        Config.touch()
        task.defer(rebuildUI)
    end, { tooltip = "Reconstruye la ventana con el diseño elegido (se pierde la posición y el tamaño actuales)." })
    look:addColorPicker("accent", "Color de acento", State.accent ~= "" and State.accent or "f45c78", function(c)
        State.accent = c:ToHex()
        Config.touch()
    end, { tooltip = "Se aplica con «Aplicar apariencia»." })
    look:addInput("backgroundImage", "Imagen de Rukia / fondo (rbxassetid://ID)", State.backgroundImage, function(v)
        if schema.backgroundImage.check(v) then
            State.backgroundImage = v
            Config.touch()
        else
            win:notify("Fondo", "Formato inválido. Usa rbxassetid://123456", 4)
            win:setValue("backgroundImage", State.backgroundImage, false)
        end
    end, { placeholder = "rbxassetid://...", tooltip = "Usa una imagen que tengas derecho a usar (por ejemplo, subida por ti)." })
    look:addButton("Aplicar apariencia", function() task.defer(rebuildUI) end)
    look:addButton("Quitar color de acento", function()
        State.accent = ""
        Config.touch()
        task.defer(rebuildUI)
    end)

    local data = set:addSection("Datos", "left")
    data:addToggle("autosave", "Autoguardado", State.autosave, function(v)
        State.autosave = v
        if v then Config.touch() end
    end, { tooltip = "Guarda 2 s después del último cambio." })
    data:addButton("Guardar ahora", function()
        Config.saveNow()
        win:notify("Config", storage.persistent and "Guardando..." or "Solo en memoria: instala HollowHubServer para persistir", 3)
    end)
    data:addLabel("Almacenamiento: " .. storage.kind, 40)

    local prof = set:addSection("Perfiles", "right")
    local profileSelect = prof:addSelect("profileSelect", "Perfil activo", profileNames(), model.active, function(name)
        if name == model.active then return end
        model.profiles[model.active] = Config.currentValues()
        model.active = name
        applyValues(deepCopy(model.profiles[name]))
        Config.saveNow()
    end)
    local function refreshProfiles()
        profileSelect:refresh(profileNames(), model.active)
        if refs.profile then refs.profile:set("Perfil activo: " .. model.active) end
    end
    prof:addInput("profileName", "Nombre de perfil", "", nil, { placeholder = "1–24 caracteres: letras, números, espacio, _ -" })
    prof:addButton("Crear perfil (copia de la configuración actual)", function()
        local name = win:getValue("profileName")
        if not validProfileName(name) then win:notify("Perfiles", "Nombre inválido", 3) return end
        if model.profiles[name] then win:notify("Perfiles", "Ya existe", 3) return end
        local count = 0
        for _ in pairs(model.profiles) do count += 1 end
        if count >= 20 then win:notify("Perfiles", "Máximo 20 perfiles", 3) return end
        model.profiles[model.active] = Config.currentValues()
        model.profiles[name] = Config.currentValues()
        model.active = name
        refreshProfiles()
        Config.saveNow()
    end)
    prof:addButton("Renombrar perfil activo", function()
        local name = win:getValue("profileName")
        if not validProfileName(name) or model.profiles[name] then win:notify("Perfiles", "Nombre inválido o repetido", 3) return end
        model.profiles[name] = Config.currentValues()
        model.profiles[model.active] = nil
        model.active = name
        refreshProfiles()
        Config.saveNow()
    end)
    prof:addButton("Eliminar perfil activo", function()
        local names = profileNames()
        if #names <= 1 then win:notify("Perfiles", "Debe existir al menos un perfil", 3) return end
        model.profiles[model.active] = nil
        model.active = profileNames()[1]
        refreshProfiles()
        applyValues(deepCopy(model.profiles[model.active]))
        Config.saveNow()
    end)
    prof:addButton("Restaurar valores predeterminados", function()
        applyValues(Config.defaults())
        Config.saveNow()
    end, { tooltip = "Restaura el perfil activo. No toca los demás perfiles." })
    local ioSec = set:addSection("Importar / exportar", "right")
    ioSec:addTextArea("ioText", "JSON del perfil", "", nil, { placeholder = "Pega aquí un perfil para importarlo" })
    ioSec:addButton("Exportar perfil activo → cuadro de texto", function()
        win:setValue("ioText", Config.exportProfile(model.active, Config.currentValues()), false)
    end)
    ioSec:addButton("Importar desde el cuadro de texto", function()
        local values, err, name, issues = Config.importProfile(win:getValue("ioText"))
        if not values then win:notify("Importar", "Error: " .. tostring(err), 4) return end
        local final, n = name, 1
        while model.profiles[final] do
            n += 1
            final = string.sub(name, 1, 20) .. "-" .. n
        end
        model.profiles[final] = values
        refreshProfiles()
        Config.saveNow()
        win:notify("Importar", "Perfil «" .. final .. "» creado" .. ((issues and #issues > 0) and (" (" .. #issues .. " valores corregidos)") or ""), 4)
    end)

    -- Diagnostics ---------------------------------------------------------------------------------
    local diag = win:addTab("Diagnostics", "Datos en tiempo real (se actualizan 1 vez por segundo mientras esta pestaña está visible)")
    local perfSec = diag:addSection("Rendimiento", "left")
    refs.fps = perfSec:addLabel("Heartbeat: …", 24)
    refs.mem = perfSec:addLabel("Memoria: …", 24)
    refs.ping = perfSec:addLabel("Ping: …", 24)
    refs.up = perfSec:addLabel("Tiempo activo: …", 24)
    local stateSec = diag:addSection("Estado", "right")
    refs.conns = stateSec:addLabel("Conexiones: …", 24)
    refs.errs = stateSec:addLabel("Errores: …", 64)
    refs.last = stateSec:addLabel("Última operación confirmada: …", 52)
    stateSec:addLabel("Versiones: Hub " .. HUB_VERSION .. " / HollowUI " .. UI.version, 24)
    stateSec:addLabel("Entradas: " .. Input.describe(), 24)
    refs.mods = stateSec:addLabel("Módulos: …", 52)
    Hub.refs = refs
    diag:onSelected(function() Hub.refreshDiagnostics() end)

    Hub.win:setKey(State.uiKey)
    return win
end

function Hub.refreshDiagnostics()
    local refs = Hub.refs
    local win = Hub.win
    if not refs or not win or win.dead or win.currentTab ~= "Diagnostics" or not win:isVisible() then return end
    refs.fps:set(string.format("Heartbeat: %.0f /s (ritmo del motor, no FPS de pantalla)", Diagnostics.fps))
    local okMem, mem = pcall(function() return Stats:GetTotalMemoryUsageMb() end)
    refs.mem:set(okMem and string.format("Memoria total: %.0f MB", mem) or "Memoria: no disponible")
    local okPing, ping = pcall(function() return player:GetNetworkPing() end)
    refs.ping:set(okPing and string.format("Player:GetNetworkPing(): %.0f ms", ping * 1000) or "Ping: no disponible")
    refs.up:set(string.format("Tiempo activo: %d s", math.floor(os.clock() - Diagnostics.startedAt)))
    refs.conns:set("Conexiones activas (Hub): " .. (appMaid:connectionCount() + (Touch.maid and Touch.maid:connectionCount() or 0) + #win.connections))
    local errs = Diagnostics.errors
    refs.errs:set(#errs == 0 and "Errores: ninguno" or ("Errores: " .. #errs .. " · último: " .. errs[#errs]))
    refs.last:set("Última operación confirmada: " .. Diagnostics.lastOp)
    refs.mods:set(string.format("Anti-Lag: %s · No Render: %s · Táctil: %s", AntiLag.enabled and "ON" or "off", NoRender.enabled and "ON" or "off", Touch.maid and "visible" or "oculto"))
end

function rebuildUI()
    if not Hub.alive or Hub.rebuilding then return end
    Hub.rebuilding = true
    if Hub.win and not Hub.win.dead then Hub.win:destroy() end
    Hub.rebuilding = false
    buildUI()
end

----------------------------------------------------------------------------------------------------
-- Boot
----------------------------------------------------------------------------------------------------
do
    local frames, elapsed = 0, 0
    appMaid:give(RunService.Heartbeat:Connect(function(dt)
        frames += 1
        elapsed += dt
        if elapsed >= 1 then
            Diagnostics.fps = frames / elapsed
            frames, elapsed = 0, 0
            Hub.refreshDiagnostics()
        end
    end))
end

buildUI()
if State.antiLag then AntiLag.enable() end
Touch.refresh()
Hub.win:notify("Hollow Hub " .. HUB_VERSION, "Almacenamiento: " .. storage.kind, 4)
