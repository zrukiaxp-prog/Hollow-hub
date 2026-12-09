--[[ Dueño de recursos. Cada objeto registra aquí únicamente sus conexiones. ]]

local Scope = {}
Scope.__index = Scope

function Scope.new()
	return setmetatable({ _items = {} }, Scope)
end

function Scope:Add(item)
	if item then table.insert(self._items, item) end
	return item
end

function Scope:Clear()
	for index = #self._items, 1, -1 do
		local item = self._items[index]
		self._items[index] = nil
		pcall(function() item:Disconnect() end)
	end
	table.clear(self._items)
end

function Scope:Count()
	return #self._items
end

return Scope
