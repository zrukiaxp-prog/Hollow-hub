--!strict
-- HollowVisualSettings: local visual-quality settings for authorized Roblox experiences.
-- ModuleScript. Does not alter Atmosphere, gameplay, remotes, or device identity.

local Lighting = game:GetService("Lighting")
local Workspace = game:GetService("Workspace")

local Visual = {}
local active = false
local originals: {[PostEffect]: boolean} = {}
local rootConnections: {RBXScriptConnection} = {}
local cameraConnection: RBXScriptConnection? = nil
local watchedCamera: Camera? = nil

local function isSupported(effect: Instance): boolean
	return effect:IsA("BloomEffect") or effect:IsA("SunRaysEffect")
end

local function apply(instance: Instance)
	if not active or not instance:IsA("PostEffect") or not isSupported(instance) then
		return
	end
	if originals[instance] == nil then
		originals[instance] = instance.Enabled
	end
	instance.Enabled = false
end

local function restoreEffect(effect: PostEffect)
	local value = originals[effect]
	if value == nil then return end
	originals[effect] = nil
	local ok, err = pcall(function()
		effect.Enabled = value
	end)
	if not ok then warn("[HollowVisualSettings] Restore: " .. tostring(err)) end
end

local function scan(root: Instance)
	for _, descendant in ipairs(root:GetDescendants()) do
		apply(descendant)
	end
end

local function updateCamera()
	if cameraConnection then cameraConnection:Disconnect(); cameraConnection = nil end
	local previous = watchedCamera
	if previous then
		local restore: {PostEffect} = {}
		for effect in pairs(originals) do
			if effect:IsDescendantOf(previous) then table.insert(restore, effect) end
		end
		for _, effect in ipairs(restore) do restoreEffect(effect) end
	end
	watchedCamera = Workspace.CurrentCamera
	local camera = watchedCamera
	if active and camera then
		cameraConnection = camera.DescendantAdded:Connect(apply)
		scan(camera)
	end
end

function Visual:SetEnabled(enabled: boolean)
	if active == enabled then return end
	active = enabled
	if active then
		table.insert(rootConnections, Lighting.DescendantAdded:Connect(apply))
		table.insert(rootConnections, Workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(updateCamera))
		scan(Lighting)
		updateCamera()
	else
		for _, connection in ipairs(rootConnections) do connection:Disconnect() end
		table.clear(rootConnections)
		if cameraConnection then cameraConnection:Disconnect(); cameraConnection = nil end
		watchedCamera = nil
		local restore: {PostEffect} = {}
		for effect in pairs(originals) do table.insert(restore, effect) end
		for _, effect in ipairs(restore) do restoreEffect(effect) end
	end
end

function Visual:IsEnabled(): boolean
	return active
end

function Visual:Destroy()
	self:SetEnabled(false)
end

return Visual
