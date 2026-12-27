local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local HttpService = game:GetService("HttpService")
local Workspace = game:GetService("Workspace")

local player = Players.LocalPlayer
local camera = Workspace.CurrentCamera

local PUSH_RADIUS = 3500
local DEFAULT_PUSH_FORCE = 170
local PUSH_FORCE = DEFAULT_PUSH_FORCE
local PUSH_UP_LIFT = 4500
local TELEKINESIS_MAX_DIST = 4599
local COOLDOWN = 0.45
local SPIN_SPEED_Y = 5000
local SPIN_SPEED_X = 5000
local DEFAULT_PULL_POWER = 4000
local DEFAULT_ROTATE_SPEED = 12
local DEFAULT_FLING_FORCE = 240
local CONFIG_FILE = "TelekinesisTool_UI_Config.json"

local function getPlayerGui(): PlayerGui
	return player:FindFirstChildOfClass("PlayerGui") or player:WaitForChild("PlayerGui")
end

local function clearOldTele()
	local bp = player:FindFirstChild("Backpack")
	if bp then
		local t = bp:FindFirstChild("TelekinesisTool")
		if t then t:Destroy() end
	end
	if player.Character then
		local t = player.Character:FindFirstChild("TelekinesisTool")
		if t then t:Destroy() end
	end
	local pg = getPlayerGui()
	for _, name in ipairs({ "TelekinesisMobileGui", "TelekinesisSelectionBox" }) do
		local inst = pg:FindFirstChild(name)
		if inst then inst:Destroy() end
	end
	local anchor = Workspace:FindFirstChild("TelekinesisTarget")
	if anchor then anchor:Destroy() end
end
clearOldTele()

local lastSimExpand = 0
local function expandSimRadius()
	local now = os.clock()
	if (now - lastSimExpand) < 1.5 then return end
	lastSimExpand = now
	pcall(function()
		if typeof(sethiddenproperty) == "function" then
			sethiddenproperty(player, "SimulationRadius", 1e6)
			sethiddenproperty(player, "MaxSimulationRadius", 1e6)
		end
	end)
end

local lastClaimClock = 0
local function tryClaimPart(part: BasePart, forceClaim: boolean?)
	if not part or part.Anchored then return end
	local now = os.clock()
	if not forceClaim and (now - lastClaimClock) < 0.45 then return end
	lastClaimClock = now

	expandSimRadius()
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then return end
	if typeof(firetouchinterest) == "function" then
		pcall(function()
			firetouchinterest(root, part, 0)
			task.delay(0.03, function()
				if root.Parent and part.Parent then
					pcall(function() firetouchinterest(root, part, 1) end)
				end
			end)
		end)
	end
end

local function isInsideHumanoidModel(inst: Instance): boolean
	local current = inst.Parent
	while current and current ~= Workspace do
		if current:FindFirstChildOfClass("Humanoid") then
			return true
		end
		current = current.Parent
	end
	return false
end

local function resolveRootPart(part: BasePart): BasePart
	local ok, root = pcall(function() return part.AssemblyRootPart end)
	if ok and root and root:IsA("BasePart") and not isInsideHumanoidModel(root) then
		return root
	end
	return part
end

local function isValidPart(inst: Instance): boolean
	if not inst:IsA("BasePart") then return false end
	if inst.Name == "TelekinesisTarget" or inst.Name == "MagnetCoreHandle" or inst.Name == "Handle" then return false end
	if player.Character and inst:IsDescendantOf(player.Character) then return false end
	if isInsideHumanoidModel(inst) then return false end
	return true
end

local teleTool: Tool? = nil
local returningToInventory = false

local function giveToolToCharacterOrBackpack(char: Model?)
	local tool = teleTool
	if not tool or returningToInventory then return end
	local bp = player:FindFirstChild("Backpack")
	if not bp then return end
	if tool.Parent == bp or (char and tool.Parent == char) then return end

	returningToInventory = true
	task.defer(function()
		returningToInventory = false
		if not teleTool or not player:FindFirstChild("Backpack") then return end
		local currentBp = player:FindFirstChild("Backpack") :: Backpack
		if teleTool.Parent ~= currentBp and (not player.Character or teleTool.Parent ~= player.Character) then
			pcall(function() teleTool.Parent = currentBp end)
		end
	end)
end

local function makeTool(name: string): Tool
	local tool = Instance.new("Tool")
	tool.Name = name
	tool.RequiresHandle = false
	tool.CanBeDropped = false
	tool.Parent = player:WaitForChild("Backpack")

	tool.AncestryChanged:Connect(function(_, parent)
		if parent == nil then
			giveToolToCharacterOrBackpack(player.Character)
		end
	end)
	return tool
end

local tweenScaleInfo = TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local tweenColorInfo = TweenInfo.new(0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

local function animateButtonColor(btn: TextButton, color: Color3)
	TweenService:Create(btn, tweenColorInfo, { BackgroundColor3 = color }):Play()
end

local FONT_CHOICES: { Enum.Font } = {
	Enum.Font.GothamBold,
	Enum.Font.GothamMedium,
	Enum.Font.Code,
	Enum.Font.ArialBold,
	Enum.Font.FredokaOne,
	Enum.Font.SciFi,
}

local BG_PALETTE: { Color3 } = {
	Color3.fromRGB(45, 130, 220),
	Color3.fromRGB(210, 65, 65),
	Color3.fromRGB(40, 175, 95),
	Color3.fromRGB(65, 115, 185),
	Color3.fromRGB(145, 70, 215),
	Color3.fromRGB(200, 120, 30),
	Color3.fromRGB(55, 55, 70),
	Color3.fromRGB(28, 28, 34),
}

local TEXT_PALETTE: { Color3 } = {
	Color3.fromRGB(255, 255, 255),
	Color3.fromRGB(255, 230, 110),
	Color3.fromRGB(120, 240, 255),
	Color3.fromRGB(140, 255, 170),
	Color3.fromRGB(255, 145, 180),
	Color3.fromRGB(20, 20, 25),
}

local BOX_PALETTE: { Color3 } = {
	Color3.fromRGB(255, 140, 0),
	Color3.fromRGB(90, 205, 255),
	Color3.fromRGB(25, 110, 255),
	Color3.fromRGB(255, 65, 90),
	Color3.fromRGB(70, 235, 135),
	Color3.fromRGB(255, 230, 75),
	Color3.fromRGB(190, 95, 255),
	Color3.fromRGB(255, 255, 255),
}

type ButtonConfig = {
	scale: number,
	posXScale: number,
	posXOffset: number,
	posYScale: number,
	posYOffset: number,
	sizeXOffset: number,
	sizeYOffset: number,
	bgColor: { number },
	textColor: { number },
	textSize: number,
	useTextScaled: boolean,
	fontIndex: number,
}

type BoxColorsConfig = {
	anchored: { number },
	unanchored: { number },
	held: { number },
}

type SettingsConfig = {
	partFlingForce: number,
	pullPower: number,
	rotateSpeed: number,
	pushForce: number,
}

local uiConfig: { [string]: any } = {}
local defaultButtonSpecs: { [string]: { pos: UDim2, size: UDim2, bg: Color3, fg: Color3, font: Enum.Font, textSize: number } } = {}
local customButtons: { [string]: TextButton } = {}
local selectedButtonName: string? = nil
local selectedBoxTarget: "anchored" | "unanchored" | "held" = "anchored"
local editMode = false
local applyButtonConfig: ((name: string) -> ())? = nil
local refreshCustomizerUI: (() -> ())? = nil

local function colorToTbl(c: Color3): { number }
	return { math.floor(c.R * 255 + 0.5), math.floor(c.G * 255 + 0.5), math.floor(c.B * 255 + 0.5) }
end

local function tblToColor(t: any, fallback: Color3): Color3
	if typeof(t) == "table" and #t >= 3 then
		return Color3.fromRGB(tonumber(t[1]) or 255, tonumber(t[2]) or 255, tonumber(t[3]) or 255)
	end
	return fallback
end

local function getBoxColorsConfig(): BoxColorsConfig
	local boxes = uiConfig._boxes
	if typeof(boxes) ~= "table" then
		boxes = {
			anchored = colorToTbl(Color3.fromRGB(255, 140, 0)),
			unanchored = colorToTbl(Color3.fromRGB(90, 205, 255)),
			held = colorToTbl(Color3.fromRGB(25, 110, 255)),
		}
		uiConfig._boxes = boxes
	end
	return boxes
end

local function getBoxColor(kind: "anchored" | "unanchored" | "held"): Color3
	local boxes = getBoxColorsConfig()
	if kind == "anchored" then
		return tblToColor(boxes.anchored, Color3.fromRGB(255, 140, 0))
	elseif kind == "held" then
		return tblToColor(boxes.held, Color3.fromRGB(25, 110, 255))
	end
	return tblToColor(boxes.unanchored, Color3.fromRGB(90, 205, 255))
end

local function getSettingsConfig(): SettingsConfig
	local s = uiConfig._settings
	if typeof(s) ~= "table" then
		s = {
			partFlingForce = DEFAULT_FLING_FORCE,
			pullPower = DEFAULT_PULL_POWER,
			rotateSpeed = DEFAULT_ROTATE_SPEED,
			pushForce = DEFAULT_PUSH_FORCE,
		}
		uiConfig._settings = s
	end

	local flingVal = tonumber(s.partFlingForce) or DEFAULT_FLING_FORCE
	s.partFlingForce = math.clamp(math.floor(flingVal + 0.5), 0, 5000)

	local pullVal = tonumber(s.pullPower) or DEFAULT_PULL_POWER
	s.pullPower = math.clamp(math.floor(pullVal + 0.5), 5, 80)

	local rotVal = tonumber(s.rotateSpeed) or DEFAULT_ROTATE_SPEED
	s.rotateSpeed = math.clamp(math.floor(rotVal + 0.5), 3, 180)

	local pushVal = tonumber(s.pushForce) or DEFAULT_PUSH_FORCE
	s.pushForce = math.clamp(math.floor(pushVal + 0.5), 40, 5000)

	return s
end

local function getSpinRateMultiplier(): number
	local flingForce = getSettingsConfig().partFlingForce
	return math.clamp(flingForce / DEFAULT_FLING_FORCE, 0.15, 8.0)
end

local function saveConfig()
	if typeof(writefile) ~= "function" then return end
	pcall(function()
		writefile(CONFIG_FILE, HttpService:JSONEncode(uiConfig))
	end)
end

local function loadConfig()
	if typeof(isfile) == "function" and typeof(readfile) == "function" then
		local ok, raw = pcall(function()
			if isfile(CONFIG_FILE) then
				return readfile(CONFIG_FILE)
			end
			return nil
		end)
		if ok and typeof(raw) == "string" and #raw > 2 then
			local decOk, decoded = pcall(function()
				return HttpService:JSONDecode(raw)
			end)
			if decOk and typeof(decoded) == "table" then
				uiConfig = decoded
			end
		end
	end
end
loadConfig()
getBoxColorsConfig()

local settingsInit = getSettingsConfig()
local pullPower = settingsInit.pullPower
local throwPower = settingsInit.partFlingForce
local rotateSpeed = settingsInit.rotateSpeed
PUSH_FORCE = settingsInit.pushForce

local function getDefaultFontIndex(font: Enum.Font): number
	for i, f in ipairs(FONT_CHOICES) do
		if f == font then return i end
	end
	return 1
end

local function ensureButtonConfig(name: string): ButtonConfig
	local spec = defaultButtonSpecs[name]
	local cfg = uiConfig[name]
	if typeof(cfg) ~= "table" then
		cfg = {
			scale = 1,
			posXScale = spec and spec.pos.X.Scale or 0,
			posXOffset = spec and spec.pos.X.Offset or 0,
			posYScale = spec and spec.pos.Y.Scale or 0,
			posYOffset = spec and spec.pos.Y.Offset or 0,
			sizeXOffset = spec and spec.size.X.Offset or 80,
			sizeYOffset = spec and spec.size.Y.Offset or 40,
			bgColor = spec and colorToTbl(spec.bg) or { 55, 55, 70 },
			textColor = spec and colorToTbl(spec.fg) or { 255, 255, 255 },
			textSize = spec and spec.textSize or 16,
			useTextScaled = true,
			fontIndex = spec and getDefaultFontIndex(spec.font) or 1,
		}
		uiConfig[name] = cfg
	end
	return cfg
end

local function makeButtonDraggable(btn: TextButton, name: string)
	local dragging = false
	local dragStart = Vector2.zero
	local startPos = UDim2.new()

	btn.InputBegan:Connect(function(input)
		if not editMode then return end
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			selectedButtonName = name
			if refreshCustomizerUI then refreshCustomizerUI() end
			dragging = true
			dragStart = input.Position
			startPos = btn.Position
		end
	end)

	UserInputService.InputChanged:Connect(function(input)
		if not dragging or not editMode then return end
		if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
			local delta = input.Position - dragStart
			local newPos = UDim2.new(
				startPos.X.Scale,
				startPos.X.Offset + delta.X,
				startPos.Y.Scale,
				startPos.Y.Offset + delta.Y
			)
			btn.Position = newPos
			local cfg = ensureButtonConfig(name)
			cfg.posXScale = newPos.X.Scale
			cfg.posXOffset = math.floor(newPos.X.Offset + 0.5)
			cfg.posYScale = newPos.Y.Scale
			cfg.posYOffset = math.floor(newPos.Y.Offset + 0.5)
		end
	end)

	UserInputService.InputEnded:Connect(function(input)
		if dragging and (input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch) then
			dragging = false
			saveConfig()
		end
	end)
end

local function makeButton(parent: Instance, name: string, text: string, pos: UDim2, size: UDim2, color: Color3, textSize: number?): TextButton
	local fontDefault = Enum.Font.GothamBold
	local fgDefault = Color3.new(1, 1, 1)
	local tsDefault = textSize or 16

	defaultButtonSpecs[name] = {
		pos = pos,
		size = size,
		bg = color,
		fg = fgDefault,
		font = fontDefault,
		textSize = tsDefault,
	}

	local btn = Instance.new("TextButton")
	btn.Name = name
	btn.Text = text
	btn.Position = pos
	btn.Size = size
	btn.BackgroundColor3 = color
	btn.TextColor3 = fgDefault
	btn.Font = fontDefault
	btn.TextSize = tsDefault
	btn.TextScaled = true
	btn.AutoButtonColor = false
	btn.Parent = parent
	Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 10)

	local stroke = Instance.new("UIStroke")
	stroke.Name = "EditStroke"
	stroke.Thickness = 2
	stroke.Color = Color3.fromRGB(255, 220, 70)
	stroke.Enabled = false
	stroke.Parent = btn

	local scale = Instance.new("UIScale")
	scale.Scale = 1
	scale.Parent = btn

	btn.MouseEnter:Connect(function()
		if editMode then return end
		local cfg = ensureButtonConfig(name)
		TweenService:Create(scale, tweenScaleInfo, { Scale = cfg.scale * 1.06 }):Play()
	end)
	btn.MouseLeave:Connect(function()
		if editMode then return end
		local cfg = ensureButtonConfig(name)
		TweenService:Create(scale, tweenScaleInfo, { Scale = cfg.scale }):Play()
	end)
	btn.MouseButton1Down:Connect(function()
		if editMode then return end
		local cfg = ensureButtonConfig(name)
		TweenService:Create(scale, tweenScaleInfo, { Scale = cfg.scale * 0.92 }):Play()
	end)
	btn.MouseButton1Up:Connect(function()
		if editMode then return end
		local cfg = ensureButtonConfig(name)
		TweenService:Create(scale, tweenScaleInfo, { Scale = cfg.scale * 1.05 }):Play()
	end)

	customButtons[name] = btn
	makeButtonDraggable(btn, name)
	if applyButtonConfig then
		applyButtonConfig(name)
	end
	return btn
end

teleTool = makeTool("TelekinesisTool")

local teleEquipped = false
local lastPushTime = 0
local holdingPart: BasePart? = nil
local heldByHoldDrag = false
local originalAnchored = false
local holdDistance = 18
local isFrozenInAir = false
local frozenCFrame: CFrame? = nil
local rotX, rotY, rotZ = 0, 0, 0
local holdRotLeft = false
local holdRotRight = false
local holdRotUp = false
local holdRotDown = false
local isSpinning = false
local grabGraceUntil = 0
local missingSince = 0
local currentDrift = 0
local driftThreshold = 45

local bodyPos: AlignPosition? = nil
local bodyGyro: AlignOrientation? = nil
local attPart: Attachment? = nil
local attTarget: Attachment? = nil
local targetPartAnchor: Part? = nil
local teleBox: SelectionBox? = nil

local function ensureSelectionBox(): SelectionBox
	local guiTarget = getPlayerGui()
	if teleBox and teleBox.Parent == guiTarget then
		return teleBox
	end
	if teleBox then
		pcall(function() teleBox:Destroy() end)
	end
	local box = Instance.new("SelectionBox")
	box.Name = "TelekinesisSelectionBox"
	box.LineThickness = 0.065
	box.SurfaceTransparency = 0.78
	box.Visible = false
	box.Parent = guiTarget
	teleBox = box
	return box
end

local function setSelectionBox(part: BasePart?, color: Color3?)
	local box = ensureSelectionBox()
	if not part or not color or not part:IsDescendantOf(Workspace) then
		box.Adornee = nil
		box.Visible = false
		return
	end
	box.Adornee = part
	box.Color3 = color
	box.SurfaceColor3 = color
	box.Visible = true
end

local teleGui: ScreenGui? = nil
local guiConnections: { RBXScriptConnection } = {}
local grabBtn: TextButton? = nil
local throwBtn: TextButton? = nil
local freezeBtn: TextButton? = nil
local spinBtn: TextButton? = nil
local pushBtn: TextButton? = nil
local nearBtn: TextButton? = nil
local farBtn: TextButton? = nil
local rotLBtn: TextButton? = nil
local rotRBtn: TextButton? = nil
local rotUBtn: TextButton? = nil
local rotDBtn: TextButton? = nil
local pullBox: TextBox? = nil
local flingBox: TextBox? = nil
local rotBox: TextBox? = nil
local pushBox: TextBox? = nil
local debugLbl: TextLabel? = nil
local driftFill: Frame? = nil

local function updateDriftHud(labelText: string, ratio: number, barColor: Color3)
	if debugLbl then
		debugLbl.Text = labelText
	end
	if driftFill then
		local clamped = math.clamp(ratio, 0, 1)
		driftFill.Size = UDim2.fromScale(clamped, 1)
		driftFill.BackgroundColor3 = barColor
	end
end

applyButtonConfig = function(name: string)
	local btn = customButtons[name]
	if not btn then return end
	local spec = defaultButtonSpecs[name]
	local cfg = ensureButtonConfig(name)

	btn.Position = UDim2.new(cfg.posXScale, cfg.posXOffset, cfg.posYScale, cfg.posYOffset)
	btn.Size = UDim2.fromOffset(cfg.sizeXOffset, cfg.sizeYOffset)
	btn.BackgroundColor3 = tblToColor(cfg.bgColor, spec and spec.bg or Color3.fromRGB(55, 55, 70))
	btn.TextColor3 = tblToColor(cfg.textColor, spec and spec.fg or Color3.new(1, 1, 1))
	btn.Font = FONT_CHOICES[math.clamp(cfg.fontIndex or 1, 1, #FONT_CHOICES)]
	btn.TextScaled = cfg.useTextScaled ~= false
	btn.TextSize = cfg.textSize or 16

	local scale = btn:FindFirstChildOfClass("UIScale")
	if scale then
		scale.Scale = cfg.scale or 1
	end

	local stroke = btn:FindFirstChild("EditStroke") :: UIStroke?
	if stroke then
		stroke.Enabled = editMode
		stroke.Color = (selectedButtonName == name) and Color3.fromRGB(80, 255, 160) or Color3.fromRGB(255, 220, 70)
	end
end

local function applyAllButtonConfigs()
	for name in pairs(customButtons) do
		applyButtonConfig(name)
	end
end

local function refreshTeleLabels()
	local settings = getSettingsConfig()
	if pullBox and not pullBox:IsFocused() then pullBox.Text = tostring(pullPower) end
	if flingBox and not flingBox:IsFocused() then flingBox.Text = tostring(settings.partFlingForce) end
	if rotBox and not rotBox:IsFocused() then rotBox.Text = tostring(rotateSpeed) end
	if pushBox and not pushBox:IsFocused() then pushBox.Text = tostring(PUSH_FORCE) end
	if bodyPos then
		bodyPos.Responsiveness = math.clamp(pullPower * 2.8, 45, 200)
	end
end

local function setPullPower(rawValue: any)
	local num = tonumber(rawValue)
	if not num then
		refreshTeleLabels()
		return
	end
	local clamped = math.clamp(math.floor(num + 0.5), 5, 80)
	getSettingsConfig().pullPower = clamped
	pullPower = clamped
	saveConfig()
	refreshTeleLabels()
end

local function setPartFlingForce(rawValue: any)
	local num = tonumber(rawValue)
	if not num then
		refreshTeleLabels()
		return
	end
	local clamped = math.clamp(math.floor(num + 0.5), 0, 5000)
	getSettingsConfig().partFlingForce = clamped
	throwPower = clamped
	saveConfig()
	refreshTeleLabels()
end

local function setRotateSpeed(rawValue: any)
	local num = tonumber(rawValue)
	if not num then
		refreshTeleLabels()
		return
	end
	local clamped = math.clamp(math.floor(num + 0.5), 3, 180)
	getSettingsConfig().rotateSpeed = clamped
	rotateSpeed = clamped
	saveConfig()
	refreshTeleLabels()
end

local function setPushForce(rawValue: any)
	local num = tonumber(rawValue)
	if not num then
		refreshTeleLabels()
		return
	end
	local clamped = math.clamp(math.floor(num + 0.5), 40, 5000)
	getSettingsConfig().pushForce = clamped
	PUSH_FORCE = clamped
	saveConfig()
	refreshTeleLabels()
end

local function setButtonVisibleAnimated(btn: TextButton?, visible: boolean)
	if not btn then return end
	local name = btn.Name
	local cfg = ensureButtonConfig(name)
	local scale = btn:FindFirstChildOfClass("UIScale")
	if editMode then
		btn.Visible = true
		if scale then scale.Scale = cfg.scale end
		return
	end
	if visible then
		if not btn.Visible then
			btn.Visible = true
			if scale then
				scale.Scale = cfg.scale * 0.75
				TweenService:Create(scale, tweenScaleInfo, { Scale = cfg.scale }):Play()
			end
		end
	else
		btn.Visible = false
		if scale then scale.Scale = cfg.scale end
	end
end

local function updateTeleButtons()
	if not teleGui then return end
	local active = holdingPart ~= nil
	setButtonVisibleAnimated(throwBtn, active)
	setButtonVisibleAnimated(freezeBtn, active)
	setButtonVisibleAnimated(spinBtn, active)
	setButtonVisibleAnimated(nearBtn, active)
	setButtonVisibleAnimated(farBtn, active)
	setButtonVisibleAnimated(rotLBtn, active)
	setButtonVisibleAnimated(rotRBtn, active)
	setButtonVisibleAnimated(rotUBtn, active)
	setButtonVisibleAnimated(rotDBtn, active)

	if freezeBtn and not editMode then
		freezeBtn.Text = isFrozenInAir and "UNFREEZE" or "FREEZE"
		local cfg = ensureButtonConfig("FreezeBtn")
		animateButtonColor(freezeBtn, isFrozenInAir and Color3.fromRGB(145, 70, 215) or tblToColor(cfg.bgColor, Color3.fromRGB(65, 115, 185)))
	end
	if spinBtn and not editMode then
		spinBtn.Text = isSpinning and "STOP SPIN" or "SPIN"
		local cfg = ensureButtonConfig("SpinBtn")
		animateButtonColor(spinBtn, isSpinning and Color3.fromRGB(235, 55, 120) or tblToColor(cfg.bgColor, Color3.fromRGB(190, 75, 155)))
	end
	if grabBtn and not editMode then
		grabBtn.Text = active and "RELEASE" or "GRAB"
		local cfg = ensureButtonConfig("GrabBtn")
		animateButtonColor(grabBtn, active and Color3.fromRGB(200, 120, 30) or tblToColor(cfg.bgColor, Color3.fromRGB(45, 130, 220)))
	end
end

local function clearConstraintsOnly()
	if bodyPos then bodyPos:Destroy(); bodyPos = nil end
	if bodyGyro then bodyGyro:Destroy(); bodyGyro = nil end
	if attPart then attPart:Destroy(); attPart = nil end
	if attTarget then attTarget:Destroy(); attTarget = nil end
end

local function cleanupTele(restoreAnchor: boolean?, removeTargetAnchor: boolean?)
	local part = holdingPart
	holdingPart = nil
	heldByHoldDrag = false
	isFrozenInAir = false
	frozenCFrame = nil
	holdRotLeft = false
	holdRotRight = false
	holdRotUp = false
	holdRotDown = false
	isSpinning = false
	grabGraceUntil = 0
	missingSince = 0
	currentDrift = 0

	clearConstraintsOnly()
	if removeTargetAnchor ~= false and targetPartAnchor then
		targetPartAnchor:Destroy()
		targetPartAnchor = nil
	end

	if part and part:IsDescendantOf(Workspace) then
		pcall(function()
			if restoreAnchor ~= false then
				part.Anchored = originalAnchored
			end
			part.AssemblyLinearVelocity = Vector3.zero
			part.AssemblyAngularVelocity = Vector3.zero
		end)
	end
	originalAnchored = false
	setSelectionBox(nil, nil)
	updateTeleButtons()
	updateDriftHud("Idle | Drift: 0.0", 0, Color3.fromRGB(90, 205, 255))
end

local function toggleSpin()
	if editMode or not holdingPart then return end
	isSpinning = not isSpinning
	updateTeleButtons()
end

local function getAimedHit(): (BasePart?, boolean)
	local cam = Workspace.CurrentCamera or camera
	if not cam then return nil, false end
	local vp = cam.ViewportSize
	local ray = cam:ViewportPointToRay(vp.X * 0.5, vp.Y * 0.5)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	if player.Character then params.FilterDescendantsInstances = { player.Character } end
	local res = Workspace:Raycast(ray.Origin, ray.Direction * TELEKINESIS_MAX_DIST, params)
	if res and res.Instance and isValidPart(res.Instance) then
		local p = resolveRootPart(res.Instance)
		return p, p.Anchored
	end
	return nil, false
end

local function attachConstraints(part: BasePart, target: Part)
	clearConstraintsOnly()

	attTarget = Instance.new("Attachment")
	attTarget.Parent = target

	attPart = Instance.new("Attachment")
	attPart.Parent = part

	bodyPos = Instance.new("AlignPosition")
	bodyPos.Mode = Enum.PositionAlignmentMode.TwoAttachment
	bodyPos.Attachment0 = attPart
	bodyPos.Attachment1 = attTarget
	bodyPos.RigidityEnabled = false
	bodyPos.MaxForce = 1e6
	bodyPos.Responsiveness = math.clamp(pullPower * 2.8, 45, 200)
	bodyPos.Parent = part

	bodyGyro = Instance.new("AlignOrientation")
	bodyGyro.Mode = Enum.OrientationAlignmentMode.TwoAttachment
	bodyGyro.Attachment0 = attPart
	bodyGyro.Attachment1 = attTarget
	bodyGyro.RigidityEnabled = false
	bodyGyro.MaxTorque = 1e6
	bodyGyro.Responsiveness = 120
	bodyGyro.Parent = part
end

local function ensureTargetAnchor(initialCF: CFrame): Part
	if targetPartAnchor and targetPartAnchor.Parent then
		return targetPartAnchor
	end
	local anchor = Instance.new("Part")
	anchor.Name = "TelekinesisTarget"
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.Transparency = 1
	anchor.Size = Vector3.new(0.2, 0.2, 0.2)
	anchor.CFrame = initialCF
	anchor.Parent = Workspace
	targetPartAnchor = anchor
	return anchor
end

local function setupTele(part: BasePart, fromHoldDrag: boolean?)
	if editMode then return end
	part = resolveRootPart(part)
	if part.Anchored then return end
	cleanupTele(true, false)
	originalAnchored = false
	heldByHoldDrag = fromHoldDrag == true
	missingSince = 0
	currentDrift = 0
	isSpinning = false
	tryClaimPart(part, true)
	holdingPart = part
	grabGraceUntil = os.clock() + 0.25
	rotX, rotY, rotZ = 0, 0, 0

	setSelectionBox(part, getBoxColor("held"))

	local cam = Workspace.CurrentCamera or camera
	local rayOrigin = cam.CFrame.Position
	local rayDir = cam.CFrame.LookVector
	holdDistance = math.clamp((part.Position - rayOrigin).Magnitude, 6, TELEKINESIS_MAX_DIST)

	local anchorCF = CFrame.new(rayOrigin + rayDir * holdDistance)
	local anchor = ensureTargetAnchor(anchorCF)
	anchor.CFrame = anchorCF

	attachConstraints(part, anchor)
	updateTeleButtons()
end

local function toggleFreeze()
	if editMode then return end
	local part = holdingPart
	if not part or not part:IsDescendantOf(Workspace) then return end
	local anchor = ensureTargetAnchor(part.CFrame)
	isFrozenInAir = not isFrozenInAir
	if isFrozenInAir then
		clearConstraintsOnly()
		frozenCFrame = part.CFrame
		anchor.CFrame = frozenCFrame
		pcall(function()
			part.AssemblyLinearVelocity = Vector3.zero
			part.AssemblyAngularVelocity = Vector3.zero
			part.Anchored = true
		end)
	else
		frozenCFrame = nil
		pcall(function() part.Anchored = false end)
		tryClaimPart(part, true)
		attachConstraints(part, anchor)
		local cam = Workspace.CurrentCamera or camera
		holdDistance = math.clamp((part.Position - cam.CFrame.Position).Magnitude, 6, TELEKINESIS_MAX_DIST)
	end
	updateTeleButtons()
end

local function pushAllParts()
	if editMode or not teleEquipped then return end
	local now = os.clock()
	if now - lastPushTime < COOLDOWN then return end
	lastPushTime = now

	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then return end

	expandSimRadius()
	local origin = root.Position
	local cam = Workspace.CurrentCamera or camera
	local flingForce = getSettingsConfig().partFlingForce

	if holdingPart then
		local held = holdingPart
		cleanupTele(false, true)
		pcall(function() held.Anchored = false end)
		tryClaimPart(held, true)
		local dir = held.Position - origin
		dir = dir.Magnitude < 0.01 and cam.CFrame.LookVector or dir.Unit
		held:ApplyImpulse((dir * math.max(PUSH_FORCE, flingForce) + Vector3.new(0, PUSH_UP_LIFT, 0)) * held.AssemblyMass)
	end

	local overlapParams = OverlapParams.new()
	overlapParams.FilterType = Enum.RaycastFilterType.Exclude
	if char then overlapParams.FilterDescendantsInstances = { char } end

	local parts = Workspace:GetPartBoundsInRadius(origin, PUSH_RADIUS, overlapParams)
	local seenRoots: { [BasePart]: boolean } = {}

	for _, obj in ipairs(parts) do
		if isValidPart(obj) then
			local part = resolveRootPart(obj)
			if seenRoots[part] or part.Anchored then continue end
			seenRoots[part] = true

			local delta = part.Position - origin
			local dist = delta.Magnitude
			if dist > 0.001 and dist <= PUSH_RADIUS then
				tryClaimPart(part, false)
				local dir = delta.Unit
				local falloff = 1 - (dist / PUSH_RADIUS) * 0.5
				part:ApplyImpulse((dir * PUSH_FORCE + Vector3.new(0, PUSH_UP_LIFT, 0)) * falloff * part.AssemblyMass)
			end
		end
	end
end

local function throwHeld()
	if editMode then return end
	local part = holdingPart
	if not part then return end
	local cam = Workspace.CurrentCamera or camera
	local dir = cam.CFrame.LookVector
	local mass = part.AssemblyMass
	local flingForce = getSettingsConfig().partFlingForce
	cleanupTele(false, true)
	pcall(function() part.Anchored = false end)
	tryClaimPart(part, true)
	part:ApplyImpulse(dir * flingForce * mass)
end

local function trackConn(conn: RBXScriptConnection)
	table.insert(guiConnections, conn)
end

local function clearGuiConnections()
	for _, conn in ipairs(guiConnections) do
		pcall(function() conn:Disconnect() end)
	end
	table.clear(guiConnections)
end

local function makeCombinedRow(
	parent: Instance,
	yPos: number,
	title: string,
	accentColor: Color3,
	initialText: string,
	onMinus: () -> (),
	onPlus: () -> (),
	onCommit: (text: string) -> ()
): TextBox
	local lbl = Instance.new("TextLabel")
	lbl.Position = UDim2.new(0, 8, 0, yPos)
	lbl.Size = UDim2.new(0, 74, 0, 26)
	lbl.BackgroundTransparency = 1
	lbl.TextColor3 = accentColor
	lbl.TextXAlignment = Enum.TextXAlignment.Left
	lbl.Font = Enum.Font.GothamBold
	lbl.TextSize = 11
	lbl.Text = title
	lbl.Parent = parent

	local minusBtn = makeButton(parent, "Minus_" .. yPos, "-", UDim2.new(1, -118, 0, yPos), UDim2.fromOffset(22, 26), Color3.fromRGB(160, 55, 55))
	local tb = Instance.new("TextBox")
	tb.Position = UDim2.new(1, -93, 0, yPos)
	tb.Size = UDim2.fromOffset(60, 26)
	tb.BackgroundColor3 = Color3.fromRGB(36, 36, 48)
	tb.TextColor3 = Color3.new(1, 1, 1)
	tb.Font = Enum.Font.Code
	tb.TextSize = 12
	tb.ClearTextOnFocus = false
	tb.Text = initialText
	tb.Parent = parent
	Instance.new("UICorner", tb).CornerRadius = UDim.new(0, 6)
	local stroke = Instance.new("UIStroke")
	stroke.Color = accentColor
	stroke.Thickness = 1
	stroke.Transparency = 0.35
	stroke.Parent = tb

	local plusBtn = makeButton(parent, "Plus_" .. yPos, "+", UDim2.new(1, -30, 0, yPos), UDim2.fromOffset(22, 26), Color3.fromRGB(55, 155, 85))

	trackConn(minusBtn.Activated:Connect(onMinus))
	trackConn(plusBtn.Activated:Connect(onPlus))
	trackConn(tb.FocusLost:Connect(function()
		onCommit(tb.Text)
	end))
	return tb
end

local function ensureTeleGui()
	local guiTarget = getPlayerGui()
	if teleGui and teleGui.Parent == guiTarget then
		teleGui.Enabled = teleEquipped
		return
	end
	clearGuiConnections()
	table.clear(customButtons)
	if teleGui then
		pcall(function() teleGui:Destroy() end)
		teleGui = nil
	end

	local sg = Instance.new("ScreenGui")
	sg.Name = "TelekinesisMobileGui"
	sg.ResetOnSpawn = false
	sg.IgnoreGuiInset = true
	sg.Enabled = teleEquipped
	sg.Parent = guiTarget

	local hudBox = Instance.new("Frame")
	hudBox.Name = "DriftHud"
	hudBox.Position = UDim2.new(0, 14, 0, 22)
	hudBox.Size = UDim2.fromOffset(300, 34)
	hudBox.BackgroundColor3 = Color3.fromRGB(18, 18, 24)
	hudBox.BackgroundTransparency = 0.2
	hudBox.Parent = sg
	Instance.new("UICorner", hudBox).CornerRadius = UDim.new(0, 8)

	debugLbl = Instance.new("TextLabel")
	debugLbl.Name = "DebugLbl"
	debugLbl.Position = UDim2.fromOffset(8, 2)
	debugLbl.Size = UDim2.new(1, -16, 0, 20)
	debugLbl.BackgroundTransparency = 1
	debugLbl.TextColor3 = Color3.fromRGB(210, 235, 255)
	debugLbl.Font = Enum.Font.Code
	debugLbl.TextSize = 12
	debugLbl.TextXAlignment = Enum.TextXAlignment.Left
	debugLbl.Text = "Idle | Drift: 0.0"
	debugLbl.Parent = hudBox

	local barBg = Instance.new("Frame")
	barBg.Position = UDim2.new(0, 8, 1, -9)
	barBg.Size = UDim2.new(1, -16, 0, 5)
	barBg.BackgroundColor3 = Color3.fromRGB(45, 45, 60)
	barBg.BorderSizePixel = 0
	barBg.Parent = hudBox
	Instance.new("UICorner", barBg).CornerRadius = UDim.new(1, 0)

	driftFill = Instance.new("Frame")
	driftFill.Size = UDim2.fromScale(0, 1)
	driftFill.BackgroundColor3 = Color3.fromRGB(90, 205, 255)
	driftFill.BorderSizePixel = 0
	driftFill.Parent = barBg
	Instance.new("UICorner", driftFill).CornerRadius = UDim.new(1, 0)

	local ch = Instance.new("Frame")
	ch.AnchorPoint = Vector2.new(0.5, 0.5)
	ch.Position = UDim2.fromScale(0.5, 0.5)
	ch.Size = UDim2.fromOffset(8, 8)
	ch.BackgroundColor3 = Color3.new(1, 1, 1)
	ch.BorderSizePixel = 0
	ch.Parent = sg
	Instance.new("UICorner", ch).CornerRadius = UDim.new(1, 0)

	local editBtn = makeButton(sg, "EditBtn", "EDIT", UDim2.new(1, -208, 0, 22), UDim2.fromOffset(90, 36), Color3.fromRGB(90, 75, 145))
	local settingsBtn = makeButton(sg, "SettingsBtn", "SETTINGS", UDim2.new(1, -110, 0, 22), UDim2.fromOffset(90, 36), Color3.fromRGB(55, 55, 70))

	local panel = Instance.new("Frame")
	panel.Position = UDim2.new(1, -224, 0, 64)
	panel.Size = UDim2.fromOffset(210, 136)
	panel.BackgroundColor3 = Color3.fromRGB(22, 22, 29)
	panel.BackgroundTransparency = 0.12
	panel.Visible = false
	panel.Parent = sg
	Instance.new("UICorner", panel).CornerRadius = UDim.new(0, 10)
	local panelScale = Instance.new("UIScale")
	panelScale.Scale = 0.9
	panelScale.Parent = panel

	trackConn(settingsBtn.Activated:Connect(function()
		if editMode then return end
		local opening = not panel.Visible
		if opening then
			panel.Visible = true
			panelScale.Scale = 0.9
			TweenService:Create(panelScale, tweenScaleInfo, { Scale = 1 }):Play()
		else
			local tw = TweenService:Create(panelScale, tweenScaleInfo, { Scale = 0.9 })
			tw:Play()
			tw.Completed:Once(function()
				if not panelScale or panelScale.Scale <= 0.92 then
					panel.Visible = false
				end
			end)
		end
	end))

	pullBox = makeCombinedRow(
		panel,
		6,
		"Pull",
		Color3.fromRGB(145, 220, 255),
		tostring(pullPower),
		function() setPullPower(pullPower - 5) end,
		function() setPullPower(pullPower + 5) end,
		setPullPower
	)
	flingBox = makeCombinedRow(
		panel,
		38,
		"Fling Force",
		Color3.fromRGB(255, 225, 130),
		tostring(getSettingsConfig().partFlingForce),
		function() setPartFlingForce(getSettingsConfig().partFlingForce - 25) end,
		function() setPartFlingForce(getSettingsConfig().partFlingForce + 25) end,
		setPartFlingForce
	)
	rotBox = makeCombinedRow(
		panel,
		70,
		"Rotate",
		Color3.fromRGB(205, 175, 255),
		tostring(rotateSpeed),
		function() setRotateSpeed(rotateSpeed - 3) end,
		function() setRotateSpeed(rotateSpeed + 3) end,
		setRotateSpeed
	)
	pushBox = makeCombinedRow(
		panel,
		102,
		"Repulse",
		Color3.fromRGB(255, 135, 135),
		tostring(PUSH_FORCE),
		function() setPushForce(PUSH_FORCE - 50) end,
		function() setPushForce(PUSH_FORCE + 50) end,
		setPushForce
	)

	local customPanel = Instance.new("Frame")
	customPanel.Name = "CustomizePanel"
	customPanel.Position = UDim2.new(0, 14, 0, 64)
	customPanel.Size = UDim2.fromOffset(275, 362)
	customPanel.BackgroundColor3 = Color3.fromRGB(20, 20, 28)
	customPanel.BackgroundTransparency = 0.08
	customPanel.Visible = false
	customPanel.Parent = sg
	Instance.new("UICorner", customPanel).CornerRadius = UDim.new(0, 12)

	local targetLbl = Instance.new("TextLabel")
	targetLbl.Position = UDim2.new(0, 10, 0, 8)
	targetLbl.Size = UDim2.new(1, -20, 0, 22)
	targetLbl.BackgroundTransparency = 1
	targetLbl.TextColor3 = Color3.fromRGB(120, 255, 180)
	targetLbl.Font = Enum.Font.GothamBold
	targetLbl.TextSize = 13
	targetLbl.TextXAlignment = Enum.TextXAlignment.Left
	targetLbl.Text = "Target: None (Tap a button)"
	targetLbl.Parent = customPanel

	local function makeSmallBtn(parent: Instance, text: string, x: number, y: number, w: number, h: number, col: Color3, cb: () -> ()): TextButton
		local b = Instance.new("TextButton")
		b.Text = text
		b.Position = UDim2.fromOffset(x, y)
		b.Size = UDim2.fromOffset(w, h)
		b.BackgroundColor3 = col
		b.TextColor3 = Color3.new(1, 1, 1)
		b.Font = Enum.Font.GothamBold
		b.TextSize = 11
		b.Parent = parent
		Instance.new("UICorner", b).CornerRadius = UDim.new(0, 6)
		trackConn(b.Activated:Connect(cb))
		return b
	end

	local sizeLbl = Instance.new("TextLabel")
	sizeLbl.Position = UDim2.fromOffset(10, 34)
	sizeLbl.Size = UDim2.fromOffset(155, 22)
	sizeLbl.BackgroundTransparency = 1
	sizeLbl.TextColor3 = Color3.new(1, 1, 1)
	sizeLbl.Font = Enum.Font.GothamMedium
	sizeLbl.TextSize = 12
	sizeLbl.TextXAlignment = Enum.TextXAlignment.Left
	sizeLbl.Text = "Size: 1.00x"
	sizeLbl.Parent = customPanel

	makeSmallBtn(customPanel, "-", 175, 34, 42, 22, Color3.fromRGB(160, 55, 55), function()
		if not selectedButtonName then return end
		local cfg = ensureButtonConfig(selectedButtonName)
		cfg.scale = math.clamp(cfg.scale - 0.1, 0.6, 1.6)
		cfg.sizeXOffset = math.clamp(cfg.sizeXOffset - 6, 36, 180)
		cfg.sizeYOffset = math.clamp(cfg.sizeYOffset - 4, 28, 120)
		applyButtonConfig(selectedButtonName)
		saveConfig()
		if refreshCustomizerUI then refreshCustomizerUI() end
	end)
	makeSmallBtn(customPanel, "+", 223, 34, 42, 22, Color3.fromRGB(55, 155, 85), function()
		if not selectedButtonName then return end
		local cfg = ensureButtonConfig(selectedButtonName)
		cfg.scale = math.clamp(cfg.scale + 0.1, 0.6, 1.6)
		cfg.sizeXOffset = math.clamp(cfg.sizeXOffset + 6, 36, 180)
		cfg.sizeYOffset = math.clamp(cfg.sizeYOffset + 4, 28, 120)
		applyButtonConfig(selectedButtonName)
		saveConfig()
		if refreshCustomizerUI then refreshCustomizerUI() end
	end)

	local textSizeLbl = Instance.new("TextLabel")
	textSizeLbl.Position = UDim2.fromOffset(10, 60)
	textSizeLbl.Size = UDim2.fromOffset(155, 22)
	textSizeLbl.BackgroundTransparency = 1
	textSizeLbl.TextColor3 = Color3.new(1, 1, 1)
	textSizeLbl.Font = Enum.Font.GothamMedium
	textSizeLbl.TextSize = 12
	textSizeLbl.TextXAlignment = Enum.TextXAlignment.Left
	textSizeLbl.Text = "TextSize: Auto"
	textSizeLbl.Parent = customPanel

	makeSmallBtn(customPanel, "-", 175, 60, 42, 22, Color3.fromRGB(160, 55, 55), function()
		if not selectedButtonName then return end
		local cfg = ensureButtonConfig(selectedButtonName)
		cfg.useTextScaled = false
		cfg.textSize = math.clamp((cfg.textSize or 16) - 2, 10, 32)
		applyButtonConfig(selectedButtonName)
		saveConfig()
		if refreshCustomizerUI then refreshCustomizerUI() end
	end)
	makeSmallBtn(customPanel, "+", 223, 60, 42, 22, Color3.fromRGB(55, 155, 85), function()
		if not selectedButtonName then return end
		local cfg = ensureButtonConfig(selectedButtonName)
		cfg.useTextScaled = false
		cfg.textSize = math.clamp((cfg.textSize or 16) + 2, 10, 32)
		applyButtonConfig(selectedButtonName)
		saveConfig()
		if refreshCustomizerUI then refreshCustomizerUI() end
	end)

	local fontBtn = makeSmallBtn(customPanel, "Font: GothamBold", 10, 86, 255, 24, Color3.fromRGB(60, 65, 90), function()
		if not selectedButtonName then return end
		local cfg = ensureButtonConfig(selectedButtonName)
		cfg.fontIndex = (cfg.fontIndex % #FONT_CHOICES) + 1
		applyButtonConfig(selectedButtonName)
		saveConfig()
		if refreshCustomizerUI then refreshCustomizerUI() end
	end)

	local bgLbl = Instance.new("TextLabel")
	bgLbl.Position = UDim2.fromOffset(10, 114)
	bgLbl.Size = UDim2.fromOffset(250, 16)
	bgLbl.BackgroundTransparency = 1
	bgLbl.TextColor3 = Color3.fromRGB(200, 200, 220)
	bgLbl.Font = Enum.Font.GothamMedium
	bgLbl.TextSize = 11
	bgLbl.TextXAlignment = Enum.TextXAlignment.Left
	bgLbl.Text = "Button Bg Color"
	bgLbl.Parent = customPanel

	for i, col in ipairs(BG_PALETTE) do
		local x = 10 + ((i - 1) % 8) * 32
		makeSmallBtn(customPanel, "", x, 132, 27, 22, col, function()
			if not selectedButtonName then return end
			local cfg = ensureButtonConfig(selectedButtonName)
			cfg.bgColor = colorToTbl(col)
			applyButtonConfig(selectedButtonName)
			saveConfig()
		end)
	end

	local fgLbl = Instance.new("TextLabel")
	fgLbl.Position = UDim2.fromOffset(10, 160)
	fgLbl.Size = UDim2.fromOffset(250, 16)
	fgLbl.BackgroundTransparency = 1
	fgLbl.TextColor3 = Color3.fromRGB(200, 200, 220)
	fgLbl.Font = Enum.Font.GothamMedium
	fgLbl.TextSize = 11
	fgLbl.TextXAlignment = Enum.TextXAlignment.Left
	fgLbl.Text = "Button Text Color"
	fgLbl.Parent = customPanel

	for i, col in ipairs(TEXT_PALETTE) do
		local x = 10 + ((i - 1) % 6) * 42
		makeSmallBtn(customPanel, "", x, 178, 37, 22, col, function()
			if not selectedButtonName then return end
			local cfg = ensureButtonConfig(selectedButtonName)
			cfg.textColor = colorToTbl(col)
			applyButtonConfig(selectedButtonName)
			saveConfig()
		end)
	end

	local boxLbl = Instance.new("TextLabel")
	boxLbl.Position = UDim2.fromOffset(10, 206)
	boxLbl.Size = UDim2.fromOffset(255, 16)
	boxLbl.BackgroundTransparency = 1
	boxLbl.TextColor3 = Color3.fromRGB(255, 225, 120)
	boxLbl.Font = Enum.Font.GothamBold
	boxLbl.TextSize = 11
	boxLbl.TextXAlignment = Enum.TextXAlignment.Left
	boxLbl.Text = "SelectionBox Colors"
	boxLbl.Parent = customPanel

	local ancTab = makeSmallBtn(customPanel, "Anchored", 10, 225, 81, 22, Color3.fromRGB(255, 140, 0), function()
		selectedBoxTarget = "anchored"
		if refreshCustomizerUI then refreshCustomizerUI() end
	end)
	local unancTab = makeSmallBtn(customPanel, "Unanchored", 97, 225, 84, 22, Color3.fromRGB(90, 205, 255), function()
		selectedBoxTarget = "unanchored"
		if refreshCustomizerUI then refreshCustomizerUI() end
	end)
	local heldTab = makeSmallBtn(customPanel, "Held", 187, 225, 78, 22, Color3.fromRGB(25, 110, 255), function()
		selectedBoxTarget = "held"
		if refreshCustomizerUI then refreshCustomizerUI() end
	end)

	for i, col in ipairs(BOX_PALETTE) do
		local x = 10 + ((i - 1) % 8) * 32
		makeSmallBtn(customPanel, "", x, 252, 27, 22, col, function()
			local boxes = getBoxColorsConfig()
			boxes[selectedBoxTarget] = colorToTbl(col)
			saveConfig()
			if refreshCustomizerUI then refreshCustomizerUI() end
		end)
	end

	makeSmallBtn(customPanel, "Reset Selected", 10, 312, 122, 36, Color3.fromRGB(130, 80, 40), function()
		if not selectedButtonName then return end
		uiConfig[selectedButtonName] = nil
		ensureButtonConfig(selectedButtonName)
		applyButtonConfig(selectedButtonName)
		saveConfig()
		if refreshCustomizerUI then refreshCustomizerUI() end
	end)

	makeSmallBtn(customPanel, "Reset All", 143, 312, 122, 36, Color3.fromRGB(150, 45, 55), function()
		for k in pairs(uiConfig) do
			uiConfig[k] = nil
		end
		getBoxColorsConfig()
		local settings = getSettingsConfig()
		settings.partFlingForce = DEFAULT_FLING_FORCE
		settings.pullPower = DEFAULT_PULL_POWER
		settings.rotateSpeed = DEFAULT_ROTATE_SPEED
		settings.pushForce = DEFAULT_PUSH_FORCE
		throwPower = DEFAULT_FLING_FORCE
		pullPower = DEFAULT_PULL_POWER
		rotateSpeed = DEFAULT_ROTATE_SPEED
		PUSH_FORCE = DEFAULT_PUSH_FORCE
		for name in pairs(customButtons) do
			ensureButtonConfig(name)
		end
		applyAllButtonConfigs()
		refreshTeleLabels()
		saveConfig()
		if refreshCustomizerUI then refreshCustomizerUI() end
	end)

	refreshCustomizerUI = function()
		customPanel.Visible = editMode
		applyAllButtonConfigs()

		local cAnc = getBoxColor("anchored")
		local cUnanc = getBoxColor("unanchored")
		local cHeld = getBoxColor("held")
		ancTab.Text = (selectedBoxTarget == "anchored") and "[Anchored]" or "Anchored"
		unancTab.Text = (selectedBoxTarget == "unanchored") and "[Unanc]" or "Unanchored"
		heldTab.Text = (selectedBoxTarget == "held") and "[Held]" or "Held"
		ancTab.BackgroundColor3 = cAnc
		unancTab.BackgroundColor3 = cUnanc
		heldTab.BackgroundColor3 = cHeld

		if not selectedButtonName then
			targetLbl.Text = "Target: None (Tap a button)"
			sizeLbl.Text = "Size: -"
			textSizeLbl.Text = "TextSize: -"
			fontBtn.Text = "Font: -"
			return
		end
		local cfg = ensureButtonConfig(selectedButtonName)
		targetLbl.Text = "Target: " .. selectedButtonName
		sizeLbl.Text = string.format("Size: %.2fx", cfg.scale)
		textSizeLbl.Text = cfg.useTextScaled and "TextSize: Auto" or string.format("TextSize: %d", cfg.textSize)
		local fontObj = FONT_CHOICES[math.clamp(cfg.fontIndex or 1, 1, #FONT_CHOICES)]
		fontBtn.Text = "Font: " .. fontObj.Name
	end

	trackConn(editBtn.Activated:Connect(function()
		editMode = not editMode
		editBtn.Text = editMode and "DONE" or "EDIT"
		animateButtonColor(editBtn, editMode and Color3.fromRGB(45, 185, 115) or Color3.fromRGB(90, 75, 145))
		if editMode then
			panel.Visible = false
			holdRotLeft = false
			holdRotRight = false
			holdRotUp = false
			holdRotDown = false
			isSpinning = false
		else
			saveConfig()
		end
		updateTeleButtons()
		refreshCustomizerUI()
	end))

	pushBtn = makeButton(sg, "PushBtn", "REPULSE", UDim2.new(1, -210, 1, -175), UDim2.fromOffset(92, 50), Color3.fromRGB(210, 65, 65))
	trackConn(pushBtn.Activated:Connect(pushAllParts))

	grabBtn = makeButton(sg, "GrabBtn", "GRAB", UDim2.new(1, -110, 1, -175), UDim2.fromOffset(92, 50), Color3.fromRGB(45, 130, 220))
	trackConn(grabBtn.Activated:Connect(function()
		if editMode then return end
		if holdingPart then
			cleanupTele(true, true)
		else
			local hit, anchored = getAimedHit()
			if hit and not anchored then setupTele(hit, false) end
		end
	end))

	throwBtn = makeButton(sg, "ThrowBtn", "THROW", UDim2.new(1, -110, 1, -232), UDim2.fromOffset(92, 48), Color3.fromRGB(40, 175, 95))
	throwBtn.Visible = false
	trackConn(throwBtn.Activated:Connect(throwHeld))

	freezeBtn = makeButton(sg, "FreezeBtn", "FREEZE", UDim2.new(1, -210, 1, -232), UDim2.fromOffset(92, 48), Color3.fromRGB(65, 115, 185))
	freezeBtn.Visible = false
	trackConn(freezeBtn.Activated:Connect(toggleFreeze))

	spinBtn = makeButton(sg, "SpinBtn", "SPIN", UDim2.new(1, -210, 1, -330), UDim2.fromOffset(192, 42), Color3.fromRGB(190, 75, 155))
	spinBtn.Visible = false
	trackConn(spinBtn.Activated:Connect(toggleSpin))

	nearBtn = makeButton(sg, "NearBtn", "-", UDim2.new(1, -210, 1, -280), UDim2.fromOffset(42, 40), Color3.fromRGB(70, 70, 80))
	nearBtn.Visible = false
	trackConn(nearBtn.Activated:Connect(function()
		if editMode then return end
		holdDistance = math.clamp(holdDistance - 6, 6, TELEKINESIS_MAX_DIST)
	end))

	farBtn = makeButton(sg, "FarBtn", "+", UDim2.new(1, -160, 1, -280), UDim2.fromOffset(42, 40), Color3.fromRGB(70, 70, 80))
	farBtn.Visible = false
	trackConn(farBtn.Activated:Connect(function()
		if editMode then return end
		holdDistance = math.clamp(holdDistance + 6, 6, TELEKINESIS_MAX_DIST)
	end))

	rotLBtn = makeButton(sg, "RotLBtn", "↺", UDim2.new(1, -110, 1, -280), UDim2.fromOffset(42, 40), Color3.fromRGB(95, 85, 130))
	rotLBtn.Visible = false
	trackConn(rotLBtn.MouseButton1Down:Connect(function() if not editMode then holdRotLeft = true end end))
	trackConn(rotLBtn.MouseButton1Up:Connect(function() holdRotLeft = false end))
	trackConn(rotLBtn.MouseLeave:Connect(function() holdRotLeft = false end))

	rotRBtn = makeButton(sg, "RotRBtn", "↻", UDim2.new(1, -60, 1, -280), UDim2.fromOffset(42, 40), Color3.fromRGB(95, 85, 130))
	rotRBtn.Visible = false
	trackConn(rotRBtn.MouseButton1Down:Connect(function() if not editMode then holdRotRight = true end end))
	trackConn(rotRBtn.MouseButton1Up:Connect(function() holdRotRight = false end))
	trackConn(rotRBtn.MouseLeave:Connect(function() holdRotRight = false end))

	rotUBtn = makeButton(sg, "RotUBtn", "▲", UDim2.new(1, -110, 1, -378), UDim2.fromOffset(42, 40), Color3.fromRGB(115, 95, 155))
	rotUBtn.Visible = false
	trackConn(rotUBtn.MouseButton1Down:Connect(function() if not editMode then holdRotUp = true end end))
	trackConn(rotUBtn.MouseButton1Up:Connect(function() holdRotUp = false end))
	trackConn(rotUBtn.MouseLeave:Connect(function() holdRotUp = false end))

	rotDBtn = makeButton(sg, "RotDBtn", "▼", UDim2.new(1, -60, 1, -378), UDim2.fromOffset(42, 40), Color3.fromRGB(115, 95, 155))
	rotDBtn.Visible = false
	trackConn(rotDBtn.MouseButton1Down:Connect(function() if not editMode then holdRotDown = true end end))
	trackConn(rotDBtn.MouseButton1Up:Connect(function() holdRotDown = false end))
	trackConn(rotDBtn.MouseLeave:Connect(function() holdRotDown = false end))

	teleGui = sg
	applyAllButtonConfigs()
	refreshTeleLabels()
	updateTeleButtons()
end

task.defer(function()
	ensureSelectionBox()
	ensureTeleGui()
end)

teleTool.Equipped:Connect(function()
	teleEquipped = true
	if teleGui then teleGui.Enabled = true else ensureTeleGui() end
	updateTeleButtons()
	task.defer(expandSimRadius)
end)

teleTool.Unequipped:Connect(function()
	teleEquipped = false
	holdRotLeft = false
	holdRotRight = false
	holdRotUp = false
	holdRotDown = false
	if teleGui then teleGui.Enabled = false end
	setSelectionBox(nil, nil)
end)

player.CharacterAdded:Connect(function(char)
	teleEquipped = false
	holdRotLeft = false
	holdRotRight = false
	holdRotUp = false
	holdRotDown = false
	isSpinning = false
	cleanupTele(true, true)
	if teleGui then teleGui.Enabled = false end
	giveToolToCharacterOrBackpack(char)
	task.defer(function()
		ensureSelectionBox()
		ensureTeleGui()
	end)
end)

UserInputService.InputBegan:Connect(function(input, gp)
	if gp or not teleEquipped or editMode then return end
	if input.KeyCode == Enum.KeyCode.E then pushAllParts()
	elseif input.KeyCode == Enum.KeyCode.G and holdingPart then toggleFreeze()
	elseif input.KeyCode == Enum.KeyCode.V and holdingPart then toggleSpin()
	elseif input.KeyCode == Enum.KeyCode.Q and holdingPart then holdRotLeft = true
	elseif input.KeyCode == Enum.KeyCode.T and holdingPart then holdRotRight = true
	elseif input.KeyCode == Enum.KeyCode.Z and holdingPart then holdRotUp = true
	elseif input.KeyCode == Enum.KeyCode.X and holdingPart then holdRotDown = true
	elseif input.UserInputType == Enum.UserInputType.MouseButton1 then
		local hit, anchored = getAimedHit()
		if hit and not anchored then setupTele(hit, true) end
	elseif input.UserInputType == Enum.UserInputType.MouseButton2 and holdingPart then throwHeld()
	elseif input.KeyCode == Enum.KeyCode.R and holdingPart then holdDistance = math.clamp(holdDistance + 6, 6, TELEKINESIS_MAX_DIST)
	elseif input.KeyCode == Enum.KeyCode.F and holdingPart then holdDistance = math.clamp(holdDistance - 6, 6, TELEKINESIS_MAX_DIST) end
end)

UserInputService.InputEnded:Connect(function(input)
	if input.KeyCode == Enum.KeyCode.Q then holdRotLeft = false
	elseif input.KeyCode == Enum.KeyCode.T then holdRotRight = false
	elseif input.KeyCode == Enum.KeyCode.Z then holdRotUp = false
	elseif input.KeyCode == Enum.KeyCode.X then holdRotDown = false
	elseif input.UserInputType == Enum.UserInputType.MouseButton1 and holdingPart and heldByHoldDrag and not isFrozenInAir then
		cleanupTele(true, true)
	end
	if input.UserInputType == Enum.UserInputType.Touch then
		holdRotLeft = false
		holdRotRight = false
		holdRotUp = false
		holdRotDown = false
	end
end)

UserInputService.InputChanged:Connect(function(input)
	if not teleEquipped or not holdingPart or editMode then return end
	if input.UserInputType == Enum.UserInputType.MouseWheel then
		holdDistance = math.clamp(holdDistance - input.Position.Z * 4, 6, TELEKINESIS_MAX_DIST)
	end
end)

RunService.Heartbeat:Connect(function()
	local part = holdingPart
	if not part or isFrozenInAir then return end
	if not part.Parent then return end

	if part.Anchored then
		pcall(function() part.Anchored = false end)
	end

	local now = os.clock()
	local forceClaim = now < grabGraceUntil
	tryClaimPart(part, forceClaim)

	pcall(function()
		local damping = forceClaim and 0.45 or 0.78
		part.AssemblyLinearVelocity = part.AssemblyLinearVelocity * damping
		part.AssemblyAngularVelocity = part.AssemblyAngularVelocity * damping
	end)

	if targetPartAnchor and (not bodyPos or not bodyPos.Parent or not bodyGyro or not bodyGyro.Parent) then
		attachConstraints(part, targetPartAnchor)
	end
end)

RunService.RenderStepped:Connect(function(dt)
	if not teleEquipped then
		setSelectionBox(nil, nil)
		return
	end

	local cam = Workspace.CurrentCamera or camera
	if not cam then return end

	local part = holdingPart
	if part then
		if not part:IsDescendantOf(Workspace) then
			if missingSince == 0 then
				missingSince = os.clock()
			elseif (os.clock() - missingSince) > 0.35 then
				cleanupTele(false, true)
			end
			return
		end
		missingSince = 0

		local anchor = ensureTargetAnchor(part.CFrame)
		setSelectionBox(part, getBoxColor("held"))

		local spinMult = getSpinRateMultiplier()
		if isSpinning then
			rotY += SPIN_SPEED_Y * spinMult * dt
			rotX += SPIN_SPEED_X * spinMult * dt
		else
			if holdRotLeft then rotY -= rotateSpeed * dt * 10 end
			if holdRotRight then rotY += rotateSpeed * dt * 10 end
			if holdRotUp then rotX += rotateSpeed * dt * 10 end
			if holdRotDown then rotX -= rotateSpeed * dt * 10 end
		end
		local rotCF = CFrame.Angles(math.rad(rotX), math.rad(rotY), math.rad(rotZ))

		driftThreshold = math.max(holdDistance * 2.5, 45)
		if isFrozenInAir and frozenCFrame then
			local lockedCF = frozenCFrame * rotCF
			anchor.CFrame = lockedCF
			currentDrift = 0
			pcall(function()
				part.Anchored = true
				part.CFrame = lockedCF
				part.AssemblyLinearVelocity = Vector3.zero
				part.AssemblyAngularVelocity = Vector3.zero
			end)
			updateDriftHud(
				string.format("FROZEN%s | %s | Drift: 0.0", isSpinning and string.format(" [SPIN x%.2f]", spinMult) or "", part.Name),
				0,
				Color3.fromRGB(165, 105, 255)
			)
		else
			local desiredCF = CFrame.new(cam.CFrame.Position + cam.CFrame.LookVector * holdDistance) * rotCF
			currentDrift = (part.Position - desiredCF.Position).Magnitude

			if currentDrift > driftThreshold then
				anchor.CFrame = anchor.CFrame:Lerp(desiredCF, 0.75)
				tryClaimPart(part, false)
			else
				anchor.CFrame = desiredCF
			end

			local ratio = currentDrift / driftThreshold
			local barCol = ratio > 0.85 and Color3.fromRGB(255, 75, 75)
				or (ratio > 0.45 and Color3.fromRGB(255, 195, 65) or Color3.fromRGB(80, 225, 145))
			updateDriftHud(
				string.format("Held%s:%s | Drift:%.1f/%.0f", isSpinning and string.format("[SPIN x%.2f]", spinMult) or "", part.Name, currentDrift, driftThreshold),
				ratio,
				barCol
			)
		end
		return
	end

	local hit, anchored = getAimedHit()
	if hit then
		local kind: "anchored" | "unanchored" = anchored and "anchored" or "unanchored"
		setSelectionBox(hit, getBoxColor(kind))
		updateDriftHud(
			string.format("%s:%s | Drift: 0.0", anchored and "ANC" or "FREE", hit.Name),
			0,
			getBoxColor(kind)
		)
	else
		setSelectionBox(nil, nil)
		updateDriftHud(editMode and "Edit Mode | Drift: 0.0" or "Idle | Drift: 0.0", 0, Color3.fromRGB(90, 205, 255))
	end
end)
