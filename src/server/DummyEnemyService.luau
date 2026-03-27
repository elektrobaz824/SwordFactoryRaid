local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local MAX_HEALTH = 100

local humanoid: Humanoid? = nil
local head: BasePart? = nil
local billboardGui: BillboardGui? = nil
local healthLabel: TextLabel? = nil

local function debugPrint(message: string)
	print("[DummyEnemyService]", message)
end

local function debugWarn(message: string)
	warn("[DummyEnemyService]", message)
end

local function getDummy(): Model?
	-- Try the expected path first: Workspace.RaidMap.DummyEnemy
	local raidMap = Workspace:FindFirstChild("RaidMap")
	if raidMap and raidMap:IsA("Model") then
		local dummyInRaid = raidMap:FindFirstChild("DummyEnemy")
		if dummyInRaid and dummyInRaid:IsA("Model") then
			debugPrint("DummyEnemy model found under Workspace.RaidMap.")
			return dummyInRaid
		end
	end

	-- Fallback: search anywhere in Workspace for a model named DummyEnemy
	debugWarn("RaidMap/DummyEnemy not found at expected path. Searching Workspace descendants for DummyEnemy...")
	for _, inst in Workspace:GetDescendants() do
		if inst:IsA("Model") and inst.Name == "DummyEnemy" then
			debugPrint("DummyEnemy model found via Workspace search.")
			return inst
		end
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

	updateHealthText()
end

local function ensureHealthInitialized()
	if not humanoid then
		return
	end

	if humanoid.MaxHealth ~= MAX_HEALTH then
		humanoid.MaxHealth = MAX_HEALTH
	end

	if humanoid.Health <= 0 or humanoid.Health > humanoid.MaxHealth then
		humanoid.Health = humanoid.MaxHealth
	end
end

local function setupHumanoid(dummy: Model)
	local h = dummy:FindFirstChildOfClass("Humanoid")
	local hd = dummy:FindFirstChild("Head")

	if not h then
		debugWarn("DummyEnemy Humanoid not found.")
		return
	end

	if not hd or not hd:IsA("BasePart") then
		debugWarn("DummyEnemy Head not found or not a BasePart.")
		return
	end

	humanoid = h
	head = hd

	ensureHealthInitialized()
	createBillboardGui()
	updateHealthText()

	humanoid.HealthChanged:Connect(function()
		updateHealthText()
	end)

	humanoid.Died:Connect(function()
		debugPrint("DummyEnemy died.")
		updateHealthText()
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
	if not humanoid then
		debugWarn("Cannot reset dummy: humanoid missing.")
		return
	end

	debugPrint("Resetting DummyEnemy health from chat command.")
	ensureHealthInitialized()
	updateHealthText()
end

local function handleChat(player: Player, message: string)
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
	player.Chatted:Connect(function(message: string)
		handleChat(player, message)
	end)
end

local function setupChatListeners()
	for _, player in Players:GetPlayers() do
		connectPlayer(player)
	end

	Players.PlayerAdded:Connect(function(player: Player)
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

