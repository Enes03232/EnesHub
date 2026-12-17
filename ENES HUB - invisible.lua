-- ENES HUB - Görünmezlik
-- Tuş: Enes HUB > Universal > Görünmezlik kartındaki çark butonundan değişir
-- (getgenv().EnesHubSettings.Invisible.Key). Ekrandaki butona basarak da açılır.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local StarterGui = game:GetService("StarterGui")

local env = (getgenv and getgenv()) or _G
env.EnesHubStop = env.EnesHubStop or {}
-- Önceden açıksa önce onu kapat (iki tane üst üste çalışmasın)
if env.EnesHubStop["Görünmezlik"] then
	pcall(env.EnesHubStop["Görünmezlik"])
end

env.EnesHubSettings = env.EnesHubSettings or {}
env.EnesHubSettings.Invisible = env.EnesHubSettings.Invisible or {}
local S = env.EnesHubSettings.Invisible
if S.Key == nil then
	S.Key = "G"
end
S.Enabled = false

repeat
	task.wait()
until Players.LocalPlayer
local player = Players.LocalPlayer
local character, humanoid, rootPart
local parts = {}
local connections = {}

local function connect(signal, fn)
	local c = signal:Connect(fn)
	table.insert(connections, c)
	return c
end

local function notify(text)
	pcall(function()
		StarterGui:SetCore("SendNotification", { Title = "Enes HUB", Text = text, Duration = 2 })
	end)
end

local function updateCharacterData()
	character = player.Character or player.CharacterAdded:Wait()
	humanoid = character:WaitForChild("Humanoid")
	rootPart = character:WaitForChild("HumanoidRootPart")
	parts = {}
	for _, v in pairs(character:GetDescendants()) do
		if v:IsA("BasePart") and v.Transparency == 0 then
			table.insert(parts, v)
		end
	end
end

------------------------------------------------------------------------
-- BUTON (Enes HUB beyaz cam tasarımı, sürüklenebilir, mobil uyumlu)
------------------------------------------------------------------------
local WHITE = Color3.new(1, 1, 1)
local TEXT = Color3.fromRGB(18, 18, 20)
local GREEN = Color3.fromRGB(52, 199, 89)
local OFF = Color3.fromRGB(190, 190, 198)

-- Builder Sans (Enes HUB yazı tipi); yoksa Gotham Bold
local function setFont(label)
	local ok = pcall(function()
		label.FontFace = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.Bold)
	end)
	if not ok then
		label.Font = Enum.Font.GothamBold
	end
end

local guiParent = (gethui and gethui()) or player:WaitForChild("PlayerGui")
local old = guiParent:FindFirstChild("EnesHUB_Gorunmezlik")
if old then
	old:Destroy()
end

local sg = Instance.new("ScreenGui")
sg.Name = "EnesHUB_Gorunmezlik"
sg.ResetOnSpawn = false
sg.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
sg.DisplayOrder = 50
sg.Parent = guiParent

local btn = Instance.new("TextButton")
btn.AnchorPoint = Vector2.new(0.5, 0.5) -- basınca ortasından küçülsün
btn.Position = UDim2.new(0.5, 0, 0, 70)
btn.Size = UDim2.fromOffset(150, 42)
btn.BackgroundColor3 = WHITE
btn.BackgroundTransparency = 0.3
btn.AutoButtonColor = false
btn.Text = ""
btn.Active = true
btn.Parent = sg
Instance.new("UICorner", btn).CornerRadius = UDim.new(1, 0)

-- Sıvı cam kenarı: üstte ve altta parlak
local edge = Instance.new("UIStroke")
edge.Color = WHITE
edge.Thickness = 1.4
edge.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
edge.Parent = btn
local edgeGrad = Instance.new("UIGradient")
edgeGrad.Rotation = 65
edgeGrad.Transparency = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 0),
	NumberSequenceKeypoint.new(0.35, 0.7),
	NumberSequenceKeypoint.new(0.65, 0.8),
	NumberSequenceKeypoint.new(1, 0.15),
})
edgeGrad.Parent = edge
local fill = Instance.new("UIGradient")
fill.Rotation = 75
fill.Transparency = NumberSequence.new(0, 0.4)
fill.Parent = btn

-- Hafif gölge
for i = 1, 3 do
	local sh = Instance.new("Frame")
	sh.AnchorPoint = Vector2.new(0.5, 0.5)
	sh.Position = UDim2.new(0.5, 0, 0.5, 2 + i * 2)
	sh.Size = UDim2.new(1, i * 6, 1, i * 6)
	sh.BackgroundColor3 = Color3.new(0, 0, 0)
	sh.BackgroundTransparency = 1 - 0.05 / i
	sh.ZIndex = 0
	sh.Parent = btn
	Instance.new("UICorner", sh).CornerRadius = UDim.new(1, 0)
end

-- Durum noktası (kapalı gri, açık yeşil + nabız)
local dot = Instance.new("Frame")
dot.AnchorPoint = Vector2.new(0.5, 0.5)
dot.Position = UDim2.new(0, 22, 0.5, 0)
dot.Size = UDim2.fromOffset(10, 10)
dot.BackgroundColor3 = OFF
dot.ZIndex = 3
dot.Parent = btn
Instance.new("UICorner", dot).CornerRadius = UDim.new(1, 0)
local pulse = Instance.new("Frame")
pulse.AnchorPoint = Vector2.new(0.5, 0.5)
pulse.Position = UDim2.fromScale(0.5, 0.5)
pulse.Size = UDim2.fromScale(1, 1)
pulse.BackgroundColor3 = GREEN
pulse.BackgroundTransparency = 1
pulse.ZIndex = 2
pulse.Parent = dot
Instance.new("UICorner", pulse).CornerRadius = UDim.new(1, 0)

local title = Instance.new("TextLabel")
title.BackgroundTransparency = 1
title.Position = UDim2.fromOffset(36, 0)
title.Size = UDim2.new(1, -46, 1, 0)
setFont(title)
title.TextSize = 15
title.TextColor3 = TEXT
title.TextXAlignment = Enum.TextXAlignment.Left
title.Text = "Görünmez"
title.ZIndex = 3
title.Parent = btn

local keyLabel = Instance.new("TextLabel")
keyLabel.AnchorPoint = Vector2.new(1, 0.5)
keyLabel.Position = UDim2.new(1, -12, 0.5, 0)
keyLabel.Size = UDim2.fromOffset(28, 22)
keyLabel.BackgroundColor3 = Color3.new(0, 0, 0)
keyLabel.BackgroundTransparency = 0.92
setFont(keyLabel)
keyLabel.TextSize = 12
keyLabel.TextColor3 = Color3.fromRGB(62, 62, 70)
keyLabel.ZIndex = 3
keyLabel.Parent = btn
Instance.new("UICorner", keyLabel).CornerRadius = UDim.new(0, 8)

local scale = Instance.new("UIScale")
scale.Parent = btn

local function tween(obj, time, props, style)
	local t = TweenService:Create(obj, TweenInfo.new(time, style or Enum.EasingStyle.Quint, Enum.EasingDirection.Out), props)
	t:Play()
	return t
end

-- Tuş adı butonda görünsün (dokunmatikte yer kaplamasın)
local function refreshKey()
	local touch = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
	keyLabel.Visible = not touch
	keyLabel.Text = #S.Key <= 3 and S.Key or S.Key:sub(1, 3)
end
refreshKey()

local pulseTween = TweenService:Create(pulse, TweenInfo.new(1.1, Enum.EasingStyle.Sine, Enum.EasingDirection.Out, -1), {
	Size = UDim2.fromScale(2.6, 2.6),
	BackgroundTransparency = 1,
})

local function setVisual()
	local on = S.Enabled
	tween(dot, 0.25, { BackgroundColor3 = on and GREEN or OFF })
	title.Text = on and "Görünmez: Açık" or "Görünmez"
	if on then
		pulse.BackgroundTransparency = 0.4
		pulse.Size = UDim2.fromScale(1, 1)
		pulseTween:Play()
	else
		pulseTween:Cancel()
		pulse.BackgroundTransparency = 1
	end
	scale.Scale = 0.9
	tween(scale, 0.45, { Scale = 1 }, Enum.EasingStyle.Back)
end

local function applyTransparency()
	for _, v in pairs(parts) do
		if v.Parent then
			v.Transparency = S.Enabled and 0.5 or 0
		end
	end
end

local function setEnabled(v)
	S.Enabled = v
	applyTransparency()
	setVisual()
end

local function toggle()
	setEnabled(not S.Enabled)
	notify(S.Enabled and "Görünmezlik açıldı" or "Görünmezlik kapandı")
end

-- Sürükleme: az hareket = dokunma (aç/kapa), fazla hareket = taşıma
local dragInput, dragStart, startPos, moved = nil, nil, nil, false
btn.InputBegan:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		dragInput, dragStart, startPos, moved = input, input.Position, btn.Position, false
		tween(scale, 0.08, { Scale = 0.93 })
	end
end)
connect(UserInputService.InputChanged, function(input)
	if not dragInput then
		return
	end
	if input == dragInput or input.UserInputType == Enum.UserInputType.MouseMovement then
		local delta = input.Position - dragStart
		if not moved and delta.Magnitude > 6 then
			moved = true
			tween(scale, 0.2, { Scale = 1.05 })
		end
		if moved then
			-- Ekranın dışına çıkmasın
			local vp = workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize or Vector2.new(800, 600)
			local half = btn.AbsoluteSize / 2
			local x = math.clamp(startPos.X.Offset + delta.X + startPos.X.Scale * vp.X, half.X, vp.X - half.X)
			local y = math.clamp(startPos.Y.Offset + delta.Y + startPos.Y.Scale * vp.Y, half.Y, vp.Y - half.Y)
			btn.Position = UDim2.fromOffset(x, y)
		end
	end
end)
connect(UserInputService.InputEnded, function(input)
	if dragInput and (input == dragInput or input.UserInputType == Enum.UserInputType.MouseButton1) then
		dragInput = nil
		tween(scale, 0.4, { Scale = 1 }, Enum.EasingStyle.Back)
		if not moved then
			toggle()
		end
	end
end)

------------------------------------------------------------------------
-- GÖRÜNMEZLİK
------------------------------------------------------------------------
updateCharacterData()

connect(UserInputService.InputBegan, function(input)
	-- Sohbete yazarken ya da hub'da tuş atanırken çalışmasın
	if UserInputService:GetFocusedTextBox() or env.EnesHubCapturing then
		return
	end
	if input.KeyCode.Name == S.Key then
		toggle()
	end
end)

local lastKey = S.Key
connect(RunService.Heartbeat, function()
	if S.Key ~= lastKey then -- tuş ayarlardan değişti
		lastKey = S.Key
		refreshKey()
	end
	if S.Enabled and rootPart and humanoid then
		local oldCF = rootPart.CFrame
		local oldOffset = humanoid.CameraOffset
		local hideCF = oldCF * CFrame.new(0, -200000, 0)

		rootPart.CFrame = hideCF
		humanoid.CameraOffset = hideCF:ToObjectSpace(CFrame.new(oldCF.Position)).Position
		RunService.RenderStepped:Wait()
		rootPart.CFrame = oldCF
		humanoid.CameraOffset = oldOffset
	end
end)

connect(player.CharacterAdded, function()
	if S.Enabled then
		setEnabled(false)
	end
	task.wait(1)
	updateCharacterData()
end)

-- Enes HUB'daki "Yeniden çalıştır" butonu için: her şeyi kapatır
local function stop()
	for _, c in ipairs(connections) do
		c:Disconnect()
	end
	table.clear(connections)
	S.Enabled = false
	applyTransparency()
	if sg then
		sg:Destroy()
	end
	if env.EnesHubStop["Görünmezlik"] == stop then
		env.EnesHubStop["Görünmezlik"] = nil
	end
end
env.EnesHubStop["Görünmezlik"] = stop

notify(S.Key .. " tuşu ya da ekrandaki buton ile aç / kapat")
