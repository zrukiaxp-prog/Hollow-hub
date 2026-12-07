--!strict
-- Run as a LocalScript in an authorized test experience, with
-- HollowVisualSettings installed as a ModuleScript in ReplicatedStorage.
local Lighting = game:GetService("Lighting")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Visual = require(ReplicatedStorage:WaitForChild("HollowVisualSettings", 10) :: ModuleScript)
local fixtures: {Instance} = {}
local originalCamera = Workspace.CurrentCamera
local count = 0
local function check(name: string, condition: boolean)
	assert(condition, "[HollowVisualTests] FAIL: " .. name)
	count += 1
	print("[HollowVisualTests] PASS: " .. name)
end
local function fixture(instance: Instance, parent: Instance): Instance
	instance.Name = "HollowVisualTest_" .. instance.ClassName
	table.insert(fixtures, instance)
	instance.Parent = parent
	return instance
end
local function settle()
	task.wait()
	task.wait()
end
local function run()
	assert(not Visual:IsEnabled(), "Run in a clean test session with Visual disabled")
	local bloom = Instance.new("BloomEffect")
	bloom.Enabled = true
	fixture(bloom, Lighting)
	local rays = Instance.new("SunRaysEffect")
	rays.Enabled = false
	fixture(rays, Lighting)
	local atmosphere = Instance.new("Atmosphere")
	atmosphere.Density = 0.37
	atmosphere.Haze = 1.5
	fixture(atmosphere, Lighting)
	local density, haze = atmosphere.Density, atmosphere.Haze
	local blur = Instance.new("BlurEffect")
	blur.Enabled = true
	fixture(blur, Lighting)
	local cameraA = Instance.new("Camera")
	fixture(cameraA, Workspace)
	local cameraB = Instance.new("Camera")
	fixture(cameraB, Workspace)
	local camBloom = Instance.new("BloomEffect")
	camBloom.Enabled = true
	fixture(camBloom, cameraA)
	local camRays = Instance.new("SunRaysEffect")
	camRays.Enabled = true
	fixture(camRays, cameraB)
	Workspace.CurrentCamera = cameraA
	settle()
	Visual:SetEnabled(true)
	settle()
	check("active state", Visual:IsEnabled())
	check("Bloom disabled", not bloom.Enabled)
	check("pre-disabled SunRays unchanged", not rays.Enabled)
	check("Atmosphere unchanged", atmosphere.Density == density and atmosphere.Haze == haze)
	check("Blur untouched", blur.Enabled)
	check("current camera effect disabled", not camBloom.Enabled)
	Visual:SetEnabled(true)
	local added = Instance.new("BloomEffect")
	added.Enabled = true
	fixture(added, Lighting)
	settle()
	check("new effect disabled", not added.Enabled)
	Workspace.CurrentCamera = cameraB
	settle()
	check("old camera effect restored", camBloom.Enabled)
	check("new camera effect disabled", not camRays.Enabled)
	Visual:SetEnabled(false)
	settle()
	check("inactive state", not Visual:IsEnabled())
	check("original Bloom restored", bloom.Enabled)
	check("original false restored", not rays.Enabled)
	check("added effect restored", added.Enabled)
	check("camera B effect restored", camRays.Enabled)
	local after = Instance.new("BloomEffect")
	after.Enabled = true
	fixture(after, Lighting)
	settle()
	check("new effect after disabling untouched", after.Enabled)
	for _ = 1, 5 do
		Visual:SetEnabled(true)
		Visual:SetEnabled(false)
	end
	check("five cycles restore original values", bloom.Enabled and not rays.Enabled and after.Enabled)
	Visual:SetEnabled(true)
	Visual:Destroy()
	check("Destroy restores values", not Visual:IsEnabled() and bloom.Enabled and camRays.Enabled)
end
local ok, err = xpcall(run, debug.traceback)
Visual:Destroy()
Workspace.CurrentCamera = originalCamera
for i = #fixtures, 1, -1 do
	fixtures[i]:Destroy()
end
if not ok then
	error(tostring(err), 0)
end
print(("[HollowVisualTests] ALL PASSED: %d"):format(count))
