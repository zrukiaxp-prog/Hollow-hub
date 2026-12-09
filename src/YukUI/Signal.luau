--[[ Señal mínima. Las conexiones devueltas son desconectables. ]]

local Signal = {}
Signal.__index = Signal

function Signal.new()
	return setmetatable({ _handlers = {} }, Signal)
end

function Signal:Connect(fn)
	local entry = { fn = fn }
	table.insert(self._handlers, entry)
	return {
		Disconnect = function()
			local index = table.find(self._handlers, entry)
			if index then table.remove(self._handlers, index) end
		end,
	}
end

function Signal:Fire(...)
	for index = #self._handlers, 1, -1 do
		local entry = self._handlers[index]
		if entry then
			local ok, err = pcall(entry.fn, ...)
			if not ok then warn("[YukUI] handler: " .. tostring(err)) end
		end
	end
end

function Signal:Clear()
	table.clear(self._handlers)
end

return Signal
