local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PlayerDataCache = require(script.Parent.PlayerDataCache)

local function debugPrint(message: string)
	print("[RaidLoadoutService]", message)
end

local function debugWarn(message: string)
	warn("[RaidLoadoutService]", message)
end

local VALID_SWORDS = {
	CopperSword = true,
	IronSword = true,
	GoldSword = true,
	DiamondSword = true,
}

local function getSwordContainer(): Instance?
	local toolsFolder = ReplicatedStorage:FindFirstChild("Tools")
	if not toolsFolder then
		debugWarn("ReplicatedStorage.Tools folder not found.")
		return nil
	end

	local swordsFolder = toolsFolder:FindFirstChild("Swords")
	if not swordsFolder then
		debugWarn("ReplicatedStorage.Tools.Swords folder not found.")
		return nil
	end

	return swordsFolder
end

local function loadPlayerData(player: Player): any
	debugPrint(string.format("Reading cached profile for player %s (UserId=%s)...", player.Name, tostring(player.UserId)))
	local data = PlayerDataCache.ensure(player)
	debugPrint(string.format("Profile for %s: %s", player.Name, typeof(data)))
	return data
end

local function grantEquippedSword(player: Player)
	debugPrint(string.format("Handling loadout for player %s", player.Name))

	local data = loadPlayerData(player)
	if not data or typeof(data) ~= "table" then
		debugWarn(string.format("No valid data table for %s. (data is %s)", player.Name, typeof(data)))
		return
	end

	local equippedSword = data.EquippedSword
	debugPrint(string.format("EquippedSword for %s: %s", player.Name, tostring(equippedSword)))

	if typeof(equippedSword) ~= "string" or equippedSword == "" then
		debugWarn(string.format("No equipped sword saved for %s.", player.Name))
		return
	end

	if not VALID_SWORDS[equippedSword] then
		debugWarn(string.format("EquippedSword '%s' for %s is not a valid raid sword.", equippedSword, player.Name))
		return
	end

	local swordsFolder = getSwordContainer()
	if not swordsFolder then
		debugWarn("Cannot grant sword: Swords folder missing.")
		return
	end

	local swordTool = swordsFolder:FindFirstChild(equippedSword)
	if not swordTool or not swordTool:IsA("Tool") then
		debugWarn(string.format("Sword tool '%s' not found or not a Tool in ReplicatedStorage.Tools.Swords.", equippedSword))
		return
	end

	debugPrint(string.format("Sword tool '%s' found for %s. Preparing to grant.", equippedSword, player.Name))

	local backpack = player:FindFirstChildOfClass("Backpack")
	if not backpack then
		-- Wait a bit for Backpack to exist, but do not yield forever.
		debugPrint(string.format("Backpack not found immediately for %s, waiting briefly...", player.Name))
		local deadline = os.clock() + 10
		repeat
			task.wait(0.2)
			backpack = player:FindFirstChildOfClass("Backpack")
		until backpack or os.clock() > deadline
	end

	if not backpack then
		debugWarn(string.format("Backpack still not available for %s. Cannot grant sword.", player.Name))
		return
	end

	local cloned = swordTool:Clone()
	cloned.Name = equippedSword
	cloned.Parent = backpack

	debugPrint(string.format("Sword '%s' granted successfully to %s (placed in Backpack).", equippedSword, player.Name))

	-- Additionally place a visible instance on the character so the player can use it
	-- even if the default Backpack UI is hidden in this place.
	local character = player.Character or player.CharacterAdded:Wait()
	if character then
		local equippedClone = swordTool:Clone()
		equippedClone.Name = equippedSword
		equippedClone.Parent = character
		debugPrint(string.format("Also placed sword '%s' on character for %s.", equippedSword, player.Name))
	end
end

local function onPlayerAdded(player: Player)
	debugPrint(string.format("Player joined raid place: %s (UserId=%d)", player.Name, player.UserId))

	task.spawn(function()
		grantEquippedSword(player)
	end)
end

debugPrint("RaidLoadoutService starting up.")

for _, player in Players:GetPlayers() do
	onPlayerAdded(player)
end

Players.PlayerAdded:Connect(onPlayerAdded)

debugPrint("RaidLoadoutService initialized and listening for players.")

return {}

