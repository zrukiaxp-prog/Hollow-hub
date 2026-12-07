local library = (function()
-- HollowVisualSettings 1.2: local visual quality settings.
-- new() permits isolated regression tests without changing the active game camera.
local Lighting = game:GetService("Lighting")
local Workspace = game:GetService("Workspace")

local function new(root: Instance, getCamera: () -> Camera?, cameraChanged: RBXScriptSignal)
	local Visual = {}
	local active = false
	local originals: {[PostEffect]: {enabled: boolean, owner: Instance}} = {}
	local rootConnections: {RBXScriptConnection} = {}
	local cameraConnection: RBXScriptConnection? = nil
	local watchedCamera: Camera? = nil

	local function restore(effect: PostEffect)
		local record = originals[effect]
		if not record then return end
		originals[effect] = nil
		local ok, err = pcall(function() effect.Enabled = record.enabled end)
		if not ok then warn("[HollowVisualSettings] Restore: " .. tostring(err)) end
	end

	local function restoreOwner(owner: Instance?)
		local pending: {PostEffect} = {}
		for effect, record in pairs(originals) do
			if owner == nil or record.owner == owner then
				table.insert(pending, effect)
			end
		end
		for _, effect in ipairs(pending) do restore(effect) end
	end

	local function disableEffect(effect: PostEffect, owner: Instance)
		local previous = originals[effect]
		if previous and previous.owner ~= owner then
			restore(effect)
		end
		if originals[effect] == nil then
			originals[effect] = {enabled = effect.Enabled, owner = owner}
		end
		effect.Enabled = false
	end

	local function apply(obj: Instance, owner: Instance)
		if not active or not obj:IsDescendantOf(owner) then return end
		if not obj:IsA("PostEffect") then return end
		if obj:IsA("BloomEffect") or obj:IsA("SunRaysEffect") then
			disableEffect(obj, owner)
		end
	end

	local function scan(owner: Instance)
		for _, obj in ipairs(owner:GetDescendants()) do apply(obj, owner) end
	end

	local function updateCamera()
		if not active then return end
		local camera = getCamera()
		if camera == watchedCamera then return end
		if cameraConnection then cameraConnection:Disconnect(); cameraConnection = nil end
		if watchedCamera then restoreOwner(watchedCamera) end
		watchedCamera = camera
		if camera then
			cameraConnection = camera.DescendantAdded:Connect(function(obj)
				if watchedCamera == camera then apply(obj, camera) end
			end)
			scan(camera)
		end
	end

	function Visual:SetEnabled(enabled: boolean)
		if active == enabled then return end
		active = enabled
		if active then
			table.insert(rootConnections, root.DescendantAdded:Connect(function(obj) apply(obj, root) end))
			table.insert(rootConnections, cameraChanged:Connect(updateCamera))
			scan(root)
			updateCamera()
		else
			for _, connection in ipairs(rootConnections) do connection:Disconnect() end
			table.clear(rootConnections)
			if cameraConnection then cameraConnection:Disconnect(); cameraConnection = nil end
			watchedCamera = nil
			restoreOwner(nil)
		end
	end

	function Visual:IsEnabled(): boolean
		return active
	end

	function Visual:Destroy()
		self:SetEnabled(false)
	end

	return Visual
end

local Visual = new(Lighting, function() return Workspace.CurrentCamera end,
	Workspace:GetPropertyChangedSignal("CurrentCamera"))
return {new = new, SetEnabled = function(_, enabled: boolean) Visual:SetEnabled(enabled) end,
	IsEnabled = function(_) return Visual:IsEnabled() end,
	Destroy = function(_) Visual:Destroy() end}

end)()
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

runTests(library)
