--[[ Iconografía vectorial, sin assets externos. ]]

local Icons = {}

local function box(parent, size, position)
	local frame = Instance.new("Frame")
	frame.Size = size
	frame.Position = position
	frame.BackgroundColor3 = Color3.fromRGB(160, 160, 160)
	frame.BorderSizePixel = 0
	frame.Parent = parent
	return frame
end

local drawers = {}

drawers.dashboard = function(parent)
	box(parent, UDim2.new(0, 5, 0, 5), UDim2.new(0, 1, 0, 1))
	box(parent, UDim2.new(0, 5, 0, 5), UDim2.new(0, 8, 0, 1))
	box(parent, UDim2.new(0, 5, 0, 5), UDim2.new(0, 1, 0, 8))
	box(parent, UDim2.new(0, 5, 0, 5), UDim2.new(0, 8, 0, 8))
end

drawers.combat = function(parent)
	box(parent, UDim2.new(0, 3, 0, 11), UDim2.new(0, 3, 0, 1))
	box(parent, UDim2.new(0, 3, 0, 7), UDim2.new(0, 8, 0, 3))
end

drawers.visual = function(parent)
	local ring = box(parent, UDim2.new(0, 12, 0, 12), UDim2.new(0, 1, 0, 1))
	ring.BackgroundTransparency = 1
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(160, 160, 160)
	stroke.Thickness = 1.5
	stroke.Parent = ring
	box(parent, UDim2.new(0, 4, 0, 4), UDim2.new(0, 5, 0, 5))
end

drawers.settings = function(parent)
	box(parent, UDim2.new(0, 12, 0, 2), UDim2.new(0, 1, 0, 3))
	box(parent, UDim2.new(0, 12, 0, 2), UDim2.new(0, 1, 0, 9))
end

drawers.misc = function(parent)
	box(parent, UDim2.new(0, 3, 0, 6), UDim2.new(0, 2, 0, 6))
	box(parent, UDim2.new(0, 3, 0, 10), UDim2.new(0, 6, 0, 2))
	box(parent, UDim2.new(0, 3, 0, 4), UDim2.new(0, 10, 0, 8))
end

function Icons.draw(parent, kind, color)
	local holder = Instance.new("Frame")
	holder.Size = UDim2.new(0, 14, 0, 14)
	holder.BackgroundTransparency = 1
	holder.Parent = parent
	local drawer = drawers[kind]
	if drawer then
		drawer(holder)
		if color then Icons.tint(holder, color) end
	end
	return holder
end

function Icons.tint(holder, color)
	for _, child in ipairs(holder:GetDescendants()) do
		if child:IsA("Frame") then child.BackgroundColor3 = color
		elseif child:IsA("UIStroke") then child.Color = color end
	end
end

return Icons
