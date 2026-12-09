--[[
	Prueba de componentes de Yuk UI v1.2.1.
	Módulo: no se ejecuta solo. Requerir y llamar a .run().
	No toca remotos de juego ni lógica de combate.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local RunService = game:GetService("RunService")

local YukUI = require(ReplicatedStorage:WaitForChild("YukUI"))
local Util = require(ReplicatedStorage.YukUI.Util)

local SmokeTest = {}

function SmokeTest.run()
	local passed, failed = 0, 0

	local function check(name, condition)
		if condition then
			passed += 1
			print(("[PASS] %s"):format(name))
		else
			failed += 1
			warn(("[FAIL] %s"):format(name))
		end
	end

	local lib = YukUI.new({ theme = "dark", preferences = { enabled = false } })
	local window = lib:AddWindow("Yuk Mod", "pruebas")
	local tab = window:AddTab("test", "misc")
	local section = tab:AddSection("controls", "left")

	-- Hit-test
	check("buttonAt devuelve booleano", type(Util.buttonAt(Vector2.new(2, 2))) == "boolean")
	check("guiAt devuelve booleano", type(Util.guiAt(Vector2.new(2, 2))) == "boolean")

	-- Título
	window:SetTitle("Nuevo", "sub")
	check("SetTitle título", window.titleLabel.Text == "Nuevo")
	check("SetTitle subtítulo", window.subtitleLabel.Text == "sub")
	window:SetTitle("Solo título")
	check("SetTitle conserva subtítulo", window.subtitleLabel.Text == "sub")

	-- Minimizar y restaurar
	window:SetMinimized(true)
	check("minimizado", window.minimized == true and window.sidebar.Visible == false)
	window:SetMinimized(false)
	check("restaurado", window.minimized == false and window.sidebar.Visible == true)
	window:ToggleMinimized()
	check("alternar minimizado", window.minimized == true)
	window:ToggleMinimized()
	check("alternar restaurado", window.minimized == false)

	-- Límites frente al viewport real
	local camera = Workspace.CurrentCamera
	local viewport = camera and camera.ViewportSize or Vector2.new(1280, 720)
	local maxWidth, maxHeight = window:_maxSize()
	local minWidth, minHeight = window:_minSize()
	check("mínimo no supera máximo", minWidth <= maxWidth and minHeight <= maxHeight)
	check("máximo cabe en viewport", maxWidth <= math.max(viewport.X, 200) and maxHeight <= math.max(viewport.Y, 140))

	window:SetSize(9999, 9999)
	RunService.Heartbeat:Wait()
	check("tamaño no excede viewport X", window.root.AbsoluteSize.X <= viewport.X + 1)
	check("tamaño no excede viewport Y", window.root.AbsoluteSize.Y <= viewport.Y + 1)

	window:SetSize(10, 10)
	RunService.Heartbeat:Wait()
	check("tamaño respeta mínimo", window.root.AbsoluteSize.X >= minWidth - 1 and window.root.AbsoluteSize.Y >= minHeight - 1)
	check("posición dentro de pantalla", window.root.AbsolutePosition.X >= -1 and window.root.AbsolutePosition.Y >= -1)

	-- Cámara
	local cameraScopeBefore = window.cameraScope:Count()
	window:_bindCamera()
	check("cámara re-suscrita sin duplicar", window.cameraScope:Count() == cameraScopeBefore)

	-- Toggle
	local toggleEvents = 0
	local toggle = section:AddToggle("t", false, function() toggleEvents += 1 end)
	toggle:Set(true)
	check("toggle get", toggle:Get() == true)
	check("toggle callback", toggleEvents == 1)
	toggle:Set(true)
	check("toggle sin duplicado", toggleEvents == 1)
	toggle:Set(false, true)
	check("toggle silencioso", toggleEvents == 1 and toggle:Get() == false)

	-- Slider entero
	local slider = section:AddSlider("s", 1, 100, 50)
	slider:Set(500)
	check("slider clamp alto", slider:Get() == 100)
	slider:Set(-20)
	check("slider clamp bajo", slider:Get() == 1)
	slider:Set(37.6)
	check("slider entero exacto", slider:Get() == 38)
	slider:Set(37.4)
	check("slider redondeo bajo", slider:Get() == 37)
	local low, high, step = slider:GetRange()
	check("slider rango y paso", low == 1 and high == 100 and step == 1)

	-- Slider con paso configurable
	local speed = section:AddSlider("speed", 100, 5000, 250, nil, { step = 10 })
	speed:Set(9999)
	check("speed clamp alto", speed:Get() == 5000)
	speed:Set(0)
	check("speed suelo", speed:Get() == 100)
	speed:Set(1234)
	check("speed rejilla", speed:Get() == 1230)
	speed:Set(1236)
	check("speed rejilla alta", speed:Get() == 1240)

	-- Dropdown
	local changes = 0
	local dropdown = section:AddDropdown("d", { "a", "b" }, "a", function() changes += 1 end)
	dropdown:Set("b")
	check("dropdown set", dropdown:Get() == "b" and changes == 1)
	dropdown:Set("zzz")
	check("dropdown ignora inválido", dropdown:Get() == "b")
	dropdown:Refresh({ "a", "b", "c" }, true)
	check("dropdown refresh conserva", dropdown:Get() == "b")
	dropdown:Refresh({ "x" }, false)
	check("dropdown refresh resetea", dropdown:Get() == "x")

	local scopeBefore = dropdown._scope:Count()
	dropdown:open()
	check("dropdown abierto", dropdown._scope:Count() == scopeBefore)
	dropdown:close()
	dropdown:open()
	dropdown:close()
	check("dropdown sin conexiones nuevas", dropdown._scope:Count() == scopeBefore)

	-- TextInput
	local text = section:AddTextInput("f", "ph", "hola")
	check("textinput get", text:Get() == "hola")
	text:Set("mundo", true)
	check("textinput set", text:Get() == "mundo")

	-- Keybind
	local key = section:AddKeybind("k", Enum.KeyCode.E)
	check("keybind get", key:Get() == Enum.KeyCode.E)
	key:Set(Enum.KeyCode.Q, true)
	check("keybind set", key:Get() == Enum.KeyCode.Q)

	-- Label
	local label = section:AddLabel("etiqueta")
	label:Set("otra")
	check("label set", label:Get() == "otra")

	-- Señal
	local hits = 0
	local connection = toggle.Changed:Connect(function() hits += 1 end)
	toggle:Set(true)
	check("signal dispara", hits == 1)
	connection:Disconnect()
	toggle:Set(false)
	check("signal desconectada", hits == 1)

	-- Preferencias: enlace, propagación y liberación
	local prefs = lib:Preferences()
	prefs:Bind(toggle, "pref_toggle", false)
	toggle:Set(true)
	check("pref recibe del control", prefs:Get("pref_toggle") == true)
	prefs:Set("pref_toggle", false)
	check("pref escribe en el control", toggle:Get() == false)

	prefs:Clear()
	check("clear restablece el valor", prefs:Get("pref_toggle") == false)
	check("clear restablece el control", toggle:Get() == false)

	prefs:Unbind(toggle)
	check("unbind borra el mapa", prefs.bindings.pref_toggle == nil)
	check("unbind borra el defecto", prefs.defaults.pref_toggle == nil)
	check("unbind borra el registro del handle", prefs.handleConnections[toggle] == nil)
	prefs:Set("pref_toggle", true)
	check("unbind corta la propagación", toggle:Get() == false)

	-- Serialización de tipos
	prefs:Set("pref_key", Enum.KeyCode.Q)
	prefs:Set("pref_color", Color3.fromRGB(10, 20, 30))
	prefs:Set("pref_vec", Vector3.new(1, 2, 3))
	local encoded = prefs:Export()
	check("export produce texto", type(encoded) == "string" and #encoded > 2)
	prefs:Clear()
	check("import restaura", prefs:Import(encoded) == true)
	check("import restauró Enum", prefs:Get("pref_key") == Enum.KeyCode.Q)
	local color = prefs:Get("pref_color")
	check("import restauró Color3", typeof(color) == "Color3" and math.abs(color.R - 10 / 255) < 0.01)
	local vector = prefs:Get("pref_vec")
	check("import restauró Vector3", typeof(vector) == "Vector3" and vector.Z == 3)

	-- Confirmación de guardado en memoria
	local okSave, messageSave = prefs:Save()
	check("save confirma en memoria", okSave == true and messageSave == "memoria")
	check("save deja registro", typeof(prefs:GetLastSave()) == "table" and prefs:GetLastSave().ok == true)

	-- Tema y repintado
	local beforeAccent = window.titleLabel.TextColor3
	lib:Theme("light")
	check("tema aplicado", lib.theme.Name == "light")
	check("título repintado", window.titleLabel.TextColor3 ~= beforeAccent)
	check("toggle repintado", toggle._root.BackgroundColor3 == lib.theme.Tokens.surfaceAlt)
	lib:Theme("white")
	check("alias de tema", lib.theme.Name == "light")
	lib:Theme("desconocido")
	check("tema por defecto", lib.theme.Name == "dark")

	-- Notificaciones y limpieza
	local notifier = lib:Notification()
	local record = notifier:Notify("info", "t", "c", 5)
	check("notificación creada", #notifier.live == 1)
	check("notificación con scope", record.scope:Count() == 1)
	notifier:dismiss(record)
	check("notificación liberada", #notifier.live == 0 and record.scope:Count() == 0 and record.thread == nil)

	-- Destrucción
	local before = #lib:GetWindows()
	window:Destroy()
	check("ventana fuera del registro", #lib:GetWindows() == before - 1)
	check("raíz destruida", window.root.Parent == nil)
	check("controles liberados", #section:GetControls() == 0)

	lib:Destroy()
	check("gui destruida", lib.gui.Parent == nil)
	check("registro vacío", #lib:GetWindows() == 0)

	print(("RESULTADO: %d pasadas, %d fallidas"):format(passed, failed))
	if failed == 0 then
		print("TODAS LAS PRUEBAS DE COMPONENTES PASARON")
	end

	return passed, failed
end

return SmokeTest
