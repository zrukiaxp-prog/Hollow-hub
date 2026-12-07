--!strict
-- Isolated regression test: no modification to Lighting or Workspace.CurrentCamera.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local module = require(ReplicatedStorage:WaitForChild("HollowVisualSettings", 10) :: ModuleScript)

local function runTests(library)
	local root = Instance.new("Folder")
	local lighting = Instance.new("Folder")
	lighting.Parent = root
	local cameraA = Instance.new("Camera")
	cameraA.Parent = root
	local cameraB = Instance.new("Camera")
	cameraB.Parent = root
	local camera: Camera? = cameraA
	local changed = Instance.new("BindableEvent")
	local Visual = library.new(lighting, function() return camera end, changed.Event)
	local passed, failed = 0, 0
	local function check(name: string, condition: boolean)
		if condition then
			passed += 1
			print("[HOLLOW TEST] PASS: " .. name)
		else
			failed += 1
			warn("[HOLLOW TEST] FAIL: " .. name)
		end
	end
	local function settle()
		task.wait()
		task.wait()
	end
	local ok, err = xpcall(function()
		local bloom = Instance.new("BloomEffect")
		bloom.Enabled = true
		bloom.Parent = lighting
		local rays = Instance.new("SunRaysEffect")
		rays.Enabled = false
		rays.Parent = lighting
		local atmosphere = Instance.new("Atmosphere")
		atmosphere.Density = 0.37
		atmosphere.Haze = 1.5
		atmosphere.Parent = lighting
		local density, haze = atmosphere.Density, atmosphere.Haze
		local blur = Instance.new("BlurEffect")
		blur.Enabled = true
		blur.Parent = lighting
		local camBloom = Instance.new("BloomEffect")
		camBloom.Enabled = true
		camBloom.Parent = cameraA
		local camRays = Instance.new("SunRaysEffect")
		camRays.Enabled = true
		camRays.Parent = cameraB
		Visual:SetEnabled(true)
		settle()
		check("Activacion", Visual:IsEnabled())
		check("Bloom desactivado", not bloom.Enabled)
		check("SunRays permanece desactivado", not rays.Enabled)
		check("Atmosphere intacta", atmosphere.Density == density and atmosphere.Haze == haze)
		check("Blur intacto", blur.Enabled)
		check("Efecto de camara desactivado", not camBloom.Enabled)
		Visual:SetEnabled(true)
		local added = Instance.new("BloomEffect")
		added.Enabled = true
		added.Parent = lighting
		settle()
		check("Deteccion de nuevos efectos", not added.Enabled)
		camera = cameraB
		changed:Fire()
		settle()
		check("Restauracion de camara anterior", camBloom.Enabled)
		check("Deteccion de nueva camara", not camRays.Enabled)
		Visual:SetEnabled(false)
		settle()
		check("Desactivacion", not Visual:IsEnabled())
		check("Restauracion de Bloom", bloom.Enabled)
		check("Restauracion del estado false", not rays.Enabled)
		check("Restauracion de efectos nuevos", added.Enabled)
		check("Restauracion de segunda camara", camRays.Enabled)
		local after = Instance.new("BloomEffect")
		after.Enabled = true
		after.Parent = lighting
		settle()
		check("Sin modificaciones al estar apagado", after.Enabled)
		for _ = 1, 5 do
			Visual:SetEnabled(true)
			Visual:SetEnabled(false)
		end
		check("Cinco ciclos consecutivos", bloom.Enabled and not rays.Enabled and after.Enabled)
		Visual:SetEnabled(true)
		Visual:Destroy()
		check("Limpieza y restauracion final", not Visual:IsEnabled() and bloom.Enabled and camRays.Enabled)
	end, debug.traceback)
	Visual:Destroy()
	changed:Destroy()
	root:Destroy()
	if not ok then warn("[HOLLOW TEST] ERROR: " .. tostring(err)) end
	print(("Correctas: %d/17 | Fallidas: %d"):format(passed, failed))
	if ok and passed == 17 and failed == 0 then
		print("[HOLLOW TEST] ALL PASSED: 17/17")
	else
		warn("[HOLLOW TEST] VALIDACION INCOMPLETA")
	end
end

runTests(module)
