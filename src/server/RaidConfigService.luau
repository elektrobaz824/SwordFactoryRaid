--[[
	RaidConfigService
	Read-only loader for shared admin/config values from DataStore.
	Main game is the single source of truth; raid only reads.
]]

local DataStoreService = game:GetService("DataStoreService")

-- Must match main game AdminConfigService: GetDataStore(CONFIG_DATASTORE_KEY), SetAsync(CONFIG_SAVE_KEY, data).
local CONFIG_DATASTORE_NAME = "SwordTycoon_AdminConfig_v1"
local CONFIG_KEY = "Global"

local DEFAULT_STATS = {
	BaseHealth = 100,
	HealthPerPoint = 20,
	BaseWalkSpeed = 16,
	WalkSpeedPerPoint = 0.5,
	StrengthDamagePerPoint = 2,
}

local cachedConfig: { [string]: any } = {}
local loaded = false
local defaultLoggedPaths: { [string]: boolean } = {}

local function debugPrint(message: string)
	print("[RaidConfigService]", message)
end

local function getByPath(t: any, path: string): any
	if type(t) ~= "table" or type(path) ~= "string" or path == "" then
		return nil
	end
	local parts = string.split(path, ".")
	local current = t
	for _, key in parts do
		if type(current) ~= "table" then
			return nil
		end
		current = current[key]
	end
	return current
end

local function tableKeys(t: any): string
	if type(t) ~= "table" then
		return "not-a-table"
	end
	local keys = {}
	for k in t do
		table.insert(keys, tostring(k))
	end
	table.sort(keys)
	return table.concat(keys, ", ")
end

local function loadConfig(): ()
	debugPrint("GameId=" .. tostring(game.GameId) .. ", PlaceId=" .. tostring(game.PlaceId) .. " (same game = shared DataStore).")
	local configStore = DataStoreService:GetDataStore(CONFIG_DATASTORE_NAME)
	local ok, result = pcall(function()
		return configStore:GetAsync(CONFIG_KEY)
	end)

	if not ok then
		debugPrint("DataStore read failed; using defaults. Error: " .. tostring(result))
		cachedConfig = {}
	elseif type(result) == "table" then
		-- Main game saves: { Stats = { BaseHealth = ..., WalkSpeedPerPoint = ... }, ... }
		if type(result.Stats) == "table" then
			cachedConfig = result
		elseif result.BaseHealth ~= nil or result.WalkSpeedPerPoint ~= nil or result.WalkSpeedPerStatPoint ~= nil then
			cachedConfig = { Stats = result }
			debugPrint("Config has stats at top level; wrapped as Stats.")
		else
			cachedConfig = result
		end
		debugPrint("Config loaded from DataStore '" .. CONFIG_DATASTORE_NAME .. "', key='" .. CONFIG_KEY .. "'. Top-level keys: " .. tableKeys(cachedConfig) .. ".")
		local stats = type(cachedConfig.Stats) == "table" and cachedConfig.Stats or {}
		debugPrint("Stats: BaseHealth=" .. tostring(stats.BaseHealth) .. ", HealthPerPoint=" .. tostring(stats.HealthPerPoint)
			.. ", BaseWalkSpeed=" .. tostring(stats.BaseWalkSpeed) .. ", WalkSpeedPerPoint=" .. tostring(stats.WalkSpeedPerPoint)
			.. ", WalkSpeedPerStatPoint=" .. tostring(stats.WalkSpeedPerStatPoint) .. ", StrengthDamagePerPoint=" .. tostring(stats.StrengthDamagePerPoint) .. ".")
	else
		debugPrint("DataStore key '" .. CONFIG_KEY .. "' missing or not a table; using defaults.")
		cachedConfig = {}
	end
	loaded = true
end

-- Load once when module is first required
if not loaded then
	loadConfig()
end

local RaidConfigService = {}

function RaidConfigService.GetNumber(path: string, defaultValue: number, alternatePath: string?): number
	if not loaded then
		loadConfig()
	end
	local value = getByPath(cachedConfig, path)
	if type(value) ~= "number" and type(alternatePath) == "string" and alternatePath ~= "" then
		value = getByPath(cachedConfig, alternatePath)
	end
	if type(value) == "number" then
		return value
	end
	if not defaultLoggedPaths[path] then
		defaultLoggedPaths[path] = true
		debugPrint("Config path '" .. path .. "' missing or not number; using default " .. tostring(defaultValue))
	end
	return defaultValue
end

function RaidConfigService.GetStatsConfig(): { BaseHealth: number, HealthPerPoint: number, BaseWalkSpeed: number, WalkSpeedPerPoint: number, StrengthDamagePerPoint: number }
	if not loaded then
		loadConfig()
	end
	return {
		BaseHealth = RaidConfigService.GetNumber("Stats.BaseHealth", DEFAULT_STATS.BaseHealth),
		HealthPerPoint = RaidConfigService.GetNumber("Stats.HealthPerPoint", DEFAULT_STATS.HealthPerPoint),
		BaseWalkSpeed = RaidConfigService.GetNumber("Stats.BaseWalkSpeed", DEFAULT_STATS.BaseWalkSpeed),
		-- Support both names in case main game admin uses "WalkSpeedPerStatPoint"
		WalkSpeedPerPoint = RaidConfigService.GetNumber("Stats.WalkSpeedPerPoint", DEFAULT_STATS.WalkSpeedPerPoint, "Stats.WalkSpeedPerStatPoint"),
		StrengthDamagePerPoint = RaidConfigService.GetNumber("Stats.StrengthDamagePerPoint", DEFAULT_STATS.StrengthDamagePerPoint),
	}
end

return RaidConfigService
