local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local MAX_HEALTH = 100

local humanoid: Humanoid? = nil
local head: BasePart? = nil
local billboardGui: BillboardGui? = nil
local healthLabel: TextLabel? = nil
local dummyModel: Model? = nil
local dummyOriginalParent: Instance? = nil

local function debugPrint(message: string)
	print("[DummyEnemyService]", message)
end

local function debugWarn(message: string)
	warn("[DummyEnemyService]", message)
end

local function getInstancePath(inst: Instance): string
	local names = {}
	local current: Instance? = inst
	while current do
		table.insert(names, 1, current.Name)
		current = current.Parent
	end
	return table.concat(names, ".")
end

local function getDummy(): Model?
	-- Try the expected path first: Workspace.RaidMap.DummyEnemy
	local raidMap = Workspace:FindFirstChild("RaidMap")
	if raidMap and raidMap:IsA("Model") then
		local dummyInRaid = raidMap:FindFirstChild("DummyEnemy")
		if dummyInRaid and dummyInRaid:IsA("Model") then
			debugPrint("DummyEnemy model found under Workspace.RaidMap at " .. getInstancePath(dummyInRaid))
			return dummyInRaid
		end
		debugWarn("RaidMap found but DummyEnemy child not found inside it.")
	else
		debugWarn("RaidMap model not found directly under Workspace.")
	end

	-- Fallback: search anywhere in Workspace for a model named DummyEnemy
	debugWarn("Searching Workspace descendants for any Model named DummyEnemy...")
	local foundCandidates = {}
	for _, inst in Workspace:GetDescendants() do
		if inst:IsA("Model") and inst.Name == "DummyEnemy" then
			table.insert(foundCandidates, inst)
			debugPrint("Found DummyEnemy candidate at " .. getInstancePath(inst))
		end
	end

	if #foundCandidates > 0 then
		local chosen = foundCandidates[1]
		debugPrint("Using DummyEnemy candidate at " .. getInstancePath(chosen))
		return chosen
	end

	debugWarn("DummyEnemy model not found anywhere in Workspace.")
	return nil
end

local function updateHealthText()
	if not humanoid or not healthLabel then
		return
	end

	local current = math.floor(humanoid.Health)
	local max = math.floor(humanoid.MaxHealth)
	healthLabel.Text = string.format("HP: %d / %d", current, max)
end

local function createBillboardGui()
	if not head then
		debugWarn("Cannot create BillboardGui: head is missing.")
		return
	end

	if billboardGui and billboardGui.Parent == head then
		return
	end

	local newGui = Instance.new("BillboardGui")
	newGui.Name = "DummyEnemyHealthGui"
	newGui.AlwaysOnTop = true
	newGui.Size = UDim2.fromOffset(120, 40)
	newGui.StudsOffset = Vector3.new(0, 3, 0)
	newGui.MaxDistance = 100
	newGui.Adornee = head
	newGui.Parent = head

	local label = Instance.new("TextLabel")
	label.Name = "HealthLabel"
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Font = Enum.Font.GothamBold
	label.TextScaled = true
	label.TextColor3 = Color3.fromRGB(255, 255, 255)
	label.TextStrokeTransparency = 0.4
	label.Text = "HP: 0 / 0"
	label.Parent = newGui

	billboardGui = newGui
	healthLabel = label

	debugPrint("Created BillboardGui on head " .. head.Name)
	updateHealthText()
end

local function ensureHealthInitialized()
	if not humanoid then
		return
	end

	if humanoid.MaxHealth ~= MAX_HEALTH then
		debugPrint("Setting DummyEnemy MaxHealth to " .. tostring(MAX_HEALTH) .. " (was " .. tostring(humanoid.MaxHealth) .. ")")
		humanoid.MaxHealth = MAX_HEALTH
	end

	if humanoid.Health <= 0 or humanoid.Health > humanoid.MaxHealth then
		debugPrint("Resetting DummyEnemy Health to MaxHealth (" .. tostring(humanoid.MaxHealth) .. "), current was " .. tostring(humanoid.Health))
		humanoid.Health = humanoid.MaxHealth
	end
end

local function setupHumanoid(dummy: Model)
	debugPrint("Setting up humanoid for DummyEnemy at " .. getInstancePath(dummy))

	if not dummyModel then
		dummyModel = dummy
		dummyOriginalParent = dummy.Parent
		debugPrint("Cached DummyEnemy model and original parent: " .. getInstancePath(dummy))
	end

	local h = dummy:FindFirstChildOfClass("Humanoid")
	local hd = dummy:FindFirstChild("Head")

	if not h then
		debugWarn("DummyEnemy Humanoid not found directly under model. Children are:")
		for _, child in dummy:GetChildren() do
			debugWarn(" - " .. child.Name .. " (" .. child.ClassName .. ")")
		end
		return
	end

	if not hd or not hd:IsA("BasePart") then
		debugWarn("DummyEnemy Head not found or not a BasePart. Children are:")
		for _, child in dummy:GetChildren() do
			debugWarn(" - " .. child.Name .. " (" .. child.ClassName .. ")")
		end
		return
	end

	humanoid = h
	head = hd

	debugPrint("Humanoid found with MaxHealth=" .. tostring(humanoid.MaxHealth) .. ", Health=" .. tostring(humanoid.Health))

	ensureHealthInitialized()
	createBillboardGui()
	updateHealthText()

	humanoid.HealthChanged:Connect(function(newHealth: number)
		debugPrint("DummyEnemy HealthChanged to " .. tostring(newHealth))
		if newHealth <= 0 then
			debugPrint("HealthChanged detected HP <= 0, removing DummyEnemy model from world.")
			if dummyModel then
				debugPrint("HealthChanged: setting DummyEnemy.Parent = nil for " .. getInstancePath(dummyModel))
				dummyModel.Parent = nil
			else
				debugWarn("HealthChanged: dummyModel is nil, cannot remove from world.")
			end
		end
		updateHealthText()
	end)

	humanoid.Died:Connect(function()
		debugPrint("DummyEnemy Died event fired.")
		updateHealthText()

		if dummyModel then
			debugPrint("Died: Removing DummyEnemy model from world (Parent = nil) for " .. getInstancePath(dummyModel))
			dummyModel.Parent = nil
		else
			debugWarn("Died: dummyModel is nil, cannot remove from world.")
		end
	end)

	debugPrint("DummyEnemy humanoid initialized. Health system ready.")
end

local function applyHit()
	if not humanoid then
		debugWarn("Cannot hit dummy: humanoid missing.")
		return
	end

	debugPrint("Applying 25 damage to DummyEnemy from chat command.")
	humanoid:TakeDamage(25)
end

local function applyKill()
	if not humanoid then
		debugWarn("Cannot kill dummy: humanoid missing.")
		return
	end

	debugPrint("Killing DummyEnemy from chat command.")
	humanoid.Health = 0
end

local function applyReset()
	-- Re-fetch or restore dummy and humanoid to be robust after death or model removal
	local dummy = dummyModel

	if not dummy then
		debugWarn("No cached DummyEnemy model. Trying to find one in Workspace.")
		dummy = getDummy()
		if dummy then
			dummyModel = dummy
			dummyOriginalParent = dummy.Parent
			debugPrint("Cached DummyEnemy model from Workspace during reset: " .. getInstancePath(dummy))
		end
	end

	if not dummy then
		debugWarn("Cannot reset dummy: DummyEnemy model not found.")
		return
	end

	if not dummy.Parent then
		local targetParent = dummyOriginalParent or Workspace
		debugPrint("Re-parenting DummyEnemy model back into world under " .. targetParent.Name)
		dummy.Parent = targetParent
	end

	if not humanoid or humanoid.Parent ~= dummy then
		debugWarn("Humanoid missing or not under DummyEnemy model. Re-initializing humanoid.")
		setupHumanoid(dummy)
	end

	if not humanoid then
		debugWarn("Cannot reset dummy: humanoid still missing after re-initialization.")
		return
	end

	debugPrint("Resetting DummyEnemy health from chat command.")
	humanoid.MaxHealth = MAX_HEALTH
	humanoid.Health = humanoid.MaxHealth
	updateHealthText()
end

local function handleChat(player: Player, message: string)
	debugPrint(string.format("Chat from %s: %s", player.Name, message))

	local lower = string.lower(message)

	if lower == "!hitdummy" then
		debugPrint(string.format("Player %s used !hitdummy.", player.Name))
		applyHit()
	elseif lower == "!killdummy" then
		debugPrint(string.format("Player %s used !killdummy.", player.Name))
		applyKill()
	elseif lower == "!resetdummy" then
		debugPrint(string.format("Player %s used !resetdummy.", player.Name))
		applyReset()
	end
end

local function connectPlayer(player: Player)
	debugPrint("Connecting chat listener for player " .. player.Name)
	player.Chatted:Connect(function(message: string)
		handleChat(player, message)
	end)
end

local function setupChatListeners()
	debugPrint("Setting up chat listeners for existing players...")
	for _, player in Players:GetPlayers() do
		connectPlayer(player)
	end

	Players.PlayerAdded:Connect(function(player: Player)
		debugPrint("PlayerAdded: " .. player.Name .. " – connecting chat listener.")
		connectPlayer(player)
	end)
end

local function start()
	debugPrint("Service starting.")

	local dummy = getDummy()
	if not dummy then
		debugWarn("DummyEnemy setup aborted: dummy not found.")
		return
	end

	debugPrint("Setting up humanoid and UI.")
	setupHumanoid(dummy)
	setupChatListeners()

	debugPrint("Service started successfully.")
end

start()

return {}

