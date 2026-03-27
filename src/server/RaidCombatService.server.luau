local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local PlayerDataCache = require(script.Parent.PlayerDataCache)

local RaidConfigService: any
do
	local moduleScript = script.Parent:WaitForChild("RaidConfigService", 10) :: ModuleScript?
	local ok, result = pcall(function()
		return moduleScript and require(moduleScript)
	end)
	if ok and result and type(result.GetStatsConfig) == "function" then
		RaidConfigService = result
		print("[RaidCombatService] RaidConfigService loaded.")
	else
		warn("[RaidCombatService] RaidConfigService not available; using inline defaults. Error: ", tostring(result))
		RaidConfigService = {
			GetStatsConfig = function()
				return {
					BaseHealth = 100,
					HealthPerPoint = 20,
					BaseWalkSpeed = 16,
					WalkSpeedPerPoint = 0.5,
					StrengthDamagePerPoint = 2,
				}
			end,
		}
	end
end

local HIT_DEBOUNCE_SEC = 1
local ATTACK_WINDOW_SEC = 0.4
local MAX_ATTACK_RANGE_STUDS = 6

local DEFAULT_DAMAGE = {
	CopperSword = 20,
	IronSword = 30,
	GoldSword = 45,
	DiamondSword = 60,
}

local VALID_SWORD_NAMES = {
	CopperSword = true,
	IronSword = true,
	GoldSword = true,
	DiamondSword = true,
}

local dummyModel: Model? = nil
local lastHitTime: { [Player]: number } = {}
local lastActivatedTime: { [Player]: number } = {}
local attackConsumed: { [Player]: boolean } = {}

local function debugPrint(message: string)
	print("[RaidCombatService]", message)
end

local function getDummyModel(): Model?
	if dummyModel and dummyModel.Parent then
		return dummyModel
	end

	local raidMap = Workspace:FindFirstChild("RaidMap")
	if raidMap and raidMap:IsA("Model") then
		local dummy = raidMap:FindFirstChild("DummyEnemy")
		if dummy and dummy:IsA("Model") then
			dummyModel = dummy
			return dummyModel
		end
	end

	for _, inst in Workspace:GetDescendants() do
		if inst:IsA("Model") and inst.Name == "DummyEnemy" then
			dummyModel = inst
			return dummyModel
		end
	end

	return nil
end

local function getSwordDamage(tool: Tool): number
	local attr = tool:GetAttribute("Damage")
	if type(attr) == "number" and attr > 0 then
		return attr
	end
	return DEFAULT_DAMAGE[tool.Name] or 20
end

local function loadPlayerData(player: Player): any
	return PlayerDataCache.ensure(player)
end

local function getSavedStat(data: any, key: string): number
	if not data or type(data) ~= "table" then
		return 0
	end
	local root = data[key]
	if type(root) == "number" then
		return root
	end
	local st = (data :: any).Stats
	if type(st) == "table" then
		local v = st[key]
		if type(v) == "number" then
			return v
		end
	end
	return 0
end

local function isDummyEnemy(model: Model?): boolean
	if not model then
		return false
	end
	local target = getDummyModel()
	if not target then
		return false
	end
	return model == target
end

local function onSwordTouched(tool: Tool, player: Player, hitPart: BasePart)
	if not hitPart or not hitPart:IsA("BasePart") then
		debugPrint("Ignored hit: invalid hit part.")
		return
	end

	local hitModel = hitPart:FindFirstAncestorOfClass("Model")
	if not hitModel then
		debugPrint("Ignored hit: hit part has no model ancestor.")
		return
	end

	if not isDummyEnemy(hitModel) then
		debugPrint("Ignored hit: invalid target (not DummyEnemy).")
		return
	end

	local humanoid = hitModel:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 then
		debugPrint("Ignored hit: target has no valid Humanoid.")
		return
	end

	local character = player.Character
	if not character then
		return
	end
	local root = character:FindFirstChild("HumanoidRootPart")
	local dummyRoot = hitModel:FindFirstChild("HumanoidRootPart") or hitModel.PrimaryPart
	if root and dummyRoot and root:IsA("BasePart") and dummyRoot:IsA("BasePart") then
		local dist = (root.Position - dummyRoot.Position).Magnitude
		if dist > MAX_ATTACK_RANGE_STUDS then
			debugPrint(string.format("Ignored hit: too far (%.1f studs, max %d).", dist, MAX_ATTACK_RANGE_STUDS))
			return
		end
	end

	local now = os.clock()
	local lastActivated = lastActivatedTime[player]
	if not lastActivated or (now - lastActivated) > ATTACK_WINDOW_SEC then
		debugPrint("Ignored hit: no recent click (attack).")
		return
	end

	if attackConsumed[player] then
		debugPrint("Ignored hit: this click already dealt one hit.")
		return
	end

	local last = lastHitTime[player]
	if last and (now - last) < HIT_DEBOUNCE_SEC then
		debugPrint("Ignored hit: debounce.")
		return
	end

	-- Consume immediately so a second Touched in same frame/second cannot apply damage
	attackConsumed[player] = true
	lastHitTime[player] = now

	local data = loadPlayerData(player)
	local strength = getSavedStat(data, "Strength")
	local baseDamage = getSwordDamage(tool)
	local stats = RaidConfigService.GetStatsConfig()
	local finalDamage = baseDamage + (strength * stats.StrengthDamagePerPoint)

	debugPrint(string.format("Hit detected. Target validated as DummyEnemy."))
	debugPrint(string.format("Player Strength: %d", strength))
	debugPrint(string.format("Base sword damage: %d", baseDamage))
	debugPrint(string.format("StrengthDamagePerPoint config: %d", stats.StrengthDamagePerPoint))
	debugPrint(string.format("Final damage: %d", finalDamage))

	humanoid:TakeDamage(finalDamage)

	debugPrint("Damage applied successfully.")
end

local function setupTool(tool: Tool, player: Player)
	if not VALID_SWORD_NAMES[tool.Name] then
		return
	end

	local handle = tool:FindFirstChild("Handle")
	if not handle or not handle:IsA("BasePart") then
		return
	end

	debugPrint(string.format("Sword equipped by player: %s (%s)", player.Name, tool.Name))

	tool.Activated:Connect(function()
		lastActivatedTime[player] = os.clock()
		attackConsumed[player] = false
	end)

	handle.Touched:Connect(function(hitPart)
		if tool.Parent ~= player.Character then
			return
		end
		if hitPart and hitPart:IsA("BasePart") and hitPart:IsDescendantOf(player.Character) then
			return
		end
		onSwordTouched(tool, player, hitPart)
	end)
end

local function applyPlayerHealth(player: Player, character: Model)
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not humanoid then
		humanoid = character:WaitForChild("Humanoid", 5) :: Humanoid?
	end
	if not humanoid then
		debugPrint(string.format("ApplyHealth: no Humanoid for %s after wait.", player.Name))
		return
	end

	local data = loadPlayerData(player)
	local healthStat = getSavedStat(data, "Health")
	local stats = RaidConfigService.GetStatsConfig()
	local maxHealth = stats.BaseHealth + (healthStat * stats.HealthPerPoint)

	humanoid.MaxHealth = maxHealth
	humanoid.Health = maxHealth

	debugPrint(string.format("Character spawned for %s. Loaded Health stat: %d.", player.Name, healthStat))
	debugPrint(string.format("BaseHealth: %.0f, HealthPerPoint: %.1f. Final MaxHealth applied: %.0f.", stats.BaseHealth, stats.HealthPerPoint, maxHealth))
	debugPrint(string.format("Verified humanoid.MaxHealth=%.0f, humanoid.Health=%.0f", humanoid.MaxHealth, humanoid.Health))
end

local function applyPlayerSpeed(player: Player, character: Model)
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not humanoid then
		humanoid = character:WaitForChild("Humanoid", 5) :: Humanoid?
	end
	if not humanoid then
		debugPrint(string.format("ApplySpeed: no Humanoid for %s after wait.", player.Name))
		return
	end

	local data = loadPlayerData(player)
	local speedStat = getSavedStat(data, "Speed")
	local stats = RaidConfigService.GetStatsConfig()
	local walkSpeed = stats.BaseWalkSpeed + (speedStat * stats.WalkSpeedPerPoint)

	humanoid.WalkSpeed = walkSpeed

	debugPrint(string.format("Character spawned for %s. Loaded Speed stat: %d.", player.Name, speedStat))
	debugPrint(string.format("BaseWalkSpeed: %.0f, WalkSpeedPerPoint: %.1f. Final WalkSpeed applied: %.1f.", stats.BaseWalkSpeed, stats.WalkSpeedPerPoint, walkSpeed))
	debugPrint(string.format("Verified humanoid.WalkSpeed=%.1f", humanoid.WalkSpeed))
end

local function onCharacterAdded(player: Player, character: Model)
	applyPlayerHealth(player, character)
	applyPlayerSpeed(player, character)

	-- Re-apply next frame in case something (e.g. character template script) overwrote our values
	task.defer(function()
		if not character.Parent or player.Character ~= character then
			return
		end
		applyPlayerHealth(player, character)
		applyPlayerSpeed(player, character)
		debugPrint(string.format("Re-applied stats for %s (deferred).", player.Name))
	end)

	for _, child in character:GetChildren() do
		if child:IsA("Tool") then
			setupTool(child, player)
		end
	end

	character.ChildAdded:Connect(function(child)
		if child:IsA("Tool") then
			setupTool(child, player)
		end
	end)
end

local function onPlayerAdded(player: Player)
	player.CharacterAdded:Connect(function(character)
		onCharacterAdded(player, character)
	end)

	if player.Character then
		onCharacterAdded(player, player.Character)
	end
end

getDummyModel()
debugPrint("RaidCombatService ready.")

for _, player in Players:GetPlayers() do
	task.spawn(function()
		onPlayerAdded(player)
	end)
end

Players.PlayerAdded:Connect(onPlayerAdded)

return {}
