--[[
	Puente de preferencias del lado del servidor.
	Colocar en ServerScriptService. Sin él, el cliente usa memoria temporal.
]]

local DataStoreService = game:GetService("DataStoreService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")

local BRIDGE_NAME = "YukUIPrefsBridge"
local STORE_NAME = "YukUIPrefs_v1"
local MAX_BYTES = 60000
local MIN_WRITE_INTERVAL = 6

local existing = ReplicatedStorage:FindFirstChild(BRIDGE_NAME)
if existing and not existing:IsA("RemoteFunction") then
	existing:Destroy()
	existing = nil
end

local bridge = existing
if not bridge then
	bridge = Instance.new("RemoteFunction")
	bridge.Name = BRIDGE_NAME
	bridge.Parent = ReplicatedStorage
end

local store
do
	local ok, result = pcall(function()
		return DataStoreService:GetDataStore(STORE_NAME)
	end)
	if ok then store = result end
end

local cache = {}
local lastWrite = {}

local function keyFor(player)
	return "player_" .. tostring(player.UserId)
end

local function load(player)
	local cached = cache[player.UserId]
	if cached then return cached end
	if not store then return "{}" end
	local ok, data = pcall(function()
		return store:GetAsync(keyFor(player))
	end)
	if ok and type(data) == "string" and #data <= MAX_BYTES then
		cache[player.UserId] = data
		return data
	end
	return "{}"
end

local function save(player, payload)
	if type(payload) ~= "string" or #payload > MAX_BYTES then return false end
	cache[player.UserId] = payload
	if not store then return true end

	local now = os.clock()
	if lastWrite[player.UserId] and now - lastWrite[player.UserId] < MIN_WRITE_INTERVAL then
		return true
	end
	lastWrite[player.UserId] = now

	return (pcall(function()
		store:SetAsync(keyFor(player), payload)
	end))
end

bridge.OnServerInvoke = function(player, action, payload)
	if action == "load" then
		return load(player)
	elseif action == "save" then
		return save(player, payload)
	end
	return "{}"
end

task.spawn(function()
	while true do
		task.wait(30)
		if store then
			for userId, payload in pairs(cache) do
				local player = Players:GetPlayerByUserId(userId)
				if player then
					lastWrite[userId] = nil
					save(player, payload)
				end
			end
		end
	end
end)

Players.PlayerRemoving:Connect(function(player)
	local payload = cache[player.UserId]
	if payload and store then
		pcall(function()
			store:SetAsync(keyFor(player), payload)
		end)
	end
	cache[player.UserId] = nil
	lastWrite[player.UserId] = nil
end)
