-- ENES HUB - Team ESP (eski sistem + Enes HUB ayarları)
-- Ayarlar: Enes HUB > Universal > Team ESP kartındaki çark butonu
-- (getgenv().EnesHubSettings.ESP). Değişiklikler anında uygulanır.

local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")

local player = Players.LocalPlayer
local env = (getgenv and getgenv()) or _G
local highlights = {}
local drawings = {} -- [oyuncu] = { line, name, dist }
local connections = {}

-- Ayarlar (hub olmadan çalıştırılırsa da bu değerlerle eskisi gibi çalışır)
local DEFAULTS = {
	Enabled = false,
	Key = "Z",
	Visibility = 50, -- 50 = eski görünüm
	MaxRange = 2000, -- 2000 = sınırsız
	Snapline = false,
	TeamColorSnapline = true,
	Name = false,
	Distance = false,
	TeamFilter = false,
	Teams = {},
	ThemeOn = false, -- ESP Teması açık mı
	Theme = "Okyanus", -- seçili skin
}
env.EnesHubSettings = env.EnesHubSettings or {}
env.EnesHubSettings.ESP = env.EnesHubSettings.ESP or {}
local S = env.EnesHubSettings.ESP
for k, v in pairs(DEFAULTS) do
	if S[k] == nil then
		S[k] = type(v) == "table" and {} or v
	end
end
local UNLIMITED = 2000

local function teamColor(targetPlayer)
	if targetPlayer.Team then
		return targetPlayer.Team.TeamColor.Color
	end
	return Color3.fromRGB(255, 255, 255)
end

------------------------------------------------------------------------
-- TEMALAR / SKINLER
-- Desenli skinler vücut parçalarının yüzeyine çizilir (SurfaceGui).
-- Oyuncu görünürken desen, duvar arkasındayken tema renginde highlight.
-- Desensiz (Solid) temalar sadece highlight rengini canlı değiştirir.
------------------------------------------------------------------------
local rgb = Color3.fromRGB
local WHITE = Color3.new(1, 1, 1)
env.EnesHubESPVersion = 3 -- hub bu sürümü görünce "eski ESP açık" uyarısını kaldırır

-- Renk listesinde yumuşak döngü (x: 0-1 arası, başa sarar)
local function flow(cols, x)
	local n = #cols
	x = (x % 1) * n
	local i = math.floor(x)
	local f = x - i
	f = f * f * (3 - 2 * f)
	return cols[i + 1]:Lerp(cols[(i + 1) % n + 1], f)
end
local function wave(t, speed, p)
	return math.sin(t * speed + p) * 0.5 + 0.5
end

-- Desensiz temalar: (zaman, oyuncu kayması) -> dolgu, kenar, dolgu eki, kenar eki
local SOLID = {
	Neon = function(t, p)
		local f = math.clamp(math.sin(t * 3 + p) * 3 + 0.5, 0, 1)
		local flicker = (1 - math.abs(math.sin(t * 7 + p * 2))) * 0.2
		local cyan, pink = rgb(0, 255, 240), rgb(255, 0, 200)
		return cyan:Lerp(pink, f), pink:Lerp(cyan, f), flicker, 0
	end,
	["Altın"] = function(t, p)
		local shine = math.max(0, math.sin(t * 2.2 + p)) ^ 8
		local gold = rgb(205, 145, 20):Lerp(rgb(255, 215, 90), wave(t, 1.2, p))
		return gold:Lerp(rgb(255, 250, 220), shine), rgb(255, 225, 130):Lerp(WHITE, shine), -shine * 0.2, 0
	end,
	["Kan Ayı"] = function(t, p)
		local x = (t + p * 0.3) % 1.1
		local beat = math.clamp(math.exp(-((x - 0.1) / 0.06) ^ 2) + 0.7 * math.exp(-((x - 0.32) / 0.06) ^ 2), 0, 1)
		return rgb(85, 0, 0):Lerp(rgb(255, 25, 25), beat), rgb(60, 0, 0):Lerp(rgb(255, 90, 90), beat), -beat * 0.15, 0
	end,
	Hayalet = function(t, p)
		local breath = wave(t, 1.5, p)
		return rgb(235, 235, 255):Lerp(rgb(185, 195, 255), breath), WHITE, breath * 0.35, breath * 0.4
	end,
}

-- === SKIN KÜTÜPHANESİ (TeamESP scripti ile Universal.lua'da birebir aynı) ===
-- Base: arka plan renkleri (döner), Stripes: çizgi katmanları, Spots: benekler
-- Solid = true olanlar desensiz, sadece highlight rengiyle çalışır.
local SKINS = {
	{ Name = "Klasik", Solid = true, Base = { rgb(255, 95, 95), rgb(95, 150, 255), rgb(95, 220, 135) } },
	{ Name = "Neon", Solid = true, Base = { rgb(0, 255, 240), rgb(255, 0, 200) }, Spin = 90 },
	{ Name = "Altın", Solid = true, Base = { rgb(205, 145, 20), rgb(255, 215, 90), rgb(255, 248, 215) } },
	{ Name = "Kan Ayı", Solid = true, Base = { rgb(60, 0, 0), rgb(255, 25, 25), rgb(85, 0, 0) } },
	{ Name = "Hayalet", Solid = true, Base = { rgb(235, 235, 255), rgb(185, 195, 255), rgb(250, 250, 255) } },
	{
		Name = "Okyanus",
		Base = { rgb(0, 45, 130), rgb(0, 130, 195), rgb(50, 205, 250) },
		Stripes = { { Color = rgb(210, 245, 255), Count = 4, Angle = 12, Soft = true, Alpha = 0.55, Sway = 0.18 } },
		Spots = { Colors = { rgb(225, 250, 255) }, Count = 4, Size = { 0.08, 0.16 }, Alpha = 0.55, Ring = rgb(255, 255, 255), RingSize = 1.5, Move = "rise" },
		Edge = rgb(210, 245, 255),
	},
	{
		Name = "Lav",
		Base = { rgb(45, 0, 0), rgb(110, 12, 0) },
		Stripes = { { Color = rgb(255, 110, 0), Count = 3, Angle = 60, Width = 0.18, Alpha = 0.25, Sway = 0.1 } },
		Spots = { Colors = { rgb(255, 90, 0), rgb(255, 180, 30) }, Count = 5, Size = { 0.2, 0.4 }, Move = "pulse" },
		Wall = rgb(255, 70, 0),
		Edge = rgb(255, 210, 80),
	},
	{
		Name = "Galaksi",
		Base = { rgb(15, 8, 50), rgb(65, 20, 135), rgb(150, 40, 190), rgb(25, 20, 90) },
		Spots = { Colors = { rgb(255, 255, 255), rgb(200, 220, 255) }, Count = 6, Size = { 0.04, 0.09 }, Move = "twinkle" },
		Edge = rgb(220, 200, 255),
	},
	{
		Name = "Leopar",
		Base = { rgb(225, 160, 60), rgb(245, 200, 115) },
		Spots = { Colors = { rgb(165, 105, 35) }, Count = 5, Size = { 0.18, 0.28 }, Ring = rgb(35, 20, 8), RingSize = 3, Move = "none" },
		Wall = rgb(230, 165, 60),
		Edge = rgb(60, 35, 10),
	},
	{
		Name = "Dalmaçyalı",
		Base = { rgb(250, 250, 250) },
		Spots = { Colors = { rgb(20, 20, 22) }, Count = 5, Size = { 0.12, 0.26 }, Move = "none" },
		Wall = rgb(240, 240, 240),
		Edge = rgb(20, 20, 22),
	},
	{
		Name = "Zebra",
		Base = { rgb(250, 250, 250) },
		Stripes = { { Color = rgb(15, 15, 18), Count = 4, Angle = 70, Width = 0.45, Sway = 0.05 } },
		Wall = rgb(235, 235, 235),
		Edge = rgb(15, 15, 18),
	},
	{
		Name = "Kaplan",
		Base = { rgb(255, 130, 20), rgb(255, 170, 60) },
		Stripes = { { Color = rgb(20, 10, 5), Count = 4, Angle = 80, Width = 0.3, Sway = 0.05 } },
		Wall = rgb(255, 140, 30),
		Edge = rgb(30, 15, 5),
	},
	{
		Name = "Kamuflaj",
		Base = { rgb(85, 105, 50) },
		Spots = { Colors = { rgb(55, 70, 32), rgb(140, 128, 88), rgb(38, 42, 28) }, Count = 6, Size = { 0.25, 0.45 }, Move = "none" },
		Wall = rgb(90, 110, 55),
		Edge = rgb(160, 150, 100),
	},
	{
		Name = "Puantiyeli",
		Base = { rgb(255, 115, 165), rgb(255, 160, 200) },
		Spots = { Colors = { rgb(255, 255, 255) }, Count = 5, Size = { 0.12, 0.16 } },
		Edge = rgb(255, 255, 255),
	},
	{
		Name = "Ekose",
		Base = { rgb(185, 25, 35) },
		Stripes = {
			{ Color = rgb(40, 0, 5), Count = 3, Angle = 0, Width = 0.35, Alpha = 0.4 },
			{ Color = rgb(40, 0, 5), Count = 3, Angle = 90, Width = 0.35, Alpha = 0.4 },
			{ Color = rgb(255, 230, 150), Count = 3, Angle = 0, Width = 0.08, Alpha = 0.3 },
		},
		Wall = rgb(185, 25, 35),
		Edge = rgb(255, 230, 150),
	},
	{
		Name = "Matrix",
		Base = { rgb(0, 12, 2) },
		Stripes = { { Color = rgb(0, 255, 70), Count = 4, Angle = 0, Width = 0.12, Alpha = 0.45 } },
		Spots = { Colors = { rgb(120, 255, 140), rgb(0, 200, 50) }, Count = 6, Size = { 0.05, 0.09 }, Shape = "square", Move = "fall" },
		Wall = rgb(0, 200, 60),
		Edge = rgb(0, 255, 70),
	},
	{
		Name = "Buz",
		Base = { rgb(140, 210, 255), rgb(230, 248, 255) },
		Spots = { Colors = { rgb(255, 255, 255) }, Count = 4, Size = { 0.15, 0.28 }, Alpha = 0.35, Shape = "diamond", Move = "twinkle" },
		Edge = rgb(255, 255, 255),
	},
	{
		Name = "Zehir",
		Base = { rgb(15, 90, 15), rgb(85, 195, 30) },
		Spots = { Colors = { rgb(180, 255, 80) }, Count = 5, Size = { 0.08, 0.18 }, Alpha = 0.4, Ring = rgb(220, 255, 140), RingSize = 1.5, Move = "rise" },
		Edge = rgb(200, 255, 60),
	},
	{
		Name = "Kuzey Işıkları",
		Base = { rgb(8, 18, 40), rgb(18, 38, 70) },
		Stripes = {
			{ Color = rgb(40, 255, 160), Count = 2, Angle = -20, Soft = true, Alpha = 0.35, Sway = 0.2, Speed = 0.6 },
			{ Color = rgb(180, 90, 255), Count = 2, Angle = 25, Soft = true, Alpha = 0.45, Sway = 0.2, Speed = 0.5 },
		},
		Wall = rgb(40, 230, 170),
		Edge = rgb(170, 255, 220),
	},
	{
		Name = "Gökkuşağı",
		Base = { rgb(255, 70, 70), rgb(255, 200, 50), rgb(70, 220, 110), rgb(70, 150, 255), rgb(190, 80, 255) },
		Spin = 90,
		Edge = rgb(255, 255, 255),
	},
	{
		Name = "Sakura",
		Base = { rgb(255, 185, 210), rgb(255, 225, 235) },
		Spots = { Colors = { rgb(255, 255, 255), rgb(255, 130, 175) }, Count = 5, Size = { 0.07, 0.12 }, Move = "fall" },
		Edge = rgb(255, 120, 170),
	},
	{
		Name = "Gün Batımı",
		Base = { rgb(255, 95, 60), rgb(255, 160, 70), rgb(230, 70, 140), rgb(120, 60, 180) },
		Spots = { Colors = { rgb(255, 225, 130) }, Count = 1, Size = { 0.45, 0.55 }, Alpha = 0.35, Move = "pulse" },
		Edge = rgb(255, 215, 150),
	},
}
local SKIN_BY_NAME = {}
for _, sk in ipairs(SKINS) do
	SKIN_BY_NAME[sk.Name] = sk
end

-- Bir yüzeye (Frame / SurfaceGui) skin çizer; döndürdüğü fonksiyon animasyonu yürütür
-- lite = küçük parçalar için sadece arka plan (performans)
local function buildSkin(parent, spec, seed, z, lite)
	z = z or 1
	local rnd = Random.new(seed)
	local anims = {}
	local root = Instance.new("Frame")
	root.Name = "Skin"
	root.Size = UDim2.fromScale(1, 1)
	root.BorderSizePixel = 0
	root.ClipsDescendants = true
	root.ZIndex = z
	root.BackgroundColor3 = Color3.new(1, 1, 1)
	local base = spec.Base
	if #base > 1 then
		local keys = {}
		for i, c in ipairs(base) do
			keys[i] = ColorSequenceKeypoint.new((i - 1) / #base, c)
		end
		keys[#keys + 1] = ColorSequenceKeypoint.new(1, base[1])
		local g = Instance.new("UIGradient")
		g.Color = ColorSequence.new(keys)
		local r0, spin = rnd:NextNumber(0, 360), spec.Spin or 22
		g.Rotation = r0
		g.Parent = root
		table.insert(anims, function(t)
			g.Rotation = (r0 + t * spin) % 360
		end)
	else
		root.BackgroundColor3 = base[1]
	end
	if not lite then
		for _, st in ipairs(spec.Stripes or {}) do
			local f = Instance.new("Frame")
			f.AnchorPoint = Vector2.new(0.5, 0.5)
			f.Position = UDim2.fromScale(0.5, 0.5)
			f.Size = UDim2.fromScale(1.6, 1.6)
			f.BorderSizePixel = 0
			f.BackgroundColor3 = st.Color
			f.BackgroundTransparency = st.Alpha or 0
			f.ZIndex = z + 1
			f.Parent = root
			local n = math.min(st.Count or 3, st.Soft and 6 or 4)
			local h = (st.Width or 0.45) / (2 * n)
			local kp = { NumberSequenceKeypoint.new(0, 1) }
			for i = 0, n - 1 do
				local c = (i + 0.5) / n
				if st.Soft then
					table.insert(kp, NumberSequenceKeypoint.new(c - h, 1))
					table.insert(kp, NumberSequenceKeypoint.new(c, 0))
					table.insert(kp, NumberSequenceKeypoint.new(c + h, 1))
				else
					table.insert(kp, NumberSequenceKeypoint.new(c - h, 1))
					table.insert(kp, NumberSequenceKeypoint.new(c - h + 0.003, 0))
					table.insert(kp, NumberSequenceKeypoint.new(c + h - 0.003, 0))
					table.insert(kp, NumberSequenceKeypoint.new(c + h, 1))
				end
			end
			table.insert(kp, NumberSequenceKeypoint.new(1, 1))
			local g = Instance.new("UIGradient")
			g.Rotation = st.Angle or 0
			g.Transparency = NumberSequence.new(kp)
			g.Parent = f
			if st.Sway then
				local sp, ph = st.Speed or 0.8, rnd:NextNumber(0, 6.28)
				table.insert(anims, function(t)
					f.Position = UDim2.fromScale(0.5 + math.sin(t * sp + ph) * st.Sway, 0.5 + math.cos(t * sp * 0.7 + ph) * st.Sway * 0.5)
				end)
			end
		end
		local sp = spec.Spots
		if sp then
			for _ = 1, sp.Count do
				local s = Instance.new("Frame")
				local size = rnd:NextNumber(sp.Size[1], sp.Size[2])
				local x, y = rnd:NextNumber(0.12, 0.88), rnd:NextNumber(0.08, 0.92)
				local a0 = sp.Alpha or 0
				s.AnchorPoint = Vector2.new(0.5, 0.5)
				s.Position = UDim2.fromScale(x, y)
				s.Size = UDim2.fromScale(size, size)
				s.BorderSizePixel = 0
				s.BackgroundColor3 = sp.Colors[rnd:NextInteger(1, #sp.Colors)]
				s.BackgroundTransparency = a0
				s.ZIndex = z + 2
				s.Parent = root
				Instance.new("UIAspectRatioConstraint").Parent = s
				if sp.Shape == "diamond" then
					s.Rotation = 45
				elseif sp.Shape ~= "square" then
					local c = Instance.new("UICorner")
					c.CornerRadius = UDim.new(1, 0)
					c.Parent = s
				end
				if sp.Ring then
					local k = Instance.new("UIStroke")
					k.Color = sp.Ring
					k.Thickness = sp.RingSize or 3
					k.Parent = s
				end
				local ph = rnd:NextNumber(0, 6.28)
				if sp.Move == "rise" or sp.Move == "fall" then
					local spd = rnd:NextNumber(0.08, 0.18) * (sp.Move == "rise" and -1 or 1)
					table.insert(anims, function(t)
						s.Position = UDim2.fromScale(x + math.sin(t + ph) * 0.05, (y + t * spd) % 1.2 - 0.1)
					end)
				elseif sp.Move == "twinkle" then
					table.insert(anims, function(t)
						s.BackgroundTransparency = a0 + (1 - a0) * (math.sin(t * 3 + ph) * 0.5 + 0.5) ^ 2
					end)
				elseif sp.Move == "pulse" then
					table.insert(anims, function(t)
						local k = math.sin(t * 2 + ph) * 0.5 + 0.5
						s.Size = UDim2.fromScale(size * (0.8 + 0.35 * k), size * (0.8 + 0.35 * k))
						s.BackgroundTransparency = a0 + 0.35 * (1 - k)
					end)
				elseif sp.Move ~= "none" then
					table.insert(anims, function(t)
						s.Position = UDim2.fromScale(x + math.sin(t * 0.8 + ph) * 0.03, y + math.cos(t * 0.6 + ph) * 0.03)
					end)
				end
			end
		end
	end
	root.Parent = parent
	return root, function(t)
		for _, fn in ipairs(anims) do
			fn(t)
		end
	end
end
-- === SKIN KÜTÜPHANESİ SONU ===

local function playerPhase(targetPlayer)
	-- Herkes aynı anda aynı rengi almasın
	return (targetPlayer.UserId % 97) / 97 * math.pi * 2
end

-- Desen çizilen oyuncular: [karakter] = { Name, Guis, Anims, Last, On }
local skins = {}
local SKIN_FACES = { Enum.NormalId.Front, Enum.NormalId.Back, Enum.NormalId.Left, Enum.NormalId.Right, Enum.NormalId.Top }
local MAX_SKINNED = 6 -- performans: en yakın 6 görünen oyuncuya desen
local SKIN_RANGE = 250

local function removeSkin(character)
	local sk = skins[character]
	if sk then
		for _, g in ipairs(sk.Guis) do
			g:Destroy()
		end
		skins[character] = nil
	end
end

local function setSkinOn(sk, on)
	if sk.On ~= on then
		sk.On = on
		for _, g in ipairs(sk.Guis) do
			g.Enabled = on
		end
	end
end

local function addSkin(character, spec, targetPlayer)
	local sk = { Name = spec.Name, Guis = {}, Anims = {}, Last = 0, On = true }
	local idx = 0
	for _, part in ipairs(character:GetChildren()) do
		if part:IsA("BasePart") and part.Name ~= "HumanoidRootPart" and part.Transparency < 1 then
			idx = idx + 1
			local small = part.Size.Magnitude < 1.6 -- el, ayak: sadece arka plan
			for fi, face in ipairs(SKIN_FACES) do
				local sg = Instance.new("SurfaceGui")
				sg.Name = "EnesSkin"
				sg.Face = face
				sg.AlwaysOnTop = false
				sg.LightInfluence = 0
				sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
				sg.PixelsPerStud = 30
				sg.ZOffset = 1
				sg.ClipsDescendants = true
				sg.Adornee = part
				sg.Parent = part
				local _, anim = buildSkin(sg, spec, targetPlayer.UserId + idx * 31 + fi * 7, 1, small)
				table.insert(sk.Guis, sg)
				table.insert(sk.Anims, anim)
			end
		end
	end
	skins[character] = sk
	return sk
end

-- Oyuncu duvar arkasında mı
local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
local function canSee(character)
	local cam = workspace.CurrentCamera
	local root = character:FindFirstChild("HumanoidRootPart") or character:FindFirstChild("Head")
	if not cam or not root then
		return false
	end
	rayParams.FilterDescendantsInstances = { player.Character, character }
	local origin = cam.CFrame.Position
	return workspace:Raycast(origin, root.Position - origin, rayParams) == nil
end
local function addESP(character, targetPlayer)
	if highlights[character] then return end

	local highlight = Instance.new("Highlight")
	highlight.Name = "TeamColorESP"
	highlight.OutlineColor = Color3.new(1, 1, 1)
	highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
	highlight.Parent = character

	highlights[character] = highlight
end

local function removeESP(character)
	removeSkin(character)
	if highlights[character] then
		highlights[character]:Destroy()
		highlights[character] = nil
	end
end

-- Çizgi / isim / mesafe yazıları (Drawing)
local function newText(size, color)
	local t = Drawing.new("Text")
	t.Visible = false
	t.Size = size
	t.Center = true
	t.Outline = true
	t.OutlineColor = Color3.new(0, 0, 0)
	t.Color = color
	t.Font = 2
	return t
end

local function getDrawings(targetPlayer)
	if not Drawing then
		return nil
	end
	if not drawings[targetPlayer] then
		local line = Drawing.new("Line")
		line.Visible = false
		line.Thickness = 2
		drawings[targetPlayer] = {
			line = line,
			name = newText(14, Color3.new(1, 1, 1)),
			dist = newText(13, Color3.fromRGB(220, 220, 220)),
		}
	end
	return drawings[targetPlayer]
end

local function hideDrawings(targetPlayer)
	local d = drawings[targetPlayer]
	if d then
		d.line.Visible = false
		d.name.Visible = false
		d.dist.Visible = false
	end
end

local function removeDrawings(targetPlayer)
	local d = drawings[targetPlayer]
	if d then
		d.line:Remove()
		d.name:Remove()
		d.dist:Remove()
		drawings[targetPlayer] = nil
	end
end

-- Ayarlara göre bu oyuncu gösterilsin mi
local function shouldShow(targetPlayer)
	if S.TeamFilter and not (targetPlayer.Team and S.Teams[targetPlayer.Team.Name]) then
		return false
	end
	if S.MaxRange < UNLIMITED then
		local cam = workspace.CurrentCamera
		local root = targetPlayer.Character:FindFirstChild("HumanoidRootPart")
		if cam and root and (cam.CFrame.Position - root.Position).Magnitude > S.MaxRange then
			return false
		end
	end
	return true
end

local function updateDrawings(targetPlayer, color, transparency)
	local d = getDrawings(targetPlayer)
	local cam = workspace.CurrentCamera
	local head = targetPlayer.Character:FindFirstChild("Head")
	if not d or not cam or not head then
		hideDrawings(targetPlayer)
		return
	end
	local sp, onScreen = cam:WorldToViewportPoint(head.Position)
	local vp = cam.ViewportSize
	local topY = sp.Y - 32

	d.line.Visible = S.Snapline and onScreen
	if d.line.Visible then
		d.line.From = Vector2.new(vp.X / 2, vp.Y)
		d.line.To = Vector2.new(sp.X, sp.Y + 12)
		d.line.Transparency = 1 - transparency -- Drawing'de 1 = tam görünür
		d.line.Color = S.TeamColorSnapline and color or Color3.new(1, 1, 1)
	end

	d.name.Visible = S.Name and onScreen
	if d.name.Visible then
		d.name.Text = targetPlayer.Name
		d.name.Position = Vector2.new(sp.X, topY)
		d.name.Color = color
	end

	local root = targetPlayer.Character:FindFirstChild("HumanoidRootPart")
	d.dist.Visible = S.Distance and onScreen and root ~= nil
	if d.dist.Visible then
		d.dist.Text = math.floor((cam.CFrame.Position - root.Position).Magnitude + 0.5) .. " stud"
		d.dist.Position = Vector2.new(sp.X, topY + 16)
	end
end

local function updateESP()
	local transparency = 1 - math.clamp(S.Visibility, 0, 100) / 100
	local now = os.clock()
	local spec = S.ThemeOn and SKIN_BY_NAME[S.Theme] or nil
	if spec and spec.Name == "Klasik" then
		spec = nil
	end

	-- Desen sadece en yakın, görünen birkaç oyuncuya çizilir
	local skinAllowed = {}
	if S.Enabled and spec and not spec.Solid then
		local cam = workspace.CurrentCamera
		local list = {}
		for _, tp in ipairs(Players:GetPlayers()) do
			local root = tp ~= player and tp.Character and tp.Character:FindFirstChild("HumanoidRootPart")
			if root and cam and shouldShow(tp) then
				local d = (cam.CFrame.Position - root.Position).Magnitude
				if d <= SKIN_RANGE and canSee(tp.Character) then
					table.insert(list, { tp, d })
				end
			end
		end
		table.sort(list, function(a, b)
			return a[2] < b[2]
		end)
		for i = 1, math.min(MAX_SKINNED, #list) do
			skinAllowed[list[i][1]] = true
		end
	end
	for _, targetPlayer in pairs(Players:GetPlayers()) do
		if targetPlayer ~= player and targetPlayer.Character then

			if S.Enabled and shouldShow(targetPlayer) then

				addESP(targetPlayer.Character, targetPlayer)

				local highlight = highlights[targetPlayer.Character]
				local color = teamColor(targetPlayer)
				local char = targetPlayer.Character

				if highlight then
					if not spec then
						-- Klasik: eski sistem (takım rengi, beyaz kenar)
						removeSkin(char)
						highlight.FillColor = color
						highlight.OutlineColor = WHITE
						highlight.FillTransparency = transparency
						highlight.OutlineTransparency = math.clamp((transparency - 0.5) * 2, 0, 1)
					elseif spec.Solid then
						removeSkin(char)
						local fill, outline, fillAdd, outlineAdd = SOLID[spec.Name](now, playerPhase(targetPlayer))
						color = fill -- çizgi ve isim de tema rengini alsın
						highlight.FillColor = fill
						highlight.OutlineColor = outline
						highlight.FillTransparency = math.clamp(transparency + fillAdd, 0, 1)
						highlight.OutlineTransparency = math.clamp(transparency * 0.6 + outlineAdd, 0, 1)
					else
						-- Desenli skin
						local wall = spec.Wall or flow(spec.Base, now * 0.1 + playerPhase(targetPlayer) * 0.1)
						color = wall
						highlight.OutlineColor = spec.Edge or WHITE
						highlight.OutlineTransparency = math.clamp(transparency * 0.6, 0, 1)
						local sk = skins[char]
						if sk and sk.Name ~= spec.Name then
							removeSkin(char)
							sk = nil
						end
						if skinAllowed[targetPlayer] and transparency < 0.98 then
							sk = sk or addSkin(char, spec, targetPlayer)
							setSkinOn(sk, true)
							highlight.FillTransparency = 1 -- desen görünsün
							if now - sk.Last >= 1 / 24 then
								sk.Last = now
								for _, anim in ipairs(sk.Anims) do
									anim(now)
								end
							end
						else
							-- duvar arkasında / uzakta: tema renginde highlight
							if sk then
								setSkinOn(sk, false)
							end
							highlight.FillColor = wall
							highlight.FillTransparency = transparency
						end
					end
				end
				updateDrawings(targetPlayer, color, transparency)

			else
				removeESP(targetPlayer.Character)
				hideDrawings(targetPlayer)
			end

		end
	end
end

-- Z (tuş ayarlardan değiştirilebilir)
table.insert(connections, UserInputService.InputBegan:Connect(function(input)
	-- Sohbete yazarken ya da hub'da tuş atanırken çalışmasın
	if UserInputService:GetFocusedTextBox() or env.EnesHubCapturing then return end

	if input.KeyCode.Name == S.Key then
		S.Enabled = not S.Enabled
		updateESP()
	end
end))

-- Ayarlardan kapatılınca da temizlensin
local wasEnabled = false
table.insert(connections, RunService.RenderStepped:Connect(function()
	if S.Enabled or wasEnabled then
		wasEnabled = S.Enabled
		updateESP()
	end
end))

table.insert(connections, Players.PlayerRemoving:Connect(function(targetPlayer)
	removeDrawings(targetPlayer)
end))

-- Enes HUB'daki "Yeniden çalıştır" butonu için: her şeyi kapatır
env.EnesHubStop = env.EnesHubStop or {}
env.EnesHubStop["Team ESP"] = function()
	for _, c in ipairs(connections) do
		c:Disconnect()
	end
	for character in pairs(highlights) do
		removeESP(character)
	end
	for character in pairs(skins) do
		removeSkin(character)
	end
	for targetPlayer in pairs(drawings) do
		removeDrawings(targetPlayer)
	end
end
