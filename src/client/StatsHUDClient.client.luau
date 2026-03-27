--[[
	StatsHUD → MainHud (StarterGui / PlayerGui)

	HP bar fill: Humanoid Health / MaxHealth (RaidCombatService applies max from saved Health stat).
	HP bar text (optional): HP_TEXT_NAME under HPBarContainer (default "HPLabel").
	Saved stats (Strength, Speed, Health points, Level): STAT_LABEL_BY_ATTRIBUTE, any depth under MainHud.

	EXP: leaderstats IntValues or Player attributes Experience + MaxExperience / ExpToNext.

	Startup: no long blocking wait when UI is already under PlayerGui (StarterGui); late ScreenGui uses ChildAdded + background WaitForChild.
]]

local Players = game:GetService("Players")

local SCREEN_GUI = "StatsHUD"
local MAIN_FRAME = "MainHud"
local HP_CONTAINER = "HPBarContainer"
local EXP_CONTAINER = "EXPBarContainer"
local HP_FILL_NAME = "HPFill"
local EXP_FILL_NAME = "Fill"

-- Optional: TextLabel names inside each container (recursive under container). nil = disabled.
local HP_TEXT_NAME: string? = "HPLabel"
local EXP_TEXT_NAME: string? = nil

-- Optional: under MainHud, TextLabels named by value — show DataStore-backed Player attributes
local STAT_LABEL_BY_ATTRIBUTE: { [string]: string } = {
	Strength = "StrengthValue",
	Speed = "SpeedValue",
	Health = "HealthStatValue",
	Level = "LevelValue",
}

local player = Players.LocalPlayer

-- Prefer FindFirstChild so we don't block when instances already exist (StarterGui clone).
local function waitPath(root: Instance?, path: { string }, timeout: number?): Instance?
	local current: Instance? = root
	local t = timeout or 6
	for _, name in path do
		if not current then
			return nil
		end
		local nextInst = current:FindFirstChild(name)
		if not nextInst then
			nextInst = current:WaitForChild(name, t)
		end
		current = nextInst
	end
	return current
end

local function findStatsScreenNow(): ScreenGui?
	local pg = player:FindFirstChild("PlayerGui")
	if not pg then
		return nil
	end
	local screen = pg:FindFirstChild(SCREEN_GUI)
	if screen and screen:IsA("ScreenGui") then
		return screen
	end
	return nil
end

local function resolveFillUnderScreen(screen: ScreenGui, containerName: string, fillName: string): GuiObject?
	local path = { MAIN_FRAME, containerName, fillName }
	local inst = waitPath(screen, path, 6)
	if not inst or not inst:IsA("GuiObject") then
		warn("[StatsHUDClient] Fill not found:", table.concat(path, "."))
		return nil
	end
	return inst :: GuiObject
end

local function resolveOptionalText(containerName: string, textName: string?): TextLabel?
	if not textName then
		return nil
	end
	local pg = player:FindFirstChild("PlayerGui")
	if not pg then
		return nil
	end
	local screen = pg:FindFirstChild(SCREEN_GUI)
	if not screen then
		return nil
	end
	local container = screen:FindFirstChild(MAIN_FRAME)
		container = container and container:FindFirstChild(containerName)
	local label = container and container:FindFirstChild(textName, true)
	if label and label:IsA("TextLabel") then
		return label
	end
	return nil
end

local function applyHealthVisuals(fill: GuiObject, humanoid: Humanoid, textLabel: TextLabel?)
	local maxH = math.max(humanoid.MaxHealth, 1e-4)
	local ratio = math.clamp(humanoid.Health / maxH, 0, 1)
	fill.Size = UDim2.new(ratio, 0, 1, 0)
	if textLabel then
		textLabel.Text = string.format("%d / %d", math.floor(humanoid.Health + 0.5), math.floor(humanoid.MaxHealth + 0.5))
	end
end

local function getExpRatio(): number
	local ls = player:FindFirstChild("leaderstats")
	if ls then
		local cur =
			ls:FindFirstChild("Experience")
			or ls:FindFirstChild("XP")
			or ls:FindFirstChild("Exp")
		local maxV = ls:FindFirstChild("MaxExperience")
			or ls:FindFirstChild("RequiredXP")
			or ls:FindFirstChild("MaxExp")
		if cur and maxV and cur:IsA("IntValue") and maxV:IsA("IntValue") and maxV.Value > 0 then
			return math.clamp(cur.Value / maxV.Value, 0, 1)
		end
	end
	local exp = player:GetAttribute("Experience")
	local maxExp = player:GetAttribute("MaxExperience") or player:GetAttribute("ExpToNext")
	if type(exp) == "number" and type(maxExp) == "number" and maxExp > 0 then
		return math.clamp(exp / maxExp, 0, 1)
	end
	return 0
end

local function applyExpVisuals(fill: GuiObject, textLabel: TextLabel?)
	local ratio = getExpRatio()
	fill.Size = UDim2.new(ratio, 0, 1, 0)
	if textLabel then
		local ls = player:FindFirstChild("leaderstats")
		local cur = ls and (ls:FindFirstChild("Experience") or ls:FindFirstChild("XP") or ls:FindFirstChild("Exp"))
		local maxV = ls
			and (ls:FindFirstChild("MaxExperience") or ls:FindFirstChild("RequiredXP") or ls:FindFirstChild("MaxExp"))
		if cur and maxV and cur:IsA("IntValue") and maxV:IsA("IntValue") then
			textLabel.Text = string.format("%d / %d", cur.Value, maxV.Value)
		else
			local exp = player:GetAttribute("Experience")
			local maxExp = player:GetAttribute("MaxExperience") or player:GetAttribute("ExpToNext")
			if type(exp) == "number" and type(maxExp) == "number" then
				textLabel.Text = string.format("%d / %d", math.floor(exp), math.floor(maxExp))
			end
		end
	end
end

-- ——— HP ———

local hpConnections: { RBXScriptConnection } = {}
local hpFill: GuiObject? = nil
local hpText: TextLabel? = nil

local function clearHpConnections()
	for _, c in hpConnections do
		c:Disconnect()
	end
	table.clear(hpConnections)
end

local function bindHumanoid(humanoid: Humanoid)
	clearHpConnections()
	if not hpFill then
		return
	end
	applyHealthVisuals(hpFill, humanoid, hpText)
	table.insert(hpConnections, humanoid.HealthChanged:Connect(function()
		if hpFill then
			applyHealthVisuals(hpFill, humanoid, hpText)
		end
	end))
	table.insert(hpConnections, humanoid:GetPropertyChangedSignal("MaxHealth"):Connect(function()
		if hpFill then
			applyHealthVisuals(hpFill, humanoid, hpText)
		end
	end))
end

local function onCharacterAdded(character: Model)
	local humanoid = character:FindFirstChildOfClass("Humanoid") :: Humanoid?
	if not humanoid then
		humanoid = character:WaitForChild("Humanoid", 8) :: Humanoid?
	end
	if not humanoid then
		return
	end
	bindHumanoid(humanoid)
end

-- ——— EXP ———

local expPermanentConns: { RBXScriptConnection } = {}
local expValueConns: { RBXScriptConnection } = {}
local expFill: GuiObject? = nil
local expText: TextLabel? = nil

local function clearExpValueConns()
	for _, c in expValueConns do
		c:Disconnect()
	end
	table.clear(expValueConns)
end

local function wireExpIntValue(iv: IntValue)
	table.insert(expValueConns, iv.Changed:Connect(function()
		if expFill then
			applyExpVisuals(expFill, expText)
		end
	end))
end

local function tryWireLeaderstats(ls: Folder)
	clearExpValueConns()
	if not expFill then
		return
	end
	local cur =
		ls:FindFirstChild("Experience")
		or ls:FindFirstChild("XP")
		or ls:FindFirstChild("Exp")
	local maxV = ls:FindFirstChild("MaxExperience")
		or ls:FindFirstChild("RequiredXP")
		or ls:FindFirstChild("MaxExp")
	if cur and maxV and cur:IsA("IntValue") and maxV:IsA("IntValue") then
		wireExpIntValue(cur)
		wireExpIntValue(maxV)
	end
	applyExpVisuals(expFill, expText)
end

local function attachLeaderstatsFolder(ls: Folder)
	tryWireLeaderstats(ls)
	table.insert(expPermanentConns, ls.ChildAdded:Connect(function()
		tryWireLeaderstats(ls)
	end))
end

local function setupExpBinding()
	if not expFill then
		return
	end
	local ls = player:FindFirstChild("leaderstats")
	if ls and ls:IsA("Folder") then
		attachLeaderstatsFolder(ls)
	end
	table.insert(expPermanentConns, player.ChildAdded:Connect(function(child)
		if child.Name == "leaderstats" and child:IsA("Folder") then
			attachLeaderstatsFolder(child)
		end
	end))
	table.insert(
		expPermanentConns,
		player:GetAttributeChangedSignal("Experience"):Connect(function()
			if expFill then
				applyExpVisuals(expFill, expText)
			end
		end)
	)
	for _, name in { "MaxExperience", "ExpToNext" } do
		table.insert(
			expPermanentConns,
			player:GetAttributeChangedSignal(name):Connect(function()
				if expFill then
					applyExpVisuals(expFill, expText)
				end
			end)
		)
	end
	applyExpVisuals(expFill, expText)
end

local function getReplicatedStatNumber(attrName: string): number
	local v = player:GetAttribute(attrName)
	if type(v) == "number" then
		return v
	end
	local ls = player:FindFirstChild("leaderstats")
	local iv = ls and ls:FindFirstChild(attrName)
	if iv and iv:IsA("IntValue") then
		return iv.Value
	end
	return 0
end

local function setupSavedStatLabels(screen: ScreenGui)
	local main = screen:FindFirstChild(MAIN_FRAME)
	if not main then
		return
	end

	local refreshByAttr: { [string]: () -> () } = {}

	for attrName, labelName in STAT_LABEL_BY_ATTRIBUTE do
		local label = main:FindFirstChild(labelName, true)
		if label and (label:IsA("TextLabel") or label:IsA("TextButton")) then
			local function refresh()
				local n = getReplicatedStatNumber(attrName)
				label.Text = tostring(math.floor(n))
			end
			refresh()
			refreshByAttr[attrName] = refresh
			player:GetAttributeChangedSignal(attrName):Connect(refresh)
		end
	end

	local function bindLeaderstatsFolder(ls: Folder)
		for attrName, refresh in refreshByAttr do
			local iv = ls:FindFirstChild(attrName)
			if iv and iv:IsA("IntValue") then
				iv.Changed:Connect(refresh)
				refresh()
			end
		end
		ls.ChildAdded:Connect(function(child)
			if not child:IsA("IntValue") then
				return
			end
			local refresh = refreshByAttr[child.Name]
			if refresh then
				child.Changed:Connect(refresh)
				refresh()
			end
		end)
	end

	local ls = player:FindFirstChild("leaderstats")
	if ls and ls:IsA("Folder") then
		bindLeaderstatsFolder(ls)
	end
	player.ChildAdded:Connect(function(child)
		if child.Name == "leaderstats" and child:IsA("Folder") then
			bindLeaderstatsFolder(child)
		end
	end)
end

local hudWired = false

local expBindingDone = false

local function wireStatsHud(screen: ScreenGui)
	if hudWired then
		return
	end
	hudWired = true

	setupSavedStatLabels(screen)
	hpFill = resolveFillUnderScreen(screen, HP_CONTAINER, HP_FILL_NAME)
	expFill = resolveFillUnderScreen(screen, EXP_CONTAINER, EXP_FILL_NAME)

	if HP_TEXT_NAME then
		hpText = resolveOptionalText(HP_CONTAINER, HP_TEXT_NAME)
	end
	if EXP_TEXT_NAME then
		expText = resolveOptionalText(EXP_CONTAINER, EXP_TEXT_NAME)
	end

	-- Always listen: bindHumanoid no-ops until hpFill exists (e.g. one-frame UI delay).
	player.CharacterAdded:Connect(onCharacterAdded)
	if player.Character then
		onCharacterAdded(player.Character)
	end

	if expFill and not expBindingDone then
		expBindingDone = true
		setupExpBinding()
	end

	if not hpFill or not hpText or not expFill then
		task.defer(function()
			if not hpFill then
				hpFill = resolveFillUnderScreen(screen, HP_CONTAINER, HP_FILL_NAME)
			end
			if not expFill then
				expFill = resolveFillUnderScreen(screen, EXP_CONTAINER, EXP_FILL_NAME)
			end
			if HP_TEXT_NAME and not hpText then
				hpText = resolveOptionalText(HP_CONTAINER, HP_TEXT_NAME)
			end
			if EXP_TEXT_NAME and not expText then
				expText = resolveOptionalText(EXP_CONTAINER, EXP_TEXT_NAME)
			end
			if expFill and not expBindingDone then
				expBindingDone = true
				setupExpBinding()
			end
			if player.Character then
				onCharacterAdded(player.Character)
			end
		end)
	end
end

local function tryStartHud(): boolean
	local screen = findStatsScreenNow()
	if screen then
		wireStatsHud(screen)
		return true
	end
	return false
end

if not tryStartHud() then
	local pg = player:FindFirstChild("PlayerGui") :: PlayerGui?
	if not pg then
		player.ChildAdded:Connect(function(ch)
			if hudWired then
				return
			end
			if ch:IsA("PlayerGui") then
				local s = ch:FindFirstChild(SCREEN_GUI)
				if s and s:IsA("ScreenGui") then
					wireStatsHud(s)
					return
				end
				ch.ChildAdded:Connect(function(c)
					if hudWired then
						return
					end
					if c.Name == SCREEN_GUI and c:IsA("ScreenGui") then
						wireStatsHud(c)
					end
				end)
				task.spawn(function()
					if hudWired then
						return
					end
					local s = ch:WaitForChild(SCREEN_GUI, 30)
					if s and s:IsA("ScreenGui") and not hudWired then
						wireStatsHud(s)
					end
				end)
			end
		end)
	else
		local conn: RBXScriptConnection?
		conn = pg.ChildAdded:Connect(function(ch)
			if hudWired then
				return
			end
			if ch.Name == SCREEN_GUI and ch:IsA("ScreenGui") then
				if conn then
					conn:Disconnect()
				end
				wireStatsHud(ch)
			end
		end)
		task.spawn(function()
			if hudWired then
				return
			end
			local s = pg:WaitForChild(SCREEN_GUI, 30)
			if s and s:IsA("ScreenGui") and not hudWired then
				if conn then
					conn:Disconnect()
				end
				wireStatsHud(s)
			end
		end)
	end
end
