--[[ Construcción, hit-test de GUI, arrastre, redimensionado y matemática. Solo API oficial. ]]

local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local Players = game:GetService("Players")

local Util = {}

function Util.create(class, props, parent)
	local instance = Instance.new(class)
	for key, value in props do instance[key] = value end
	if parent then instance.Parent = parent end
	return instance
end

function Util.corner(instance, radius)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, radius)
	corner.Parent = instance
	return corner
end

function Util.stroke(instance, color, transparency)
	local stroke = Instance.new("UIStroke")
	stroke.Color = color
	stroke.Thickness = 1
	stroke.Transparency = transparency or 0.6
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = instance
	return stroke
end

function Util.padding(instance, left, right, top, bottom)
	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0, left or 0)
	padding.PaddingRight = UDim.new(0, right or 0)
	padding.PaddingTop = UDim.new(0, top or 0)
	padding.PaddingBottom = UDim.new(0, bottom or 0)
	padding.Parent = instance
	return padding
end

function Util.tween(instance, info, props)
	local tween = TweenService:Create(instance, info, props)
	tween:Play()
	return tween
end

function Util.clamp(value, low, high)
	if high < low then return low end
	return math.max(low, math.min(high, value))
end

-- Rejilla exacta sobre min: min + n*step, recortado al rango.
function Util.snap(value, min, max, step)
	local grid = step > 0 and step or 1
	local snapped = min + math.floor((value - min) / grid + 0.5) * grid
	return Util.clamp(snapped, min, max)
end

function Util.isTouch()
	return UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
end

function Util.pickParent(override)
	if override then return override end
	return Players.LocalPlayer:WaitForChild("PlayerGui")
end

local function playerGui()
	local player = Players.LocalPlayer
	return player and player:FindFirstChildOfClass("PlayerGui")
end

local function objectsAt(position)
	local gui = playerGui()
	if not gui then return nil end
	local ok, objects = pcall(function()
		return gui:GetGuiObjectsAtPosition(position.X, position.Y)
	end)
	if not ok then return nil end
	return objects
end

-- ¿Hay algún GuiObject bajo la posición?
function Util.guiAt(position, ancestor)
	local objects = objectsAt(position)
	if not objects then return false end
	for _, object in ipairs(objects) do
		if ancestor then
			if object == ancestor or object:IsDescendantOf(ancestor) then return true end
		else
			return true
		end
	end
	return false
end

-- ¿Hay un GuiButton bajo la posición? Se usa para no arrastrar desde botones.
function Util.buttonAt(position)
	local objects = objectsAt(position)
	if not objects then return false end
	for _, object in ipairs(objects) do
		if object:IsA("GuiButton") then return true end
	end
	return false
end

-- Arrastre unificado ratón/táctil. `onDrag` recibe y devuelve la posición candidata.
function Util.drag(scope, target, handle, onStart, onDrag)
	local activeInput
	local origin
	local startPosition

	scope:Add(handle.InputBegan:Connect(function(input)
		local kind = input.UserInputType
		if kind ~= Enum.UserInputType.MouseButton1
			and kind ~= Enum.UserInputType.Touch then
			return
		end
		if Util.buttonAt(input.Position) then return end
		activeInput = input
		origin = input.Position
		startPosition = target.Position
		if onStart then onStart() end
	end))

	scope:Add(UserInputService.InputChanged:Connect(function(input)
		if not activeInput then return end
		local kind = input.UserInputType
		if kind == Enum.UserInputType.MouseMovement then
		elseif kind == Enum.UserInputType.Touch and input == activeInput then
		else
			return
		end
		local delta = input.Position - origin
		local candidate = UDim2.new(
			startPosition.X.Scale, startPosition.X.Offset + delta.X,
			startPosition.Y.Scale, startPosition.Y.Offset + delta.Y
		)
		target.Position = onDrag and onDrag(candidate) or candidate
	end))

	scope:Add(UserInputService.InputEnded:Connect(function(input)
		if input == activeInput then activeInput = nil end
	end))
end

-- Redimensionado con límites dinámicos: getMin y getMax devuelven Vector2.
function Util.resize(scope, target, handle, getMin, getMax, onApply)
	local activeInput
	local origin
	local startSize

	scope:Add(handle.InputBegan:Connect(function(input)
		local kind = input.UserInputType
		if kind ~= Enum.UserInputType.MouseButton1
			and kind ~= Enum.UserInputType.Touch then
			return
		end
		activeInput = input
		origin = input.Position
		startSize = target.AbsoluteSize
	end))

	scope:Add(UserInputService.InputChanged:Connect(function(input)
		if not activeInput then return end
		local kind = input.UserInputType
		if kind == Enum.UserInputType.MouseMovement then
		elseif kind == Enum.UserInputType.Touch and input == activeInput then
		else
			return
		end
		local minSize = getMin()
		local maxSize = getMax()
		local delta = input.Position - origin
		local width = Util.clamp(startSize.X + delta.X, minSize.X, maxSize.X)
		local height = Util.clamp(startSize.Y + delta.Y, minSize.Y, maxSize.Y)
		target.Size = UDim2.new(0, width, 0, height)
		if onApply then onApply(width, height) end
	end))

	scope:Add(UserInputService.InputEnded:Connect(function(input)
		if input == activeInput then activeInput = nil end
	end))
end

return Util
