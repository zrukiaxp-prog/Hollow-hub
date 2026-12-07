local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UI = require(ReplicatedStorage:WaitForChild("HollowUI"))
local Visual = require(ReplicatedStorage:WaitForChild("HollowVisualSettings"))
local root = Instance.new("Folder")
local changed = Instance.new("BindableEvent")
local controller = Visual.new(root, function() return nil end, changed.Event)
local bloom = Instance.new("BloomEffect")
bloom.Enabled = true
bloom.Parent = root
local atmosphere = Instance.new("Atmosphere")
atmosphere.Density = 0.37
atmosphere.Parent = root
local density = atmosphere.Density
local passed, failed = 0, 0
local function check(name, condition)
	if condition then
		passed = passed + 1
		print("[HOLLOW UI TEST] PASS: " .. name)
	else
		failed = failed + 1
		warn("[HOLLOW UI TEST] FAIL: " .. name)
	end
end
local window
local ok, err = xpcall(function()
	UI:Theme("Crimson")
	window = UI:AddWindow("Hollow Hub", "Prueba Anti-Lag V1.4")
	local section = window:AddTab("Rendimiento"):AddSection("Graficos", "left")
	local toggle = section:AddVisualSettings(controller)
	check("Estado inicial OFF", not toggle:Get() and not controller:IsEnabled() and bloom.Enabled)
	toggle:Value(true)
	check("Interruptor activa modulo", toggle:Get() and controller:IsEnabled())
	check("Bloom desactivado", not bloom.Enabled)
	check("Atmosphere intacta", atmosphere.Density == density)
	toggle:Value(false)
	check("Interruptor desactiva modulo", not toggle:Get() and not controller:IsEnabled())
	check("Bloom restaurado", bloom.Enabled)
	for i = 1, 5 do
		toggle:Value(true)
		toggle:Value(false)
	end
	check("Cinco ciclos", bloom.Enabled and not controller:IsEnabled())
	toggle:Value(true)
	window:Destroy()
	window = nil
	check("Cerrar UI restaura efectos", bloom.Enabled and not controller:IsEnabled())
end, debug.traceback)
if window then window:Destroy() end
controller:Destroy()
changed:Destroy()
root:Destroy()
if not ok then warn("[HOLLOW UI TEST] ERROR: " .. tostring(err)) end
print(("Correctas: %d/8 | Fallidas: %d"):format(passed, failed))
if ok and passed == 8 and failed == 0 then
	print("[HOLLOW UI TEST] ALL PASSED: 8/8")
else
	warn("[HOLLOW UI TEST] VALIDACION INCOMPLETA")
end
