--[[
  ULTIMATE ESP v3 (LocalScript), ПК + телефон
  Куда: StarterPlayer > StarterPlayerScripts

  Игроки видны всегда и везде:
   • сквозь стены (Chams AlwaysOnTop), без лимита дальности
   • за экраном и за спиной: стрелки по краю экрана + линия к ним
   • радар-миникарта, HUD с ближайшим игроком

  Меню: кнопка "ESP" (тап = вкл/выкл, зажать и тянуть = переместить) и кнопка "⚙".
  ПК: RightShift = вкл/выкл.
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local LocalPlayer = Players.LocalPlayer
local Camera = Workspace.CurrentCamera
local IS_MOBILE = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled

----------------------------------------------------------------
-- НАСТРОЙКИ
----------------------------------------------------------------
local CONFIG = {
	Enabled = true,
	ToggleKey = Enum.KeyCode.RightShift,

	-- ВАЖНО: LocalScript в StarterPlayerScripts запускается у ВСЕХ игроков.
	-- Впиши сюда свой UserId (и админов), чтобы ESP был только у вас.
	-- Пусто {} = у всех.
	AllowedUserIds = {},

	MaxDistance = math.huge,                      -- без ограничения
	SkeletonDistance = IS_MOBILE and 300 or 800,  -- скелеты дальше слишком мелкие
	FarDistance = 300,                            -- дальние обновляем реже
	FarUpdateEvery = IS_MOBILE and 3 or 2,
	MaxChams = 30,                                -- лимит Highlight в Roblox = 31
	RadarRange = 300,

	-- функции (всё переключается в меню ⚙)
	Chams = true,
	Tracers = true,
	Skeleton = true,
	Boxes = true,
	Names = true,
	Distance = true,
	Health = true,
	Tools = true,        -- что держит в руках
	LookLines = true,    -- куда смотрит игрок
	HeadDots = true,
	Arrows = true,       -- стрелки за экраном
	Radar = true,
	VisCheck = true,     -- цвет: виден / за стеной
	Closest = true,      -- подсветка ближайшего к прицелу
	HUD = true,
	TeamCheck = false,   -- скрывать свою команду
	UseTeamColor = false,
	Rainbow = false,

	TracerOrigin = "Bottom", -- "Bottom" | "Center" | "Top"
	TracerThickness = IS_MOBILE and 1 or 1.5,
	LineThickness = IS_MOBILE and 1 or 1.5,
	TextSize = IS_MOBILE and 11 or 13,

	Colors = {
		Default = Color3.fromRGB(255, 60, 60),
		Visible = Color3.fromRGB(80, 255, 120),
		Hidden = Color3.fromRGB(255, 60, 60),
		Target = Color3.fromRGB(255, 215, 0),
		Skeleton = Color3.fromRGB(255, 255, 255),
	},
	ChamsFillTransparency = 0.55,
	ChamsOutlineTransparency = 0,
}

if #CONFIG.AllowedUserIds > 0 and not table.find(CONFIG.AllowedUserIds, LocalPlayer.UserId) then
	return
end

----------------------------------------------------------------
-- GUI
----------------------------------------------------------------
local gui = Instance.new("ScreenGui")
gui.Name = "ESP_Gui"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.DisplayOrder = 999
gui.Parent = LocalPlayer:WaitForChild("PlayerGui")

local hlFolder = Instance.new("Folder")
hlFolder.Name = "ESP_Highlights"
hlFolder.Parent = gui

local function newLine()
	local f = Instance.new("Frame")
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.BorderSizePixel = 0
	f.Visible = false
	f.Parent = gui
	return f
end

local function setLine(f, a, b, color, thickness)
	local d = b - a
	f.Position = UDim2.fromOffset((a.X + b.X) / 2, (a.Y + b.Y) / 2)
	f.Size = UDim2.fromOffset(d.Magnitude, thickness)
	f.Rotation = math.deg(math.atan2(d.Y, d.X))
	f.BackgroundColor3 = color
	f.Visible = true
end

local function newLabel(size)
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Font = Enum.Font.GothamBold
	l.TextSize = size or CONFIG.TextSize
	l.TextColor3 = Color3.new(1, 1, 1)
	l.TextStrokeTransparency = 0.3
	l.Size = UDim2.fromOffset(180, 14)
	l.Visible = false
	l.Parent = gui
	return l
end

-- Радар
local RADAR_SIZE = IS_MOBILE and 110 or 150
local RADAR_R = RADAR_SIZE / 2
local radar = Instance.new("Frame")
radar.Name = "Radar"
radar.Size = UDim2.fromOffset(RADAR_SIZE, RADAR_SIZE)
radar.Position = UDim2.new(1, -RADAR_SIZE - 10, 0, 60)
radar.BackgroundColor3 = Color3.new(0, 0, 0)
radar.BackgroundTransparency = 0.45
radar.BorderSizePixel = 0
radar.Parent = gui
Instance.new("UICorner", radar).CornerRadius = UDim.new(1, 0)
do
	local s = Instance.new("UIStroke", radar)
	s.Color = Color3.fromRGB(255, 255, 255)
	s.Transparency = 0.5
	local me = Instance.new("Frame")
	me.Size = UDim2.fromOffset(6, 6)
	me.AnchorPoint = Vector2.new(0.5, 0.5)
	me.Position = UDim2.fromScale(0.5, 0.5)
	me.BackgroundColor3 = Color3.fromRGB(80, 160, 255)
	me.BorderSizePixel = 0
	me.Parent = radar
	Instance.new("UICorner", me).CornerRadius = UDim.new(1, 0)
end

-- HUD
local hud = newLabel(12)
hud.AnchorPoint = Vector2.new(0.5, 0)
hud.Position = UDim2.new(0.5, 0, 0, 6)
hud.Size = UDim2.fromOffset(300, 16)

----------------------------------------------------------------
-- КНОПКИ И МЕНЮ
----------------------------------------------------------------
local button = Instance.new("TextButton")
button.Name = "ESP_Toggle"
button.Size = UDim2.fromOffset(72, 34)
button.Position = UDim2.new(0, 12, 0, 80)
button.BackgroundColor3 = Color3.fromRGB(20, 20, 20)
button.BackgroundTransparency = 0.25
button.Font = Enum.Font.GothamBold
button.TextSize = 13
button.AutoButtonColor = false
button.Parent = gui
Instance.new("UICorner", button).CornerRadius = UDim.new(0, 8)
local btnStroke = Instance.new("UIStroke", button)
btnStroke.Thickness = 1.5

local function refreshButton()
	local c = CONFIG.Enabled and Color3.fromRGB(80, 255, 120) or Color3.fromRGB(255, 80, 80)
	button.TextColor3 = c
	btnStroke.Color = c
	button.Text = CONFIG.Enabled and "ESP ON" or "ESP OFF"
end
refreshButton()

local gear = Instance.new("TextButton")
gear.Size = UDim2.fromOffset(34, 34)
gear.Position = UDim2.new(0, 90, 0, 80)
gear.BackgroundColor3 = Color3.fromRGB(20, 20, 20)
gear.BackgroundTransparency = 0.25
gear.TextColor3 = Color3.new(1, 1, 1)
gear.Font = Enum.Font.GothamBold
gear.TextSize = 18
gear.Text = "⚙"
gear.AutoButtonColor = false
gear.Parent = gui
Instance.new("UICorner", gear).CornerRadius = UDim.new(0, 8)

do -- перетаскивание кнопки ESP (тап = вкл/выкл)
	local dragging, moved, startType, startPos, startBtn = false, false, nil, nil, nil
	button.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
			dragging, moved = true, false
			startType = input.UserInputType
			startPos = input.Position
			startBtn = button.Position
		end
	end)
	UserInputService.InputChanged:Connect(function(input)
		if not dragging then return end
		if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseMovement then
			local delta = input.Position - startPos
			if delta.Magnitude > 8 then moved = true end
			if moved then
				local np = UDim2.new(startBtn.X.Scale, startBtn.X.Offset + delta.X, startBtn.Y.Scale, startBtn.Y.Offset + delta.Y)
				button.Position = np
				gear.Position = UDim2.new(np.X.Scale, np.X.Offset + 78, np.Y.Scale, np.Y.Offset)
			end
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if dragging and input.UserInputType == startType then
			dragging = false
			if not moved then
				CONFIG.Enabled = not CONFIG.Enabled
				refreshButton()
			end
		end
	end)
end

local menu = Instance.new("ScrollingFrame")
menu.Size = UDim2.fromOffset(210, 270)
menu.Position = UDim2.new(0, 12, 0, 124)
menu.BackgroundColor3 = Color3.fromRGB(18, 18, 18)
menu.BackgroundTransparency = 0.1
menu.BorderSizePixel = 0
menu.ScrollBarThickness = 4
menu.CanvasSize = UDim2.new()
menu.AutomaticCanvasSize = Enum.AutomaticSize.Y
menu.Visible = false
menu.Parent = gui
Instance.new("UICorner", menu).CornerRadius = UDim.new(0, 10)
do
	local l = Instance.new("UIListLayout", menu)
	l.Padding = UDim.new(0, 4)
	local p = Instance.new("UIPadding", menu)
	p.PaddingTop, p.PaddingBottom = UDim.new(0, 6), UDim.new(0, 6)
	p.PaddingLeft, p.PaddingRight = UDim.new(0, 6), UDim.new(0, 6)
end
gear.MouseButton1Click:Connect(function() menu.Visible = not menu.Visible end)

local MENU_ITEMS = {
	{ "Chams (сквозь стены)", "Chams" }, { "Линии", "Tracers" }, { "Скелеты", "Skeleton" },
	{ "Боксы", "Boxes" }, { "Имена", "Names" }, { "Дистанция", "Distance" },
	{ "Здоровье", "Health" }, { "Оружие в руках", "Tools" }, { "Куда смотрит", "LookLines" },
	{ "Точка на голове", "HeadDots" }, { "Стрелки за экраном", "Arrows" }, { "Радар", "Radar" },
	{ "Цвет: видно/за стеной", "VisCheck" }, { "Ближайший к прицелу", "Closest" }, { "HUD", "HUD" },
	{ "Скрыть свою команду", "TeamCheck" }, { "Цвет команды", "UseTeamColor" }, { "Радуга", "Rainbow" },
}

local function styleToggle(b, label, on)
	b.Text = label .. ": " .. (on and "ВКЛ" or "ВЫКЛ")
	b.TextColor3 = on and Color3.fromRGB(80, 255, 120) or Color3.fromRGB(200, 200, 200)
end

for _, item in ipairs(MENU_ITEMS) do
	local label, key = item[1], item[2]
	local b = Instance.new("TextButton")
	b.Size = UDim2.new(1, 0, 0, 28)
	b.BackgroundColor3 = Color3.fromRGB(40, 40, 40)
	b.Font = Enum.Font.GothamBold
	b.TextSize = 12
	b.AutoButtonColor = true
	b.Parent = menu
	Instance.new("UICorner", b).CornerRadius = UDim.new(0, 6)
	styleToggle(b, label, CONFIG[key])
	b.MouseButton1Click:Connect(function()
		CONFIG[key] = not CONFIG[key]
		styleToggle(b, label, CONFIG[key])
	end)
end

do
	local origins = { "Bottom", "Center", "Top" }
	local b = Instance.new("TextButton")
	b.Size = UDim2.new(1, 0, 0, 28)
	b.BackgroundColor3 = Color3.fromRGB(40, 40, 40)
	b.Font = Enum.Font.GothamBold
	b.TextSize = 12
	b.TextColor3 = Color3.fromRGB(255, 215, 0)
	b.Text = "Линии из: " .. CONFIG.TracerOrigin
	b.Parent = menu
	Instance.new("UICorner", b).CornerRadius = UDim.new(0, 6)
	b.MouseButton1Click:Connect(function()
		local i = table.find(origins, CONFIG.TracerOrigin) or 1
		CONFIG.TracerOrigin = origins[i % #origins + 1]
		b.Text = "Линии из: " .. CONFIG.TracerOrigin
	end)
end

----------------------------------------------------------------
-- СКЕЛЕТ
----------------------------------------------------------------
local R15 = {
	{ "Head", "UpperTorso" }, { "UpperTorso", "LowerTorso" },
	{ "UpperTorso", "LeftUpperArm" }, { "LeftUpperArm", "LeftLowerArm" }, { "LeftLowerArm", "LeftHand" },
	{ "UpperTorso", "RightUpperArm" }, { "RightUpperArm", "RightLowerArm" }, { "RightLowerArm", "RightHand" },
	{ "LowerTorso", "LeftUpperLeg" }, { "LeftUpperLeg", "LeftLowerLeg" }, { "LeftLowerLeg", "LeftFoot" },
	{ "LowerTorso", "RightUpperLeg" }, { "RightUpperLeg", "RightLowerLeg" }, { "RightLowerLeg", "RightFoot" },
}
local R6 = {
	{ "Head", "Torso" },
	{ "Torso", "Left Arm" }, { "Torso", "Right Arm" },
	{ "Torso", "Left Leg" }, { "Torso", "Right Leg" },
}

----------------------------------------------------------------
-- ENTRY
----------------------------------------------------------------
local entries = {}
local Frame = 0
local Fwd, Right = Vector3.new(0, 0, -1), Vector3.new(1, 0, 0)
local RainbowColor = Color3.new(1, 1, 1)
local TargetEntry = nil

local RayParams = RaycastParams.new()
RayParams.FilterType = Enum.RaycastFilterType.Exclude

local function createEntry(player)
	if entries[player] or player == LocalPlayer then return end
	local e = {
		All = {}, Distance = math.huge, CrossDist = math.huge, Visible = true,
		ChamsAllowed = true, LastDist = -1, LastName = "", Phase = math.random(0, 3), Alive = false,
	}
	local function reg(i) table.insert(e.All, i) return i end

	e.Tracer = reg(newLine())
	e.Look = reg(newLine())

	e.Box = reg(Instance.new("Frame"))
	e.Box.BackgroundTransparency = 1
	e.Box.BorderSizePixel = 0
	e.Box.Visible = false
	e.Box.Parent = gui
	e.BoxStroke = Instance.new("UIStroke")
	e.BoxStroke.Thickness = CONFIG.LineThickness
	e.BoxStroke.Parent = e.Box

	e.HealthBack = reg(Instance.new("Frame"))
	e.HealthBack.BackgroundColor3 = Color3.new(0, 0, 0)
	e.HealthBack.BorderSizePixel = 0
	e.HealthBack.Visible = false
	e.HealthBack.Parent = gui
	e.HealthFill = Instance.new("Frame")
	e.HealthFill.BorderSizePixel = 0
	e.HealthFill.AnchorPoint = Vector2.new(0, 1)
	e.HealthFill.Position = UDim2.fromScale(0, 1)
	e.HealthFill.Parent = e.HealthBack

	e.Name = reg(newLabel())
	e.Name.AnchorPoint = Vector2.new(0.5, 1)
	e.Dist = reg(newLabel())
	e.Dist.AnchorPoint = Vector2.new(0.5, 0)
	e.Tool = reg(newLabel())
	e.Tool.AnchorPoint = Vector2.new(0.5, 0)
	e.Tool.TextColor3 = Color3.fromRGB(255, 220, 120)

	e.HeadDot = reg(Instance.new("Frame"))
	e.HeadDot.Size = UDim2.fromOffset(6, 6)
	e.HeadDot.AnchorPoint = Vector2.new(0.5, 0.5)
	e.HeadDot.BorderSizePixel = 0
	e.HeadDot.Visible = false
	e.HeadDot.Parent = gui
	Instance.new("UICorner", e.HeadDot).CornerRadius = UDim.new(1, 0)

	e.Arrow = reg(newLabel(22))
	e.Arrow.Text = "▲"
	e.Arrow.AnchorPoint = Vector2.new(0.5, 0.5)
	e.Arrow.Size = UDim2.fromOffset(24, 24)
	e.ArrowInfo = reg(newLabel(11))
	e.ArrowInfo.AnchorPoint = Vector2.new(0.5, 0.5)

	e.Dot = reg(Instance.new("Frame"))
	e.Dot.Size = UDim2.fromOffset(5, 5)
	e.Dot.AnchorPoint = Vector2.new(0.5, 0.5)
	e.Dot.BorderSizePixel = 0
	e.Dot.Visible = false
	e.Dot.Parent = radar
	Instance.new("UICorner", e.Dot).CornerRadius = UDim.new(1, 0)

	e.Bones = {}
	for i = 1, #R15 do e.Bones[i] = reg(newLine()) end

	e.Highlight = reg(Instance.new("Highlight"))
	e.Highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
	e.Highlight.OutlineColor = Color3.new(1, 1, 1)
	e.Highlight.FillTransparency = CONFIG.ChamsFillTransparency
	e.Highlight.OutlineTransparency = CONFIG.ChamsOutlineTransparency
	e.Highlight.Enabled = false
	e.Highlight.Parent = hlFolder

	entries[player] = e
end

local function hideBones(e)
	for _, b in ipairs(e.Bones) do b.Visible = false end
end

local function hide2D(e)
	e.Box.Visible = false
	e.HealthBack.Visible = false
	e.Name.Visible = false
	e.Dist.Visible = false
	e.Tool.Visible = false
	e.HeadDot.Visible = false
	e.Look.Visible = false
	hideBones(e)
end

local function hideAll(e)
	hide2D(e)
	e.Tracer.Visible = false
	e.Arrow.Visible = false
	e.ArrowInfo.Visible = false
	e.Highlight.Enabled = false
	e.Dot.Visible = false
	e.Alive = false
	e.CrossDist = math.huge
end

local function removeEntry(player)
	local e = entries[player]
	if not e then return end
	for _, i in ipairs(e.All) do i:Destroy() end
	if TargetEntry == e then TargetEntry = nil end
	entries[player] = nil
end

----------------------------------------------------------------
-- UPDATE
----------------------------------------------------------------
local function tracerOrigin(vp)
	local o = CONFIG.TracerOrigin
	if o == "Center" then return Vector2.new(vp.X / 2, vp.Y / 2) end
	if o == "Top" then return Vector2.new(vp.X / 2, 0) end
	return Vector2.new(vp.X / 2, vp.Y)
end

local function update(player, e)
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local head = char and char:FindFirstChild("Head")

	if not (hum and root and head) or hum.Health <= 0 then return hideAll(e) end
	if CONFIG.TeamCheck and player.Team ~= nil and player.Team == LocalPlayer.Team then return hideAll(e) end

	local camPos = Camera.CFrame.Position
	local delta = root.Position - camPos
	local dist = delta.Magnitude
	e.Distance = dist
	if dist > CONFIG.MaxDistance then return hideAll(e) end
	e.Alive = true

	local C = CONFIG.Colors

	-- Проверка видимости (раз в 4 кадра на игрока)
	if CONFIG.VisCheck and (Frame + e.Phase) % 4 == 0 then
		local filter = { char }
		if LocalPlayer.Character then table.insert(filter, LocalPlayer.Character) end
		RayParams.FilterDescendantsInstances = filter
		e.Visible = Workspace:Raycast(camPos, head.Position - camPos, RayParams) == nil
	end

	-- Цвет
	local color = C.Default
	if CONFIG.Rainbow then
		color = RainbowColor
	elseif CONFIG.UseTeamColor and player.Team then
		color = player.TeamColor.Color
	end
	if CONFIG.VisCheck and not CONFIG.Rainbow then
		color = e.Visible and C.Visible or C.Hidden
	end
	if CONFIG.Closest and TargetEntry == e then color = C.Target end

	-- Chams
	local hl = e.Highlight
	if CONFIG.Chams and e.ChamsAllowed then
		if hl.Adornee ~= char then hl.Adornee = char end
		if hl.FillColor ~= color then hl.FillColor = color end
		hl.Enabled = true
	else
		hl.Enabled = false
	end

	-- Радар
	if CONFIG.Radar then
		local rMax = RADAR_R - 5
		local k = rMax / CONFIG.RadarRange
		local vec = Vector2.new(delta:Dot(Right) * k, -delta:Dot(Fwd) * k)
		if vec.Magnitude > rMax then vec = vec.Unit * rMax end
		e.Dot.Position = UDim2.fromOffset(RADAR_R + vec.X, RADAR_R + vec.Y)
		e.Dot.BackgroundColor3 = color
		e.Dot.Visible = true
	else
		e.Dot.Visible = false
	end

	local vp = Camera.ViewportSize
	local center = vp / 2
	local rp, onScreen = Camera:WorldToViewportPoint(root.Position)

	-- ЗА ЭКРАНОМ / ЗА СПИНОЙ: стрелка на краю + линия к ней
	if not onScreen then
		hide2D(e)
		e.CrossDist = math.huge

		local rel = Camera.CFrame:PointToObjectSpace(root.Position)
		local d = Vector2.new(rel.X, -rel.Y)
		if d.Magnitude < 1e-3 then d = Vector2.new(0, 1) end
		d = d.Unit
		local margin = 40
		local half = Vector2.new(center.X - margin, center.Y - margin)
		local sx = d.X ~= 0 and half.X / math.abs(d.X) or math.huge
		local sy = d.Y ~= 0 and half.Y / math.abs(d.Y) or math.huge
		local apos = center + d * math.min(sx, sy)

		if CONFIG.Arrows then
			e.Arrow.Position = UDim2.fromOffset(apos.X, apos.Y)
			e.Arrow.Rotation = math.deg(math.atan2(d.X, -d.Y))
			e.Arrow.TextColor3 = color
			e.Arrow.Visible = true
			local inner = apos - d * 26
			e.ArrowInfo.Position = UDim2.fromOffset(inner.X, inner.Y)
			e.ArrowInfo.Text = player.DisplayName .. " [" .. math.floor(dist * 0.28) .. " м]"
			e.ArrowInfo.Visible = true
		else
			e.Arrow.Visible = false
			e.ArrowInfo.Visible = false
		end

		if CONFIG.Tracers then
			setLine(e.Tracer, tracerOrigin(vp), apos, color, CONFIG.TracerThickness)
		else
			e.Tracer.Visible = false
		end
		return
	end

	e.Arrow.Visible = false
	e.ArrowInfo.Visible = false

	local top = Camera:WorldToViewportPoint(head.Position + Vector3.new(0, head.Size.Y / 2 + 0.15, 0))
	local bot = Camera:WorldToViewportPoint(root.Position - Vector3.new(0, 3, 0))
	local h = math.abs(bot.Y - top.Y)
	local w = h * 0.55
	local cx = rp.X
	e.CrossDist = (Vector2.new(rp.X, rp.Y) - center).Magnitude

	-- Tracer
	if CONFIG.Tracers then
		setLine(e.Tracer, tracerOrigin(vp), Vector2.new(cx, bot.Y), color, CONFIG.TracerThickness)
	else
		e.Tracer.Visible = false
	end

	-- Box
	if CONFIG.Boxes then
		e.Box.Position = UDim2.fromOffset(cx - w / 2, top.Y)
		e.Box.Size = UDim2.fromOffset(w, h)
		e.BoxStroke.Color = color
		e.Box.Visible = true
	else
		e.Box.Visible = false
	end

	-- Health bar
	if CONFIG.Health and hum.MaxHealth > 0 then
		local pct = math.clamp(hum.Health / hum.MaxHealth, 0, 1)
		e.HealthBack.Position = UDim2.fromOffset(cx - w / 2 - 5, top.Y)
		e.HealthBack.Size = UDim2.fromOffset(3, h)
		e.HealthFill.Size = UDim2.fromScale(1, pct)
		e.HealthFill.BackgroundColor3 = Color3.fromHSV(pct * 0.33, 1, 1)
		e.HealthBack.Visible = true
	else
		e.HealthBack.Visible = false
	end

	-- Имя (+ HP числом)
	if CONFIG.Names then
		local t = player.DisplayName
		if CONFIG.Health then t = t .. " · " .. math.floor(hum.Health) end
		if t ~= e.LastName then
			e.LastName = t
			e.Name.Text = t
		end
		e.Name.Position = UDim2.fromOffset(cx, top.Y - 2)
		e.Name.Visible = true
	else
		e.Name.Visible = false
	end

	-- Дистанция
	local yOff = bot.Y + 2
	if CONFIG.Distance then
		local m = math.floor(dist * 0.28)
		if m ~= e.LastDist then
			e.LastDist = m
			e.Dist.Text = "[" .. m .. " м]"
		end
		e.Dist.Position = UDim2.fromOffset(cx, yOff)
		e.Dist.Visible = true
		yOff += 13
	else
		e.Dist.Visible = false
	end

	-- Предмет в руках
	local tool = CONFIG.Tools and char:FindFirstChildOfClass("Tool")
	if tool then
		e.Tool.Text = tool.Name
		e.Tool.Position = UDim2.fromOffset(cx, yOff)
		e.Tool.Visible = true
	else
		e.Tool.Visible = false
  end
  -- Точка на голове и направление взгляда
	local hp = Camera:WorldToViewportPoint(head.Position)
	if CONFIG.HeadDots and hp.Z > 0 then
		e.HeadDot.Position = UDim2.fromOffset(hp.X, hp.Y)
		e.HeadDot.BackgroundColor3 = color
		e.HeadDot.Visible = true
	else
		e.HeadDot.Visible = false
	end

	if CONFIG.LookLines and hp.Z > 0 then
		local lp = Camera:WorldToViewportPoint(head.Position + head.CFrame.LookVector * 12)
		if lp.Z > 0 then
			setLine(e.Look, Vector2.new(hp.X, hp.Y), Vector2.new(lp.X, lp.Y), color, CONFIG.LineThickness)
		else
			e.Look.Visible = false
		end
	else
		e.Look.Visible = false
	end

	-- Скелет (только в пределах SkeletonDistance)
	if CONFIG.Skeleton and dist <= CONFIG.SkeletonDistance then
		local bones = hum.RigType == Enum.HumanoidRigType.R15 and R15 or R6
		for i, pair in ipairs(bones) do
			local pa, pb = char:FindFirstChild(pair[1]), char:FindFirstChild(pair[2])
			local line = e.Bones[i]
			if pa and pb then
				local a = Camera:WorldToViewportPoint(pa.Position)
				local b = Camera:WorldToViewportPoint(pb.Position)
				if a.Z > 0 and b.Z > 0 then
					setLine(line, Vector2.new(a.X, a.Y), Vector2.new(b.X, b.Y), C.Skeleton, CONFIG.LineThickness)
				else
					line.Visible = false
				end
			else
				line.Visible = false
			end
		end
		for i = #bones + 1, #e.Bones do e.Bones[i].Visible = false end
	else
		hideBones(e)
	end
end

----------------------------------------------------------------
-- ЗАПУСК
----------------------------------------------------------------
for _, p in ipairs(Players:GetPlayers()) do createEntry(p) end
Players.PlayerAdded:Connect(createEntry)
Players.PlayerRemoving:Connect(removeEntry)

local wasEnabled = true

RunService.RenderStepped:Connect(function()
	Camera = Workspace.CurrentCamera
	Frame += 1

	radar.Visible = CONFIG.Enabled and CONFIG.Radar
	hud.Visible = CONFIG.Enabled and CONFIG.HUD

	if not CONFIG.Enabled then
		if wasEnabled then
			for _, e in pairs(entries) do hideAll(e) end
			wasEnabled = false
		end
		return
	end
	wasEnabled = true

	local look = Camera.CFrame.LookVector
	local f = Vector3.new(look.X, 0, look.Z)
	if f.Magnitude > 0.01 then
		Fwd = f.Unit
		Right = Fwd:Cross(Vector3.yAxis)
	end
	RainbowColor = Color3.fromHSV((os.clock() * 0.25) % 1, 1, 1)

	-- Раз в 10 кадров: выбираем ближайших для Chams (лимит 31 Highlight)
	if Frame % 10 == 0 then
		local list = {}
		for _, e in pairs(entries) do
			if e.Alive then table.insert(list, e) end
		end
		table.sort(list, function(a, b) return a.Distance < b.Distance end)
		for i, e in ipairs(list) do e.ChamsAllowed = i <= CONFIG.MaxChams end
	end

	for player, e in pairs(entries) do
		local far = e.Distance > CONFIG.FarDistance
		if not far or Frame % CONFIG.FarUpdateEvery == 0 then
			update(player, e)
		end
	end

	-- Ближайший к прицелу + HUD
	local best, bestD = nil, 300
	local nearest, nearD, count = nil, math.huge, 0
	for player, e in pairs(entries) do
		if e.Alive then
			count += 1
			if e.Distance < nearD then nearest, nearD = player, e.Distance end
			if e.CrossDist < bestD then best, bestD = e, e.CrossDist end
		end
	end
	TargetEntry = best

	if CONFIG.HUD and Frame % 5 == 0 then
		if nearest then
			hud.Text = "Игроков: " .. count .. "  ·  Ближайший: " .. nearest.DisplayName .. " [" .. math.floor(nearD * 0.28) .. " м]"
		else
			hud.Text = "Игроков: 0"
		end
	end
end)

UserInputService.InputBegan:Connect(function(input, processed)
	if processed then return end
	if input.KeyCode == CONFIG.ToggleKey then
		CONFIG.Enabled = not CONFIG.Enabled
		refreshButton()
	end
end)
