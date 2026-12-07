--!strict
-- HollowVisualSettings 1.3: local visual quality settings.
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
		local class = obj.ClassName
		if class ~= "BloomEffect" and class ~= "SunRaysEffect" then return end
		if obj:IsA("PostEffect") then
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
