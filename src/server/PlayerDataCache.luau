--[[
	Single DataStore read per player session (SwordTycoon_PlayerData_v1).
	Other server scripts should use ensure() instead of calling GetAsync again.
]]

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")

local DATA_STORE_NAME = "SwordTycoon_PlayerData_v1"
local store = DataStoreService:GetDataStore(DATA_STORE_NAME)

type Entry = { loaded: boolean, data: any }

local cache: { [number]: Entry } = {}

local PlayerDataCache = {}

local function debugPrint(msg: string)
	print("[PlayerDataCache]", msg)
end

function PlayerDataCache.load(player: Player): any
	local uid = player.UserId
	local entry = cache[uid]
	if entry and entry.loaded then
		return entry.data
	end

	local ok, result = pcall(function()
		return store:GetAsync(uid)
	end)
	if not ok then
		debugPrint(string.format("GetAsync failed for %s: %s", player.Name, tostring(result)))
		cache[uid] = { loaded = true, data = nil }
		return nil
	end

	local data = type(result) == "table" and result or nil
	cache[uid] = { loaded = true, data = data }
	return data
end

function PlayerDataCache.ensure(player: Player): any
	return PlayerDataCache.load(player)
end

function PlayerDataCache.getIfLoaded(player: Player): any
	local entry = cache[player.UserId]
	if entry and entry.loaded then
		return entry.data
	end
	return nil
end

function PlayerDataCache.clear(player: Player)
	cache[player.UserId] = nil
end

Players.PlayerRemoving:Connect(function(player)
	PlayerDataCache.clear(player)
end)

return PlayerDataCache
