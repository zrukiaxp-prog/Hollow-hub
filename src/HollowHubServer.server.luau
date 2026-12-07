--[[
Hollow Hub | optional server persistence. Place in ServerScriptService.
Stores one JSON string per player in a DataStore. Requires "Enable Studio Access to API Services"
to test in Studio. Without this script Hollow Hub keeps settings in memory only (not persistent).
]]
local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MAX_BYTES = 20000
local store = DataStoreService:GetDataStore("HollowHubConfig_v1")

local remote = Instance.new("RemoteFunction")
remote.Name = "HollowHubConfig"
remote.Parent = ReplicatedStorage

local lastCall = {}

remote.OnServerInvoke = function(player, action, payload)
    local now = os.clock()
    if lastCall[player] and now - lastCall[player] < 1 then return nil, "rate limited" end
    lastCall[player] = now
    local key = "u_" .. player.UserId

    if action == "get" then
        local ok, result = pcall(store.GetAsync, store, key)
        if not ok then
            warn("HollowHubServer get failed:", result)
            return nil, "datastore error"
        end
        return result, nil
    elseif action == "set" then
        if type(payload) ~= "string" or #payload > MAX_BYTES then return false, "invalid payload" end
        if not pcall(HttpService.JSONDecode, HttpService, payload) then return false, "invalid json" end
        local ok, err = pcall(store.SetAsync, store, key, payload)
        if not ok then
            warn("HollowHubServer set failed:", err)
            return false, "datastore error"
        end
        return true, nil
    end
    return nil, "unknown action"
end

Players.PlayerRemoving:Connect(function(p) lastCall[p] = nil end)
