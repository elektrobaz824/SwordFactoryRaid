--[[
	Loads saved profile once (via PlayerDataCache) and mirrors numeric stats into the live game:
	- leaderstats IntValues (for UI / other scripts that expect them)
	- Player attributes (replicated to client for StatsHUD)

	Supports flat keys on the save table and optional nested save.Stats { ... }.
]]

local Players = game:GetService("Players")

local PlayerDataCache = require(script.Parent.PlayerDataCache)

local function flattenNumericStats(raw: any): { [string]: number }
	local out: { [string]: number } = {}
	if type(raw) ~= "table" then
		return out
	end
	for k, v in raw do
		if type(k) == "string" and type(v) == "number" then
			out[k] = v
		end
	end
	local nested = raw :: any
	if type(nested.Stats) == "table" then
		for k, v in nested.Stats do
			if type(k) == "string" and type(v) == "number" then
				out[k] = v
			end
		end
	end
	return out
end

local function ensureInt(folder: Folder, name: string, value: number)
	local v = folder:FindFirstChild(name)
	if not v then
		v = Instance.new("IntValue")
		v.Name = name
		v.Parent = folder
	end
	if v:IsA("IntValue") then
		v.Value = math.floor(value)
	end
end

local function pickExpCurrent(flat: { [string]: number }): number?
	return flat.Experience or flat.XP or flat.Exp
end

local function pickExpMax(flat: { [string]: number }): number?
	return flat.MaxExperience or flat.RequiredXP or flat.MaxExp
end

-- Replicated to client (avoid flooding Player with every numeric field in the save)
local ATTR_ALLOW: { [string]: boolean } = {
	Strength = true,
	Speed = true,
	Health = true,
	Level = true,
	Experience = true,
	XP = true,
	Exp = true,
	MaxExperience = true,
	RequiredXP = true,
	MaxExp = true,
}

local function replicateToPlayer(player: Player, data: any)
	local flat = flattenNumericStats(data)

	for key, num in flat do
		if ATTR_ALLOW[key] then
			player:SetAttribute(key, num)
		end
	end
	local expCur = pickExpCurrent(flat)
	local expMax = pickExpMax(flat)
	if type(expCur) == "number" then
		player:SetAttribute("Experience", expCur)
	end
	if type(expMax) == "number" then
		player:SetAttribute("MaxExperience", expMax)
	end

	local ls = player:FindFirstChild("leaderstats")
	if not ls then
		ls = Instance.new("Folder")
		ls.Name = "leaderstats"
		ls.Parent = player
	end
	if not ls:IsA("Folder") then
		return
	end

	for _, key in { "Strength", "Speed", "Health", "Level" } do
		local n = flat[key]
		if type(n) == "number" then
			ensureInt(ls, key, n)
		end
	end

	local expCur = pickExpCurrent(flat)
	local expMax = pickExpMax(flat)
	if type(expCur) == "number" then
		ensureInt(ls, "Experience", expCur)
	end
	if type(expMax) == "number" then
		ensureInt(ls, "MaxExperience", expMax)
	end
end

local function onPlayerAdded(player: Player)
	local data = PlayerDataCache.load(player)
	replicateToPlayer(player, data)
end

for _, p in Players:GetPlayers() do
	task.spawn(onPlayerAdded, p)
end

Players.PlayerAdded:Connect(onPlayerAdded)

return {}
